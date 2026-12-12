// A gnomonic plate of the cloud deck, evaluated once and filtered over the lens footprint.
constant float3 jCenter=float3(-.375f,.084f,-1.f);
constant float jRadius=.302f;
float3 nJ(){return normalize(jCenter);}
float3 rJ(){return normalize(cross(nJ(),float3(0,1,0)));}
float3 uJ(){return cross(rJ(),nJ());}
float2 eddy(float2 p,float2 o,float2 r,float s){
    float2 d=(p-o)/r;
    return o+r*rot(d,s*exp(-dot(d,d)));
}
float3 ammonia(texture2d<float> n,float3 a){
    float2 p=float2(atan2(a.x,max(.0001f,a.z)),asin(clamp(a.y,-1.f,1.f)));
    float2 u=p;
    u.y+=.005f*sin(3.6f*u.x+22.f*u.y)+.005f*sin(9.f*u.x-7.f*u.y);
    float3 large=fBm(n,u*float2(5,13),6);
    u+=.023f*large.xy;
    float2 where=float2(.549f,-.24f);
    float2 eye=(u-where)/float2(.151f,.081f);
    float radius=length(eye);
    // Rotate broad zones around a standing anticyclone and its smaller satellites.
    u=eddy(u,where,float2(.23f,.117f),-4.22f);
    u=eddy(u,float2(.086f,.194f),float2(.113f,.056f),4.7f);
    u=eddy(u,float2(.764f,.29f),float2(.135f,.055f),-5.3f);
    u=eddy(u,float2(-.24f,-.201f),float2(.185f,.071f),-4.8f);
    u=eddy(u,float2(.059f,-.36f),float2(.087f,.045f),3.74f);
    u=eddy(u,float2(.991f,-.138f),float2(.115f,.066f),-3.6f);
    u=eddy(u,float2(-.392f,.51f),float2(.174f,.102f),3.9f);
    for(int j=0;j<3;j++){
        float d=7.6f*exp2(float(j));
        float2 x=u*float2(d*.75f,d*1.74f);
        float2 id=floor(x);
        float2 rr=tex(n,id+17*j).xy;
        float2 v=x-id-.5f;
        u+=(rot(v,(rr.x-.5f)*9.8f*exp(-dot(v,v)*12.f)*smoothstep(.2f,.8f,rr.y))-v)/float2(d*.75f,d*1.74f);
    }
    float3 flow=fBm(n,u*float2(11,27),7);
    float3 silk=fBm(n,u*float2(37,134)+flow.xy*3.26f+large.xy*2.7f,6,.668f);
    float lat=u.y+flow.x*.028f+silk.x*.0093f;
    float3 stripe=fBm(n,float2(lat*86.f,u.x*.34f+41.f+silk.y*.077f),7,.708f);
    float ag=abs(lat);
    float belts=smoothstep(.085f,.151f,ag)*fall(.249f,.313f,ag);
    belts+=.52f*g((ag-.409f)*29.f)+.46f*g((ag-.552f)*31.f)+.216f*g((ag-.682f)*36.f);
    float ochre=saturate(.04f+.68f*belts+.45f*stripe.x+.23f*flow.z+.42f*silk.x+.69f*smoothstep(.63f,1.52f,ag));
    float3 col=mix(float3(1.f,.898f,.736f),float3(.457f,.236f,.132f),ochre);
    col=mix(col,float3(.288f,.327f,.356f),saturate(.51f*g((lat+.032f)*39.f)+.84f*smoothstep(.72f,1.25f,ag)+.24f*stripe.y+.24f*silk.z));
    float grs=radius+.045f*silk.x+.037f*flow.z;
    col=mix(col,float3(1.f,.84f,.68f),.62f*g((grs-1.085f)*9.4f));
    col=mix(col,float3(.719f,.291f,.145f)*(.891f+.154f*sin(17*grs+3*flow.y)+.14f*silk.z),.94f*fall(.79f,1.03f,grs));
    float c=1+.27f*stripe.y+.19f*silk.z+.105f*flow.y;
    c+=.14f*fBm(n,p*float2(196,458)+silk.xy*2.54f,4,.72f).z;
    return col*c;
}
fragment float4 gasGiant(float4 pos [[position]],constant Shot&s[[buffer(1)]],texture2d<float> n[[texture(0)]]){
    float2 uv=(pos.xy/3072.f-.5f)*float2(2,-2);
    float3 view=normalize(nJ()+.42f*(uv.x*rJ()+uv.y*uJ()));
    float3 d=view*dot(view,nJ())-nJ();
    float r=length(d)/jRadius;
    if(r>1.13f)return float4(0);
    float3 radial=normalize(d);
    float3 nrm=normalize(d-view*(sqrt(saturate(1-r*r))*jRadius));
    float2 relative=rot(float2(dot(nrm,rJ()),dot(nrm,uJ())),-.183f);
    float3 surf=ammonia(n,normalize(float3(relative,-dot(nrm,nJ()))));
    float mu=dot(nrm,s.light.xyz),v=saturate(-dot(nrm,view));
    float sun=max(0.f,mu)*smoothstep(-.033f,.21f,mu);
    float phase=.59f*pow(sun,.82f)+.411f*sun/max(.06f,v+sun);
    float rim=pow(1-v,2.82f);
    float3 scatter=float3(.235f,.429f,.615f);
    float3 col=surf*phase*float3(.594f,.542f,.48f)*(.46f+.54f*pow(v,.45f));
    col+=float3(.0016f,.00235f,.0047f)*(.41f+.59f*surf);
    col+=scatter*(rim*.24f+.009f)*smoothstep(-.22f,.61f,mu);
    float edge=fall(.9995f,1.0005f,r);
    float side=saturate(dot(radial,s.light.xyz));
    float3 haze=(.21f*exp(-abs(r-1)*329.f)+.022f*exp(-abs(r-1)*81.f))*float3(.58f,.728f,1.f);
    return float4(col*edge+haze*(.05f+side),edge);
}
float3 planetField(float3 rd,texture2d<float> atlas,float lod){
    float2 uv=float2(dot(rd,rJ()),-dot(rd,uJ()))/(max(.001f,dot(rd,nJ()))*.84f)+.5f;
    if(any(abs(uv-.5f)>.5f)||dot(rd,nJ())<0)return 0;
    return atlas.sample(triLin,uv,level(lod)).xyz;
}
float3 sky(float3 rd,constant Shot&s,texture2d<float> atlas,texture2d<float> n){
    float px=2.f*s.eye.w/s.info.x;
    float3 col=float3(.00031f,.00057f,.00114f);
    if(rd.z<-.2f){
        float2 a=rd.xy/max(.1f,-rd.z);
        for(int i=0;i<2;i++){
            float2 b=a*(i?222:81);
            float4 j=tex(n,floor(b)+173*i+57);
            float2 r=fract(b)-.17f-.66f*j.xy;
            if(j.w>.979f){
                float size=.032f/sqrt(max(.04f,1.02f-j.z))*(i?1.f:.34f);
                float rad=sqrt(sq(size)+sq(px*(i?122:43)));
                float flux=exp(-dot(r,r)/sq(rad))*sq(size/rad);
                col+=mix(float3(.52f,.73f,1),float3(1,.871f,.71f),j.y)*flux*(i?.46f:1.32f);
            }
        }
    }
    float2 uv=float2(dot(rd,rJ()),-dot(rd,uJ()))/(max(.001f,dot(rd,nJ()))*.84f)+.5f;
    if(all(abs(uv-.5f)<.5f)&&dot(rd,nJ())>0){
        float4 j=atlas.sample(triLin,uv,level(max(0.f,log2(px*3340.f)-.36f)));
        col=col*(1-j.w)+j.rgb;
    }
    float sun=length(rd-s.light.xyz);
    return col+float3(1,.958f,.838f)*(.015f*g(sun/.19f)+1.6f*g(sun/.018f)+412.f*g(sun/.0018f));
}
