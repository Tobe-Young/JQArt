Shader "Jiuqi/Explorer/DecimalAccents" {
Properties {
    [MainTexture] _BaseMap("Shell",2D)="white"{}
    [MainColor] _BaseColor("Base", Color)=(1,1,1,1)
    _EarColor("Blue panels",Color)=(.1,.4,.8,1)
    _RingColor("Orange rings",Color)=(1,.5,.1,1)
    [Normal] _BumpMap("Normals",2D)="bump"{}
    _BumpScale("Normal strength",Float)=1
    _Metallic("Metallic",Range(0,1))=.643
    _Smoothness("Smoothness",Range(0,1))=.241
    [HideInInspector] _Cull("Cull",Float)=2
    [HideInInspector] _Cutoff("Cutoff",Float)=.5
    [HideInInspector] _Surface("Surface",Float)=0
    [HideInInspector] _SpecColor("Spec",Color)=(.2,.2,.2,1)
}
SubShader{
    Tags{"RenderPipeline"="UniversalPipeline" "RenderType"="Opaque"}
    Pass{
        Name "ForwardLit"
        Tags{"LightMode"="UniversalForwardOnly"}
        HLSLPROGRAM
        #pragma vertex LitPassVertex
        #pragma fragment LitPassFragment
        #pragma target 3.0
        #pragma shader_feature_local _NORMALMAP
        #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE
        #pragma multi_compile _ _ADDITIONAL_LIGHTS_VERTEX _ADDITIONAL_LIGHTS
        #pragma multi_compile_fog
        #include "Packages/com.unity.render-pipelines.universal/Shaders/LitInput.hlsl"
        half4 _EarColor, _RingColor;
        void DecimalSurface(float2 uv, out SurfaceData s) {
            InitializeStandardLitSurfaceData(uv,s);
            float2 p = frac(uv) * float2(1,-1) + float2(0,1);
            // Restrict hue replacement to ear shells, chin strips and eye rims on the original UV atlas.
            half3 rgb = s.albedo;
            #ifndef UNITY_COLORSPACE_GAMMA
            rgb = sqrt(saturate(rgb));
            #endif
            half blue = ((p.x>.145 && p.x<.325 && p.y<.275) || (p.x<.21 && p.y>.312 && p.y<.415))
                ? smoothstep(.035,.11,rgb.b-rgb.r)*smoothstep(.01,.065,rgb.b-rgb.g) : 0;
            half amber = p.x<.15 && p.y<.084 ? smoothstep(.04,.145,rgb.r-rgb.b)*smoothstep(.02,.1,rgb.r-rgb.g) : 0;
            half value = max(s.albedo.b,max(s.albedo.r,s.albedo.g));
            s.albedo=lerp(s.albedo,_EarColor.rgb*value*1.7h,blue);
            s.albedo=lerp(s.albedo,_RingColor.rgb*value*1.55h,amber);
        }
        #define InitializeStandardLitSurfaceData DecimalSurface
        #include "Packages/com.unity.render-pipelines.universal/Shaders/LitForwardPass.hlsl"
        ENDHLSL
    }
    UsePass "Universal Render Pipeline/Lit/ShadowCaster"
    UsePass "Universal Render Pipeline/Lit/DepthOnly"
}
}
