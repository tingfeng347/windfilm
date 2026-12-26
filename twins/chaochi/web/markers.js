// Project the station anchors with the exact camera basis that draws the mesh.
// Labels may move to avoid one another. The survey points never move with them.
const ChaochiMarkers=(()=>{
  'use strict'
  const $=id=>document.getElementById(id)
  const NS='http://www.w3.org/2000/svg'
  const clamp=(x,a,b)=>Math.min(b,Math.max(a,x))
  const {clock}=ChaochiData
  function part(parent,tag,attrs) {
    const el=document.createElementNS(NS,tag)
    for(const [key,val] of Object.entries(attrs))el.setAttribute(key,val)
    parent.append(el)
    return el
  }
  function makeStation(s,visit) {
    const button=document.createElement('button')
    button.className='marker'
    button.dataset.id=s.id
    button.innerHTML='<strong><em></em></strong><b></b><time></time>'
    button.querySelector('strong').append(s.name)
    button.onclick=()=>visit(s.id)
    $('markers').append(button)
    const pin=part($('map-lines'),'g',{})
    button.leader=pin
    const leader=part(pin,'path',{})
    const ring=part(pin,'circle',{r:8,stroke:'#fff',fill:'#fff3'})
    const dot=part(pin,'circle',{r:3,fill:'#fff',stroke:'#fff'})
    return {button,pin,leader,ring,dot}
  }
  function label(node,row,slot) {
    const {button,ring,dot}=node
    const stamp=clock(row.time),amount=ChaochiPanel.value(row)
    const important=row.offTime||row.stale
    const summary=row.unavailable?'无记录':row.missing?'缺测':row.stale?'已过期':row.offTime?'异时':''
    button.className='marker'+(row.missing?' missing':'')+(important?' mismatch':'')
    button.dataset.slot=slot
    button.setAttribute('aria-label','前往'+row.name+'，'+amount+(row.missing?'':' 米')+
      (row.unavailable?'':'，观测 '+stamp)+(important?'，'+summary:''))
    const name=button.querySelector('em'),value=button.querySelector('b'),time=button.querySelector('time')
    name.textContent=slot
    name.hidden=!slot
    value.textContent=amount
    if(!row.missing){
      const unit=document.createElement('small')
      unit.textContent='m'
      value.append(unit)
    }
    time.replaceChildren()
    if(important){
      const icon=part(time,'svg',{viewBox:'0 0 20 20','aria-hidden':true})
      part(icon,'circle',{cx:10,cy:10,r:8})
      part(icon,'path',{d:'M10 5v5l3 2'})
    }
    time.append(row.unavailable?'此刻未收录':stamp+(important?' · '+summary:''))
    time.dateTime=new Date(row.time).toISOString()
    const color=slot==='A'?'#c9fdf0':slot==='B'?'#ffe4b8':'white'
    ring.setAttribute('stroke',color)
    ring.setAttribute('fill',row.missing?'#12252975':'#ffffff44')
    if(row.missing)dot.setAttribute('display','none')
    else dot.removeAttribute('display')
    dot.setAttribute('fill',color)
  }
  function position(node,p) {
    const x=Math.round(p[0]*innerWidth),y=Math.round(p[1]*innerHeight)
    for(const dot of [node.ring,node.dot]){
      dot.setAttribute('cx',x)
      dot.setAttribute('cy',y)
    }
    return {node,x,y,w:node.button.offsetWidth,h:node.button.offsetHeight}
  }
  function score(a,b,pad) {
    const dx=Math.min(a.l+a.w,b.l+b.w)-Math.max(a.l,b.l)+pad
    const dy=Math.min(a.t+a.h,b.t+b.h)-Math.max(a.t,b.t)+pad
    return dx>0&&dy>0?dx*dy:0
  }
  // Closest point on a rounded outline. Stop at its rim, leaving the
  // transparent portion under the text free of leader lines.
  function rim({l,t,w,h},x,y,r) {
    const i=clamp(x,l+r,l+w-r),j=clamp(y,t+r,t+h-r)
    const k=Math.min(1,r/Math.max(.001,Math.hypot(x-i,y-j)))
    return [i+k*(x-i),j+k*(y-j)]
  }
  const pref={tai_o:[.39,-1],sp:[.91,.72],tsim:[0,-1],tai_po:[0,-1],qby:[-.5,-1],tai_miu:[.73,-1],wag:[.1,-1]}
  function labels(points) {
    const W=innerWidth,H=innerHeight
    const taken=points.map(({x,y})=>({l:x-7,t:y-7,w:14,h:14}))
    const top=H<=520&&W>=480?56:W<=820?91:112
    const notice=$('notice')
    if(!notice.hidden){
      const {x:l,y:t,width:w,height:h}=notice.getBoundingClientRect()
      taken.push({l,t,w,h})
    }
    const radius=points.length?parseFloat(getComputedStyle(points[0].node.button).borderTopLeftRadius):0
    const bottom=$('compare').getBoundingClientRect().top-12
    const padding=W<590?5:10
    const edge=W<590?8:16
    const distances=W<590?[13,48,89,130,172]:[25,63,118,182,257]
    // Reserve space for the closest pairs first. The order is independent of
    // the source file and stays constant during map orbit.
    const order=['tai_o','sp','wag','tai_miu','qby','tsim','tai_po']
    for(const id of order) {
      const point=points.find(p=>p.node.button.dataset.id===id)
      if(!point)continue
      const {node,x,y,w,h}=point
      let best=null,cost=Infinity
      const [px,py]=pref[id]
      for(const gap of distances){
        for(const [dx,dy] of [[px,py],[0,-1],[0,1],[1,0],[-1,0],[1,-1],[-1,-1],[1,1],[-1,1]]) {
          const l=Math.round(clamp(x+dx*(w/2+gap)-w/2,edge,W-w-edge))
          const t=Math.round(clamp(y+dy*(h/2+gap)-h/2,top,Math.max(top,bottom-h)))
          const box={l,t,w,h}
          const obstruction=taken.reduce((area,p)=>area+score(p,box,padding),0)
          let s=gap+obstruction*8+Math.hypot(dx-px,dy-py)*16
          if(s>=cost)continue
          const [tx,ty]=rim(box,x,y,Math.min(h*.5,radius))
          for(const p of taken){
            if(p.l===x-7&&p.t===y-7)continue
            for(const f of [.25,.5,.75]){
              const u=x+(tx-x)*f,v=y+(ty-y)*f
              if(u>p.l-3&&u<p.l+p.w+3&&v>p.t-3&&v<p.t+p.h+3){s+=70;break}
            }
          }
          if(s<cost){cost=s;best=box}
        }
      }
      const {l,t}=best
      const [tx,ty]=rim(best,x,y,Math.min(h*.5,radius))
      node.button.style.left=l+'px'
      node.button.style.top=t+'px'
      node.leader.setAttribute('d','M'+x+' '+y+' L'+tx+' '+ty)
      taken.push(best)
    }
  }
  function visible(el,on) {
    if(on)el.removeAttribute('hidden')
    else el.setAttribute('hidden','')
  }
  function mount(stations,visit) {
    const pins=new Map(stations.map(s=>[s.id,makeStation(s,visit)]))
    let active=null,current=null,version=0,last=''
    function update({view,id,a,b}) {
      active=view.byId[id]
      current=view
      version++
      for(const row of view.rows)label(pins.get(row.id),row,row.id===a?'A':row.id===b?'B':'')
      $('badge').title='查看'+active.name+'观测原始行'
      $('label-name').textContent=active.name
      $('label-value').textContent=ChaochiPanel.value(active)
      $('label-value').className=active.missing?'empty':''
      $('label-m').textContent=active.missing?'':'m'
      $('label-time').textContent=active.unavailable?'无此记录':'观测 '+clock(active.time)
      $('label-state').textContent=active.unavailable?'未收录':active.missing?'原因未知':active.stale?'已过期':
        active.value< -1||active.value>4.30?'超出尺面':active.offTime?'异时':'海图基准面'
      $('badge').setAttribute('aria-label',active.name+'，'+ChaochiPanel.value(active)+(active.missing?'':' 米')+
        '，'+$('label-time').textContent+'，查看原始行')
    }
    function render({basis,site,moving,mode},flight) {
      if(!current)return false
      const flat=document.body.classList.contains('table-only')
      const key=[flat,...basis.eye,...basis.ahead,basis.tan,site.id,innerWidth,innerHeight,mode,version,flight].join()
      if(last===key)return false
      last=key
      const W=innerWidth,H=innerHeight
      const overview=flat||mode===0&&!flight
      const blank=active.missing||active.value< -1||active.value>4.30
      const activePoint=basis.project(blank?[.17,3.58,.046]:[0,active.value,.003])
      visible($('mark'),!blank)
      const near=!flat&&mode!==0&&!flight&&activePoint&&activePoint[0]>.01&&activePoint[0]<.99&&
        activePoint[1]>.08&&activePoint[1]<.94&&!(W<360&&H<540)
      visible($('markers'),overview)
      visible($('map-lines'),overview)
      visible($('badge'),near)
      visible($('near-line'),near)
      $('move').hidden=flat||mode!==2||flight
      if(overview){
        const locations=[]
        const image=$('relief'),box=flat?image.getBoundingClientRect():null
        const cell=Number(image.dataset.cell)
        for(const s of stations){
          const node=pins.get(s.id)
          const p=flat?[(box.x+box.width*((s.x+32000)/cell+.5)/Number(image.getAttribute('width')))/W,
            (box.y+box.height*((s.z+24000)/cell+.5)/Number(image.getAttribute('height')))/H]:basis.mapPoint(s)
          const inside=p&&p[0]>.006&&p[0]<.994&&p[1]>.03&&p[1]<.96
          visible(node.button,inside)
          visible(node.pin,inside)
          if(inside)locations.push(position(node,p))
        }
        labels(locations)
      }else if(near){
        const [x,y]=activePoint.map((n,i)=>n*(i?H:W))
        const bw=$('badge').offsetWidth,bh=$('badge').offsetHeight
        const margin=mode===4&&!blank?Math.max(55,Math.abs(basis.project([.123,active.value??3.54,.002])?.[0]*W-x||0)+46):65
        const side=W-x>bw+margin+12||x<W*.5
        const left=clamp(side?x+margin:x-bw-margin,13,W-bw-13)
        const down=mode===4?36:H<=480?54:W<660?85:126
        const move=$('move').getBoundingClientRect()
        let limit=$('compare').getBoundingClientRect().top-bh-12
        if(move.width&&left<move.right+6)limit=Math.min(limit,move.top-bh-9)
        const top=clamp(mode===4&&W<bw*2+margin*2?y+30:y-down-bh*.5,H<=480?59:103,limit)
        $('badge').style.left=left+'px'
        $('badge').style.top=top+'px'
        for(const dot of [$('halo'),$('mark')]){
          dot.setAttribute('cx',x)
          dot.setAttribute('cy',y)
        }
        const tx=clamp(x,left,left+bw),ty=clamp(y,top+21,top+bh-21)
        const join=clamp(tx+Math.sign(x-tx)*29,Math.min(x,tx),Math.max(x,tx))
        $('stem').setAttribute('d','M'+x+' '+y+(tx===x?' L'+rim({l:left,t:top,w:bw,h:bh},x,y,21).join(' '):' L'+join+' '+ty+' H'+tx))
      }
      $('compass').setAttribute('transform','rotate('+(basis.north*180/Math.PI)+' 21 26)')
      const ideal=basis.span*59/H
      const pow=10**Math.floor(Math.log10(ideal))
      const value=[1,2,5,10].map(k=>k*pow).reduce((a,b)=>Math.abs(ideal-a)<Math.abs(ideal-b)?a:b)
      const scale=$('scale')
      scale.textContent=value>=1000?value/1000+' km':value<1?Math.round(value*100)+' cm':value+' m'
      scale.style.width=(H*value/basis.span)+'px'
      scale.title='目标平面处的水平参考长度'
      $('place').textContent=overview||mode===0?'香港':active.name
      const local=mode!==0&&!flat
      $('place-button').setAttribute('aria-controls',local?'stations-menu':'sheet')
      $('place-button').title=local?'切换测站，保持当前机位（Page Up / Page Down）':'查看来源、比例和操作说明'
      $('context').textContent=flat?'测站分布 · 正北向上':mode===2?'栈桥漫游 · WASD':mode===0?'地貌示意 · 资料出处':'切换测站 · 场景示意'
      return true
    }
    return {update,render}
  }
  return {mount}
})()
