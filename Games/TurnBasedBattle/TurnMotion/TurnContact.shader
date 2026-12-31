Shader "Jiuqi/Battle/TurnContact"
{
    Properties { _MainTex("Particle atlas", 2D) = "white" {} }
    SubShader
    {
        Tags { "Queue"="Transparent+48" "RenderType"="Transparent" "IgnoreProjector"="True" }
        Pass
        {
            Cull Off ZWrite Off Blend SrcAlpha One
            ColorMask RGB
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"
            sampler2D _MainTex;
            struct Attr { float4 pos:POSITION; half4 color:COLOR; float2 uv:TEXCOORD0; };
            struct Interp { float4 pos:SV_POSITION; half4 color:COLOR; float2 uv:TEXCOORD0; };
            Interp vert(Attr v) {
                Interp o;
                o.pos=UnityObjectToClipPos(v.pos);
                o.color=v.color;
                o.uv=v.uv;
                return o;
            }
            half4 frag(Interp i):SV_Target {
                return half4(i.color.rgb, i.color.a * tex2D(_MainTex,i.uv).a);
            }
            ENDCG
        }
    }
}
