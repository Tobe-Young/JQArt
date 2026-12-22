Shader "Yunqi/LotusSilk" {
 Properties {
 [MainTexture] _BaseMap("Meadow",2D)="white"{}
 [MainColor] _BaseColor("Meadow tint",Color)=(1,1,1,1)
 _LotusMap("Lotus petals and pollen",2D)="white"{}
 [Enum(Outer,0,Inner,1,Seed,2)] _LayerType("Lotus section",Float)=0
 _Cutoff("Edge",Range(0,1))=.46
 _Cull("Cull",Float)=0
 _Smoothness("Smoothness",Range(0,1))=.15
 _Metallic("Metallic",Range(0,1))=0
 _Surface("Surface",Float)=0
 }
 SubShader {
 Tags{"RenderPipeline"="UniversalPipeline" "RenderType"="Opaque" "Queue"="Geometry"}
 Pass {
 Tags{"LightMode"="UniversalForwardOnly"}
 Cull Off
 HLSLPROGRAM
 #pragma target 3.5
 #pragma vertex LotusVert
 #pragma fragment LotusFrag
 #pragma multi_compile_fog
 #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE
 #pragma multi_compile_fragment _ _SHADOWS_SOFT
 #pragma multi_compile _ _ADDITIONAL_LIGHTS
 #pragma multi_compile_fragment _ _ADDITIONAL_LIGHT_SHADOWS
 #include "Packages/com.unity.render-pipelines.universal/Shaders/LitInput.hlsl"
 #include "Packages/com.unity.render-pipelines.universal/Shaders/LitForwardPass.hlsl"
 TEXTURE2D(_LotusMap);SAMPLER(sampler_LotusMap);
 float _LayerType;
 // All lake vertices lie at 1.129..1.403 in the source mesh.
 // Ground flowers start above 1.619 and keep the original Lit pass.
 Varyings LotusVert(Attributes a,out float4 data:TEXCOORD10){
   Varyings o=LitPassVertex(a);
   float2 corners=step(.04,a.texcoord);
   float inner=step(.5,_LayerType);
   float2 N=a.normalOS.xz;
   float id=floor(frac(dot(N,float2(31.81,67.41))+.174)*3.)+inner*3.;
   data=float4(corners.x-corners.y,(corners.x+corners.y)*.5,id,0.);
   if(_LayerType>1.5) data=float4(N/.9847,a.texcoord/float2(.483805,.13));
   if(a.positionOS.y>1.5) data.w=-1.;
   return o;
 }
 void LotusFrag(Varyings i,float4 data:TEXCOORD10,out half4 result:SV_Target0){
   if(data.w<-.5){LitPassFragment(i,result);return;}
   float seed=step(1.5,_LayerType);
   float2 uv=float2(.5+.5*data.x,data.y);
   float id=round(data.z); // quantize the interpolated atlas cell before fmod
   float top=0.;
   if(seed>.5){
     float3 fn=cross(ddx(i.positionWS),ddy(i.positionWS));
     top=step(.74,abs(fn.y)*rsqrt(max(1.e-22,dot(fn,fn))));
     uv=lerp(data.zw,.5+.46*data.xy,top);
     id=7.-top;
   }
   float2 cell=float2(fmod(id,4.),1.-floor(id*.25));
   float2 atlas=(cell+clamp(uv,.004,.996))*float2(.25,.5);
   half4 c=SAMPLE_TEXTURE2D(_LotusMap,sampler_LotusMap,atlas);
   if(seed<.5)clip(c.a-_Cutoff);
   float3 normal=normalize(i.normalWS);
   float3 radial=normal*float3(-1,0,-1);
   float3 tangent=normalize(float3(radial.z,.0001,-radial.x));
   float v=data.y;
   float3 surfaceN=normalize(normal+radial*(.72-1.15*v)-.84*data.x*tangent+float3(0,.27,0));
   if(seed>.5)surfaceN=normalize(lerp(normal,float3(0,1,0),top));
   float3 V=GetWorldSpaceNormalizeViewDir(i.positionWS);
   Light sun=GetMainLight(TransformWorldToShadowCoord(i.positionWS));
   float local=.5+.5*dot(surfaceN,sun.direction);
   float light=.65+.42*local*sun.shadowAttenuation;
   float occlusion=lerp(.68+.32*smoothstep(.08,.70,v),.93+.07*data.w,seed);
   float highlight=pow(saturate(dot(normalize(V+sun.direction),surfaceN)),15.);
   float3 lit=c.rgb*light*occlusion+highlight*float3(.044,.03,.025);
   lit+=.036*c.rgb*pow(1.-saturate(abs(dot(V,surfaceN))),3.);
   result=half4(MixFog(lit,i.fogFactor),1.);
 }
 ENDHLSL
 }
 UsePass "Universal Render Pipeline/Lit/ShadowCaster"
 UsePass "Universal Render Pipeline/Lit/DepthOnly"
 }
}
