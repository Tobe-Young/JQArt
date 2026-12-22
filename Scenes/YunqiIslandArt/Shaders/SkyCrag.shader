Shader "Yunqi/SkyCrag" {
 Properties {
  _Grass("Meadow",2D)="white"{}
  _GrassTint("Meadow tint",Color)=(.80784315,.9372549,.60784316,1)
  _Stone("Rock",2D)="gray"{}
  _Grain("Fractures",2D)="gray"{}
  _Moss("Moss",Color)=(.47,.61,.17,1)
  _Depth("Shade",Color)=(.14,.27,.28,1)
  _Ochre("Warm stone",Color)=(.75,.638,.44,1)
  _Cover("Growth",Range(.2,2))=1
 }
 SubShader {
 Tags {"RenderPipeline"="UniversalPipeline" "Queue"="Geometry" "RenderType"="Opaque"}
 Pass {
 Cull Back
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
 half4 _GrassTint,_Moss,_Depth,_Ochre;
 float _Cover;
 CBUFFER_END
 TEXTURE2D(_Grass); SAMPLER(sampler_Grass);
 TEXTURE2D(_Stone); SAMPLER(sampler_Stone);
 TEXTURE2D(_Grain); SAMPLER(sampler_Grain);
 struct V{float3 p:POSITION;float3 n:NORMAL;float2 uv:TEXCOORD0;};
 struct F{float4 p:SV_POSITION;float3 w:TEXCOORD0;float3 n:TEXCOORD1;float2 uv:TEXCOORD2;float fog:TEXCOORD3;float3 meadow:TEXCOORD4;};
 F vert(V i){F o;o.w=TransformObjectToWorld(i.p);o.n=TransformObjectToWorldNormal(i.n);o.p=TransformWorldToHClip(o.w);o.uv=i.uv;
  // The upper band is unfolded from the grass boundary, preserving full metres even on a vertical drop.
  o.meadow=float3(o.w.xz,0.);
  if(i.uv.x < -1.){
   o.meadow.xy+=normalize(i.p.xz)*(-i.uv.x-2.);
   o.meadow.z=1.;
   o.uv.x=lerp(1.,.62,saturate(i.uv.y/2.35));
  }
  o.fog=ComputeFogFactor(o.p.z);return o;}
 float hash21(float2 p){
  float3 a=frac(p.xyx*float3(.1031,.1030,.0973));a+=dot(a,a.yzx+33.33);return frac((a.x+a.y)*a.z);
 }
 float vn(float2 p){
  float2 b=floor(p),f=frac(p);f=f*f*(3-2*f);
  return lerp(lerp(hash21(b),hash21(b+float2(1,0)),f.x),lerp(hash21(b+float2(0,1)),hash21(b+1),f.x),f.y);
 }
 float tri(TEXTURE2D_PARAM(tex,smp),float3 p,float3 q){
  return SAMPLE_TEXTURE2D(tex,smp,p.zy).g*q.x+SAMPLE_TEXTURE2D(tex,smp,p.xz).g*q.y+SAMPLE_TEXTURE2D(tex,smp,p.xy).g*q.z;
 }
 half4 frag(F i):SV_Target{
  float3 w=i.w,n=normalize(i.n);
  float3 proj=abs(n);proj=proj*proj;proj*=proj;proj/=max(.001,dot(proj,1.));
  float2 r=w.xz+float2(.24,-.31)*w.y;
  float a=vn(r*.15+4.31),b=vn(r*.48+13.6);
  float3 p=w+float3(.4,-.18,.29)*w.y+float3(.53,.35,.46)*(a+.33*b);
  float v=tri(TEXTURE2D_ARGS(_Stone,sampler_Stone),p*float3(.053,.041,.053),proj);
  float g=tri(TEXTURE2D_ARGS(_Grain,sampler_Grain),w*.194,proj);
  float c=tri(TEXTURE2D_ARGS(_Grain,sampler_Grain),w*.0483,proj);
  float mineral=saturate(5.8*v+.26*b+.19*a);
  float chips=saturate(4.8*g);
  float fissure=smoothstep(.012,.044,c*.58+v*.42);
  float fracture=tri(TEXTURE2D_ARGS(_Stone,sampler_Stone),p*float3(.234,.079,.196)+.17*b,proj);
  float ridge=saturate(fracture*7.);
  float seam=abs(vn(p.xz*.64+p.y*float2(.12,.15)+.24*ridge+.12*chips)-.49);
  float vein=1.-smoothstep(.005,.042,seam);
  float relief=(.42+.46*mineral+.58*chips+.165*fissure+.66*ridge)*(1.-.31*vein);
  float cavity=smoothstep(.021,.073,v*.36+.45*fracture+.19*g);
  float occl=smoothstep(.15,.995,i.uv.x);
  float summit=1.-smoothstep(0.,6.,i.uv.y);
  float depth=saturate(i.uv.y*.016);
  Light sun=GetMainLight(TransformWorldToShadowCoord(w));
  float3 L=normalize(float3(.86,.51,-.32));
  float diffuse=saturate(.23+.78*dot(n,L)+.14*(chips-.28));
  float ndl=saturate(dot(n,sun.direction))*sun.shadowAttenuation;
  float bright=saturate(.78*diffuse+.32*ndl)*(.39+.61*occl);
  float warm=smoothstep(.389,1.02,.56*bright+.39*a+.21*b+.22*mineral+.13*n.y-.23*depth);
  float3 stone=lerp(_Depth.rgb*float3(.87,.92,1.04),float3(.125,.19,.154),saturate(.83*bright+.29*mineral));
  stone=lerp(stone,_Ochre.rgb,warm*warm);
  stone*=lerp(float3(.55,.84,.92),float3(1.14,1.07,.96),warm)*(.53+.66*cavity)*relief*(.52+bright*.83)*(.48+.59*occl)*(.58+.45*fissure);
  stone+=float3(.008,.055,.053)*depth*(.3+mineral);
  float mossNoise=a*.28+b*.34+chips*.32+saturate(5.*c)*.22;
  float edge=saturate(1.-i.uv.y*.155+(.53*b+.32*a-.36));
  float moss=smoothstep(.54,.717,mossNoise*.71+(.59*edge+.45*saturate(n.y+.18))*_Cover+.09*(1.-depth));
  float3 mossCol=lerp(float3(.013,.051,.017),_Moss.rgb,saturate(.13+.34*b+.42*chips+.49*bright));
  mossCol*= (.37+.66*bright+.35*summit)*(.45+.61*occl)*(.47+.79*chips+.25*mineral+.4*ridge);
  float3 col=lerp(stone,mossCol,moss);
  col*=lerp(.63,1.05,occl);
  col+=float3(.004,.013,.012)*(1.-bright);
  col+=float3(.13,.097,.046)*pow(saturate(dot(n,float3(.87,.21,-.43))),5.)*saturate(1.-depth)*(.32+.93*ridge)*occl;
  col*=.82+.21*occl;
  float3 fogged=MixFog(col,i.fog);
  float3 cliff=lerp(col,fogged,.23);
  // Match terrain projection and lighting, then break the moss boundary along the slope.
  float spread=.46*b+.31*a+.23*vn(w.xz*2.27);
  float cover=1.-smoothstep(.55+spread,2.9+2.31*spread,i.uv.y);
  float turf=cover*max(1.-smoothstep(.03,1.4,i.uv.y),smoothstep(-.08,.68,n.y+.45*(spread-.5)));
  // Slope-aware projection stays aligned with the meadow along the common edge.
  float3 face=abs(normalize(cross(ddx(w),ddy(w))));
  float3 axis=lerp(abs(n),face,.62);
  axis*=axis;axis*=axis;axis/=max(.001,axis.x+axis.y+axis.z);
  axis=lerp(axis,float3(0,1,0),i.meadow.z*(1.-smoothstep(1.41,2.35,i.uv.y)));
  half3 grass=(SAMPLE_TEXTURE2D(_Grass,sampler_Grass,i.meadow.xy*.2).rgb*axis.y
              +SAMPLE_TEXTURE2D(_Grass,sampler_Grass,w.zy*.2).rgb*axis.x
              +SAMPLE_TEXTURE2D(_Grass,sampler_Grass,w.xy*.2).rgb*axis.z)*_GrassTint.rgb;
  if(turf>.001){
   InputData inp=(InputData)0;
   inp.positionWS=w;inp.normalWS=n;inp.viewDirectionWS=GetWorldSpaceNormalizeViewDir(w);
   inp.shadowCoord=TransformWorldToShadowCoord(w);inp.bakedGI=SampleSH(n);
   inp.normalizedScreenSpaceUV=GetNormalizedScreenSpaceUV(i.p);
   inp.shadowMask=1.;
   SurfaceData surf=(SurfaceData)0;
   surf.albedo=grass;surf.specular=.04;surf.smoothness=.15;surf.normalTS=float3(0,0,1);surf.occlusion=1.;surf.alpha=1.;
   half3 turfColor=UniversalFragmentPBR(inp,surf).rgb;
   cliff=lerp(cliff,MixFog(turfColor,i.fog),turf);
  }
  return half4(cliff,1);
 }
 ENDHLSL
 }
 UsePass "Universal Render Pipeline/Lit/ShadowCaster"
 UsePass "Universal Render Pipeline/Lit/DepthOnly"
 }
}
