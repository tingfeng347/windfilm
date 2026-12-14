// Run from the repository root after `render.py panorama <name> --viewer`.
const assert = require('node:assert/strict');
const {pathToFileURL} = require('node:url');
const {chromium} = require('playwright');

const films = ['before-rain', 'knock-back', 'last-jump', 'sunrise-mechanic'];

async function drag(page) {
  await page.mouse.move(135, 245);
  await page.mouse.down();
  await page.mouse.move(610, 180, {steps: 6});
  await page.mouse.up();
}

async function inspect(browser, name) {
  assert.match(name, /^[a-z0-9-]+$/);
  const page = await browser.newPage({offline: true, viewport: {width: 840, height: 460}});
  const errors = [];
  page.on('pageerror', error => errors.push(error.message.slice(0, 200)));
  page.on('request', request => {
    if (/^https?:/.test(request.url())) errors.push(request.url().slice(0, 200));
  });
  page.setDefaultTimeout(12000);
  const path = pathToFileURL(`out/${name}/360-preview.html`);
  await page.goto(path.href, {timeout: 60000});
  await page.waitForFunction(() => {
    const video = document.querySelector('video');
    return video.currentTime > Math.min(.4, video.duration / 4) && video.readyState >= video.HAVE_CURRENT_DATA;
  });
  // Query in-page so Playwright never serializes the large embedded video URL.
  const info = await page.evaluate(() => {
    const v = document.querySelector('video');
    return {width: v.videoWidth, height: v.videoHeight, duration: v.duration, muted: v.muted};
  });
  assert.ok(info.width > 0 && info.width <= 2048);
  assert.equal(info.width, 2 * info.height);
  assert.ok(Number.isFinite(info.duration) && info.duration > 0);
  assert.equal(info.muted, true);

  await drag(page);
  assert.equal(await page.evaluate(() => document.querySelector('video').paused), false, 'drag interrupted playback');
  await page.click('#reset');
  await page.keyboard.press('Space');
  await page.waitForFunction(() => document.querySelector('video').paused);
  const time = await page.evaluate(() => document.querySelector('video').currentTime);
  // Keep the controls and any hover styles out of the image comparison.
  async function snapshot() {
    // Allow the decoder and the WebGL canvas to present the updated frame.
    await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))));
    return page.screenshot({clip: {x: 100, y: 95, width: 640, height: 240}});
  }
  const still = await snapshot();
  await drag(page);
  const turned = await snapshot();
  assert.ok(!still.equals(turned), 'drag did not change the paused view');
  await page.mouse.move(440, 225);
  assert.ok(turned.equals(await snapshot()), 'view changed after pointer release');
  await page.mouse.wheel(0, 350);
  assert.ok(!turned.equals(await snapshot()), 'zoom did not change the view');
  await page.click('#reset');
  assert.ok(still.equals(await snapshot()), 'reset did not restore the paused view');
  assert.equal(await page.evaluate(() => document.querySelector('video').currentTime), time);

  await page.click('#sound');
  await page.click('#play');
  await page.waitForFunction(time => {
    const video = document.querySelector('video');
    return !video.muted && !video.paused && video.currentTime !== time;
  }, time);
  assert.deepEqual(errors, []);
  await page.close();
  console.log(JSON.stringify({name, ...info, offline: true, errors}));
}

async function main() {
  const names = process.argv.slice(2);
  const browser = await chromium.launch({channel: 'chrome', headless: true});
  try {
    for (const name of names.length ? names : films) await inspect(browser, name);
  } finally {
    await browser.close();
  }
}

main().catch(error => { console.error(error); process.exitCode = 1; });
