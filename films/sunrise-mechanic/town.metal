// Sunlight in the streets scatters across a cool layer of mist in the canal.
float3 cityColour(Out v,constant Shot &s,texture2d<float> n,float3 N,float3 V,float shade){
    int m=int(v.prop.x);
    float t=s.time.x,d=s.light.w,f=v.prop.y;
    float3 L=s.light.xyz,p=v.pos;
    bool vault=int(s.stage.x)==VAULT;
    float3 R=reflect(-V,N);
    float ndl=saturate(dot(N,L)),rim=powr(saturate(1-abs(dot(N,V))),3.f);
    float range=length(p-s.eye.xyz),glint=g(length(R-L)*6.f);
    float3 key=float3(4.3,1.85,.51)*d,sky=float3(.118,.284,.548)*(d+.078f);
    float3 base=float3(.54,.53,.488);
    float3 emission=0;
    float2 uv=proj(p,N);
    float dirt=val(n,uv*.36f);
    float amount=.075f,rough=.21f;
    if(vault&&(m==MOUNTAIN||m==SNOW||m==FAR)){
        float2 uv=p.xy*float2(.032,.048)+p.z*.0093f;
        float k=clouds(n,uv,6);
        float snow=smoothstep(27.f,107.f,p.y+42*k+27*N.y);
        float3 rock=mix(float3(.014,.038,.085),float3(.267,.33,.415),snow);
        float rim=saturate(dot(N,normalize(float3(-.43,.76,-.26))));
        float3 color=rock*((.19f+.74f*rim+1.53f*ndl)*float3(1,.732,.54)*d+.091f*cold)*(1+.53f*k);
        float depth=m==MOUNTAIN?.23f:m==SNOW?.37f:.51f;
        depth+=.142f*(1-smoothstep(-330.f,0.f,p.y));
        return mix(color,haze(-V,s)*.648f,depth);
    }
    if(m==MOUNTAIN||m==SNOW||m==FAR){
        float2 dir=p.xy*float2(.071,.089);
        float k=clouds(n,dir,5);
        float snow=smoothstep(.151f,.19f,p.y/max(length(p.xz),1.f)+.038f*k+.024f*N.y);
        float3 color=mix(float3(.015,.036,.117),float3(.35,.42,.53),snow);
        float side=saturate(dot(N,normalize(float3(-.64,.45,-.17))));
        color*=.06f+d*(.27f+side*.9f+2.f*ndl)*float3(1,.79,.69);
        color*=1+.75f*k;
        float depth=m==MOUNTAIN?.181f:m==SNOW?.443f:.543f;
        depth+=.25f*(1-smoothstep(.0f,.114f,p.y/max(1.f,length(p.xz))));
        if(vault)depth*=.66;
        float3 layer=haze(-V,s);
        float banks=clouds(n,float2(p.x,p.y)*float2(.005f,.027f)+float2(t*.044f,p.z*.001f),5);
        float sea=saturate(.49f+banks*1.56f)*g((p.y/max(1.f,length(p.xz))-.067f)*14);
        depth+=.16f*sea;
        layer*=float3(.69,.75,.95)+sea*float3(.24,.141,.145);
        layer+=float3(.207,.065,.024)*d*sea;
        return mix(color,layer,depth);
    }
    if(m==GRASS&&vault){
        float e=clouds(n,p.xz*.017f,5);
        float3 al=mix(float3(.011,.034,.051),float3(.091,.149,.047),saturate(.637f+e*3));
        return al*f*(.197f*cold+gold*d*(ndl+.67f))*(.762f+.487f*val(n,p.xz*.215f));
    }
    if(m==BIRD)return float3(.0013,.002,.006)+d*(float3(.006,.004,.007)+float3(.032,.025,.018)*saturate(ndl+N.y*.3f));
    if(m==RIVER&&vault){
        float wave=clouds(n,p.xz*float2(.1,.33)+t*.47f,4);
        return float3(.009,.028,.062)+d*(float3(.81,.375,.107)+gold*wave*.719f);
    }
    if(m==RIVER){
        float2 water=p.xz*float2(.32,2.3)+t*.48f;
        float wave=clouds(n,water,5);
        float seg=abs(p.x)+1.6f*wave;
        float a=-V.x+.163f*wave-s.sun.x;
        float q=saturate(1-abs(a)*6);
        float caustic=powr(saturate(wave+.48f),5.f);
        float3 reflection=mix(float3(.028,.067,.123),float3(.106,.143,.17),smoothstep(17.f,5.f,seg));
        float soft=g((a-.08f)*4);
        reflection+=(float3(.48,.153,.033)*soft+gold*(2.45f*caustic+.056f)*q+gold*powr(q,8.f)*2.34f)*mix(.4f,1.f,shade);
        return reflection*d+float3(.003,.008,.017)*(.77f+wave*.71f)*(.77f+wave*.74f)+float3(.35,.153,.041)*caustic*max(.1f,1-d);
    }
    if(m==WINDOWS||m==GLASS){
        float2 a=uv*float2(.529,.312)*(vault?.451f:1.f);
        float2 id=floor(a),cell=abs(fract(a)-.5f);
        float vis=1-smoothstep(.16f,.68f,max(fwidth(a).x,fwidth(a).y));
        float3 keycell=hash23(id+.85f*floor(p.z*.214f));
        float windows=(m==GLASS)?1:(1-smoothstep(.37f,.419f,cell.x))*(1-smoothstep(.24f,.315f,cell.y));
        windows=mix(.44f,windows,vis);
        float lit=step(.846f,keycell.x);
        float rail=1-.72f*smoothstep(.205f,.316f,cell.y)*vis;
        float screen=1-.58f*(1-smoothstep(.02f,.05f,cell.x))*vis;
        windows*=rail*screen;
        float3 lamp=keycell.y>.15?float3(1,.51,.18):float3(.59,.77,1);
        emission=lamp*(.11f+.38f*keycell.z)*lit*windows*(.21f+.79f*(1-d))*(.47f+.53f*vis);
        float feel=.54f+.51f*keycell.y;
        float skyBand=smoothstep(-.21f,.32f,R.y+.11f*(keycell.z-.5f));
        base=mix(float3(.29,.318,.376),float3(.036,.089,.138)*feel,windows);
        emission+=windows*d*((float3(.013,.034,.064)+float3(.076,.094,.17)*skyBand)*(.64f+.41f*keycell.z)
                    +gold*(.04f+2.3f*glint)*skyBand*.72f);
        amount=.97f;rough=.13f;
    }
    if(m==WARM||m==HEADLAMP)emission=float3(1.56,.725,.24)*f+(m==HEADLAMP?gold*3:float3(0));
    if(m==RED)return float3(4,.141,.066)*(.17f+1.4f*powr(saturate(sin(3*t+p.y)),7.f));
    if(m==ASPHALT)base=float3(.068,.079,.091);
    if(m==MINT){base=float3(.093,.247,.258);amount=.47f;}
    if(m==OLDRED){base=float3(.675,.058,.012);}
    if(m==IRON||m==BARK||m==INK)base=float3(.041,.043,.055);
    if(m==BRASS||m==COPPER||m==STEEL){base=m==BRASS?float3(.52,.236,.058):m==STEEL?float3(.37,.403,.464):float3(.37,.109,.036);amount=.79f;rough=.138f;}
    if(m==IVORY)base=float3(.76,.709,.583);
    if(m==ROOF||m==GRASS)base=float3(.159,.214,.25);
    float ao=(.69f+.34f*smoothstep(0.f,50.f,p.y));
    float3 env=sky*(.37f+.42f*N.y+.126f*rim);
    env+=float3(.027,.024,.02)*d*max(0.f,.27f+.77f*N.x);
    float3 color=base*f*(env*ao+key*ndl*shade);
    color+=shade*amount*key*micro(N,L,V,rough);
    color+=amount*d*(cold*rim*.112f+.029f*gold*g(R.y*7));
    color*=.85f+.28f*dirt+.18f*(val(n,uv*5)-.5f);
    if(m==TREE){
        float2 leaves=(p.xy+float2(p.z*.92,p.z*1.33))*6.7f;
        float noise=clouds(n,leaves,4);
        float tip=1-abs(dot(N,V));
        if(tip+noise*1.27f>.92f)discard_fragment();
        float tint=saturate(f-.59f+.87f*noise);
        float3 canopy=mix(float3(.068,.194,.076),float3(.467,.341,.073),tint);
        float edge=(.47f+.54f*N.y+ndl*.77f)*(.43f+.67f*shade);
        color=canopy*f*(sky*.63f+shade*key*.61f*ndl+gold*.71f*edge*d+gold*(.061f+.155f*N.y)*d)+gold*rim*.28f*d;
        color*=max(.1f,.72f+2.11f*noise);
    }
    float fog=1-exp(-max(0.f,range-24)*.00156f*(1.16f-.31f*saturate(p.y/106)));
    if(vault)fog=1-exp(-max(0.f,range-45)*.000187f);
    float sunspot=g(length(-V-s.sun.xyz)*5);
    float3 mist=haze(-V,s)*(.19f+.49f*fog);
    float bank=smoothstep(160.f,590.f,range)*(1-smoothstep(5.f,83.f,p.y));
    mist+=float3(.258,.094,.035)*(vault?.066f:1.f)*bank*(.88f+.48f*val(n,p.xz*.012f))*d;
    mist+=float3(.249,.058,.012)*sunspot*d;
    color=mix(color,mist,fog)+emission*(1-.71f*fog);
    if(m!=WARM&&m!=RED&&m!=HEADLAMP){
        float facing=dot(normalize(float3(-.25,.44,-.7)),N);
        color+=d*gold*(.139f*powr(rim,1.5f)+.041f)*saturate(facing)*(.52f+.48f*shade);
    }
    if(vault&&m==WINDOWS){
        float2 b=uv*float2(.24,.16);
        float key=hash21(floor(b));
        float2 f=abs(fract(b)-.5f);
        float lights=smoothstep(.64f,.83f,key)*(1-smoothstep(.243f,.334f,max(f.x,f.y)));
        color+=lights*float3(.279,.126,.031);
        color*=1-.375f*smoothstep(.429f,.478f,f.y);
    }
    if(vault)color+=float3(.037,.016,.008)*d*smoothstep(-335.f,-150.f,p.y)+float3(.011,.027,.057)*d;
    return color;
}
