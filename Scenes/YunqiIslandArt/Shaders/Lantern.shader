Shader "Yunqi/Lantern" {
Properties{
    _Clouds("Sky",Cube)="white"{}
    _Veins("Grain",2D)="gray"{}
    _BaseColor("Jade",Color)=(.09,.78,.7,1)
    _Glow("Core",Range(0,2))=.67
}
SubShader {
 Tags {"RenderPipeline"="UniversalPipeline" "RenderType"="Opaque" "Queue"="Geometry"}
 Pass {
  Tags {"LightMode"="UniversalForwardOnly"}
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
   half4 _BaseColor;
   half _Glow;
  CBUFFER_END
  struct V{float3 p:POSITION;float3 n:NORMAL;float2 uv:TEXCOORD0;};
  struct F{float4 p:SV_POSITION;float3 w:TEXCOORD0;float3 n:TEXCOORD1;float2 uv:TEXCOORD2;float fog:TEXCOORD3;};
  F vert(V i){
   F o;o.w=TransformObjectToWorld(i.p);o.p=TransformWorldToHClip(o.w);o.n=TransformObjectToWorldNormal(i.n);o.uv=i.uv;o.fog=ComputeFogFactor(o.p.z);return o;
  }
  half4 frag(F i):SV_Target{
   float3 N=normalize(i.n),V=normalize(_WorldSpaceCameraPos-i.w);
   Light sun=GetMainLight(TransformWorldToShadowCoord(i.w));
   float3 R=reflect(-V,N);
   float3 env=min(1.35,SAMPLE_TEXTURECUBE(_Clouds,sampler_Clouds,R).rgb);
   float rim=pow(1-saturate(dot(V,N)),3);
   float diff=saturate(dot(N,sun.direction))*sun.shadowAttenuation;
   float glint=pow(saturate(dot(R,sun.direction)),55)*sun.shadowAttenuation;
   float u=i.uv.x,y=i.uv.y;
   float grain=SAMPLE_TEXTURE2D(_Veins,sampler_Veins,float2(u*3,y*.73)).r;
   float3 col;
   if(u>1.5){
    float s=abs(frac(u*16)-.5)*2;
    float v=abs((y-.44)*5.6);
    float etch=(1.-smoothstep(.07,.16,abs(v+s-.84)))+1.-smoothstep(.11,.24,v+s);
    float band=smoothstep(.17,.21,y)*(1.-smoothstep(.67,.71,y));
    float groove=1.-smoothstep(.01,.033,min(abs(y-.216),abs(y-.65)));
    float3 alloy=lerp(float3(.78,.47,.147),float3(.39,.174,.053),band);
    alloy*=.57+1.63*grain;
    col=alloy*(.48+.64*diff+.63*env+.48*rim)+glint*.96;
    col*=1.-saturate(etch*.78+groove*.63);
   }else{
    float cut=saturate(1.-abs(frac(u*10)-.5)*2);
    float3 sky=env*.34+.04;
    float cloud=saturate(2.64*grain-.246);
    float core=pow(saturate(1.-abs(.47-y)*1.83),1.64);
    float glaze=smoothstep(.41,.93,y);
    float3 hue=lerp(float3(.001,.054,.097),_BaseColor.rgb,saturate(.09+cloud*.54+glaze*.55));
    col=hue*(.35+.51*diff+sky*.32)+float3(.019,.51,.425)*_Glow*core*(.45+cloud+cut*.28);
    col+=sky*(rim*.91+.3*glaze)+glint*.77+.17*rim+float3(.06,.17,.14)*pow(1-cut,14)*core;
   }
   return half4(MixFog(col,i.fog),1);
  }
  ENDHLSL
 }
 UsePass "Universal Render Pipeline/Lit/ShadowCaster"
 UsePass "Universal Render Pipeline/Lit/DepthOnly"
}
}
