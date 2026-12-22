Shader "Yan/PaintedSilk"
{
 Properties {
    [MainTexture] _BaseMap ("Blue bat pattern",2D)="white"{}
    _Paper ("Paper fibres",2D)="white"{}
    _Draw ("Outline",Float)=1.07
    _Fill ("Colour",Float)=1.07
    _Open ("Cover",Float)=1
 }
 SubShader {
  Tags {"RenderPipeline"="UniversalPipeline" "Queue"="Geometry+15" "RenderType"="Opaque"}
  HLSLINCLUDE
   #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
   #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
   TEXTURE2D(_BaseMap); SAMPLER(sampler_BaseMap);
   TEXTURE2D(_Paper); SAMPLER(sampler_Paper);
   CBUFFER_START(UnityPerMaterial)
    float _Draw,_Fill,_Open;
   CBUFFER_END
   struct IN {float4 vertex:POSITION; float2 uv:TEXCOORD0; float3 normal:NORMAL;};
   struct VAR {float4 pos:SV_POSITION; float2 uv:TEXCOORD0; float3 w:TEXCOORD1; half3 n:TEXCOORD2; float2 local:TEXCOORD3;};
   VAR Vert(IN v){
    VAR o;
    float edge=abs(v.vertex.x)/.544;
    float fold=saturate((edge-_Open)*4+.6)*saturate((1-_Open)*6);
    v.vertex.y+=.012*fold*fold*smoothstep(.255,.385,edge);
    o.w=TransformObjectToWorld(v.vertex.xyz);
    o.pos=TransformWorldToHClip(o.w);
    o.n=TransformObjectToWorldNormal(v.normal);
    o.local=v.vertex.xz; o.uv=v.uv;return o;
   }
   ENDHLSL
  Pass {
   Name "Soft paper"
   Tags {"LightMode"="UniversalForwardOnly"}
   Cull Off
   HLSLPROGRAM
   #pragma vertex Vert
   #pragma fragment Frag
   #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE
   #pragma multi_compile_fragment _ _SHADOWS_SOFT
   half lum(half3 c){return dot(c,half3(.24,.68,.08));}
   half4 Frag(VAR i):SV_Target{
    float2 uv=i.uv;
    clip(_Open+0.12-abs(i.local.x)/.544);
    half3 fibre=SAMPLE_TEXTURE2D(_Paper,sampler_Paper,uv*float2(2,1.5)).rgb;
    half3 a=SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,uv).rgb;
    half3 b=SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,uv+float2(.0014,.0016)).rgb;
    half3 c=SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,uv+float2(.0014,-.0016)).rgb;
    half lines=saturate((length(a-b)+length(a-c))*1.85);
    lines=max(lines,(1-smoothstep(.004,.013,lum(a)))*.65);
    float x=i.local.x,z=i.local.y;
    // Evaluate the paint mask in the local coordinates of the new panels.
    float p;
    if(z<-.1411) {
       float u=abs(x)/max(.107,.107+1.013*(-z-.141));
       p=.781+.219*saturate(.5+.5*sign(x)*u);
    } else if(abs(x)<=.1071||z>.228) p=.245*saturate((.377-z)/.514);
    else {
       float a=saturate((abs(x)-.10708)/.33952);
       float u=a<.59?a*.63:.372+.628*(1-sqrt(saturate((1-a)/.41)));
       p=x<0?.283+.203*u:.526+.194*u;
    }
    p=p+.005*sin(uv.y*23)+.017*(fibre.g-.65);
    half3 card=half3(.94,.82,.59)*(.61+fibre*.52);
    half3 ink=lerp(card,half3(.016,.013,.022),lines*smoothstep(p-.024,p+.024,_Draw));
    half3 pigment=lerp(ink,a*(.82+fibre*.255)*half3(.99,1.02,1.10),smoothstep(p-.036,p+.032,_Fill));
    Light sun=GetMainLight(TransformWorldToShadowCoord(i.w));
    half3 diffuse=half3(.83,.79,.73)+sun.color*saturate(dot(i.n,sun.direction))*sun.shadowAttenuation*.5;
    return half4(pigment*diffuse,1);
   }
   ENDHLSL
  }
  Pass {
   Name "ShadowCaster"
   Tags {"LightMode"="ShadowCaster"}
   Cull Off ZWrite On ColorMask 0
   HLSLPROGRAM
   #pragma vertex Cast
   #pragma fragment FragShadow
   float3 _LightDirection;
   VAR Cast(IN v){
    VAR o=Vert(v);
    o.pos=TransformWorldToHClip(ApplyShadowBias(o.w,o.n,_LightDirection));
    return o;
   }
   half4 FragShadow(VAR i):SV_Target{
    clip(_Open+.12-abs(i.local.x)/.544);
    return 0;
   }
   ENDHLSL
  }
  Pass {
   Name "DepthOnly"
   Tags {"LightMode"="DepthOnly"}
   Cull Off ZWrite On ColorMask R
   HLSLPROGRAM
   #pragma vertex Vert
   #pragma fragment DepthPaper
   half DepthPaper(VAR i):SV_TARGET{
    clip(_Open+.12-abs(i.local.x)/.544);
    return i.pos.z;
   }
   ENDHLSL
  }
  Pass {
   Name "DepthNormals"
   Tags {"LightMode"="DepthNormals"}
   Cull Off ZWrite On
   HLSLPROGRAM
   #pragma vertex Vert
   #pragma fragment FragN
   half4 FragN(VAR i):SV_Target{
    clip(_Open+.12-abs(i.local.x)/.544);
    return half4(normalize(i.n),0);
   }
   ENDHLSL
  }
 }
}