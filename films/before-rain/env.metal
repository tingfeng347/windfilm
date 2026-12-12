float3 fogColor(float3 rd,constant Shot&s){
    float3 teal=float3(.013,.056,.089),red=float3(.068,.013,.019);
    return mix(teal,red,(.6f+.4f*sin(rd.z*6))*smoothstep(-.25f,.99f,rd.x))*(.72f+.41f*rd.y);
}
float3 nightFog(float3 col,float3 p,float3 rd,constant Shot&s){
    float d=length(p-s.eye.xyz);
    float a=.026f*min(60.f,d)+.008f*max(0.f,d-60.f);
    return mix(fogColor(rd,s),col,exp(-a/(1+.006f*abs(s.eye.y))));
}
fragment float4 drawSky(float4 f [[position]],constant Shot&s[[buffer(1)]],texture2d<float> noise[[texture(0)]]){
    float3 r=getRay(f.xy,s);
    if(s.stage.x==RING)return float4(finalSky(r,s,noise),1);
    return float4(fogColor(r,s),1);
}
fragment float4 material(Out v [[stage_in]],constant Shot &s[[buffer(1)]],texture2d<float> noise[[texture(0)]],texture2d<float> mirror[[texture(1)]]){
    int m=int(v.prop.x);float tone=v.prop.y;
    float3 N=normalize(v.nrm),V=normalize(s.eye.xyz-v.pos);
    if(dot(N,V)<0)N=-N;
    if(s.stage.x==RING)return float4(finalShade(v,N,V,m,tone,s,noise),1);
    if(s.stage.w>0.5f&&v.pos.y<0.f)discard_fragment();
    float3 c;
    if(m>=100)c=streetShade(v,N,V,m,tone,s,noise);
    else if(m==ROAD){
        float2 tc=v.clip.xy/s.info.xy;
        c=wetStreet(v.pos,tc,V,s,mirror,noise);
        return float4(mix(c,fogColor(-V,s),smoothstep(20.f,135.f,length(v.pos-s.eye.xyz))),1);
    }else c=metalProp(v,N,V,m,tone,s,noise);
    return float4(nightFog(c,v.pos,-V,s),1);
}
