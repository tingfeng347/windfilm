async function requestDevice() {
  if (!navigator.gpu) return null;
  for (const options of [{powerPreference:'high-performance'}, {}, {powerPreference:'low-power'}]) {
    try {
      const adapter = await navigator.gpu.requestAdapter(options);
      if (adapter) return await adapter.requestDevice();
    } catch (error) {
      console.warn(error);
    }
  }
  return null;
}

async function webGPU(scene, device) {
  const context = canvas.getContext('webgpu');
  const display = navigator.gpu.getPreferredCanvasFormat();
  if (!context) throw Error('浏览器无法创建 WebGPU 画布。');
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
  const pipelines = new Map();
  const blend = {srcFactor:'one', dstFactor:'one'};
  function view({texture, views}, mip, layer) {
    const key = mip + ':' + layer;
    if (!views.has(key)) views.set(key, texture.createView(mip < 0 ? {} : {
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
  let encoder, pass, format, hasDepth;
  return {
    buffer(type, size) {
      const resource = device.createBuffer({size,usage:GPUBufferUsage[type] | GPUBufferUsage.COPY_DST});
      return {resource, write:bytes => device.queue.writeBuffer(resource,0,bytes),
        destroy:() => resource.destroy()};
    },
    texture(width,height,layers,mipLevelCount,type) {
      const texture = device.createTexture({size:[width,height,layers],format:formats[type],mipLevelCount,
        usage:GPUTextureUsage.RENDER_ATTACHMENT | GPUTextureUsage.TEXTURE_BINDING |
          (type === 2 ? 0 : GPUTextureUsage.COPY_DST)});
      return {texture, views:new Map()};
    },
    upload({texture},bytes) {
      device.queue.writeTexture({texture}, bytes, {bytesPerRow:bytes.length/texture.height},
        [texture.width,texture.height]);
    },
    begin() { encoder = device.createCommandEncoder(); },
    pass(color,depth,keep,clear,screen) {
      hasDepth = Boolean(depth);
      format = screen ? display : color?.[0].texture.format;
      pass = encoder.beginRenderPass({
        colorAttachments:color ? [{view:screen ? context.getCurrentTexture().createView() : view(...color),
          loadOp:'clear',storeOp:'store'}] : [],
        depthStencilAttachment:depth ? {view:view(...depth),depthClearValue:clear,
          depthLoadOp:keep ? 'load' : 'clear',depthStoreOp:'store'} : undefined
      });
    },
    draw([,vertex,fragment,depth,additive,strip,count,instances,first],indices,bindings) {
      const program = pipeline(vertex,fragment,depth,additive,strip,format,hasDepth);
      pass.setPipeline(program);
      if (bindings.length) pass.setBindGroup(0,device.createBindGroup({layout:program.getBindGroupLayout(0),
        entries:bindings.map(([binding,buffer,target]) => ({binding,
          resource:buffer ? {buffer:buffer.resource} : target ? view(...target) : samplers[binding]}))}));
      if (indices) {
        pass.setIndexBuffer(indices.resource,'uint32');
        pass.drawIndexed(count,instances,first);
      } else pass.draw(count,instances,first);
    },
    end() { pass.end(); },
    submit() {
      device.queue.submit([encoder.finish()]);
      return device.queue.onSubmittedWorkDone();
    }
  };
}
