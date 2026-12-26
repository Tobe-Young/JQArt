// Label lies directly on the existing cylindrical UVs; no decal geometry.
#define InitializeStandardLitSurfaceData InitializeWineOriginalSurface
#include "Packages/com.unity.render-pipelines.universal/Shaders/LitInput.hlsl"
#undef InitializeStandardLitSurfaceData
TEXTURE2D(_WineLabelMap); SAMPLER(sampler_WineLabelMap);
inline void InitializeStandardLitSurfaceData(float2 uv, out SurfaceData s)
{
    InitializeWineOriginalSurface(uv,s);
    float2 labelUV=(uv-float2(0.5,0.40))/float2(0.24,0.31)+0.5;
    half4 paper=SAMPLE_TEXTURE2D(_WineLabelMap,sampler_WineLabelMap,labelUV);
    half inside=step(0,labelUV.x)*step(labelUV.x,1)*step(0,labelUV.y)*step(labelUV.y,1);
    half mask=paper.a*inside;
    s.albedo=lerp(s.albedo,paper.rgb,mask);
    s.smoothness=lerp(s.smoothness,0.065,mask);
    s.metallic=lerp(s.metallic,0,mask);
}
