// A second exposure for the optional, spoiler-free key art. In scene-linear
// light this also lets very fine silver hairs blend cleanly against the horizon.
fragment float4 printBackdrop(float4 pix [[position]],constant Shot &s [[buffer(1)]],texture2d<float> city [[texture(0)]]){
    float2 uv=pix.xy/s.info.xy;
    float2 axes=float2(1,1/s.right.w);
    float radius=.00029f+.00157f*g((uv.x-.3f)*4.f)+.00122f*smoothstep(.4f,.83f,uv.y);
    float2 q=uv+radius*axes*rot(float2(sqrt((s.time.z+.5f)/s.time.w),0),2.39996323f*s.time.z);
    float3 color=city.sample(lin,q).rgb;
    float left=smoothstep(.02f,.727f,uv.x);
    float below=smoothstep(.431f,.987f,uv.y);
    float dusk=(1-left)*.52f+below*.7f;
    return float4(color*mix(1.f,.119f,saturate(dusk))+float3(.0024,.0058,.016)*dusk,1);
}
