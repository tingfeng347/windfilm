// All sky lighting is evaluated in scene-linear HDR. This panorama stays fixed
// in world space. Lensing samples it through the full range of longitudes.
float3 stellarField(float2 pos,float pitch,float threshold,float gain){
    float2 p=pos/pitch;
    float3 key=hash23(floor(p));
    float2 d=(fract(p)-.15f-.7f*key.xy)*pitch;
    float l=dot(d,d);
    float b=saturate((key.z-threshold)/(1-threshold));
    float r=.60f+b*b*.59f;
    float3 c=mix(float3(.37,.58,1),float3(1,.73,.42),key.x);
    return c*gain*(.12f+.88f*b*b*b)*step(threshold,key.z)*(exp(-l/(r*r))+.03f*exp(-l/(r*r*6)));
}
fragment float4 atlas(float4 frag [[position]],texture2d<float> n [[texture(0)]]){
    float2 xy=frag.xy,uv=(xy/float2(8192,4096)-.5f)*float2(tau,pi);
    float2 p=rot(uv,float(-.3));
    float dust=clouds(n,p*5+18,8);
    float h=p.y+.09f*sin(2.5f*p.x)-.065f+dust*.18f;
    float body=g(h*5.5f), filament=g(h*18.f);
    float cirrus=clouds(n,p*float2(9,21)+dust*.75f,8);
    float holes=clouds(n,p*float2(32,63)+47.f+cirrus*1.4f,6);
    float speck=val(n,xy);
    float3 gas=mix(float3(.14,.33,.66),float3(1,.65,.36),smoothstep(-.13f,.18f,cirrus+dust));
    float nebula=exp(5*dust+4*cirrus+3*holes)*(.0055f*body+.013f*filament);
    float3 bg=float3(.00085,.0014,.0029)+gas*nebula*(.75f+.55f*speck);
    bg+=stellarField(xy,9,.86,.073)*(.45+body*1.7f)*(.48+speck);
    bg+=stellarField(xy+17,14,.82,.39)*(.55+body*1.4f);
    bg+=stellarField(xy+423,34,.78,1.15);
    bg+=stellarField(xy+2,72,.88,4.15);
    return float4(bg,1);
}
float3 cosmos(texture2d<float> sky,float3 d,float lod=0){
    d=normalize(d);
    float2 uv=.5f+float2(atan2(d.x,-d.z)/tau,asin(d.y)/pi);
    return sky.sample(skyFilter,uv,level(lod)).xyz;
}
float3 star(float3 d,float3 center,float radius,float3 hue,float energy){
    float2 p=d.xy/max(.1f,-d.z)-center.xy;
    float r=length(p)/radius;
    float halo=1.1f/(.65f+r*r)+.085f*exp(-.11f*r)+.011f*exp(-.033f*r);
    float flare=.038f*exp(-abs(p.x)*7-abs(p.y)*260)+.22f*exp(-abs(p.x)*17-abs(p.y)*1050);
    return energy*(hue*(halo+flare)+mix(hue,float3(1),.28f)*18*(1-smoothstep(.88f,1.01f,r)));
}
// A spiral galaxy, including a foreground lane of absorbing dust.
float3 island(float2 xy,texture2d<float> n,float t){
    float2 p=rot(xy,-.42f)*float2(1.12,2.4);
    float r=length(p),a=atan2(p.y,p.x)+log(r+.09f)*3.55f+t*.057f;
    float2 w=rot(p,log(r+.1f)*3.55f+t*.057f);
    float cl=clouds(n,w*19+15,7);
    float arms=pow(.5f+.5f*sin(a*2+cl*4.4f),3.f);
    float knots=exp(6.8f*cl)*(arms+.3f)*(.5f+val(n,p*470));
    float3 gas=mix(float3(.15,.43,1.1),float3(1.7,1.37,1),exp(-5*r));
    return gas*(.54f*knots*exp(-r*4.4f)+.14f*g(r*2.5f))+float3(1,.86,.51)*(6*g(r*17)+.7f*g(r*6));
}
// Integrate sparse star trails in log-polar coordinates. Each layer has an
// independent optical depth. Their transverse width remains subpixel at infinity.
float3 trails(float2 p,float scroll,float elongation,float density){
    float r=length(p)+.0001f;
    float a=atan2(p.y,p.x)/tau+.5f;
    float3 result=0;
    for(int i=0;i<3;i++){
        float count=180+123*i;
        float2 tc=float2(a*count,log(r)*2.8f-scroll*(1+.23f*i));
        float3 key=hash23(floor(tc)+31*i);
        float2 v=fract(tc)-.5f;
        v.x+=(key.x-.5f)*.8f;
        v.y+=(key.y-.5f)*.12f;
        float size=clamp(.00035f*count/(r*tau),.025f,.18f);
        float flash=g(v.x/size)*g(v.y/(.011f+elongation*(.19f+.07f*key.z)));
        result+=flash*smoothstep(1-.37f*density,1.f,key.z)*mix(float3(.31,.63,1),float3(1,.78,.54),key.y);
    }
    return result*smoothstep(.04f,.25f,r);
}
float3 portal(float3 rd,float t,texture2d<float> sky,texture2d<float> n){
    float w=smoothstep(5.f,9.55f,t),rush=smoothstep(11.5f,15.3f,t);
    float2 p=rd.xy/(-rd.z)-float2(.0,.017);
    float r=max(.0001f,length(p));
    float radius=.003f+.212f*w+.031f*smoothstep(8,13,t)+.044f*pow(max(0.f,t-12.1f),2.82f);
    float2 unitP=p/r;
    float b=r/radius;
    float2 warped=p*(1.f-1.f/(b*b))-.011f*rush;
    float3 outer=cosmos(sky,float3(warped,-1))*float3(.86,.94,1.1);
    float a=atan2(p.y,p.x);
    float2 refraction=unitP*(asin(min(1.f,b))+.026f*log(.01f+abs(b-1.f)));
    float3 other=cosmos(sky,float3(rot(refraction,t*.014f)+1.11f,-.52f))*1.15f;
    other+=island(rot(refraction,.15f)-float2(.12,.075f),n,t);
    other*=float3(.74,.97,1.26);
    float3 color=mix(other,outer,smoothstep(.991f,1.003f,b));
    // The lensed source is strongest on the sunward limb.
    float u=b-1;
    float striae=clouds(n,float2(16*a,31*u-.3f*t),6);
    float side=.55f+.41f*cos(a-.55f)+.26f*cos(3*a+1.4f);
    float bright=pow(max(.06f,side+.52f*striae),2.f);
    float line=g(u*170)*5.f+g((u-.026f)*320)*1.2f+g((u+.052f)*180)*.36f;
    float k=clouds(n,unitP*4.3f+t*.07f,5);
    float ring=(line+.48f*g(u*33)+.15f*g(u*11)+.042f*g(u*3.8f))*exp(k*2.3f);
    ring+=.47f*g((u-.042f-.012f*striae)*45)*exp(6.7f*striae);
    float3 glow=mix(float3(.35,.56,1),float3(1,.53,.19),smoothstep(-.032f,.018f,u));
    color+=glow*(.15f+bright*1.95f)*ring;
    color+=float3(.5,.73,1)*g((u+.104f+.017f*striae)*80)*(.18f+.14f*cos(a*5));
    color+=star(float3(p,-1),float3(.91f,.42f,0)*radius,.004f+.003f*w,float3(1,.55,.21),w*2);
    color+=trails(p,(t-11.5f)*(t-11.5f)*.37f,rush,.57f)*rush*.84f;
    return mix(cosmos(sky,rd),color,smoothstep(5.03f,5.9f,t));
}
// A sequence of warped annular space-time sheets in perspective. Changing
// depth, radius, roll and curvature give independent parallax at each crossing.
float3 throat(float2 uv,float t,texture2d<float> sky, texture2d<float> n){
    float h=t-15;
    float progress=.83f*h+.072f*h*h;
    float2 center=float2(.089f*sin(h*1.25f),.067f*cos(h*1.77f));
    float2 p=uv-center;
    float r=max(.001f,length(p)), a=atan2(p.y,p.x);
    float inv=1.f/(r+.075f);
    float3 color=cosmos(sky,float3(rot(p,h*.6f+inv*.32f),-.18f))*float3(.68f,.88f,1.34f);
    float z=inv+progress*2.5f;
    float2 around=p/r;
    float2 flow=rot(around,-h*.34f+.18f*inv+.23f*sin(z*.75f));
    float cl=clouds(n,flow*3.7f+float2(z*.21f,0),6);
    float plasma=clouds(n,flow*13+cl*.9f+z*.36f,6);
    float3 ice=float3(.12,.52,1.3),ember=float3(1.3,.49,.16);
    float heat=.5f+.45f*sin(a*3-h*.95f+inv*.8f)+.25f*sin(a+h*2);
    float3 tint=mix(ice,ember,smoothstep(.36f,.92f,heat+cl));
    color+=tint*(.012f+.19f*g((plasma-.27f)*24))*exp(6*cl+2.3f*plasma)*(.25f+.75f*smoothstep(0.f,.28f,r));
    // The same galaxy is reflected at different inclinations as the throat folds.
    for(int side=-1;side<=1;side+=2){
        float2 fold=rot(p,-.75f*h-side*.68f);
        float2 local=(fold-float2(side*.397f,.062f*sin(h*2)))*1.96f;
        local.y+=side*.74f*local.x*local.x;
        float reflection=.11f+.25f*sq(sin(1.46f*h+side));
        color+=island(rot(local,1.62f),n,t)*reflection*float3(.46,.73,1);
    }
    float2 field=rot(around,.2f*inv-h*.05f);
    float wisps=val(n,field*195+z*.13f);
    color+=tint*pow(wisps,13.f)*.23f*(.48f+cl);
    for(int j=7;j>=0;j--){
        float idx=floor(progress)+float(j);
        float depth=(idx-progress+.78);
        float ang=idx*2.39996f;
        float2 offset=.105f*float2(sin(idx*.85f),cos(idx*.64f));
        float2 q=rot(uv-mix(offset,center,smoothstep(1.f,7.f,depth)),ang+.24f*h);
        q.y*=1.34f+.3f*sin(ang+h);
        float radius=length(q);
        float ang2=atan2(q.y,q.x);
        float k=radius*depth*(1.f+.155f*sin(3.f*ang2+ang+h*.61f)+.19f*sin(ang2+idx*3))-.56f;
        float weight=smoothstep(.1f,.67f,depth)*(1-smoothstep(5.8f,7.65f,depth));
        float2 axis=q/max(radius,.0001f);
        float wav=val(n,axis*4+ang+float2(k*2,h*.24f))-.5f;
        k+=.023f*wav;
        float3 ribbons=mix(ice,ember,.5f+.5f*cos(ang2+ang));
        float bright=sq(.52f+.44f*sin(ang2*2+ang+h*.37f)+.46f*wav);
        float3 ref=cosmos(sky,float3(axis*(1.f+.6f*sin(22*k)),2.3f*sin(k*8.f+ang)));
        float ridge=g(k*146)*1.49f+g(k*37)*.44f+.096f*g(k*10);
        ridge+=g((k-.021f-.014f*wav)*192)*.51f+g((k+.046f)*120)*.11f;
        color=mix(color,ref*3+ribbons*.019f,weight*g(k*10)*.69f);
        color+=ribbons*(bright+.028f)*ridge*weight;
    }
    color+=trails(p,progress*2.75f,.88f,.58f)*.80f;
    color+=trails(rot(p,.82f),progress*2.23f,.55f,.49f)*tint*.39f;
    color+=float3(.45,.74,1)*(.074f*g(r*9)+.36f*g(r*37));
    float exitGlow=smoothstep(20.9f,22.99f,t);
    color+=float3(.76,.86,1)*exitGlow*exitGlow*(.045f+10*g(r/(.02f+.21f*pow(exitGlow,6.f))));
    return color;
}
fragment float4 drawSky(float4 f [[position]],constant Shot& s [[buffer(1)]],texture2d<float> n [[texture(0)]],texture2d<float> sky [[texture(1)]]){
    float2 uv=screenPlane((f.xy+s.info.zw)/s.info.xy,s);
    float3 rd=ray(uv,s);
    float t=s.time.x;
    float3 bg=cosmos(sky,rd);
    if(t<5.f){
        float3 sat=normalize(float3(-1.31,.003,-1));
        float3 sun=normalize(float3(.71,.30,-.64));
        bg+=star(rd,float3(.094,.054,-1),.009f,float3(1,.57,.19),1.52f);
        bg=planet(bg,rd,sat*3.89f,normalize(float3(-.19,1,.57)),sun,false,t,n);
    }else if(t<15){
        bg=portal(rd,t,sky,n);
        if(t<10)bg=planet(bg,rd,normalize(float3(-1.31,.003,-1))*3.89f,normalize(float3(-.19,1,.57)),normalize(float3(.71,.30,-.64)),false,t,n);
    }else if(t<23){
        bg=throat(uv,t,sky,n);
    }else{
        float3 d2=float3(rot(rd.xy,-.75f),rd.z); d2.xz=rot(d2.xz,-1.13f); bg=cosmos(sky,d2);
        bg+=star(rd,float3(-.298,.116,-1),.022f,float3(1,.52,.145),1.25f);
        bg+=star(rd,float3(-.166,.167,-1),.0102f,float3(.56,.77,1),.95f);
        bg+=star(rd,float3(-.093,.087,-1),.0078f,float3(1,.32,.105),.86f);
        bg=planet(bg,rd,float3(1.39,.46,-3.9),normalize(float3(-.28,.96,.24)),normalize(float3(-.79,.115,-.30)),true,t,n);
    }
    return float4(bg,1);
}
