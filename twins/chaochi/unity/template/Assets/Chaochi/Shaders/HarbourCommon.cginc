#ifndef CHAOCHI_AIR_INCLUDED
#define CHAOCHI_AIR_INCLUDED
#include "UnityCG.cginc"
float chHash(float2 p) {
    float3 q=frac(p.xyx*float3(.1031,.1030,.0973));
    q+=dot(q,q.yzx+33.33);
    return frac((q.x+q.y)*q.z);
}
float chNoise(float2 p) {
    float2 a=floor(p), f=frac(p);
    float2 w=f*f*(3.-2.*f);
    return lerp(lerp(chHash(a),chHash(a+float2(1,0)),w.x),
                lerp(chHash(a+float2(0,1)),chHash(a+1.),w.x),w.y);
}
float2 chTurn(float2 p) {return float2(.8*p.x-.6*p.y,.6*p.x+.8*p.y);}
float chField(float2 uv) {
    return .53*chNoise(uv)+.28*chNoise(chTurn(uv)*2.17)+.13*chNoise(uv*4.33)+.06*chNoise(uv.yx*8.81);
}
float3 chColor(float3 v) {
    #ifdef UNITY_COLORSPACE_GAMMA
    return v;
    #else
    return GammaToLinearSpace(v);
    #endif
}
float3 chHaze(float3 dir) {
    return lerp(float3(.694,.827,.886),float3(1.,.924,.821),.87*pow(saturate(dot(dir,normalize(float3(.53,.69,.51)))),5.));
}
float3 chSky(float3 dir) {
    float h=max(0.,dir.y+.11*smoothstep(6000.,19000.,_WorldSpaceCameraPos.y));
    float3 base=lerp(chHaze(dir),float3(.19,.465,.719),1.-exp2(-h*4.8));
    float2 uv=chTurn(dir.xz)*3.2/(h+.16)+float2(.003,.0003)*_Time.y;
    float wide=chField(uv*.73), cloud=chField(uv*2.35+wide);
    float cloudCover=smoothstep(.50,.68,wide*.62+cloud*.38)*smoothstep(.006,.085,h);
    float3 cloudLight=lerp(float3(.687,.783,.838),float3(1.07,1.04,1.),saturate(.68+(cloud-wide)*1.36));
    float sun=saturate(dot(dir,normalize(float3(.53,.69,.51))));
    return lerp(base,cloudLight,cloudCover*.93)+float3(1.,.87,.7)*(.24*pow(sun,21.)+1.7*pow(sun,520.));
}
#endif
