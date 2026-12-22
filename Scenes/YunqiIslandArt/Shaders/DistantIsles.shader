Shader "Yunqi/DistantIsles"
{
    Properties { [MainTexture] _BaseMap("Island atlas", 2D) = "black" {} }
    SubShader
    {
        Tags { "RenderPipeline"="UniversalPipeline" "Queue"="Transparent-100" "RenderType"="Transparent" "DisableBatching"="True" }
        Pass
        {
            Tags { "LightMode"="SRPDefaultUnlit" }
            Blend SrcAlpha OneMinusSrcAlpha
            Cull Off ZWrite On
            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            TEXTURE2D(_BaseMap);
            SAMPLER(sampler_BaseMap);
            struct Attributes { float3 vertex:POSITION; float2 uv:TEXCOORD0; float2 offset:TEXCOORD1; };
            struct Varyings { float4 clipPos:SV_POSITION; float2 uv:TEXCOORD0; };
            Varyings vert(Attributes a)
            {
                Varyings o;
                float3 center = TransformObjectToWorld(a.vertex - float3(a.offset,0));
                float3 dir = SafeNormalize(center - GetCameraPositionWS());
                if (unity_OrthoParams.w > 0.5) dir = -UNITY_MATRIX_V[2].xyz;
                float3 side = abs(dir.y) > 0.999 ? UNITY_MATRIX_V[0].xyz : normalize(float3(dir.z,0,-dir.x));
                float3 up = cross(dir,side);
                float scale = length(mul((float3x3)unity_ObjectToWorld,float3(1,0,0)));
                o.clipPos = TransformWorldToHClip(center + scale*(side*a.offset.x + up*a.offset.y));
                o.uv = a.uv;
                return o;
            }
            half4 frag(Varyings i):SV_Target
            {
                half4 col = SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, i.uv);
                clip(col.a - 0.04h);
                return col;
            }
            ENDHLSL
        }
    }
}