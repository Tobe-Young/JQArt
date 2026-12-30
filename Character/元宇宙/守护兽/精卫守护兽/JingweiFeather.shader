Shader "Demigod/Characters/Jingwei Feather"
{
    Properties
    {
        [MainTexture] _BaseMap ("Feather (RGB)   Mask (A)", 2D) = "white" {}
        [MainColor] _BaseColor ("Base Color", Color) = (1,1,1,1)
        [Normal][NoScaleOffset] _BumpMap ("Feather Normal", 2D) = "bump" {}
        _Cutoff ("Alpha Cutoff", Range(0,1)) = 0.15
        [HideInInspector] _SpecColor ("Specular", Color) = (0,0,0,0)
        [HDR] _EmissionColor ("Emission", Color) = (0,0,0,0)
        [HideInInspector] _Surface ("Surface", Float) = 0
        [HideInInspector] _Cull ("Cull", Float) = 0
        [HideInInspector] _AlphaToMask ("Alpha To Mask", Float) = 0
        [HideInInspector] _AlphaClip ("Clip", Float) = 1
    }
    SubShader
    {
        Tags { "RenderPipeline"="UniversalPipeline" "RenderType"="TransparentCutout" "Queue"="AlphaTest" "UniversalMaterialType"="SimpleLit" }
        Pass
        {
            Name "ForwardLit"
            Tags { "LightMode"="UniversalForwardOnly" }
            Cull Off
            ZWrite On
            HLSLPROGRAM
            #pragma target 3.0
            #pragma vertex Vert
            #pragma fragment Frag
            #pragma multi_compile_instancing
            #pragma multi_compile_fog
            #pragma multi_compile _ _ADDITIONAL_LIGHTS_VERTEX _ADDITIONAL_LIGHTS
            #pragma multi_compile _ _FORWARD_PLUS
            #pragma shader_feature_local_fragment _ALPHATEST_ON
            #pragma shader_feature_local _NORMALMAP
            #pragma shader_feature_local_fragment _EMISSION

            #include "Packages/com.unity.render-pipelines.universal/Shaders/SimpleLitInput.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            struct Attributes
            {
                float4 positionOS : POSITION;
                half3 normalOS : NORMAL;
                half4 tangentOS : TANGENT;
                float2 uv : TEXCOORD0;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float2 uv : TEXCOORD0;
                half3 normalWS : TEXCOORD1;
                half4 tangentWS : TEXCOORD2;
                float3 positionWS : TEXCOORD3;
                half fog : TEXCOORD4;
                half3 ambient : TEXCOORD5;
                UNITY_VERTEX_INPUT_INSTANCE_ID
                UNITY_VERTEX_OUTPUT_STEREO
            };

            // Thin feather cards transmit light. Reversing a card must not change its hue.
            half3 FeatherLight(Light light, half3 n)
            {
                half axis = abs(dot(n, light.direction));
                return light.color * (light.distanceAttenuation * (0.405h + 0.185h * axis));
            }

            Varyings Vert(Attributes v)
            {
                Varyings o = (Varyings)0;
                UNITY_SETUP_INSTANCE_ID(v);
                UNITY_TRANSFER_INSTANCE_ID(v, o);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);
                VertexPositionInputs pos = GetVertexPositionInputs(v.positionOS.xyz);
                o.positionCS = pos.positionCS;
                o.positionWS = pos.positionWS;
                VertexNormalInputs basis = GetVertexNormalInputs(v.normalOS, v.tangentOS);
                o.normalWS = basis.normalWS;
                o.tangentWS = half4(basis.tangentWS, v.tangentOS.w * GetOddNegativeScale());
                o.uv = TRANSFORM_TEX(v.uv, _BaseMap);
                o.fog = ComputeFogFactor(pos.positionCS.z);
                // Give neighbouring cards a common sky/ground mix, independent of winding.
                half3 up = half3(0,1,0);
                o.ambient = lerp(SampleSH(-up), SampleSH(up), 0.56h);
                #if defined(_ADDITIONAL_LIGHTS_VERTEX) && !USE_FORWARD_PLUS
                uint lightCount = GetAdditionalLightsCount();
                for (uint k=0; k<lightCount; ++k)
                    o.ambient += FeatherLight(GetAdditionalLight(k, o.positionWS), o.normalWS);
                #endif
                return o;
            }

            half4 Frag(Varyings i) : SV_Target
            {
                UNITY_SETUP_INSTANCE_ID(i);
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(i);
                half4 texel = SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, i.uv);
                clip(texel.a * _BaseColor.a - _Cutoff);
                half3 n = normalize(i.normalWS);
                #if defined(_NORMALMAP)
                half3 tangent = normalize(i.tangentWS.xyz);
                half3 bitangent = cross(n, tangent) * i.tangentWS.w;
                half3 relief = UnpackNormal(SAMPLE_TEXTURE2D(_BumpMap, sampler_BumpMap, i.uv));
                n = normalize(n + 0.55h * (relief.x * tangent + relief.y * bitangent));
                #endif
                half3 lightSum = i.ambient + FeatherLight(GetMainLight(), n);
                #if defined(_ADDITIONAL_LIGHTS)
                InputData inputData = (InputData)0;
                inputData.positionWS = i.positionWS;
                inputData.normalizedScreenSpaceUV = GetNormalizedScreenSpaceUV(i.positionCS);
                #if USE_FORWARD_PLUS
                UNITY_LOOP for (uint k=0; k<min(URP_FP_DIRECTIONAL_LIGHTS_COUNT, MAX_VISIBLE_LIGHTS); ++k)
                    lightSum += FeatherLight(GetAdditionalLight(k, i.positionWS), n);
                #endif
                uint count = GetAdditionalLightsCount();
                LIGHT_LOOP_BEGIN(count)
                    lightSum += FeatherLight(GetAdditionalLight(lightIndex, i.positionWS), n);
                LIGHT_LOOP_END
                #endif
                half luma = dot(texel.rgb, half3(0.2126h,0.7152h,0.0722h));
                half3 feather = lerp(luma.xxx, texel.rgb, 0.24h);
                // Roll off strong overlapping lights so the texture stays visible on white feathers.
                half power = dot(lightSum, half3(0.2126h,0.7152h,0.0722h));
                half peak = max(power - 0.81h, 0.0h);
                lightSum *= (0.81h + peak / (1.0h + 5.5h * peak)) / max(power, 0.81h);
                half3 rgb = _BaseColor.rgb * feather * lightSum;
                #if defined(_EMISSION)
                rgb += _EmissionColor.rgb;
                #endif
                return half4(MixFog(rgb, i.fog), 1);
            }
            ENDHLSL
        }
        UsePass "Universal Render Pipeline/Simple Lit/ShadowCaster"
        UsePass "Universal Render Pipeline/Simple Lit/DepthOnly"
        UsePass "Universal Render Pipeline/Simple Lit/DepthNormals"
    }
    FallBack Off
}
