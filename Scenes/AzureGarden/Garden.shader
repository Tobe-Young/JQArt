Shader "AzureGarden/Sunlight"
{
 Properties
 {
  _MainTex("Albedo",2D)="white"{}
  _Tint("Tint",Color)=(1,1,1,1)
  _Gain("Lightness",Float)=1
  _Cut("Cutout",Float)=0
  _Wind("Breeze",Float)=0
  _Surface("0 Solid, 1 Foliage, 2 Meadow, 3 Karst, 4 Pool, 5 Glow",Float)=0
 }
 SubShader
 {
  Tags{"RenderType"="Opaque" "RenderPipeline"="UniversalPipeline"}
  Cull Off
  HLSLINCLUDE
  #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
  #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
  TEXTURE2D(_MainTex); SAMPLER(sampler_MainTex);
  CBUFFER_START(UnityPerMaterial)
   float4 _Tint;
   float _Gain,_Wind,_Cut,_Surface;
  CBUFFER_END
  struct A {
   float4 p:POSITION; float3 n:NORMAL; float2 uv:TEXCOORD0; half4 color:COLOR;
   UNITY_VERTEX_INPUT_INSTANCE_ID
  };
  struct V {float4 pos:SV_POSITION; float3 w:TEXCOORD0; half3 n:TEXCOORD1; float2 uv:TEXCOORD2; half4 color:COLOR;};
  V vertex(A v)
  {
   UNITY_SETUP_INSTANCE_ID(v);
   V o;
   float3 p=TransformObjectToWorld(v.p.xyz);
   float t=_Time.y;
   float wave=sin(p.z*1.34-p.x*.76+t*1.9)+.42*sin(p.x*2.5+p.y*2.1-t*2.2);
   p.xz+=float2(1,.45)*(_Wind*v.color.a*wave);
   o.w=p;
   o.pos=TransformWorldToHClip(p);
   o.n=TransformObjectToWorldNormal(v.n);
   o.uv=v.uv;
   o.color=half4(v.color.rgb,wave);
   return o;
  }
  ENDHLSL
  Pass
  {
   Tags{"LightMode"="UniversalForward"}
   HLSLPROGRAM
   #pragma vertex vertex
   #pragma fragment frag
   #pragma multi_compile_instancing
   #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE
   #pragma multi_compile_fragment _ _SHADOWS_SOFT
   float scramble(float2 p)
   {
    float3 f=frac(p.xyx*float3(.1031,.11369,.13787));
    f+=dot(f,f.yzx+19.19);
    return frac((f.x+f.y)*f.z);
   }
   float moss(float2 st)
   {
    float2 k=floor(st),u=frac(st);
    u=u*u*(3-2*u);
    return lerp(lerp(scramble(k),scramble(k+float2(1,0)),u.x),lerp(scramble(k+float2(0,1)),scramble(k+1),u.x),u.y);
   }
   half4 frag(V i):SV_Target
   {
    half4 tex=SAMPLE_TEXTURE2D(_MainTex,sampler_MainTex,i.uv);
    clip(tex.a-_Cut);
    float3 p=i.w;
    float3 v=_WorldSpaceCameraPos-p;
    float dist=length(v); v/=max(.001,dist);
    half3 n=normalize(i.n);
    half3 s=normalize(half3(.54,.82,.19));
    half3 base=tex.rgb*_Tint.rgb*_Gain*i.color.rgb;
    Light light=GetMainLight(TransformWorldToShadowCoord(p));
    half shadow=lerp(1,light.shadowAttenuation,1-smoothstep(32,75,dist));
    float2 xz=p.xz-p.y*float2(.66,.23);
    float garden=(1-smoothstep(3,10,abs(p.x)))*smoothstep(1,6,-p.z)*(1-smoothstep(45,52,-p.z));
    float speck=sin(xz.x*4.7+sin(xz.y*5.3))+sin(5.65*xz.y+xz.x*3.8)+sin(xz.x*11+xz.y*7.8)*.67;
    float sunpatch=smoothstep(-.65,1.34,speck+sin(xz.y*2.35)*1.65+sin(xz.x*1.7));
    shadow*=lerp(1,.12+1.38*sunpatch,garden);
    float skybeam=smoothstep(-1.35,1.52,sin(xz.x*1.44+sin(xz.y*3.42))+sin(xz.y*2.09)+.46*speck);
    float canopy=smoothstep(3,8,-p.z)*(1-smoothstep(4,7,abs(p.x)))*(1-smoothstep(29,35,-p.z));
    shadow=lerp(shadow,.03+1.71*skybeam*skybeam,canopy*.81);
    half ndl=saturate(.1+.9*dot(n,s));
    half3 ambient=lerp(half3(.18,.148,.105),half3(.42,.51,.62),saturate(.6+.48*n.y));
    half3 warm=half3(1.12,.946,.657);
    half rim=0;
    if(_Surface==1 || _Surface==2)
    {
     ndl=.49+.48*abs(dot(n,s));
     half tl=pow(saturate(dot(-v,s)),3);
     rim=(.08+.95*tl)*saturate(.65-.6*dot(n,v));
     ambient=half3(.19,.26,.29);
     if(_Surface==2)
     {
      float band=.7+.25*sin(p.x*1.48+p.z*.38+sin(p.z*1.33)-_Time.y*1.2)+.09*i.color.a;
      base*=band*half3(.645,.96,1.13);
     }
    }
    if(_Surface==3)
    {
     float2 st=float2(p.x+p.z*.59,p.y-p.z*.34);
     float2 st2=float2(p.z+p.x*.22,p.y+p.x*.33);
     float trees=moss(st*1.33)*.34+moss(st2*2.8)*.25+moss(st*4.5)*.21+moss(st2*5.5)*.20;
     float bluff=moss(st*float2(.34,.14));
     half lum=saturate(.205+tex.g+(trees-.58)*.97+(bluff-.5)*.12);
     half3 rock=half3(.38,.34,.225)*(.38+lum*2.6);
     half3 woodland=lerp(half3(.027,.073,.046),half3(.425,.58,.137),saturate(lum*1.86));
     base=lerp(rock,woodland,smoothstep(.13,.57,n.y+lum*.97+bluff*.71-.15))*i.color.rgb;
    }
    half3 col=base*(ambient+warm*(ndl+rim)*shadow);
    col*=lerp(half3(1,1,1),half3(.48,.71,.77)+half3(.79,.57,.18)*skybeam*skybeam,canopy);
    if(_Surface==4)
    {
     float t=_Time.y;
     float h=.53*sin(49*p.z+t*1.75+sin(13*p.x-2*t)+5*sin(p.x))+.36*sin(23*p.x+21*p.z-t+sin(18*p.z));
     float gleam=saturate(.72+.17*h-.52*v.y+.23*sin(p.x*2+h*2)*sin(p.z*4+h));
     col=lerp(half3(.008,.086,.078),half3(.34,.6,.56),gleam*gleam);
     col+=half3(1,.96,.66)*pow(saturate(.45+h*.48),13)*.67;
    }
    if(_Surface==5) col=base;
    float well=(1-smoothstep(0,6,p.y+6))*garden;
    col=lerp(col,col*half3(.43,.73,.78)+half3(.015,.063,.087),well);
    if(p.y<.28 && p.y>-.06)
    {
     float shade=.5+.5*sin(p.z*.17+p.x*.19+sin(p.x*.41)+sin(p.z*.34));
     col*=lerp(1,.53+.46*shade,smoothstep(13,33,p.x));
    }
    half sea=smoothstep(14,33,_WorldSpaceCameraPos.x);
    half fog=1-exp2(-max(0,dist-10)*lerp(.0067,.014,sea));
    fog+=.044*garden*smoothstep(5,29,dist);
    fog*=1-.97*smoothstep(18,54,_WorldSpaceCameraPos.y);
    half3 air=lerp(half3(.57,.74,.805),half3(.74,.845,.84),sea);
    col=lerp(col,air,saturate(fog*lerp(.96,1.32,smoothstep(100,210,dist))));
    return half4(col,1);
   }
   ENDHLSL
  }
  Pass
  {
   Tags{"LightMode"="ShadowCaster"}
   ColorMask 0 ZWrite On
   HLSLPROGRAM
   #pragma vertex cast
   #pragma fragment depth
   #pragma multi_compile_instancing
   V cast(A a)
   {
    V o=vertex(a);
    o.pos=TransformWorldToHClip(ApplyShadowBias(o.w,o.n,normalize(float3(.54,.82,.19))));
    return o;
   }
   half4 depth(V i):SV_Target
   {
    clip(SAMPLE_TEXTURE2D(_MainTex,sampler_MainTex,i.uv).a-_Cut);
    return 0;
   }
   ENDHLSL
  }
 }
}


