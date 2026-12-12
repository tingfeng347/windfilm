// A slow extension of the wrist, then an isolated flexion of digit II.
// The skin, papillae, vessels and embedded light organs use this same field.
float indexWeight(float3 p){
    float z=p.z-(.123f*p.x+.09f);
    return smoothstep(-4.51f,-3.17f,z)*fall(2.96f,5.11f,z)*fall(14.f,21.f,p.x);
}
float loadIndex(constant Shot&s){
    float load=s.knock.z*smoothstep(26.83f,27.92f,s.time.x);
    float strength=.836f+.244f*smoothstep(float(OCEAN_CALL+GAP_ONE),float(OCEAN_CALL+GAP_ONE+6),s.time.y);
    return load*strength;
}
float3 reach(float3 p,constant Shot&s){
    float t=s.time.x,arrive=s.pulse.x;
    float w=indexWeight(p);
    float curl=loadIndex(s);
    float knuckle=fall(3.51f,21.67f,p.x);
    float d=1-arrive;
    float3 q=p;
    float extension=smoothstep(24.61f,27.74f,t+.02f*p.z);
    float lower=1-extension;
    q.z*=1-.21f*lower*knuckle;
    q.x+=knuckle*lower*(2.4f+.21f*abs(p.z));
    q.y-=knuckle*lower*(7.3f+.19f*abs(p.z));
    // The fingertip makes a shallow arc, preserving arc length to first order.
    float arc=.514f*curl*w;
    float2 hit=rot(float2(q.x-13.8f,q.y+2.3f),arc);
    q.xy=hit+float2(13.8f,-2.3f);
    q.x+=.91f*curl*w*knuckle;
    q.z+=.66f*curl*w*knuckle;
    q.y-=17.f*d*d+4.7f*d+1.1f*lower+.059f*max(0.f,p.x-34);
    q.x+=8.61f*d;
    q.z+=2.73f*d;
    q.y+=d*1.47f*sin(.087f*p.x+1.18f*t+.072f*p.z);
    q.y+=.061f*(1-w)*sin(.123f*p.x+.873f*t-.194f*p.z);
    q.y=-.227f-.12f*log(1.f+exp(min(80.f,-(q.y+.227f)/.12f)))+min(0.f,q.y+9.827f);
    return q;
}
float4 handSurface(Out f,constant Shot&s,texture2d<float> n){
    float3 p=f.pos,l=f.local,V=normalize(s.eye.xyz-p),N=normalize(f.nrm);
    float t=s.time.x,w=indexWeight(l);
    float nv=abs(dot(V,N));
    float3 tissue=vfBm(n,l*.849f,5);
    float3 tissue2=vfBm(n,l*2.477f+tissue*.49f,3);
    float3 striations=vfBm(n,l*float3(.231f,.426f,1.739f)+tissue*.276f,4);
    float fine=sq(saturate(.56f+1.2f*tissue2.z));
    float caustic=g(tissue.y*32.f)+.46f*g((striations.z+tissue.x*.091f)*53);
    float phase=.53f*l.x+2.1f*t+.349f*l.z+.63f*tissue.z+.171f*l.y;
    float pulsation=.18f+.82f*pow(.5f+.5f*cos(phase),3.11f);
    float3 aqua=float3(.016f,.379f,1.247f);
    float3 cyan=float3(.042f,.932f,1.693f);
    float3 quartz=float3(.59f,1.27f,1.39f);
    float3 indigo=float3(.018f,.061f,.412f);
    float3 color=0;
    float amplitude=f.prop.y;
    float falloff=exp(.109f*p.y);
    int m=int(f.prop.x);
    if(m==PALM){
        float rim=pow(1-saturate(nv+.086f*striations.z),3.19f);
        float striae=g(32*striations.y);
        float net=g((fract(1.2f*l.z+.283f*l.y+.066f*l.x+striations.x*.614f+sin(l.x*.33f)*.32f)-.5f)*14.33f);
        float caustic2=g((tissue.y+.11f*tissue2.z)*26.f);
        float clear=1-.51f*smoothstep(.23f,.92f,-N.y);
        float dots=pow(saturate(tissue2.x*2+.27f),7.1f);
        float silk=.091f*striae+.079f*net+.091f*caustic2+.04f*fine;
        color=indigo*(.193f+.116f*striations.y+.142f*fine)+aqua*(.071f+.071f*tissue.x+silk);
        color+=cyan*(rim*.513f+.106f*caustic*rim+.14f*dots+.053f*caustic*pulsation);
        color+=quartz*(.31f*pow(rim,2.f)+.15f*rim*net)*pulsation;
        color*=clear*(.73f+.39f*pulsation);
    }else if(m==VESSEL){
        float u=saturate(.5f+.5f*cos(phase*1.117f+.271f*l.y+.5f*f.uv.y));
        color=mix(aqua,quartz,sq(u)*.71f)*(.174f+1.04f*pow(u,4.7f))*(.61f+.74f*fine);
    }else if(m==PORE){
        color=mix(cyan,quartz,pulsation)*(.127f+.82f*pulsation);
    }else if(m==PAPILLA){
        color=mix(aqua,cyan,pulsation)*(.173f+.293f*pulsation);
    }else if(m==PAD){
        color=aqua*(.117f+.214f*tissue.z+.14f*caustic)+cyan*.092f*pulsation;
    }
    float arrival=smoothstep(23.71f,26.57f,t);
    float below=smoothstep(24.6f,27.7f,t);
    float stroke=s.knock.w*w;
    amplitude*=arrival*falloff*(.73f+.28f*below);
    float luminous=fall(.34f,2.79f,-p.y);
    color+=cyan*((.16f+.033f*caustic)*luminous+.25f*stroke*fall(2.f,7.f,l.x));
    color*=1+w*(.084f+.77f*stroke);
    return float4(max(float3(0),color*amplitude),0);
}
float3 handLight(float2 p,float2 uv,constant Shot&s,texture2d<float> n,float3 gel,float3 spread,float3 mist,float3 halo,float facets){
    float t=s.time.x,ft=s.time.y;
    float3 blue=float3(.018f,.611f,1.648f);
    float3 frost=float3(.477f,1.165f,1.51f);
    float3 tissue=fBm(n,p*.53f,4);
    float dist=s.pulse.x;
    float3 c=mix(mist,gel,.09f+.84f*dist)+.294f*spread+.229f*mist+.177f*halo;
    c*=.642f+.169f*facets+.138f*tissue.y;
    float r=length(p-s.contact.xz);
    float water=smoothstep(26.57f,27.72f,t)*(.54f+.42f*loadIndex(s));
    float energy=0;
    for(int i=0;i<2;i++){
        float age=ft-float(OCEAN_CALL+(i?GAP_ONE:0));
        if(age>=0.f){
            float k=age*.741f;
            float d=r+.18f*tissue.x;
            float wave=exp(-.128f*age);
            float ripple=g((d-k)*2.81f)+.48f*g((d-k+.98f)*3.62f);
            c+=wave*(blue*(.38f*facets+.216f)*ripple+frost*.075f*g((d-k)*1.28f));
            energy+=exp(-age*.29f);
        }
    }
    c+=frost*energy*(.728f+.61f*facets)*g(r*.598f);
    c+=blue*energy*(.224f+.34f*facets)*g(r*.184f);
    c+=blue*(.11f+.193f*facets)*water*g(r*.49f)*sq(1-loadIndex(s));
    return c;
}
