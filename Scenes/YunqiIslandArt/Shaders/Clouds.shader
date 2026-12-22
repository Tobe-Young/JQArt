Shader "Yunqi/Clouds"
{
    Properties { _Tex ("High clouds", Cube) = "white" {} }
    SubShader
    {
        Tags {"Queue"="Background" "RenderType"="Background" "PreviewType"="Skybox"}
        Cull Off ZWrite Off
        Pass
        {
            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            TEXTURECUBE(_Tex); SAMPLER(sampler_Tex);
            struct Varyings { float4 position : SV_POSITION; float3 direction : TEXCOORD0; };
            Varyings vert(float4 position : POSITION)
            {
                Varyings o;
                o.position = TransformObjectToHClip(position.xyz);
                o.direction = position.xyz;
                return o;
            }
            half4 frag(Varyings i) : SV_Target
            {
                float3 d = normalize(i.direction);
                float3 ray = float3(-d.z, d.y * .71 - .07, d.x);
                half3 c = SAMPLE_TEXTURECUBE(_Tex, sampler_Tex, ray).rgb;
                half sun = pow(saturate(dot(d,normalize(float3(-.59,.45,.8)))), 24);
                half light = saturate(dot(c, half3(.44,.45,.11)));
                half3 haze = half3(.72,.9,1);
                half3 sky = lerp(haze,half3(.032,.258,.604),smoothstep(-.18,.58,d.y));
                half3 cloud = lerp(half3(.28,.54,.78),half3(1,.986,.898),smoothstep(.015,.8,light));
                half density = smoothstep(.02,.49,c.r - .34*c.b);
                density = max(density,1-smoothstep(-.25,.095,d.y));
                return half4(lerp(sky, cloud, density)+sun*half3(.54,.37,.2),1);
            }
            ENDHLSL
        }
    }
}