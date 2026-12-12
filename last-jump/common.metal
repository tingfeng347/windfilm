#include <metal_stdlib>
using namespace metal;
constant float pi=3.14159265359f;
constant float tau=6.28318530718f;
struct Shot{float4 eye, right, up, ahead, light, lx, ly, info, time;};
constexpr sampler lin(coord::normalized,address::clamp_to_edge,filter::linear);
constexpr sampler rpt(coord::normalized,address::repeat,filter::linear);
constexpr sampler skyFilter(coord::normalized,address::repeat,filter::linear,mip_filter::linear);
vertex float4 screen(uint i [[vertex_id]]){
    return float4(i==1?3.f:-1.f,i==2?3.f:-1.f,.9999999f,1.f);
}
float2 rot(float2 p,float angle){float c=cos(angle),s=sin(angle);return float2(c*p.x-s*p.y,s*p.x+c*p.y);}
float2 screenPlane(float2 uv,constant Shot &s){
    return (uv-.5f)*float2(2,-2*s.right.w)*s.eye.w;
}
float2 projectV(float3 dir,constant Shot &s){
    return float2(dot(dir,s.right.xyz),dot(dir,s.up.xyz))/max(.001f,dot(dir,s.ahead.xyz));
}
float3 ray(float2 p,constant Shot &s){return normalize(s.ahead.xyz+s.right.xyz*p.x+s.up.xyz*p.y);}
float sq(float v){return v*v;}
float g(float x){return exp(-x*x);}
float3 hash23(float2 p) {
    float3 p3=fract(float3(p.xyx)*float3(.1031,.1030,.0973));
    p3+=dot(p3,p3.yzx+33.33);
    return fract((p3.xxy+p3.yzz)*p3.zyx);
}
float hash21(float2 p){return hash23(p).x;}
float val(texture2d<float> n,float2 p){return n.sample(rpt,(p+.5f)/512.f,level(0)).x;}
float clouds(texture2d<float> n,float2 p,int count){
    float f=0,w=.55;
    for(int i=0;i<count;i++){
        f+=(val(n,p)-.5f)*w;
        p=float2(p.x*1.59-p.y*1.28,p.y*1.59+p.x*1.28)+7.421;
        w*=.555;
    }
    return f;
}
float burn(float t,int m){
    float on=t-10.35f-float(m)*.60f;
    return (.025f+smoothstep(-.085f,.085f,on)*(1+.7f*g((on-.08f)*8.f)))*(1-.92f*smoothstep(23.f,25.f,t));
}
float2 engineXY(int m){return float2((m-1)*10,m==1?2:-1);}
