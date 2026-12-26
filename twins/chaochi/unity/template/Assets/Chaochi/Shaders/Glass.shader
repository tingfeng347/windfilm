Shader "Hidden/Chaochi/Glass"
{
    Properties { _MainTex("Scene", 2D)="white" {} }
    SubShader
    {
        Cull Off ZWrite Off ZTest Always
        Pass
        {
            CGPROGRAM
            #pragma vertex vert_img
            #pragma fragment frag
            #pragma target 3.5
            #include "UnityCG.cginc"
            sampler2D _MainTex, _Soft;
            float4 _Viewport;
            float4 _Dock,_Site,_Archive,_Options,_Panel,_Pill,_Selected;
            float _Opacity, _Overview;
            float4 _Pins[7];
            float roundRect(float2 px,float4 bounds,float radius) {
                float2 d=abs(px-bounds.xy)-bounds.zw+radius;
                return min(max(d.x,d.y),0.)+length(max(d,0.))-radius;
            }
            float3 glass(float3 original,float2 px,float4 box,float r,float density,float frost) {
                float2 d=px-box.xy;
                float2 edge=max(0.,abs(d)-(box.zw-r));
                float l=length(edge);
                float sd=roundRect(px,box,r);
                if (sd>7.) return original;
                float2 normal=edge*sign(d)/max(.001,l);
                float3 shadow=original*(1.-.18*(1.-smoothstep(-.7,7.,sd))*(.6+.4*normal.y));
                if(sd>.8) return shadow;
                float rim=pow(saturate(1.+sd/12.),2.);
                float2 q=px-normal*(.7+rim*6.9)-d*.021;
                float2 tap=float2(q.x/_Viewport.x,1.-q.y/_Viewport.y);
                float2 b=float2(3.6,3.6)/_Viewport.xy;
                float3 blur=tex2Dlod(_Soft,float4(tap,0.,0.)).rgb*.4;
                blur+=(tex2Dlod(_Soft,float4(tap+b,0.,0.)).rgb+tex2Dlod(_Soft,float4(tap-b,0.,0.)).rgb+
                       tex2Dlod(_Soft,float4(tap+float2(b.x,-b.y),0.,0.)).rgb+tex2Dlod(_Soft,float4(tap+float2(-b.x,b.y),0.,0.)).rgb)*.15;
                float3 scene=tex2Dlod(_MainTex,float4(tap,0,0)).rgb;
                float3 back=lerp(scene,blur,saturate(frost-rim*.26));
                float Y=dot(back,float3(.21,.72,.07));
                float3 tint=float3(.026,.101,.131);
                float3 color=lerp(lerp(Y.xxx,back,1.13),tint,saturate(_Opacity*density+max(0.,Y-.36)*.66));
                float glint=.54+.46*dot(normal,normalize(float2(-.61,-.9)));
                float stroke=1.-smoothstep(.16,1.31,abs(sd+.73));
                color+=float3(.89,.979,1.)*(.027+(.011+.075*glint)*rim+stroke*(.23+.41*glint));
                return lerp(shadow,color,1.-smoothstep(-.45,.6,sd));
            }
            float3 lens(float3 col,float2 p,float4 b,float r,float strength) {
                float sd=roundRect(p,b,r);
                if(sd>1.) return col;
                float y=saturate((p.y-b.y)/b.w*.5+.5);
                float edge=1.-smoothstep(.18,1.2,abs(sd+.83));
                float t=strength*(.17+.08*(1.-y)+.21*edge+.09*pow(saturate(1.+sd/7.),2.));
                return lerp(col,float3(.924,.989,1.),t*(1.-smoothstep(-.5,.5,sd)));
            }
            float4 frag(v2f_img i):SV_Target {
                float2 px=float2(i.uv.x,1.-i.uv.y)*_Viewport.xy;
                float3 c=tex2D(_MainTex,i.uv).rgb;
                if(_Overview>.5) {
                    [loop] for(int k=0;k<7;k++) c=glass(c,px,_Pins[k],_Pins[k].w,1.2,.98);
                }
                c=glass(c,px,_Dock,_Dock.w,1.,.89);
                c=glass(c,px,_Site,_Site.w,1.,.89);
                c=glass(c,px,_Archive,_Archive.w,1.,.89);
                c=glass(c,px,_Options,_Options.w,1.,.89);
                c=lens(c,px,_Pill,_Pill.w,1.);
                if(_Panel.z>0.) {
                    c=glass(c,px,_Panel,24.,1.42,.99);
                    if(_Selected.z>0.) c=lens(c,px,_Selected,_Selected.w,.86);
                }
                return float4(c,1);
            }
            ENDCG
        }
    }
}
