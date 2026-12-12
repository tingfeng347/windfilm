fragment float4 composite(float4 f [[position]],constant Shot& s [[buffer(1)]],texture2d<float> src [[texture(0)]],
                         depth2d<float> zbuf [[texture(1)]],texture2d<float> accum [[texture(2)]],texture2d<float> noise[[texture(3)]]){
    float z=zbuf.read(uint2(f.xy));
    float3 color=src.read(uint2(f.xy)).xyz;
    if(s.stage.x==RING){
        float3 rd=getRay(f.xy,s);
        color=finalAir(color,rd,z==0?1e7f:s.up.w/(z*dot(s.ahead.xyz,rd)),s,noise);
    }else{
        float3 rd=getRay(f.xy,s);
        float j=fract(hash21(f.xy)+s.time.z*.61803399f);
        color=airLight(color,rd,z==0?1e7f:s.up.w/(z*dot(s.ahead.xyz,rd)),s,noise,j);
    }
    if(s.time.z>.5f)color=mix(accum.read(uint2(f.xy)).rgb,color,1.f/(s.time.z+1));
    float blur=s.stage.y*(1-s.ahead.w*z/s.up.w)/(2*s.eye.w*s.ahead.w);
    return float4(max(color,0.f),clamp(blur,-.044f,.044f));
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
fragment float4 grade(float4 f [[position]],constant Shot& s [[buffer(1)]],
                      texture2d<float> frame [[texture(0)]],array<texture2d<float>,8> glow [[texture(1)]]){
    float t=s.time.x;
    float2 uv=f.xy/s.info.xy,lens=uv-.5f;
    float radial=dot(lens,lens);
    if(s.stage.x!=RING&&s.stage.x!=CLOSE){
        // Water on the optical flat. Separate slow gravity paths from rain in the scene.
        float t0=hardRain(t);
        float cover=t<17?1-smoothstep(12.68f,16.22f,t):smoothstep(17.f,18.34f,t)*(1-smoothstep(20.6f,22.7f,t));
        for(int i=0;i<2;i++){
            float grid=i==0?5.4f:12.9f;
            float2 coord=uv*float2(1,.5625f)*grid+15*i;
            float2 p=fract(coord)-.5f;
            float seed=hash21(floor(coord)+.12f);
            float age=fract(7.1f*seed+(t<17?t0:t-17)*(.15f+seed*.14f));
            p-=.48f*(float2(fract(seed*31.f),seed)-.5f);
            p.y-=.22f*age*age;
            float r=(.018f+.094f*sq(fract(seed*45.7f)))*smoothstep(.21f,.37f,length(lens));
            p.y*=.74f;
            float d=length(p)/max(.0001f,r);
            float mask=(1-smoothstep(.42f,1.32f,d))*cover*smoothstep(0.f,.16f,age)*(1-smoothstep(.69f,1.f,age));
            uv+=mask*p*float2(.74,1.32)/grid;
        }
    }
    float2 ca=lens*(.00191f*radial);
    float3 c=frame.sample(lin,uv).rgb;
    c.r=frame.sample(lin,uv+ca).r;c.b=frame.sample(lin,uv-ca).b;
    float3 halo=0;
    for(int i=0;i<8;i++){
        float3 spread=glow[i].sample(lin,uv).rgb;
        halo+=spread*(.022f+.004f*i);
    }
    c+=halo*float3(.78,.74,.8);
    c*=1.f-.91f*radial;
    if(s.stage.x!=RING){
        c=max(float3(0),c-float3(.003,.0064,.009));
        c*=float3(.96,.936,.917);
        if(s.stage.x==CLOSE){
            float2 q=projectPos(s.data.xyz-s.eye.xyz,s).xy/dot(s.data.xyz-s.eye.xyz,s.ahead.xyz);
            float2 delta=uv-.5f-q*float2(.5,-.5);
            c+=ice*.039f*g((delta.y+.05f)*177)*g(delta.x*4);
        }
    }
    c=film(c*.986f);
    c=(c-.021f)*1.023f;
    float grain=(hash21(f.xy+fract(t)*317)+hash21(f.xy*1.35f+fract(t)*91)-1)*(.018f+.018f*c.g);
    return float4(saturate(c+grain)*(1-step(29.58f,t)),1);
}
