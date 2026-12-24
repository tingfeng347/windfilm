const assert = require('node:assert/strict');
const {execFileSync} = require('node:child_process');
const {existsSync, readFileSync} = require('node:fs');
const {pathToFileURL} = require('node:url');
const {chromium} = require('playwright');

const films = ['before-rain','knock-back','last-jump','sunrise-mechanic'];

async function checkFlight(page, activate) {
  // The shot picker contains some of the same names even while it is hidden.
  const zone = name => page.waitForFunction(text => document.getElementById('zone').textContent === text,
    name,{timeout:45000});
  await page.selectOption('#mode','special');
  await zone('土星轨道');
  await activate();
  await zone('虫洞航道');
  await zone('三星系');
  await activate();
  await zone('土星轨道');
  await page.selectOption('#mode','orbit');
}

function observeGPU() {
  const texture = GPUCanvasContext.prototype.getCurrentTexture;
  const pipeline = GPUDevice.prototype.createRenderPipeline;
  const bind = GPURenderPassEncoder.prototype.setPipeline;
  const apertures = new WeakSet();
  window.stats = {draws:0, aperture:0, sizes:[], shots:[], frames:[], groups:0, buffers:0, subframes:0};
  for (const [method,counter] of [['createBindGroup','groups'],['createBuffer','buffers']]) {
    const create = GPUDevice.prototype[method];
    GPUDevice.prototype[method] = function(desc) {
      window.stats[counter]++;
      return create.call(this,desc);
    };
  }
  const element = document.getElementById.bind(document);
  document.getElementById = id => {
    if (id.includes('sub1-frames-')) window.stats.subframes++;
    return element(id);
  };
  GPUCanvasContext.prototype.getCurrentTexture = function() {
    const target = texture.call(this);
    const size = target.width + 'x' + target.height;
    if (!window.stats.sizes.includes(size)) window.stats.sizes.push(size);
    window.stats.draws++;
    return target;
  };
  GPUDevice.prototype.createRenderPipeline = function(desc) {
    window.testDevice = this;
    const program = pipeline.call(this,desc);
    if (desc.fragment?.entryPoint === 'aperture') apertures.add(program);
    return program;
  };
  GPURenderPassEncoder.prototype.setPipeline = function(program) {
    if (apertures.has(program)) window.stats.aperture++;
    return bind.call(this,program);
  };
  window.addEventListener('DOMContentLoaded',() => {
    const canvas = document.querySelector('canvas');
    const observer = new MutationObserver(() => {
      const {shot,frame} = canvas.dataset;
      if (!window.stats.shots.includes(shot)) window.stats.shots.push(shot);
      window.stats.frames.push([Number(frame),performance.now()]);
    });
    observer.observe(canvas,{attributes:true,attributeFilter:['data-frame']});
  });
}

async function compareFrame(page, binary, frame, info) {
  const args = ['--frame',String(frame),'--samples','1','--width',String(info.width),'--height',String(info.height)];
  const maxBuffer = info.width*info.height*4 + 1024;
  const native = execFileSync(binary,args,{maxBuffer});
  const web = execFileSync('ffmpeg',['-loglevel','error','-i','pipe:0','-f','rawvideo',
    '-pix_fmt','bgra','pipe:1'],{input:await page.screenshot(),maxBuffer});
  assert.equal(web.length,native.length);
  let diff = 0;
  for (let offset = 0; offset < web.length; ++offset) {
    if (offset % 4 !== 3) diff += Math.abs(web[offset]-native[offset]);
  }
  const mean = diff/(info.width*info.height*3);
  assert.ok(mean < 1,binary + ' RGB error: ' + mean);
  return mean;
}

async function inspect(browser, name, cycle) {
  assert.match(name,/^[a-z0-9-]+$/);
  const binary = 'build/native/bin/' + name + (process.platform === 'win32' ? '.exe' : '');
  const info = JSON.parse(execFileSync(binary,['--info']));
  const settings = 'films/'+name+'/interaction.json';
  const {shots,explore} = existsSync(settings) ? JSON.parse(readFileSync(settings)) : {};
  const viewport = {width:1280,height:720};
  const page = await browser.newPage({viewport,deviceScaleFactor:1,hasTouch:true,reducedMotion:'no-preference'});
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  page.on('console', message => { if (message.type() === 'error') errors.push(message.text().slice(0,300)); });
  await page.addInitScript(observeGPU);
  const get = () => page.evaluate(() => ({...window.stats,...document.querySelector('canvas').dataset}));
  async function state(phase,after = 0) {
    await page.waitForFunction(({phase,after}) => document.body.matches('.failed,.fallback') ||
      (document.querySelector('canvas').dataset.phase === phase && window.stats.draws > after),{phase,after},{timeout:45000});
    assert.deepEqual(errors,[]);
    assert.equal(await page.locator('canvas').getAttribute('data-backend'),'webgpu');
    if (phase === 'settled')
      await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))));
  }
  const file = cycle ? 'out/web/'+(films[0] === name ? 'index' : 'scene-'+name)+'.html' :
    'out/'+name+'/web/index.html';
  await page.goto(pathToFileURL(file).href);
  await state('entering');
  assert.equal(await page.locator('input[type=range],video').count(),0);
  assert.equal(await page.locator('h1').textContent(),info.title);
  const live = (await get()).sizes[0];
  assert.equal(Number(live.split('x')[0]),Math.min(2560,info.width));
  await state('playing');
  if (films.includes(name)) {
    assert.equal(await page.textContent('#rate'),'48 FPS');
    await page.click('#rate');
    assert.equal(await page.textContent('#rate'),'不限');
    await page.waitForFunction(() => Number(document.querySelector('canvas').dataset.frame)*2 % 1 > 0);
    await page.click('#rate');
    assert.equal(await page.textContent('#rate'),'48 FPS');
  }
  if (name === 'last-jump' && !cycle) {
    // At normal speed, the first shot only rewrites its camera uniform.
    const warm = await get();
    await page.waitForFunction(n => window.stats.draws >= n+8,warm.draws);
    const played = await get();
    assert.equal(played.groups,warm.groups);
    assert.equal(played.buffers,warm.buffers);
    assert.ok(played.subframes > 0);
  }
  if (!cycle && await page.isVisible('#fullscreen')) {
    const styles = await page.evaluate(() => ['play','reset','fullscreen'].map(id => {
      const s = getComputedStyle(document.getElementById(id));
      return [s.color,s.backgroundColor,s.borderColor];
    }));
    assert.deepEqual(styles[0],styles[1]);
    assert.deepEqual(styles[2],styles[1]);
    await page.click('#fullscreen');
    await page.waitForFunction(() => document.fullscreenElement === document.documentElement &&
      document.querySelector('#fullscreen').getAttribute('aria-pressed') === 'true');
    await page.evaluate(() => document.exitFullscreen());
    await page.waitForFunction(() => !document.fullscreenElement &&
      document.querySelector('#fullscreen').getAttribute('aria-pressed') === 'false');
  }
  async function drag(button = 'left') {
    await page.mouse.move(540,360);
    await page.mouse.down({button});
    await page.mouse.move(629,332,{steps:6});
  }
  const start = await get();
  await drag();
  await page.mouse.up();
  await page.waitForFunction(frame => +document.querySelector('canvas').dataset.frame > frame,+start.frame);
  if (cycle) {
    await page.keyboard.press('f');
    await page.keyboard.down('d');
    await page.waitForTimeout(220);
    await page.keyboard.up('d');
    await page.waitForFunction(() => document.body.classList.contains('failed') ||
      window.stats.frames.some(([frame],index,items) => index && frame < items[index-1][0]),undefined,{timeout:90000});
    assert.deepEqual(errors,[]);
    const log = await get();
    assert.equal(log.mode,'first');
    assert.deepEqual(log.shots,shots.map(shot => shot.title));
    assert.deepEqual(log.sizes,[live]);
    const durationMs = Math.round(log.frames.at(-1)[1] - log.frames[0][1]);
    console.log(JSON.stringify({name,shots:log.shots,live,draws:log.draws,durationMs,restartedAt:+log.frame}));
    await page.close();
    return;
  }

  await page.keyboard.press('Space');
  await state('settled');
  async function gesture(action) {
    const before = await get();
    const image = await page.screenshot();
    await action();
    await state('settled',before.draws);
    assert.equal((await get()).frame,before.frame);
    assert.ok(!image.equals(await page.screenshot()),name + ' camera did not move');
  }
  const labels = await page.locator('#shots option').allTextContents();
  if (shots) assert.deepEqual(labels,shots.map(shot => shot.title));
  for (const label of labels) {
    const {draws} = await get();
    await page.selectOption('#shots',{label});
    await state('settled',draws);
    assert.equal((await get()).shot,label);
  }
  const target = shots?.find(shot => shot.still !== undefined)?.title ?? labels[0];
  const before = await get();
  await page.selectOption('#shots',{label:target});
  await state('settled',before.draws);
  const frozen = await get();
  const releases = [];
  for (const width of [2560,info.width]) {
    if (width !== 2560) {
      const previous = await get();
      await page.locator('#quality').click();
      await state('settled',previous.draws);
    }
    for (const mode of ['orbit','first']) {
      const previous = await get();
      await page.selectOption('#mode',mode);
      await state('settled',previous.draws);
      const initial = await get();
      await drag();
      await state('settled',initial.draws);
      await page.evaluate(() => Promise.all(document.getElementById('overlay').getAnimations({subtree:true})
        .map(animation => animation.finished)));
      const held = await page.screenshot();
      const log = await get();
      await page.mouse.up();
      await page.waitForTimeout(400);
      const result = await get();
      assert.equal(result.frame,frozen.frame);
      assert.equal(result.mode,mode);
      assert.equal(result.draws,log.draws);
      const released = await page.screenshot();
      if (!held.equals(released)) {
        const {writeFileSync} = require('node:fs');
        writeFileSync('build/web/hold.png',held);
        writeFileSync('build/web/release.png',released);
        assert.fail(name + ' changed on release ' + mode + ' ' + width);
      }
      assert.equal(await page.locator('canvas').evaluate(element=>element.width),width);
      if (mode === 'first') assert.equal(result.aperture,initial.aperture);
      releases.push({width,mode,identical:true,extraDraws:result.draws-log.draws});
    }
  }
  await gesture(() => page.keyboard.press('w'));
  await gesture(() => page.mouse.wheel(0,320));
  await gesture(async () => {await drag('right'); await page.mouse.up({button:'right'});});
  const session = await page.context().newCDPSession(page);
  const touch = (type,touchPoints) => session.send('Input.dispatchTouchEvent',{type,touchPoints});
  await gesture(async () => {
    await touch('touchStart',[{x:420,y:260},{x:540,y:260}]);
    await touch('touchMove',[{x:392,y:280},{x:578,y:280}]);
    await touch('touchEnd',[]);
  });
  const moving = await get();
  await page.keyboard.press('Escape');
  await state('settled',moving.draws);
  await page.keyboard.press('h');
  const resized = await get();
  await page.setViewportSize({width:info.width,height:info.height});
  await state('settled',resized.draws);
  const rgbMeanError = await compareFrame(page,binary,frozen.frame,info);
  await page.setViewportSize(viewport);
  await page.keyboard.press('h');
  if (name === 'before-rain') {
    const previous = await get();
    await page.selectOption('#shots',{label:'悬停的水珠'});
    await state('settled',previous.draws);
    const base = await get();
    await gesture(async () => {await drag();await page.mouse.up();});
    const after = await get();
    assert.equal(after.aperture-base.aperture,after.draws-base.draws);
  }
  if (explore) {
    await checkFlight(page,() => page.keyboard.press('Space'));
  }
  await page.keyboard.press('Space');
  await state('playing');
  const result = await get();
  assert.deepEqual(result.sizes,[live,info.width+'x'+info.height]);
  if (name === 'last-jump') {
    assert.equal(await page.textContent('#rate'),'48 FPS');
    await page.click('#quality');
    await page.waitForFunction(() => {
      const canvas = document.querySelector('canvas');
      return canvas.width === 1600 && Number(canvas.dataset.frame) % 1 === .5;
    });
    assert.ok((await get()).subframes > 0);
    await page.click('#play');
    await state('settled');
    assert.equal(await page.locator('canvas').evaluate(c => c.width),info.width);
    const still = await get();
    await page.keyboard.press('.');
    await state('settled',still.draws);
    assert.equal(+(await get()).frame,+still.frame+.5);
    await page.click('#play');
    await state('playing');
  }
  if (name === 'last-jump' && await page.locator('#glsl').count()) {
    await page.keyboard.press('Space');
    await state('settled');
    const beforeLoss = await get();
    await page.evaluate(() => window.testDevice.destroy());
    await page.waitForFunction(() => {
      const data = document.querySelector('canvas').dataset;
      return document.body.matches('.failed,.fallback') || data.backend === 'webgl2' && data.phase === 'settled';
    },undefined,{timeout:45000});
    const recovered = await get();
    assert.equal(recovered.backend,'webgl2');
    assert.equal(recovered.frame,beforeLoss.frame);
    assert.equal(recovered.shot,beforeLoss.shot);
    const image = await page.screenshot();
    await drag();
    await page.mouse.up();
    await page.waitForFunction(() => document.querySelector('canvas').dataset.phase === 'settled');
    assert.ok(!image.equals(await page.screenshot()),'camera did not recover after device loss');
  }
  assert.deepEqual(errors,[]);
  await page.close();
  console.log(JSON.stringify({name,shots:labels.length,frame:+frozen.frame,sizes:result.sizes,
    rgbMeanError,releases,errors}));
}

async function main() {
  const cycle = process.argv.includes('--cycle');
  const names = process.argv.slice(2).filter(name => name !== '--cycle');
  const browser = await chromium.launch({channel:'chrome',headless:true});
  try {
    for (const name of names.length ? names : films) await inspect(browser,name,cycle);
  } finally {
    await browser.close();
  }
}

module.exports = {compareFrame,checkFlight};
if (require.main === module) main().catch(error => { console.error(error); process.exitCode = 1; });
