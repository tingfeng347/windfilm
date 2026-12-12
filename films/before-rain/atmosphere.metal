float hardRain(float t){
    float u=saturate((t-6.13f)/1.32f);
    return min(t,6.13f)+1.32f*(u-u*u*u+.5f*u*u*u*u);
}
// Resolve short-lived capillary rings separately from standing ripples in the roadway.
float2 wake(float2 uv,float t){
    float2 p=fract(uv)-.5f;
    float seed=hash21(floor(uv)),u=fract(2.92f*t+.47f*seed*t+seed*27);
    p-=(float2(fract(seed*12.7),fract(seed*7.1))-.5f)*.42f;
    float r=length(p),x=r-.489f*u;
    return p/max(.0001f,r)*sin(88*x)*g(x*16)*(1-u);
}
float3 wetStreet(float3 p,float2 uv,float3 V,constant Shot &s,texture2d<float> mirror,texture2d<float> noise){
    float t=hardRain(s.time.x),d=length(p-s.eye.xyz);
    float wet=1-smoothstep(13.23f,17.1f,s.time.x);
    float2 a=p.xz;
    float2 grit=noise.sample(rpt,a*.158f).xy-.5f;
    float mortar=abs(fract(a.y*.687f)-.5f);
    float road=noise2(a*1.67f)+noise2(a*.42f)*.64f+.31f*grit.y;
    float puddle=wet*smoothstep(.4f,1.f,road);
    float2 w0=wake(a*3.77f,t)+wake(a*6.3f,t)*.61f;
    float2 w1=noise.sample(rpt,a*float2(.013f,.06f)+t*.012f).xy-.5f;
    float2 rip=.008f*w1+(.035f-.028f*puddle)*grit+.031f*w0*wet;
    float2 q=uv+rip*float2(.31f,.86f);
    float3 metal=mirror.sample(lin,q).xyz;
    float3 blur=.5f*metal+.25f*(mirror.sample(lin,q+float2(.0,.029)).rgb+mirror.sample(lin,q-float2(.0,.031)).rgb);
    float crossing=smoothstep(.043f,.031f,abs(abs(a.x)-2.8f))*step(.3f,fract(a.y*.36f));
    float3 paint=float3(.17,.24,.29)*crossing*(.5f+grit.x);
    float3 dark=float3(.001,.003,.006)*(.78f+grit.y);
    dark+=paint+.006f*(1+grit.x)*float3(.48,.66,.81);
    float3 c=mix(blur,metal,.34f+.63f*puddle)*(.13f+.47f*puddle+.34f*wet*powr(1-saturate(V.y),4.f));
    c+=dark;
    c*=.88f+grit.x*.25f+.45f*length(w0);
    c*=.42f+.58f*smoothstep(0.f,.004f,mortar);
    c*=1-.63f*g(length(p-(s.umbrella.xyz-s.light.xyz*.633f))*2);
    c+=.045f*wet*ice*powr(saturate(length(w0)),4.f);
    return c;
}
// March a short bank of moving fog, followed by high-altitude scud over the city.
float3 airLight(float3 c,float3 rd,float depth,constant Shot&s,texture2d<float> noise,float jitter){
    float t=s.time.x;
    if(t>21.18f){
        float u=t-24;
        float2 uv=rd.xz*3.26f+float2(.52f,.29f)*u;
        float a=F_wisps(noise,uv,5);
        float b=F_wisps(noise,uv*2.83f+a+float2(.34f,-1.45f)*u,6);
        float density=saturate(.54f+1.38f*a+b);
        float3 sky=F_blue*(.029f+.19f*sq(density)+.65f*g((t-22.448f)*11.f)*(.42f+.58f*density));
        if(depth>16.f)c=mix(c,sky,smoothstep(21.18f,22.13f,t)*smoothstep(16.f,60.f,depth));
        float cover=smoothstep(22.45f,23.84f,t+.68f*a+.26f*b);
        float3 f=F_blue*(.064f+.11f*sq(saturate(.38f+1.48f*b+a)));
        c=mix(c,f,max(cover,smoothstep(23.5f,23.975f,t)));
    }else if(t<17.f&&s.stage.x!=CLOSE&&depth>1.6f){
        float d=min(24.f,depth),h=.0f;float3 fog=0;
        for(int i=0;i<6;i++){
            float3 p=s.eye.xyz+rd*((i+jitter)*d/6.f);
            float k=noise.sample(rpt,(p.xz*.67f+p.y*float2(.66,1.6)-hardRain(t)*.23f)/512.f,level(0)).x;
            float y=max(0.f,p.y);
            float f=(.06f+sq(k))*g(y*1.1f)*(.68f+.32f*cos(p.z*1.43f));
            fog+=mix(ice,rayRed,smoothstep(-2.f,3.f,p.x))*f;
            h+=f;
        }
        c=c*exp(-h*d*.0039f)+fog*d*.00139f;
    }
    return c;
}
