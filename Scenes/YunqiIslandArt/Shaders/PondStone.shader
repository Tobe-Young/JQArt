Shader "Yunqi/PondStone" {
 Properties {
  _Stone("Stone",2D)="gray"{}
  _Grain("Fissures",2D)="gray"{}
  _Grass("Moss",2D)="gray"{}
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
 struct V{float3 p:POSITION;float3 n:NORMAL;float2 uv:TEXCOORD0;};
 struct F{float4 p:SV_POSITION;float3 w:TEXCOORD0;float3 n:TEXCOORD1;float2 uv:TEXCOORD2;float fog:TEXCOORD3;};
 F vert(V i){F o;o.w=TransformObjectToWorld(i.p);o.n=TransformObjectToWorldNormal(i.n);o.p=TransformWorldToHClip(o.w);o.uv=i.uv;o.fog=ComputeFogFactor(o.p.z);return o;}
 float hash21(float2 p){
  float3 a=frac(p.xyx*float3(.1031,.1030,.0973));a+=dot(a,a.yzx+33.33);return frac((a.x+a.y)*a.z);
 }
 float vn(float2 p){
  float2 b=floor(p),f=frac(p);f=f*f*(3-2*f);
  return lerp(lerp(hash21(b),hash21(b+float2(1,0)),f.x),lerp(hash21(b+float2(0,1)),hash21(b+1),f.x),f.y);
 }

 TEXTURE2D(_Stone); SAMPLER(sampler_Stone);
 TEXTURE2D(_Grain); SAMPLER(sampler_Grain);
 TEXTURE2D(_Grass); SAMPLER(sampler_Grass);
 float tri(TEXTURE2D_PARAM(tex,smp),float3 p,float3 q){
  return SAMPLE_TEXTURE2D(tex,smp,p.zy).g*q.x+SAMPLE_TEXTURE2D(tex,smp,p.xz).g*q.y+SAMPLE_TEXTURE2D(tex,smp,p.xy).g*q.z;
 }

 half4 slateFace(F i){
  float3 w=i.w,n=normalize(i.n);
  float3 proj=abs(n);proj*=proj;proj*=proj;proj/=max(.001,dot(proj,1.));
  bool west=i.uv.x < -4.5;
  float sx=west ? -w.x : w.x;
  float2 p=float2(sx-.45*w.z,w.y-.33*sx-.46*w.z);
  float2 q=float2(sx+.58*w.z,w.y-.25*sx-.57*w.z);
  float3 coord=float3(w.x,w.y-.32*w.x-.33*w.z,w.z);
  float rock=tri(TEXTURE2D_ARGS(_Stone,sampler_Stone),coord*.266,proj);
  float grain=tri(TEXTURE2D_ARGS(_Grain,sampler_Grain),coord*float3(.27,.64,.37),proj);
  float turf=tri(TEXTURE2D_ARGS(_Grass,sampler_Grass),w*.62,proj);
  float a=vn(q*1.35+1.6*i.uv.y),b=vn(p*5.+.38*a),c=vn(p*23.+b*.36);
  if(west){
   float2 alt=float2(w.x+.72*w.z,.47*w.x+.39*w.z+w.y);
   float2 side=float2(.82*w.x-.57*w.y,w.z-.51*w.y);
   a=.58*a+.42*vn(side*1.65);
   b=.43*b+.31*vn(alt*5.8)+.26*vn(side*6.2);
   c=.42*c+.32*vn(alt*23.+.23*b)+.26*vn(side*27.);
  }
  float clouds=vn(w.xz*1.07+.37*w.y)+.49*(b-.53)+.25*(c-.5);
  float stratum=q.y*.95+.094*a+.035*b+.018*c+.41*i.uv.y;
  float groove=abs(frac(stratum)-.5);
  float aa=min(fwidth(stratum)*.42,.063);
  float fissure=(1.-smoothstep(.002,.017+aa,groove))*smoothstep(.32,.81,a*.63+b*.37);
  float rim=(1.-smoothstep(.003,.026+aa,abs(frac(stratum)-.533)))*smoothstep(.4,.76,a);
  float vein=smoothstep(.64,.87,vn(p*float2(1.1,5.8))*.79+.33*c);
  float noise=saturate(rock*3.7+grain*2.1);
  float damp=0.;
  float fleck=vn(w.xz*8.34+w.y*1.7);
  float facet=vn(float2(q.x+.42*q.y,q.y*2.9)*2.1+.08*c);
  float chip=smoothstep(.48,.545,facet);
  float edge=(1.-smoothstep(.007,.057,abs(i.uv.x+(west?5.:3.))))*step(.61,n.y)*step(.00001,fwidth(i.uv.x));
  if(west) edge*=.14+.75*smoothstep(.40,.68,.46*c+.54*fleck);
  float sunward=saturate(n.y);
  float shade=.33+.34*i.uv.y+.29*(b-.5)+.24*(a-.48)+.22*(noise-.5);
  float3 base=lerp(float3(.016,.024,.042),float3(.111,.139,.181),saturate(shade));
  base*=.74+.28*noise+.22*c+.115*vein-.45*fissure+.19*rim;
  base=lerp(base,float3(.32,.375,.32),.51*smoothstep(.755,.91,.28*noise+.28*c+.25*a+.31*vn(p*9.56)));
  base*=.79+.19*chip+.13*fleck+.16*(c-.5)+.21*(b-.5);
  base*=1.-.26*damp;
  if(west) base*=1.+.18*(vn(w.zy*13.5+w.x*.62)-.5);
  float spread=.66*sunward+.68*clouds+.18*noise+.185*b+.12*c+.33*damp;
  float moss=smoothstep(1.47,1.64,spread);
  float3 green=lerp(float3(.034,.08,.017),float3(.289,.418,.054),saturate(.51*a+.55*turf+.35*c+.23*sunward-.25));
  green*=.65+.37*c+.32*noise;
  float3 color=lerp(base,green,moss);
  Light l=GetMainLight(TransformWorldToShadowCoord(w));
  float sun=saturate(dot(n,l.direction))*l.shadowAttenuation;
  float indirect=saturate(.39+.53*n.y-.14*n.z);
  float3 illumination=float3(.169,.253,.332)+indirect*float3(.242,.257,.27)+sun*float3(.84,.737,.585);
  float3 col=color*illumination;
  col+=float3(.201,.145,.082)*(.22+.78*sun)*sunward*(.03+smoothstep(.59,.71,.52*clouds+.30*fleck+.18*c)*.84+1.07*edge)*(1.-moss);
  float3 H=normalize(GetWorldSpaceNormalizeViewDir(w)+l.direction);
  col+=pow(saturate(dot(H,n)),32.)*(.08+.25*damp)*l.shadowAttenuation*(1.-.82*moss);
  return half4(MixFog(col,i.fog),1);
 }

 half4 frag(F i):SV_Target{
  if(i.uv.x < -2.5) return slateFace(i);
  float3 w=i.w,n=normalize(i.n);
  float3 proj=abs(n);proj*=proj;proj*=proj;proj/=max(.001,dot(proj,1.));
  float2 p=w.xz+w.y*float2(.67,-.43);
  float rock=tri(TEXTURE2D_ARGS(_Stone,sampler_Stone),w*.44,proj);
  float grain=tri(TEXTURE2D_ARGS(_Grain,sampler_Grain),w*.61,proj);
  float turf=tri(TEXTURE2D_ARGS(_Grass,sampler_Grass),w*.56,proj);
  float detail=saturate(rock*5.2+grain*2.8);
  float a=vn(p*2.7+1.2*i.uv.x),b=vn(p*9.4+.38*a),c=vn(p*32.);
  // A signed variation value enables volumetric moss for the steep spring bank.
  if(i.uv.y<0.){
   float3 r=w*float3(2.44,2.39,2.54);
   a=vn(r.xy)*.4+vn(r.yz+4.31)*.34+vn(r.zx-8.1)*.26;
   b=vn(r.zy*3.58+.37*a)*.42+vn(r.xy*3.61-.3*a)*.42+vn(r.xz*3.65)*.16;
   c=vn(r.xy*12.4)*.39+vn(r.zy*12.8)*.38+vn(r.zx*13.1)*.23;
  }
  float damp=1.-smoothstep(.995,1.17,w.y+.081*(a-.5)+.032*(b-.5));
  float cover=n.y*.77+.39*a+.20*b+.13*c+.17*detail+.36*i.uv.x-.26*damp;
  if(i.uv.y<0.){
   float field=vn(w.xy*1.53+3.52)*.41+vn(w.zy*1.27)*.36+vn(w.xz*1.82)*.23;
   float crevice=saturate(.5+(field-.49)*2.1+(b-.50)*1.8+(c-.50)*1.36);
   cover+=.122+.24*crevice+.18*(a-.5)-.14*smoothstep(.35,.84,n.y);
  }
  float moss=smoothstep(1.13,1.24,cover);
  float3 baseTone=lerp(float3(.026,.049,.043),float3(.24,.264,.213),.26+.61*abs(i.uv.y));
  float3 stone=baseTone*(.32+.87*detail+.36*a+.23*c);
  if(i.uv.y<0.){
   stone*=float3(.59,.65,.87)*(.94+.53*(a-.5)+.44*(b-.5)+.27*(c-.5));
  }
  float3 lichens=lerp(float3(.008,.048,.019),float3(.235,.453,.048),saturate(.44*a+.29*b+.53*turf+.33*detail-.19));
  lichens*=.62+.59*c+.25*detail;
  if(i.uv.y<0.) lichens*=float3(.78,.85,.88);
  float3 col=lerp(stone,lichens,moss)*lerp(1.,.38,damp);
  Light l=GetMainLight(TransformWorldToShadowCoord(w));
  float sun=saturate(dot(n,l.direction))*l.shadowAttenuation;
  float3 lighting=half3(.209,.275,.279)+.215*n.y+sun*l.color*.78;
  col*=lighting;
  col+=pow(saturate(dot(normalize(GetWorldSpaceNormalizeViewDir(w)+l.direction),n)),36.)*.14*damp*l.shadowAttenuation;
  return half4(MixFog(col,i.fog),1);
 }

 ENDHLSL
 }
 UsePass "Universal Render Pipeline/Lit/ShadowCaster"
 UsePass "Universal Render Pipeline/Lit/DepthOnly"
 }
}
