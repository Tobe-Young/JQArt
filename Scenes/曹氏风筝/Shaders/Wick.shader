Shader "Yan/Amber flame"
{
 SubShader{
  Tags {"RenderPipeline"="UniversalPipeline" "Queue"="Transparent" "RenderType"="Transparent"}
  Blend SrcAlpha OneMinusSrcAlpha
  ZWrite Off Cull Back
  Pass{
   HLSLPROGRAM
   #pragma vertex vert
   #pragma fragment frag
   #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
   struct IN {float4 positionOS:POSITION;};
   struct OUT {float4 clip:SV_POSITION;float3 offset:TEXCOORD0;};
   OUT vert(IN v){
     OUT o;
     float3 world=TransformObjectToWorld(v.positionOS.xyz);
     float3 delta=world-TransformObjectToWorld(float3(0,0,0));
     o.offset=delta;
     o.clip=TransformWorldToHClip(world);
     return o;
   }
   half4 frag(OUT i):SV_Target{
     half y=saturate(i.offset.y*15.2);
     half d=abs(i.offset.x)*74;
     half core=(1-smoothstep(.01,.76,d))*(1-smoothstep(.15,.72,y));
     half3 c=lerp(half3(4.1,.59,.038),half3(9,5.3,1.1),core);
     c=lerp(half3(.24,.51,4.3),c,smoothstep(.02,.23,y));
     return half4(c,(1-smoothstep(.41,1.09,y))*(.96-.39*saturate(d)));
   }
   ENDHLSL
  }
 }
}