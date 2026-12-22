Shader "Yunqi/MeadowWalk" {
 Properties {
  _Rock("Ochre",Color)=(.68,.54,.31,1)
  _Moss("Grass",Color)=(.41,.51,.18,1)
  _Earth("Trail",Color)=(.52,.48,.23,1)
  _Scale("Slab size",Range(.6,1.5))=1
 }
 SubShader {
 Tags {"RenderPipeline"="UniversalPipeline" "Queue"="Geometry+20" "RenderType"="Opaque"}
 Pass {
  Cull Off ZWrite On Blend SrcAlpha OneMinusSrcAlpha
  HLSLPROGRAM
  #pragma vertex vert
  #pragma fragment frag
  #pragma target 3.5
  #pragma multi_compile_fog
  #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE
  #pragma multi_compile_fragment _ _SHADOWS_SOFT
  #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
  #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
  CBUFFER_START(UnityPerMaterial)
   half4 _Rock,_Moss,_Earth;
   float _Scale;
  CBUFFER_END
  struct V{float3 p:POSITION;float3 n:NORMAL;float2 uv:TEXCOORD0;};
  struct F{float4 p:SV_POSITION;float3 w:TEXCOORD0;float3 n:TEXCOORD1;float2 uv:TEXCOORD2;float fog:TEXCOORD3;};
  F vert(V i){
   F o;o.w=TransformObjectToWorld(i.p);o.p=TransformWorldToHClip(o.w);o.n=TransformObjectToWorldNormal(i.n);o.uv=i.uv;
   o.fog=ComputeFogFactor(o.p.z);return o;
  }
  #include "MeadowTrail.hlsl"
  half4 frag(F i):SV_Target{
   Light sun=GetMainLight(TransformWorldToShadowCoord(i.w));
   float3 n=normalize(i.n);
   float sunlit=saturate(dot(n,sun.direction))*sun.shadowAttenuation;
   float3 light=.46+.65*sun.color*sunlit;
   if(i.uv.x>2.){
    float3 grass=lerp(_Moss.rgb*float3(.33,.48,.5),_Moss.rgb*float3(2.89,1.91,1.10),saturate(i.uv.y));
    return half4(MixFog(grass*light,i.fog),1);
   }
   float2 p=i.uv;

   float4 paint;
   [branch] if(p.x < -4.){
    // Annular UVs run along the bend. The middle is open to the grass below.
    float2 q=i.w.xz-float2(0.,-30.24);
    float radius=length(q);
    float ring=radius-2.26;
    float theta=atan2(q.x,q.y);
    float2 uvRing=float2(ring*1.11,theta*2.26+20.);
    float4 circle=0.;
    [branch] if(abs(ring)<1.305)circle=paintTrail(uvRing,1.);
    [branch] if(theta < -2.72 && abs(ring)<1.305){
      float4 alt=paintTrail(uvRing+float2(0.,14.1999988),1.);
      circle=lerp(alt,circle,smoothstep(-3.141593,-2.72,theta));
    }
    // Use each old path's UV scale, orientation and phase at its cut.
    float2 road;
    if(q.y>1.23*abs(q.x)) road=float2(dot(q,float2(1.03209814,-0.00000000))+0.0000000,dot(q,float2(0.00000000,1.00000000))+6.8722417);
    else if(q.y<-.83*abs(q.x)) road=float2(dot(q,float2(1.03396038,0.00000000))+0.0000000,dot(q,float2(-0.00000000,1.00000000))+6.7607248);
    else if(q.x>0.) road=float2(dot(q,float2(0.17572446,-0.96648407))+0.2319558,dot(q,float2(0.98386989,0.17888552))+0.0022077);
    else road=float2(dot(q,float2(-0.19051462,-0.95257255))+0.2286175,dot(q,float2(0.98058065,-0.19611624))+0.0401332);
    float4 arm=0.;
    [branch] if(ring>0. && abs(road.x)<1.45)arm=paintTrail(road,0.);
    float incoming=smoothstep(.008,.55,ring);
    float mixWeight=smoothstep(-.33,.31,ring*1.11-abs(road.x))*incoming*smoothstep(.0,.15,arm.a);
    float amount=arm.a*incoming;
    paint=float4(lerp(circle.rgb,arm.rgb,max(mixWeight,amount*(1.-circle.a))), max(circle.a,amount));
    clip(radius-1.21);
   } else {
    if(p.y>150.)p.y-=160.;
    paint=paintTrail(p,0.);
   }
   clip(paint.a-.007);
   return half4(MixFog(paint.rgb*light,i.fog),paint.a);
  }
  ENDHLSL
 }
}
}
