// The camera chooser uses a damped spring for motion and a second pair of
// springs for the footprint and the apparent thickness of the moving drop.
const ChaochiDock=(()=>{
  'use strict'
  const clamp=(v,min,max)=>Math.max(min,Math.min(max,v))
  const modes=[
    ['全域鸟瞰','<path d="m2 18 7.7-12L14 13l3.1-4.5L23 18Z"/><path d="m6.3 11.3 3.3 1.9 2.3-3.2M4 21h16"/>'],
    ['测站上空','<path d="M3 9V5q0-2 2-2h4m6 0h4q2 0 2 2v4m0 6v4q0 2-2 2h-4M9 21H5q-2 0-2-2v-4"/><circle cx="12" cy="12" r="4.6"/><circle cx="12" cy="12" r="1" fill="currentColor"/>'],
    ['栈桥漫游','<path d="M2 17h20M5 20V7m14 13V7M2 9h20M2 13h20M9 9v8m6-8v8"/>'],
    ['临水回望','<path d="M2 10q2 2.8 5 0t5 0 5 0 5 0M2 15q2 2.8 5 0t5 0 5 0 5 0M2 20q2 2.8 5 0t5 0 5 0 5 0"/><path d="M8 6a4 4 0 0 1 8 0"/>'],
    ['水尺近景','<rect x="6.5" y="2" width="11" height="20" rx="2.2"/><path d="M7 6h5M7 10h3M7 14h5M7 18h3"/>']
  ];
  function rect(el) {
    if(!el||el.hidden)return [0,0,0,0]
    const r=el.getBoundingClientRect()
    return [r.left+r.width/2,r.top+r.height/2,r.width/2,r.height/2]
  }
  // Keep HTML captions out of the glass. The shader sees the unlabelled
  // scene, so a chart never acquires a second set of numbers behind it.
  function cutout([cx,cy,w,h],r) {
    if(!w)return 'none'
    const l=cx-w,t=cy-h,b=cy+h,k=cx+w
    return 'path(evenodd,"M0 0H'+innerWidth+'V'+innerHeight+'H0Z M'+(l+r)+' '+t+
      'H'+(k-r)+'Q'+k+' '+t+' '+k+' '+(t+r)+'V'+(b-r)+'Q'+k+' '+b+' '+(k-r)+' '+b+
      'H'+(l+r)+'Q'+l+' '+b+' '+l+' '+(b-r)+'V'+(t+r)+'Q'+l+' '+t+' '+(l+r)+' '+t+'Z")'
  }
  function panels() {
    const base=document.getElementById('underlay'),notice=document.getElementById('notice')
    const toast=document.getElementById('toast')
    const move=document.getElementById('move')
    const rest=[document.getElementById('counts'),document.getElementById('place-button'),move]
    let rail,at=0,velocity=0,mask
    return (dt,opt,controls,areas)=>{
      const sheet=document.querySelector('.sheet:not([hidden]),#preferences:not([hidden])')
      const box=rect(sheet)
      const next=cutout(box,14+.15*opt.roundness)
      if(mask!==next){
        mask=next
        base.style.setProperty('--cutout',next)
      }
      // Cull the whole label and its optical footprint together, including
      // when a narrow screen leaves just a few pixels outside the sheet.
      const cover=(el,r)=>{
        const hit=!!(el&&r[2]&&box[2]&&Math.abs(r[0]-box[0])<r[2]+box[2]+3&&
          Math.abs(r[1]-box[1])<r[3]+box[3]+3)
        el.toggleAttribute('data-covered',hit)
        el.leader?.toggleAttribute('data-covered',hit)
        return hit?[0,0,0,0]:r
      }
      const badge=cover(notice,rect(notice))
      const visible=areas.map((r,i)=>i===0?r:cover(controls[i],r))
      for(const el of rest)cover(el,sheet?rect(el):[0,0,0,0])
      if(move.hasAttribute('data-covered'))controls.forEach((el,i)=>{
        if(el.parentElement===move)visible[i]=[0,0,0,0]
      })
      const group=sheet?.querySelector('#pages,.pref-picks')
      const track=rect(group),drop=rect(group?.querySelector('[aria-pressed=true]'))
      const target=drop[2]?(drop[0]-track[0])/(2*drop[2]):0
      if(!group||!drop[2]||rail!==group||!opt.motion){at=target;velocity=0}
      else while(dt>.00001){
        const step=Math.min(.004,dt)
        dt-=step
        velocity+=step*((target-at)*484-velocity*(45-.16*opt.spring))
        at+=velocity*step
      }
      rail=drop[2]?group:null
      const speed=clamp(velocity/16,-1,1),pull=Math.abs(speed)*opt.spring/100
      const moving=Math.abs(target-at)>.0004||Math.abs(velocity)>.01
      if(!moving){at=target;velocity=0}
      drop[0]=track[0]+at*2*drop[2]
      drop[2]*=1+.46*pull
      drop[3]*=1-.15*pull
      const live=moving||sheet?.getAnimations().some(a=>a.playState==='running')
      return {live,visible,surfaces:[...box,...track,...drop,pull,speed,0,0,...badge,...rect(toast)]}
    }
  }
  function mount(dock,choose,invalidate) {
    const panelTick=panels()
    document.getElementById('badge').leader=document.getElementById('near-line')
    const interactive='.optic,.sheet,#preferences,#notice,#move'
    const lens=document.getElementById('lens')
    const tabs=modes.map(([name,svg],index)=>{
      const b=document.createElement('button')
      b.innerHTML='<svg aria-hidden="true" viewBox="0 0 24 24">'+svg+'</svg><span>'+name+'</span>'
      b.ariaLabel=name
      b.title=name+'  '+(index+1)
      dock.append(b)
      return b
    })
    let x=0,dest=0,vel=0,push=0,pv=0,stretch=0,ex=0,elastic=0,prev=0,held=null
    let chosen=0,origin=0,unit=0,hand=[-999,-999],areas=[],controls=[],symbols=null
    function layout() {
      refresh()
      const bar=areas[0],dockH=bar[3],h=innerHeight
      unit=(bar[2]*2-12)/5
      origin=bar[0]-bar[2]+6+unit/2
      if(unit<=1)return
      const width=Math.round(bar[2]*4),height=Math.round(dockH*4)
      const bytes=ChaochiRenderer.pixels(width,height,ctx=>{
        ctx.scale(2,2)
        ctx.fillStyle=ctx.strokeStyle='#fff'
        ctx.shadowColor='rgba(0,0,0,.57)'
        ctx.shadowOffsetY=1.5
        ctx.shadowBlur=6.5
        ctx.lineCap=ctx.lineJoin='round'
        tabs.forEach((tab,i)=>{
          const svg=tab.querySelector('svg'),side=svg.clientWidth,ratio=side/24,flat=h<=520&&innerWidth>650;
          const x=6+unit*(i+.5), y=flat?dockH-side*.5:dockH-(side+20)*.5;
          ctx.save();
          ctx.translate(x-side*.5-(flat?25:0),y);ctx.scale(ratio,ratio);
          ctx.lineWidth=1.88;
          for(const child of svg.children){
            const attr=name=>Number(child.getAttribute(name));
            const path=new Path2D(child.getAttribute('d')||'');
            if(child.tagName==='rect')path.roundRect(attr('x'),attr('y'),attr('width'),attr('height'),attr('rx'));
            if(child.tagName==='circle')path.arc(attr('cx'),attr('cy'),attr('r'),0,Math.PI*2);
            if(child.hasAttribute('fill'))ctx.fill(path);else ctx.stroke(path);
          }
          ctx.restore();
          ctx.textAlign='center';ctx.textBaseline='middle';
          const style=getComputedStyle(tab);
          ctx.font='600 '+style.fontSize+' '+style.fontFamily;
          ctx.fillText(modes[i][0],x+(flat?11:0),flat?dockH:y+side+12);
        });
      })
      symbols={width,height,bytes}
      invalidate()
    }
    function refresh() {
      const markers=document.getElementById('markers')
      const pins=!markers.hidden?markers.querySelectorAll('.marker'):
        document.querySelectorAll('#move:not([hidden]) button')
      controls=[dock,document.getElementById('badge'),...document.querySelectorAll('[data-optic]'),...pins]
      areas=controls.map(rect)
      if(areas.length)origin=areas[0][0]-areas[0][2]+6+unit/2
    }
    function tick(now,opt) {
      let t=clamp((now-prev)*.001,0,.057)
      const {live,surfaces,visible}=panelTick(t,opt,controls,areas)
      prev=now
      if(!opt.motion){x=dest;vel=push=stretch=ex=pv=elastic=0}
      else while(t>.00001){
        const dt=Math.min(.004,t)
        t-=dt
        elastic=Math.max(0,elastic-dt)
        const follow=held?.drag
        const omega=follow?43:19.5
        vel+=dt*((dest-x)*omega*omega-vel*omega*(follow?1.86:2.06-opt.spring*.008))
        x+=vel*dt
        const tension=Math.min(.56,Math.abs(vel)*.033*opt.spring/70)
        ex+=dt*((tension-stretch)*980-ex*38)
        stretch+=ex*dt
        const touch=held?1:elastic>0?.90:Math.min(.75,Math.abs(vel)/9)
        pv+=dt*((touch-push)*1070-pv*45)
        push+=pv*dt
      }
      const active=opt.motion&&(Math.abs(x-dest)>.00025||Math.abs(vel)>.006||Math.abs(pv)>.011||
        Math.abs(ex)>.01||Math.abs(stretch)>.001||Math.abs(push-(held?1:0))>.001||elastic>0)
      if(!active){x=dest;vel=stretch=ex=pv=0;push=held&&opt.motion?1:0}
      const g=clamp(push,0,1.09),r=clamp(stretch,0,.74),dockH=areas[0][3]
      const rx=unit*.5*(1+g*.092+r*.85),ry=Math.min(rx,dockH-6+g*10-r*7)
      const center=origin+x*unit
      lens.style.transform='translate('+(6+unit*x)+'px,-50%) scale('+(rx*2/unit)+','+(ry/(dockH-6))+')'
      return {hand,areas:visible,lens:[center,areas[0][1]-g*1.5,rx,ry],pressure:g,
        speed:clamp(vel/12,-1,1),stretch:r,active:active||live,symbols,surfaces}
    }
    function select(index,pulse=true) {
      dest=chosen=index
      if(pulse)elastic=.091
      tabs.forEach((el,i)=>{
        el.setAttribute('aria-pressed',String(index===i))
        el.tabIndex=index===i?0:-1
      })
      invalidate()
    }
    function end(e,cancel=false){
      if(!held||e.pointerId!==held.id)return
      const index=cancel?chosen:Math.round(clamp(dest,0,4)),id=held.id
      held=null
      dock.classList.remove('drag')
      if(dock.hasPointerCapture(id))dock.releasePointerCapture(id)
      if(cancel)select(chosen,false)
      else choose(index)
    }
    function point(e) {
      hand=[e.clientX,e.clientY]
      if(held||e.target.closest?.(interactive))invalidate()
    }
    dock.addEventListener('pointerdown',e=>{
      if(held||e.button!==0||!e.isPrimary||unit<=1)return
      e.preventDefault()
      const i=Math.round(clamp((e.clientX-origin)/unit,0,4))
      held={id:e.pointerId,origin:e.clientX,drag:false,offset:i===chosen?(e.clientX-origin)/unit-i:0}
      dock.setPointerCapture(e.pointerId)
      dock.classList.add('drag')
      dest=i
      point(e)
    })
    dock.addEventListener('pointermove',e=>{
      if(!held||e.pointerId!==held.id)return
      if(Math.abs(e.clientX-held.origin)>3)held.drag=true
      if(held.drag){
        const q=(e.clientX-origin)/unit-held.offset
        dest=clamp(q,0,4)+Math.tanh(q-clamp(q,0,4))*.13
      }
      point(e)
    })
    dock.addEventListener('pointerup',e=>end(e))
    dock.addEventListener('pointercancel',e=>end(e,true))
    dock.addEventListener('lostpointercapture',e=>end(e,true))
    dock.addEventListener('keydown',e=>{
      const next=({ArrowLeft:(chosen+4)%5,ArrowRight:(chosen+1)%5,Home:0,End:4})[e.key]
      if(next===undefined||held)return
      e.preventDefault()
      e.stopPropagation()
      choose(next)
      tabs[next].focus({preventScroll:true})
    })
    tabs.forEach((t,i)=>t.addEventListener('click',e=>{if(!e.detail)choose(i)}))
    document.addEventListener('pointermove',point,{passive:true})
    document.addEventListener('pointerout',e=>{
      if(e.target.closest?.(interactive)&&!e.relatedTarget?.closest?.(interactive)){
        hand=[-999,-999]
        invalidate()
      }
    })
    select(0,false)
    layout()
    return {layout,refresh,tick,select}
  }
  return {mount}
})()
