'use strict';
const assert = require('node:assert/strict');
const {createHash} = require('node:crypto');
const {readFileSync} = require('node:fs');
const {join} = require('node:path');
const {test} = require('node:test');

require('../twins/chaochi/observations.js');
const {parse, view, date, clock, STALE_MS} = globalThis.ChaochiData;
const bytes = file => readFileSync(join(__dirname, '../twins/chaochi/data', file));
const digest = file => createHash('sha256').update(bytes(file)).digest('hex');
const sources = JSON.parse(bytes('sources.json'));
const stations = JSON.parse(bytes('stations.json'));
const archive = JSON.parse(bytes('archive.json')).map(s => ({...s, raw: bytes(s.file).toString('utf8')}));
const feeds = archive.map(s => parse(stations, s));
const at = hm => Date.parse(`2025-09-24T${hm}:00+08:00`);
const review = (index, options) => view(stations, feeds, {index, sources, ...options});

// Include real archived bytes in live-path unit checks. No generated input is sent
// to the service or shipped as a live feed. Explicit edits below exercise errors.
const live = (index, hm, raw = archive[index].raw) => parse(stations, {
  version: null, receivedAt: `2025-09-24T${hm}:00+08:00`, url: sources.tides.url, raw
});

test('station identities match CSDI by source name and WGS84 position', () => {
  const {coordinates} = sources;
  assert.equal(digest(coordinates.file), coordinates.sha256);
  const layer = JSON.parse(bytes(coordinates.file));
  assert.equal(layer.spatialReference.wkid, 4326);
  assert.equal(layer.features.length, 7);
  assert.deepEqual(stations.map(s => s.id), ['qby', 'sp', 'tsim', 'tai_miu', 'tai_po', 'tai_o', 'wag']);
  for (const s of stations) {
    const f = layer.features.find(f => f.attributes.TideStation_sc === s.sourceName);
    assert.equal(f.attributes.OBJECTID, s.objectId);
    assert.equal(f.attributes.TideStation_en, s.en);
    assert.equal(f.attributes.TideStation_uc, s.zhHant);
    assert.equal(Number(f.geometry.x.toFixed(6)), s.lon);
    assert.equal(Number(f.geometry.y.toFixed(6)), s.lat);
  }
});

test('seven captured files match all 49 reviewed rows and 31 numeric points', () => {
  const expected = [
    ['10:34', '10:30', '10:25', 338, 335, 307, 332, 347, 336],
    ['10:35', '10:30', '10:30', 338, 335, 307, 332, 347, 340],
    ['10:40', '10:35', '10:30', 340, 341, 314, 313, 342, 340],
    ['10:41', '10:35', '10:35', 340, 341, 314, 313, 342, 345],
    ['10:44', '10:40', '10:40', 339, 349, 316, 321, 336, 342],
    ['10:49', '10:45', '10:45', 335, 357, 319, 314, 329, 350],
    ['10:55', '10:50', '10:50', 330, 347, 322, 322, 322, 353]
  ];
  assert.equal(feeds.length, 7);
  assert.equal(feeds.flatMap(f => f.rows).length, 49);
  for (const [index, feed] of feeds.entries()) {
    const [version, reference, taiO, ...cms] = expected[index];
    assert.equal(feed.version, `2025-09-24T${version}:00+08:00`);
    assert.equal(digest(feed.file), feed.sha256);
    assert.equal(feed.raw[0], '\uFEFF');
    assert.deepEqual(feed.rows.map(r => r.cm), [...cms, null]);
    for (const row of feed.rows) {
      assert.equal(row.time, at(row.id === 'tai_o' ? taiO : reference));
      assert.equal(row.raw, feed.raw.split('\n')[row.line - 1]);
      assert.equal(row.raw.split(',')[0], row.sourceName);
      assert.equal(row.source.url, feed.url);
      assert.equal(row.source.receivedAt, feed.receivedAt);
      assert.equal(row.missing, row.id === 'wag');
      assert.equal(row.value, row.missing ? null : row.cm / 100);
    }
  }
  const all = Object.values(review(6).trend).flat();
  assert.equal(all.filter(p => !p.missing).length, 31);
  assert.equal(all.filter(p => p.missing).length, 5);
  assert.ok(all.every(p => !p.revisions.length));
});

test('replay is bounded by the selected edition, including sources and handover', () => {
  const before = review(2);
  assert.deepEqual(before.stats,
    {total: 7, valid: 6, missing: 1, referenceTime: at('10:35'), aligned: 5, offTime: 1, stale: 0});
  assert.equal(before.byId.tai_o.offTime, true);
  assert.equal(before.comparison.label, '时刻不同，暂不比较');
  assert.equal(before.comparison.deltaCm, null);
  assert.equal(before.comparison.previousAt, at('10:30'));
  assert.doesNotMatch(before.summary, /高 [\d.]|公布值相同/);
  for (const later of archive.slice(3)) assert.ok(!JSON.stringify(before).includes(later.url));
  assert.throws(() => review(2, {at: at('10:35')}), /无两站/);
  const previous = review(2, {at: before.comparison.previousAt});
  assert.ok(previous.rows.every(r => r.time === at('10:30')));
  assert.deepEqual([previous.byId.qby.cm, previous.byId.tai_o.cm], [338, 340]);
  assert.equal(previous.comparison.deltaCm, 2);
  assert.equal(previous.comparison.previousAt, null);
  assert.match(previous.summary, /共同观测时刻 2025-09-24 10:30/);
  assert.ok(previous.summary.includes(archive[1].url));
  const after = review(3);
  assert.equal(after.comparison.label, '同为 10:35，大澳高 5 厘米');
  assert.equal(after.comparison.deltaCm, 5);
  assert.match(after.summary, /大澳高 0\.05 米/);
  assert.match(after.summary, /10:40 尚未列出/);
  assert.match(after.summary, /横澜岛.*10:35 缺测/);
  for (const part of [archive[2].url, archive[3].url, sources.tides.credit, sources.coordinates.credit,
                      sources.rights, sources.notice, '海图基准面', 'UTC+8', '第 7 行', '获取']) {
    assert.ok(after.summary.includes(part), part);
  }
  assert.deepEqual(review(2), before);
});

test('all 294 ordered comparisons use one pair of rows and compare only on a common time', () => {
  for (const [index, feed] of feeds.entries()) {
    for (const a of feed.rows) for (const b of feed.rows) {
      if (a.id === b.id) continue;
      const {comparison: c, byId} = review(index, {a: a.id, b: b.id});
      assert.equal(c.a, byId[a.id]);
      assert.equal(c.b, byId[b.id]);
      const status = a.missing || b.missing ? 'missing' : a.time === b.time ? 'ok' : 'mismatch';
      assert.equal(c.status, status);
      assert.equal(c.deltaCm, status === 'ok' ? b.cm - a.cm : null);
    }
  }
  assert.match(review(6, {a: 'tsim', b: 'tai_miu'}).comparison.label, /公布值相同/);
  assert.equal(review(3, {a: 'tai_o', b: 'qby'}).comparison.deltaCm, -5);
});

test('changing display aliases, row order or station order never changes station identity', () => {
  const source = archive[3];
  const [header, ...lines] = source.raw.slice(1).split('\n');
  const raw = [header, ...lines.reverse()].join('\r\n').replaceAll(',', ' ,\t') + '\r\n';
  const renamed = stations.map(s => ({...s, name: s.zhHant})).reverse();
  const reordered = parse(renamed, {...source, raw});
  assert.deepEqual(reordered.rows.map(r => r.id), renamed.map(s => s.id));
  for (const r of reordered.rows) {
    assert.equal(r.cm, feeds[3].rows.find(s => s.id === r.id).cm);
    assert.equal(r.raw, raw.split('\r\n')[r.line - 1]);
  }
  assert.equal(view(renamed, [reordered]).comparison.deltaCm, 5);
});

test('invalid schemas, names, times and values reject the whole response', () => {
  const input = archive[3];
  const reject = (from, to, reason) =>
    assert.throws(() => parse(stations, {...input, raw: input.raw.replace(from, to)}), reason);
  reject('高度（米）', '高度（英尺）', /表头或单位/);
  reject(/石壁.+\n/, '', /缺少石壁/);
  reject('石壁', '大澳', /重复/);
  reject('石壁', '新站', /第 3 行有未识别站名/);
  reject('石壁', '"石壁"', /四列/);
  reject('石壁', '石,壁', /四列/);
  reject('石壁', '石\r壁', /四列/);
  reject('石壁', '\n石壁', /四列/);
  reject('2025-09-24', '2025-02-29', /日期或时间/);
  reject('10:35', '24:00', /日期或时间/);
  reject('10:35', '10:42', /晚于档案版本/);
  for (const value of ['', '+1', '1000.00', '3.401', '-.', '--', '-----', 'NaN', '3e2', '３.４']) {
    reject('3.40', value, /高度格式/);
  }
  assert.throws(() => parse(stations, {...input, raw: '潮'.repeat(24000)}), /64 KiB/);
  assert.throws(() => parse(stations, {...input, url: sources.tides.url}), /来源地址/);
  assert.throws(() => parse(stations, {...input, receivedAt: '2025-09-24T11:30:00'}), /接收时间/);
  assert.throws(() => parse(stations, {...input, receivedAt: '2026-02-30T11:30:00Z'}), /接收时间/);
  assert.throws(() => live(3, '10:34'), /晚于接收时间/);
  assert.throws(() => view(stations, [...feeds, live(3, '10:41')]), /混用/);
  assert.throws(() => review(2, {a: 'wag', b: 'wag'}), /两个不同/);
  assert.throws(() => review(2, {a: 'not-a-station'}), /已知站点/);
  assert.throws(() => review(7), /没有可查看/);
});

test('missing, zero, below datum, and gaps are distinct', () => {
  const edited = archive[3].raw.replace('3.40', '-0.01').replace('3.45', '0').replace('----', '---');
  const changed = live(3, '10:41', edited);
  const result = view(stations, [changed], {now: at('10:41')});
  assert.equal(result.byId.qby.cm, -1);
  assert.equal(result.byId.tai_o.cm, 0);
  assert.equal(result.byId.wag.cm, null);
  assert.equal(result.comparison.deltaCm, 1);
  const gap = live(3, '10:41', archive[3].raw.replace('3.40', '----'));
  const v = view(stations, [live(1, '10:35'), gap, live(4, '10:44')], {now: at('10:44')});
  assert.deepEqual(v.trend.qby.map(p => p.gap), [false, true, true]);
  assert.equal(v.comparison.previousAt, at('10:30'));
  const jump = view(stations, [feeds[1], feeds[4]]);
  assert.ok(jump.trend.qby[1].gap);
  const empty = live(3, '10:41', archive[3].raw.replace(/,3\.\d\d/g, ',---'));
  const noNumbers = view(stations, [empty], {now: at('10:41')});
  assert.equal(noNumbers.stats.referenceTime, null);
  assert.equal(noNumbers.stats.valid, 0);
  assert.equal(noNumbers.comparison.status, 'missing');
});

test('older responses backfill only, duplicate and revised values preserve provenance', () => {
  const initial = live(3, '10:41');
  const older = live(1, '10:35');
  const updated = live(3, '10:42', archive[3].raw.replace('3.45', '3.44'));
  const duplicate = live(3, '10:43', updated.raw);
  const later = live(1, '10:44');
  const v = view(stations, [updated, older, initial, duplicate, later], {now: at('10:44')});
  assert.deepEqual(v.trend.tai_o.map(r => r.cm), [340, 344]);
  assert.deepEqual(v.byId.tai_o.revisions.map(r => r.cm), [345]);
  assert.equal(v.byId.tai_o.revisions[0].source.receivedAt, initial.receivedAt);
  assert.equal(v.byId.tai_o.source.receivedAt, duplicate.receivedAt);
  assert.equal(v.byId.tai_o.firstSeen.receivedAt, updated.receivedAt);
  assert.equal(v.comparison.deltaCm, 4);
  assert.match(v.summary, /前值为3\.45 米/);
  assert.equal(v.snapshot.receivedAt, later.receivedAt);
  assert.equal(view(stations, [initial, older], {now: at('10:42')}).snapshot.receivedAt, initial.receivedAt);
  const withheld = live(3, '10:45', initial.raw.replace('3.45', '----'));
  const corrected = view(stations, [initial, updated, withheld], {now: at('10:45')});
  assert.equal(corrected.comparison.status, 'missing');
  assert.deepEqual(corrected.byId.tai_o.revisions.map(r => r.cm), [345, 344]);
  assert.equal(initial.rows.find(r => r.id === 'tai_o').cm, 345);
});

test('freshness uses sample time, preserves expired values, and never expires archives', () => {
  const feed = live(3, '10:45');
  const now = at('10:35') + STALE_MS;
  assert.equal(STALE_MS, 15 * 60000);
  assert.equal(view(stations, [feed], {now}).comparison.status, 'ok');
  const v = view(stations, [feed], {now: now + 1});
  assert.equal(v.byId.qby.cm, 340);
  assert.equal(v.stats.stale, 6);
  assert.equal(v.comparison.status, 'stale');
  assert.equal(v.comparison.deltaCm, null);
  assert.match(v.summary, /观测过期/);
  assert.doesNotMatch(v.summary, /高 0\.05/);
  const oneOld = view(stations, [live(2, '10:46')], {now: at('10:46')});
  assert.equal(oneOld.stats.stale, 1);
  assert.equal(oneOld.byId.tai_o.stale, true);
  assert.equal(oneOld.comparison.status, 'stale');
  assert.equal(review(3, {now: Date.parse('2040-01-01T00:00:00Z')}).comparison.status, 'ok');
  assert.equal(date('2025-09-23T16:05:00Z'), '2025-09-24');
  assert.equal(clock('2025-09-23T16:05:00Z'), '00:05');
});
