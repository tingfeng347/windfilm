fragment float4 material(Out f[[stage_in]],constant Shot&s[[buffer(1)]],texture2d<float> n[[texture(0)]],
             texture2d<float> planet[[texture(1)]],depth2d<float> z[[texture(2)]],depth2d<float> farZ[[texture(3)]],texture2d<float> seaMap[[texture(6)]],
             constant float4* axes[[buffer(3)]],array<depth2d<float>,12> probes[[texture(7)]]){
    float3 p=f.pos,N=normalize(f.nrm),V=normalize(s.eye.xyz-p),L=s.light.xyz;
    float D=length(s.eye.xyz-p);
    int m=int(f.prop.x);
    float3 albedo=.81f*float3(1,.192f,.036f);
    if(m>=ICE_EDGE){
        if(m==SERAC&&p.y<.092f&&s.take.x>=ASCENT)discard_fragment();
        float scale=m==ICE_WALL?.43f:m==SERAC?1.51f:8.63f;
        if(dot(V,N)<0)N=-N;
        float3 a=vfBm(n,p*scale,4);
        float3 b=vfBm(n,p*scale*17+a*1.73f,4);
        N=normalize(N+.39f*a+.37f*b);
        float occ=m==ICE_WALL?1:occlusion(p,N,s,farZ,true);
        float rough=.29f+.14f*b.x;
        float glint=.079f*specular(N,V,L,rough);
        float lum=max(dot(N,L),0.f);
        float cloud=saturate(.61f+.35f*N.y+.37f*a.x+.24f*b.z);
        float3 ice=mix(float3(.027f,.124f,.231f),float3(.624f,.856f,1),cloud);
        float shad=occ*(.26f+.82f*lum)+.091f;
        float3 col=ice*shad*(.8f+a.z*.51f+b.x*.24f)+occ*glint;
        col+=float3(.037f,.119f,.241f)*(.62f+.29f*a.x)*(.9f-.6f*lum);
        col*=.52f+.48f*smoothstep(-.004f,.32f,p.y);
        if(m==ICE_WALL)col=mix(col,float3(.112f,.227f,.354f),.47f*smoothstep(155.f,1560.f,D));
        if(m==ICE_WALL)col*=float3(.25f,.373f,.512f);
        if(m==FLOE||m==SERAC)col*=.68f;
        if(s.take.x>=ASCENT){
            float visible=smoothstep(17.f,21.21f,s.time.x);
            float2 uv=f.clip.xy/s.info.xy;
            float mip=log2(s.info.x/1120.f);
            float3 water=seaMap.sample(triLin,uv,level(mip+1.42f)).xyz*.49f+
                         seaMap.sample(triLin,uv,level(mip+3.31f)).xyz*.57f+
                         seaMap.sample(triLin,uv,level(mip+5.18f)).xyz*.47f;
            col*=mix(.72f,.093f,visible);
            float clearing=clamp(.79f-.43f*min(p.y,1.f)+a.y*.31f,.3f,.93f);
            col+=water*clearing*(s.take.x==ASCENT?mix(.15f,.66f,smoothstep(19.f,22.6f,s.time.x)):.73f);
            if(s.take.x==ANSWER){
                float radius=length(p.xz-s.contact.xz);
                col+=float3(.063f,.319f,.81f)*s.knock.w*(.67f+.117f*a.x)*g(radius*.216f);
            }
        }
        return float4(col,1);
    }
    float sun=visAt(p,N,s,z,farZ);
    float ao=1.f;
    if(s.time.y<462.f){
        float found=0,total=0;
        float3 coord=(p-s.shadow.xyz+N*.0036f)/1.36f;
        for(int j=0;j<12;j++){
            float3 ray=axes[3*j].xyz;
            float nl=dot(N,ray);
            if(nl<.016f)continue;
            float2 uv=.5f+float2(.5f,-.5f)*float2(dot(coord,axes[3*j+1].xyz),dot(coord,axes[3*j+2].xyz));
            float depth=.5f-.198f*dot(coord,ray);
            float open=probes[j].sample_compare(shadeS,uv,depth-.00041f);
            float w=nl*(1.f-.45f*ray.y);
            found+=open*w;total+=w;
        }
        ao=mix(.19f+.81f*saturate(found/max(total,.01f)),1.f,smoothstep(16.f,32.f,D));
    }
    float tone=f.prop.y;
    float3 lp=f.local;
    float3 noise0=vfBm(n,lp*34.f,4);
    float3 micro=vol(n,lp*643.f),fine=vol(n,lp*2051.f);
    float close=fall(1.86f,5.3f,D);
    float distanceWear=smoothstep(.08f,.26f,noise0.y+.25f*micro.x);
    float rough=.47f,grain=.021f;
    float3 k=.052f,emission=0;
    if(m==SHELL){albedo=float3(.82f,.779f,.676f);rough=.304f;grain=.014f;}
    if(m==SHELL_EDGE){albedo=float3(.327f,.343f,.344f);rough=.36f;}
    if(m==CREAM){albedo=float3(.474f,.482f,.439f);rough=.368f;}
    if(m==SUIT||m==WEAVE||m==PIPING||m==THREAD||m==REFLECTOR||m==CARMINE||m==WEBBING){
        albedo=float3(.943f,.142f,.014f);
        rough=.697f;grain=.185f;
        if(m==WEAVE)albedo=float3(.13f,.119f,.109f);
        if(m==PIPING)albedo=float3(.481f,.093f,.018f);
        if(m==WEBBING)albedo=float3(.035f,.029f,.024f);
        if(m==REFLECTOR||m==THREAD){albedo=float3(.712f,.762f,.761f);rough=.486f;}
        if(m==CARMINE)albedo=float3(.452f,.016f,.0031f);
        float a=sin(lp.z*1524.f),b=sin(1314.f*(lp.y+lp.x));
        float weave=(.73f*a*b+.27f*b)*close;
        albedo*=.952f+.117f*weave+.189f*noise0.y+.133f*close*micro.x;
        grain*=.72f+.28f*weave;
    }
    if(m==RUBBER||m==CABLE||m==PANEL){albedo=float3(.012f,.016f,.021f);rough=m==CABLE?.339f:m==PANEL?.127f:.58f;}
    if(m==SEAL||m==PLASTIC||m==KNEEPAD||m==TREAD||m==CERAMIC){
        albedo=float3(.039f,.041f,.044f);rough=.337f;
        if(m==KNEEPAD){albedo=float3(.092f,.098f,.101f);rough=.42f;}
        if(m==TREAD)albedo*=.47f;
        if(m==CERAMIC)albedo=float3(.289f,.285f,.256f);
        grain=.049f;
    }
    if(m==ALLOY||m==METAL||m==BRASS||m==BRONZE){
        albedo=m==BRASS?float3(.44f,.234f,.053f):m==BRONZE?float3(.205f,.078f,.021f):float3(.29f,.322f,.357f);
        k=albedo*1.8f;rough=.214f;grain=.061f;
        if(m==METAL){rough=.343f;albedo*=.39f;k*=.55f;}
    }
    if(m==SIGNAL||m==LIGHT){
        emission=tone*(m==SIGNAL?float3(3.f,.176f,.011f):float3(1.41f,2.42f,3.08f));
        albedo=.14f;
    }
    if(m==VISOR||m==WINDOW){
        // A smoked gold coating over a dark pressure bubble. Keep the same
        // planet, terminator and sun vector as the wide view.
        float3 R=reflect(-V,N);
        float haze=1-saturate(dot(N,V));
        float2 dir=R.xz/max(.0001f,length(R.xz));
        float view=atan2(dir.x,dir.y);
        float3 horizon=fBm(n,float2(view*12,32.53f),6);
        float level=.029f+.081f*horizon.x;
        float3 field=planetField(R,planet,2.52f)*.42f;
        float3 ice=fBm(n,R.xz/max(.056f,-R.y)*4.82f,5);
        float3 reflected=float3(.61f,.82f,1)*(.233f+ice.x*.23f+ice.z*.074f);
        reflected+=float3(.16f,.316f,.529f)*g((R.y-level+.022f)*34);
        reflected*=.23f+.44f*fall(.013f,.04f,R.y);
        reflected+=float3(.04f,.481f,1.31f)*s.person.w*pow(saturate(dot(R,normalize(s.contact.xyz-p))),17.f);
        field=mix(field,reflected,fall(level-.005f,level+.003f,R.y));
        float rim=pow(haze,2.7f);
        float3 gold=mix(float3(.791f,.431f,.153f),float3(.341f,.421f,.478f),rim);
        float spec=g(length(R-L)*19.f)*4.f+g(length(R-L)*63.f)*13.f;
        float3 patina=vol(n,lp*1664.f);
        float3 c=float3(.005f,.0037f,.0034f)+field*gold*(.617f+1.057f*rim);
        c+=float3(.148f,.169f,.211f)*rim+.049f*sq(rim);
        c+=sun*(spec*float3(1,.831f,.53f)+float3(.24f,.151f,.065f)*g(length(R-L)*5.f));
        c+=float3(.014f,.028f,.041f)*g(69*abs(R.y-level-.004f));
        c+=.037f*smoothstep(.22f,.49f,patina.x+noise0.x*.54f);
        return float4(c,1);
    }
    float wear=.63f*distanceWear+.37f*smoothstep(.034f,.29f,micro.y+fine.x*.49f);
    float dirty=saturate(.12f+.48f*fall(0,.33f,p.y)+.27f*distanceWear);
    albedo*=tone*(1-.54f*dirty*wear);
    N=normalize(N+grain*(noise0*.54f+micro+fine*.54f*close));
    float nv=saturate(dot(N,V)),nl=max(0.f,dot(N,L));
    float3 bounce=mix(float3(.159f,.228f,.374f),float3(.056f,.11f,.181f),N.y*.5f+.5f);
    bounce+=.024f*float3(1,.54f,.21f)*saturate(-N.x-N.z);
    float spec=min(64.f,specular(N,V,L,rough+wear*.048f));
    float3 skyTint=float3(.431f,.68f,.96f);
    float3 reflectance=k+(1-k)*pow(1-saturate(dot(V,normalize(V+L))),5.f);
    float brim=pow(1-nv,3.f);
    float3 c=albedo*(bounce*ao+sun*nl*float3(1.46f,1.32f,1.207f));
    c+=sun*spec*reflectance*1.62f;
    c+=ao*skyTint*(brim*.119f+.243f*k)*saturate(.61f-.51f*N.y);
    c+=ao*float3(.74f,.236f,.043f)*(.21f*brim+.044f)*float(m==SUIT);
    float3 hot=s.contact.xyz+float3(.125f,.016f,0);
    float speck=length(p-hot);
    float glow=s.person.w*.211f+s.knock.y*.19f+s.lure.w*.53f;
    glow*=1-smoothstep(17,20,s.time.x);
    float3 blue=float3(.008f,.27f,1.13f);
    c+=blue*glow*(albedo+.217f)*saturate(dot(N,normalize(hot-p))+.22f)/(.17f+sq(speck)*4);
    if(s.time.x>=17.f){
        float reveal=smoothstep(17,20,s.time.x);
        c+=reveal*blue*(albedo+.047f)*(.246f+.326f*max(0.f,-N.y));
        c+=s.knock.w*float3(.138f,.509f,1.35f)*(.09f+.67f*albedo)*saturate(.39f+.61f*dot(N,normalize(hot-p)));
        if(m==SUIT)c+=float3(.97f,.113f,.004f)*reveal*.741f;
    }
    if(m==SUIT||m==WEAVE||m==SEAL||m==KNEEPAD||m==TREAD||m==CREAM||m==CERAMIC){
        // Abrasion along ridges and ice crystals packed into the lower fabric.
        float erosion=smoothstep(.24f,.61f,micro.x*.52f+fine.y*.56f+.59f*noise0.x);
        float caught=fall(.018f,.33f,p.y)*(.16f+.51f*saturate(N.y+.12f));
        float frost=saturate(erosion*(.116f+.99f*caught)+.136f*caught*wear);
        c=mix(c,(.18f*ao+nl*sun)*float3(.488f,.71f,.86f),frost);
    }
    c*=.51f+.49f*smoothstep(0,.042f,p.y);
    return float4(c+emission,1);
}
