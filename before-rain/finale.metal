// Storm deck and water intake. All distances in this set are kilometres.
constant float3 F_blue=float3(.265,.71,1), F_aqua=float3(.25,.86,1);
constant float3 F_red=float3(1,.031,.012), F_coral=float3(1,.363,.117);
float F_noise(texture2d<float> n,float2 p){
    return n.sample(rpt,(p+.5f)/512.f,level(0)).r-.5f;
}
float F_wisps(texture2d<float> n,float2 p,int levels){
    float sum=0,w=.62f;
    for(int k=0;k<levels;k++){
        sum+=F_noise(n,p)*w;
        p=float2(1.659f*p.x+1.29f*p.y,1.659f*p.y-1.29f*p.x)+14.19f;w*=.573f;
    }
    return sum;
}
float F_stormLight(float t){
    return g((t-26.89f)*19.f)*.21f+.84f*g((t-27.115f)*9.2f)+.29f*g((t-27.33f)*5.2f);
}
float F_pulse(float t){
    return .32f+.68f*smoothstep(26.63f,27.24f,t)*exp(-.62f*max(0.f,t-27.22f));
}
float3 F_horizon(float x,float t){
    float p=.5f+.28f*sin(9*x+1.73f)+.22f*sin(17*x);
    return mix(float3(.012,.044,.071),float3(.106,.028,.036),sq(p)*.63f)
        +F_blue*(.109f*g(x*3.6f)+F_stormLight(t)*.045f);
}
float3 finalSky(float3 d,constant Shot &s,texture2d<float> n){
    float t=s.time.x-24;
    float2 xy=float2(atan2(d.x,-d.z),asin(d.y));
    float h=xy.y;
    float3 base=F_horizon(xy.x,s.time.x);
    if(h<-.011f)return base;
    // Distant thunderhead, backlit by the storm's two electrical discharges.
    float2 uv=xy*float2(5.2f,9.7f)+float2(-.018f*t,2.35f);
    float a=F_wisps(n,uv,5);
    float b=F_wisps(n,uv*1.4f+float2(.52f*a,1.13f*a)+19,7);
    float c=F_wisps(n,uv*float2(2.4f,3.7f)+2.9f*b-35,6);
    float dim=.58f*a+.63f*b+.27f*c+.42f*h;
    float f=exp(-sq((h-.28f)*3.04f));
    float glow=g(length((xy-float2(.24,.32))*float2(2.9,3.8)));
    float blow=F_stormLight(s.time.x);
    float3 open=F_blue*(.081f+.17f*f+.44f*glow+blow*(.19f+1.76f*glow));
    float3 bright=float3(.65,.93,1)*(.38f*glow+.08f*f+blow*(.38f+1.83f*glow));
    float3 shade=float3(.002f,.006f,.013f)+F_blue*(.044f+.032f*f+blow*.134f)*exp(-7*max(.0f,dim));
    float3 over=mix(shade,open,(1-smoothstep(-.199f,.22f,dim)));
    over+=bright*g((dim+.077f)*7.f)*(.55f+1.45f*max(b-a,0.f));
    over*=.67f+.33f*f;
    // Weather fronts low over the delta.
    float2 deck=uv*float2(.91f,2.21f)+float2(31.53f,.18f*b);
    float w=F_wisps(n,deck,6);
    float shelf=h-.045f+.21f*w+.12f*a;
    over=mix(float3(.004,.013,.024)+F_blue*(.026f+.19f*saturate(-w)),over,smoothstep(-.051f,.112f,shelf));
    float dusk=smoothstep(.16f,.71f,xy.x);
    over*=mix(float3(.91f,.98f,1.0f),float3(1.72f,.82f,.51f),dusk*.58f);
    over+=float3(.41f,.157f,.056f)*blow*g(length((xy-float2(.51f,.25f))*4.f));
    return mix(base,over,smoothstep(-.032f,.099f,h));
}
// GGX lobes over striated armor, lit by the intake and reflected city glow.
float F_spec(float3 normal,float3 light,float3 view,float rough){
    float3 h=normalize(light+view);
    float c=saturate(dot(h,normal)),d=saturate(dot(normal,view));
    float f=.114f+.886f*powr(1-saturate(dot(h,view)),5.f);
    float a=rough*rough;
    float v=a*f/(4*sq(c*c*(a-1)+1)*(d+.16f));
    return min(3.f,v)*smoothstep(0.f,.16f,dot(light,normal));
}
float3 F_hull(Out v,float3 N,float3 V,int m,float tone,constant Shot &s,texture2d<float> n){
    float3 p=v.pos;
    float r=length(p.xz),angle=atan2(p.x,p.z);
    float t=s.time.x,pulse=F_pulse(t),flash=F_stormLight(t);
    if(m==F_ECLIPSE)return tone*F_red*(1.78f+4.39f*pulse);
    if(m==F_LUMEN)return tone*float3(.64f,.93f,1.07f);
    if(m==F_CORE)return tone*F_aqua*(1.12f+3.16f*pulse);
    float2 panel=float2(angle*(297.f/tau),abs(N.y)>.48f?r*4.21f:p.y*6.4f);
    panel.y+=floor(panel.x)*.374f;
    float item=hash21(floor(panel)),line=hash21(floor(panel*float2(.25f,2)));
    float chip=hash21(floor(panel*float2(7,4)));
    float2 uv=abs(fract(panel)-.5f);
    float rim=powr(1-saturate(dot(N,V)),3.f);
    float tex=(.47f+item*.79f+.41f*line)*(.48f+.52f*chip);
    float edge=max(uv.x,uv.y);
    tex*=1-.75f*smoothstep(.434f,.491f,edge)+.47f*g((edge-.417f)*47.f);
    float3 matte=normalize(float3(.86f,-.37f,-.33f));
    float3 localLamp=normalize(float3(-p.x,-2.f,-p.z));
    float3 coldFill=normalize(float3(-.68f,.047f,-.67f));
    float roughness=.218f+.136f*(item-.5f);
    float3 R=reflect(-V,N);
    float fres=.67f+.26f*rim+.51f*powr(saturate(R.y),2.f);
    float side=saturate(dot(N,normalize(float3(.8f,.38f,-.25f))))+.19f;
    float inward=saturate((12-r)*.34f);
    float metal=(m==F_HULL?.77f:1.2f)*tone*fres*tex;
    float3 color=float3(.005,.011,.016)*(.54f+side+inward+rim*1.39f);
    color+=F_blue*(.023f+.237f*flash)*sq(side)*(.41f+rim);
    color+=float3(.007f,.015f,.019f)*smoothstep(9.41f,9.81f,p.y);
    color+=float3(.24f,.8f,1)*(.16f+pulse*.53f)*exp(-max(0.f,r-8.78f)*3.1f)*(.17f+.42f*rim);
    color+=F_red*(.1f+.21f*pulse)*(.63f*g((r-11.32f)*4.f)+g((r-14.94f)*4.f)*g((p.y-9.27f)*5.6f));
    color+=F_coral*.026f*g((r-13.7f)*1.78f)*saturate(-N.y);
    float ambient=.25f+.75f*sq(saturate((8.82f-p.y)*1.7f))+.42f*saturate(r-13.2f);
    float3 warm=float3(1.0f,.52f,.29f);
    float3 cold=float3(.34f,.64f,.96f);
    color*=metal;
    color+=ambient*(.34f+.56f*tex)*(
         warm*(.21f+.54f*flash)*F_spec(N,matte,V,roughness)
        +cold*.166f*F_spec(N,coldFill,V,.27f)
        +F_aqua*(.103f+.136f*pulse)*F_spec(N,localLamp,V,roughness+.025f));
    color+=warm*(.031f+.034f*flash)*metal*saturate(dot(matte,N))*smoothstep(8.9f,14.6f,r);
    color+=cold*metal*(.017f+.021f*pulse)*saturate(dot(localLamp,N));
    color+=F_red*(.034f+.086f*pulse)*g((r-11.32f)*5.f)*(.5f+.7f*chip);
    color+=F_aqua*.18f*step(.971f,item)*step(.83f,chip);
    color+=F_coral*.46f*step(.993f,line)*step(.69f,chip);
    return color;
}
float F_shore(float z){return 1.45f*sin(z*.83f+.57f)+.84f*cos(z*1.18f)+.31f*sin(z*2.28f)+.107f*z;}
float3 F_delta(float3 p,float t,texture2d<float> n){
    float2 q=p.xz;
    float river=abs(q.x-F_shore(q.y))-.43f;
    float2 lamps=rot(q,.314f);
    float3 base=float3(.004f,.008f,.012f);
    // River reflections: interrupted vertical strokes of each bank's moving lights.
    if(river<0){
        float ripple=F_noise(n,q*float2(23,193)+.19f*t)+.37f*F_noise(n,q*117+.21f*t);
        float id=F_noise(n,float2(21*q.x+ripple,q.y*1.7f));
        float3 water=F_blue*(.034f+.16f*g(q.x*1.63f))*(.71f+.38f*ripple);
        return water+mix(F_coral,F_aqua,step(0.f,id))*.39f*powr(saturate(2.29f*abs(id)),4.f);
    }
    if(river<.021f)return F_coral*1.24f;
    float2 roads=abs(fract(q/.165f)-.5f);
    float primary=max(roads.x,roads.y);
    float r=F_noise(n,lamps*12.f)+.5f;
    float3 street=mix(float3(1,.44,.18),F_blue,F_noise(n,q*.77f)+.5f);
    float3 col=base+street*(.076f+.31f*r)*smoothstep(.438f,.502f,primary);
    col+=street*(.11f+1.73f*r)*step(.88f,r);
    float road=abs(q.x-1.05f*sin(q.y*.91f)-.147f*q.y+2.3f);
    if(road<.046f)col=F_coral*(.47f+1.12f*r);
    return col;
}
float3 finalShade(Out v,float3 N,float3 V,int m,float tone,constant Shot &s,texture2d<float> n){
    float3 p=v.pos;
    float t=s.time.x,d=length(p-s.eye.xyz);
    if(m<F_NAV){
        float3 hull=F_hull(v,N,V,m,tone,s,n);
        float haze=smoothstep(8.f,48.f,d);
        return hull*(1-.31f*haze)+F_blue*(.002f+.024f*haze+.045f*F_stormLight(t)*haze);
    }
    float3 col;
    if(m==F_DELTA)col=F_delta(p,t,n);
    else if(m==F_LANTERN)col=F_red*(.066f+.86f*powr(1-saturate(dot(N,V)),2.2f)+.24f*step(.72f,fract(p.y*112)));
    else if(m==F_JADE)col=float3(.43f,.82f,1.f)*(.18f+.85f*tone)*tone;
    else if(m==F_NAV)col=mix(F_coral,F_red,smoothstep(.45f,1.03f,tone))*(.086f+.59f*tone)*tone;
    else if(m==F_PEGO)col=F_coral*2.4f;
    else{
        float2 uv=float2(abs(N.x)>.71f?p.z:p.x,p.y)*float2(143,114);
        float f=hash21(floor(uv)),band=hash21(float2(tone*1.371f,floor(uv.y)));
        float3 tint=mix(float3(1,.47,.19),float3(.43f,.74f,.97f),smoothstep(.33f,.66f,tone));
        float3 glass=float3(.004,.009,.017)*(.57f+tone)*(.43f+.74f*abs(N.z));
        float lamp=step(.74f,f*.66f+.34f*band)*(.048f+.24f*sq(tone)+.29f*sq(band));
        lamp*=step(.13f,fract(uv.y))*step(.12f,fract(uv.x))*(1-abs(N.y));
        glass+=F_blue*(.13f*F_stormLight(t)+.02f)*saturate(dot(N,normalize(float3(.7f,.43f,.14f))));
        glass+=F_coral*(.014f+.032f*F_stormLight(t))*smoothstep(-.32f,.98f,N.x)*smoothstep(.1f,1.22f,p.y);
        col=glass+tint*lamp;
    }
    float3 haze=F_horizon(atan2(-V.x,V.z),t);
    float transmission=exp(-.089f*max(0.f,d-6.4f));
    float clusters=F_noise(n,p.xz*.58f)+.46f*F_noise(n,p.xz*1.34f);
    if(m!=F_LANTERN)col*=.83f+clusters*.69f;
    float3 air=mix(float3(.011f,.032f,.05f),haze,smoothstep(11.f,42.f,d));
    col=mix(air,col,transmission);
    float glimmer=clamp(1.7f*clusters+.32f,.0f,1.f);
    float3 vapor=mix(F_coral,F_blue,smoothstep(-.17f,.16f,F_noise(n,p.xz*.17f)));
    col+=vapor*transmission*.119f*sq(glimmer)*exp(-3.6f*p.y);
    col+=F_blue*(.17f*exp(-length(p.xz)*.43f));
    return col;
}
float3 F_intake(float3 col,float3 ro,float3 rd,float depth,float t,float jitter,texture2d<float> n){
    float proj=-dot(ro.xz,rd.xz)/dot(rd.xz,rd.xz);
    float3 foot=ro+rd*proj;
    float rho=length(foot.xz);
    if(foot.y>13.6f||foot.y<-.73f||rho>9.9f)return col;
    float h=saturate(foot.y*.118f);
    float extent=min(10.f,2.55f+7.92f*sq(h*h)+2.6f*g(foot.y*.92f));
    if(rho>extent)return col;
    float nearT=proj-extent,farT=min(depth,proj+extent);
    if(farT<nearT)return col;
    float stepLen=(farT-nearT)/52.f;
    float u=nearT+jitter*stepLen;
    float3 sc=0;
    float tr=1;
    float attack=F_pulse(t+24);
    for(int k=0;k<52;k++,u+=stepLen){
        float3 p=ro+rd*u;
        if(p.y<-.05f||p.y>9.73f)continue;
        float y=p.y;
        float top=saturate(y*.11f);
        float radius=.39f+.37f*top+4.18f*sq(sq(top))+.77f*g(y*1.62f);
        float2 q=p.xz+float2(.17f*sin(y*.78f+t*.43f),.21f*cos(y*.87f-t*.56f))+.076f*sin(y*2.21f-t*1.57f);
        float r=length(q),layer=r/radius;
        if(layer>3.1f)continue;
        // Helical material coordinates follow both the spin and the upward advection.
        float alpha=atan2(q.x,q.y);
        float flow=y-.52f*t;
        float2 st=float2(alpha/tau*12.f+flow*2.34f-t*1.04f,y*1.29f-t*1.31f);
        st.y+=.26f*sin(3.1f*alpha+flow*3.68f);
        float chaos=F_noise(n,st+layer*.71f)+.43f*F_noise(n,st*2.24f+layer*1.24f);
        float curl=F_noise(n,st*float2(3.8f,2.4f)+chaos*1.49f);
        float fleck=F_noise(n,st*float2(12.4f,6.21f)+curl+.93f*chaos);
        float threadNoise=F_noise(n,st*float2(24.f,13.f)+chaos*1.77f+curl);
        float w=layer+.48f*chaos+.26f*curl+.134f*fleck;
        float body=(1-smoothstep(.76f,1.19f,w))*(.71f+.47f*curl+.28f*fleck);
        float sleeve=g((w-1.24f)*5.f)*smoothstep(-.24f,.32f,curl);
        float spray=g((layer-1.36f)*1.08f)*smoothstep(.21f,.54f,chaos+.39f*curl);
        float ribbon=g((w-1.47f)*6.f)*smoothstep(.15f,.34f,fleck+.22f*threadNoise);
        float opacity=2.23f*body+1.26f*sleeve+.71f*spray+1.35f*ribbon;
        float side=.29f+.71f*saturate(q.x/max(.001f,r));
        opacity*=1-smoothstep(9.06f,9.73f,y);
        float trans=exp(-stepLen*opacity*1.93f/radius);
        float rim=g((w-.936f)*3.1f);
        float light=(.48f+1.3f*rim+1.67f*sleeve+1.25f*spray)*side;
        float sheen=powr(saturate(.34f+.77f*curl+.32f*fleck+.38f*threadNoise),6.f);
        float strand=powr(saturate(.42f+.36f*fleck+.77f*threadNoise),5.f);
        float3 albedo=float3(.009,.033,.047)
             +float3(.49,.79,.91)*(light*(.172f+.16f*fleck)+1.27f*sheen+.36f*strand+1.33f*ribbon)
             +F_aqua*(.34f*top*top*attack+.014f);
        albedo+=float3(.42f,.18f,.07f)*(.27f+F_stormLight(t+24))*light*side;
        sc+=tr*(1-trans)*albedo;
        tr*=trans;
        if(tr<.018f)break;
    }
    return sc+tr*col;
}
// The converging system pulls up swathes of rain from across the floodplain.
float3 F_rainCurtains(float3 p,float t,float attack,texture2d<float> n){
    float h=saturate(p.y*.118f),radius=abs(p.x);
    float x=p.x/(1.4f-.41f*h);
    float u=p.y-1.26f*t;
    float f=F_noise(n,float2(x*1.18f,u*.069f));
    float b=F_noise(n,float2(x*4.39f,u*.18f+.18f*f));
    float streak=F_noise(n,float2((x+.009f*f)*18.f,u*.77f));
    float width=smoothstep(.7f,2.76f,radius)*(1-smoothstep(7.1f,12.4f,radius));
    float mask=width*smoothstep(-.41f,.37f,p.y)*(1-smoothstep(6.59f,8.88f,p.y));
    float curtain=saturate(.27f+1.14f*f+.64f*b+.33f*streak);
    return F_blue*mask*(.017f+.213f*sq(curtain))*(.16f+.51f*h)*(.71f+.29f*attack);
}
float3 F_lightScatter(float3 rd,float3 ro,float depth,float t){
    float3 scatter=0;
    float pulse=F_pulse(t);
    for(int i=-1;i<=1;i+=2){
        float3 edge=float3(i*7.3f,9.21f,-4.72f)-ro;
        if(depth<length(edge)-.97f)continue;
        float3 delta=normalize(edge)-rd;
        float lens=exp(-abs(delta.x)*38.f)*g(delta.y*680.f);
        float spot=g(length(delta)*340.f)+.23f*g(length(delta)*62.f);
        scatter+=float3(.31f,.76f,1.18f)*(.42f+.73f*pulse)*(spot+.14f*lens);
    }
    return scatter;
}
float3 finalAir(float3 col,float3 rd,float depth,constant Shot &s,texture2d<float> n){
    float t=s.time.x-24;
    float3 ro=s.eye.xyz;
    float2 px=float2(dot(rd,s.right.xyz),-dot(rd,s.up.xyz))*s.info.x/(2*s.eye.w*dot(rd,s.ahead.xyz));
    float2 pix=floor(px+.5f*s.info.xy-s.info.zw);
    float z=fract(hash21(pix)+s.time.z*.618033989f);
    float coneDist=-ro.z/rd.z;
    if(depth>coneDist)col+=F_rainCurtains(ro+rd*coneDist,t,F_pulse(t+24),n);
    col+=F_lightScatter(rd,ro,depth,t+24);
    col=F_intake(col,ro,rd,depth,t,z,n);
    // Low scud across the estuary, in two depth bands.
    for(int k=0;k<2;k++){
        float dz=k==0?4.74f:13.3f;
        float dist=(dz-ro.z)/rd.z;
        if(dist>depth||dist<=0)continue;
        float3 p=ro+rd*dist;
        float2 uv=p.xy*float2(.39f,.78f)+float2(k*29.1f+.027f*t,3.8f);
        float a=F_wisps(n,uv,5);
        float b=F_wisps(n,uv*2.71f+a,5);
        float kpos=p.y-1.6f-.74f*sin(p.x*.63f);
        float bank=(a*.68f+b*.43f+.078f)-.24f*abs(kpos);
        float mask=smoothstep(-.124f,.24f,bank)*smoothstep(.53f,7.f,abs(p.x));
        float3 tint=mix(F_blue,F_coral,.79f*g((p.x+4.7f)*.36f));
        col=mix(col,tint*(.037f+.072f*sq(saturate(.42f-kpos*.61f))+.19f*b*b),mask*.66f);
    }
    if(t<1.55f){
        float2 uv=float2(rd.x,rd.y)*4.46f+float2(.086f,.72f)*t;
        float f=F_wisps(n,uv,5);
        float q=F_wisps(n,uv*1.81f+f+t*.63f,7);
        float d=.59f-t+.64f*f+.56f*q+.31f*abs(rd.x)-.29f*rd.y;
        float3 cloud=F_blue*(.061f+.12f*sq(saturate(.54f+.97f*q-.26f*d))+.088f*g(d*4));
        col=mix(col,cloud,smoothstep(-.28f,.23f,d));
    }
    return col;
}
