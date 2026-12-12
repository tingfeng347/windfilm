float sq(float x){return x*x;}
float g(float x){return exp(-x*x);}
float hash21(float2 p){
    float3 p3=fract(p.xyx*float3(.1031,.1030,.0973));
    p3+=dot(p3,p3.yzx+33.33f);
    return fract((p3.x+p3.y)*p3.z);
}
float noise2(float2 p){
    float2 i=floor(p),a=fract(p);a=a*a*(3-2*a);
    return mix(mix(hash21(i),hash21(i+float2(1,0)),a.x),mix(hash21(i+float2(0,1)),hash21(i+1),a.x),a.y);
}
struct Point{float4 p,n,a;};
struct BoneFrame{float3 x,y,z,o;};
float3 apply(BoneFrame b,float3 p){return b.x*p.x+b.y*p.y+b.z*p.z;}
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
vertex Out model(uint i [[vertex_id]],device const Point *v [[buffer(0)]],constant Shot &s [[buffer(1)]],device const BoneFrame *bones [[buffer(2)]]){
    Point a=v[i];BoneFrame b=bones[int(a.a.z)];float3 p=apply(b,a.p.xyz)+b.o;
    if(a.p.w>=ST_KOI && a.p.w<=ST_JEWEL){
        float u=saturate((s.time.x-6.43f)/1.06f);
        float t=min(s.time.x,6.43f)+1.06f*(u-u*u*u+.5f*u*u*u*u);
        float waveWeight=smoothstep(-1.f,2.7f,a.p.x);
        float wave=4.36f*t-1.63f*a.p.x+a.a.w;
        p+=waveWeight*waveWeight*(b.z*(.524f*sin(wave))+b.y*(.118f*cos(wave*.82f)));
    }
    if(a.p.w==ST_ROTOR){
        float2 center=sign(a.p.xz)*float2(.339f,.308f);
        float u=saturate((s.time.x-6.43f)/1.06f);
        float sec=min(s.time.x,6.43f)+1.06f*(u-u*u*u+.5f*u*u*u*u);
        float2 q=rot(a.p.xz-center,sec*sign(center.x*center.y)*72.f);
        p+=b.x*(q.x+center.x-a.p.x)+b.z*(q.y+center.y-a.p.z);
    }
    return {projectPos(p-s.eye.xyz,s),p,apply(b,a.n.xyz),a.p.xyz,a.a.xy,float3(a.p.w,a.n.w,a.a.w)};
}
