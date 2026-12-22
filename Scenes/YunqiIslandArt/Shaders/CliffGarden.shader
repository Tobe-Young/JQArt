Shader "Yunqi/CliffGarden" {
 Properties {
  _Canopy("Leaves",2D)="white"{}
  _Tint("Tint",Color)=(1,1,1,1)
 }
 SubShader {
 Tags {"RenderPipeline"="UniversalPipeline" "Queue"="AlphaTest" "RenderType"="TransparentCutout"}
 Pass {
 Cull Off ZWrite On
 HLSLPROGRAM
 #pragma vertex vert
 #pragma fragment frag
 #pragma multi_compile_fog
 #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
 CBUFFER_START(UnityPerMaterial)
 half4 _Tint;
 CBUFFER_END
 TEXTURE2D(_Canopy); SAMPLER(sampler_Canopy);
 struct V{float3 p:POSITION;float3 n:NORMAL;float2 uv:TEXCOORD0;};
 struct F{float4 p:SV_POSITION;float2 uv:TEXCOORD0;float fog:TEXCOORD1;float light:TEXCOORD2;float depth:TEXCOORD3;};
 F vert(V i){
  F o;float3 w=TransformObjectToWorld(i.p);
  o.p=TransformWorldToHClip(w);o.fog=ComputeFogFactor(o.p.z);
  float cell=floor(i.uv.x*.5)-1.;
  o.uv=float2((cell+.014+.972*(i.uv.x-2.*(cell+1.)))*.125,1.-i.uv.y);
  o.light=.55+.58*saturate(dot(TransformObjectToWorldNormal(i.n),float3(.86,.51,-.32)))+.23*i.n.y;
  o.depth=saturate(.09-w.y*.041);
  return o;
 }
 half4 frag(F i):SV_Target{
  half4 a=SAMPLE_TEXTURE2D_BIAS(_Canopy,sampler_Canopy,i.uv,-.34);
  clip(a.a-.31);
  half3 col=a.rgb*_Tint.rgb*i.light*lerp(float3(1.28,1.12,.75),float3(.52,.61,.59),i.depth);
  col+=float3(.007,.019,.012);
  return half4(lerp(col,MixFog(col,i.fog),.35),1);
 }
 ENDHLSL
 }
 }
}
