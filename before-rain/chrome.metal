constant float3 ice=float3(.143,.711,1.17),rayRed=float3(1.23,.042,.021),sodium=float3(1.51,.762,.25);
float3 metalSky(float3 r){
    float3 line=ice*(.64f*g(9*r.x+5)*smoothstep(-.25f,.18f,r.y)+1.41f*g(28*r.z-4));
    line+=rayRed*(1.14f*g(14*r.x-8)+.14f*g(r.z*4+1));
    line+=sodium*(1.31f*g(27*r.y-1)*g(r.x*2+1.62f)+.19f*g(10*r.x-1)*g(3*r.y-2));
    line+=float3(.56,.79,1)*(.081f+.31f*smoothstep(.52f,1.f,r.y)+3.1f*g(42*r.x+8)*g(9*r.y-6));
    return line;
}
float3 metalProp(Out v,float3 N,float3 V,int m,float tone,constant Shot&s,texture2d<float> noise){
    if(m==GUIDE)return float3(.19,.91,1.52)*tone;
    if(m==BEACON)return sodium*float3(4.92,2.9,1.69);
    float3 r=reflect(-V,N);
    float3 emit=metalSky(r);
    float f=powr(saturate(1-dot(N,V)),3.f);
    float3 c=emit*(.64f+.76f*f);
    if(m==AMBER)c=(c+.034f)*float3(1.31,.67,.25);
    if(m==CARBON||m==CABLE)c=c*.1f+float3(.002,.004,.008);
    if(m==ENAMEL)c=c*(.13f+.48f*f)+float3(.048,.006,.004);
    if(m==LACQUER)c=c*(.18f+.48f*f)+rayRed*.273f;
    return tone*c;
}
