Shader "FlowerGod/Porcelain Halo"
{
 Properties
 {
  _Light ("Inner light",Color)=(1,.9,.66,1)
  _Petal ("Flower hue",Color)=(1,.4,.5,1)
  _Accent ("Second hue",Color)=(.55,.32,.72,1)
  _Strength ("Halo strength",Range(0,2))=1
  _Phase ("Variation",Float)=0
 }
 SubShader
 {
  Tags { "RenderPipeline"="UniversalPipeline" "RenderType"="Transparent" "Queue"="Transparent+12" "IgnoreProjector"="True" "DisableBatching"="True" }
  Pass
  {
   Name "PetalHalo" Tags{"LightMode"="SRPDefaultUnlit"}
   Cull Front ZWrite Off ZTest LEqual Blend One OneMinusSrcAlpha ColorMask RGB
   HLSLPROGRAM
   #pragma vertex vert
   #pragma fragment frag
   #pragma multi_compile_instancing
   #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
   CBUFFER_START(UnityPerMaterial)
   float4 _Light, _Petal, _Accent;
   float _Strength, _Phase;
   CBUFFER_END
   struct Attributes{float4 positionOS:POSITION; UNITY_VERTEX_INPUT_INSTANCE_ID};
   struct Varyings{float4 positionCS:SV_POSITION;float3 os:TEXCOORD0;float3 ws:TEXCOORD1;UNITY_VERTEX_INPUT_INSTANCE_ID UNITY_VERTEX_OUTPUT_STEREO};
   Varyings vert(Attributes v){Varyings o=(Varyings)0;UNITY_SETUP_INSTANCE_ID(v);UNITY_TRANSFER_INSTANCE_ID(v,o);UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);o.os=v.positionOS.xyz;o.ws=TransformObjectToWorld(o.os);o.positionCS=TransformWorldToHClip(o.ws);return o;}
   half4 frag(Varyings i):SV_Target{
    UNITY_SETUP_INSTANCE_ID(i); UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(i);
    float3 towardCam=normalize(TransformWorldToObjectDir(GetWorldSpaceNormalizeViewDir(i.ws),false));
    float3 nearest=i.os-towardCam*dot(i.os,towardCam);
    float r=saturate(2*length(nearest));
    float fade=1-smoothstep(.31,1.0,r);
    float3 n=nearest*2;
    float shift=saturate(.46+.65*n.y+.34*(cos(_Phase)*n.x+sin(_Phase)*n.z));
    float3 pigment=lerp(_Accent.rgb,_Petal.rgb,smoothstep(.12,.86,shift));
    float lightBand=(1-smoothstep(.33,.77,r))*.71;
    float3 tint=lerp(pigment,_Light.rgb,lightBand);
    float a=fade*_Strength;
    return half4(tint*(1.44*a),saturate(a*.66));
   }
   ENDHLSL
  }
 }
}
