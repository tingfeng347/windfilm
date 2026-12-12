#include <metal_stdlib>
using namespace metal;
constant float pi=3.14159265359f;
constant float tau=6.28318530718f;
constexpr sampler lin(coord::normalized,address::clamp_to_edge,filter::linear);
constexpr sampler rpt(coord::normalized,address::repeat,filter::linear);
constexpr sampler skyFilter(coord::normalized,address::repeat,filter::linear,mip_filter::linear);
vertex float4 screen(uint i [[vertex_id]]){
    return float4(i==1?3.f:-1.f,i==2?3.f:-1.f,.9999999f,1.f);
}
float2 rot(float2 p,float angle){float c=cos(angle),s=sin(angle);return float2(c*p.x-s*p.y,s*p.x+c*p.y);}
typedef float4 Q;
