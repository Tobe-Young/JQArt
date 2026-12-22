Shader "Yunqi/HonedIvory" {
Properties{
 _BaseMap("Mineral veins",2D)="white"{}
 _BaseColor("White marble",Color)=(.76,.756,.741,1)
 _Smoothness("Polish",Range(0,1))=.39
 _Relief("Grain relief",Range(0,1))=.31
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
  #pragma multi_compile_fragment _ _SHADOWS_SOFT
  #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
  #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
  TEXTURE2D(_BaseMap);SAMPLER(sampler_BaseMap);
  CBUFFER_START(UnityPerMaterial)
   half4 _BaseColor;
   half _Smoothness,_Relief;
  CBUFFER_END
  struct V{float3 p:POSITION;float3 n:NORMAL;float2 uv:TEXCOORD0;};
  struct F{float4 p:SV_POSITION;float3 w:TEXCOORD0;float3 n:TEXCOORD1;float2 uv:TEXCOORD2;float fog:TEXCOORD3;float3 cell:TEXCOORD4;};
  F vert(V i){
   F o;o.w=TransformObjectToWorld(i.p);o.p=TransformWorldToHClip(o.w);o.n=TransformObjectToWorldNormal(i.n);
   o.cell=float3(.5,.5,0);o.uv=i.uv*.295;
   if(i.uv.x>95.){
    float n=floor(i.uv.x);
    float2 d=float2(cos(n*4.63),sin(n*4.63));
    o.uv=float2(dot(i.p.xz,d),dot(i.p.xz,float2(-d.y,d.x)))*.276+d*7.27;
    o.cell=float3((frac(i.uv.x)-.015)/.97,i.uv.y,.03*sin(n*154.874));
   }
   o.fog=ComputeFogFactor(o.p.z);return o;
  }
  half4 frag(F i):SV_Target{
   float2 q=i.uv;
   float vein=SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,q).r;
   float dust=SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,q*4.34).g;
   float fleck=SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,q*21.4).r;
   float2 dist=min(i.cell.xy,1.-i.cell.xy);
   float edge=min(dist.x,dist.y*2.);
   float bevel=1.-smoothstep(.0,.014,edge);
   float h=.002*(vein+.28*dust+.13*fleck)-bevel*.0019;
   float3 n=normalize(i.n),dx=ddx(i.w),dy=ddy(i.w);
   float3 a=cross(dy,n),b=cross(n,dx);
   float det=dot(dx,a);
   float3 grad=(a*ddx(h)+b*ddy(h))*sign(det)/max(abs(det),.00000001);
   n=normalize(n-grad*_Relief);
   float shade=1.+.63*(vein-.278)+.27*(dust-.278)+.16*(fleck-.278)+i.cell.z;
   float3 albedo=_BaseColor.rgb*shade*(1.-.14*bevel);
   float polished=saturate(_Smoothness+(.28-dust)*.47+(.28-vein)*.31-.09*bevel);
   InputData inp=(InputData)0;
   inp.positionWS=i.w;inp.normalWS=n;inp.viewDirectionWS=GetWorldSpaceNormalizeViewDir(i.w);
   inp.shadowCoord=TransformWorldToShadowCoord(i.w);inp.bakedGI=SampleSH(n);
   inp.normalizedScreenSpaceUV=GetNormalizedScreenSpaceUV(i.p);
   inp.shadowMask=1.;
   SurfaceData surf=(SurfaceData)0;
   surf.albedo=albedo;surf.specular=.04;surf.smoothness=polished;surf.normalTS=float3(0,0,1);surf.occlusion=1.;surf.alpha=1.;
   float3 col=UniversalFragmentPBR(inp,surf).rgb;
   col=col/(1.+max(0.,col-.725)*.63);
   return half4(MixFog(col,i.fog),1);
  }
  ENDHLSL
 }
 UsePass "Universal Render Pipeline/Lit/ShadowCaster"
 UsePass "Universal Render Pipeline/Lit/DepthOnly"
}
}
