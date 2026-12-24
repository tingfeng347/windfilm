// Test the published demos in a browser that exposes WebGL 2 but no WebGPU adapter.
const assert = require('node:assert/strict');
const {pathToFileURL} = require('node:url');
const {chromium} = require('playwright');
const {compareFrame,checkFlight} = require('./check-web.cjs');

const demos = ['last-jump','before-rain','transit'];
const {release} = require('../resources.json');
const base = process.env.WINDFILM_SITE || pathToFileURL('build/resources/'+release+'/').href;
const url = name => new URL(name+'.html',base).href;

async function noGraphics(browser) {
  const page = await browser.newPage({viewport:{width:375,height:667},reducedMotion:'reduce'});
  await page.addInitScript(() => {
    Object.defineProperty(navigator,'gpu',{value:undefined});
    const context = HTMLCanvasElement.prototype.getContext;
    HTMLCanvasElement.prototype.getContext = function(name,...args) {
      return name === 'webgl2' ? null : context.call(this,name,...args);
    };
  });
  await page.goto(url('last-jump'));
  await page.locator('body.fallback').waitFor({state:'attached',timeout:10000});
  const notice = await page.locator('#notice').innerText();
  assert.match(notice,/WindFilm 混剪/);
  assert.doesNotMatch(notice,/HTTPS|localhost/);
  const video = page.locator('video[controls]');
  await video.evaluate(element => { element.muted = true; return element.play(); });
  await page.waitForFunction(() => document.querySelector('video').currentTime > .1);
  await Promise.all([page.waitForEvent('framenavigated'),page.getByRole('button',{name:'重试 3D'}).click()]);
  await page.locator('body.fallback').waitFor({state:'attached'});
  console.log('No GPU: reel playback and retry OK');
  await page.close();
}

async function inspect(browser, name, compare) {
  assert.ok(demos.includes(name),name);
  const page = await browser.newPage({viewport:{width:1024,height:540},reducedMotion:'reduce',hasTouch:true});
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  page.on('console', message => {
    if (message.type() === 'error' || message.text().includes('GL_INVALID')) errors.push(message.text().slice(0,400));
  });
  await page.addInitScript(missing => {
    Object.defineProperty(navigator,'gpu',{value:missing ? undefined : {requestAdapter:async () => null}});
  },name === 'transit');
  await page.goto(url(name),{timeout:120000});
  const state = async () => {
    await page.waitForFunction(() => document.body.matches('.failed,.fallback') ||
      document.querySelector('canvas').dataset.phase === 'settled',undefined,{timeout:45000});
    assert.deepEqual(errors,[]);
    assert.equal(await page.locator('body.ready').count(),1,await page.locator('#notice').textContent());
    const data = await page.locator('canvas').evaluate(element => ({...element.dataset}));
    assert.equal(data.backend, 'webgl2');
    return data;
  };
  const start = await state();
  assert.equal(start.frame,'0');
  assert.equal(await page.locator('video').count(),0);
  const shots = page.locator('#shots');
  const titles = await shots.locator('option').allTextContents();
  const size = await page.locator('canvas').evaluate(({width,height}) => ({width,height}));
  compare = compare && name !== 'transit';
  if (compare) await page.setViewportSize(size);
  for (const title of titles) {
    await shots.selectOption({label:title});
    const shot = await state();
    assert.equal(shot.shot,title);
    if (compare) {
      await page.keyboard.press('h');
      const binary = 'build/native/bin/'+name+(process.platform === 'win32' ? '.exe' : '');
      const error = await compareFrame(page,binary,shot.frame,size);
      console.log(name,title,shot.frame,'RGB mean error',error);
      await page.keyboard.press('h');
    }
  }
  if (compare) await page.setViewportSize({width:1024,height:540});
  await page.keyboard.press('Space');
  await page.waitForFunction(() => document.querySelector('canvas').dataset.phase === 'playing');
  await page.keyboard.press('Space');
  const paused = await state();
  const before = await page.screenshot();
  await page.mouse.move(450,250);
  await page.mouse.down();
  await page.mouse.move(550,220);
  await page.mouse.up();
  assert.equal((await state()).frame, paused.frame);
  assert.ok(!before.equals(await page.screenshot()),'camera did not move');
  await page.keyboard.press('f');
  assert.equal((await state()).mode,'first');
  await page.keyboard.press('Escape');
  assert.equal((await state()).mode,'orbit');
  await page.click('#quality');
  assert.equal((await state()).frame,paused.frame);
  assert.ok(await page.locator('canvas').evaluate(element => element.width >= 3840));
  await page.click('#quality');
  await state();
  if (await page.locator('#quality span').textContent() === '节能') {
    assert.ok(await page.locator('canvas').evaluate(element => element.width >= 3840));
    await page.click('#quality');
    await state();
  }
  assert.equal(await page.locator('canvas').evaluate(element => element.width),size.width);
  if (name === 'last-jump') {
    await checkFlight(page,() => page.tap('#action'));
  } else if (name === 'transit') {
    await page.getByRole('button',{name:'提亮暗面'}).click();
    await state();
    await page.getByRole('button',{name:'恢复曝光'}).click();
    await state();
    const lost = await page.locator('canvas').evaluate(element => {
      const ext = element.getContext('webgl2').getExtension('WEBGL_lose_context');
      ext?.loseContext();
      return Boolean(ext);
    });
    if (lost) await page.locator('body.fallback video').waitFor();
  }
  assert.deepEqual(errors,[]);
  console.log(name, start.backend, titles.length, 'shots, playback, 2K/4K and camera OK');
  await page.close();
}

(async () => {
  const browser = await chromium.launch({channel:'chrome',args:['--enable-gpu']});
  try {
    const names = process.argv.slice(2).filter(name => name !== '--compare');
    if (!names.length || names.includes('last-jump')) await noGraphics(browser);
    for (const name of names.length ? names : demos) await inspect(browser,name,process.argv.includes('--compare'));
  } finally {
    await browser.close();
  }
})().catch(error => { console.error(error); process.exitCode = 1; });
