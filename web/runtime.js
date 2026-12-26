const $ = id => document.getElementById(id);
let canvas = document.querySelector('canvas');
const clamp = (value, low, high) => Math.max(low, Math.min(value, high));
let stopped = false;

class GraphicsError extends Error {}

function fail(error) {
  if (stopped) return;
  stopped = true;
  document.body.classList.remove('ready');
  const notice = $('notice');
  if (error instanceof GraphicsError) {
    document.body.classList.add('fallback');
    canvas.hidden = true;
    delete canvas.dataset.backend;
    window.onkeydown = window.onkeyup = null;
    const hint = window.isSecureContext ? '请检查浏览器的硬件加速设置和显卡驱动。' :
      '请用 HTTPS 或 localhost 打开。';
    const message = document.createElement('p');
    message.textContent = error.message + hint;
    notice.replaceChildren(notice.querySelector('b'));
    if (notice.dataset.reel) {
      const video = document.createElement('video');
      video.controls = true;
      video.playsInline = true;
      video.setAttribute('aria-label','WindFilm 混剪');
      const label = document.createElement('small');
      label.textContent = 'WindFilm 混剪 · 16 秒';
      video.onerror = () => {
        video.remove();
        label.textContent = '混剪视频暂时无法加载';
      };
      notice.append(video,label);
      video.src = notice.dataset.reel;
    }
    const retry = document.createElement('button');
    retry.textContent = '重试 3D';
    retry.onclick = () => location.reload();
    notice.append(message,retry);
    return;
  }
  document.body.classList.add('failed');
  notice.textContent = error.message || String(error);
  console.error(error);
}

async function unpack(id, block) {
  const element = $(id);
  const encoded = element.textContent;
  if (id === 'scene') element.remove();
  const pieces = [];
  const chunk = 4 * 1024 * 1024;
  for (let start = 0; start < encoded.length; start += chunk) {
    const part = encoded.slice(start, start + chunk);
    if (Uint8Array.fromBase64) pieces.push(Uint8Array.fromBase64(part));
    else {
      const binary = atob(part);
      const bytes = new Uint8Array(binary.length);
      for (let index = 0; index < bytes.length; index++) bytes[index] = binary.charCodeAt(index);
      pieces.push(bytes);
    }
  }
  const stream = new Blob(pieces).stream().pipeThrough(new DecompressionStream('gzip'));
  const buffer = await new Response(stream).arrayBuffer();
  const stride = Number(element.dataset.stride);
  if (!stride) return buffer;
  const lanes = new Uint8Array(buffer);
  // Optional dictionary followed by four little-endian byte planes of
  // record indices. Expand in the exact order of the original storage buffer.
  const records = Number(element.dataset.records) || 0;
  const offset = lanes.length - records*4;
  const count = offset / stride;
  const head = Number(element.dataset.head) || 0;
  const bytes = new Uint8Array(head + (records ? records*stride : lanes.length));
  if (head) {
    const base = await block(Number(element.dataset.base));
    bytes.set(new Uint8Array(base, 0, head));
  }
  for (let i=0, out=head; i<(records || count); i++) {
    const p = offset+i;
    const record = records ? lanes[p] | (lanes[p+records] << 8) |
      (lanes[p+2*records] << 16) | (lanes[p+3*records] << 24) : i;
    for (let lane=0; lane<stride; lane++) bytes[out++] = lanes[lane*count+record];
  }
  if (element.dataset.delta) {
    const indices = new Uint32Array(bytes.buffer, head);
    for (let i=1; i<indices.length; i++) indices[i] += indices[i-1];
  }
  return bytes.buffer;
}

async function readJSON(id) {
  return JSON.parse(new TextDecoder().decode(await unpack(id)));
}

function recordingStore(scene) {
  const blocks = new Map(), batches = new Map();
  function block(id) {
    if (!blocks.has(id)) blocks.set(id, unpack('assets-'+id, block));
    return blocks.get(id);
  }
  function load(ids) {
    return Promise.all(ids.map(async id => [id, await block(id)])).then(entries => new Map(entries));
  }
  function request(profile,index) {
    const key = profile.prefix+index;
    if (!batches.has(key)) {
      batches.set(key,Promise.all([readJSON(profile.prefix+'frames-'+index),load(profile.batches[index])]));
    }
    return batches.get(key);
  }
  const steps = scene.subframes || 1;
  const tracks = [scene,scene.motion,scene.economy].filter(Boolean)
    .flatMap(profile => [profile,...(profile.subtracks || [])]);
  let active = -1;
  async function frame(profile,index,playing) {
    const phase = index % steps;
    const track = phase ? profile.subtracks[phase-1] : profile;
    index = Math.floor(index / steps);
    const current = Math.floor(index/profile.batchSize);
    const [frames, assets] = await request(track,current);
    if (active !== current) {
      active = current;
      const next = (current+1) % scene.batches.length;
      const keep = new Set(), keys = new Set();
      for (const layer of tracks) {
        for (const batch of [current,next]) {
          if (!layer.batches[batch]) continue;
          keys.add(layer.prefix+batch);
          for (const block of layer.batches[batch]) keep.add(block);
        }
      }
      for (const id of blocks.keys()) if (!keep.has(id)) blocks.delete(id);
      for (const id of batches.keys()) if (!keys.has(id)) batches.delete(id);
    }
    if (playing && index % scene.batchSize >= scene.batchSize/3) {
      const next = (current+1) % track.batches.length;
      if (!batches.has(track.prefix+next)) request(track,next).catch(fail);
    }
    return {commands:frames[index % scene.batchSize], assets};
  }
  return {setup:profile => load(profile.initial), frame};
}

// Blend recorded float camera blocks (pose, time and lighting), never draw
// commands or geometry. Match by draw and binding so mirrored views stay separate.
function cameraBlend(profile, commands, next, fraction) {
  const pairs = new Map();
  for (let i=0; i<commands.length; ++i) {
    const a = commands[i], b = next.commands[i];
    if (a[0] !== 'draw' || b?.[0] !== 'draw' || a[1] !== b[1] || a[2] !== b[2]) continue;
    for (let j=10; j<a.length; ++j) {
      const [slot,id] = a[j];
      if (!id || pairs.has(id) || profile.buffers[id][0] !== 'CAMERA' || b[j]?.[0] !== slot) continue;
      const other = profile.buffers[b[j][1]];
      if (other?.[0] !== 'CAMERA' || !other[4] || other[3] !== profile.buffers[id][3]) continue;
      pairs.set(id,new Float32Array(next.assets.get(other[5]),other[2],other[3]/4));
    }
  }
  return (id,values) => {
    const target = pairs.get(id);
    if (!target) return;
    for (let i=0; i<values.length; ++i) values[i] += fraction*(target[i]-values[i]);
  };
}

async function renderer(scene, store, retry, geometry) {
  let draw, failure;
  let device = await requestDevice();
  if (device) {
    const lost = error => {
      if (!device || failure || stopped) return;
      failure = error;
      retry();
    };
    device.onuncapturederror = event => lost(event.error);
    device.lost.then(() => lost(Error('图形设备连接中断。')));
    try {
      canvas.dataset.backend = 'webgpu';
      draw = await playback(scene,store,await webGPU(scene,device),geometry);
    } catch (error) {
      failure = error;
    }
  }
  if (!device || failure) return useGL();
  return async (...args) => {
    if (!device) return draw(...args);
    if (!failure) {
      try {
        await draw(...args);
        if (!failure) return;
      } catch (error) {
        failure = error;
      }
    }
    draw = await useGL();
    return draw(...args);
  };

  async function useGL() {
    if (device) {
      device.destroy();
      device = null;
      console.warn(failure);
    }
    if (!$('glsl')) throw failure || new GraphicsError('当前浏览器未提供可用的 WebGPU 设备。');
    if (failure) {
      // Once a canvas has a WebGPU context it cannot switch to WebGL in place.
      const replacement = canvas.cloneNode();
      canvas.replaceWith(replacement);
      canvas = replacement;
      retry(true);
    }
    const backend = webGL(await readJSON('glsl'));
    canvas.dataset.backend = 'webgl2';
    return playback(scene,store,backend,geometry);
  }
}

async function playback(scene, store, backend, geometry) {
  const buffers = new Map(), layers = new Map(), depthCache = new WeakMap();
  async function execute(layer, commands, assets, update, camera, blend) {
    const {profile,textures} = layer;
    const target = ([id,mip,slice]) => id ? [textures.get(id),mip,slice] : null;
    backend.begin();
    const output = commands.at(-1)?.[0] === 'present' ? commands.at(-1)[1] : null;
    // Assign a distinct buffer to every live uniform in this submission.
    // The next submission can safely overwrite it via ordered queue writes.
    const live = new Map(), used = new Set();
    let uniformIndex = 0, shot;
    function buffer(id) {
      if (live.has(id)) return live.get(id);
      const [kind,slot,offset,size,dynamic,block] = profile.buffers[id];
      const type = kind === 'CAMERA' ? 'UNIFORM' : kind;
      const stream = dynamic && type === 'UNIFORM';
      const key = stream ? 'uniform:'+(uniformIndex++)+':'+size : [kind,slot,block,offset,size].join(':');
      let entry = buffers.get(key);
      const fresh = !entry;
      if (fresh) {
        entry = {dynamic,resource:backend.buffer(type,size,slot)};
        buffers.set(key,entry);
      }
      const constants = dynamic && kind === 'CAMERA' && profile.cameraWords;
      const editable = constants || (camera && kind === 'CAMERA') || (stream && update);
      if (fresh || stream || editable) {
        let bytes = new Uint8Array(assets.get(block),offset,size);
        if (editable) {
          bytes = bytes.slice();
          // Packed constant words are zero in both samples. Restore them last.
          if (blend && dynamic && kind === 'CAMERA') blend(id,new Float32Array(bytes.buffer));
          if (constants) {
            const words = new Uint32Array(bytes.buffer);
            for (const [i,value] of constants) words[i] = value;
          }
          const values = new Float32Array(bytes.buffer);
          update?.(slot,values);
          if (kind === 'CAMERA') {
            camera?.apply(values,profile.lenses[id]);
            shot = values;
          }
        }
        entry.resource.write(bytes);
      }
      used.add(key);
      live.set(id,entry.resource);
      return entry.resource;
    }
    let revisions, depthKey, depthCommand, skip = false;
    let focusTarget, sharp;
    for (const command of commands) {
      if (skip) {
        if (command[0] === 'end') skip = false;
        continue;
      }
      const [op,...args] = command;
      if (op === 'texture') {
        const [id,width,height,layers,mipLevelCount,type] = args;
        textures.set(id,id === profile.screen ? null : backend.texture(width,height,layers,mipLevelCount,type));
      } else if (op === 'noise') {
        const [id,seed] = args;
        backend.upload(textures.get(id),noiseRGBA(seed));
      } else if (op === 'upload') {
        const [id,offset,size,block] = args;
        backend.upload(textures.get(id),new Uint8Array(assets.get(block),offset,size));
      } else if (op === 'pass') {
        const [color,depth,keep,clear,focusSource,revision] = args;
        if (camera?.first && focusSource) {
          focusTarget = color[0];
          sharp = focusSource;
          skip = true;
          continue;
        }
        depthCommand = null;
        if (depth[0]) {
          // Profiles may share a texture, or use the same ID for distinct textures.
          const texture = textures.get(depth[0]);
          if (!depthCache.has(texture)) depthCache.set(texture,new Map());
          revisions = depthCache.get(texture);
          depthKey = depth.join(':');
          if (!color[0] && !keep && (revision || !update)) {
            depthCommand = revision || command;
            if (revisions.get(depthKey) === depthCommand) {
              skip = true;
              continue;
            }
          }
          revisions.delete(depthKey);
        }
        backend.pass(target(color),target(depth),keep,clear,color[0] === output);
      } else if (op === 'draw') {
        const indices = command[9];
        const bindings = command.slice(10).map(([slot,id,view]) => {
          if (Array.isArray(depthCommand) && (!id || profile.buffers[id][0] === 'CAMERA')) depthCommand = null;
          return [slot,id ? buffer(id) : null,target(view[0] === focusTarget ? sharp : view)];
        });
        // A film may choose an equivalent draw range from its baked geometry
        // after interactive camera edits. Never mutate the seekable recording.
        const adjust = geometry?.[command[1]];
        let draw = command;
        if (adjust && shot) {
          const range = {count:command[6],instances:command[7],first:command[8]};
          const storage = slot => {
            const [,id] = command.slice(10).find(b => b[0] === slot);
            const [,,offset,size,,block] = profile.buffers[id];
            return new Float32Array(assets.get(block),offset,size/4);
          };
          const write = (slot,values) => bindings.find(b => b[0] === slot)[1].write(values);
          adjust(shot,range,storage,write);
          if (!range.count || !range.instances) continue;
          draw = command.slice(0,9);
          draw[6] = range.count;
          draw[7] = range.instances;
          draw[8] = range.first;
        }
        backend.draw(draw,indices ? buffer(indices) : null,bindings);
      } else if (op === 'end') {
        backend.end();
        if (depthCommand) revisions.set(depthKey,depthCommand);
      }
      else if (op !== 'present') throw Error(`未知绘制指令：${op}`);
    }
    const submitted = backend.submit();
    if (output) for (const [id,{resource,dynamic}] of buffers) {
      if (!used.has(id) && dynamic) {
        resource.destroy();
        buffers.delete(id);
      }
    }
    await submitted;
  }
  async function prepare(profile) {
    const layer = {profile,textures:new Map()};
    if (profile.sharedTextures) {
      const live = layers.get(scene.motion);
      for (const id of profile.sharedTextures) layer.textures.set(id,live.textures.get(id));
    }
    await execute(layer,profile.setup,await store.setup(profile));
    layers.set(profile,layer);
  }
  await prepare(scene.motion || scene);
  return async (profile,commands,assets,update,camera,refine,blend) => {
    if (!layers.has(profile)) await prepare(profile);
    if (canvas.width !== profile.width || canvas.height !== profile.height) {
      canvas.width = profile.width;
      canvas.height = profile.height;
    }
    const layer = layers.get(profile);
    if (!refine) return execute(layer,commands,assets,update,camera,blend);

    // Replay just the scene and accumulation passes, alternating the two HDR
    // textures. Only the final sample runs bloom and presents the canvas.
    const end = commands.findIndex(c => c[0] === 'draw' && c[2] === 'composite');
    const write = commands[end-1][1][0];
    const read = commands[end].slice(10).find(([slot]) => slot === 10)[2][0];
    const prefix = commands.slice(0,end+2);
    const swapped = new Map(layer.textures);
    swapped.set(write,layer.textures.get(read));
    swapped.set(read,layer.textures.get(write));
    for (let i=0;i<3;i++) {
      const sample = (slot,values) => {
        update?.(slot,values);
        refine(slot,values,i);
      };
      await execute(i===1 ? {profile,textures:swapped} : layer,
                    i===2 ? commands : prefix,assets,sample,camera,blend);
    }
  };
}
