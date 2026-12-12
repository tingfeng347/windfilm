// Sample contact shadow in the view plane. Depth is stored as 1 - near/Z.
fragment float4 composite(float4 f [[position]],constant Shot& s [[buffer(1)]],texture2d<float> src [[texture(0)]],
                         depth2d<float> zbuf [[texture(1)]],texture2d<float> accum [[texture(2)]]){
    float2 tc=f.xy/s.info.xy;
    float2 p=screenPlane(tc,s);
    float z=zbuf.read(uint2(f.xy));
    float D=.3f/max(.000001f,1-z);
    float3 color=src.read(uint2(f.xy)).xyz;
    float t=s.time.x;
    if(D<470){
        float occ=0;
        float2 dir=rot(float2(1,0),hash21(f.xy)*tau);
        float scale=clamp(.89f/(D*s.eye.w),.0025f,.023f);
        for(int i=1;i<=16;i++){
            float2 uv=tc+dir*float2(1,1/s.right.w)*scale*(float(i)/16.f);
            float dist=.3f/max(1.e-6f,1-zbuf.sample(lin,uv));
            float sep=(D-dist)/(.20f+.017f*D);
            occ+=smoothstep(.02f,.52f,sep)*(1-smoothstep(1.15f,3.5f,sep));
            dir=rot(dir,2.39996323f);
        }
        color*=pow(1-.81f*occ/16,1.8f);
    }
    if(t>=10.f){
        for(int i=0;i<3;i++){
            float3 port=float3(engineXY(i),50.1f);
            float d=length(port-s.eye.xyz);
            float2 nozzle=projectV(port-s.eye.xyz,s);
            float r=3.4f/d;
            float2 offset=(p-nozzle)/r;
            float intensity=burn(t,i);
            float2 jet=projectV(port+float3(0,0,min(20.f,d*.42f))-s.eye.xyz,s)-nozzle;
            jet/=r;
            float travel=dot(offset,jet)/max(.0001f,dot(jet,jet));
            float along=clamp(travel,0.f,1.f);
            float w=length(offset-along*jet);
            float3 blue=float3(.094,.42,1.28);
            float plume=exp(-w*w*1.24f)*exp(-along*3.5f);
            float3 flame=blue*(plume*.65f+.066f*g(length(offset)*.58f));
            float streak=exp(-abs(offset.x)*.28f)*(.11f*g(offset.y*22)+.018f*g(offset.y*4.8f));
            color+=intensity*(flame+blue*streak);
        }
    }
    if(s.time.z>.5f)color=mix(accum.read(uint2(f.xy)).rgb,color,1.f/(s.time.z+1));
    return float4(color,1);
}
fragment float4 downsample(float4 f [[position]],constant Shot& s [[buffer(1)]],texture2d<float> src [[texture(0)]]){
    float2 delta=1.f/float2(src.get_width(),src.get_height());
    float2 p=f.xy/floor(.5f/delta);
    float3 c=src.sample(lin,p).rgb*.25f;
    for(int i=0;i<4;i++){
        float2 offset=float2((i&1)?1:-1,(i&2)?1:-1)*delta;
        c+=src.sample(lin,p+offset).rgb*.125f;
        c+=src.sample(lin,p+offset*2).rgb*.0625f;
    }
    return float4(c,1);
}
float3 film(float3 c){
    c=max(c,0.f);
    float3 y=c*(2.51f*c+.03f)/(c*(2.43f*c+.59f)+.14f);
    return pow(saturate(y),float3(.4545f));
}
fragment float4 grade(float4 f [[position]],constant Shot& s [[buffer(1)]],
                      texture2d<float> frame [[texture(0)]],array<texture2d<float>,7> glow [[texture(1)]]){
    float t=s.time.x;
    float2 uv=f.xy/s.info.xy,lens=uv-.5f;
    float radial=dot(lens,lens);
    float2 ca=lens*(.00182f*radial);
    float3 c=frame.sample(lin,uv).rgb;
    c.r=frame.sample(lin,uv+ca).r;c.b=frame.sample(lin,uv-ca).b;
    float3 halo=0;
    for(int i=0;i<7;i++){
        float3 spread=glow[i].sample(lin,uv).rgb;
        halo+=spread*(.049f+.011f*i);
    }
    c+=halo*.39f;
    c*=1.f-.76f*radial;
    // Expose the exit and match the arrival in a single lens flash.
    float flare=g((t-22.984f)*8.f)*3.7f+g((t-14.983f)*9.8f)*1.42f;
    c+=flare*float3(.79,.888,1);
    c=film(c*.97f);
    c=(c-.028f)*1.029f;
    float grain=(hash21(f.xy+fract(t)*371)-.5f)*(.017f+.012f*c.g);
    return float4(saturate(c+grain),1);
}
