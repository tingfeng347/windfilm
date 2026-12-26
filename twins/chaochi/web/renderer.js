// These functions use WindWorld's original webGPU / webGL draw contract. Each
// frame has its own camera, independent of the film timeline and survey clock.
class GraphicsError extends Error {}
let canvas = document.getElementById('stage')

const ChaochiRenderer = (() => {
  'use strict'
  function pixels(width,height,draw) {
    const c = document.createElement('canvas')
    c.width=width
    c.height=height
    const ctx=c.getContext('2d',{willReadFrequently:true})
    draw(ctx)
    return new Uint8Array(ctx.getImageData(0,0,width,height).data.buffer)
  }
  function ink(name) {
    return pixels(768,320,ctx=>{
      ctx.fillStyle='#f2e9d4'
      ctx.fillRect(0,0,768,320)
      ctx.strokeStyle='#42453e'
      ctx.lineWidth=6
      ctx.beginPath()
      ctx.roundRect(11,11,746,298,17)
      ctx.stroke()
      for(const x of [34,734])for(const y of [35,285]){
        ctx.fillStyle='#745c47'
        ctx.beginPath()
        ctx.arc(x,y,8,0,Math.PI*2)
        ctx.fill()
      }
      ctx.textAlign='center'
      ctx.textBaseline='middle'
      ctx.font='bold '+(name.length<3?220:188)+'px STKaiti,KaiTi,STSong,SimSun,serif'
      ctx.fillStyle='#1c2c2e'
      const advance=name.length<3?288:225
      ;[...name].forEach((letter,i)=>ctx.fillText(letter,384+(i-(name.length-1)/2)*advance,168))
    })
  }
  function grain() {
    const result=new Uint8Array(256*256*4)
    let x=52973
    for(let i=0;i<result.length;i++){
      x^=x<<13
      x^=x>>>17
      x^=x<<5
      result[i]=x>>>24
    }
    return result
  }
  async function unpack(name) {
    const text=document.getElementById('mesh-'+name).textContent
    const bytes=Uint8Array.fromBase64?Uint8Array.fromBase64(text):Uint8Array.from(atob(text),c=>c.charCodeAt(0))
    const stream=new Blob([bytes]).stream().pipeThrough(new DecompressionStream('gzip'))
    const raw=await new Response(stream).arrayBuffer()
    const [nv,ni]=new Uint32Array(raw,0,2)
    if(raw.byteLength!==8+nv*32+ni*4||ni%3) throw Error('三维资源长度不正确 '+name)
    return {nv,ni,raw}
  }

  async function open(scene,mode,invalidate,report) {
    if(mode==='none') throw new GraphicsError('当前使用资料核对模式')
    let gpu=null,api,disposed=false
    const failure=error=>{if(!disposed)report(error)}
    if(!('DecompressionStream' in window))throw new GraphicsError('浏览器未支持三维资源解压')
    if(mode!=='webgl2'){
      try {
        gpu=await requestDevice()
        if(gpu)api=await webGPU(scene,gpu)
      } catch(error) {
        console.warn('WebGPU 初始化失败，改试 WebGL 2',error)
        gpu?.destroy()
        gpu=null
      }
    }
    if(!api){
      // A canvas that has acquired a GPU context cannot acquire another type.
      if(canvas.getContext('webgl2',{alpha:false,antialias:false,depth:false})===null){
        const next=canvas.cloneNode(false)
        canvas.replaceWith(next)
        canvas=next
      }
      api=legacy(canvas,failure,scene.stages)
    }
    if(gpu){
      gpu.lost.then(info=>failure(new GraphicsError(info.message||'图形设备已断开')))
      gpu.addEventListener('uncapturederror',e=>failure(e.error))
    }
    const context=gpu?null:canvas.getContext('webgl2')
    const destroy=t=>{if(t)gpu?t.texture.destroy():context.deleteTexture(t.handle)}
    const buf=(kind,data)=>{
      const handle=api.buffer(kind,data.byteLength)
      handle.write(data)
      return handle
    }
    const uniform=length=>api.buffer('UNIFORM',length*4)
    const texture=(w,h,depth=false)=>api.texture(w,h,1,1,depth?2:4)
    const tile=t=>[t,0,0]
    const tex=(slot,t)=>[slot,null,tile(t)]
    const meshes=new Map(),loading=new Map()
    async function load(id) {
      const {nv,ni,raw}=await unpack(id)
      if(!ni||disposed) return null
      const site=scene.stations.find(s=>id===s.id||id===s.id+'-afloat')
      if(site)ChaochiCamera.cover(site,{raw,nv,ni},id===site.id?0:4.3)
      const vb=buf('STORAGE',new Uint8Array(raw,8,nv*32))
      const ib=buf('INDEX',new Uint8Array(raw,8+nv*32))
      return {vb,ib,count:ni}
    }
    function prepare(key) {
      if(!loading.has(key)){
        const task=load(key).then(mesh=>{
          meshes.set(key,mesh)
          invalidate()
          return mesh
        }).catch(failure)
        loading.set(key,task)
      }
      return loading.get(key)
    }
    const shadowMap=texture(2048,2048,true)
    const noise=texture(256,256),sign=texture(768,320),blank=texture(768,320)
    let blankLabel
    api.upload(noise,grain())
    let symbols=texture(1,1),iconRef=null,signId=null
    const uniforms=Array.from({length:7},()=>uniform(32))
    const optics=uniform(108),blurX=uniform(4),blurY=uniform(4)
    let targets={},targetKey='',shadowKey='',sceneKey='',blurKey='',lastSeconds=-1
    let first=true
    const submitted=[]
    const prepareStation=id=>Promise.all([prepare(id),prepare(id+'-afloat')])
    function resize(opt) {
      const scale=opt.scale/100
      const dpr=Math.min(window.devicePixelRatio||1,2,Math.sqrt(4200000/(innerWidth*innerHeight)),
        8192/(Math.max(1,scale)*Math.max(innerWidth,innerHeight)))
      const w=Math.max(2,Math.round(innerWidth*dpr)),h=Math.max(2,Math.round(innerHeight*dpr))
      const size=[w,h,scale].join()
      if(size!==targetKey){
        targetKey=size
        sceneKey=''
        if(canvas.width!==w)canvas.width=w
        if(canvas.height!==h)canvas.height=h
        const dims=[Math.max(2,Math.round(w*scale)),Math.max(2,Math.round(h*scale))]
        const mirror=dims.map(v=>Math.max(1,Math.ceil(v*.52)))
        const soft=[Math.ceil(w/3),Math.ceil(h/3)]
        Object.values(targets).forEach(destroy)
        targets={opaque:texture(...dims),screen:texture(...dims),depth:texture(...dims,true),
          mirror:texture(...mirror),reflectionDepth:texture(...mirror,true),
          left:texture(...soft),soft:texture(...soft)}
      }
      return dpr
    }
    function draw(vs,fs,z,bindings,mesh=null,ranges=null) {
      const single=(first,count)=>api.draw([0,vs,fs,z,false,false,count,1,first],mesh?.ib||null,bindings)
      if(ranges)for(const [start,length] of ranges)single(start,length)
      else single(0,mesh?.count||3)
    }
    function land(pose,site,dist) {
      if(dist>17500)return null
      const out=[]
      // Tile bounds include high terrain, buildings and the simplified footprint.
      const c=Math.cos(site.yaw),s=Math.sin(site.yaw)
      const limit=Math.min(45000,14500+dist*1.9)
      const cone=Math.cos(Math.atan(pose.tan*Math.hypot(1,pose.aspect))+.011)
      const [x,y,z]=pose.eye,[ax,ay,az]=pose.ahead
      for(const [wx,wz,start,count] of scene.tiles) {
        const east=wx-site.x,south=wz-site.z
        const dx=east*c-south*s-x,dz=east*s+south*c-z,dy=530-y
        const d=Math.hypot(dx,dy,dz)
        if(d>limit||dx*ax+dy*ay+dz*az<d*cone-2440)continue
        const last=out[out.length-1]
        if(last&&last[0]+last[1]===start)last[1]+=count
        else out.push([start,count])
      }
      return out
    }
    let revision=0
    async function render(pose,site,row,opt,dock,seconds) {
      if(disposed)return
      const ratio=resize(opt)
      const {depth,opaque,screen,mirror,reflectionDepth,left,soft}=targets
      const inside=Math.hypot(...pose.eye)
      const local=inside<2450
      const visible=local&&meshes.has(site.id)&&meshes.has(site.id+'-afloat')
      if(local&&!visible)prepareStation(site.id)
      if(signId!==site.id){
        signId=site.id
        api.upload(sign,ink(site.name))
      }
      const numeric=!row.missing&&row.value>=-1&&row.value<=4.30
      const label=row.unavailable?'未收录':row.missing?'缺测':'超量程'
      if(!numeric&&label!==blankLabel){
        api.upload(blank,ink(label))
        blankLabel=label
      }
      const water=numeric&&inside<2600?row.value:0
      const shadow=visible&&inside<169
      const reflect=inside<380
      const high=pose.relief
      const glint=pose.sun
      const common=[...pose.eye,pose.tan,...pose.right,pose.aspect,...pose.up,pose.near,
        ...pose.ahead,seconds,site.x,site.z,Math.cos(site.yaw),Math.sin(site.yaw),
        ...glint,water,+numeric,1+high*2.25,high]
      const floatKey=[...common.slice(0,15),...common.slice(16),site.id,visible,numeric?'':label].join()
      const needsScene=sceneKey!==floatKey
      const waterChanged=needsScene||lastSeconds!==seconds
      if(waterChanged)uniforms[6].write(new Float32Array([...common,0,0,+shadow,36,+reflect]))
      if(needsScene) {
        for(let j=0;j<6;j++) {
          const frame=new Float32Array([...common,+(j>2),j%3,+shadow,36,+reflect])
          uniforms[j].write(frame)
        }
      }
      const future=dock.symbols
      if(future&&iconRef!==future){
        iconRef=future
        destroy(symbols)
        symbols=texture(future.width,future.height)
        api.upload(symbols,future.bytes)
      }
      const controls=new Float32Array(108)
      const count=Math.min(16,dock.areas.length)
      controls.set([innerWidth,innerHeight,ratio,count,...dock.hand,dock.pressure,dock.speed,
        opt.transparency/100,opt.blur,opt.refraction/75,opt.roundness/100,...dock.lens,dock.stretch,0,0,0])
      controls.set(dock.areas.slice(0,count).flat(),20)
      controls.set(dock.surfaces,84)
      optics.write(controls)
      const blurSize=Math.max(1.15,opt.blur*.61)
      blurX.write(new Float32Array([blurSize/innerWidth,0,0,0]))
      blurY.write(new Float32Array([0,blurSize/innerHeight,0,0]))
      api.begin()
      if(needsScene){
        const segments=land(pose,site,inside)
        const detail=[[0,site.id],[1,site.id+'-afloat'],[0,'staff']]
        const objects=visible?(numeric?detail:[[0,site.id],[0,'blank']]):[]
        const cast=shadow?[site.id,water,numeric].join():'off'
        if(cast!==shadowKey){
          shadowKey=cast
          api.pass(null,tile(shadowMap),false,1,false)
          if(shadow)for(const [group,key] of objects){
            const mesh=meshes.get(key)
            if(mesh)draw('shadowVS','',1,[[0,uniforms[group]],[1,mesh.vb]],mesh)
          }
          api.end()
        }
        const material=[tex(2,noise),tex(3,sign),[4],[5],[6],tex(8,shadowMap)]
        function scenery(reflected) {
          const index=reflected?3:0
          api.pass(tile(reflected?mirror:opaque),tile(reflected?reflectionDepth:depth),false,0,false)
          const sky=[[0,uniforms[index]],tex(2,noise),[5]]
          if(reflected)draw('quadVS','skyFS',0,sky)
          const geo=(group,key,subset)=>{
            const mesh=meshes.get(key)
            if(!mesh)return
            const surfaces=key==='blank'?[material[0],tex(3,blank),...material.slice(2)]:material
            draw('geometryVS','geometryFS',2,[[0,uniforms[group+index]],[1,mesh.vb],...surfaces],mesh,subset)
          }
          geo(2,'region',segments)
          for(const [group,key] of objects)geo(group,key)
          api.end()
        }
        if(reflect)scenery(true)
        scenery(false)
        sceneKey=floatKey
        revision++
      }
      if(waterChanged) {
        lastSeconds=seconds
        api.pass(tile(screen),null,false,0,false)
        draw('quadVS','seaFS',0,[[0,uniforms[6]],tex(2,noise),[4],[5],[6],tex(8,shadowMap),
          tex(9,mirror),tex(15,opaque),tex(16,depth)])
        api.end()
      }
      if(waterChanged||blurKey!==blurSize){
        blurKey=blurSize
        for(const [source,target,step] of [[screen,left,blurX],[left,soft,blurY]]){
          api.pass(tile(target),null,false,0,false)
          draw('quadVS','gaussianFS',0,[[4],tex(11,source),[14,step]])
          api.end()
        }
      }
      api.pass(tile(screen),null,false,0,true)
      draw('quadVS','compositeFS',0,[[4],[10,optics],tex(11,screen),tex(12,symbols),tex(13,soft)])
      api.end()
      const completion=api.submit()
      // Keep at most two GPU submissions in flight. Synchronising every
      // draw with the display clock makes short pointer gestures stutter.
      if(first&&completion)await completion
      else if(completion){
        submitted.push(completion.catch(failure))
        if(submitted.length>=2)await submitted.shift()
      }
      first=false
      if(disposed)return
      const identity=[site.id,row.time,row.cm,!!row.stale,visible].join(':')
      if(canvas.dataset.observation!==identity){
        canvas.dataset.observation=identity
        canvas.dataset.water=visible&&numeric?water.toFixed(2):''
        canvas.dataset.station=site.id
        canvas.dataset.geometry=visible?'pier':'region'
        canvas.dataset.update=String(revision)
      }
    }
    await Promise.all([prepare('region'),prepare('staff'),prepare('blank')])
    return {render,prepareStation,backend:gpu?'webgpu':'webgl2',dispose(){
      disposed=true
      gpu?.destroy()
      if(context)context.getExtension('WEBGL_lose_context')?.loseContext()
    }}
  }
  return {open,pixels}
})()
