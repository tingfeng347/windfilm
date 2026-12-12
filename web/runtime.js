const $ = id => document.getElementById(id);
const canvas = document.querySelector('canvas');
const clamp = (value, low, high) => Math.max(low, Math.min(value, high));
let stopped = false;

function fail(error) {
  stopped = true;
  document.body.classList.remove('ready');
  document.body.classList.add('failed');
  $('notice').textContent = error.message || String(error);
  console.error(error);
}

async function unpack(id) {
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
  const bytes = new Uint8Array(lanes.length);
  const count = lanes.length / stride;
  for (let record = 0, out = 0; record < count; record++) {
    for (let lane = 0; lane < stride; lane++) bytes[out++] = lanes[lane * count + record];
  }
  return bytes.buffer;
}

async function readJSON(id) {
  return JSON.parse(new TextDecoder().decode(await unpack(id)));
}

function recordingStore(scene) {
  const blocks = new Map(), batches = new Map();
  function load(ids) {
    return Promise.all(ids.map(async id => {
      if (!blocks.has(id)) blocks.set(id, unpack('assets-'+id));
      return [id, await blocks.get(id)];
    })).then(entries => new Map(entries));
  }
  function request(profile,index) {
    const key = profile.prefix+index;
    if (!batches.has(key)) {
      batches.set(key,Promise.all([readJSON(profile.prefix+'frames-'+index),load(profile.batches[index])]));
    }
    return batches.get(key);
  }
  let active = -1;
  async function frame(profile,index,playing) {
    const current = Math.floor(index/profile.batchSize);
    const [frames, assets] = await request(profile,current);
    if (active !== current) {
      active = current;
      const next = (current+1) % scene.batches.length;
      const keep = new Set(), keys = new Set();
      for (const layer of [scene,scene.motion].filter(Boolean)) {
        for (const batch of [current,next]) {
          keys.add(layer.prefix+batch);
          for (const block of layer.batches[batch]) keep.add(block);
        }
      }
      for (const id of blocks.keys()) if (!keep.has(id)) blocks.delete(id);
      for (const id of batches.keys()) if (!keys.has(id)) batches.delete(id);
    }
    if (playing && index % scene.batchSize >= scene.batchSize/3) {
      const next = current+1 < scene.batches.length ? current+1 : 0;
      if (!batches.has(profile.prefix+next)) request(profile,next).catch(fail);
    }
    return {commands:frames[index % scene.batchSize], assets};
  }
  return {setup:profile => load(profile.initial), frame};
}

async function renderer(scene, store) {
  const adapter = await navigator.gpu?.requestAdapter({powerPreference:'high-performance'});
  if (!adapter) throw Error('没有可用的 WebGPU 设备。请启用硬件加速，通过 localhost 或 HTTPS 打开。');
  const device = await adapter.requestDevice();
  device.onuncapturederror = event => fail(event.error);
  device.lost.then(() => fail(Error('图形设备连接中断，请刷新页面。')));
  const context = canvas.getContext('webgpu');
  const display = navigator.gpu.getPreferredCanvasFormat();
  context.configure({device, format:display, alphaMode:'opaque'});
  const module = device.createShaderModule({code:scene.shader});
  const info = await module.getCompilationInfo();
  for (const message of info.messages) {
    if (message.type === 'error') throw Error(`WGSL ${message.lineNum}: ${message.message}`);
  }
  const samplers = {};
  for (const slot of [4,5,6,7,17]) {
    const wrap = slot === 5 || slot === 17 ? 'repeat' : 'clamp-to-edge';
    samplers[slot] = device.createSampler({minFilter:'linear', magFilter:'linear',
      addressModeU:wrap, addressModeV:wrap, mipmapFilter:slot >= 7 ? 'linear' : 'nearest',
      compare:slot === 6 ? 'less-equal' : undefined});
  }
  const formats = [null,'rgba16float','depth32float','bgra8unorm','rgba8unorm','r8unorm','rgba16uint'];
  const pipelines = new Map(), buffers = new Map(), layers = new Map(), depthCache = new Map();
  const blend = {srcFactor:'one', dstFactor:'one'};
  function view({views,textures},[id, mip, layer]) {
    const key = `${id}:${mip}:${layer}`;
    if (!views.has(key)) views.set(key, textures.get(id).createView(mip < 0 ? {} : {
      dimension:'2d', baseMipLevel:mip, mipLevelCount:1, baseArrayLayer:layer, arrayLayerCount:1
    }));
    return views.get(key);
  }
  function pipeline(vertex, fragment, depth, additive, strip, format, hasDepth) {
    const key = JSON.stringify([vertex,fragment,depth,additive,strip,format,hasDepth]);
    if (!pipelines.has(key)) pipelines.set(key, device.createRenderPipeline({
      layout:'auto', vertex:{module, entryPoint:vertex},
      primitive:{topology:strip ? 'triangle-strip' : 'triangle-list'},
      fragment:fragment ? {module, entryPoint:fragment, targets:[{format,
        blend:additive ? {color:blend, alpha:blend} : undefined}]} : undefined,
      depthStencil:hasDepth ? {format:'depth32float', depthWriteEnabled:depth !== 0,
        depthCompare:['always','less','greater','always'][depth]} : undefined
    }));
    return pipelines.get(key);
  }
  async function execute(layer, commands, assets, update, camera) {
    const {profile,textures} = layer;
    const encoder = device.createCommandEncoder();
    const output = commands.at(-1)?.[0] === 'present' ? commands.at(-1)[1] : null;
    const used = new Set();
    function buffer(id) {
      const [kind,slot,offset,size,dynamic,block] = profile.buffers[id];
      const key = [kind,slot,block,offset,size].join(':');
      const fresh = !buffers.has(key);
      const type = kind === 'CAMERA' ? 'UNIFORM' : kind;
      if (fresh) buffers.set(key,{dynamic, resource:device.createBuffer({size,usage:GPUBufferUsage[type] | GPUBufferUsage.COPY_DST})});
      const {resource} = buffers.get(key);
      const editable = (camera && kind === 'CAMERA') || (dynamic && update && type === 'UNIFORM');
      if (!used.has(key) && (fresh || editable)) {
        let bytes = new Uint8Array(assets.get(block),offset,size);
        if (editable) {
          bytes = bytes.slice();
          const values = new Float32Array(bytes.buffer);
          update?.(slot, values);
          if (kind === 'CAMERA') camera.apply(values, profile.lenses[id]);
        }
        device.queue.writeBuffer(resource,0,bytes);
      }
      used.add(key);
      return resource;
    }
    let pass, format, hasDepth, depthKey, depthCommand, skip = false;
    let focusTarget, sharp;
    for (const command of commands) {
      if (skip) {
        if (command[0] === 'end') skip = false;
        continue;
      }
      const [op,...args] = command;
      if (op === 'texture') {
        const [id,width,height,layers,mipLevelCount,type] = args;
        if (id === profile.screen) continue;
        textures.set(id, device.createTexture({size:[width,height,layers],format:formats[type],mipLevelCount,
          usage:GPUTextureUsage.RENDER_ATTACHMENT | GPUTextureUsage.TEXTURE_BINDING |
            (type === 2 ? 0 : GPUTextureUsage.COPY_DST)}));
      } else if (op === 'upload') {
        const [id,offset,size,block] = args;
        const texture = textures.get(id);
        device.queue.writeTexture({texture}, new Uint8Array(assets.get(block),offset,size),
          {bytesPerRow:size/texture.height},[texture.width,texture.height]);
      } else if (op === 'pass') {
        const [color,depth,keep,clear,focusSource] = args;
        if (camera?.first && focusSource) {
          focusTarget = color[0];
          sharp = focusSource;
          skip = true;
          continue;
        }
        const screen = color[0] === output;
        format = screen ? display : textures.get(color[0])?.format;
        hasDepth = Boolean(depth[0]);
        depthCommand = null;
        if (hasDepth) {
          depthKey = depth.join(':');
          if (!color[0] && !keep && !update) {
            if (depthCache.get(depthKey) === command) {
              skip = true;
              continue;
            }
            depthCommand = command;
          }
          depthCache.delete(depthKey);
        }
        pass = encoder.beginRenderPass({
          colorAttachments:color[0] ? [{view:screen ? context.getCurrentTexture().createView() : view(layer,color),
            loadOp:'clear',storeOp:'store'}] : [],
          depthStencilAttachment:hasDepth ? {view:view(layer,depth),depthClearValue:clear,
            depthLoadOp:keep ? 'load' : 'clear',depthStoreOp:'store'} : undefined
        });
      } else if (op === 'draw') {
        const [vertex,fragment,depth,additive,strip,count,instances,first,indices,...bindings] = args;
        if (depthCommand && bindings.some(([,id]) => !id || profile.buffers[id][0] === 'CAMERA'))
          depthCommand = null;
        const program = pipeline(vertex,fragment,depth,additive,strip,format,hasDepth);
        pass.setPipeline(program);
        if (bindings.length) pass.setBindGroup(0,device.createBindGroup({layout:program.getBindGroupLayout(0),
          entries:bindings.map(([binding,id,target]) => ({binding,
            resource:id ? {buffer:buffer(id)} : target[0] ? view(layer,target[0] === focusTarget ? sharp : target) : samplers[binding]}))}));
        if (indices) {
          pass.setIndexBuffer(buffer(indices),'uint32');
          pass.drawIndexed(count,instances,first);
        } else pass.draw(count,instances,first);
      } else if (op === 'end') {
        pass.end();
        if (depthCommand) depthCache.set(depthKey,depthCommand);
      }
      else if (op !== 'present') throw Error(`未知绘制指令：${op}`);
    }
    device.queue.submit([encoder.finish()]);
    if (output) for (const [id,{resource,dynamic}] of buffers) {
      if (!used.has(id) && dynamic) {
        resource.destroy();
        buffers.delete(id);
      }
    }
    await device.queue.onSubmittedWorkDone();
  }
  async function prepare(profile) {
    const layer = {profile,textures:new Map(),views:new Map()};
    if (profile.sharedTextures) {
      const live = layers.get(scene.motion);
      for (const id of profile.sharedTextures) layer.textures.set(id,live.textures.get(id));
    }
    await execute(layer,profile.setup,await store.setup(profile));
    layers.set(profile,layer);
  }
  await prepare(scene.motion || scene);
  return async (profile,commands,assets,update,camera) => {
    if (!layers.has(profile)) await prepare(profile);
    if (canvas.width !== profile.width || canvas.height !== profile.height) {
      canvas.width = profile.width;
      canvas.height = profile.height;
    }
    const quality = $('quality');
    const label = profile.width >= 3840 ? '4K' : profile.width === 2560 ? '2K' : profile.width + ' PX';
    if (quality.querySelector('span').textContent !== label) {
      quality.querySelector('span').textContent = label;
      const target = profile === scene ? scene.motion : scene;
      quality.title = profile.width + ' × ' + profile.height + (target ? '，切换至 ' + target.width + ' × ' + target.height : '');
      quality.setAttribute('aria-label', quality.title);
    }
    await execute(layers.get(profile),commands,assets,update,camera);
  };
}
