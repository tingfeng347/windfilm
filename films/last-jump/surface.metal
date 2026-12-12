struct Point{ float4 p,n; };
struct Out{
    float4 clip [[position]];
    float3 pos,nrm;
    float2 mat [[flat]];
};
float3 lightSpace(float3 p,constant Shot& s){
    return float3(dot(p,s.lx.xyz),dot(p,s.ly.xyz),-dot(p,s.light.xyz)*.5f)/56.f+float3(0,0,.5f);
}
vertex float4 shadow(uint id [[vertex_id]],device const Point *v [[buffer(0)]],constant Shot& s [[buffer(1)]]){
    return float4(lightSpace(v[id].p.xyz,s),1);
}
vertex Out model(uint id [[vertex_id]],uint instance [[instance_id]],device const Point *v [[buffer(0)]],
                 constant Shot& s [[buffer(1)]],device const float4 *placement [[buffer(2)]]){
    Point a=v[id]; float3 p=a.p.xyz;
    if(a.p.w>=20){
        float4 b=placement[instance];
        float yaw=.32f*sign(b.x);
        p.xz=rot(p.xz,yaw);
        a.n.xz=rot(a.n.xz,yaw);
        p=b.xyz+p*b.w;
    }
    float3 delta=p-s.eye.xyz;
    float z=dot(delta,s.ahead.xyz);
    float2 pos=float2(dot(delta,s.right.xyz),dot(delta,s.up.xyz))/(s.eye.w*float2(1,s.right.w));
    pos-=s.info.zw*float2(2,-2)*z/s.info.xy;
    return {float4(pos,z-.3f,z),p,a.n.xyz,float2(a.p.w,a.n.w)};
}
float occlusion(float3 p,float3 N,constant Shot& s,depth2d<float> map){
    constexpr sampler pc(coord::normalized,filter::linear,address::clamp_to_edge,compare_func::less_equal);
    float3 v=lightSpace(p+N*.027f,s);
    float2 uv=v.xy*float2(.5f,-.5f)+.5f;
    float d=v.z-.00013f;
    float result=0;
    for(int j=0;j<4;j++){
        float2 offset=float2(j&1,j>>1)-.5f;
        result+=map.sample_compare(pc,uv+offset*.000233f,d);
    }
    return result*.25f;
}
float3 turbine(int id,float3 p,float t,texture2d<float> n){
    float2 dp=p.xy-engineXY(id-10);
    float r=length(dp)/3.4f,a=atan2(dp.y,dp.x);
    float power=burn(t,id-10);
    float flicker=.91f+.09f*sin(t*82.f+float(id)*13);
    float grate=.29f+.71f*smoothstep(.3f,.6f,fract(a*18/pi));
    float core=g(r*2.93f)*6.65f;
    float rim=g((r-.83f)*45.f)*6.f+g((r-.7f)*43.f)*1.8f+g((r-.95f)*104)*2;
    float turbulence=val(n,dp*8+t*2);
    float azimuth=atan2(dp.y,dp.x);
    float vanes=.5f+.5f*cos(54*azimuth+r*6);
    float ribs=smoothstep(.45f,.52f,r)*(.1f+.9f*sq(vanes));
    float scale=g((r-.44f)*32)+g((r-.62f)*45)+g((r-.915f)*81);
    float pilot=g(r*6.f)*(.37f+.055f*sin(t*3.f));
    float3 fuel=float3(.055,.34,1)*(.68f+grate*rim*.71f+turbulence*.24f)*(.5f+.5f*g(r*1.4f))+float3(.62,.83,1)*core;
    float3 idle=float3(.015,.084,.15)*(.047f+grate*rim*.45f)+float3(.013,.018,.023)*turbulence;
    idle+=float3(.022,.064,.129)*(scale*.56f+ribs*.42f+pilot);
    idle+=float3(.13,.105,.096)*pow(vanes,4.f)*g((r-.59f)*14);
    return mix(idle,fuel*power*flicker*1.33f,smoothstep(.025f,.16f,power));
}
float microSpec(float3 N,float3 L,float3 eye,float alpha){
    float3 H=normalize(L+eye);
    float ndh=saturate(dot(N,H)),ndl=saturate(dot(N,L)),ndv=saturate(dot(N,eye));
    float a2=alpha*alpha;
    float den=sq(ndh)*(a2-1)+1;
    float f=.12f+.88f*pow(1-saturate(dot(H,eye)),5.f);
    return min(3.f,a2*f/(4*sq(den)*(ndv+.19f)))*smoothstep(.0f,.15f,ndl);
}
fragment float4 material(Out v [[stage_in]], constant Shot& s [[buffer(1)]],texture2d<float> n [[texture(0)]],depth2d<float> depth [[texture(2)]],
                         array<depth2d<float>,12> envMap [[texture(3)]],constant float4 *envAxis [[buffer(3)]]){
    float3 p=v.pos,N=normalize(v.nrm);
    int m=int(v.mat.x);
    float tone=v.mat.y,t=s.time.x;
    float3 V=normalize(s.eye.xyz-p);
    float3 L=s.light.xyz;
    float ndl=saturate(dot(N,L));
    float rim=pow(1-abs(dot(N,V)),3.f);
    float3 cold=float3(.34,.60,1.0),gold=float3(1,.625,.297);
    bool inside=t>=15&&t<23;
    if(m>=20){
        float dist=length(p-s.eye.xyz);
        float haze=1-exp(-dist*.00088f);
        float2 armor=float2(atan2(p.z,p.x)*18.f,p.y*.91f);
        float filaments=sq(sin(armor.y*1.29f+armor.x));
        float3 color=(m==20?float3(.029,.045,.057):float3(.146,.069,.022))*(.19f+1.8f*ndl)+gold*rim*.37f;
        color*=.58f+.42f*filaments;
        color+=gold*.72f*microSpec(N,L,V,.20f);
        if(m==22){
            float reaction=g((t-27.6f+(p.z-125.f)*.00072f)*3.4f);
            color=float3(2.8,1.15,.19)*tone*(.66f+.94f*reaction);
        }
        return float4(mix(color,float3(.011,.022,.036),haze),1);
    }
    if(m==9 && abs(p.z-42.35f)<.02f){
        float2 q=abs(p.xy)-(p.y>0?float2(6.48,3.85):float2(5,4.89));
        float r=length(q)/.86f;
        float grid=.52f+.48f*cos(21*atan2(q.y,q.x));
        float3 e=float3(.057,.42,1.09)*(.069f+g(r*2.89f)*1.26f+g((r-.79f)*23.f)*(.27f+grid)+.086f*grid);
        return float4(e,1);
    }
    if(m>=6&&m<=9){
        float3 e=m==6?float3(1.37,1.79,2.13):m==7?float3(3.05,1.25,.24):m==8?float3(7,.027,.012):float3(.025,.58,1.53);
        if(m==8)e*=.08f+1.72f*pow(saturate(cos(t*4.1f+p.z*.072f)),24.f);
        return float4(e*tone,1);
    }
    if(m>=10&&m<=12)return float4(turbine(m,p,t,n),1);
    float3 base=m==0?float3(.70,.732,.745):m==1?float3(.264,.286,.302):m==2?float3(.091,.11,.124):
                m==3?float3(.021,.028,.036):m==4?float3(.46,.249,.086):m==5?float3(.043,.064,.087):
                m==13?float3(.65,.108,.022):float3(.63,.68,.76);
    // Triplanar plate tessellation, paint mottling and seam deposits.
    float3 na=abs(N);
    float2 uv=na.z>max(na.x,na.y)?p.xy:na.y>na.x?p.xz:p.yz;
    float2 cells=uv*float2(1.25,.75);
    cells.y+=floor(cells.x)*.361f;
    float2 f=abs(fract(cells)-.5f);
    float seam=max(f.x,f.y);
    float fp=length(fwidth(uv));
    float visibility=1-smoothstep(.025f,.15f,fp);
    float coarse=hash21(floor(cells));
    float details=val(n,uv*39);
    float wash=val(n,uv*3.4f);
    float gap=smoothstep(.477f-.16f*fp,.499f,seam);
    float reverse=smoothstep(.46f,.472f,seam)*(1-gap);
    float plate=(.84f+.22f*coarse+.21f*(wash-.5f)+.14f*(details-.5f))*(1-.65f*gap+.12f*reverse);
    base*=tone*mix(.94f,plate,.16f+.84f*visibility);
    float rough=(m==14||m==4?.126f:m==0?.28f:.203f)+.096f*(coarse-.5f);
    float shade=occlusion(p,N,s,depth);
    float3 ambient=mix(float3(.009,.015,.026),float3(.102,.146,.21),.5f+.5f*N.y);
    float3 key=float3(1.85,1.28,.74);
    if(t>=23){key=float3(2.03,1.33,.57); ambient*=float3(.81,1.24,1.16);}
    if(inside){
        key=mix(float3(.37,1.28,3),float3(2.21,.87,.36),.5f+.5f*sin(t*2.5f));
        ambient*=1.24f;
    }
    float3 bounce=normalize(float3(-.74f,.5f,.6f));
    float back=saturate(dot(N,bounce));
    float3 reflection=reflect(-V,N);
    float env=pow(saturate(dot(reflection,bounce)),13.f);
    constexpr sampler pc(coord::normalized,filter::linear,address::clamp_to_edge,compare_func::less_equal);
    float ambientSum=0, total=0;
    float3 offset=p+N*.068f;
    for(int j=0;j<12;j++){
        float3 probe=envAxis[j*3].xyz;
        float weight=saturate(dot(probe,N));
        float2 tc=.5f+float2(dot(offset,envAxis[j*3+1].xyz),-dot(offset,envAxis[j*3+2].xyz))/112.f;
        float brightness=envMap[j].sample_compare(pc,tc,.49968f-dot(probe,offset)/112.f);
        ambientSum+=brightness*weight;
        total+=weight;
    }
    float ambientVisibility=.065f+.935f*pow(saturate(ambientSum/total),1.51f);
    float3 color=base*((ambient+cold*back*.05f)*ambientVisibility+ndl*key*shade);
    color+=key*shade*microSpec(N,L,V,rough);
    color+=cold*ambientVisibility*(rim*(.029f+.093f*saturate(N.y))+.136f*env)*(m==3?.28f:1.f);
    if(t<5) color+=ambientVisibility*gold*pow(saturate(dot(reflection,normalize(float3(-.86,.11,-1)))),12.f)*.38f;
    if(inside)color+=ambientVisibility*mix(cold,gold,.5f+.5f*sin(11*reflection.y+t*3.7f))*(.054f+.23f*rim)*(.6f+.4f*sin(reflection.x*8+t*8));
    if(p.z>28.f){
        for(int i=0;i<3;i++){
            float3 q=float3(engineXY(i),52.2f)-p;
            float l=length(q);
            color+=float3(.081,.44,1.4)*burn(t,i)*max(.052f,dot(q/l,N))*12.f/(l*l+4);
        }
    }
    return float4(max(color,0.f),1);
}
