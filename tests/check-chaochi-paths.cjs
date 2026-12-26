// Sample the actual camera controller against the shipped triangles, without
// a GPU. Observations are never overwritten. The extra heights are margins
// for checking clearance at the ends of the ruler, not inputs to the viewer.
const {readFileSync}=require('node:fs')
const {join}=require('node:path')
const assert=require('node:assert/strict')
const dir=join(__dirname,'../build/chaochi/meshes')
const scene=require(join(dir,'scene.json'))
const source=readFileSync(join(__dirname,'../twins/chaochi/web/camera.js'),'utf8')
const clock={now:()=>0}
// Measured from the viewport bottom to the top of #compare at 100% zoom.
function clearance(w,h){
  if(h<=520&&w>=480)return 86
  if(w<=820)return h<=600?145:152
  return h<=600?94:w<=1120?103:110
}
const create=Function('scene','performance','innerWidth','innerHeight','inset',
  source+'\nreturn ChaochiCamera.create(scene,()=>{},()=>innerHeight-inset)')
const sub=(a,b)=>[a[0]-b[0],a[1]-b[1],a[2]-b[2]]
const dot=(a,b)=>a[0]*b[0]+a[1]*b[1]+a[2]*b[2]
const cross=(a,b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]]
function hit(origin,dir,a,b,c){
  const e=sub(b,a),f=sub(c,a),r=cross(dir,f),det=dot(e,r)
  if(Math.abs(det)<1e-9)return false
  const w=sub(origin,a)
  const u=dot(w,r)/det
  if(u<0||u>1)return false
  const q=cross(w,e),v=dot(dir,q)/det
  if(v<0||u+v>1)return false
  const k=dot(f,q)/det
  return k>=0&&k<=1
}
function bins(a,b,c,visit){
  const lo=i=>Math.floor(Math.min(a[i],b[i],c[i])/2)
  const hi=i=>Math.floor(Math.max(a[i],b[i],c[i])/2)
  const x0=lo(0),y0=lo(1),z0=lo(2),x1=hi(0),y1=hi(1),z1=hi(2)
  for(let z=z0;z<=z1;++z)for(let y=y0;y<=y1;++y)
    for(let x=x0;x<=x1;++x)if(visit(x+512*(y+z*512)))return true
  return false
}
const cover=Function(source+'\nreturn ChaochiCamera.cover')()
function mesh(key){
  const data=readFileSync(join(dir,key+'.mesh'))
  const n=data.readUInt32LE(0),m=data.readUInt32LE(4)
  const site=scene.stations.find(s=>key===s.id||key===s.id+'-afloat')
  cover(site,{nv:n,ni:m,raw:data.buffer.slice(data.byteOffset,data.byteOffset+data.byteLength)},key===site.id?0:4.3)
  const v=new Float32Array(data.buffer,data.byteOffset+8,n*8)
  const t=new Uint32Array(data.buffer,data.byteOffset+8+n*32,m)
  const point=i=>[v[t[i]*8],v[t[i]*8+1],v[t[i]*8+2]]
  const grid=new Map()
  for(let i=0;i<m;i+=3)bins(point(i),point(i+1),point(i+2),id=>{
    if(!grid.has(id))grid.set(id,[])
    grid.get(id).push(i)
  })
  return (from,to)=>{
    const d=sub(to,from)
    return bins(from,to,to,id=>grid.get(id)?.some(i=>hit(from,d,point(i),point(i+1),point(i+2))))
  }
}
const sites=scene.stations.map(s=>s.id)
const meshes=Object.fromEntries(sites.map(id=>[id,[mesh(id),mesh(id+'-afloat')]]))
let tested=0,near=0
function check(from,i,to,j,value,gesture=0,interrupt=null){
  const w=Number(process.argv[2])||1440,h=Number(process.argv[3])||900
  const camera=create(scene,clock,w,h,clearance(w,h))
  const height=id=>id==='wag'?null:value
  camera.set(i,from,height(from),false)
  let prev,last
  function sample(t){
    const {basis,site,moving}=camera.tick(t,true)
    const {eye,ahead}=basis
    assert.ok([...eye,...ahead].every(Number.isFinite))
    if(Math.hypot(...eye)<210){
      near++
      const id=site.id,level=height(id)??0
      const [pier,vessels]=meshes[id]
      const start=id===last?prev:eye
      const end=eye.map((v,i)=>v+.096*ahead[i])
      const offset=[0,level,0]
      if(eye[1]<=level+.045||pier(start,end)||vessels(sub(start,offset),sub(end,offset)))
        assert.fail([from,i,to,j,value,t,eye].join(' '))
      prev=eye
      last=id
    }else last=null
    return moving
  }
  if(gesture){
    const events={}
    camera.bind({classList:{add(){},remove(){}},focus(){},setPointerCapture(){},
      addEventListener(type,fn){events[type]=fn}})
    const event=k=>({pointerId:1,button:0,clientX:k*(gesture-4.5)*3.2,clientY:k*(gesture%4-2)*2})
    events.pointerdown(event(0))
    if(i===2)camera.drive(gesture%2?'w':'s',true)
    for(let k=1;k<=52;k++){
      if(i===1)camera.zoom(gesture%2?.96:1.036)
      events.pointermove(event(k))
      sample(k*60)
    }
    events.pointerup(event(52))
  }
  camera.set(j,to,height(to))
  if(interrupt){
    const [delay,final]=interrupt
    if(!sample(delay))return
    camera.set(final,to,height(to))
  }
  for(let t=0;t<5000;t+=10)if(!sample(t)){tested++;return}
  assert.fail('Camera did not settle')
}
for(const id of sites){
  for(const level of id==='wag'?[null]:[3.4,1.5,0,4.3,-.8])
    for(let i=0;i<=4;i++)for(let j=0;j<=4;j++)if(i!==j)check(id,i,id,j,level)
  for(const dest of sites)if(id!==dest)
    for(let j=1;j<=4;j++)check(id,j,dest,j,3.4)
}
assert.equal(tested,788)
for(const id of sites)for(let i=1;i<=4;i++)for(let j=0;j<=4;j++)
  for(let g=1;g<=8;g++)check(id,i,id,j,3.4,g)
assert.equal(tested,1908)
for(const id of sites)for(let i=0;i<=4;i++)for(let j=0;j<=4;j++)if(i!==j)
  for(let k=0;k<=4;k++)if(k!==j)
    for(const delay of [120,390,680,940,1610,1940,2240])check(id,i,id,j,3.4,0,[delay,k])
assert.equal(tested,4820)
console.log(tested,'camera routes,',near,'near-station samples passed')
