'use strict';
// Run after installing playwright-core alongside a local Chrome browser.
// Optional first argument selects a separate checkout of twins/chaochi for the data layer.
const assert = require('node:assert/strict');
const {readFileSync} = require('node:fs');
const {join, resolve} = require('node:path');
const {chromium} = require('playwright-core');
const root = resolve(__dirname, '../twins/chaochi');
const data = process.argv[2] || root;
const read = file => readFileSync(join(data, 'data', file), 'utf8');
const stations = JSON.parse(read('stations.json'));
const archive = JSON.parse(read('archive.json')).map(s => ({...s, raw: read(s.file)}));
const {url} = JSON.parse(read('sources.json')).tides;

async function run(page) {
  await page.setContent('<style>' +
    'body { font-family: "Segoe UI","Microsoft YaHei",sans-serif; background: #243838; color: #fff }' +
    'main { width: 340px }' +
    '</style><main><div id="dual"></div><div id="series"></div></main>');
  await page.addStyleTag({path: join(root, 'web/charts.css')});
  await page.addScriptTag({path: join(data, 'observations.js')});
  await page.addScriptTag({path: join(root, 'web/charts.js')});
  await page.evaluate(({stations, archive, url}) => {
    const dual = document.querySelector('#dual'), series = document.querySelector('#series');
    const feeds = archive.map(s => ChaochiData.parse(stations, s));
    Object.assign(window, {stations, archive, feeds, url, picks: []});
    window.live = (index, time, raw = archive[index].raw) => ChaochiData.parse(stations,
      {version: null, url, receivedAt: '2025-09-24T' + time + ':00+08:00', raw});
    window.draw = (options, zoom = false, id = 'tai_o', source = feeds) => {
      const v = ChaochiData.view(stations, source, options);
      ChaochiCharts.gauges(dual, v, zoom);
      ChaochiCharts.trend(series, v, id, row => picks.push(row));
      return v;
    };
  }, {stations, archive, url});

  const totals = await page.evaluate(() => {
    const check = (ok, hint) => { if (!ok) throw new Error(hint); };
    const all = selector => [...document.querySelectorAll(selector)];
    const one = selector => document.querySelector(selector);
    const text = selector => one(selector).textContent;
    let pairs = 0, numeric = 0, absent = 0;
    document.querySelector('main').style.width = '260px';
    for (const [index] of feeds.entries()) {
      for (const {id: a} of stations) for (const {id: b} of stations) if (a !== b) {
        const view = ChaochiData.view(stations, feeds, {index, a, b});
        for (const zoom of [false, true]) {
          ChaochiCharts.gauges(dual, view, zoom);
          ++pairs;
          const scale = all('.cc-mark').map(n => Math.round(Number(n.textContent) * 100));
          const low = scale[0], high = scale.at(-1);
          check(zoom ? text('.cc-mode') === '局部放大' : low === 0 && high === 400, 'scale');
          check(text('.cc-gauge-result') === view.comparison.label, 'comparison');
          if (view.comparison.status !== 'ok') check(!text('.cc-gauge-result').includes('厘米'), 'invalid delta');
          const label = one('.cc-gauges').getAttribute('aria-label');
          check(label.includes('海图基准面') && label.includes(view.comparison.label), 'gauge description');
          for (const [key, row] of [['A', view.comparison.a], ['B', view.comparison.b]]) {
            const find = suffix => one('#dual .cc-' + key + ' .cc-' + suffix);
            check(find('station').textContent.includes(row.name), 'station');
            check(find('clock').textContent === ChaochiData.clock(row.time), 'clock');
            if (row.missing) {
              check(find('empty') && !find('level') && !find('water') && find('number').textContent === '缺测', 'missing');
            } else {
              const {y, height} = find('rail').getBBox();
              const mark = Number(find('level').getAttribute('y1'));
              check(row.cm >= low && row.cm <= high, 'reading clipped');
              check(Math.abs(mark - y - height * (high - row.cm) / (high - low)) < 0.001, 'wrong elevation');
              check(Number(find('number').textContent) === row.cm / 100, 'number');
            }
          }
        }
      }
    }
    for (const {id} of stations) {
      const view = draw({index: 6}, false, id);
      const points = all('.cc-point');
      check(points.length === view.trend[id].length, 'deduplication');
      check(points.every((p,i) => Number(p.dataset.time) === view.trend[id][i].time), 'timeline');
      numeric += all('.cc-point:not(.cc-absent)').length;
      absent += all('.cc-absent').length;
      check(all('.cc-segment').length === (id === 'wag' ? 0 : points.length - 1), 'segment count');
      const ticks = all('.cc-time').map(t => t.getBoundingClientRect());
      check(ticks.every((r, i) => !i || ticks[i-1].right < r.left), 'overlapping time labels');
      check(one('.cc-trend-window').scrollWidth === one('.cc-trend-window').clientWidth, 'archive overflow');
    }
    const first = draw({index: 2});
    check(text('.cc-gauge-result') === '时刻不同，暂不比较', '10:40');
    draw({index: 2, at: first.comparison.previousAt});
    check(text('.cc-gauge-result') === '同为 10:30，大澳高 2 厘米', 'previous common');
    check(text('.cc-trend-key span') === '10:30', 'previous selection');
    draw({index: 3});
    check(text('.cc-gauge-result') === '同为 10:35，大澳高 5 厘米', '10:41');
    draw({index: 2});
    check(!one('#series').textContent.includes('10:35'), 'future leak');
    draw({index: 0});
    check(all('.cc-point').length === 1 && !one('.cc-segment'), 'single observation');

    // Fault and boundary fixtures are confined to tests. The archive above is untouched.
    const at = now => ({now: Date.parse('2025-09-24T' + now + ':00+08:00')});
    const raw = archive[3].raw, entry = live(3, '10:41');
    draw(at('10:51'), false, 'qby', [entry]);
    check(all('.cc-stale').length === 2 && text('.cc-gauge-result') === '观测过期，暂不比较', 'expiry');
    draw(at('10:45'), false, 'qby', [feeds[1], feeds[4]]);
    check(!one('.cc-segment') && one('.cc-break'), 'long gap');
    draw(at('10:45'), false, 'qby', [
      live(1,'10:35'), live(3,'10:41', raw.replace('3.40','----')), live(4,'10:44')
    ]);
    check(!one('.cc-segment') && all('.cc-absent').length === 1, 'missing gap');
    draw(at('10:42'), true, 'tai_o', [entry, live(3,'10:42', raw.replace('3.45','3.44'))]);
    check(all('.cc-point').length === 1 && one('.cc-revised'), 'same-time revision');
    check(text('.cc-trend-key').includes('修订 1 次'), 'invisible revision');
    one('.cc-point').click();
    check(picks[0].cm === 344 && picks[0].revisions[0].cm === 345, 'revision provenance');
    picks.length = 0;
    draw(at('10:42'), false, 'qby', [live(3,'10:41', raw.replace('3.40','-0.01').replace('3.45','4.52'))]);
    const full = all('.cc-mark').map(n => Number(n.textContent));
    check(full[0] < 0 && full.includes(0) && full.at(-1) >= 4.52, 'range expansion');
    draw(at('10:42'), true, 'qby', [live(3,'10:41', raw.replace('3.40','0').replace('3.45','0'))]);
    check(text('.cc-number') === '0.00' && all('.cc-level').length === 2, 'zero readings');
    check(!one('main').innerHTML.includes('NaN'), 'constant scale');
    draw(at('10:42'), true, 'qby', [live(3,'10:41', raw.replace('3.40','0').replace('3.45','4'))]);
    check(text('.cc-mode') === '已满尺' && all('.cc-mark').length === 5, 'zoom widened the full range');
    draw(at('10:42'), true, 'qby', [live(3,'10:41', raw.replace('3.40','---').replace('3.45','----'))]);
    check(!one('.cc-level') && all('.cc-empty').length === 2, 'both missing');
    draw({index: 6});
    check(dual.clientHeight <= 230 && series.clientHeight <= 130, 'height budget');
    return {pairs, numeric, absent};
  });
  assert.deepEqual(totals, {pairs: 588, numeric: 31, absent: 5});

  // One Tab stop for the SVG and one for the interactive series, independent of length.
  await page.keyboard.press('Tab');
  assert.equal(await page.locator('.cc-gauges:focus-visible').count(), 1);
  await page.evaluate(() => { draw({index: 6}, true); });
  assert.equal(await page.locator('.cc-gauges:focus').count(), 1);
  await page.keyboard.press('Tab');
  const focusedClock = () => page.evaluate(() => ChaochiData.clock(+document.activeElement.dataset.time));
  assert.equal(await focusedClock(), '10:50');
  await page.keyboard.press('ArrowLeft');
  assert.equal(await focusedClock(), '10:45');
  await page.evaluate(() => { draw({index: 6}); });
  assert.equal(await focusedClock(), '10:45');
  await page.keyboard.press('Enter');
  await page.keyboard.press('Home');
  await page.keyboard.press('Space');
  await page.keyboard.press('ArrowRight');
  assert.equal(await focusedClock(), '10:30');
  await page.locator('.cc-point').nth(2).click();
  const picked = await page.evaluate(() => picks.map(r => ({
    time: ChaochiData.clock(r.time), line: r.line, ok: r.raw === r.source.raw.split(/\r?\n/)[r.line - 1]
  })));
  assert.deepEqual(picked, ['10:45', '10:25', '10:35'].map(time => ({time, line: 7, ok: true})));
  await page.evaluate(() => { draw({index: 6, a: 'wag'}, false, 'wag'); });
  await page.locator('.cc-absent').first().click();
  assert.equal(await page.evaluate(() => picks.at(-1).missing), true);

  // Long series, midnight rollover, device zoom and keyboard navigation in a narrow panel.
  await page.evaluate(() => {
    document.querySelector('main').style.zoom = 1.5;
    const start = Date.parse('2025-09-23T23:00:00+08:00');
    const samples = Array.from({length: 72}, (_,i) => {
      const t = start + i * ChaochiData.INTERVAL_MS;
      const stamp = ChaochiData.date(t) + ',' + ChaochiData.clock(t);
      return ChaochiData.parse(stations, {
        version: null, url, receivedAt: new Date(t).toISOString(),
        raw: archive[3].raw.replaceAll('2025-09-24,10:35', stamp)
      });
    });
    draw({now: Date.parse(samples.at(-1).receivedAt)}, false, 'qby', samples);
  });
  const visible = () => page.evaluate(() => {
    const clip = document.querySelector('.cc-trend-window').getBoundingClientRect();
    const button = document.querySelector('.cc-current').getBoundingClientRect();
    return clip.left <= button.left && button.right <= clip.right;
  });
  assert.equal(await visible(), true);
  assert.match(await page.locator('.cc-trend-key').textContent(), /09-24 04:55/);
  await page.locator('.cc-point[tabindex="0"]').focus();
  await page.keyboard.press('Home');
  assert.equal(await visible(), true);
  assert.match(await page.locator('.cc-trend-key').textContent(), /09-23 23:00/);
  await page.keyboard.press('End');
  assert.equal(await visible(), true);
  assert.equal(await focusedClock(), '04:55');

  await page.emulateMedia({forcedColors: 'active'});
  assert.equal(await page.evaluate(() => {
    const foreground = getComputedStyle(document.body).color;
    const style = selector => getComputedStyle(document.querySelector(selector));
    return style('.cc-mark').fill === foreground && style('.cc-grid').stroke === foreground &&
      style('.cc-level').stroke === foreground && style('.cc-time').fill === foreground;
  }), true);
  await page.emulateMedia({forcedColors: 'none'});
  await page.evaluate(() => {
    document.querySelector('main').style.zoom = 1;
    draw({index: 6}, true);
    picks.length = 0;
  });
  await page.locator('.cc-point').nth(3).tap();
  assert.equal(await page.evaluate(() => ChaochiData.clock(picks.at(-1).time)), '10:40');
  console.log('Chaochi charts passed', totals);
}
(async () => {
  const browser = await chromium.launch({channel: 'chrome'});
  try {
    const page = await browser.newPage({hasTouch: true, viewport: {width: 1160, height: 920}});
    const errors = [];
    page.on('pageerror', e => errors.push(e.message));
    await run(page);
    assert.deepEqual(errors, []);
  } finally {
    await browser.close();
  }
})().catch(e => { console.error(e); process.exitCode = 1; });
