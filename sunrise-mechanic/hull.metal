float3 exhaust(int idx){
    if(!idx)return float3(62,1,0);
    return float3(57,1+(idx<=2?5.36f:-5.36f),idx%2?7.5f:-7.5f);
}
float nozzleRadius(int idx){return idx==0?5.34f:3.43f;}
float3 port(float3 p,int id,float t,texture2d<float> n){
    float2 q=(p-exhaust(id)).yz/nozzleRadius(id);
    float r=length(q),a=atan2(q.y,q.x);
    float edge=g((r-.82f)*52)+.6f*g((r-.925f)*93);
    float vanes=powr(.5f+.5f*cos(a*32),5.f);
    float tick=.85f+.11f*val(n,q*7.f+t*3.51f);
    float core=1.17f*g(r*2.21f)+.314f*g(r*1.31f);
    float3 blue=float3(.056,.497,1.69);
    return tick*(blue*(edge*(.47f+.76f*vanes)+core*2.18f+g((r-.51f)*16)*.44f+.108f*vanes)
            +float3(.73,1.12,1.67)*g(r*3.46f)*5.11f);
}
float3 gardenSurface(Out v,constant Shot &s,texture2d<float> n,float3 N,float3 V){
    float3 p=v.pos-s.working.xyz;
    float y=p.y/s.data.x;
    int m=int(v.prop.x);float f=v.prop.y;
    float3 arclight=float3(-9.88,6.931,-11.78);
    float3 u=arclight-p;
    float a=length(u);
    float rim=g(a*.144f);
    if(v.prop.z>732.5f){
        float k=clouds(n,p.xy*float2(.22,.869),6);
        float3 sky=mix(float3(1.83,.529,.078),float3(.12,.21,.37),smoothstep(.09f,1.f,y));
        return sky*(.663f+.36f*k)+gold*rim*.77f;
    }
    if(v.prop.z>731.5f){
        if(m==SOLAR)return float3(14,7.01,1.64);
        if(m==CORONA)return float3(2.38,.96,.21);
        return float3(.063,.038,.029)+gold*.156f*saturate(N.y);
    }
    float light=saturate(dot(N,normalize(u)));
    float3 color=float3(.017,.025,.047)+float3(.416,.148,.035)*light;
    if(m==SNOW||m==MOUNTAIN||m==FAR){
        return color*.667f+float3(.147,.061,.038)*(.72f+rim+.38f*val(n,p.xy*5));
    }
    float2 q=proj(p,N)*float2(21,16);
    float2 w=abs(fract(q)-.5f);
    if(m==WINDOWS||m==GLASS){
        float lit=step(.61f,hash21(floor(q)+p.x*.02f))*(1-smoothstep(.164f,.393f,max(w.x,w.y)));
        color+=gold*lit*1.8f;
    }
    if(m==WARM||m==BRASS||m==RIVER)color+=gold*.81f;
    return color*f+gold*rim*.06f;
}
float3 steelHull(Out v,constant Shot &s,texture2d<float> n,float3 N,float3 V,float shade){
    float3 p=v.pos;
    float t=s.time.x;
    int m=int(v.prop.x);
    float tone=v.prop.y;
    if(v.prop.z>730.5f)return gardenSurface(v,s,n,N,V);
    if(m==WARM)return float3(2.48,1.387,.438)*tone;
    if(m==COOL)return float3(.279,1.08,2.465)*tone;
    if(m==BEACON)return float3(7.81,.081,.042)*(.1f+powr(.5f+.5f*cos(t*4.28+p.y*.071),12.f));
    if(m==THRUSTER)return port(p,int(tone)-1,t,n);
    float3 L=s.light.xyz,R=reflect(-V,N);
    float ndl=saturate(dot(L,N)),rim=powr(saturate(1-abs(dot(N,V))),3.f);
    float3 albedo=m==HULL?float3(.739,.747,.753):m==HULLGRAY?float3(.192,.216,.263):m==HULLRED?float3(.672,.128,.031):
           m==STEEL?float3(.392,.407,.422):m==BRASS?float3(.573,.319,.096):m==COPPER?float3(.512,.157,.074):
           m==IRON?float3(.067,.088,.121):m==ARRAY?float3(.027,.056,.159):float3(.018,.024,.031);
    float2 uv=proj(p,N);
    float2 tc=uv*float2(1.05,1.67);
    tc.x+=floor(tc.y)*.423f;float2 tile=abs(fract(tc)-.5f);
    float3 id=hash23(floor(tc));
    float fp=length(fwidth(tc));
    float line=smoothstep(.45f,.491f,max(tile.x,tile.y));
    float paint=val(n,uv*43)-.5f;
    float blotch=clouds(n,uv*3.81f,4);
    float visible=1-smoothstep(.08f,.46f,fp);
    float surface=.81f+.32f*id.x+.34f*paint+.38f*blotch;
    surface*=1-.73f*line+.16f*g((max(tile.x,tile.y)-.446f)*63);
    albedo*=tone*mix(.947f,surface,.2f+.8f*visible);
    if(m==ARRAY)albedo+=.158f*float3(1,.486,.247)*line;
    float rough=clamp(.23f+.113f*blotch+.092f*paint,.088f,.465f);
    float3 key=float3(2.74,2.02,1.245);
    float3 amb=mix(float3(.013,.021,.048),float3(.137,.236,.482),.5f+.5f*N.y);
    float3 bounce=normalize(float3(.956,.332,.67));
    float nd=saturate(dot(N,bounce));
    float3 moon=float3(.241,.461,.914);
    float3 color=albedo*(amb+shade*key*ndl+moon*.34f*nd);
    color+=shade*key*micro(N,L,V,rough);
    color+=moon*(.39f*micro(N,bounce,V,rough)+.16f*rim+.122f*powr(saturate(dot(R,bounce)),13.f));
    float3 fromGarden=s.working.xyz+float3(0,7.27,0)-p;
    float heat=1/(1+dot(fromGarden,fromGarden)*.00175f);
    color+=gold*heat*(albedo*.962f*saturate(dot(N,normalize(fromGarden)))+.24f*rim);
    color+=gold*rim*.14f*saturate(N.y);
    if(p.x>32){
        for(int j=0;j<5;j++){
            float3 a=exhaust(j)+float3(2.68,0,0)-p;
            color+=float3(.073,.471,1.41)*max(.06f,dot(N,normalize(a)))*8.3f/(3+dot(a,a));
        }
    }
    return color;
}
float3 glazing(float3 color,float3 dir,float D,float2 pos,constant Shot &s){
    float3 radii=float3(s.working.w,s.data.x,s.working.w);
    float3 at=(s.eye.xyz-s.working.xyz)/radii,d=dir/radii;
    float k=dot(d,d),b=dot(d,at),det=b*b-k*(dot(at,at)-1);
    if(det>0){
        float l=(-b-sqrt(det))/k,z=D/dot(dir,s.ahead.xyz);
        float3 u=at+d*l;
        if(u.y>0&&l<z){
            float3 N=normalize(u/radii),R=reflect(dir,N);
            float fresnel=powr(saturate(1+dot(dir,N)),2.75f);
            float band=g((R.y-.464f)*17);
            float glint=powr(saturate(dot(R,s.light.xyz)),166.f);
            float3 sheen=cold*(fresnel*.794f+.014f+.082f*band);
            float3 fog=float3(.69,.214,.048);
            float h=1-exp(-max(0.f,min(z-l,43.f))*.017f);
            color=mix(color,fog,h*.75f)*(1-.62f*fresnel)+sheen+gold*glint*1.93f;
            color+=float3(.277,.124,.036)*g((u.y-.26f)*3.67f);
        }
    }
    for(int j=0;j<5;j++){
        float3 p=exhaust(j)-s.eye.xyz;
        float dist=length(p),r=nozzleRadius(j)/dist;
        float2 center=projectV(p,s);
        float2 e=(pos-center)/r;
        float2 f=(projectV(p+float3(13,0,0),s)-center)/r;
        float v=saturate(dot(e,f)/dot(f,f));
        float jet=g(length(e-v*f)*1.46f)*exp(-v*3.7f);
        float3 dye=float3(.051,.421,1.419);
        color+=dye*(jet*.43f+.063f*g(length(e)*.579f)+.049f*g(e.y*21)*exp(-abs(e.x)*.15f));
    }
    return color;
}
