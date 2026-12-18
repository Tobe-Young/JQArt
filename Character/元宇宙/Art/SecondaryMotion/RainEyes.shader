Shader "Jiuqi/Explorer/Eyelids"
{
    Properties
    {
        _Closed ("Blink", Range(0,1)) = 0
    }

    SubShader
    {
        Tags { "RenderPipeline" = "UniversalPipeline" "RenderType" = "Opaque" }
        Pass
        {
            Cull Off
            ZWrite On
            HLSLPROGRAM
            #pragma vertex Vert
            #pragma fragment Frag
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

            CBUFFER_START(UnityPerMaterial)
                float _Closed;
            CBUFFER_END

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                half3 color : COLOR;
            };

            Varyings Vert(float3 positionOS : POSITION, float3 closeOffset : TEXCOORD0, half4 tint : COLOR)
            {
                Varyings output;
                output.positionCS = TransformObjectToHClip(positionOS + closeOffset * _Closed);
                output.color = lerp(tint.rgb, half3(.011h, .005h, .004h), _Closed * _Closed);
                return output;
            }

            half4 Frag(Varyings input) : SV_Target
            {
                return half4(input.color, 1);
            }
            ENDHLSL
        }
    }
}
