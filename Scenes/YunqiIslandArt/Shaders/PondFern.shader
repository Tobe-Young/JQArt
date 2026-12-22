Shader "Yunqi/PondFern" {
 Properties {

 }
 SubShader {
 Tags {"RenderPipeline"="UniversalPipeline" "Queue"="AlphaTest" "RenderType"="TransparentCutout"}
 Pass {
 Cull Off
 HLSLPROGRAM

 #pragma vertex vert
 #pragma fragment frag
 #pragma target 3.5
 #pragma multi_compile_fog
 #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE
 #pragma multi_compile_fragment _ _SHADOWS_SOFT
 #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
 #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
 struct V{float3 p:POSITION;float3 n:NORMAL;float2 uv:TEXCOORD0;};
 struct F{float4 p:SV_POSITION;float3 w:TEXCOORD0;float3 n:TEXCOORD1;float2 uv:TEXCOORD2;float fog:TEXCOORD3;};
 F vert(V i){F o;o.w=TransformObjectToWorld(i.p);o.n=TransformObjectToWorldNormal(i.n);o.p=TransformWorldToHClip(o.w);o.uv=i.uv;o.fog=ComputeFogFactor(o.p.z);return o;}
 float hash21(float2 p){
  float3 a=frac(p.xyx*float3(.1031,.1030,.0973));a+=dot(a,a.yzx+33.33);return frac((a.x+a.y)*a.z);
 }
 float vn(float2 p){
  float2 b=floor(p),f=frac(p);f=f*f*(3-2*f);
  return lerp(lerp(hash21(b),hash21(b+float2(1,0)),f.x),lerp(hash21(b+float2(0,1)),hash21(b+1),f.x),f.y);
 }

 half4 frag(F i):SV_Target{
  float x=i.uv.x*2.-1.,y=i.uv.y;
  float t=abs(x);
  float blade=saturate(y-.15*t-.036*t*t);
  float width=pow(saturate(sin(blade*3.14159)),.64)*(1.04-.44*blade);
  float k=(y-.135*t-.071*t*t)*16.+step(0.,x)*.35;
  float ripple=abs(frac(k)-.5);
  float ratio=t/max(.001,width);
  float mask=min(.96-ratio,.43-ripple-.27*ratio*ratio);
  mask=max(mask,.037*(1.-y)+.008-t);
  clip(mask-.002);
  float v=vn(i.w.xz*3.5+i.w.y*.95);
  float vein=1.-smoothstep(.0,.061,ripple);
  float3 baseTone=lerp(float3(.009,.053,.028),float3(.24,.532,.093),saturate(.15+.76*y+.40*v-.21*ratio));
  baseTone*=.76+.33*frac(k)+.19*vein+.31*(1.-smoothstep(.0,.04,t));
  Light sun=GetMainLight(TransformWorldToShadowCoord(i.w));
  float ndl=saturate(dot(normalize(i.n),sun.direction));
  float3 lighting=half3(.355,.43,.429)+(.14+.64*ndl)*sun.color*sun.shadowAttenuation;
  return half4(MixFog(baseTone*lighting*(.63+.47*y),i.fog),1);
 }

 ENDHLSL
 }
 }
}
