fragment float4 material(Out v [[stage_in]],constant Shot &s [[buffer(1)]],texture2d<float> n [[texture(0)]],
                          texture2d<float> art [[texture(1)]],depth2d<float> map [[texture(2)]]){
    int m=int(v.prop.x),stage=int(s.stage.x);
    float t=s.time.x,d=s.light.w,tone=v.prop.y,tag=v.prop.z;
    float3 p=v.pos,N=normalize(v.nrm),V=normalize(s.eye.xyz-p),L=s.light.xyz;
    float shade=visibility(p,N,s,map),ndl=saturate(dot(N,L)),rim=powr(1-abs(clamp(dot(N,V),-1.f,1.f)),3.f);
    if(stage==ARK)return float4(steelHull(v,s,n,N,V,shade),1);
    if(stage==VAULT&&tag>701.5f&&s.time.x<22.04f)discard_fragment();
    if(stage==VAULT&&tag>700.5f&&tag<701.5f)return float4(cityColour(v,s,n,N,V,1.f),1);
    if(stage==VAULT&&m==SOLAR){
        float r=length(p.xy-float2(-246,205))/135.f;
        float seg=powr(.5f+.5f*cos(119*r),16.f);
        float glow=1-.43f*sq(saturate(r))+.12f*seg*s.stage.z;
        return float4(float3(10,5.32,1.76)*glow*d,1);
    }
    if(stage==VAULT&&m==CEILING){
        float2 tc=v.uv*float2(60,24);
        float2 uv=abs(fract(tc)-.5f);
        float3 tile=hash23(floor(tc));
        float k=max(uv.x,uv.y);
        float plate=(.47f+.44f*tile.x+.18f*val(n,tc*9))*(1-.78f*smoothstep(.461f,.49f,k));
        float3 surface=plate*(float3(.016,.031,.064)+float3(.03,.054,.113)*saturate(N.x));
        surface+=float3(.43,.263,.15)*g((k-.477f)*230)*.32f;
        float3 sky=dawn(-V,s,n);
        float fade=smoothstep(155.f,746.f,p.y)+.11f;
        return float4(mix(sky,surface,saturate(fade*s.stage.w*.987f)),1);
    }
    if(stage==TOWN)return float4(cityColour(v,s,n,N,V,shade),1);
    float3 albedo=float3(.21,.257,.296);
    float gloss=.65f,rough=.225f;
    float2 uv=proj(v.local,N);
    float3 nickel=float3(.70,.73,.755),beige=float3(.78,.723,.595);
    float3 emit=0;
    bool face=m==SKIN||m==REDSKIN||m==LIP||m==FURROW;
    bool fabric=m==SUIT||m==LEMON||m==DENIM||m==SEAM||m==WOOL||m==GLOVE||m==KNIT||m==LEATHER||m==REFLECT;
    bool wetPaint=m==RUST||m==ENAMEL||m==CHIP||m==OLDRED||m==WARNING||m==BRICK;
    bool brushed=m==BRASS||m==STEEL||m==IRON||m==NICKEL||m==COPPER||m==INK||m==GOLD;
    float ignite=s.stage.w;
    float warmup=smoothstep(17.86f,18.178f,t);
    switch(m){
        case DEADCELL:{
            float t0=clouds(n,uv*64.f,4);
            float3 coating=float3(.012,.018,.024)*(.8f+.4f*t0);
            return float4(coating+cold*(.047f*rim+.018f*ndl)+float3(.203,.052,.009)*g((t-16.16f)*22),1);
        }
        case PLASMA:{
            float a=atan2(v.local.y,v.local.x);
            float r=length(v.local.xy)/.068f;
            float wind=clouds(n,v.local.xy*80+t*.92f,6);
            float coil=g((r-.69f+.086f*wind)*29);
            float ray=powr(.5f+.5f*sin(a*17+r*14+t*4.1f+wind*3),5.f)*g((r-.41f)*3);
            float corona=.28f+3.3f*g(r*2.31f)+1.54f*coil+1.12f*ray+.36f*wind+.304f*rim;
            float heat=.84f+.13f*sin(17*t)+3.7f*warmup+1.2f*ignite;
            float3 dye=mix(float3(1,.286,.009),float3(1,.712,.197),saturate(.73f*corona-.19f));
            return float4(dye*(.54f*heat*corona+.17f),1);
        }
        case BULB:return float4(float3(2,1.024,.198)*(1+3*warmup),1);
        case THROAT:return float4(float3(.049,.029,.018)+float3(4,1.84,.299)*smoothstep(17.918f,18.075f,t-.236f*tone),1);
        case GUIDE:return float4(.037f+gold*3.4f*smoothstep(18.f,18.12f,t-.61f*tone),1);
        case JADE:return float4(float3(.013,.056,.06)+float3(.035,1.88,.68)*warmup,1);
        case RUBY:return float4(float3(.04,.008,.012)+float3(5,.088,.019)*(1-warmup)*(.59f+.41f*cos(8.17f*t)),1);
        case OFF:albedo=float3(.064,.081,.112);break;
        case MESH:case PANEL:{
            float2 a=p.xz*float2(27,13);
            float2 u=abs(fract(a)-.5f);
            float3 deck=float3(.082,.118,.145);
            float grid=m==MESH?(1-smoothstep(.32f,.415f,max(u.x,u.y))):
                smoothstep(.684f,.77f,abs(sin((a.x+a.y)*2)*cos((a.x-a.y)*2)));
            float amount=1-smoothstep(.42f,1.75f,length(fwidth(a)));
            albedo=deck*mix(1.f,1+grid*(m==MESH?-.91f:.4f),amount);
            albedo*=.62f+.27f*val(n,p.xz*12)+.29f*val(n,p.xz*150);
            gloss=.23f*(1-.73f*grid);rough=.26f;
        }break;
        case SPARK:return float4(float3(18,7.06,1.42)*tone,1);
        case INK:albedo=float3(.018,.023,.031);gloss=.26f;break;
        case IRON:albedo=float3(.057,.07,.089);break;
        case STEEL:albedo=float3(.258,.287,.321);break;
        case BRASS:albedo=float3(.55,.28,.064);rough=.177f;gloss=.91f;break;
        case COPPER:albedo=float3(.565,.179,.071);rough=.195f;gloss=.83f;break;
        case GOLD:albedo=float3(.851,.52,.09);rough=.139f;gloss=1.12f;break;
        case NICKEL:albedo=nickel;rough=.14f;gloss=1.13f;break;
        case OLDRED:albedo=float3(.455,.036,.012);break;
        case RUST:albedo=float3(.237,.078,.025);break;
        case CHIP:albedo=float3(.18,.238,.215);break;
        case ENAMEL:albedo=float3(.11,.265,.271);break;
        case BRICK:albedo=float3(.341,.088,.025);break;
        case WARNING:albedo=float3(.92,.432,.016);break;
        case STRIPE:albedo=fract((v.local.x+v.local.y+v.local.z)*9.8f)>.55f?float3(.93,.5,.025):float3(.018,.022,.021);break;
        case RUBBER:case WIRE:albedo=float3(.013,.015,.021);gloss=.091;break;
        case IVORY:albedo=beige;gloss=.334f;break;
        case WHITE:albedo=float3(.921,.89,.833);gloss=.235f;break;
        case SKIN:albedo=float3(.556,.236,.142);break;
        case REDSKIN:albedo=float3(.526,.161,.089);break;
        case LIP:albedo=float3(.233,.051,.031);break;
        case FURROW:albedo=float3(.232,.073,.043);break;
        case HAIR:albedo=float3(.762,.727,.659);gloss=.163f;rough=.396f;break;
        case HAIRDARK:albedo=float3(.073,.064,.052);gloss=.075f;break;
        case EYE:albedo=float3(.062,.032,.011);gloss=.115f;rough=.21f;break;
        case SCLERA:albedo=float3(.563,.535,.469);gloss=.11f;break;
        case PUPIL:albedo=float3(.003,.002,.002);gloss=.07f;break;
        case BUTTON:return float4(beige*tone,1);
        case SPECS:return float4(float3(1,.61,.23)*tone,1);
        case SUIT:albedo=float3(.946,.465,.013);break;
        case LEMON:albedo=float3(1,.641,.052);break;
        case KNIT:albedo=float3(.067,.055,.041);break;
        case GLOVE:albedo=float3(.173,.068,.029);break;
        case LEATHER:case BOOT:albedo=float3(.064,.029,.015);break;
        case SEAM:albedo=float3(.34,.128,.012);break;
        case REFLECT:albedo=beige;break;
        case WOOL:albedo=float3(.058,.067,.084);break;
        case DENIM:albedo=float3(.036,.058,.082);break;
        case RIMLIGHT:emit=float3(.78,.465,.194)*tone;break;
        case CORONA:emit=float3(3.95,1.51,.243)*tone;break;
        case WARM:if(stage==VAULT&&tag>701.5f){emit=float3(2.72,1.28,.27)*tone;break;}return float4(float3(2.74,1.26,.29)*tone,1);
        case LAMP:return float4(float3(9,5,2.26)*tone,1);
        case COOL:return float4(float3(.31,1.32,2.4)*tone,1);
        case RED:return float4(float3(4.04,.058,.009)*tone*(.6f+.36f*sin(5*t)),1);
        case LOGO:{
            float2 tc=(float2(fmod(tag,4.f),floor(tag/4))+.007f+.986f*float2(v.uv.x,1-v.uv.y))*.25f;
            if(art.sample(skyFilter,tc).r<.48f)discard_fragment();
            albedo=tone<0?float3(.008,.011,.013):beige;tone=abs(tone);gloss=.103f;
        }break;
    }
    if(face){
        float2 x=v.local.xy;
        float age=clouds(n,uv*243,4);
        float cheek=g((abs(x.x)-.061f)*51)*g((x.y+.009f)*49);
        float socket=g((abs(x.x)-.038f)*39)*g((x.y-.021f)*52);
        float nose=g(x.x*54)*g((x.y+.018f)*47);
        albedo*=1-.39f*socket;
        albedo*=mix(float3(1),float3(.99,.58,.55),cheek*.64f+nose*.56f);
        albedo*=1+.224f*age+.068f*(val(n,uv*1880)-.5f);
        gloss=.121f+.127f*nose;rough=.313f;
    }
    if(fabric){
        float worn=clouds(n,uv*27,5);
        float2 yarn=uv*945.f;
        float fabrics=.5f*(sin(yarn.y*6.28f)+.52f*cos((yarn.x-yarn.y*.4f)*6.28f));
        float weave=fabrics*(1-smoothstep(.13f,1.f,length(fwidth(yarn))));
        float detail=val(n,uv*930.f)-.5f;
        albedo*=.87f+.247f*worn+.149f*weave+.16f*detail;
        gloss=m==LEATHER?.22f:.051f;rough=m==GLOVE?.34f:.466f;
    }
    if(m==FLUX||m==CURRENT){
        float start=tone;
        float k=t-start,fire=smoothstep(-.013f,.037f,k);
        float wave=g((k-.025f)*15.f);
        float coil=powr(.5f+.5f*sin(12*p.z+8*atan2(N.y,N.x)+t*34),8.f);
        albedo=float3(.019,.046,.057);tone=1;
        float3 charge=mix(float3(.947,.211,.018),float3(1,.746,.278),wave);
        float fleck=val(n,float2(p.z+t*12.f,N.x+N.y)*17);
        float glow=m==FLUX?3.75f:.24f+1.711f*coil+.21f*fleck;
        emit=charge*glow*(fire+2.36f*wave);
    }
    float3 tint=1;
    if(brushed||wetPaint||m==STRIPE){
        float scale=stage==MACHINE?.267f:stage==VAULT&&length(p)>50?.002f:stage==ARK?.024f:1;
        float2 z=uv*scale;
        float broad=clouds(n,z*8.4f,5);
        float patina=clouds(n,z*77.3f,4);
        float grain=val(n,z*1161.f)-.5f;
        float brush=val(n,z*float2(56,860))-.5f;
        float scratches=val(n,rot(z,.32f)*float2(19,1250));
        float chip=smoothstep(.81f,.97f,scratches)*smoothstep(.0f,.21f,broad);
        float detail=1-smoothstep(.00042f,.0027f,length(fwidth(z)));
        float aged=1+.38f*broad+.321f*patina+detail*(.25f*grain+.218f*brush);
        albedo*=aged;
        rough=clamp(rough+.19f*broad+.12f*patina+detail*.095f*brush,.092f,.61f);
        if(wetPaint){
            float rust=smoothstep(.107f,.238f,broad*.78f+.68f*patina+.093f*grain+(m==RUST?.185f:0.f)+.32f*chip);
            float3 stain=mix(float3(.057,.021,.011),float3(.424,.102,.021),saturate(.57f+1.4f*patina+grain));
            albedo=mix(albedo,stain,rust);
            albedo=mix(albedo,nickel*.61f,chip*.8f);
            gloss=.44f-.33f*rust;rough+=.2f*rust;
        }
        if(brushed)tint=mix(float3(1),albedo*1.85f,.67f);
        N=normalize(N+float3(brush,grain,patina)*(.013f+.085f*detail));
    }
    float3 R=reflect(-V,N);
    float ndv=saturate(dot(N,V));
    float3 al=albedo*tone;
    float3 amb=float3(.046,.083,.161)*(.81f+.56f*N.y)+float3(.031,.027,.022)*(.54f-.54f*N.y);
    float3 area=normalize(float3(-.63,.66,-.73));
    bool portrait=stage==DECK&&int(s.stage.y)==2;
    if(portrait)area=normalize(float3(-.25,.67,.63));
    float3 sunColor=float3(1.89f,1.17f,.586f);
    float3 back=float3(.37,.782,1.596);
    if(portrait){sunColor=float3(2.69,1.246,.431);back=float3(.229,.448,1.171);amb*=.82f;}
    float nr=saturate(dot(N,area));
    float key=shade*ndl;
    if(face||m==HAIR){
        key=(.39f+.61f*shade)*saturate((dot(N,L)+.29f)/1.29f);
        nr=saturate(dot(N,area)*.7f+.3f);
    }
    float3 color=al*(amb+sunColor*key+back*nr*.65f);
    color+=gloss*tint*(sunColor*shade*micro(N,L,V,rough)+back*.77f*micro(N,area,V,rough));
    float3 strip=normalize(float3(-.693f,.22f,.521f));
    float band=g((R.x-.86f)*8)*g((R.y-.2f)*1.96f);
    float3 env=cold*powr(saturate(dot(strip,R)),7.f)*.52f+gold*band*.51f;
    env+=float3(.105,.168,.222)*smoothstep(.21f,.845f,R.y)+cold*g((R.y-.61f)*27)*.187f;
    color+=tint*gloss*(env+rim*float3(.161,.286,.441));
    if(portrait)color+=al*float3(.17,.06,.021)*saturate(.66f-N.y);
    if(m==HAIR)color+=rim*(.33f*cold+.42f*gold)*tone;
    if(face)color+=float3(.123,.035,.011)*rim*max(.32f,ndl);
    if(fabric)color+=rim*mix(al,cold,.43f)*.226f;
    if(m==REFLECT)color+=float3(.41,.431,.486)*(.36f+.5f*ndl);
    if(stage==VAULT){
        if(tag>701.5f){
            float3 toBulb=float3(-246,205,-1551)-p;
            float dist=length(toBulb);
            float3 from=normalize(toBulb);
            color=al*(float3(.053,.093,.154)+cold*.14f*saturate(dot(N,area)))+.068f*env;
            float hot=1.12f/(.35f+sq(dist/347));
            color+=float3(1,.448,.128)*hot*(al*(saturate(dot(N,from))+.23f)+gloss*tint*micro(N,from,V,rough)+.16f*rim);
            color+=gloss*tint*rim*.144f;
            float3 sky=dawn(-V,s,n);
            float appear=mix(s.stage.z,s.stage.w,.66f*smoothstep(223.f,821.f,dist));
            float veil=.026f+.061f*exp(-.0027f*dist);
            float3 glass=color+emit+sky*veil;
            return float4(mix(sky,glass,appear),1);
        }
        float3 key=float3(3.18,1.36,.319)*d;
        float wash=1-exp(-length(s.eye.xyz-p)*.000106f);
        color=al*(amb*(.62f+.51f*d)+.128f*nr*cold+key*shade*ndl);
        color+=key*gloss*tint*shade*micro(N,L,V,rough);
        color+=gloss*tint*(env*.53f+rim*.26f*cold);
        color+=gold*rim*d*(fabric?.41f:.163f);
        color+=al*float3(.424,.219,.087)*d*max(.14f,N.y);
        if(m==HAIR)color+=d*gold*rim*.63f;
        float3 lamp=s.working.xyz-p;
        color+=al*float3(.76,.363,.074)*saturate(dot(N,normalize(lamp)))*.47f/(.44f+dot(lamp,lamp));
        color=mix(color,float3(.079,.089,.115),wash);
    }
    if(stage==MACHINE){
        color*=float3(.42,.514,.689);
        float dt=t-19.813f+(p.z+1.321f)*.033f;
        float surge=smoothstep(-.09f,.057f,dt);
        float hot=g((dt-.089f)*5.94f);
        float3 source=float3(2.6,.45,p.z-.821f)-p;
        float3 fill=normalize(source);
        color+=float3(1,.356,.056)*(surge*.39f+hot*1.82f)*
          (al*(.23f+.82f*saturate(dot(fill,N)))+tint*gloss*(micro(N,fill,V,.226f)+.19f*rim));
        color+=cold*(.16f*gloss*rim+powr(saturate(dot(R,normalize(float3(-.5,.29,-.267)))),13.f)*.42f)*tint;
        float fog=1-exp(-.031f*max(0.f,length(p-s.eye.xyz)-2));
        color=mix(color,float3(.013,.041,.081)+hot*float3(.29,.084,.008),fog);
        emit*=1-.61f*fog;
    }
    if(stage==DECK){
        bool detail=s.stage.y>=3;
        if(detail)color*=.648f;
        if(int(s.stage.y)==1){
            float3 delta=s.working.xyz-p;
            float3 lp=normalize(delta);
            float pool=powr(saturate(lp.y),3.0f);
            float weight=pool*4.7f/(.65f+dot(delta,delta));
            color=al*(amb*.493f+cold*.315f*nr)+gloss*tint*(.38f*env+cold*.516f*micro(N,area,V,rough));
            color+=weight*float3(1.22,.58,.152)*(al*(.147f+.853f*shade)*saturate(dot(N,lp))
                          +gloss*tint*.89f*micro(N,lp,V,rough));
            color+=cold*(.07f*gloss*rim+.064f*al);
            color+=al*float3(.73,.356,.061)*powr(saturate(dot(N,float3(.84,.15,.33))),2.f)*g(length(p-float3(-.41,1.36,.27))*.92f);
        }
        float3 delta=s.emitter.xyz-p;
        float r=length(delta);
        float3 point=delta/max(.001f,r);
        float amount=s.emitter.w*.024f/(r*r+.005f);
        color+=float3(1,.384,.084)*amount*(al*(.13f+.87f*saturate(dot(N,point)))+gloss*tint*micro(N,point,V,rough));
        float3 led=float3(.168,1.667,-.119)-p;
        color+=float3(.126,.01,.002)*(.84f+.33f*cos(t*8.17f))*(1-warmup)*.017f/(.005f+dot(led,led));
        if(m==IVORY&&p.z<0)color+=float3(.208,.128,.081);
        if(detail)color+=float3(.009,.022,.044)*gloss;
        if(portrait&&p.y<1.2f&&p.z<-.7f)color*=.21f;
        if(portrait&&p.x<-1.65f)color*=.33f;
        if(stage==DECK&&int(s.stage.y)==6){
            float surge=g((t-19.365f)*27);
            color+=float3(.54,.78,1)*surge*.069f/(.028f+sq(distance(float3(.316,1.1,.046),p)));
        }
    }
    return float4(max(color+emit,0.f),1);
}
