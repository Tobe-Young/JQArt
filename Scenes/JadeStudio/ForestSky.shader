Shader "Jade Studio/Sunlit Forest" {
 Properties {
  [NoScaleOffset] _MainTex("Forest HDR panorama",2D)="white"{}
  _Turn("Azimuth",Range(0,360))=122
  _Elevation("Horizon shift",Range(-25,25))=9
  _Light("Sky light",Range(.1,12))=3.5
 }
 SubShader {
  Tags {"Queue"="Background" "RenderType"="Background" "PreviewType"="Skybox" "RenderPipeline"="UniversalPipeline"}
  Cull Off ZWrite Off
  Pass {
   HLSLPROGRAM
   #pragma editor_sync_compilation
            #pragma target 3.5
   #pragma vertex Vert
   #pragma fragment Frag
   #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
   TEXTURE2D(_MainTex); SAMPLER(sampler_MainTex);
   CBUFFER_START(UnityPerMaterial)
    float _Turn, _Elevation, _Light;
   CBUFFER_END
   struct Out {float4 pos:SV_POSITION;float3 dir:TEXCOORD0;};
   Out Vert(float4 v:POSITION){
    Out o;o.pos=TransformObjectToHClip(v.xyz);o.dir=v.xyz;return o;
   }
   half4 Frag(Out i):SV_Target{
    float3 d=normalize(i.dir);
    // Face the dense tree line through the west windows.
    float2 uv=float2(atan2(d.z,-d.x)/6.2831853+(_Turn+189.0)/360.0,0.5+asin(clamp(d.y,-1,1))/3.14159265+_Elevation/180.0);
    float3 c=max(0.0,SAMPLE_TEXTURE2D_LOD(_MainTex,sampler_MainTex,uv,.65).rgb);
    float value=dot(c,float3(.2126,.7152,.0722));
    // Soft shoulder for the clear sky, with a warm haze in the leaves.
    float3 hue=lerp(float3(1,1,1),c/max(value,.0001),.84);
    float lum=value*_Light*.81;
    float3 veil=float3(.068,.066,.042);
    float3 trees=veil+hue*float3(1.08,1.04,.80)*(lum/(1.0+lum*1.26));
    float3 sky=float3(.80,.835,.81);
    float3 day=lerp(trees,sky,smoothstep(.28,2.15,value)*.79);
    return half4(min(day,float3(.95,.96,.94)),1);
   }
   ENDHLSL
  }
 }
}
