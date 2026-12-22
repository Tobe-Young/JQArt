Shader "Yunqi/TreetopSky"
{
    Properties
    {
        _Tex ("Forest", Cube) = "" {}
        _Tint ("Forest tint", Color) = (1,1,1,1)
        _Exposure ("Forest exposure", Float) = 1.5
        _Clouds ("Cloud sea", Cube) = "" {}
        _From ("Tree line", Float) = 168
        _To ("Clear sky", Float) = 196
    }
    SubShader
    {
        Tags { "Queue"="Background" "RenderType"="Background" "PreviewType"="Skybox" }
        Cull Off ZWrite Off
        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "TreetopColor.hlsl"
            struct v2f { float4 pos:SV_POSITION; float3 dir:TEXCOORD0; };
            v2f vert(float4 v:POSITION)
            {
                v2f o;
                o.pos = UnityObjectToClipPos(v);
                o.dir = v.xyz;
                return o;
            }
            half4 frag(v2f i):SV_Target
            {
                return half4(TreetopColor(normalize(i.dir)),1);
            }
            ENDCG
        }
    }
}