struct Point{float4 p,n,a;};
struct Bone{float3 x,y,z,o;};
float3 apply(Bone b,float3 p){return b.x*p.x+b.y*p.y+b.z*p.z;}
struct Out{float4 clip [[position]]; float3 pos,nrm,local; float2 uv; float3 prop [[flat]];};
float3 getRay(float2 px,constant Shot&s){
    float2 q=(px+s.info.zw-.5f*s.info.xy)*float2(2,-2)*s.eye.w/s.info.x;
    return normalize(s.ahead.xyz+s.right.xyz*q.x+s.up.xyz*q.y);
}
float4 projectPos(float3 dir,constant Shot&s){
    float z=dot(dir,s.ahead.xyz);
    float2 xy=float2(dot(dir,s.right.xyz),dot(dir,s.up.xyz))/(s.eye.w*float2(1,s.right.w));
    xy-=s.info.zw*float2(2,-2)*z/s.info.xy;
    return float4(xy,s.up.w,z);
}
float2 projectUV(float3 a,constant Shot&s){
    float4 p=projectPos(a-s.eye.xyz,s);
    return p.xy*float2(.5f,-.5f)/p.w+.5f;
}
vertex Out model(uint i [[vertex_id]],device const Point *v [[buffer(0)]],constant Shot &s [[buffer(1)]],device const Bone *bones [[buffer(2)]]){
    Point a=v[i];Bone b=bones[int(a.a.z)];float3 p=apply(b,a.p.xyz)+b.o;
    float3 n=normalize(b.x*a.n.x+b.y*a.n.y+b.z*(a.n.z/dot(b.z,b.z)));
    return {projectPos(p-s.eye.xyz,s),p,n,a.p.xyz,a.a.xy,float3(a.p.w,a.n.w,a.a.w)};
}
float3 lightSpace(float3 p,constant Shot&s,bool far){
    p-=far?float3(0):s.shadow.xyz;
    float range=far?95.f:s.shadow.w;
    return float3(dot(p,s.lx.xyz),dot(p,s.ly.xyz),-dot(p,s.light.xyz))/range;
}
vertex float4 shadowVert(uint i [[vertex_id]],device const Point *v [[buffer(0)]],constant Shot &s [[buffer(1)]],device const Bone *bones [[buffer(2)]]){
    Point a=v[i];Bone b=bones[int(a.a.z)];
    float3 p=lightSpace(apply(b,a.p.xyz)+b.o,s,s.take.w>1.5f);
    return float4(p.xy,.5f+.198f*p.z,1);
}
constexpr sampler shadeS(coord::normalized,address::clamp_to_edge,filter::linear,compare_func::less_equal);
float occlusion(float3 p,float3 normal,constant Shot&s,depth2d<float> map,bool far){
    float bias=1.f/map.get_width();
    float3 coord=lightSpace(p+normal*(far?.041f:.00172f),s,far);
    if(any(abs(coord.xy)>.997f)||abs(coord.z)>2.44f)return 1.f;
    float2 uv=coord.xy*float2(.5f,-.5f)+.5f;
    float z=.5f+.198f*coord.z-bias*.87f;
    float vis=0;
    float2 delta=float2(.71f,.48f)*bias;
    for(int i=0;i<4;i++){
        vis+=map.sample_compare(shadeS,uv+delta,z);delta=float2(-delta.y,delta.x);
    }
    return vis*.25f;
}
float visAt(float3 p,float3 normal,constant Shot&s,depth2d<float> map,depth2d<float> ground){
    return occlusion(p,normal,s,map,false)*occlusion(p,normal,s,ground,true);
}
float specular(float3 n,float3 v,float3 l,float rough){
    float3 h=normalize(v+l);
    float nv=max(dot(n,v),.001f),nl=saturate(dot(n,l));
    float nh=saturate(dot(n,h));
    float a2=sq(sq(rough));
    float den=sq(1.f+sq(nh)*(a2-1));
    float k=.5f*sq(rough);
    return (.25f*a2*nl)/(max(1.e-10f,den)*mix(nv,1.f,k)*mix(nl,1.f,k));
}
