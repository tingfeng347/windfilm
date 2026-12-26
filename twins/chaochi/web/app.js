// One published view drives the table, map, comparison, provenance and GPU.
// Receipt, archive selection and ambient time deliberately have separate clocks.
;(()=>{
  const $=id=>document.getElementById(id)
  const {clock,date,parse,view:project,STALE_MS}=ChaochiData
  const scene=JSON.parse($('scene-data').textContent)
  const {stations,sources}=scene
  const history=scene.history.map(raw=>parse(stations,raw))
  const settings=$('preferences-button')
  const transport=$('transport')
  const query=new URLSearchParams(location.search)
  const requested=query.get('backend')
  const data={id:'tai_o',a:'qby',b:'tai_o',archive:2,at:null,kind:'history',liveIndex:0,pinned:[]}
  let network={enabled:false,error:null,snapshots:[],lastSuccess:null}
  let model,driver,prefs,appearance,panel,markers,dock,camera
  let expire,toastTimer,awaiting=true,unseen=false,seen='',attempt=0
  let raf=0,running=false,dirty=true,lastTime=0,clockwork=0,ambient=0
  let layoutDirty=true
  function toast(text) {
    clearTimeout(toastTimer)
    $('toast').textContent=text
    toastTimer=setTimeout(()=>$('toast').textContent='',3300)
  }
  function invalidate() {
    dirty=true
    clearTimeout(ambient)
    if(!raf&&!running&&!document.hidden)raf=requestAnimationFrame(paint)
  }
  function layout() {
    layoutDirty=true
    invalidate()
  }
  function status() {
    const s=network,msg=$('notice'),following=data.kind==='follow'
    panel.network(s,following)
    msg.hidden=!s.enabled
    if(!s.enabled)return
    msg.classList.toggle('alert',!!s.error||following&&model.view.stats.stale>0)
    if(s.error)msg.textContent=s.error+(s.lastSuccess?' · 上次成功 '+clock(s.lastSuccess):' · 当前显示历史')
    else if(!s.snapshots.length)msg.textContent='正在连接天文台 · 当前显示历史'
    else if(!following)msg.textContent=(unseen?'新观测已到 · ':'')+'返回最新观测'
    else {
      const n=model.view.stats.stale
      msg.textContent=(n?n+' 站已过期 · ':'')+'最近成功取数 '+ChaochiPanel.received(s.lastSuccess).slice(11)
    }
    msg.title='查看时间与同步状态'
  }
  function update() {
    const {kind,a,b,id,at}=data
    const archive=kind==='history',following=kind==='follow'
    const feeds=archive?history:following?network.snapshots:data.pinned
    const index=archive?data.archive:following?feeds.length-1:data.liveIndex
    const now=Date.now()
    const view=project(stations,feeds,{a,b,index,at,now,sources})
    const {stats,snapshot,comparison}=view
    const stamp=snapshot.version??snapshot.receivedAt
    const mode=archive?'历史回看':following?'最新观测':'联网回看'
    const title=mode+' · '+date(stamp)+' '+(archive?'档案 ':'接收 ')+clock(stamp)
    const failNote=following&&network.error&&network.lastSuccess?'取数失败，沿用上次快照。最近成功取数 '+
      ChaochiPanel.received(network.lastSuccess)+'。\n':''
    model={view,id,a,b,history:archive,index,label:title,summary:failNote+view.summary}
    $('mode').textContent=following?'最新 · 接收':archive?mode:'回看 · 接收'
    $('day').textContent=date(stamp).replaceAll('-','.')
    $('edition').textContent=clock(stamp)
    $('edition').dateTime=stamp
    $('when').ariaLabel=title+'，查看资料版本'
    $('counts').replaceChildren()
    for(const [n,t] of [[stats.total,'站'],[stats.valid,'有值'],[stats.aligned,'同刻'],[stats.offTime,'异时'],[stats.missing,'缺测']]){
      const pair=document.createElement('span')
      const num=document.createElement('b')
      num.textContent=n
      pair.append(num,t)
      $('counts').append(pair)
    }
    $('counts').ariaLabel='七站概况，'+$('counts').textContent+'，查看列表'
    $('compare-pair').textContent=comparison.a.name+' / '+comparison.b.name
    $('decision').textContent=comparison.label
    $('compare').dataset.status=comparison.status
    $('compare').ariaLabel='同刻核对，'+comparison.a.name+' '+clock(comparison.a.time)+'，'+
      comparison.b.name+' '+clock(comparison.b.time)+'，'+comparison.label
    $('version-label').textContent=at!==null?'共同 '+clock(at):(archive?'档案 ':'接收 ')+clock(stamp)
    $('transport').title=title
    $('dots').replaceChildren()
    for(let i=0;i<Math.min(feeds.length,7);i++) {
      const dot=document.createElement('i')
      if(i===Math.min(index,6))dot.className='current'
      $('dots').append(dot)
    }
    $('prev').disabled=index===0
    $('next').disabled=following||archive&&index===feeds.length-1
    document.body.dataset.edition=stamp
    document.body.dataset.mode=kind
    document.body.dataset.focus=id
    document.body.dataset.at=at??''
    panel.update(model)
    markers.update(model)
    camera.measure(id,reading(id))
    status()
    clearTimeout(expire)
    if(!archive&&at===null) {
      const dates=view.rows.filter(row=>!row.stale&&!row.missing).map(row=>row.time+STALE_MS+1)
      if(dates.length)expire=setTimeout(update,Math.max(1,Math.min(...dates)-Date.now()))
    }
    layout()
  }
  function reading(id) {
    const r=model.view.byId[id]
    return r.missing||r.value< -1||r.value>4.30?null:r.value
  }
  function service(state) {
    network=state
    const record=state.snapshots.at(-1)
    if(record) {
      if(awaiting){
        data.kind='follow'
        awaiting=false
      }
      if(data.kind==='follow')unseen=false
      else if(record.receivedAt!==seen&&seen!=='')unseen=true
      seen=record.receivedAt
    }
    if(data.kind==='follow')update()
    else {status();layout()}
  }
  function historyAt(index) {
    if(index<0||index>=history.length)return
    data.archive=index
    data.kind='history'
    awaiting=false
    unseen=false
    data.at=null
    update()
  }
  function latest() {
    if(!network.snapshots.length)return
    data.kind='follow'
    data.at=null
    data.pinned=[]
    awaiting=unseen=false
    update()
    live.refresh()
  }
  function pin() {
    if(data.kind==='follow'){
      data.pinned=network.snapshots.slice()
      data.liveIndex=data.pinned.length-1
      data.kind='review'
    }
  }
  function step(dir) {
    if(data.kind==='history')return historyAt(data.archive+dir)
    if(data.kind==='follow'&&dir>0)return
    if(dir<0&&model.index===0)return
    pin()
    if(data.liveIndex+dir>=data.pinned.length)return latest()
    data.liveIndex+=dir
    data.at=null
    update()
  }
  function align(at) {
    if(at!==null)pin()
    data.at=at
    update()
  }
  function pair(a,b) {
    if(a===b)return
    const swap=a===data.b&&b===data.a
    const id=swap?data.id:a!==data.a?a:b
    data.a=a
    data.b=b
    if(!swap)data.at=null
    focus(id)
  }
  function focus(id) {
    const changed=data.id!==id
    data.id=id
    if(changed&&id!==data.a&&id!==data.b) {
      data.b=id
      data.at=null
    }
    update()
    if(changed)fly(camera.mode,id,false)
  }
  function visit(id) {
    const mode=camera.mode||1
    data.id=id
    if(id!==data.a&&id!==data.b){
      data.b=id
      data.at=null
    }
    update()
    fly(mode,id,true)
  }
  function fly(index,id=data.id,close=true) {
    if(document.body.classList.contains('table-only')){
      panel.display('detail',$('stats'))
      return
    }
    if(close)panel.close()
    if(index&&driver)driver.prepareStation(id)
    camera.set(index,id,reading(id),prefs.motion)
    dock.select(index)
    document.body.dataset.view=String(index)
    if(close)canvas.focus({preventScroll:true})
    layout()
  }
  async function paint(now) {
    raf=0
    if(document.hidden||running)return
    dirty=false
    running=true
    let moving=false
    const current=driver
    try {
      const position=camera.tick(now,prefs.motion)
      const changed=markers.render(position,camera.moving)
      if(changed||layoutDirty){
        dock.refresh()
        layoutDirty=false
      }
      const lens=dock.tick(now,prefs)
      if(prefs.ambience)clockwork+=Math.min(.1,Math.max(0,(now-lastTime)/1000))
      lastTime=now
      moving=position.moving||lens.active
      if(camera.moving)document.body.dataset.flight='true'
      else if(document.body.dataset.flight!=='false')document.body.dataset.flight='false'
      if(current) {
        const row=model.view.byId[position.site.id]
        await current.render(position.basis,position.site,row,prefs,lens,clockwork)
        if(current===driver && !document.body.classList.contains('render')){
          document.body.classList.add('render')
          $('loading').hidden=true
          document.body.dataset.backend=current.backend
          $('graphics').textContent=(current.backend==='webgpu'?'WebGPU':'WebGL 2')+' · '+canvas.width+' × '+canvas.height
        }
      }
    }catch(error){if(current===driver)recover(error)}
    finally {
      running=false
      if(dirty||moving)invalidate()
      else if(driver&&prefs.ambience&&!document.hidden)
        ambient=setTimeout(invalidate,Math.max(0,1000/24-(performance.now()-now)-7))
    }
  }
  function resetCanvas() {
    const old=canvas
    canvas=old.cloneNode(false)
    old.replaceWith(canvas)
  }
  async function launch(backend=requested) {
    const token=++attempt
    $('loading').hidden=false
    $('fallback').hidden=true
    document.body.classList.remove('table-only','render')
    try{
      const ready=await ChaochiRenderer.open(scene,backend,invalidate,error=>{
        if(token===attempt)recover(error,backend)
      })
      if(token!==attempt){ready.dispose();return}
      driver=ready
      camera.bind(canvas)
      driver.prepareStation(data.id)
      dock.layout()
      invalidate()
    }catch(error){if(token===attempt)recover(error,backend)}
  }
  function recover(error,backend) {
    const previous=driver?.backend||backend
    attempt++
    driver?.dispose()
    driver=null
    document.body.classList.remove('render')
    resetCanvas()
    if(previous!=='webgl2'&&previous!=='none'){
      console.warn('三维设备切换',error)
      launch('webgl2')
      return
    }
    if(previous!=='none')console.warn('三维不可用',error)
    $('loading').hidden=true
    $('fallback').hidden=false
    $('fallback').querySelector('span').textContent=previous==='none'?'当前处于资料核对模式':'三维不可用，仍可核对七站资料。'
    $('graphics').textContent='资料核对模式 · 未启用三维'
    document.body.dataset.backend='table'
    document.body.classList.add('table-only')
    panel.display('stations')
    invalidate()
  }
  function commands() {
    $('retry').onclick=()=>{panel.close();launch('auto')}
    $('prev').onclick=()=>step(-1)
    $('next').onclick=()=>step(1)
    $('screen').hidden=!document.fullscreenEnabled
    $('screen').onclick=async()=>{
      try{
        if(!document.fullscreenElement)await document.documentElement.requestFullscreen()
        else await document.exitFullscreen()
      }catch{toast('当前窗口不允许进入全屏')}
    }
    document.addEventListener('fullscreenchange',()=>{
      $('screen').ariaLabel=document.fullscreenElement?'退出全屏':'全屏'
    })
    document.addEventListener('pointerdown',e=>{
      if(!e.target.closest('.sheet,#when,#versions,#notice,#counts,#compare,#badge,#place-button,#stats,#transport,#dock,#preferences'))
        panel.close()
    })
    document.addEventListener('keydown',e=>{
      if(e.defaultPrevented||e.altKey||e.metaKey||e.ctrlKey||e.isComposing)return
      if(e.key==='Escape'){panel.close(true);camera.clear();return}
      if(e.target.closest('input,textarea,select,#preferences,.cc-trend'))return
      if(e.key==='ArrowLeft'||e.key==='ArrowRight'){
        e.preventDefault()
        step(e.key==='ArrowLeft'?-1:1)
      }else if(document.body.classList.contains('table-only'))return
      else if((e.key==='PageUp'||e.key==='PageDown')&&!panel.shown&&!e.repeat){
        e.preventDefault()
        const i=stations.findIndex(s=>s.id===data.id)
        visit(stations[(i+(e.key==='PageUp'?6:1))%7].id)
      }else if(/^[1-5]$/.test(e.key)&&!e.repeat){
        e.preventDefault()
        fly(Number(e.key)-1)
      }else if('wasd'.includes(e.key.toLowerCase())&&e.key.length===1&&!panel.shown){
        e.preventDefault()
        if(!e.repeat)camera.drive(e.key.toLowerCase(),true)
      }else if(['+','=','-'].includes(e.key)&&!panel.shown){
        e.preventDefault()
        camera.zoom(e.key==='-'?1.12:.89)
      }
    })
    document.addEventListener('keyup',e=>{
      if(/^[wasd]$/i.test(e.key))camera.drive(e.key.toLowerCase(),false)
    })
    addEventListener('blur',()=>camera.clear())
    for(const b of document.querySelectorAll('[data-step]')){
      const key=b.dataset.step
      b.onpointerdown=e=>{e.preventDefault();b.setPointerCapture(e.pointerId);camera.drive(key,true)}
      b.onpointerup=b.onpointercancel=b.onlostpointercapture=()=>camera.drive(key,false)
      b.onclick=e=>{if(!e.detail){camera.drive(key,true);setTimeout(()=>camera.drive(key,false),137)}}
    }
    addEventListener('resize',()=>{
      camera.resize()
      dock.layout()
      $('graphics').textContent=driver?(driver.backend==='webgpu'?'WebGPU':'WebGL 2'):'资料核对模式'
      layout()
    })
    document.addEventListener('visibilitychange',()=>{
      if(document.hidden){
        camera.clear()
        cancelAnimationFrame(raf)
        raf=0
        clearTimeout(ambient)
      }else update()
    })
    addEventListener('pagehide',e=>{if(!e.persisted)live.stop()})
  }
  camera=ChaochiCamera.create(scene,invalidate,()=>$('compare').getBoundingClientRect().top)
  markers=ChaochiMarkers.mount(stations,visit)
  dock=ChaochiDock.mount($('dock'),index=>fly(index),invalidate)
  panel=ChaochiPanel.mount(scene,{select:focus,visit,pair,align,archive:historyAt,latest,
    refresh:()=>live.refresh(),beforeOpen:()=>{appearance?.show(false);camera.clear()},layout})
  appearance=ChaochiPreferences.mount(settings,opt=>{
    prefs=opt
    layout()
  },{onOpen:()=>{panel.close();camera.clear()}})
  // Layout can change without input (new records, disclosure, resize, or
  // closing settings while ambient rendering is paused).
  const surfaces=new ResizeObserver(layout)
  for(const el of document.querySelectorAll('.sheet,#preferences,#notice,#toast'))surfaces.observe(el)
  // A review link may name an existing view or edition, never a remote
  // endpoint, a measurement or an arbitrary asset.
  const initial=stations.find(s=>s.id===query.get('site'))
  const edition=scene.history.findIndex(r=>r.file===query.get('archive')+'.csv')
  const view=['overview','aerial','walk','reverse','gauge'].indexOf(query.get('view'))
  if(initial){
    data.id=initial.id
    if(data.id!==data.a)data.b=data.id
  }
  if(edition>=0){data.archive=edition;awaiting=false}
  const start=initial&&view>0?view:0
  document.body.dataset.view=String(start)
  commands()
  update()
  if(start){
    camera.set(start,initial.id,reading(data.id),false)
    dock.select(start,false)
  }
  const live=ChaochiSync.start(stations,service)
  launch()
})()
