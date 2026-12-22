Shader "Yunqi/GardenArcade" {
 Properties{
 _BaseMap("Limestone",2D)="gray"{}
 _Growth("Moss",Range(0,1.5))=1
 _Trim("Brass",Float)=0
 _Relief("Relief",Range(0,1))=.52
 _BankGrass("Bank grass",2D)="white"{}
 _BankTint("Bank tint",Color)=(.808,.937,.608,1)
 _Rock("Trail ochre",Color)=(.635,.565,.304,1)
 _Moss("Trail grass",Color)=(.355,.501,.175,1)
 _Earth("Trail soil",Color)=(.468,.51,.216,1)
 _Scale("Trail slab size",Range(.6,1.5))=1.09
 }
 SubShader {
 Tags{"RenderPipeline"="UniversalPipeline" "RenderType"="Opaque" "Queue"="Geometry"}
 Pass {
 Tags{"LightMode"="UniversalForwardOnly"}
 Cull Off
 ZWrite On
 Blend One OneMinusSrcAlpha
 HLSLPROGRAM
 #pragma vertex vert
 #pragma fragment frag
 #pragma target 3.5
 #pragma multi_compile_fog
 #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE
 #pragma multi_compile_fragment _ _SHADOWS_SOFT
 #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
 #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
 TEXTURE2D(_BaseMap); SAMPLER(sampler_BaseMap);
 TEXTURE2D(_BankGrass); SAMPLER(sampler_BankGrass);
 CBUFFER_START(UnityPerMaterial)
 float _Growth,_Trim,_Relief,_Scale;
 half4 _BankTint,_Rock,_Moss,_Earth;
 float4 _BankGrass_ST;
 CBUFFER_END
 #include "../Shaders/MeadowTrail.hlsl"
 struct A{float3 p:POSITION;float3 n:NORMAL;};
 struct F{float4 p:SV_POSITION;float3 w:TEXCOORD0;float3 n:TEXCOORD1;float3 q:TEXCOORD2;float fog:TEXCOORD3;};
 F vert(A a){
  F o;o.w=TransformObjectToWorld(a.p);o.q=a.p;o.n=TransformObjectToWorldNormal(a.n);
  o.p=TransformWorldToHClip(o.w);o.fog=ComputeFogFactor(o.p.z);return o;
 }
 float rand2(float2 v){
  float3 p=frac(v.xyx*float3(.1031,.1030,.0973));
  p+=dot(p,p.yzx+33.33);return frac((p.x+p.y)*p.z);
 }
 float noise2(float2 v){
  float2 a=floor(v),b=frac(v);b=b*b*(3.-2.*b);
  return lerp(lerp(rand2(a),rand2(a+float2(1,0)),b.x),lerp(rand2(a+float2(0,1)),rand2(a+1.),b.x),b.y);
 }
 // Interpolate adjacent height slices so noise keeps its scale at corners.
 float solid(float2 v,float elevation){
  float s=floor(elevation),t=frac(elevation);
  float2 stepUV=float2(39.73,21.36);
  float2 coord=v+stepUV*s;
  return lerp(noise2(coord),noise2(coord+stepUV),t*t*(3.-2.*t));
 }
 float stroke(float v,float w,float aa){
  return 1.-smoothstep(max(0.,w-aa),w+aa,abs(v));
 }
 float mineral(float3 p,float3 a){
  return SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,p.zy).g*a.x+
         SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,p.xz).g*a.y+
         SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,p.xy).g*a.z;
 }
 half4 frag(F i):SV_Target{
  float3 P=i.q,N=normalize(i.n),dx=ddx(i.w),dy=ddy(i.w);
  float aa=clamp(.54*max(length(dx),length(dy)),.0008,.022);
  float3 wt=N*N;wt*=wt;wt/=max(.001,wt.x+wt.y+wt.z);
  float x=abs(P.x),z=P.z,y=P.y+z*(.35/31.);
  float dz=(frac((z-2.)/6.65+.5)-.5)*6.65;
  float pier=length(float2(x-1.92,dz));
  float2 q=P.xz;
  float pocket=noise2(float2(P.x+P.z*.48,P.z*.61+P.y*2.16)+2.1);
  float rock=mineral(P*.59,wt)-.226,g=mineral(P*2.84+.315,wt)-.226;
  float a=solid(q*1.37,y*1.37),b=solid(q*4.95+.37*a,y*4.95),c=solid(q*15.+.42*b,y*15.),d=solid(q*51.+.89*c,y*51.);
  float cloud=.40*a+.30*b+.19*c+.11*d;
  float lobes=.51*b+.35*c+.21*d+.54*rock+.34*g;
  float jitter=(c-.5)*.024+(d-.5)*.012+g*.018;
  float2 uv=float2(P.x/1.35+.5,z);
  float2 joint=abs(frac(uv+.5)-.5)*float2(1.35,1.);
  float edge=min(joint.x,joint.y);
  float floorMask=(1.-smoothstep(.018,.042,abs(y)))*(1.-smoothstep(1.82,1.87,x));
  float soil=1.-smoothstep(.19,1.42,z);
  float wall=smoothstep(1.01,1.87,x);
  float tile=rand2(floor(uv));
  float nick=max(0.,.027*(b-.39)+.017*(d-.45)+.044*(c-.51)+.022*g);
  float dist=edge-nick*.55;
  float crevice=(1.-smoothstep(.001,.012+aa,dist))*floorMask;
  float bevel=(1.-smoothstep(.009,.026+aa,dist))*floorMask;
  float worn=stroke(dist-.022,.004,aa+.003)*floorMask;
  float arch=smoothstep(2.30,2.43,y);
  float arcAngle=atan2(P.x,max(.012,y-2.37));
  float seamDist=abs(frac(arcAngle*4.456+.5)-.5)*.414;
  float seam=max(crevice,stroke(seamDist+jitter*.3,.003,aa+.001)*arch*.61);
  float2 warp=float2(a-.5,b-.5)*.19+(c-.5)*.051+(d-.5)*.017+.018*rock;
  float fiss=solid(q*1.76+warp+13.,1.76*y+warp.x),fiss2=solid(q*3.64-warp+5.,3.64*y-warp.y);
  float m=smoothstep(.4,.77,solid(q*.94+4.8,y*.94)+bevel*.21);
  float vein=stroke(fiss-.474,.010,.004+aa*1.33)*(.18+.94*m);
  float twig=stroke(fiss2-.51,.009,.006+aa*2.)*(1.-smoothstep(0.,.15,abs(fiss-.474)))*.48*m;
  float crack=max(vein,twig)*smoothstep(.21,.53,.66*pocket+.34*b)*saturate(.42+.87*c)*saturate(1.22-aa*32.);
  float dust=.33*(cloud-.5)+.43*rock+.21*g+.078*(c-.5);
  float foot=1.-smoothstep(.09,.69,y);
  float plinth=1.-smoothstep(.29,.72,pier);
  float side=1.-floorMask;
  float contact=max(foot*plinth,side*(1.-smoothstep(.08,.45,y)));
  float ledge=(stroke(y-.39,.04,.042)+stroke(y-2.21,.035,.052))*plinth;
  float cap=arch*smoothstep(3.21,4.29,y)*(.55+.45*saturate(N.y+.26));
  float border=1.-smoothstep(.004,.158,edge+jitter*2.4);
  float bed=smoothstep(.32,.74,.55*pocket+.45*a+.10*(b-.5));
  float trail=saturate(.25+wall*.44+soil*.32+plinth*.22+.32*bed);
  float damp=saturate(.32*wall+.37*plinth+.26*soil+.32*bed+.11*(b-.5));
  float growth=floorMask*(.54*border+.22*wall+.15*plinth+.16*soil+.22*crack+.31*bed*damp)*trail+
   side*(.12*foot+.11*contact+.28*ledge+.10*saturate(N.y)*foot+.64*cap+.13*seam+.36*bed*foot+.18*bed*arch);
  growth+=.12*plinth*foot+.04*wall*(1.-smoothstep(.06,.4,y));
  // Grass reaches the stone lip from the two shoulders of the path.
  float shoulder=smoothstep(.21,1.52,x+.27*(b-.5));
  float reach=z+.39*(a-.5)+.24*(b-.5)+.114*(c-.5)+.06*(d-.5);
  float entry=(1.-smoothstep(.02,2.49,reach))*(1.-smoothstep(.07,.36,y));
  float hem=1.-smoothstep(-.07,.25+.49*shoulder,reach);
  growth+=entry*(.10+.33*shoulder+.17*bed+.19*border+.16*crack)+.41*hem*(1.-smoothstep(.07,.36,y));
  float garden=.54+(lobes-.535)*.69+.49*(cloud-.5)+.14*(d-.5)+growth*_Growth;
  float moss=smoothstep(1.075,1.24,garden)*saturate(2.*_Growth);
  float lichen=smoothstep(.93,1.16,garden)*saturate(2.*_Growth);
  float band=abs(x-1.3435);
  float filigree=stroke(band-.032*abs(sin(z*18.48)),.0032,aa)*.68;
  filigree+=stroke(length(float2(band,abs(frac(z/.34+.25)-.5)*.34))-.01,.003,aa);
  float diamond=abs(frac(z/.34+.5)-.5)*.16+band;
  filigree+=.94*stroke(diamond-.071,.004,aa)+.85*stroke(band-.086,.0035,aa);
  float motif=(1.-smoothstep(.09,.096+aa,band))*floorMask*(.19+.81*saturate(filigree));
  float u=lerp(abs(dz),abs(x-1.92),step(abs(N.x),abs(N.z)));
  float h=min(y-.456,2.057-y);
  float shaft=(1.-smoothstep(.31,.36,pier))*step(.0,h);
  float frame=stroke(u-.125,.003,aa)*smoothstep(.0,.056,h);
  float2 leaf=float2(u-.047,h-.133);
  float2 st=float2(.84*leaf.x-.55*leaf.y,.55*leaf.x+.84*leaf.y);
  float petal=abs(st.x)/.024+pow(abs(st.y)/.081,1.63);
  float emblem=stroke(petal-1.,.103,aa*37.)+.38*(1.-smoothstep(.65,1.,petal));
  float etch=max(motif,shaft*max(frame,emblem));
  float ambient=saturate(.26*contact+.12*wall*foot+.15*ledge+.13*plinth*foot+.18*lichen);
  float3 stone=float3(.535,.482,.404)*(1.+dust+floorMask*(tile-.5)*.188);
  stone*=(1.-.53*crack)*(1.-.42*seam-.14*bevel)*(1.-.49*etch)*(1.-.22*lichen);
  stone+=.058*worn;
  stone=lerp(stone,float3(.144,.104,.062),saturate(.24*lichen+.13*contact+.11*ledge));
  float3 brass=lerp(float3(.25,.123,.045),float3(.68,.446,.192),saturate(.57+1.6*rock+.38*g+cloud*.33));
  float3 col=lerp(stone,brass,_Trim);
  float3 turf=lerp(float3(.024,.050,.007),float3(.184,.275,.049),saturate(-.25+.29*b+.46*c+.75*d+1.34*g+.54*rock));
  turf*=.84+.43*d+.22*rock+.15*saturate(N.y);
  moss*=1.-.48*_Trim;
  float grassMix=saturate(entry*(.42+.40*shoulder)+hem*.22);
  turf*=lerp(float3(1,1,1),float3(.61,.71,.72),grassMix);
  col=lerp(col,turf,moss);
  // Only the walkable lip of the bridge meets the meadow. The parapets stay stone.
  float deck=1.-smoothstep(.018,.083,abs(y));
  float verge=smoothstep(.34,1.72,x);
  float brokenEdge=(a-.5)*.48+(b-.5)*.33+(c-.5)*.21+(d-.5)*.105+.09*g;
  float advance=z+brokenEdge*smoothstep(.015,.35,z);
  float bank=deck*(1.-smoothstep(.055+.42*verge,.58+.94*verge,advance-.16*bevel));
  float3 bankAlbedo=0.;
  float4 roadPaint=0.;
  [branch] if(z<2.25 && abs(y)<.085){
   // Grass UV0 is the terrain's local XZ, and both meshes share the same world scale.
   float2 grassUV=i.w.xz*_BankGrass_ST.xy+_BankGrass_ST.zw;
   bankAlbedo=SAMPLE_TEXTURE2D_GRAD(_BankGrass,sampler_BankGrass,grassUV,
                       dx.xz*_BankGrass_ST.xy,dy.xz*_BankGrass_ST.xy).rgb*_BankTint.rgb;
   // Continue the final UV row of the approach across the first course of paving.
   float2 trailUV=float2(-P.x*1.0291,-21.690296-z*1.06);
   float exposed=smoothstep(.09,.95,advance+.18*verge-.11*bevel);
   roadPaint=paintTrail(trailUV,0.);
   roadPaint.a*=deck*(1.-exposed);
  }
  float relief=(.0034*rock+.00135*g-.0034*crack-.005*bevel-.004*seam-.0018*etch)*(1.-.77*_Trim);
  relief+=(.0085+.0035*g+.0028*d)*moss;
  float3 tx=cross(dy,N),ty=cross(N,dx);
  float det=dot(dx,tx);
  float3 gradient=(tx*ddx(relief)+ty*ddy(relief))*sign(det)/max(abs(det),1.e-8);
  N=normalize(N-clamp(gradient,-.81,.81)*_Relief);
  N=normalize(lerp(N,float3(0.,1.,0.),bank));
  InputData inp=(InputData)0;
  inp.positionWS=i.w;inp.normalWS=N;inp.viewDirectionWS=GetWorldSpaceNormalizeViewDir(i.w);
  inp.shadowCoord=TransformWorldToShadowCoord(i.w);inp.bakedGI=SampleSH(N);
  inp.normalizedScreenSpaceUV=GetNormalizedScreenSpaceUV(i.p);inp.shadowMask=1.;
  SurfaceData surf=(SurfaceData)0;
  surf.albedo=max(.002,col)*(1.-ambient*.65);surf.metallic=.56*_Trim*(1.-moss);surf.specular=.04;
  surf.smoothness=lerp(.29+.12*rock+.22*_Trim,.12,moss);surf.normalTS=float3(0,0,1);
  surf.occlusion=1.-ambient*.62;surf.alpha=1.;
  surf.albedo=lerp(surf.albedo,bankAlbedo,bank);
  surf.metallic*=1.-bank;
  surf.smoothness=lerp(surf.smoothness,.15,bank);
  surf.occlusion=lerp(surf.occlusion,1.,bank);
  float3 lit=UniversalFragmentPBR(inp,surf).rgb;
  lit=lit/(1.+max(0.,lit-.68)*.91);
  // Blend with the actual ground only over the short span where it supports the deck.
  // Keep depth writes and full opacity on the over-water section and vertical arch faces.
  float through=bank*(1.-smoothstep(.15,.74,z+.40*brokenEdge*smoothstep(.03,.35,z)));
  half alpha=1.-through*(1.-roadPaint.a);
  float3 result=MixFog(lit,i.fog)*(1.-through);
  [branch] if(roadPaint.a>.0){
   Light sun=GetMainLight(inp.shadowCoord);
   float3 trailLight=.46+.65*sun.color*saturate(sun.direction.y)*sun.shadowAttenuation;
   result=lerp(result,MixFog(roadPaint.rgb*trailLight,i.fog),roadPaint.a);
  }
  return half4(result,alpha);
 }
 ENDHLSL
 }
 UsePass "Universal Render Pipeline/Lit/ShadowCaster"
 UsePass "Universal Render Pipeline/Lit/DepthOnly"
 }
}
