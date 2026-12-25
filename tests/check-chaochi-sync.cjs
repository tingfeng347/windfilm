// Exercise browser events, timers and transport without contacting any upstream.
// Raw tags below are opaque payloads for the parser stub, never tide readings.
const assert = require('node:assert/strict');
const {readFileSync} = require('node:fs');
const {join} = require('node:path');
const {test} = require('node:test');
const vm = require('node:vm');

const js = readFileSync(join(__dirname, '../twins/chaochi/sync.js'), 'utf8');
const source = 'https://data.weather.gov.hk/weatherAPI/hko_data/tide/ALL_sc.csv';
const origin = 'http://127.0.0.1:8765/';
const stamp = n => new Date(Date.UTC(2025, 8, 24, 10, n)).toISOString().replace('Z', '+08:00');
const snap = n => ({receivedAt: stamp(n), version: null, raw: 'payload-' + n, url: source});
function packet(...ids) {
  return {snapshots: ids.map(snap), lastSuccess: stamp(ids.at(-1)), error: null, retryAfter: 300};
}
const flush = () => new Promise(resolve => setImmediate(resolve));

async function fixture({url = origin, marked = true, online = true} = {}) {
  const requests = [], states = [], timers = new Map(), parsed = [], stations = [];
  const document = Object.assign(new EventTarget(), {
    visibilityState: 'visible',
    querySelector(selector) {
      assert.equal(selector, 'meta[name="chaochi-service"][content="1"]');
      return marked ? {} : null;
    }
  });
  const window = new EventTarget();
  const env = {
    location: new URL(url), window, document, navigator: {onLine: online},
    queueMicrotask, AbortController, TypeError, SyntaxError,
    setTimeout(fn, ms) {
      const id = Symbol();
      timers.set(id, {fn, ms});
      return id;
    },
    clearTimeout(id) { timers.delete(id); },
    fetch(path, opts) {
      return new Promise((resolve, reject) => requests.push({
        path, opts, reject,
        send(body, status = 200) { resolve({ok: status === 200, status, json: async () => body}); }
      }));
    },
    ChaochiData: {
      parse(catalogue, input) {
        assert.equal(catalogue, stations);
        if (input.raw === 'bad') throw Error('站名无法匹配');
        parsed.push(input.receivedAt);
        return {...input, rows: []};
      }
    }
  };
  vm.runInNewContext(js, env);
  const client = env.ChaochiSync.start(stations, s => states.push(s));
  await flush();
  return {
    client, requests, states, timers, parsed,
    state() { return states.at(-1); },
    event(name) { window.dispatchEvent(new Event(name)); },
    visibility(mode) {
      document.visibilityState = mode;
      document.dispatchEvent(new Event('visibilitychange'));
    },
    advance(delay) {
      assert.equal(timers.size, 1);
      const [id, job] = [...timers][0];
      assert.equal(job.ms, delay);
      timers.delete(id);
      job.fn();
    },
    async send(body, status) {
      requests.at(-1).send(body, status);
      await flush();
    }
  };
}

test('local files and unmarked or unrelated sites never initiate requests', async () => {
  for (const args of [{url: 'file:///C:/chaochi/index.html'}, {marked: false},
                      {url: 'https://example.org/'}, {url: 'http://localhost:8765/'}]) {
    const f = await fixture(args);
    assert.equal(f.client.enabled, false);
    assert.equal(f.state().enabled, false);
    f.event('online');
    f.visibility('visible');
    await f.client.refresh();
    f.client.stop();
    assert.equal(f.requests.length, 0);
    assert.equal(f.timers.size, 0);
  }
});

test('single in-flight request, autonomous refresh, cached history and new versions', async () => {
  const f = await fixture();
  assert(f.client.enabled && f.state().loading);
  f.client.refresh();
  f.event('online');
  f.visibility('visible');
  assert.equal(f.requests.length, 1);
  const {path, opts} = f.requests[0];
  assert.equal(path, '/api/tides');
  assert.equal(opts.cache, 'no-store');
  assert.equal(opts.mode, 'same-origin');
  assert.equal(opts.redirect, 'error');
  assert.equal(opts.credentials, 'omit');
  await f.send(packet(10, 15));
  assert.equal(f.state().loading, false);
  assert.equal(f.state().error, null);
  assert.equal(f.state().lastSuccess, stamp(15));
  assert(Number.isFinite(Date.parse(f.state().nextCheck)));
  assert.equal(f.state().snapshots.length, 2);
  f.advance(300000);
  assert.equal(f.requests.length, 2);
  assert.equal(f.state().snapshots.length, 2);
  await f.send({...packet(10, 15, 20), retryAfter: 40});
  assert.deepEqual(f.parsed, [stamp(10), stamp(15), stamp(20)]);
  assert.equal(f.state().snapshots.length, 3);
  f.advance(40000);
  await f.send({...packet(10, 15, 20), lastSuccess: stamp(25)});
  assert.equal(f.state().lastSuccess, stamp(25));
  assert.equal(f.state().snapshots.length, 3);
  assert.equal(f.parsed.length, 3);
  f.visibility('hidden');
  assert.equal(f.requests.length, 3);
  f.visibility('visible');
  assert.equal(f.requests.length, 4);
  await f.send(packet(30)); // Server restarted.
  assert.equal(f.state().snapshots.length, 4);
  f.client.stop();
  f.event('online');
  f.event('offline');
  f.visibility('visible');
  assert.equal(f.timers.size, 0);
  assert.equal(f.requests.length, 4);
});

test('offline indication and recovery reject late completion from a cancelled request', async () => {
  const f = await fixture();
  await f.send(packet(5));
  f.advance(300000);
  const stale = f.requests.at(-1);
  f.event('offline');
  assert(stale.opts.signal.aborted);
  assert.match(f.state().error, /中断/);
  assert.equal(f.state().lastSuccess, stamp(5));
  f.advance(30000);
  await f.send(packet(5)); // Loopback remains reachable while the wider network is down.
  assert.match(f.state().error, /中断/);
  f.event('online');
  await f.send(packet(10));
  const recovered = f.state();
  assert.equal(recovered.error, null);
  assert.equal(recovered.lastSuccess, stamp(10));
  stale.send(packet(7));
  await flush();
  assert.equal(f.state(), recovered);
  f.client.refresh();
  await f.send(packet(9));
  assert.match(f.state().error, /较早/);
  assert.equal(f.state().lastSuccess, stamp(10));
  f.client.stop();
});

test('watchdog, upstream errors and cold failure never replace the last valid snapshot', async () => {
  const f = await fixture();
  await f.send({error: '上游离线', lastSuccess: null, snapshots: [], retryAfter: 30});
  assert.equal(f.state().error, '上游离线');
  assert.equal(f.state().snapshots.length, 0);
  f.advance(30000);
  await f.send(packet(1));
  f.advance(300000);
  f.advance(15000);
  assert(f.requests.at(-1).opts.signal.aborted);
  assert.match(f.state().error, /超时/);
  assert.equal(f.state().lastSuccess, stamp(1));
  f.advance(30000);
  await f.send({...packet(1), error: '新站待核实', retryAfter: 8});
  assert.equal(f.state().error, '新站待核实');
  f.advance(8000);
  f.requests.at(-1).reject(new TypeError('offline'));
  await flush();
  assert.match(f.state().error, /连接/);
  f.advance(30000);
  await f.send(null, 503);
  assert.match(f.state().error, /503/);
  assert.equal(f.state().snapshots[0].raw, snap(1).raw);
  f.advance(30000);
  await f.send(packet(2));
  assert.equal(f.state().error, null);
  assert.equal(f.state().snapshots.length, 2);
  f.client.stop();
});

test('bad batch, source drift, archive or future packet never enters live state', async () => {
  const f = await fixture();
  await f.send(packet(1));
  for (const bad of [
    null, {}, {...packet(2), retryAfter: 0}, {...packet(2), lastSuccess: stamp(1)},
    {...packet(2), snapshots: [{...snap(2), url: 'https://example.org/'}]},
    {...packet(2), snapshots: [{...snap(2), version: stamp(2)}]},
    {...packet(2), snapshots: [{...snap(1), raw: 'replacement'}]},
    {...packet(3), snapshots: [snap(3), snap(2)]},
    {...packet(3), snapshots: [snap(2), {...snap(3), raw: 'bad'}]}
  ]) {
    f.client.refresh();
    await f.send(bad);
    assert(f.state().error);
    assert.equal(f.state().lastSuccess, stamp(1));
    assert.equal(f.state().snapshots.length, 1);
    assert.equal(f.state().snapshots[0].raw, snap(1).raw);
  }
  f.client.refresh();
  await f.send(packet(...Array.from({length: 72}, (_, i) => i + 2)));
  assert.equal(f.state().snapshots.length, 72);
  assert.equal(f.state().snapshots[0].receivedAt, stamp(2));
  f.client.stop();
});

test('stop invalidates outstanding tasks, including subsequently fulfilled fetches', async () => {
  const f = await fixture();
  const before = f.states.length;
  f.client.stop();
  assert(f.requests[0].opts.signal.aborted);
  await f.send(packet(10));
  assert.equal(f.states.length, before);
  assert.equal(f.timers.size, 0);
});
