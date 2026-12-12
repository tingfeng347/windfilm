// The plate is a dielectric interface. Sunlight is reflected by the surface,
// scattered by faults at several depths and transmitted to the water below.
// Split plates form at different scales. A sloping air gap beneath the
// broken rim gives a second glint that shifts with viewing angle.
float3 pressureCrack(float2 p,float2 axis,float w,float foot,float2 way,
                     texture2d<float> n,float key){
    float y=dot(p,axis);
    float x=dot(p,float2(axis.y,-axis.x));
    float a=0.f,b=0.f,f=.161f;
    for(int i=0;i<7;i++){
        float2 xy=float2(y*f,key+i*26.3f);
        float3 h=tex(n,xy).xyz-.5f;
        a+=h.x*(.638f/f);
        b+=h.y/(1.f+i);
        f*=2.18f;
    }
    float width=w*clamp(.91f+1.44f*b,.081f,2.23f);
    float d=x-a;
    float t=abs(d)-width;
    float s=width+foot*.55f+.001f;
    float core=fall(-.014f*s-foot*.58f,.19f*s+foot*.56f,t);
    float lip=g(t/(.154f*s+.006f+foot*.68f))*(.45f+.79f*step(d,0.f));
    float layer=dot(way,float2(axis.y,-axis.x));
    float glass=g((d+layer*(width*.61f+.026f)+width*.913f)/(.316f*s+.029f));
    float edge=g(t/(s*1.72f+.021f));
    float fracture=0;
    for(int i=0;i<3;i++){
        float ft=float(i);
        float depth=width*(1.87f+2.16f*ft);
        float path=d+layer*depth;
        float shatter=abs(path+(ft-.83f)*width*3.71f+a*.53f);
        fracture+=g(shatter/(width*.11f+.018f+foot))*(.63f-.163f*ft);
    }
    return float3(core,lip+.51f*fracture,.51f*glass+.16f*edge)*min(1.f,width/max(.01f,.31f*foot));
}
struct Pixel{float4 color [[color(0)]];float z [[depth(any)]];};
float2 snowPrint(float2 x,float walked){
    float d=100;float mask=0;
    for(int i=0;i<2;i++){
        float sign=i==0?1.f:-1.f;
        float gap=1.31f,off=i==0?-.193f:-.848f;
        float dx=round((x.x-off)/gap)*gap+off;
        float2 rel=rot(x-float2(dx,.146f*sign),.11f*sign);
        float fade=fall(walked-.59f,walked-.094f,dx)*smoothstep(-21.f,-11.f,dx);
        float a=length(float2(max(0.f,abs(rel.x)-.097f),max(0.f,abs(rel.y)-.033f)))-.049f;
        d=min(d,a+1-fade);
        float rib=smoothstep(-.2f,.64f,cos((rel.x-abs(rel.y)*.39f)*185));
        mask+=fade*fall(-.008f,.004f,a)*(.22f+.67f*rib);
    }
    return float2(saturate(mask),g(d*114.f));
}
float sparkles(float2 p,float width,texture2d<float> n){
    float4 h=tex(n,floor(p));
    float2 d=fract(p)-.23f-h.yz*.54f;
    float r=.04f+.12f*h.x*h.x;
    float c=sq(r)+sq(width);
    return exp(-dot(d,d)/c)*(sq(r)/c)*smoothstep(.68f,1.f,h.w);
}
float4 faultLayer(float2 p,float resolution,float footprint,texture2d<float> atlas){
    float lod=max(0.f,log2(4096.f*footprint/resolution)-.48f);
    return atlas.sample(tile,p/resolution,level(lod));
}
// Lenticular inclusions are fixed at several depths, not on the lens.
float2 bubbles(float2 p,float lod,texture2d<float> n){
    float4 r=tex(n,floor(p));
    float2 off=fract(p)-(.275f+.45f*r.xy);
    float2 xy=rot(off,r.z*1.28f-.4f);
    xy.y*=1.12f+.46f*r.x;
    float size=.046f+.139f*r.z*r.z;
    float a=length(xy)/size;
    float falloff=smoothstep(.831f,.956f,r.w)*fall(.07f,.26f,lod);
    float glint=.049f*g((a-.811f)*4.1f)+.69f*g(length((xy/size)-float2(-.51f,.415f))*5.4f);
    glint+=.233f*g(length((xy/size)-float2(.6f,-.38f))*3.8f);
    return float2(glint,fall(.71f,.92f,a))*falloff;
}
float3 frostColor(float f){
    return mix(float3(.013f,.055f,.11f),float3(.406f,.678f,.873f),saturate(f));
}
fragment Pixel world(float4 pos [[position]],constant Shot&s[[buffer(1)]],texture2d<float> n[[texture(0)]],
                  texture2d<float> planet[[texture(1)]],depth2d<float> z[[texture(2)]],depth2d<float> farZ[[texture(3)]],
                  texture2d<float> faults[[texture(4)]],texture2d<float> mirror[[texture(5)]],texture2d<float> ocean[[texture(6)]]){
    float3 rd=getRay(pos.xy,s);
    if(rd.y>=-.00041f)return {float4(sky(rd,s,planet,n),1),0};
    float t=s.time.x,ft=s.time.y;
    int take=int(s.take.x);
    float D=-s.eye.y/rd.y;
    float3 at=s.eye.xyz+rd*D;
    float2 p=at.xz;
    float2 px=pos.xy/s.info.xy;
    float2 q=p-s.contact.xz;
    float reach=length(q);
    float iceClear=fall(.29f,1.04f,length((q-float2(.108f,-.05f))*float2(.95f,1.67f)));
    float scale=2*D*s.eye.w/s.info.x;
    float foot=scale*min(7.f,rsqrt(-rd.y));
    float3 bend=fBm(n,p*.064f,5);
    float3 field=fBm(n,p*.718f+bend.xy*1.11f,6);
    float3 drift=fBm(n,p*6.73f+field.xz*.72f,5);
    float3 dust=fBm(n,p*45.7f+drift.xy*1.03f,4);
    float3 speck=tex(n,p*971.f).xyz-.5f;
    float hair=fall(.00034f,.0031f,foot),small=fall(.002f,.049f,foot);
    float mid=fall(.035f,.28f,foot);
    float2 warped=p+.11f*bend.xy+.021f*field.xy+.0023f*drift.xy;
    float4 major=faultLayer(rot(warped,.18f)+float2(15.32f,-.86f),47.34f,foot,faults);
    float4 seam=faultLayer(rot(p+field.xy*.011f+drift.xy*.0023f,.83f)+float2(-.921f,1.28f),8.56f,foot,faults);
    float4 stria=faultLayer(rot(p,-.17f)+float2(1.3f,.16f),1.86f,foot,faults);
    float4 deep=faultLayer(rot(p+bend.xy*.73f,-.31f)+float2(-32,81),309.f,foot,faults);
    float4 cuts=major*.85f+seam*.86f+stria*(.67f*small)+deep*.67f;
    float2 normal2=bend.zy*.037f+field.zx*.075f+mid*drift.xy*.092f+small*dust.yz*.098f+hair*speck.xy*.091f;
    normal2*=.51f+.91f*saturate(.66f+field.y+drift.x*.45f)-.36f*iceClear;
    normal2+=cuts.b*drift.zy*.46f;
    float3 N=normalize(float3(normal2.x,1,normal2.y));
    float3 transmit=refract(rd,N,.762f);
    float2 way=transmit.xz/max(.14f,-transmit.y);
    float3 rift=0;
    if(take==HORIZON||take>=ASCENT){
        float2 x=warped+.041f*drift.xy+.012f*dust.xy;
        rift=pressureCrack(x-float2(-2.1f,1.13f),normalize(float2(-.529f,1)),.128f,foot,way,n,29.f)
            +pressureCrack(x-float2(-11.1f,20.7f),normalize(float2(.78f,1)),.05f,foot,way,n,93.f)
            +pressureCrack(x-float2(-4.7f,21.76f),normalize(float2(1,-.044f)),.065f,foot,way,n,113.2f);
        rift*=smoothstep(3.14f,9.7f,p.y);
        if(take>=ASCENT){
            rift*=fall(18.f,47.f,reach);
            rift+=.316f*smoothstep(35.f,74.f,reach)*
              (pressureCrack(p+1.8f*bend.xy+float2(37,-47),normalize(float2(-.76f,1)),.19f,foot,way,n,23.71f)
              +pressureCrack(p+1.6f*bend.xy-float2(29,21),normalize(float2(1,-.451f)),.15f,foot,way,n,291.f));
        }
    }
    float3 reflection=reflect(rd,N);
    float mu=saturate(-dot(N,rd));
    float fresnel=.018f+.982f*pow(1-mu,5.f);
    float light=visAt(at,N,s,z,farZ);
    float diffuse=mix(.132f,.85f*max(.018f,dot(N,s.light.xyz))+.23f,light);
    float density=smoothstep(-.24f,.39f,bend.z*.92f+field.x+.58f*drift.y*mid+dust.y*.23f*small+speck.x*.091f*hair);
    float streak=smoothstep(.014f,.42f,field.x+field.z*.35f+drift.y*.24f+.23f*noise(n,p*float2(.85f,12.f)).x);
    float snow=saturate(.14f+.46f*density+.46f*streak+.15f*field.y+.04f*drift.y);
    if(take>=BENEATH)snow*=.8f;
    snow*=(1-.93f*iceClear);
    float3 base=frostColor(snow)*diffuse;
    base*=.41f+1.03f*density+.39f*(1-saturate(cuts.y))+.22f*field.y;
    base+=float3(.006f,.018f,.045f)*(.72f+.56f*bend.y+.5f*field.y);
    float4 parallax=0;
    if(foot<.085f){
        for(int i=0;i<4;i++){
            float a=float(i),depth=.018f+.019f*a*a;
            float2 sub=p+way*depth+drift.xy*.0019f;
            float4 v=faultLayer(rot(sub,.83f)+float2(-.921f,1.28f),8.56f,foot+.0013f*a,faults);
            v+=faultLayer(rot(sub,-.17f)+float2(1.3f,.16f),1.86f,foot+.00046f*a,faults)*.56f;
            parallax+=v*(.49f-.092f*a);
        }
    }
    float facets=.64f*cuts.x+.29f*cuts.z+.42f*cuts.w;
    float3 deepBlue=float3(.113f,.431f,.723f);
    base*=1-.89f*saturate(cuts.y+.52f*cuts.w);
    base+=deepBlue*parallax.x*(1-snow)*.67f+float3(.29f,.58f,.87f)*(.16f*parallax.z+.24f*parallax.w);
    base+=float3(.64f,.81f,1.f)*facets*(.71f+drift.z*.86f+small*dust.x*.4f)*diffuse;
    float2 print=snowPrint(p,s.person.x);
    base=base*(1-.57f*print.x)+float3(.3f,.51f,.72f)*(.28f*print.y+.104f*print.x);
    float rough=.205f+.42f*snow;
    float spec=specular(N,-rd,s.light.xyz,rough);
    float sparkle=sparkles(p*242.f,scale*122.f,n)+sparkles(p*37.2f,scale*18.f,n)*.42f;
    float3 refl=planetField(reflection,planet,clamp(3.f+snow*5.f+log2(1+scale*36.f),2.f,10.f));
    refl+=float3(.023f,.065f,.109f)+float3(.18f,.28f,.36f)*g(reflection.y*14.f);
    if(take<=BENEATH){
        float2 mirrorUV=px+normal2*float2(.097f,.182f);
        float4 live=mirror.sample(triLin,mirrorUV,level(1.03f+3.62f*snow));
        refl=refl*(1-live.w)+live.xyz*(1.21f+iceClear);
    }
    float3 outer=light*float3(.87f,.951f,1.f)*(.048f*spec+sparkle*(1.24f+3.7f*density));
    outer+=refl*(.64f+.39f*(1-snow))*(.12f+.78f*fresnel);
    float cavity=saturate(rift.x);
    base*=1-.921f*cavity;
    outer*=1-.83f*cavity;
    base+=float3(.311f,.591f,.921f)*(.659f*rift.y+.292f*rift.z)*(.446f+.41f*drift.z+.413f*light);
    base+=float3(.003f,.057f,.152f)*rift.z;
    float3 water=0;
    float clearfall=fall(.2f,.83f,length(q-float2(.23f,.06f)));
    if(take==LISTEN)base*=1-.51f*clearfall;
    float3 blue=float3(.043f,.634f,1.628f);
    if(take==LISTEN||take==BENEATH){
        float radius=length(float2(1,1.27f)*(q-float2(.207f,.049f)+way*.14f));
        water+=blue*(.61f*g(radius*4.6f)+.164f*g(radius*2.65f))*(.89f+.23f*drift.y+.29f*cos(4.36f*t)+facets*2.1f)*s.person.w;
        float a=ft-float(HUMAN_CALL);
        if(a>GAP_ONE)a-=GAP_ONE;
        if(a>GAP_TWO)a-=GAP_TWO;
        water+=float3(.187f,.791f,1.51f)*(.33f*s.knock.y*g((reach-.064f*a)*24.f)+.49f*s.knock.y*g(reach*9));
    }
    if(take>=BENEATH){
        float2 shift=normal2*float2(.024f,.044f)*(.4f+.6f*iceClear);
        float blur=saturate(.27f*snow+cuts.z*.22f+cuts.x*.18f+.15f*drift.z);
        water+=below(p,rd,transmit,px+shift,s,n,ocean,blur,facets);
        if(take==BENEATH){
            float clear=iceClear*.93f;
            base*=1-clear*.974f;
            outer*=1-.83f*clear;
            base+=deepBlue*facets*.046f;
        }else{
            float reveal=(take==ANSWER)?1.f:smoothstep(17,20.9f,t);
            base*=mix(.84f,.101f,reveal);
            outer*=mix(.64f,.129f,reveal);
            base+=float3(.06f,.15f,.24f)*facets*.123f;
        }
    }
    float3 color=base*(1-fresnel*.57f)+outer+water*(1-fresnel)*(1-.61f*snow);
    if(take==BENEATH||take==LISTEN){
        float2 air=0;
        for(int j=0;j<5;j++){
            float h=.008f+.014f*j*j;
            float2 under=p+way*h;
            float inv=21.f+15.9f*j;
            float2 a=bubbles(under*inv+54.f*j,foot*inv,n);
            float plume=smoothstep(-.071f,.274f,field.x+drift.z*.59f+noise(n,under*14.7f).y*.54f);
            air+=a*(.12f+.88f*plume)*exp(-8.f*h);
        }
        color=color*(1-saturate(.56f*air.y))+float3(.42f,.632f,.861f)*air.x*(.39f+.71f*light+.34f*water.b);
    }
    if(take>=ASCENT){
        float energy=dot(water,float3(.24f,.44f,.32f));
        float fraction=saturate(.75f*cuts.x+cuts.y*.89f+1.17f*rift.x);
        float milky=saturate(.67f*facets+.95f*rift.y+.193f*parallax.x);
        float tabular=smoothstep(.013f,.381f,energy);
        color*=1-.485f*tabular*fraction;
        color+=float3(.326f,.69f,.913f)*milky*(.12f+.34f*sqrt(energy))*(.56f+.45f*drift.y);
    }
    return {float4(color,1),s.up.w/(D*dot(rd,s.ahead.xyz))};
}
