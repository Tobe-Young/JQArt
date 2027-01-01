Shader "AzureGarden/TidalSky"
{
 Properties
 {
  _Day("Summer", 2D)="white"{}
  _Sea("Inverted ocean", 2D)="white"{}
  _East("Meadow begins (X)",Float)=14
  _Blend("Transition distance",Float)=19
 }
 SubShader
 {
  Tags{"Queue"="Background" "RenderType"="Background" "PreviewType"="Skybox"}
  Cull Off ZWrite Off
  Pass
  {
   HLSLPROGRAM
   #pragma vertex vert
   #pragma fragment frag
   #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
   TEXTURE2D(_Day); SAMPLER(sampler_Day);
   TEXTURE2D(_Sea); SAMPLER(sampler_Sea);
   CBUFFER_START(UnityPerMaterial)
    float _East, _Blend;
   CBUFFER_END
   struct V {float4 pos:SV_POSITION; float3 ray:TEXCOORD0;};
   V vert(float4 p:POSITION)
   {
    V o; o.pos=TransformObjectToHClip(p.xyz); o.ray=p.xyz; return o;
   }
   half4 frag(V i):SV_Target
   {
    float3 d=normalize(i.ray);
    float az=atan2(d.x,d.z)/PI;
    float sea=smoothstep(_East,_East+_Blend,_WorldSpaceCameraPos.x);
    float a=frac(az+.55)*.9;
    float b=frac(az+.032+.004*sin(.18*_Time.y))*.9;
    float v=saturate(d.y*1.11+.03);
    float w=saturate(.06+1.45*d.y+.006*sin(az*24+_Time.y*.45));
    half3 day=SAMPLE_TEXTURE2D_LOD(_Day,sampler_Day,float2(a,v),.25).rgb;
    day=lerp(SAMPLE_TEXTURE2D_LOD(_Day,sampler_Day,float2(a+.9,v),.25).rgb,day,smoothstep(0,.1,a));
    half3 tide=SAMPLE_TEXTURE2D_LOD(_Sea,sampler_Sea,float2(b,w),.2).rgb;
    tide=lerp(SAMPLE_TEXTURE2D_LOD(_Sea,sampler_Sea,float2(b+.9,w),.2).rgb,tide,smoothstep(0,.1,b));
    tide=lerp(tide*half3(.63,.8,.79),half3(.013,.175,.178),smoothstep(.51,.82,d.y));
    day=lerp(day*half3(1.18,1.09,.93)+half3(.04,.054,.047),half3(.055,.245,.56),smoothstep(.62,.96,d.y));
    half3 sun=normalize(half3(.31,.9,.38));
    float r=max(0,1-dot(d,sun));
    float2 off=float2(dot(d,normalize(cross(sun,float3(0,1,0)))),d.y-sun.y);
    float ray=abs(sin(atan2(off.x,off.y)*4.0+.35));
    day+=half3(1,.91,.62)*.78*exp(-r*72)*exp(-ray*9);
    day+=half3(1,.89,.52)*(.13/(1+35*r)+2.5/(1+3100*r));
    half3 c=lerp(day,tide,sea);
    return half4(lerp(half3(.74,.845,.84),c,smoothstep(-.028,.056,d.y)),1);
   }
   ENDHLSL
  }
 }
}


