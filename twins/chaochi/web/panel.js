const ChaochiPanel=(()=>{
  'use strict'
  const $=id=>document.getElementById(id)
  const {clock,date}=ChaochiData
  const shortTime=t=>date(t)+' '+clock(t)
  const received=t=>shortTime(t)+':'+new Date(t).toISOString().slice(17,19)
  const value=row=>row.unavailable?'无记录':row.missing?'缺测':row.value.toFixed(2)
  const status=row=>row.unavailable?'无记录':row.missing?'缺测':row.stale?'已过期':row.offTime?'异时':'同刻'
  function item(parent,tag,text) {
    const el=document.createElement(tag)
    el.textContent=text
    parent.append(el)
    return el
  }
  function link(parent,label,url) {
    const a=item(parent,'a',label)
    a.href=url
    a.target='_blank'
    a.rel='noopener noreferrer'
    return a
  }
  function download(name,mime,text) {
    const blob=new Blob([text],{type:mime+';charset=utf-8'})
    const a=document.createElement('a')
    a.download=name
    a.href=URL.createObjectURL(blob)
    document.body.append(a)
    a.click()
    a.remove()
    setTimeout(()=>URL.revokeObjectURL(a.href),2000)
  }
  function attribution({sources,geography:g}) {
    const div=$('credits'),{tides:t,coordinates:c}=sources
    const section=(title,body)=>{
      item(div,'h3',title)
      return item(div,'p',body)
    }
    const detail=(title,body,data)=>{
      const el=section(title,body)
      el.append(document.createElement('br'))
      for(const [text,url] of data)link(el,text,url)
    }
    item(div,'p',g.note)
    detail('观测记录',t.credit+'。历史版本清单于 '+received(t.versions.receivedAt)+' 获取。原始行的获取时刻见溯源。',[
      ['资料目录',t.catalog],['版本清单',t.versions.url],['字段说明',t.layout],['使用条款',t.terms]])
    detail('站点坐标',c.credit+'，'+c.crs+'。获取于 '+received(c.receivedAt)+'。',[
      ['原始图层',c.url],['使用条款',c.terms]])
    detail('地形和建筑',g.credit+' 地形于 '+received(g.terrain.receivedAt)+' 获取，楼宇于 '+received(g.buildings.receivedAt)+' 获取。',[
      ['地形',g.terrain.about],['楼宇',g.buildings.about],['测站外形参考','https://www.hko.gov.hk/en/tide/tide_station_photos.html']])
    detail('航道参照',g.channel.note,[['香港路政署 · 青马大桥',g.channel.bridge],['香港民航处 · 机场资料',g.channel.airport],['地形使用条款',g.terms[0]],['空间资料条款',g.terms[1]]])
    detail('地貌远景',g.horizon.credit+'，获取于 '+received(g.horizon.tiles.at(-1).receivedAt)+'。',[
      ['资料来源',g.horizon.url],['归属',g.horizon.terms]])
    item(div,'p',sources.rights+sources.notice)
  }

  function mount(scene,actions) {
    const sheet=$('sheet'),timeline=$('timeline'),menu=$('stations-menu')
    const pages=[...$('pages').querySelectorAll('button')]
    const names={stations:'七站读数',pair:'同刻核对',detail:'观测溯源',handover:'交接摘要',about:'使用与来源'}
    const pairs=['station-a','station-b']
    let model=null,zoom=false,reading=null,tab='stations',returnTo=null
    let changed=false
    attribution(scene)
    function close(focus=false) {
      const active=!sheet.hidden||!timeline.hidden||!menu.hidden
      sheet.hidden=timeline.hidden=menu.hidden=true
      $('place-button').setAttribute('aria-expanded','false')
      for(const id of ['stats','when','versions'])$(id).setAttribute('aria-expanded','false')
      if(active&&focus)returnTo?.focus?.({preventScroll:true})
      if(active)actions.layout()
    }
    function display(name,origin) {
      const isTime=name==='time'
      menu.hidden=true
      $('place-button').setAttribute('aria-expanded','false')
      if(origin&&!(sheet.contains(origin)||timeline.contains(origin)))returnTo=origin
      actions.beforeOpen()
      sheet.hidden=isTime
      timeline.hidden=!isTime
      $('stats').setAttribute('aria-expanded',String(!isTime))
      for(const key of ['when','versions'])$(key).setAttribute('aria-expanded',String(isTime))
      if(!isTime){
        tab=name
        $('sheet-heading').textContent=names[name]
        for(const button of pages){
          const current=button.dataset.page===name
          button.setAttribute('aria-pressed',String(current))
          $(button.dataset.page).hidden=!current
        }
        $('pages-body').scrollTop=0
        if(tab==='detail')reading=null
        if(tab==='handover')$('copy-status').textContent='摘要在本机生成，包含本次核对依据。'
      }
      renderDetails()
      actions.layout()
      if(origin&&!pages.includes(origin)) {
        if(isTime)timeline.querySelector('.close').focus({preventScroll:true})
        else pages.find(b=>b.dataset.page===name).focus({preventScroll:true})
      }
    }
    function toggle(name,origin) {
      if(name==='time'?!timeline.hidden:!sheet.hidden&&tab===name)close(true)
      else display(name,origin)
    }
    for(const b of pages)b.onclick=()=>display(b.dataset.page,b)
    for(const el of [sheet,timeline])el.querySelector('.close').onclick=()=>close(true)
    for(const [id,page] of Object.entries({stats:'stations',counts:'stations',compare:'pair',
          badge:'detail',when:'time',versions:'time',notice:'time'})) {
      $(id).onclick=()=>toggle(page,$(id))
    }
    const places=scene.stations.map(s=>{
      const button=item(menu,'button',s.name)
      const value=item(button,'span','')
      button.dataset.id=s.id
      button.onclick=()=>actions.visit(s.id)
      return {button,value}
    })
    $('place-button').onclick=()=>{
      if(document.body.dataset.view==='0'||document.body.classList.contains('table-only'))
        return toggle('about',$('place-button'))
      if(!menu.hidden)return close(true)
      close()
      actions.beforeOpen()
      returnTo=$('place-button')
      returnTo.setAttribute('aria-expanded','true')
      menu.hidden=false
      menu.querySelector('[aria-pressed=true]').focus({preventScroll:true})
    }
    menu.onkeydown=e=>{
      const buttons=places.map(o=>o.button),index=buttons.indexOf(e.target)
      const i=({ArrowUp:index+6,ArrowDown:index+1,Home:0,End:6})[e.key]
      if(i===undefined)return
      e.preventDefault()
      buttons[i%7].focus()
    }
    $('to-station').onclick=$('fly-here').onclick=()=>actions.visit(model.id)
    $('to-detail').onclick=()=>display('detail',$('to-detail'))
    $('to-pair').onclick=()=>display('pair',$('to-pair'))
    $('to-handover').onclick=()=>display('handover',$('to-handover'))
    $('latest').onclick=()=>{actions.latest();close(true)}
    $('refresh').onclick=()=>actions.refresh()
    $('zoom').onclick=()=>{zoom=!zoom;renderPair()}
    $('swap').onclick=()=>actions.pair(model.b,model.a)
    $('align').onclick=()=>actions.align(model.view.comparison.at===null?model.view.comparison.previousAt:null)
    $('copy').onclick=async()=>{
      const text=$('summary').value
      try{
        await navigator.clipboard.writeText(text)
        $('copy-status').textContent='已复制交接摘要。'
      } catch {
        $('summary').focus()
        $('summary').select()
        $('copy-status').textContent='正文已选中，请按 Ctrl+C 复制，或保存文本。'
      }
    }
    $('download').onclick=()=>{
      const snap=model.view.snapshot
      const name=shortTime(snap.version||snap.receivedAt).replace(/[-: ]/g,'')
      download('潮尺-'+name+'-'+model.a+'-'+model.b+'.txt','text/plain',$('summary').value)
    }
    const rows=new Map()
    for(const s of scene.stations) {
      for(const key of [...pairs,'station-detail'])$(key).add(new Option(s.name,s.id))
      const tr=item($('list'),'tr','')
      tr.dataset.id=s.id
      const th=item(tr,'th','')
      th.scope='row'
      const name=item(th,'button',s.name)
      const slot=item(name,'i','')
      const number=item(item(tr,'td',''),'button','')
      const time=item(tr,'td',''),quality=item(tr,'td','')
      const open=()=>{
        actions.select(s.id)
        display('detail',number)
        $('station-detail').focus({preventScroll:true})
      }
      number.onclick=e=>{e.stopPropagation();open()}
      tr.onclick=()=>actions.select(s.id)
      rows.set(s.id,{tr,name,slot,number,time,quality})
    }
    for(const [i,key] of pairs.entries())$(key).onchange=e=>{
      const id=e.currentTarget.value,{a,b}=model
      if(id===(i?a:b))actions.pair(b,a)
      else actions.pair(i?a:id,i?id:b)
    }
    $('station-detail').onchange=e=>actions.select(e.target.value)
    const fileButtons=scene.history.map((f,i)=>{
      const b=item($('files'),'button',clock(f.version))
      b.setAttribute('aria-label','档案 '+clock(f.version))
      b.onclick=()=>{actions.archive(i);close(true)}
      return b
    })
    function renderList() {
      const {view:v,id,a,b,label}=model
      for(const place of places){
        const r=v.byId[place.button.dataset.id]
        place.value.textContent=value(r)+(r.missing?'':' m')+'　'+(r.unavailable?'—':clock(r.time))
        place.button.setAttribute('aria-pressed',String(id===r.id))
      }
      $('sheet-version').textContent=label+' · 海图基准面'
      for(const row of v.rows) {
        const {tr,name,slot,number,time,quality}=rows.get(row.id)
        tr.setAttribute('aria-selected',String(id===row.id))
        name.setAttribute('aria-pressed',String(id===row.id))
        name.setAttribute('aria-label','选择'+row.name)
        slot.className=row.id===b?'b':'a'
        slot.textContent=row.id===a?'A':row.id===b?'B':''
        number.textContent=value(row)
        number.title='查看'+row.name+'原始行'
        number.ariaLabel=row.name+' '+value(row)+(row.missing?'':' 米')+'，查看原始行'
        const same=date(v.snapshot.version??v.snapshot.receivedAt)===date(row.time)
        time.textContent=row.unavailable?'—':(same?'':date(row.time).slice(5)+' ')+clock(row.time)
        time.title=shortTime(row.time)
        quality.textContent=status(row)
        quality.className=row.missing?'void':row.offTime||row.stale?'late':''
        tr.dataset.time=String(row.time)
        tr.dataset.cm=row.cm??''
      }
      const info=v.stats.referenceTime===null?'暂无有效数值。':'同刻按有值站中最常见的观测时刻 '+clock(v.stats.referenceTime)+' 标记。'
      $('station-note').textContent=info+(v.stats.missing?'现有资料无法说明缺测原因。':'')+'点潮位可查原始行。'
      $('to-station').textContent='进入'+v.byId[id].name
      $('to-pair').textContent='A / B　'+v.comparison.label+'　›'
    }
    function renderPair() {
      const {view:v,a,b}=model
      const comparison=v.comparison
      $('station-a').value=a
      $('station-b').value=b
      ChaochiCharts.gauges($('gauges'),v,zoom)
      $('zoom').setAttribute('aria-pressed',String(zoom))
      $('zoom').textContent=zoom?'恢复全尺':'放大刻度'
      const back=comparison.at!==null
      $('align').hidden=!back&&comparison.previousAt===null
      const origin=v.snapshot.version?clock(v.snapshot.version)+' 档案':clock(v.snapshot.receivedAt)+' 接收版'
      $('align').textContent=back?'返回 '+origin:comparison.previousAt===null?'':'回看共同 '+clock(comparison.previousAt)
      let explain='两站均以同一刻度显示。公布读数之差不代表仪器测量精度。'
      if(back)explain='正在回看 '+shortTime(comparison.at)+' 的共同读数。返回后继续查看原来的版本。'
      else if(comparison.status==='mismatch'){
        const {a,b}=comparison
        const early=a.time<b.time?a:b,late=early===a?b:a
        explain=early.name+'比'+late.name+'早 '+((late.time-early.time)/60000)+' 分钟。即使两条读数出现在同一份文件中，也不能据此判断两站水位相同或计算差值。'
      }
      else if(comparison.status==='missing')explain='缺测无法参与比较。仅凭这份资料无法判断缺测原因。'
      else if(comparison.status==='stale')explain='距测量已超过 15 分钟。保留最后的有效读数，暂停当前比较。'
      else if(v.summary.includes('不能据此推断'))explain='迟到的观测补齐了同一测量时刻。两版文件相隔的时间不能当作水位变化的用时。'
      $('caveat').textContent=explain
    }
    function renderRow(row,scroll=false) {
      reading=row
      const node=$('source-detail')
      node.replaceChildren()
      const name='所选记录 · '+row.name+' '+shortTime(row.time)
      item(node,'h3',name)
      if(!row.source){
        item(node,'p','这一时刻没有该站记录。')
        return
      }
      const src=row.source
      const edition=src.version?'来源档案 '+shortTime(src.version):'本机快照'
      item(node,'p',edition+'，第 '+row.line+' 行。获取于 '+received(src.receivedAt)+'。')
      const excerpt=item(node,'pre','')
      item(excerpt,'mark',row.raw)
      if(row.missing)item(node,'p','原件未提供数值，无法仅凭这条记录判断原因。')
      for(const old of row.revisions){
        item(node,'p','修订前 · '+(old.source.version?shortTime(old.source.version):received(old.source.receivedAt))+
          ' 第 '+old.line+' 行')
        item(node,'pre',old.raw)
      }
      const all=item(node,'details','')
      item(all,'summary','查看该版完整 CSV')
      item(all,'pre',src.raw)
      const links=item(node,'p','')
      link(links,src.version?'档案原址':'滚动接口',src.url)
      const b=item(links,'button','保存原始 CSV')
      b.className='inline'
      b.onclick=()=>download('潮尺-'+shortTime(src.version||src.receivedAt).replace(/[-: ]/g,'')+'.csv','text/csv',src.raw)
      item(node,'p',scene.sources.tides.credit+'。'+scene.sources.rights)
      if(scroll)node.scrollIntoView({block:'nearest'})
    }
    function renderDetail() {
      const {view:v,id}=model
      const row=v.byId[id]
      $('station-detail').value=id
      $('coordinates').textContent=row.en+'　'+row.lat.toFixed(6)+'° N　'+row.lon.toFixed(6)+'° E'
      $('current-reading').textContent='当前场景 · '+row.name+' '+(row.unavailable?'未收录':
        value(row)+(row.missing?'':' 米')+'，观测 '+shortTime(row.time))
      ChaochiCharts.trend($('trend'),v,id,p=>renderRow(p,true))
      const prior=reading?.id===id?v.trend[id].find(p=>p.time===reading.time):null
      renderRow(prior||row)
    }
    function renderDetails() {
      if(!model)return
      if(tab==='pair'&&!sheet.hidden)renderPair()
      if(tab==='detail'&&!sheet.hidden)renderDetail()
      if(changed){
        $('summary').value=model.summary
        $('copy-status').textContent='摘要在本机生成，包含本次核对依据。'
        changed=false
      }
    }
    function network(s,following) {
      $('online').hidden=!s.enabled
      $('offline-note').hidden=s.enabled
      if(!s.enabled)return
      $('refresh').disabled=s.loading
      $('latest').disabled=!s.snapshots.length
      $('latest').textContent=following?'正在跟踪最新观测':'返回最新观测'
      const msg=s.lastSuccess?'最近成功取数 '+received(s.lastSuccess)+'。':'尚未收到有效观测。'
      $('sync-message').textContent=(s.error?s.error+'。':'')+msg+
        (s.loading?'正在检查更新。':s.nextCheck?'下一次检查 '+clock(s.nextCheck)+'。':'')+
        '服务每五分钟检查一次，未必能取得其间的每一版。'
    }
    function update(current) {
      changed=model?.summary!==current.summary
      if(model?.view.snapshot!==current.view.snapshot||model?.view.comparison.at!==current.view.comparison.at)reading=null
      model=current
      fileButtons.forEach((b,i)=>b.setAttribute('aria-pressed',String(current.history&&i===current.index)))
      renderList()
      renderDetails()
      // Remove cached markup too. An earlier version must expose no later points
      // in the accessibility tree or in a previously opened disclosure.
      if(sheet.hidden||tab!=='detail'){
        $('trend').replaceChildren()
        $('source-detail').replaceChildren()
        reading=null
      }
      if(sheet.hidden||tab!=='pair'){
        $('gauges').replaceChildren()
        $('caveat').textContent=$('align').textContent=''
      }
    }
    return {update,network,display,close,get shown(){return !sheet.hidden||!timeline.hidden||!menu.hidden}}
  }
  return {mount,value,status,received}
})()
