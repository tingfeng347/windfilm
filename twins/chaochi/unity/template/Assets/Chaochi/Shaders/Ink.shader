Shader "Hidden/Chaochi/Ink"
{
    Properties { _MainTex("Coverage",2D)="white" {} }
    SubShader
    {
        Cull Off ZWrite Off ZTest Always
        Blend SrcAlpha OneMinusSrcAlpha
        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"
            sampler2D _MainTex;
            struct V {float4 pos:SV_POSITION; float2 uv:TEXCOORD0; float4 ink:COLOR;};
            V vert(float4 p:POSITION, float2 uv:TEXCOORD0, float4 ink:COLOR)
            {
                V o;
                o.pos=UnityObjectToClipPos(p);
                o.uv=uv;
                o.ink=ink;
                return o;
            }
            float4 frag(V i):SV_Target
            {
                return float4(i.ink.rgb,i.ink.a*tex2D(_MainTex,i.uv).a);
            }
            ENDCG
        }
    }
}
