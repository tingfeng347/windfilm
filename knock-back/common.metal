#include <metal_stdlib>
using namespace metal;
typedef float4 Q;
constant float pi=3.14159265359f;
constant float tau=6.28318530718f;
constexpr sampler lin(coord::normalized,address::clamp_to_edge,filter::linear);
constexpr sampler rpt(coord::normalized,address::repeat,filter::linear);
constexpr sampler tile(coord::normalized,address::repeat,filter::linear,mip_filter::linear,max_anisotropy(4));
constexpr sampler triLin(coord::normalized,address::clamp_to_edge,filter::linear,mip_filter::linear);
vertex float4 screen(uint i [[vertex_id]]){
    return float4(i==1?3.f:-1.f,i==2?3.f:-1.f,0.f,1.f);
}
float2 rot(float2 p,float a){float c=cos(a),s=sin(a);return float2(c*p.x-s*p.y,s*p.x+c*p.y);}
float sq(float x){return x*x;}
float g(float x){return exp(-x*x);}
float fall(float lo,float hi,float x){return 1-smoothstep(lo,hi,x);}
float2 hash22(float2 p){
    float3 p3=fract(p.xyx*float3(.1031,.1030,.0973));
    p3+=dot(p3,p3.yzx+33.33f);
    return fract((p3.xx+p3.yz)*p3.zy);
}
float hash21(float2 p){return hash22(p).x;}
float4 tex(texture2d<float> n,float2 p){
    return n.sample(rpt,(p+.5f)/512.f,level(0));
}
float4 noise(texture2d<float> n,float2 p){
    float2 f=fract(p);return tex(n,floor(p)+f*f*(3-2*f))-.5f;
}
float3 vol(texture2d<float> n,float3 p){
    float3 f=fract(p);f=f*f*(3-2*f);
    float2 o=float2(89,17);
    float2 uv=floor(p.xy)+f.xy+floor(p.z)*o;
    return mix(tex(n,uv).xyz,tex(n,uv+o).xyz,f.z)-.5f;
}
float3 fBm(texture2d<float> n,float2 p,int k,float r=.57f){
    float3 sum=0;float w=.63f;
    for(int i=0;i<k;++i){
        sum+=w*noise(n,p).xyz;
        p=float2(1.706f*p.x-1.22f*p.y,1.22f*p.x+1.706f*p.y)+27.11f;
        w*=r;
    }
    return sum;
}
float3 vfBm(texture2d<float> n,float3 p,int k){
    float3 sum=0;float w=.658f;
    for(int i=0;i<k;++i){
        sum+=w*vol(n,p);p=float3(1.5f*p.y-1.37f*p.z,1.37f*p.y+1.5f*p.z,2.04f*p.x)+18.13f;w*=.579f;
    }
    return sum;
}
