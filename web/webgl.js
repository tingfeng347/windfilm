// Play the captured WebGPU passes on WebGL 2 using the offline-compiled stages.
function webGL(stages) {
  const gl = canvas.getContext('webgl2',{alpha:false,antialias:false,depth:false});
  if (!gl) throw new GraphicsError('当前浏览器无法启动 WebGPU 或 WebGL 2。');
  if (!(gl.getExtension('EXT_color_buffer_float') || gl.getExtension('EXT_color_buffer_half_float')))
    throw new GraphicsError('此设备不支持 WebGL 2 浮点渲染。');
  canvas.addEventListener('webglcontextlost',() => fail(new GraphicsError('WebGL 图形设备连接中断。')));
  const maxSize = gl.getParameter(gl.MAX_TEXTURE_SIZE);
  const samplers = new Map(), programs = new Map(), shaders = new Map();
  const fb = gl.createFramebuffer();
  gl.pixelStorei(gl.UNPACK_ALIGNMENT,1);
  gl.blendFunc(gl.ONE,gl.ONE);
  const formats = [null,gl.RGBA16F,gl.DEPTH_COMPONENT32F,gl.RGBA8,gl.RGBA8,gl.R8];
  const modes = [gl.ALWAYS,gl.LESS,gl.GREATER,gl.ALWAYS,gl.LESS];

  function shaderFailure(stage,log) {
    console.warn(stage,log);
    throw new GraphicsError('此设备无法编译场景所需的 WebGL 2 着色器。');
  }

  function texture(width,height,layers,levels,format) {
    if (Math.max(width,height) > maxSize) throw new GraphicsError('场景尺寸超过设备的纹理上限。');
    if (!format) throw Error('WebGL 2 不支持此纹理格式。');
    const target = layers > 1 ? gl.TEXTURE_2D_ARRAY : gl.TEXTURE_2D;
    const handle = gl.createTexture();
    gl.bindTexture(target,handle);
    if (layers > 1) gl.texStorage3D(target,levels,format,width,height,layers);
    else gl.texStorage2D(target,levels,format,width,height);
    return {handle,target,width,height,levels,format};
  }

  const packedSlots = new Set();
  for (const stage of Object.values(stages)) {
    for (const [slot,,kind] of Object.values(stage.textures)) {
      if (kind === 'uint') packedSlots.add(slot);
    }
  }

  function buffer(type,size,slot) {
    if (type === 'STORAGE') {
      // Keep packed normals and material words intact on integer uploads.
      const packed = packedSlots.has(slot);
      const Vector = packed ? Uint32Array : Float32Array;
      const format = packed ? gl.RGBA_INTEGER : gl.RGBA;
      const scalar = packed ? gl.UNSIGNED_INT : gl.FLOAT;
      const cells = size/16, width = Math.min(maxSize,4096,cells);
      const storage = texture(width,Math.ceil(cells/width),1,1,packed ? gl.RGBA32UI : gl.RGBA32F);
      return {storage, destroy:() => gl.deleteTexture(storage.handle), write(bytes) {
        gl.bindTexture(gl.TEXTURE_2D,storage.handle);
        const data = new Vector(bytes.buffer,bytes.byteOffset,size/4);
        const rows = Math.floor(cells/width);
        gl.texSubImage2D(gl.TEXTURE_2D,0,0,0,width,rows,format,scalar,data);
        if (cells % width)
          gl.texSubImage2D(gl.TEXTURE_2D,0,0,rows,cells%width,1,format,scalar,data,rows*width*4);
      }};
    }
    const target = type === 'INDEX' ? gl.ELEMENT_ARRAY_BUFFER : gl.UNIFORM_BUFFER;
    const handle = gl.createBuffer();
    return {handle,destroy:() => gl.deleteBuffer(handle),write(bytes) {
      gl.bindBuffer(target,handle);
      gl.bufferData(target,bytes,type === 'INDEX' ? gl.STATIC_DRAW : gl.DYNAMIC_DRAW);
    }};
  }

  function sampler(slot) {
    if (!samplers.has(slot)) {
      const s = gl.createSampler();
      const wrap = slot === 5 || slot === 17 ? gl.REPEAT : gl.CLAMP_TO_EDGE;
      gl.samplerParameteri(s,gl.TEXTURE_WRAP_S,wrap);
      gl.samplerParameteri(s,gl.TEXTURE_WRAP_T,wrap);
      gl.samplerParameteri(s,gl.TEXTURE_MAG_FILTER,slot ? gl.LINEAR : gl.NEAREST);
      gl.samplerParameteri(s,gl.TEXTURE_MIN_FILTER,!slot ? gl.NEAREST :
        slot >= 7 ? gl.LINEAR_MIPMAP_LINEAR : gl.LINEAR_MIPMAP_NEAREST);
      if (slot === 6) gl.samplerParameteri(s,gl.TEXTURE_COMPARE_MODE,gl.COMPARE_REF_TO_TEXTURE);
      samplers.set(slot,s);
    }
    return samplers.get(slot);
  }

  function shader(name,type) {
    if (!shaders.has(name)) {
      const handle = gl.createShader(type);
      gl.shaderSource(handle,name ? stages[name].code : '#version 300 es\nvoid main(){}');
      gl.compileShader(handle);
      if (!gl.getShaderParameter(handle,gl.COMPILE_STATUS)) shaderFailure(name,gl.getShaderInfoLog(handle));
      shaders.set(name,handle);
    }
    return shaders.get(name);
  }

  function pipeline(vertex,fragment) {
    const key = vertex + ':' + fragment;
    if (!programs.has(key)) {
      const program = gl.createProgram();
      gl.attachShader(program,shader(vertex,gl.VERTEX_SHADER));
      gl.attachShader(program,shader(fragment,gl.FRAGMENT_SHADER));
      gl.linkProgram(program);
      if (!gl.getProgramParameter(program,gl.LINK_STATUS)) shaderFailure(key,gl.getProgramInfoLog(program));
      gl.useProgram(program);
      const textures = [], blocks = new Map();
      for (const name of [vertex,fragment].filter(Boolean)) {
        for (const [symbol,slot] of Object.entries(stages[name].blocks)) {
          const index = gl.getUniformBlockIndex(program,symbol);
          if (index === gl.INVALID_INDEX) continue;
          if (!blocks.has(slot)) blocks.set(slot,blocks.size);
          gl.uniformBlockBinding(program,index,blocks.get(slot));
        }
        for (const [symbol,pair] of Object.entries(stages[name].textures)) {
          const location = gl.getUniformLocation(program,symbol);
          if (location === null) continue;
          gl.uniform1i(location,textures.length);
          textures.push(pair);
        }
      }
      programs.set(key,{program,textures,blocks});
    }
    return programs.get(key);
  }

  function attach(attachment,view) {
    const [t,level,layer] = view || [];
    if (t?.target === gl.TEXTURE_2D_ARRAY)
      gl.framebufferTextureLayer(gl.FRAMEBUFFER,attachment,t.handle,level,layer);
    else gl.framebufferTexture2D(gl.FRAMEBUFFER,attachment,gl.TEXTURE_2D,t?.handle || null,level || 0);
  }

  let output, present = false;
  return {
    texture:(width,height,layers,levels,type) => texture(width,height,layers,levels,formats[type]),
    buffer,
    upload(t,bytes) {
      gl.bindTexture(t.target,t.handle);
      gl.texSubImage2D(t.target,0,0,0,t.width,t.height,t.format === gl.R8 ? gl.RED : gl.RGBA,gl.UNSIGNED_BYTE,bytes);
    },
    begin() { gl.bindFramebuffer(gl.FRAMEBUFFER,fb); },
    pass(color,depth,keep,clear,screen) {
      if (screen) {
        if (output?.width !== canvas.width || output.height !== canvas.height) {
          if (output) gl.deleteTexture(output.handle);
          output = texture(canvas.width,canvas.height,1,1,gl.RGBA8);
        }
        color = [output,0,0];
        present = true;
      }
      const [t,level] = color || depth;
      gl.viewport(0,0,Math.max(1,t.width >> level),Math.max(1,t.height >> level));
      attach(gl.COLOR_ATTACHMENT0,color);
      attach(gl.DEPTH_ATTACHMENT,depth);
      gl.drawBuffers([color ? gl.COLOR_ATTACHMENT0 : gl.NONE]);
      if (depth && !keep) {
        gl.depthMask(true);
        gl.clearDepth(clear);
      }
      gl.clear((color ? gl.COLOR_BUFFER_BIT : 0) | (depth && !keep ? gl.DEPTH_BUFFER_BIT : 0));
    },
    draw([,vertex,fragment,depth,additive,strip,count,instances,first],indices,bindings) {
      const {program,textures,blocks} = pipeline(vertex,fragment);
      gl.useProgram(program);
      const slots = [];
      for (const binding of bindings) slots[binding[0]] = binding;
      for (const [slot,point] of blocks) gl.bindBufferBase(gl.UNIFORM_BUFFER,point,slots[slot][1].handle);
      textures.forEach(([slot,filter],unit) => {
        const [,storage,view] = slots[slot];
        const [t,level] = view || [storage.storage,-1];
        gl.activeTexture(gl.TEXTURE0+unit);
        gl.bindTexture(t.target,t.handle);
        if (t.levels > 1) {
          gl.texParameteri(t.target,gl.TEXTURE_BASE_LEVEL,Math.max(0,level));
          gl.texParameteri(t.target,gl.TEXTURE_MAX_LEVEL,level < 0 ? t.levels-1 : level);
        }
        gl.bindSampler(unit,sampler(filter));
      });
      if (depth) {
        gl.enable(gl.DEPTH_TEST);
        gl.depthMask(depth !== 4);
        gl.depthFunc(modes[depth]);
      } else gl.disable(gl.DEPTH_TEST);
      if (additive) gl.enable(gl.BLEND);
      else gl.disable(gl.BLEND);
      const mode = strip ? gl.TRIANGLE_STRIP : gl.TRIANGLES;
      if (indices) {
        gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER,indices.handle);
        gl.drawElementsInstanced(mode,count,gl.UNSIGNED_INT,first*4,instances);
      } else gl.drawArraysInstanced(mode,first,count,instances);
    },
    end() {
      if (present) {
        // Offscreen rows already match WebGPU. Only the display origin is inverted.
        const {width:w,height:h} = output;
        gl.bindFramebuffer(gl.DRAW_FRAMEBUFFER,null);
        gl.blitFramebuffer(0,0,w,h,0,h,w,0,gl.COLOR_BUFFER_BIT,gl.NEAREST);
        present = false;
      }
    },
    submit() {
      const error = gl.getError();
      if (error !== gl.NO_ERROR) throw new GraphicsError('WebGL 2 绘制失败 (' + error + ')。');
    }
  };
}
