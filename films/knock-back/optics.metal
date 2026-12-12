fragment float4 composite(float4 f [[position]],constant Shot& s [[buffer(1)]],texture2d<float> src [[texture(0)]],
                         depth2d<float> zbuf [[texture(1)]],texture2d<float> accum [[texture(2)]]){
    float2 tc=f.xy/s.info.xy;
    float z=zbuf.read(uint2(f.xy));
    float D=s.up.w/max(.00000051f,z);
    float3 c=src.read(uint2(f.xy)).xyz;
    float scale=2*D*s.eye.w;
    if(D<84&&D>0){
        float occ=0;
        float2 dir=rot(float2(1,0),(hash21(f.xy)+.381966f*s.time.z)*tau);
        float size=clamp(.182f/scale,.0061f,.037f);
        for(int i=0;i<21;i++){
            float u=(i+.44f)/21;
            float2 uv=tc+dir*float2(1,1/s.right.w)*size*u;
            float d=s.up.w/max(.00000021f,zbuf.sample(lin,uv));
            float delta=(D-d)/(size*u*scale+.001f);
            occ+=smoothstep(.16f,.81f,delta)*fall(1.82f,4.2f,delta);
            dir=rot(dir,2.39996323f);
        }
        c*=exp(-1.44f*occ/21);
    }
    if(s.time.z>.5f)c=mix(accum.read(uint2(f.xy)).rgb,c,1.f/(s.time.z+1));
    float blur=s.take.y*(1-s.ahead.w*z/s.up.w)/(2*s.eye.w*s.ahead.w);
    return float4(max(c,0.f),clamp(blur,-.035f,.035f));
}
fragment float4 aperture(float4 f [[position]],constant Shot&s[[buffer(1)]],texture2d<float> src[[texture(0)]]){
    float2 uv=f.xy/s.info.xy;
    float4 center=src.read(uint2(f.xy));
    float radius=abs(center.a);
    if(radius*s.info.x<.71f)return center;
    float2 dir=rot(float2(1,0),hash21(f.xy*.38f)*tau);
    float mass=1.f;float3 color=center.rgb;
    int n=radius>.015f?103:radius>.007f?47:24;
    for(int j=0;j<n;j++){
        float q=sqrt((j+.71f)/n);
        float2 tc=uv+dir*float2(1,1/s.right.w)*radius*q;
        float4 v=src.sample(lin,tc);
        float w=smoothstep(.62f,1.f,(abs(v.a)+.00034f)/(radius*q+.00001f));
        w*=1+min(1.9f,max(v.g,v.r))*.53f;
        if(center.a<0&&v.a>0)w=1;
        mass+=w;color+=w*v.rgb;
        dir=float2(-.7373689f*dir.x-.6754903f*dir.y,.6754903f*dir.x-.7373689f*dir.y);
    }
    return float4(color/mass,1);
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
fragment float4 grade(float4 f [[position]],constant Shot& s [[buffer(1)]],texture2d<float> frame [[texture(0)]],array<texture2d<float>,8> glow [[texture(1)]]){
    float2 uv=f.xy/s.info.xy,lens=uv-.5f;
    float radial=dot(lens,lens);
    float2 ca=lens*(.00169f*radial);
    float3 c=frame.sample(lin,uv).rgb;
    c.r=frame.sample(lin,uv+ca).r;c.b=frame.sample(lin,uv-ca).b;
    float3 halo=0;
    for(int i=0;i<8;i++){
        float3 spread=glow[i].sample(lin,uv).rgb;
        halo+=spread*(.014f+.0028f*i)*(.41f+.78f*smoothstep(.16f,1.24f,max(spread.b,spread.r)));
    }
    c+=halo*float3(.895f,.91f,.986f);
    c*=1.f-.87f*radial;
    c=film(max(0.f,c-.00083f)*.964f);
    c=(c-.019f)*1.023f;
    float grain=(hash21(f.xy+fract(s.time.x)*317)+hash21(f.xy*1.35f+fract(s.time.x)*91)-1)*(.012f+.017f*c.g);
    return float4(saturate(c+grain),1);
}
