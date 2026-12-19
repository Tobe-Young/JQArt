Shader "Jiuqi/Explorer/Eyelids"
{
    Properties
    {
        _Closed ("Blink", Range(0,1)) = 0
        _Look ("Gaze and brow tilt", Vector) = (0,0,0,0)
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
                float4 _Look;
            CBUFFER_END

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                half3 uv : TEXCOORD0;
                half3 color : COLOR;
            };

            Varyings Vert(float3 positionOS : POSITION, float3 data : TEXCOORD0, half4 tint : COLOR)
            {
                Varyings output;
                // Original non-rigged eye meshes carry a closing offset in UV0.
                bool oldMesh = abs(data.z) < .5;
                output.positionCS = TransformObjectToHClip(positionOS + (oldMesh ? data * _Closed : 0));
                output.color = lerp(tint.rgb, half3(.011h, .005h, .004h), _Closed * _Closed);
                output.uv = data;
                return output;
            }

            half4 Frag(Varyings input) : SV_Target
            {
                half side = input.uv.z;
                if (abs(side) < .5h) return half4(input.color, 1);
                half u = input.uv.x;
                half v = input.uv.y;
                if (abs(side) > 1.5h)
                {
                    half soft = saturate(.48h * abs(v * 2 - 1) + .38h * u * u);
                    return half4(lerp(half3(.024h,.012h,.011h),half3(.17h,.087h,.061h),soft), 1);
                }

                // Each iris is drawn at a constant radius underneath the moving eyelids.
                half shape = saturate(1 - u * u);
                half high = 1 - .76h * _Closed + .13h * _Look.z * u * (1 - _Closed);
                half low = .115h * _Closed;
                clip(min(high-v,v-low));
                half2 p = half2((u + .075h) * side * 2.23h, (v-.59h) * shape * 1.85h);
                p -= half2(_Look.x * .52h, _Look.y * .49h);
                half r = length(p);
                half3 eye = lerp(half3(.76h,.658h,.62h),half3(.185h,.108h,.096h),
                    saturate(.89h * u * u + .69h * v * v));
                half3 iris = lerp(half3(.008h,.021h,.031h), half3(.052h,.35h,.36h), saturate(-p.y + .16h));
                iris = lerp(iris, half3(.003h,.005h,.008h),
                    max(smoothstep(.73h,1.h,r),1 - smoothstep(.45h,.52h,r)));
                eye = lerp(iris, eye, smoothstep(.99h,1.04h,r));
                eye *= lerp(.57h,1.h,smoothstep(.05h,.36h,high-v));
                eye += .93h * (1 - smoothstep(.11h,.16h,length(p-half2(.26h,.24h))));
                eye += .52h * (1 - smoothstep(.05h,.09h,length(p+half2(.39h,.36h))));
                eye = lerp(half3(.105h,.032h,.024h), eye, smoothstep(.015h,.061h,v-low));
                eye = lerp(half3(.009h,.004h,.005h), eye, smoothstep(.081h,.131h,high-v));
                return half4(lerp(eye,half3(.014h,.007h,.006h),smoothstep(.64h,.85h,_Closed)), 1);
            }
            ENDHLSL
        }
    }
}
