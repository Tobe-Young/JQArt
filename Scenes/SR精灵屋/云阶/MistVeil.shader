Shader "Yunqi/MistVeil"
{
    Properties
    {
        _Fade ("Visibility", Range(0,1)) = 1
        _Shape ("Cloud noise", 3D) = "" {}
        _Density ("Density", Range(0,20)) = .62
        _Drift ("Wind speed", Range(0,3)) = 1
        _Light ("Sunlit cloud", Color) = (1,.978,.934,1)
        _Shade ("Cloud shadow", Color) = (.55,.642,.76,1)
        _Bounce ("Skylight", Color) = (.809,.861,.927,1)
    }
    SubShader
    {
        Tags { "RenderPipeline"="UniversalPipeline" "Queue"="Transparent+6" "RenderType"="Transparent" "DisableBatching"="True" }
        Pass
        {
            Blend One OneMinusSrcAlpha
            ZWrite Off
            Cull Back
            HLSLPROGRAM
            #pragma target 3.5
            #pragma vertex vert
            #pragma fragment frag
            #define MIST 1
            #include "CloudBank.hlsl"
            ENDHLSL
        }
    }
}