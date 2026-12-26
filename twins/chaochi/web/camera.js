// Signed X east, -Z north, Y up. A pose is global until just before the GPU
// upload. Changing the active pier does not change the camera's position.
const ChaochiCamera = (() => {
  const add=(a,b)=>a.map((v,i)=>v+b[i])
  const sub=(a,b)=>a.map((v,i)=>v-b[i])
  const mul=(a,k)=>a.map(v=>v*k)
  const length=v=>Math.hypot(...v)
  const unit=v=>mul(v,1/Math.max(length(v),1e-8))
  const dot=(a,b)=>a[0]*b[0]+a[1]*b[1]+a[2]*b[2]
  const cross=(a,b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]]
  const mix=(a,b,t)=>a+(b-a)*t
  const lerp=(a,b,t)=>a.map((x,i)=>mix(x,b[i],t))
  const clamp=(x,a=0,b=1)=>Math.min(b,Math.max(a,x))
  const smooth=t=>t*t*(3-2*t)
  function rotation([x,y,z],yaw) {
    const c=Math.cos(yaw),s=Math.sin(yaw)
    return [x*c+z*s,y,z*c-x*s]
  }
  const anchor=site=>[site.x,0,site.z]
  const local=(p,site)=>rotation(sub(p,anchor(site)),-site.yaw)
  const world=(p,site)=>add(anchor(site),rotation(p,site.yaw))
  const mapPose=(p,fn)=>({eye:fn(p.eye),target:fn(p.target),fov:p.fov})
  const deltaAngle=(a,b)=>Math.atan2(Math.sin(b-a),Math.cos(b-a))

  function spherical(p) {
    const [x,y,z]=sub(p.eye,p.target)
    return {distance:Math.hypot(x,y,z),yaw:Math.atan2(x,z),pitch:Math.atan2(y,Math.hypot(x,z))}
  }
  function radial(yaw,pitch,radius) {
    return mul([Math.sin(yaw)*Math.cos(pitch),Math.sin(pitch),Math.cos(yaw)*Math.cos(pitch)],radius)
  }
  function flight(a,b,t,arc) {
    if(t<=0)return a
    if(t>=1)return b
    const start=spherical(a),end=spherical(b)
    const d=Math.exp(mix(Math.log(start.distance),Math.log(end.distance),t))
    const ratio=Math.max(start.distance/end.distance,end.distance/start.distance)
    const travel=ratio>4?clamp((d-start.distance)/(end.distance-start.distance)):t
    const track=lerp(a.target,b.target,travel)
    const angle=mix(start.pitch,end.pitch,t)+Math.sin(t*Math.PI)*arc
    const yaw=start.yaw+deltaAngle(start.yaw,end.yaw)*t
    const eye=add(track,radial(yaw,Math.min(1.44,angle),d))
    return {eye,target:track,fov:mix(a.fov,b.fov,t)}
  }
  // A departure or approach follows the station's clear corridor. Only
  // after clearing the roofs do we rotate towards the next district.
  function gate(site){
    return mapPose({eye:[4.2,61,8.2],target:[-1,3.9,.36],fov:48},v=>world(v,site))
  }
  // Accumulate a conservative top surface for the free aerial camera.
  // The two-metre cells cover triangle footprints, including roof overhangs.
  function cover(site,{raw,nv,ni},rise=0) {
    const grid=site.roofs??=new Map()
    const vertices=new Float32Array(raw,8,nv*8)
    const indices=new Uint32Array(raw,8+nv*32,ni)
    for(let i=0;i<ni;i+=3){
      const a=indices[i]*8,b=indices[i+1]*8,c=indices[i+2]*8
      const top=Math.max(vertices[a+1],vertices[b+1],vertices[c+1])+rise+.45
      if(top<7.25)continue
      const lo=k=>Math.floor((Math.min(vertices[a+k],vertices[b+k],vertices[c+k])-.35)*.5)
      const hi=k=>Math.floor((Math.max(vertices[a+k],vertices[b+k],vertices[c+k])+.35)*.5)
      const x1=hi(0),z1=hi(2),x0=lo(0)
      for(let z=lo(2);z<=z1;z++)for(let x=x0;x<=x1;x++){
        const key=x+1024*z
        if(top>(grid.get(key)??0))grid.set(key,top)
      }
    }
  }
  function barrier(site,a,b) {
    const start=local(a,site),end=local(b,site)
    const n=Math.max(1,Math.ceil(length(sub(a,b))*1.8))
    let roof=0
    for(let i=0;i<=n;i++){
      const [x,y,z]=lerp(start,end,i/n)
      const top=site.roofs?.get(Math.floor(x*.5)+1024*Math.floor(z*.5))??7.25
      if(y<top)roof=Math.max(top,roof)
    }
    return roof
  }
  function recenter({from,to,roof},t) {
    // A walk stays on the clear pier. Rotating the look direction must not
    // rotate the viewer's feet through the railing or through a station wall.
    const a=spherical(from),b=spherical(to),u=smooth(t)
    const eye=lerp(from.eye,to.eye,roof?smooth(clamp((t-.22)/.56)):u)
    if(roof){
      const top=Math.max(roof+2,from.eye[1],to.eye[1])
      eye[1]=mix(t<.5?from.eye[1]:to.eye[1],top,smooth(clamp(Math.min(t,1-t)/.22)))
    }
    const direction=radial(a.yaw+deltaAngle(a.yaw,b.yaw)*u,mix(a.pitch,b.pitch,u),mix(a.distance,b.distance,u))
    return {eye,target:sub(eye,direction),fov:mix(from.fov,to.fov,u)}
  }
  function path(route,t) {
    if(route.lead){
      if(t<route.cut){
        const lead=route.lead
        if(!lead.via)return recenter(lead,t/route.cut)
        lead.phase=mix(lead.begin,lead.end,smooth(t/route.cut))
        return path(lead.via,lead.phase)
      }
      if(route.cut===1)return route.to
      t=(t-route.cut)/(1-route.cut)
    }
    route.phase=t
    const points=[route.from,...route.waypoints,route.to]
    function sample(u) {
      let i=0
      while(i<route.times.length-2&&u>route.times[i+1])i++
      const t0=route.times[i],t1=route.times[i+1]
      const k=clamp((u-t0)/(t1-t0))
      return flight(points[i],points[i+1],mix(k,smooth(k),.68),route.arc)
    }
    const p=sample(t)
    const width=Math.min(.026,t,1-t)
    const l=sample(t-width),r=sample(t+width)
    // Round off sequence joins in world space. All three samples lie on
    // the authored trajectory and the start/end points remain exact.
    const soften=key=>lerp(p[key],lerp(l[key],r[key],.5),.46)
    return {eye:soften('eye'),target:soften('target'),fov:mix(p.fov,(l.fov+r.fov)*.5,.46)}
  }
  function projection(pose,site,aspect) {
    const {eye,target,fov}=mapPose(pose,p=>local(p,site))
    const ahead=unit(sub(target,eye)),right=unit(cross(ahead,[0,1,0])),up=cross(right,ahead)
    const tan=Math.tan(fov*Math.PI/360)
    const relief=smooth(clamp((eye[1]-260)/7900))
    const near=clamp(eye[1]*.0018,.046,24)
    // Keep the daylight coming from a world-fixed direction while in flight.
    const sun=unit(rotation([mix(-1,-.68,relief),mix(.78,.61,relief),mix(-.51,-1,relief)],-site.yaw))
    function project(position) {
      const d=sub(position,eye)
      const depth=dot(d,ahead)
      if(depth<=near)return null
      return [(1+dot(d,right)/(depth*tan*aspect))*.5,(1-dot(d,up)/(depth*tan))*.5,depth]
    }
    const north=rotation([0,0,-1],-site.yaw)
    return {eye,right,up,ahead,tan,aspect,near,relief,sun,project,
      north:Math.atan2(dot(north,right),dot(north,ahead)),
      mapPoint:point=>project(local([point.x,0,point.z],site)),
      span:2*tan*length(sub(eye,target))}
  }
  function create(scene,invalidate,controlTop) {
    const sites=new Map(scene.stations.map(s=>[s.id,s]))
    let destination=sites.get('tai_o'),focus=destination,mode=0,level=null
    let pose,route=null,user=false,held=null,previous=0,surface
    const keys=new Set(),touches=new Map()
    const aspect=()=>innerWidth/innerHeight
    function preset(index,site,metres) {
      if(!index){
        const {eye,target,fov}=scene.overview
        const compact=clamp((1.58-aspect())/.98)
        const scale=Math.max(1,1.57/aspect())
        const origin=lerp(target,[-5100,0,2250],compact)
        // Increase the vertical field on narrow screens, keeping the same
        // station footprint without moving the eye hundreds of kilometres.
        const aimFov=mix(fov,72,compact)
        const out=mul(sub(eye,target),scale*Math.tan(fov*Math.PI/360)/Math.tan(aimFov*Math.PI/360))
        out[1]*=1+compact*.32
        return {eye:add(origin,out),target:origin,fov:aimFov}
      }
      const p=site.views[index-1]
      const rise=index===4&&metres!==null?metres-3.40:0
      const result=mapPose(p,v=>world(add(v,[0,rise,0]),site))
      if(aspect()<1)result.fov+=Math.min(23,(1-aspect())*40)
      // Reserve the actual screen space used by the controls. Rotate at
      // the eye, leaving the surveyed point, tide and camera height intact.
      if(index===2||index===4){
        const basis=projection(result,site,aspect())
        const mark=basis.project(metres===null?[.17,3.58,.046]:[0,metres,.003])
        const limit=clamp((controlTop()-25)/innerHeight,.42,.79)
        if(mark&&mark[1]>limit){
          const tilt=y=>Math.atan((2*y-1)*basis.tan)
          const {yaw,pitch,distance}=spherical(result)
          result.target=sub(result.eye,radial(yaw,pitch+tilt(mark[1])-tilt(limit),distance))
        }
      }
      return result
    }
    pose=preset(0)
    function set(index,id,reading,motion=true) {
      const site=sites.get(id)
      if(!site)throw Error('未登记的测站')
      const next=preset(index,site,reading)
      const same=site===focus
      const near=length(sub(pose.eye,anchor(focus)))<1250
      const distant=!same&&near&&index!==0
      const overview=!index||!near
      // A second tap during a low pass must leave through the same clear
      // corridor. Retain just that segment, never an unbounded chain of taps.
      let interrupted=route?.returning?route.lead:null
      if(motion&&near&&route&&!interrupted){
        const reverse=route.prev&&route.origin===focus&&(!mode||distant||route.distant||route.phase<.5)
        const start=reverse?route.from:route.to
        if(reverse||mode&&focus===destination){
          interrupted={mode:reverse?route.prev:mode,to:start,via:{...route,lead:null},
            phase:route.phase,end:reverse?0:1}
        }
      }
      const prev=interrupted?.mode??mode
      const manual=near&&prev&&(user||interrupted)
      const source=manual?(interrupted?.to??preset(prev,focus,level)):pose
      const lead=manual?interrupted?.via?{...interrupted,begin:interrupted.phase}:
        {mode:prev,from:pose,to:source,roof:prev===1?barrier(focus,pose.eye,source.eye):0}:null
      mode=index
      destination=site
      level=reading
      user=false
      clear()
      if(!motion || length(sub(next.eye,pose.eye))+length(sub(next.target,pose.target))<.0001) {
        focus=site
        pose=next
        route=null
      } else {
        const wide=length(sub(source.target,next.target))
        const peak=Math.max(3000,wide*.69)
        const arc=overview||distant?.168:(index===3||prev===3)?.602:.153
        let waypoints=[],times=[0,1],duration=980
        if(distant){
          const target=lerp(source.target,next.target,.5)
          const middle={eye:add(target,[0,peak,peak*.62]),target,fov:51}
          waypoints=[gate(focus),middle,gate(site)]
          times=[0,.206,.5,.794,1]
          duration=3400
        }else if(overview){
          if(near||index){
            waypoints=[gate(index?site:focus)]
            times=[0,index?.608:.392,1]
            duration=2590
          }
          if(index)focus=site
        }else if((index===3||prev===3)&&(index===2||prev===2||index===4||prev===4)
          ||site.id==='wag'&&(prev===4||index===4)){
          waypoints=[mapPose({eye:[1.78,9.2,5.1],target:[-.27,4,0],fov:44},v=>world(v,site))]
          times=[0,.5,1]
          duration=1480
        }
        const extra=lead?.via?Math.min(1050,100+lead.via.duration*Math.abs(lead.begin-lead.end)*.72):
          lead?Math.min(1360,440+length(sub(pose.eye,source.eye))*31+(lead.roof?380:0)):0
        if(lead&&same&&index===prev)duration=0
        duration+=extra
        route={from:source,to:next,origin:focus,start:performance.now(),waypoints,times,duration,arc,distant,
          lead,prev:near?prev:0,phase:0,cut:extra/duration,returning:!!lead}
      }
      invalidate()
    }
    function measure(id,value) {
      if(id!==destination.id||level===value)return
      const delta=(value??3.40)-(level??3.40)
      level=value
      if(mode===2&&!user){
        if(route)route.to=preset(mode,destination,level)
        else pose=preset(mode,destination,level)
      }else if(mode===4){
        if(route)route.to=preset(mode,destination,level)
        else pose=mapPose(pose,v=>add(v,[0,delta,0]))
      }
      invalidate()
    }
    function clear() {
      keys.clear()
      touches.clear()
      held=null
      surface?.classList.remove('moving')
    }
    function move(forward,side) {
      if(!forward&&!side)return
      const d=unit(sub(pose.target,pose.eye))
      const heading=unit([d[0],0,d[2]]),right=cross(heading,[0,1,0])
      const shift=add(mul(heading,forward),mul(right,side))
      if(mode===2){
        const {walkMin:min,walkMax:max}=focus
        const eye=local(add(pose.eye,shift),focus).map((v,i)=>clamp(v,min[i],max[i]))
        const delta=sub(world(eye,focus),pose.eye)
        pose=mapPose(pose,p=>add(p,delta))
      } else if(mode===0){
        const center=add(pose.target,shift)
        const delta=sub([clamp(center[0],-30000,28500),0,clamp(center[2],-21400,21900)],pose.target)
        pose=mapPose(pose,p=>add(p,delta))
      }
      user=true
      invalidate()
    }
    function relocate(eye) {
      if(mode===1&&barrier(focus,pose.eye,eye))return
      pose.eye=eye
    }
    function orbit(dx,dy) {
      const {distance,yaw,pitch}=spherical(pose)
      const point=mode>=2
      const yawScale=point?.0029:.0059
      const limit=point?[-1.15,1.34]:mode===0?[Math.max(.13,Math.asin(1200/distance)),1.4]:[.31,1.35]
      const direction=radial(yaw-dx*yawScale,clamp(pitch+dy*yawScale,...limit),distance)
      if(point)pose.target=sub(pose.eye,direction)
      else relocate(add(pose.target,direction))
      user=true
      invalidate()
    }
    function zoom(factor) {
      if(route)return
      const {distance,pitch}=spherical(pose)
      if(!mode||mode===1){
        const [lo,hi]=!mode?[Math.max(2350,1200/Math.sin(pitch)),Math.max(96000,115000/aspect())]:[10,830]
        relocate(add(pose.target,mul(sub(pose.eye,pose.target),clamp(distance*factor,lo,hi)/distance)))
      } else pose.fov=clamp(pose.fov*factor,17,84)
      user=true
      invalidate()
    }
    function bind(el) {
      surface=el
      function spacing(){
        const a=[...touches.values()]
        return a.length<2?null:length(sub(a[0],a[1]))
      }
      el.addEventListener('pointerdown',e=>{
        if(route||e.button>1)return
        el.setPointerCapture(e.pointerId)
        el.focus({preventScroll:true})
        touches.set(e.pointerId,[e.clientX,e.clientY])
        held={x:e.clientX,y:e.clientY,gap:spacing(),pan:e.shiftKey||e.button===1}
        el.classList.add('moving')
      })
      el.addEventListener('pointermove',e=>{
        if(!held||!touches.has(e.pointerId)||route)return
        touches.set(e.pointerId,[e.clientX,e.clientY])
        const gap=spacing()
        if(held.gap&&gap)zoom(clamp(held.gap/gap,.81,1.21))
        else {
          const dx=e.clientX-held.x,dy=e.clientY-held.y
          if(held.pan&&!mode) {
            const scale=spherical(pose).distance*.88/innerHeight
            move(dy*scale,-dx*scale)
          } else orbit(dx,dy)
        }
        held={x:e.clientX,y:e.clientY,gap,pan:held.pan}
      })
      const finish=e=>{
        if(!touches.delete(e.pointerId))return
        const remaining=touches.values().next().value
        held=remaining?{x:remaining[0],y:remaining[1]}:null
        if(!held)el.classList.remove('moving')
      }
      for(const event of ['pointerup','pointercancel','lostpointercapture'])el.addEventListener(event,finish)
      el.addEventListener('wheel',e=>{
        e.preventDefault()
        zoom(Math.exp(clamp(e.deltaY*(e.deltaMode?16:1),-180,180)*.0016))
      },{passive:false})
    }
    function drive(key,on) {
      if(on)keys.add(key)
      else keys.delete(key)
      invalidate()
    }
    function tick(now,animate) {
      const dt=clamp((now-previous)/1000,0,.06)
      previous=now
      if(route){
        const t=animate?clamp((now-route.start)/route.duration):1
        if(t>=1){pose=route.to;route=null;focus=destination}
        else {
          pose=path(route,mix(t,smooth(t),.57))
          route.returning=t<route.cut
          if(route.distant)focus=t<(1+route.cut)/2?route.origin:destination
        }
      } else if(keys.size) {
        const speed=mode===0?spherical(pose).distance*.445:2.21
        const x=Number(keys.has('d'))-Number(keys.has('a'))
        const y=Number(keys.has('w'))-Number(keys.has('s'))
        const k=dt*speed/Math.max(1,Math.hypot(x,y))
        if(mode===0||mode===2)move(y*k,x*k)
        else orbit(-x*dt*140,y*dt*74)
      }
      const basis=projection(pose,focus,aspect())
      return {basis,site:focus,moving:!!route||keys.size>0,mode}
    }
    function resize(){
      if(!user&&!route)pose=preset(mode,destination,level)
      if(route)route.to=preset(mode,destination,level)
      invalidate()
    }
    return {set,measure,tick,bind,drive,clear,zoom,resize,get mode(){return mode},get moving(){return !!route}}
  }
  return {create,projection,cover}
})()
