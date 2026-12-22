Shader "Yunqi/ChasedGold" {
Properties{
 _Clouds("Reflections",Cube)="white"{}
 _Veins("Fine grain",2D)="gray"{}
 _BaseColor("Alloy",Color)=(.92,.684,.34,1)
 _Polish("Polish",Range(0,1))=.68
}
SubShader{
 Tags {"RenderPipeline"="UniversalPipeline" "RenderType"="Opaque" "Queue"="Geometry"}
 Pass {
  Tags {"LightMode"="UniversalForwardOnly"}
  Cull Off
  HLSLPROGRAM
  #pragma vertex vert
  #pragma fragment frag
  #pragma multi_compile_fog
  #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE
  #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
  #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
  TEXTURECUBE(_Clouds);SAMPLER(sampler_Clouds);
  TEXTURE2D(_Veins);SAMPLER(sampler_Veins);
  CBUFFER_START(UnityPerMaterial)
    half4 _BaseColor;half _Polish;
  CBUFFER_END
  struct V{float3 p:POSITION;float3 n:NORMAL;float2 uv:TEXCOORD0;};
  struct F{float4 p:SV_POSITION;float3 w:TEXCOORD0;float3 n:TEXCOORD1;float2 uv:TEXCOORD2;float fog:TEXCOORD3;};
  F vert(V i){
   F o;o.w=TransformObjectToWorld(i.p);o.p=TransformWorldToHClip(o.w);o.n=TransformObjectToWorldNormal(i.n);o.uv=i.uv;o.fog=ComputeFogFactor(o.p.z);return o;
  }
  half4 frag(F i):SV_Target{
   float u=i.uv.x;
   float v=i.uv.y;
   float panel=step(-.01,v)*step(v,1.01);
   float band=saturate(v);
   float3 normal=normalize(i.n);
   float freq=max(fwidth(u),fwidth(v));
   float aa=max(.012,fwidth(v)*.56);
   float edge=min(band,1.-band);
   float groove=1.-smoothstep(.008,.014+aa,abs(edge-.217));
   float lip=1.-smoothstep(.012,.024+aa,abs(edge-.154));
   float s=abs(frac(u)-.5);
   float arc=abs(abs(v-.5)+s*.86-.19);
   float linework=1.-smoothstep(.004,.012+aa,arc);
   float tick=1.-smoothstep(.006,.009+aa,abs(s-.477));
   float decor=(linework*.62+tick*.31)*saturate(1.-freq*3);
   float2 uv=float2(u*.27,v*.82);
   float patina=SAMPLE_TEXTURE2D(_Veins,sampler_Veins,uv).r;
   float grain=SAMPLE_TEXTURE2D(_Veins,sampler_Veins,uv*float2(.88,5.7)).r;
   float polish=saturate(_Polish+(grain-.25)*.82);
   float brush=(grain-.25)*.22;
   float3 T=normalize(float3(-normal.z,.003,normal.x)+float3(.0001,0,0));
   float3 face=normalize(cross(normal,T)+float3(.001,0,0));
   float3 delta=ddx(i.w)*ddy(u)-ddy(i.w)*ddx(u);
   if(dot(delta,delta)>1.e-15)face=normalize(delta);
   float relief=(band-.5)*.45+.09*sin(6.283*band*2.)+.12*lip;
   normal=normalize(normal+face*(panel*relief+brush)+T*(patina-.245)*.14);
   float3 V=normalize(_WorldSpaceCameraPos-i.w);
   float3 R=reflect(-V,normal);
   Light sun=GetMainLight(TransformWorldToShadowCoord(i.w));
   float3 sky=min(1.7,SAMPLE_TEXTURECUBE_LOD(_Clouds,sampler_Clouds,R,2).rgb);
   float faceSky=smoothstep(-.19,.21,R.y);
   float horizon=exp(-abs(R.y+.105)*12.);
   float glint=pow(saturate(dot(R,sun.direction)),lerp(26.,128.,polish))*sun.shadowAttenuation;
   float strip=pow(saturate(dot(R,normalize(float3(-.58,.32,-.81)))),22);
   float fres=pow(1.-saturate(abs(dot(V,normal))),3.);
   float diffuse=.13+.2*saturate(dot(normal,sun.direction))*sun.shadowAttenuation;
   float3 env=lerp(float3(.154,.103,.069),.33+sky*.87,faceSky)+.6*horizon;
   float3 gold=_BaseColor.rgb*(.71+.81*patina+.37*grain);
   float3 col=gold*(diffuse+env*(.56+polish*.36)+.19*lip*panel+.61*strip);
   col=lerp(col,env,.27*fres)+glint*float3(1.1,.79,.32);
   col*=1.-saturate(groove*.76+decor*.71)*panel;
   return half4(MixFog(col,i.fog),1);
  }
  ENDHLSL
 }
 UsePass "Universal Render Pipeline/Lit/ShadowCaster"
 UsePass "Universal Render Pipeline/Lit/DepthOnly"
}
}
