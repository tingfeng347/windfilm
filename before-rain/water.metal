// Stopped meteorological time. Integral of a smooth decrease in fall speed.
float rainClock(float t){
    float u=saturate((t-6.13f)/1.32f);
    return min(6.13f,t)+1.32f*(u-u*u*u+.5f*u*u*u*u);
}
fragment float4 copyBase(float4 f[[position]],texture2d<float> src[[texture(0)]]){return src.read(uint2(f.xy));}
float3 dropOptics(float2 xy,float2 tc,float scale,texture2d<float> src){
    float rr=dot(xy,xy),z=sqrt(saturate(1-rr));
    float3 n=float3(xy,z);
    float3 ref=reflect(float3(0,0,-1),n);
    float3 h=metalSky(ref);
    float2 bend=xy*float2(-.5625f,1.f)*scale*(1.f+.56f*rr);
    float3 body=src.sample(lin,tc+bend).rgb*float3(.7,.91,1.1);
    body.r=src.sample(lin,tc+bend*1.015f).r*.74f;
    float film=powr(1-z,2.f);
    float3 m=mix(body*.78f,h,.069f+.84f*film);
    m+=g((rr-.871f)*17)*(.29f+.71f*abs(xy.x))*mix(ice,rayRed,smoothstep(-.16f,.23f,xy.x))*.6f;
    m+=ice*(1.72f*g((xy.y-.69f+.34f*sq(xy.x))*23)*g((xy.x+.29f)*3.9f)
        +2.49f*g((xy.x+.521f)*14)*g((xy.y-.43f)*7.4f));
    m+=sodium*4.65f*g((xy.y-.57f)*24)*g((xy.x+.39f)*17);
    m+=rayRed*2.65f*g((xy.x-.72f)*26)*g((xy.y+.26f)*4.7f);
    m+=float3(.53,.89,1.33)*(.38f+film)*g((xy.y+.713f-.58f*sq(xy.x))*17)*g(xy.x*2.3f);
    return m;
}
// Beading and radially travelling shock fronts on the tensioned plastic.
float4 ripples(float2 uv,float t){
    float2 cell=floor(uv),p=fract(uv)-.5f;
    float h=hash21(cell);
    float k=fract(h*97.37f+t*(.88f+1.37f*h));
    p-=.31f*(float2(fract(h*253.f),fract(h*13.71f))-.5f);
    float r=length(p),d=(r-.41f*k);
    float wave=g(d*39.f)*sq(1-k);
    float amp=.022f+.086f*h*h;
    float bead=1-smoothstep(.71f,1.f,r/amp);
    return float4(p/max(.0001f,r)*(bead*r/amp+wave*.29f),wave,bead);
}
fragment float4 clearCoat(Out v[[stage_in]],constant Shot&s[[buffer(1)]],texture2d<float> src[[texture(0)]],texture2d<float> noise[[texture(1)]],texture2d<float> mirror[[texture(2)]]){
    float3 N=normalize(v.nrm),V=normalize(s.eye.xyz-v.pos);
    float2 tc=v.clip.xy/s.info.xy;
    if(v.prop.x==DRIP){
        float2 q=float2(dot(N,s.right.xyz),dot(N,s.up.xyz));
        float3 c=dropOptics(q,float2(.5,.465),.378f,mirror);
        c+=sodium*(.32f*g((q.y-.89f)*5.f)+.52f*g((q.y+.57f-.38f*sq(q.x))*19.f)*g((q.x-.25f)*4.5f));
        return float4(c,1);
    }
    if(dot(N,V)<0)N=-N;
    float t=rainClock(s.time.x),wet=1-smoothstep(13.8f,17.6f,s.time.x);
    float2 p=v.local.xz;
    float2 fine=noise.sample(rpt,p*.46f).xy-.5f;
    float4 ripple=ripples(p*20.1f,t)+ripples(p*43.9f+16.19f,t*.87f)*.67f;
    float2 dir=normalize(p+1e-7f);
    float2 flow=dir*float2(-1,1)*.002f*sin(71*length(p)-t*3);
    float wrinkle=.038f*sin(18.85f*v.uv.x)*smoothstep(.42f,1.f,v.uv.y);
    float2 dv=wet*(.56f*ripple.xy+fine*.014f)+flow+wrinkle*float2(-dir.y,dir.x);
    N=normalize(N+s.lx.xyz*dv.x+s.ly.xyz*dv.y);
    float3 r=reflect(-V,N);
    float f=.075f+.69f*powr(1-saturate(abs(dot(N,V))),3.f);
    float2 shift=float2(dot(N,s.right.xyz),-dot(N,s.up.xyz));
    float2 u=tc+shift*float2(.004f,.0071f)+.028f*dv;
    float3 b=src.sample(lin,u).xyz;
    float2 jitter=rot(float2(1,0),tau*hash21(v.clip.xy+9*s.time.z));
    for(int j=0;j<7;j++){
        float2 tap=jitter*sqrt((j+.5f)/7.f)*float2(.0034,.006f)*(s.stage.x==CLOSE?4.f:1.f);
        b+=src.sample(lin,u+tap).rgb;
        jitter=rot(jitter,2.39996323f);
    }
    b*=.125f;
    float3 a=metalSky(r);
    float3 c=mix(b*float3(.71f,.85f,.89f),a,f);
    c+=float3(.005f,.015f,.027f)+wet*(.36f*ripple.z+.59f*ripple.w)*(.072f*ice+.57f*a);
    c+=ice*(.026f+.12f*g((v.uv.y-.942f)*22.f))*(.45f+.55f*cos(v.uv.x*tau));
    c+=sodium*g((v.uv.y-1)*23)*g(min(v.uv.x,1-v.uv.x)*31)*.61f;
    return float4(c,1);
}
struct Rain {float4 clip[[position]];float2 uv;float4 k[[flat]];float2 tc[[flat]];};
float4 random4(uint i){
    uint4 v=uint4(i,i+16345,i+67976,i+463628);
    v=(v^(v>>16))*2246822519u;
    v=(v^(v>>13))*3266489917u;
    return float4(v^(v>>16))*2.3283064365e-10f;
}
vertex Rain precip(uint id[[vertex_id]],uint i[[instance_id]],constant Shot&s[[buffer(1)]]){
    float4 h=random4(i),j=random4(i+466553);
    float t=s.time.x,clock=rainClock(t),damp=1-smoothstep(6.13f,7.45f,t);
    float4 v=random4(i+91426);
    float a=max(0.f,t-13.2f);
    float rise=.163f*a*a+.017f*a*a*a+s.field.w*(.67f+.74f*j.y);
    float rad=.00081f+.00266f*sq(h.w);
    float3 P;
    float stretch=0,alpha=1,shade=.26f+1.41f*j.w;
    float3 velocity=float3(0,1,0);
    bool sphere=false;
    if(i<54000){
        // Fixed world cells are recycled only above the field of view.
        float speed=6.8f+3.89f*h.w;
        float span=i<25000?9.f:25.f;
        float3 ctr=float3(0,0,-3);
        float fly=smoothstep(16.62f,17.48f,t);
        ctr=mix(ctr,float3(s.umbrella.x,s.umbrella.y-4,s.umbrella.z),fly);
        float drift=clock*.121f;
        P.xz=ctr.xz+(fract(h.xz+float2(.32f,-.72f)*drift/span)-.5f)*span;
        float y=fract(h.y+(rise-speed*clock)/9.f)*9.f;
        P.y=ctr.y+y;
        P.xz+=float2(-.046f,.137f)*y;
        P.y+=(1-fly)*.36f*rise;
        float3 diff=P-s.umbrella.xyz;
        float A=dot(diff,s.light.xyz);
        float r2=dot(diff,diff)-A*A;
        if(r2<.395f&&A<-.795f*r2&&A>-.95f&&t<15.5f)alpha=0;
        float dist=length(P-s.eye.xyz);
        if(s.stage.x==CLOSE)alpha*=smoothstep(.75f,1.35f,dist);
        else alpha*=smoothstep(.27f,.63f,dist);
        alpha*=mix(1.f,smoothstep(.1f,.9f,y)*(1-smoothstep(8.f,8.8f,y)),fly);
        alpha*=1-smoothstep(6.f,14.f,dist);
        stretch=.071f*damp+min(.15f,.005f*rise);
        velocity=float3(-.046f,1,.137f);
        rad*=1.03f+.56f*(1-damp);
        if(fly>0){
            if(i%5!=0)alpha*=1-fly;
            stretch*=1-.38f*fly;
            rad*=1-.12f*fly;
            alpha*=(1-.12f*fly)*(1-smoothstep(21.75f,23.73f,t));
        }
    }else if(s.stage.x==CLOSE){
        if(i>=54251)alpha=0;
        float r=fract(h.y-clock*1.18f);
        P=s.origin.xyz+float3((h.x-.5f)*.74f,-.28f+r*.45f,j.z*.72f+.046f);
        P.x-=r*.056f;
        rad=.0009f+.00285f*h.w*h.w;
        stretch=damp*.007f;
    }else if(i<58400){
        // Crown splashes and ballistic arcs leaving the film.
        bool roof=i<55700;
        float ph=fract(h.x+clock*(2.51f+j.x*3.48f));
        float ang=h.z*tau;
        float2 offset=float2(sin(ang),cos(ang));
        if(roof){
            float r=.62f*sqrt(h.y);
            P=s.umbrella.xyz+(s.lx.xyz*offset.x+s.ly.xyz*offset.y)*r-s.light.xyz*(.79f*r*r);
            P+=float3(v.x-.5,0,v.z-.5)*(.166f*ph);
            P.y+=ph*(1-ph)*(.093f+j.y*.36f);
        }else{
            P=float3((h.y-.5f)*7.f,ph*(1-ph)*(.044f+j.y*.26f),(h.z-.5f)*7.f+s.umbrella.z);
        }
        P.y+=rise;
        stretch=.004f*abs(1-2*ph)*damp;
        alpha=(1-smoothstep(.65f,1.f,ph))*(1-smoothstep(13.28f,15.2f,t));
        rad*=.78f;
    }else{
        // Puddles first gather into beads; liquid stretches vertically before release.
        float r=.69f+powr(h.x,1.31f)*5.2f,theta=tau*h.z;
        float k=max(0.f,t-13.17f-h.y*2.78f);
        P=float3(sin(theta)*r,0,cos(theta)*r);
        rad=.005f+.078f*powr(v.x,4.f);
        P.y=-rad+(.137f+.147f*j.w)*k*k+.028f*k*k*k;
        P.xz+=.077f*float2(sin(j.y*13+k),cos(j.z*45+k))*k;
        P.y+=s.field.w*(.76f+.69f*v.y)*smoothstep(0.f,.9f,k);
        stretch=rad*.49f*g((P.y-rad)/(.52f*rad));
        alpha=smoothstep(0.f,.46f,k)*smoothstep(.37f,.71f,length(P-s.eye.xyz));
        sphere=true;alpha*=1-smoothstep(17.03f,18.91f,t);
    }
    float4 pos=projectPos(P-s.eye.xyz,s);
    if(!sphere&&pos.w<(s.stage.x==CLOSE?.195f:.59f))alpha=0;
    float2 tc=.5f+pos.xy/pos.w*float2(.5,-.5);
    float2 corner=float2((id&1)?1:-1,(id&2)?1:-1);
    float2 along=float2(dot(s.right.xyz,velocity),dot(s.up.xyz,velocity));
    float size=length(along);along/=max(1e-5f,size);
    float2 side=float2(along.y,-along.x);
    float len=rad+stretch*size;
    pos.xy+=(side*corner.x*rad+along*corner.y*len)/(s.eye.w*float2(1,s.right.w));
    if(alpha<.001f||pos.w<.069f||P.y<-.01f)pos=float4(2,2,0,1);
    return {pos,corner,float4(alpha,sphere?-rad:rad,len/rad,shade),tc};
}
fragment float4 rainPixel(Rain v[[stage_in]],constant Shot&s[[buffer(1)]],texture2d<float> src[[texture(0)]]){
    float2 q=v.uv;
    float3 bg=src.read(uint2(v.clip.xy)).rgb;
    if(s.stage.x==CLOSE&&v.k.z>2.2f)bg=mix(bg,float3(.043f,.122f,.148f),.5f);
    if(v.k.y<0){
        if(dot(q,q)>1)discard_fragment();
        float k=sin(34*v.tc.y+v.tc.x*47.f);
        float3 c=dropOptics(rot(q,k*.33f),v.tc,.168f,src)*(.91f+.18f*k);
        return float4(mix(bg,c,v.k.x),1);
    }
    float l=v.k.z;
    float2 ball=q;ball.y=sign(q.y)*max(0.f,1-l*(1-abs(q.y)));
    if(dot(ball,ball)>1)discard_fragment();
    float glow=v.k.w;
    float3 rgb=mix(float3(.52,.89,1.3),float3(1.6,.12,.081),smoothstep(1.14f,1.6f,glow)*.93f);
    float3 c=bg;
    if(l<1.81f){
        c=dropOptics(q,v.tc,.043f,src);
        c+=rgb*(.2f+.87f*powr(glow*.6f,6.f))*(.13f+.75f*g((q.y-.38f)*4));
    }else{
        float beam=.61f*powr(1-abs(q.x),.66f)*(.59f+.41f*g(q.y*2));
        c=bg*.91f+rgb*beam*glow*.53f;
    }
    return float4(mix(bg,c,v.k.x),1);
}
