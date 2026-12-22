Shader "Yunqi/ForestHaze"
{
    Properties
    {
        _BaseColor("Fog",Color)=(.396,.396,.396,.392)
        _BaseMap("Fog texture",2D)="white"{}
        [HideInInspector] _Surface("Surface",Float)=1
        [HideInInspector] _Smoothness("Smoothness",Float)=0
        [HideInInspector] _Metallic("Metallic",Float)=0
        [HideInInspector] _OcclusionStrength("Occlusion",Float)=1
        [HideInInspector] _SpecColor("Specular",Color)=(.2,.2,.2,1)
        [HideInInspector] _EmissionColor("Emission",Color)=(0,0,0,1)
        _From("Fade start",Float)=168
        _To("Fade end",Float)=196
    }
    SubShader
    {
        Tags { "RenderPipeline"="UniversalPipeline" "Queue"="Transparent" "RenderType"="Transparent" }
        Pass
        {
            Tags { "LightMode"="UniversalForward" }
            Blend SrcAlpha OneMinusSrcAlpha, One OneMinusSrcAlpha
            Cull Front
            ZWrite Off
            HLSLPROGRAM
            #pragma vertex LitPassVertex
            #pragma fragment Forest
            #pragma multi_compile_fog
            #pragma multi_compile _ _ADDITIONAL_LIGHTS_VERTEX _ADDITIONAL_LIGHTS
            #define _SURFACE_TYPE_TRANSPARENT 1
            #define _RECEIVE_SHADOWS_OFF 1
            #include "Packages/com.unity.render-pipelines.universal/Shaders/LitInput.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/Shaders/LitForwardPass.hlsl"
            float _From, _To;
            half4 Forest(Varyings input) : SV_Target
            {
                half fade=1-smoothstep(_From,_To,GetCameraPositionWS().y);
                clip(fade-.001);
                half4 col;
                LitPassFragment(input,col);
                col.a*=fade;
                return col;
            }
            ENDHLSL
        }
    }
}