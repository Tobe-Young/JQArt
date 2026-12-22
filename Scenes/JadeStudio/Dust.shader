Shader "JadeStudio/Dust"
{
 SubShader {
 Tags {"RenderPipeline"="UniversalPipeline" "RenderType"="Transparent" "Queue"="Transparent"}
 Pass {
  Blend SrcAlpha One
  Cull Off ZWrite Off
  HLSLPROGRAM
  #pragma vertex vert
  #pragma fragment frag
  #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
  struct Input { float4 pos:POSITION; half4 col:COLOR; float2 uv:TEXCOORD0; };
  struct Output { float4 pos:SV_POSITION; half4 col:COLOR; float2 uv:TEXCOORD0; };
  Output vert(Input i) {
    Output o; o.pos=TransformObjectToHClip(i.pos.xyz); o.uv=i.uv;
    o.col=i.col; o.col.a*=smoothstep(.1,.9,o.pos.w); return o;
  }
  half4 frag(Output i):SV_Target {
    float2 p=2*i.uv-1;
    return half4(i.col.rgb, i.col.a*pow(saturate(1-dot(p,p)),3));
  }
  ENDHLSL
 }
 }
}
