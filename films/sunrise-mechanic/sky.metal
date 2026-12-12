float2 screenPlane(float2 uv,constant Shot &s){
    return (uv-.5f)*float2(2,-2*s.right.w)*s.eye.w;
}
float2 projectV(float3 dir,constant Shot &s){
    return float2(dot(dir,s.right.xyz),dot(dir,s.up.xyz))/max(.001f,dot(dir,s.ahead.xyz));
}
float3 ray(float2 p,constant Shot &s){return normalize(s.ahead.xyz+s.right.xyz*p.x+s.up.xyz*p.y);}
float sq(float v){return v*v;}
float g(float x){return exp(-x*x);}
float3 hash23(float2 p) {
    float3 p3=fract(float3(p.xyx)*float3(.1031,.1030,.0973));
    p3+=dot(p3,p3.yzx+33.33);
    return fract((p3.xxy+p3.yzz)*p3.zyx);
}
float hash21(float2 p){return hash23(p).x;}
float val(texture2d<float> n,float2 p){return n.sample(rpt,(p+.5f)/512.f,level(0)).x;}
float clouds(texture2d<float> n,float2 p,int count){
    float f=0,w=.55;
    for(int i=0;i<count;i++){
        f+=(val(n,p)-.5f)*w;
        p=float2(p.x*1.59-p.y*1.28,p.y*1.59+p.x*1.28)+7.421;
        w*=.555;
    }
    return f;
}
constant float3 cold=float3(.275,.58,1.0),gold=float3(1,.425,.103),amber=float3(1,.249,.038);
float3 aperture(float3 rayDir,constant Shot &s){
    float r=length(rayDir-s.sun.xyz)/s.sun.w;
    float3 disk=float3(10,5.32,1.76)*(1-smoothstep(.99f,1.01f,r))*(1-.4f*sq(saturate(r)));
    float3 halo=gold*.65f/(.5f+r*r)+amber*(.135f*exp(-r*.55f)+.1f*exp(-r*.17f));
    return (disk+halo)*s.light.w;
}
float3 haze(float3 rd,constant Shot &s){
    float r=length(rd-s.sun.xyz);
    return float3(.0085,.018,.041)+s.light.w*(mix(float3(.12,.165,.231),float3(.392,.205,.13),g(r*1.99f))
           +float3(.62,.199,.039)*g(r*5));
}
// A warm back-lit bank and a higher wispy layer, each with a different prevailing wind.
float3 dawn(float3 rd,constant Shot &s,texture2d<float> n){
    float t=s.time.x,d=s.light.w;
    float h=rd.y,dx=length(rd-s.sun.xyz);
    float3 col=mix(float3(.012,.023,.053),float3(.0013,.0046,.016),smoothstep(.01f,.36f,h));
    float v=smoothstep(.031f,.32f,h);
    float3 up=mix(float3(.022,.105,.217),float3(.036,.094,.192),smoothstep(.235f,.56f,h));
    float3 base=mix(float3(.97,.26,.05),float3(.341,.097,.046),smoothstep(.015f,.21f,h));
    float3 day=mix(base,up,v);
    day+=float3(.54,.129,.029)*g(dx*4.8f)+float3(.05,.013,.003)*g(dx*1.7f);
    col+=d*day;
    float theta=atan2(rd.x,-rd.z);
    float2 p=float2(theta,log(1.22f+max(-.45f,h*3))*1.13f);
    float2 a=p*float2(4.9,13.4)+float2(78.3-.028*t,34.8);
    float coarse=clouds(n,a,5);
    float shelf=clouds(n,a*float2(1.97,1.25)+.69f*coarse,7);
    float density=.87f*coarse+shelf*.75f+.066f*cos(33*h+2*theta)-.078f;
    density-=.205f*g(dx*5.75f);
    float high=smoothstep(.12f,.48f,h);
    float f=clouds(n,a*float2(.73,5.3)+28+t*.012f,6);
    float streaks=smoothstep(.008f,.275f,f+.42f*coarse-.03f)*smoothstep(.03f,.11f,h);
    float mask=smoothstep(-.095f,.11f,density)*smoothstep(-.003f,.07f,h);
    float halo=exp(-5.f*dx);
    float3 sun=aperture(rd,s);
    col+=sun*(1-streaks*.18f);
    col+=streaks*(d*mix(float3(.58,.224,.069),float3(.116,.072,.063),high)+float3(.0017,.003,.006));
    float shade=clouds(n,a+float2((s.sun.x-rd.x)*.095,-.32),4);
    float relief=saturate(.50f-2.1f*shade-1.71f*density);
    float3 edges=mix(float3(.33,.111,.077),float3(1.13,.489,.171),relief+halo*.5f);
    float3 cloud=mix(float3(.009,.016,.036),float3(.0021,.005,.016),high);
    cloud+=d*mix(edges,float3(.066,.063,.109),saturate(.12f+.67f*high+density*1.6f));
    cloud+=d*gold*(.28f+halo)*g(density*10)*(.64f-.39f*high);
    return mix(col,cloud,mask*.94f);
}
// Star catalogue in angular coordinates. The small variation of intensity simulates scintillation.
float3 starmap(float2 pos,float period,float cut,float gain,float t){
    float2 p=pos/period;
    float3 key=hash23(floor(p));
    float2 dist=(fract(p)-.17f-.66f*key.xy)*period;
    float b=saturate((key.z-cut)/(1-cut));
    float r=.06f+.16f*sq(b);
    float rad=dot(dist,dist);
    float br=(.029f+.97f*b*b*b)*(.82f+.18f*sin(151*key.y+t*(2.9f+key.x*3.48f)))*step(cut,key.z);
    float3 col=mix(float3(.41,.67,1),float3(1,.72,.47),key.x);
    return col*gain*br*(exp(-rad/r)+.03f*exp(-rad/(r*10))+.0016f*exp(-rad/(r*160)));
}
float3 space(float3 rd,constant Shot &s,texture2d<float> n){
    float2 p=float2(atan2(rd.x,-rd.z),asin(rd.y));
    float2 a=rot(p+float2(.66,.27),-.46f);
    float base=clouds(n,a*5+34,7);
    float h=a.y-.01f+.12f*sin(a.x*3)+.135f*base;
    float emiss=clouds(n,a*float2(12,21)+base*.88f,8);
    float dust=clouds(n,a*float2(37,53)+emiss+193.f,6);
    float3 vapor=mix(float3(.13,.37,.79),float3(1,.56,.32),smoothstep(-.12f,.305f,emiss+base+.5f*dust));
    float light=(.012f*g(h*6)+.016f*g(h*15))*exp(4*base+4.1f*emiss-3.7f*abs(dust));
    float3 c=float3(.00093,.00172,.004)+vapor*light;
    float2 xy=p*2180;float t=s.time.x;
    c+=starmap(xy,6,.829,.114,t)*(.59f+g(h*9)*1.43f);
    c+=starmap(xy+170,17,.77,.47,t)*(.7f+g(h*6)*1.65f);
    c+=starmap(xy+570,35,.749,2.51,t);
    c+=starmap(xy+313,101,.734,19.46,t);
    return c;
}
float3 below(float3 rd,constant Shot &s,texture2d<float> n){
    float3 color=mix(float3(.002,.006,.018),float3(.021,.05,.103),g((rd.y+.06f)*4));
    float2 p=rd.xz/(.4f+abs(rd.y));
    float cloud=clouds(n,p*3.12f+21+float2(.026,0)*s.time.x,8);
    float edge=smoothstep(-.22f,.13f,cloud);
    color*=.34f+edge*.66f;
    float2 city=rd.xz/max(.02f,-rd.y)*313;
    float2 world=floor(city);
    float block=smoothstep(.0f,.12f,clouds(n,city*.015f,4));
    float3 dots=hash23(world);
    float lamps=step(.66f,dots.x)*g(length(fract(city)-.12f-dots.yz*.76f)*7)*block;
    lamps*=smoothstep(.09f,.3f,-rd.y)*(1-edge);
    float2 tile=rd.xz/max(.03f,-rd.y)*14;
    tile=rot(tile,.46f+.068f*floor(tile.y*.148f));
    float2 grid=abs(fract(tile)-.5f);
    float2 section=abs(fract(tile/7)-.5f);
    float artery=g(grid.x*44)+g(grid.y*37);
    float central=g(section.x*147)+g(section.y*159);
    float district=smoothstep(-.16f,.169f,clouds(n,tile*.126f+215,5));
    district*=smoothstep(.093f,.456f,-rd.y)*(1-.946f*edge);
    float3 points=(gold*(.03f*artery+.16f*central)+float3(.056,.078,.167)*(.13f+val(n,tile*3.2f)))*district;
    points+=district*(val(n,tile*9.5f)>.65f?gold*.59f:cold*.428f)*lamps*4.1f;
    points+=district*powr(val(n,tile*8.1f),12.f)*float3(2.24,1.24,.364);
    return color+points;
}
fragment float4 drawSky(float4 pix [[position]],constant Shot &s [[buffer(1)]],texture2d<float> n [[texture(0)]]){
    float2 uv=(pix.xy+s.info.zw)/s.info.xy;
    float3 rd=ray(screenPlane(uv,s),s);
    int stage=int(s.stage.x);
    float3 color;
    if(stage==TOWN||stage==VAULT)color=dawn(rd,s,n);
    else if(stage==ARK)color=space(rd,s,n);
    else color=below(rd,s,n);
    if(stage==VAULT)color=mix(color,float3(.0011,.0024,.0051),smoothstep(23.52f,25.337f,s.time.x));
    return float4(color,1);
}
