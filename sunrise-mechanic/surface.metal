struct Point{float4 p,n,a;};
struct BoneFrame{float3 x,y,z,o;};
float3 apply(BoneFrame b,float3 p){return b.x*p.x+b.y*p.y+b.z*p.z;}
struct Out{
    float4 clip [[position]];
    float3 pos,nrm,local;
    float2 uv;
    float3 prop [[flat]];
};
float3 lightSpace(float3 p,constant Shot &s){
    p-=s.origin.xyz;
    return float3(dot(p,s.lx.xyz)/s.lx.w,dot(p,s.ly.xyz)/s.lx.w,.5f-dot(p,s.light.xyz)/s.ly.w);
}
float3 position(Point v,BoneFrame b,constant Shot &s){
    float3 p=v.p.xyz;
    if((v.p.w==BUTTON||v.p.w==EYE||v.p.w==PUPIL||v.p.w==SCLERA)&&v.a.z==4)p.z-=s.stage.z*.012f;
    if(s.stage.x==DECK&&v.a.z==26){
        // The lash pivots down. Both canthi and the crease stay attached to the cheek.
        float arc=max(0.f,cos((abs(p.x)-.0375f)*71.3998f));
        float lower=s.stage.z*arc*(v.p.w==SKIN ? 1-v.a.y : 1);
        p.y-=.01433f*lower;p.z+=.00168f*lower;
    }
    if(v.p.w==BIRD&&abs(v.a.w)>.1f){
        float t=s.time.x,idx=v.a.z-150,u=v.a.x, phase=t*(10.4f+sin(idx*3.68f)*1.81f)+idx*8.775f;
        float h=(.28f+.72f*smoothstep(-.4f,.3f,sin(idx*5.08f+3*t)))*sin(phase-1.44f*u);
        p.y+=u*h*.81f;p.z*=1-.188f*sq(h);
    }
    return apply(b,p)+b.o;
}
vertex float4 shadow(uint i [[vertex_id]],device const Point *v [[buffer(0)]],constant Shot &s [[buffer(1)]],device const BoneFrame *bones [[buffer(2)]]){
    Point a=v[i];if((s.stage.x==ARK&&a.a.w>730)||(s.stage.x==VAULT&&a.a.w>700)||a.p.w==DUST||a.p.w==LOGO||a.p.w==STEAM||a.p.w==SPARK||a.p.w==PLUME)return float4(2,2,0,1);
    float3 p=position(a,bones[int(a.a.z)],s);return float4(lightSpace(p,s),1);
}
vertex Out model(uint i [[vertex_id]],device const Point *v [[buffer(0)]],constant Shot &s [[buffer(1)]],device const BoneFrame *bones [[buffer(2)]]){
    Point a=v[i];BoneFrame b=bones[int(a.a.z)];float3 p=position(a,b,s);
    float3 dir=p-s.eye.xyz;
    float z=dot(dir,s.ahead.xyz);
    float2 xy=float2(dot(dir,s.right.xyz),dot(dir,s.up.xyz))/(s.eye.w*float2(1,s.right.w));
    xy-=s.info.zw*float2(2,-2)*z/s.info.xy;
    return {float4(xy,s.up.w,z),p,apply(b,a.n.xyz),a.p.xyz,a.a.xy,float3(a.p.w,a.n.w,a.a.w)};
}
float visibility(float3 p,float3 N,constant Shot &s,depth2d<float> map){
    constexpr sampler pc(coord::normalized,filter::linear,address::clamp_to_edge,compare_func::less_equal);
    float tex=s.lx.w/float(map.get_width());
    float3 v=lightSpace(p+N*tex*1.74f+s.light.xyz*tex*.56f,s);
    float2 uv=v.xy*float2(.5f,-.5f)+.5f;
    float d=v.z-.000017f;
    float inner=max(abs(v.x),abs(v.y));
    if(inner>1||abs(v.z-.5f)>.5f)return 1;
    float result=0;
    for(int j=0;j<4;j++){
        float2 offset=float2(j&1,j>>1)-.5f;
        result+=map.sample_compare(pc,uv+offset*(1.34f/float(map.get_width())),d);
    }
    return mix(result*.25f,1.f,smoothstep(.89f,1.f,inner));
}
float micro(float3 N,float3 L,float3 V,float a){
    float3 H=normalize(L+V);
    float h=saturate(dot(N,H)),l=saturate(dot(N,L)),v=saturate(dot(N,V));
    float f=.13f+.87f*powr(1-saturate(dot(H,V)),5.f);
    return min(6.f,a*a*f/(4*sq(h*h*(a*a-1)+1)*(v+.17f)))*smoothstep(0.f,.18f,l);
}
float2 proj(float3 p,float3 N){
    float3 a=abs(N);return a.z>max(a.x,a.y)?p.xy:a.y>a.x?p.xz:p.yz;
}
