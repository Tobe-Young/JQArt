Shader "Demigod/StrikeInk"
{
    SubShader
    {
        Tags { "Queue"="Transparent+30" "RenderType"="Transparent" "IgnoreProjector"="True" }
        Pass
        {
            Cull Off
            ZWrite Off
            Blend SrcAlpha OneMinusSrcAlpha
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"
            struct v2f { float4 pos : SV_POSITION; half4 color : COLOR; };
            v2f vert(float4 vertex : POSITION, half4 color : COLOR)
            {
                v2f o;
                o.pos = UnityObjectToClipPos(vertex);
                #ifndef UNITY_COLORSPACE_GAMMA
                    color.rgb = GammaToLinearSpace(color.rgb);
                #endif
                o.color = color;
                return o;
            }
            half4 frag(v2f i) : SV_Target { return i.color; }
            ENDCG
        }
    }
}
