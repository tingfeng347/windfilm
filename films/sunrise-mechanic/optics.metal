// The cloud banks occupy a layer below the catwalk. Integration stops at roofs and ridges.
float noise3(texture2d<float> n,float3 p){
    float z=floor(p.y),f=fract(p.y);
    float2 cell=p.xz+float2(53,97)*z;
    return mix(val(n,cell),val(n,cell+float2(53,97)),f*f*(3-2*f));
}
float vapour(texture2d<float> n,float3 p,float time){
    float3 x=p*float3(.0055,.013,.007)+float3(time*.052f,7.2f,.6f);
    float f=noise3(n,x)*.57f;
    x=x.zxy*2.01f+41.7f;f+=noise3(n,x)*.258f;
    x=x.zxy*2.18f+47.33f;f+=noise3(n,x)*.131f;
    x=x.zxy*1.92f+11.037f;f+=noise3(n,x)*.078f;
    float r=length((p.xz-float2(0,-365))*float2(1.26,.806));
    float path=g((p.y+154+sin(p.x*.0061f)*31)*.014f);
    float coverage=.237f*smoothstep(241.f,1030.f,r);
    return f+path*.21f+coverage-.893f;
}
float3 cloudPass(float3 color,float3 dir,float D,float2 pix,constant Shot &s,texture2d<float> n){
    if(dir.y>-.018f||D<55)return color;
    float t=s.time.x;
    float3 eye=s.eye.xyz;
    float from=(eye.y+24.f)/(-dir.y);
    float to=min((eye.y+291.f)/(-dir.y),min(D/dot(dir,s.ahead.xyz),eye.z+2230.f));
    if(from>=to)return color;
    float step=(to-from)/23.f;
    float transmission=1;
    float3 col=0;
    float jitter=fract(hash21(pix)+s.time.z*.61803f);
    float3 L=s.sun.xyz;
    for(int i=0;i<23;i++){
        float3 p=eye+dir*(from+(float(i)+jitter)*step);
        float r=length(p.xz-float2(0,-356));
        if(r>1570)continue;
        float den=vapour(n,p,t);
        if(den>.001f){
            float lim=smoothstep(-282.f,-218.f,p.y)*(1-smoothstep(-78.f,-31.f,p.y));
            float coverage=lim*smoothstep(0.f,.203f,den)*(1-smoothstep(1182.f,1570.f,r));
            float lit=saturate(.61f+3.14f*(den-vapour(n,p+L*39+float3(0,12,0),t))-.951f*den+.0013f*(p.y+148));
            float3 dye=mix(float3(.091,.142,.242),float3(.947,.536,.243),powr(lit,1.4f));
            dye+=float3(.28,.094,.038)*g(den*11);
            dye=mix(float3(.005,.012,.029),dye,saturate(s.light.w));
            float absorb=exp(-coverage*.0126f*min(step,49.f));
            col+=dye*transmission*(1-absorb);
            transmission*=absorb;
            if(transmission<.009f)break;
        }
    }
    return color*transmission+col;
}
// Sample local contact occlusion before accumulation. Reversed Z preserves distant ridges.
fragment float4 composite(float4 f [[position]],constant Shot& s [[buffer(1)]],texture2d<float> src [[texture(0)]],
                         depth2d<float> zbuf [[texture(1)]],texture2d<float> accum [[texture(2)]],texture2d<float> n [[texture(3)]]){
    float2 uv=f.xy/s.info.xy;
    float z=zbuf.read(uint2(f.xy));
    float D=s.up.w/max(1.e-8f,z);
    float3 color=src.read(uint2(f.xy)).xyz;
    int stage=int(s.stage.x);
    float t=s.time.x;
    if(z>0){
        float occ=0;
        float2 dir=rot(float2(1,0),hash21(f.xy+17*s.time.z)*tau);
        float r=stage==TOWN?5.f:stage==DECK?.061f:stage==ARK?2.f:stage==MACHINE?.37f:.21f+D*.014f;
        float scale=clamp(r/(D*s.eye.w)*.52f,.004f,.033f);
        for(int i=1;i<=14;i++){
            float k=float(i)/14;
            float2 tc=uv+dir*float2(1,1/s.right.w)*scale*k*k;
            float dist=s.up.w/max(1.e-8f,zbuf.sample(lin,tc));
            float sep=(D-dist)/(.51f*r+.006f*D);
            occ+=smoothstep(.025f,.52f*k+.058f,sep)*(1-smoothstep(1.13f,3.4f,sep));
            dir=rot(dir,2.39996323f);
        }
        color*=powr(1-.87f*occ/14,2.87f);
    }
    if(stage==TOWN && s.light.w>.0001f){
        float2 sunUv=.5f+projectV(s.sun.xyz,s)*float2(.5f,-.5f/s.right.w)/s.eye.w;
        float2 span=sunUv-uv;
        float falloff=g(length(span*float2(1,s.right.w))*3.12f);
        float scattered=0,jitter=hash21(f.xy*.741f+5.17f*s.time.z);
        for(int j=0;j<19;j++){
            float2 q=uv+span*((j+jitter)*(.961f/19));
            float z2=zbuf.sample(lin,q);
            scattered+=1-smoothstep(0.f,.000721f,z2);
        }
        float3 fog=float3(.255,.076,.014)*scattered/19.f;
        color+=fog*falloff*s.light.w;
    }
    if(stage==ARK){float2 lens=screenPlane(uv,s);color=glazing(color,ray(lens,s),D,lens,s);}
    if(stage==VAULT){
        float3 dir=ray(screenPlane((f.xy+s.info.zw)/s.info.xy,s),s);
        float d=length(dir-s.sun.xyz)/s.sun.w;
        float angle=saturate(dot(dir,s.sun.xyz));
        float light=s.light.w;
        float halo=g((t-21.99f)*3.96f);
        float3 flare=gold*((.13f+.37f*halo)*g(d*.41f)+.19f*g(d*.247f)*halo);
        flare+=gold*(.011f+.06f*halo)*powr(angle,22.f);
        color+=flare*light+float3(.081,.046,.015)*halo;
        color=cloudPass(color,dir,D,f.xy,s,n);
    }
    if(stage==DECK&&int(s.stage.y)==2){
        // Thin convex lenses catch the sliding reflection of the lamp and the cold rail.
        float3 dir=ray(screenPlane((f.xy+s.info.zw)/s.info.xy,s),s);
        float3 x=s.spectacles[1].xyz,z=s.spectacles[2].xyz;
        for(int j=0;j<2;j++){
            float k=j>0?1.f:-1.f;
            float3 normal=.9523336f*z+k*.3050586f*x;
            float3 delta=s.spectacles[0].xyz+.048f*k*x-s.eye.xyz;
            float facing=-dot(dir,normal);
            float l=-dot(delta,normal)/max(.001f,facing);
            float3 q=dir*l-delta;
            float r2=dot(q,q)/.001072f;
            if(facing>.04f&&r2<1.f&&l>0&&l*dot(dir,s.ahead.xyz)<D){
                float3 R=reflect(dir,normalize(normal+q*5.7f));
                float band=g((R.y+.24f*R.z-.146f)*17.f);
                float highlight=powr(saturate(dot(R,normalize(float3(.88,.225,-.428)))),325.f);
                float fresnel=.009f+.084f*powr(1-saturate(facing),3.f);
                color=color*float3(.962f,.976f,.992f)+cold*(fresnel+.026f*band)+gold*highlight*.084f;
            }
        }
    }
    if(stage==DECK&&int(s.stage.y)==1){
        float2 d=screenPlane((f.xy+s.info.zw)/s.info.xy,s)-projectV(s.working.xyz-s.eye.xyz,s);
        float r=length(d)*distance(s.eye.xyz,s.working.xyz);
        float top=saturate(1.01f-d.y*7.f);
        float shaft=g(d.x/(.021f+max(0.f,-d.y)*.428f))*exp(-abs(d.y)*6.8f)*top;
        color+=float3(1,.437,.092)*(.157f*shaft+top*(.29f*g(r*2.59f)+.05f*g(r*.92f))+.02f*g(d.y*553)*g(d.x*5));
    }
    if(stage==DECK&&int(s.stage.y)==5){
        float2 d=screenPlane(uv,s)-projectV(s.emitter.xyz-s.eye.xyz,s);
        color+=float3(1,.381,.05)*s.emitter.w*.043f*(g(d.y*134)*g(d.x*3.1f)+g(length(d)*8.36f));
    }
    if(s.time.z>.5f)color=mix(accum.read(uint2(f.xy)).rgb,color,1.f/(s.time.z+1));
    return float4(max(color,0.f),1);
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
    float2 ca=lens*(.00191f*radial);
    float3 c=frame.sample(lin,uv).rgb;
    c.r=frame.sample(lin,uv+ca).r;c.b=frame.sample(lin,uv-ca).b;
    float3 halo=0;
    for(int i=0;i<8;i++){
        float3 spread=glow[i].sample(lin,uv).rgb;
        halo+=spread*(.022f+.004f*i);
    }
    c+=halo*float3(.69,.534,.42);
    c*=1.f-.91f*radial;
    c=film(c*.99f);
    c=(c-.021f)*1.023f;
    float grain=(hash21(f.xy+fract(t)*317)+hash21(f.xy*1.35f+fract(t)*91)-1)*(.018f+.018f*c.g);
    return float4(saturate(c+grain)*(1-smoothstep(29.648f,29.968f,t)),1);
}
