Shader "Chaochi/Harbour"
{
    Properties
    {
        _MainTex("Station sign or observation atlas", 2D)="white" {}
        _Surface("Surface ID", Float)=0
        _Roughness("Roughness", Range(0,1))=.5
        _Metal("Metal", Range(0,1))=0
    }
    SubShader
    {
        Tags { "RenderType"="Opaque" "Queue"="Geometry" }
        Cull Off
        Pass
        {
            Tags { "LightMode"="ForwardBase" }
            CGPROGRAM
            #pragma target 3.5
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile_fwdbase nolightmap nodynlightmap nodirlightmap novertexlight
            #include "HarbourCommon.cginc"
            #include "Lighting.cginc"
            #include "AutoLight.cginc"

            sampler2D _MainTex, _ChaochiMirror;
            float4 _MainTex_ST;
            float _Surface, _Roughness, _Metal, _ChaochiMirrorOn;
            struct Input { float4 vertex:POSITION; float3 normal:NORMAL; float4 color:COLOR; float2 uv:TEXCOORD0; };
            struct Output {
                float4 pos:SV_POSITION; float3 world:TEXCOORD0; float3 normal:TEXCOORD1; float3 paint:TEXCOORD2;
                float2 uv:TEXCOORD3; float4 screen:TEXCOORD4; SHADOW_COORDS(5)
            };
            Output vert(Input v) {
                Output o;
                o.pos=UnityObjectToClipPos(v.vertex);
                o.world=mul(unity_ObjectToWorld,v.vertex).xyz;
                o.normal=UnityObjectToWorldNormal(v.normal);
                o.paint=LinearToGammaSpace(v.color.rgb);
                o.uv=TRANSFORM_TEX(v.uv,_MainTex);
                o.screen=ComputeScreenPos(o.pos);
                TRANSFER_SHADOW(o);
                return o;
            }
            float3 sea(float3 p,float3 eye,float dist,float2 uv,float shade,float3 sun) {
                // Surface optics only. Never move the Y coordinate of a tide measurement.
                float high=smoothstep(180.,12000.,_WorldSpaceCameraPos.y);
                float2 g=p.xz*.00064;
                float3 water=lerp(float3(.113,.284,.315),float3(.202,.459,.517),chField(g)*1.2);
                float3 result=water;
                if(high>.99){
                    float2 area=chTurn(p.xz)*.023;
                    float light=.12*(chField(area)-.5)+.05*(chNoise(area.yx*3.)-.5);
                    result=water+float3(.035,.105,.153)+light;
                } else {
                float t=_Time.y;
                float2 swell=chTurn(p.xz)*float2(1.13,2.7);
                float a=chField(swell+float2(t*.179,t*.44));
                float b=chField(swell.yx*1.64+float2(-t*.25,t*.34));
                float2 r=float2(a-.5,b-.5)*(1.-.84*smoothstep(16.,84.,dist));
                float3 n=normalize(float3(r.x*.33,1.,r.y*.33));
                float facing=saturate(dot(n,eye));
                float fresnel=.13+.83*pow(1.-facing,3.5);
                float3 bounce=reflect(-eye,n);
                float3 reflection=lerp(chHaze(bounce),float3(.27,.57,.827),saturate(bounce.y*1.5));
                if (_ChaochiMirrorOn>.5 && dist<140.) {
                    float2 edge=min(uv,1.-uv);
                    float2 offset=r*min(float2(.06,.078),edge*.95)*saturate(dist*.24);
                    float3 reflected=tex2Dlod(_ChaochiMirror,float4(uv+offset,0,0)).rgb;
                    #ifndef UNITY_COLORSPACE_GAMMA
                    reflected=LinearToGammaSpace(reflected);
                    #endif
                    reflection=lerp(reflection,reflected,1.-smoothstep(70.,139.,dist));
                }
                float3 body=water*(.73+.22*a+.22*b)*(.57+.43*shade);
                float glint=pow(saturate(dot(bounce,sun)),320.);
                result=lerp(body,reflection,fresnel)+float3(1.,.86,.65)*glint*1.35*shade;
                }
                return result;
            }
            float4 frag(Output i):SV_Target {
                float3 p=i.world, n=normalize(i.normal);
                float3 delta=_WorldSpaceCameraPos-p;
                float dist=max(.001,length(delta));
                float3 eye=delta/dist;
                float3 sun=normalize(_WorldSpaceLightPos0.xyz+float3(0,.00001,0));
                float facing=saturate(abs(dot(n,eye)));
                float shade=SHADOW_ATTENUATION(i);
                float ndl=saturate(dot(n,sun))*shade;
                float3 base=i.paint;
                int m=(int)_Surface;
                float3 c=base;
                if (m==15) {
                    c=sea(p,eye,dist,i.screen.xy/i.screen.w,shade,sun);
                } else {
                    float2 plane=abs(n.y)>.68?p.xz:(abs(n.x)>.68?p.zy:p.xy);
                    float detail=1.-smoothstep(8.,43.,dist);
                    float damp=chNoise(plane*17.+p.yz*5.);
                    if (m==11 || m==16) {
                        base=tex2D(_MainTex,i.uv).rgb;
                        #ifndef UNITY_COLORSPACE_GAMMA
                        base=LinearToGammaSpace(base);
                        #endif
                    } else if (m==2) {
                        float grain=chField((abs(n.z)>.68?plane:plane.yx)*float2(6.,204.)+damp*.41);
                        base*=lerp(.984,.61+grain*.74+.11*damp,detail);
                    } else if (m==12) {
                        float leaves=chField(p.xz*.013);
                        float trees=chField(p.xz*.141);
                        base*=float3(.94,1.02,.89)*(.68+.52*leaves+.19*trees);
                        base=lerp(base,float3(.502,.468,.358),.72*smoothstep(.24,.59,1.-n.y+(trees-.5)*.45));
                        base=lerp(float3(.704,.636,.514)*(.85+.29*trees),base,smoothstep(.53,6.83+trees*2.,p.y));
                    } else if (m==13) {
                        float2 floorUV=float2(dot(p.xz,float2(n.z,-n.x)),p.y)/float2(2.55,3.2);
                        float2 pane=frac(floorUV);
                        float window=step(.21,pane.y)*step(pane.y,.79)*step(abs(pane.x-.5),.24);
                        base=lerp(base,float3(.294,.452,.511)*(.74+.63*chHash(floor(floorUV))),
                             (1.-abs(n.y))*lerp(window,.18,smoothstep(880.,2110.,dist)));
                    } else if (m==1||m==3||m==4||m==5||m==9) {
                        base*=1.+detail*(.19*(damp-.5)+.14*(chNoise(plane*96.)-.5));
                    }
                    float3 ambient=lerp(float3(.388,.455,.525),float3(.727,.801,.843),.5+.5*n.y);
                    float3 rgbLight=ambient+float3(.612,.524,.421)*ndl;
                    float spec=pow(saturate(dot(n,normalize(eye+sun))),lerp(115.,11.,_Roughness));
                    c=base*rgbLight+(.033+.41*_Metal)*spec*shade;
                    if(m==6)c=lerp(c,float3(.495,.697,.792),.37+.43*pow(1.-facing,2.));
                    if(m==7)c*=.89+.22*damp;
                    if(m==10)c+=.25*base;
                    if(m==11 || m==14)c=lerp(c,base,.64);
                    if(m==16 || m==17)c=base;
                }
                float high=smoothstep(5000.,17500.,_WorldSpaceCameraPos.y);
                float fog=lerp(1.-exp2(-max(0.,dist-41.)/4270.),.066+.90*smoothstep(52000.,116000.,dist),high);
                float3 air=lerp(float3(.361,.589,.739),chHaze(-eye),smoothstep(.18,.97,fog));
                return float4(chColor(lerp(c,air,saturate(fog))),1);
            }
            ENDCG
        }
        UsePass "Legacy Shaders/VertexLit/SHADOWCASTER"
    }
    Fallback Off
}
