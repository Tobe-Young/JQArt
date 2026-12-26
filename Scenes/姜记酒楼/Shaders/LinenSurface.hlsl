// URP Lit surface with derivative-filtered linen threads and shallow creases.
// Geometry, UVs, shadows, instancing and URP lighting stay unchanged.
#define InitializeStandardLitSurfaceData InitializeLinenOriginalSurface
#include "Packages/com.unity.render-pipelines.universal/Shaders/LitInput.hlsl"
#undef InitializeStandardLitSurfaceData
inline void InitializeStandardLitSurfaceData(float2 uv, out SurfaceData s)
{
    InitializeLinenOriginalSurface(uv, s);
    half3 tex = SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, uv).rgb;
    // Suppress the original cloudy dye variations. Warm unbleached flax.
    s.albedo = lerp(half3(0.50,0.445,0.345),tex,0.16) * _BaseColor.rgb;
    float2 q=uv*145.0;
    float2 aa=saturate(1.0-fwidth(q)*1.25);
    q+=float2(sin(q.y*.39)*.16+sin(q.y*1.77)*.06,sin(q.x*.27)*.14+sin(q.x*2.01)*.06);
    float2 phase=6.2831853*q;
    float2 thread=cos(phase)*aa;
    float cross=sin(phase.x*.5)*sin(phase.y*.5)*aa.x*aa.y;
    float fiber=(thread.x+thread.y)*.055 + sin(q.x*.93)*aa.x*.025 + sin(q.y*.73)*aa.y*.025;
    s.albedo*=1.0+fiber;
    float a=uv.x*37.0+sin(uv.y*13.0)*1.5;
    float b=uv.y*47.0+sin(uv.x*11.0)*1.3;
    float c=uv.x*19.0+uv.y*8.0;
    float2 slope=float2(cos(a)*.14+cos(c)*.022,cos(b)*.12+cos(c)*.009);
    slope+=float2(sin(phase.x),sin(phase.y))*aa*.19;
    s.normalTS=normalize(half3(s.normalTS.xy*.18+slope*_BumpScale,1.0));
    s.smoothness=min(_Smoothness,.12);
    s.metallic=0;
}


