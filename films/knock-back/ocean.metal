// At a flat air/ice boundary, solve for the surface crossing of a ray from
// a submerged point by Newton iteration on Snell's law. Every vertex sees
// the actual pupil position. Smaller-scale surface roughness is applied later.
float3 crossing(float3 p,constant Shot&s){
    float2 d=p.xz-s.eye.xz;
    float len=max(.00001f,length(d));
    float a=s.eye.y,h=max(.001f,-p.y);
    float q=len*a/(a+.756f*h);
    for(int k=0;k<5;k++){
        float u=rsqrt(a*a+q*q),v=rsqrt(h*h+sq(len-q));
        float f=.762f*q*u-(len-q)*v;
        q=clamp(q-f/max(.000001f,.762f*sq(a*u)*u+sq(h*v)*v),0.f,len);
    }
    float2 at=s.eye.xz+d*(q/len);
    return float3(at.x,0,at.y);
}
float3 flex(float3 p,float t){
    float move=smoothstep(16.f,24.5f,t);
    float a=abs(p.z),arm=smoothstep(4.f,95.f,a);
    float u=(t-17.f)*1.21f-.033f*p.x-.043f*a;
    float drift=smoothstep(33.f,191.f,p.x);
    p.y+=arm*(8.4f*sin(u)+2.16f*sin(1.72f*u))+.72f*sin(u*1.3f+2);
    p.z+=sign(p.z)*arm*(3.04f*cos(u)-2.f)+drift*11.4f*sin(u*1.41f);
    p.y+=drift*8.f*sin(u*.93f)+.061f*p.x;
    p.x+=6.7f*(.53f-move)+arm*4.51f*sin(u*.74f)+drift*3.f*sin(u);
    p.xz=rot(p.xz,-.074f+.095f*move);
    return p;
}
vertex Out submerge(uint i [[vertex_id]],device const Point *v [[buffer(0)]],constant Shot &s [[buffer(1)]],device const Bone *bones [[buffer(2)]]){
    Point a=v[i];Bone b=bones[int(a.a.z)];
    float3 p=apply(b,a.p.xyz)+b.o;
    float3 N=apply(b,a.n.xyz);
    float t=s.time.x;
    if(a.a.z==22){
        float w=smoothstep(-.027f,.22f,-a.p.y);
        float3 c=p-b.o;
        c.xz*=1+.061f*sin(6.4f*t+31.f*c.y);
        c.y*=1+.09f*cos(6.4f*t);
        c.x+=.036f*w*sin(21*c.y+t*2);
        p=b.o+c;
    }else if(a.p.w<PALM){
        float f=smoothstep(1.f,12.f,length(p));
        p=mix(p,flex(p,t),f);
    }else{
        p=reach(p,s);
    }
    float3 tilePt=crossing(p,s);
    return {projectPos(tilePt-s.eye.xyz,s),p,N,a.p.xyz,a.a.xy,float3(a.p.w,a.n.w,a.a.z==22?29.f:a.a.w)};
}
constant float3 deepSea=float3(.0064f,.067f,.47f);
constant float3 arcBlue=float3(.009f,.364f,1.283f);
constant float3 pool=float3(.021f,.796f,1.346f);
constant float3 polar=float3(.358f,1.217f,1.45f);
float bar(float a,float sigma){return g((fract(a)-.5f)*sigma);}
float tipLight(float2 uv,float t){return .24f+.91f*sq(sin(uv.y*5.167f-1.94f*t));}
fragment float4 plankton(Out f[[stage_in]],constant Shot&s[[buffer(1)]],texture2d<float> n[[texture(0)]]){
    float t=s.time.x;
    float3 p=f.pos,local=f.local,N=normalize(f.nrm),V=normalize(s.eye.xyz-p);
    float nv=abs(dot(N,V)),edge=pow(1-saturate(nv),2.18f),tone=f.prop.y;
    float2 uv=f.uv;
    int m=int(f.prop.x);
    float3 color=0;
    if(f.prop.z==29.f){
        float rad=length(local),q=sin(3.74f*t-61.f*rad);
        float flicker=.62f+.41f*q*q;
        if(m==IRIS){
            float meridian=bar(8*uv.x+.054f*sin(uv.y*9+t*1.38f),14.f);
            float spiral=bar(uv.x*32+1.2f*uv.y+.28f*sin(uv.y*6-t*2),20.f);
            color=deepSea*(.124f+.41f*meridian)+arcBlue*(.41f*edge+.082f*spiral)*flicker;
        }else if(m==INNER){
            float3 tissue=vfBm(n,local*41.f+t*.41f,4);
            color=arcBlue*(.204f+tissue.y*.21f)+pool*pow(saturate(.66f+tissue.z),4.f)*.72f;
        }else if(m==EMBER){
            color=mix(pool,polar,flicker)*(.16f+.92f*sq(q))*2.12f;
        }else color=pool*(.097f+.56f*sq(.5f+.5f*q));
        color*=tone*smoothstep(12.92f,14.96f,t)*(.61f+.28f*s.lure.w);
    }else if(m>=PALM){
        return handSurface(f,s,n);
    }else{
        float a=abs(local.z);
        float pulse=t*1.58f-.062f*local.x-.048f*a;
        float wave=.103f+.897f*pow(.5f+.5f*sin(pulse),3.f);
        float3 cell=vfBm(n,local*.146f,4);
        float2 scale=local.xz;
        float3 vein=fBm(n,scale*.085f+.29f*cell.xy,5);
        float caustic=g(vein.z*31.f)+.4f*g(vein.x*21.f);
        float dots=pow(saturate(.46f+cell.x*1.4f),5.f);
        if(m==FIN){
            float x=uv.x,y=uv.y;
            float v=y+.052f*sin(x*2.7f+y*2.51f)+.011f*vein.x;
            float pleat=bar(v*39.4f+.21f*sin(x*7.4f+y*21.f),12.f);
            float soft=.5f+.5f*sin(v*246.f+.83f*sin(x*11));
            float down=sin(x*17.2f+v*4-t*1.7f);
            float breath=.56f+.51f*sq(.5f+.5f*down);
            float stain=saturate(.183f+.2f*cell.x+.098f*soft+.41f*edge);
            float line=bar(3.4f*x+.084f*sin(v*33+1.41f*x)+vein.y*.063f,19.f);
            float rim=g((1-x)*113.f)+.6f*g(x*70)+.7f*g((y-.998f)*41);
            color=deepSea*(stain+.071f*caustic+.16f*soft)*breath;
            color+=arcBlue*(.034f*wave+.071f*caustic*wave+.134f*dots+.07f*edge+.12f*line*wave);
            color+=float3(.008f,.46f,.39f)*wave*pow(saturate(.35f+cell.x+.214f*soft),2.7f);
            color+=pool*(.09f*pleat*breath+.14f*rim)*(.47f+.53f*wave);
            color*=.81f+.42f*vein.y;
        }else if(m==MANTLE){
            float phase=uv.x*15.8f+.57f*uv.y+.84f*vein.y+.49f*cell.y;
            float bands=bar(phase,9.4f);
            float nerve=bar(2.91f*phase+.215f*cell.z,9.78f);
            color=deepSea*(.22f+.17f*cell.x+.18f*dots)+arcBlue*(.18f*edge+.065f*caustic);
            color+=pool*(.071f*bands+.03f*nerve)*(.1f+.89f*wave);
        }else if(m==INNER){
            float r=length(local.xz-float2(-45,0));
            color=arcBlue*(.08f+dots*.19f+.13f*caustic)*wave+deepSea*.19f;
            color+=pool*(.17f+.43f*vein.x)*g(r*.032f)*(.18f+wave);
        }else if(m==KITE||m==GILL){
            float edgeBand=bar(uv.x*9.f+uv.y*1.87f,13);
            color=(deepSea*(.24f+.27f*edge)+arcBlue*(.163f*edge+.064f*edgeBand+.068f*caustic))*(.52f+.61f*wave);
        }else{
            float signal=.5f+.5f*sin(pulse*2.f+.34f*vein.x);
            float pulseTrain=pow(signal,6.1f);
            float3 hue=mix(arcBlue,polar,.11f+.61f*pulseTrain);
            float flow=.158f+.51f*wave+1.33f*pulseTrain;
            if(m==EMBER)color=mix(pool,polar,wave)*(.246f+2.03f*pulseTrain+.91f*wave);
            if(m==CHORD)color=hue*(.26f+.268f*flow);
            if(m==CAPILLARY)color=hue*(.17f+.28f*flow);
            if(m==FILAMENT)color=hue*(.152f+.43f*flow);
            if(m==FIBER)color=pool*(.14f+.57f*wave);
        }
        float signal=smoothstep(17.16f,20.8f,t-.013f*length(local.xz)-.19f*cell.x);
        color*=tone*signal*exp(.016f*p.y)*.891f;
        if(s.take.x==ANSWER)color*=.097f*fall(23.84f,26.84f,t)+.0034f;
    }
    return float4(max(0.f,color),0);
}
// A thin layer of suspended ice grains inside the refractive volume.
float mote(float2 p,float size,float density,texture2d<float> n){
    float4 h=tex(n,floor(p));
    float2 x=fract(p)-.3f-.4f*h.xy;
    float d=length(x);
    float rad=size*(.27f+.86f*sq(h.z));
    return g(d/max(.001f,rad))*smoothstep(1-density,1.f,h.w);
}
float3 below(float2 p,float3 rd,float3 transmit,float2 uv,constant Shot&s,texture2d<float> n,
             texture2d<float> ocean,float blur,float facets){
    int take=int(s.take.x);float t=s.time.x;
    float3 start=float3(p.x,0,p.y),q=s.lure.xyz-start;
    float depth=dot(q,transmit);
    float offset=length(q-depth*transmit);
    float3 c=0;
    float resolutionLog=log2(s.info.x/1120.f);
    float lod=max(0.f,.16f+resolutionLog*.74f+blur*2.47f);
    float3 gel=ocean.sample(triLin,uv,level(lod)).rgb;
    float3 spread=ocean.sample(triLin,uv,level(lod+2.62f)).rgb;
    float3 mist=ocean.sample(triLin,uv,level(lod+4.94f)).rgb;
    float3 halo=ocean.sample(triLin,uv,level(lod+6.25f)).rgb;
    float iceGain=.816f+min(1.1f,facets)*.58f;
    if(take==BENEATH){
        float strength=smoothstep(12.86f,15.25f,t);
        float transmission=exp(-.32f*abs(s.lure.y));
        float halo=exp(-offset*4.6f);
        float3 field=arcBlue*(.084f*halo+.16f*g(offset*6.f));
        field+=pool*.253f*g(offset*18.f);
        // Integrate small-angle scattering on the refracted path in a narrow
        // cone. The denser strands move past each other as the source rises.
        float3 shafts=0;
        float dither=fract(hash21(uv*s.info.xy)+.618f*s.time.z);
        float3 delta=max(depth,.01f)*transmit;
        float lift=smoothstep(12.f,16.6f,t);
        for(int j=0;j<16;j++){
            float along=(float(j)+dither)/16;
            float3 to=start+delta*along-s.lure.xyz;
            float r=length(to);
            float2 caustic=to.xz/(.063f+abs(to.y));
            float3 x=vol(n,float3(caustic*2.9f+float2(.048f*t,.17f*t),t*.24f));
            float gate=saturate(.35f+.82f*x.x+.168f*x.z);
            shafts+=(.019f/sq(.076f+r))*gate*exp(-1.82f*r)*arcBlue;
        }
        c+=(field+shafts*.091f)*strength*transmission*(.94f+.26f*cos(4.81f*t));
        float outFocus=1-smoothstep(13.42f,16.22f,t);
        gel=mix(gel,ocean.sample(triLin,uv,level(lod+2.98f*outFocus)).xyz,.93f);
        c+=(gel*.61f+spread*.38f+mist*.32f)*iceGain*transmission;
        for(int i=0;i<9;i++){
            float fi=float(i),h=.009f+.016f*fi*fi;
            float2 drift=i<3?float2(0):float2(.0057f*sin(t+fi),t*.0041f);
            float2 x=p+transmit.xz*(h/max(.12f,-transmit.y))+drift;
            float speck=mote(x*(i<3?119.f:37.f)+fi*17.1f,.11f,.117f,n);
            c+=speck*mix(float3(.112f,.158f,.187f),pool*.91f,halo*lift)*(.13f+.44f*halo*lift);
        }
    }else if(take==ASCENT){
        float near=smoothstep(17.6f,20.f,t);
        float before=1-near;
        float reveal=smoothstep(18.4f,22.48f,t);
        float3 veils=(gel*.89f+spread*.28f+mist*.24f+halo*.19f)*iceGain;
        c+=veils*mix(.136f,.698f,reveal);
        float d=length(p-s.contact.xz);
        c*=1-.82f*smoothstep(18.2f,20.f,t)*g(d/(.73f+.0094f*s.eye.y));
        c+=before*(arcBlue*.26f*g(offset*1.24f)+pool*.48f*g(offset*4.62f));
    }else if(take==ANSWER){
        c+=handLight(p,uv,s,n,gel,spread,mist,halo,facets);
    }
    return c;
}
