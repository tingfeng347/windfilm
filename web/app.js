async function start() {
  const scene = await readJSON('scene');
  let profile = scene.motion || scene;
  canvas.width = profile.width;
  canvas.height = profile.height;
  $('quality').disabled = !scene.motion;
  const store = recordingStore(scene);
  let recover;
  const camera = new OrbitCamera(scene.shots[0].floor);
  if (scene.collision) camera.slide = createCollision();
  const keys = new Set(), pressed = new Set(), released = new Set();
  const moveKeys = new Set(['w','a','s','d','q','e','shift']);
  const held = name => Number(keys.has(name));
  const shots = $('shots'), modes = $('mode'), play = $('play');
  let position = 0, index = 0, chapter = 0, elapsed = 0, previous;
  let playing = scene.frameCount > 1 && !matchMedia('(prefers-reduced-motion: reduce)').matches;
  let special = false, scheduled = false, dirty = true;
  let entering = playing;
  // Keep navigation in authored frame units, including half frames when paused.
  const steps = scene.subframes || 1;
  const cuts = new Set([...scene.shots.map(shot => shot.frame),...(scene.cuts || [])]);
  let uncapped = false;
  const rate = $('rate');
  rate.hidden = steps === 1;
  function showRate() {
    const fixed = scene.fps * steps + ' FPS';
    rate.textContent = uncapped ? '不限' : fixed;
    rate.title = '目标帧率 ' + rate.textContent + '，切换到 ' + (uncapped ? fixed : '不限');
    rate.setAttribute('aria-label',rate.title);
    rate.setAttribute('aria-pressed',String(uncapped));
  }
  showRate();
  rate.onclick = () => {
    uncapped = !uncapped;
    rate.blur();
    showRate();
    interact();
  };

  const qualities = [scene.motion,scene,scene.economy].filter(Boolean);
  function showQuality() {
    const button = $('quality');
    const label = p => p === scene.economy ? '节能' :
      p.width >= 3840 ? '4K' : p.width === 2560 ? '2K' : p.width + ' PX';
    const next = qualities[(qualities.indexOf(profile)+1)%qualities.length];
    button.querySelector('span').textContent = label(profile);
    button.title = profile.width + ' × ' + profile.height +
      (profile === scene.economy ? '，暂停时自动精绘' : '') +
      (next !== profile ? '，切换至 '+label(next) : '');
    button.setAttribute('aria-label',button.title);
  }
  showQuality();

  function status({zone, hud, label, disabled = false}) {
    if (zone !== undefined) $('zone').textContent = zone;
    if (hud !== undefined) $('hud').textContent = hud;
    if (label !== undefined) $('action').textContent = label;
    $('action').disabled = disabled;
  }
  const custom = createInteraction({keys, width:scene.width, height:scene.height, status});
  const execute = await renderer(scene,store,replace => recover?.(replace),custom.geometry);
  let controls = scene.explore ? {} : custom;

  function schedule() {
    if (scheduled || stopped || document.hidden) return;
    scheduled = true;
    pump().catch(fail);
  }
  async function pump() {
    const nextFrame = () => new Promise(resolve => requestAnimationFrame(resolve));
    await nextFrame();
    while (!stopped && !document.hidden) {
      const next = nextFrame();
      const more = await tick(performance.now());
      if (!more) break;
      await next;
    }
    scheduled = false;
    previous = undefined;
  }
  function interact() {
    canvas.dataset.phase = 'moving';
    dirty = true;
    schedule();
  }
  function key(name, down) {
    if (down) {
      pressed.add(name);
      released.delete(name);
      keys.add(name);
    } else if (pressed.has(name)) released.add(name);
    else keys.delete(name);
    interact();
  }
  function clearKeys() {
    keys.clear();
    pressed.clear();
    released.clear();
  }
  function moveCamera(dt) {
    const horizontal = held('d')-held('a'), vertical = held('e')-held('q');
    const forward = held('w')-held('s');
    const length = Math.hypot(horizontal,vertical,forward);
    if (!length) return false;
    const step = dt*(held('shift') ? 1.35 : .45)/length;
    if (camera.first) camera.travel(horizontal*step,vertical*step,forward*step);
    else {
      camera.travel(horizontal*step*camera.distance,vertical*step*camera.distance,0);
      camera.zoom(Math.exp(-2*step*forward));
    }
    return true;
  }
  function showPlayback() {
    const label = playing ? '暂停' : '播放';
    play.setAttribute('aria-label',label);
    play.querySelector('span').textContent = label;
    rate.hidden = special || steps === 1;
    play.hidden = special || scene.frameCount <= 1;
    shots.hidden = special || scene.shots.length <= 1;
  }
  function setPlaying(enabled) {
    if (special || scene.frameCount <= 1) return;
    playing = enabled;
    entering = false;
    position = index;
    previous = undefined;
    showPlayback();
    interact();
  }
  function locate(frame, jump = false) {
    let next = 0;
    while (next+1 < scene.shots.length && scene.shots[next+1].frame <= frame) next++;
    if (jump || chapter !== next) {
      const shot = scene.shots[next];
      chapter = next;
      shots.selectedIndex = next;
      camera.floor = shot.floor;
      camera.reset();
      canvas.dataset.shot = shot.title;
      dirty = true;
    }
    if (index !== frame) dirty = true;
    index = frame;
  }
  function seek(frame, jump = true) {
    position = clamp(frame,0,scene.frameCount-1/steps);
    entering = false;
    previous = undefined;
    locate(position,jump);
    interact();
  }
  function inputHints() {
    const first = camera.first;
    document.body.classList.toggle('first-person',first);
    canvas.dataset.mode = modes.value;
    $('look').textContent = first ? '拖动转头' : '拖动环视';
    $('help').textContent = first ? 'WASD 移动　Q / E 升降　Shift 加速　Esc 退出' :
      controls.help ?? '空格 播放与暂停　F 第一人称';
    $('mobileHelp').textContent = first ? '拖动转头　按住方向键移动' : '单指环视　双指平移与缩放';
    const touchKeys = first ? {a:'左',w:'前',s:'后',d:'右',q:'降',e:'升'} : controls.touch;
    $('touch').replaceChildren();
    $('touch').hidden = !touchKeys;
    for (const [name,label] of Object.entries(touchKeys || {})) {
      const button = document.createElement('button');
      button.textContent = label;
      button.onpointerdown = event => { button.setPointerCapture(event.pointerId); key(name,true); };
      button.onlostpointercapture = () => key(name,false);
      $('touch').append(button);
    }
    $('action').hidden = !controls.action;
    showPlayback();
  }
  function mode(value) {
    const changed = special !== (value === 'special');
    special = value === 'special';
    modes.value = value;
    modes.blur();
    clearKeys();
    previous = undefined;
    if (changed) {
      status({zone:'',hud:'',label:''});
      controls = special ? custom : {};
      controls.reset?.();
      camera.reset();
      camera.floor = special ? scene.explore.floor : scene.shots[chapter].floor;
      canvas.dataset.shot = special ? scene.explore.title : scene.shots[chapter].title;
    }
    camera.setFirstPerson(value === 'first');
    inputHints();
    interact();
  }
  function reset() {
    clearKeys();
    camera.reset();
    controls.reset?.();
    interact();
  }

  async function tick(now) {
    const delta = previous === undefined ? 0 : (now-previous)/1000;
    previous = now;
    const dt = clamp(delta,pressed.size ? 1/60 : 0,.2);
    const running = playing && !special;
    if (running) {
      position = (position + dt*scene.fps) % scene.frameCount;
      locate(uncapped ? position : Math.floor(position*steps)/steps);
      if (position >= scene.fps*1.4 || chapter) entering = false;
    }
    if (special || running) elapsed += dt;
    const frame = special ? scene.explore.frame : index;
    const active = controls.update?.({dt,time:elapsed,frame,playing:running}) === true;
    const moving = (!controls.update || camera.first) && moveCamera(dt);
    pressed.clear();
    for (const name of released) keys.delete(name);
    released.clear();
    if (dirty || active || moving) {
      dirty = false;
      const paused = !running && !special && !moving && !gestureTimer;
      const current = paused && profile === scene.economy ? scene : profile;
      const sample = special ? scene.frameCount*steps : Math.floor(index*steps);
      const batch = await store.frame(current,sample,running);
      let blend;
      const fraction = index*steps - sample;
      if (uncapped && !special && fraction > 0 && sample+1 < scene.frameCount*steps &&
          !cuts.has((sample+1)/steps)) {
        const next = await store.frame(current,sample+1,running);
        blend = cameraBlend(current,batch.commands,next,fraction);
      }
      if (dirty || stopped) return !stopped;
      const refine = paused && current === scene ? custom.stillSample : undefined;
      await execute(current,batch.commands,batch.assets,controls.uniform,camera,refine,blend);
      if (stopped) return false;
      if (!document.body.classList.contains('ready')) {
        // Hold frame zero until the cover has dissolved. Reduced motion has no animation.
        const notice = $('notice');
        document.body.classList.add('ready');
        await Promise.allSettled(notice.getAnimations().map(animation => animation.finished));
        notice.querySelector('picture')?.remove();
        previous = undefined;
      }
      canvas.dataset.frame = frame;
    }
    canvas.dataset.phase = dirty || active || moving || gestureTimer ? 'moving' :
      playing && !special ? (entering ? 'entering' : 'playing') : 'settled';
    return dirty || playing && !special || active || moving;
  }

  scene.shots.forEach(({title,frame}) => shots.add(new Option(title,String(frame))));
  if (scene.explore) modes.add(new Option(scene.explore.title,'special'));
  const scenes = $('scenes');
  if (scenes) scenes.onchange = () => location.assign(scenes.value);
  shots.onchange = () => {
    const shot = scene.shots[shots.selectedIndex];
    seek(playing ? shot.frame : shot.still);
    shots.blur();
  };
  modes.onchange = () => mode(modes.value);
  play.onclick = () => setPlaying(!playing);
  $('quality').onclick = () => {
    profile = qualities[(qualities.indexOf(profile)+1)%qualities.length];
    showQuality();
    interact();
  };
  $('reset').onclick = reset;
  $('hide').onclick = () => document.body.classList.toggle('clean');
  $('action').onclick = () => { controls.action?.(); interact(); };
  document.addEventListener('click',event => {
    if (event.detail && event.target instanceof Element) event.target.closest('button')?.blur();
  });
  // Delay expensive still sampling until the pointer or wheel stops moving.
  let clearPointers, gestureTimer;
  function gesture() {
    if (!playing && !special && custom.stillSample && profile !== scene.motion) {
      clearTimeout(gestureTimer);
      gestureTimer = setTimeout(() => {
        gestureTimer = undefined;
        if (!playing && !special) interact();
      },120);
    }
    interact();
  }
  function bindCanvas() {
    canvas.ondblclick = $('hide').onclick;
    clearPointers = attachGestures(camera,() => camera.first ? {} : controls,gesture);
  }
  bindCanvas();
  recover = replace => {
    if (replace) bindCanvas();
    interact();
  };
  window.onkeydown = event => {
    if (event.metaKey || event.ctrlKey || event.altKey || event.target instanceof HTMLSelectElement) return;
    const name = event.key.toLowerCase();
    if (name === ' ' && event.target instanceof HTMLButtonElement) return;
    if (name === 'h' && !event.repeat) $('hide').click();
    else if (name === 'r' && !event.repeat) reset();
    else if (name === 'f' && !event.repeat) mode(camera.first ? 'orbit' : 'first');
    else if (name === 'escape') {
      if (document.body.classList.contains('clean')) document.body.classList.remove('clean');
      else if (modes.value !== 'orbit') mode('orbit');
    } else if (name === ' ' && !event.repeat) {
      if (special) $('action').click();
      else setPlaying(!playing);
    } else if (name === 'home' && !special) {
      seek(0);
      setPlaying(true);
      entering = true;
    } else if ((name === ',' || name === '.') && !special) {
      setPlaying(false);
      const next = name === '.' ? Math.floor(index*steps)+1 : Math.ceil(index*steps)-1;
      seek(next/steps,false);
    } else if (name === '+' || name === '=' || name === '-') {
      camera.zoom(name === '-' ? 1.12 : 1/1.12);
      interact();
    } else if (name.startsWith('arrow') && (camera.first || !controls.touch)) {
      const dx = Number(name === 'arrowright') - Number(name === 'arrowleft');
      const dy = Number(name === 'arrowdown') - Number(name === 'arrowup');
      if (event.shiftKey) camera.pan(dx*24,dy*24);
      else camera.orbit(dx*24,dy*24);
      interact();
    } else if (!event.repeat && (moveKeys.has(name) || (controls.update && (name.length === 1 || name.startsWith('arrow'))))) {
      key(name,true);
    } else return;
    event.preventDefault();
  };
  window.onkeyup = event => {
    const name = event.key.toLowerCase();
    if (keys.has(name)) key(name,false);
  };
  window.onblur = () => {
    clearPointers();
    if (!keys.size) return;
    clearKeys();
    interact();
  };
  document.addEventListener('visibilitychange',() => { previous = undefined; schedule(); });
  window.onresize = interact;
  locate(0,true);
  modes.value = 'orbit';
  camera.setFirstPerson(false);
  controls.reset?.();
  inputHints();
  schedule();
}
start().catch(fail);
