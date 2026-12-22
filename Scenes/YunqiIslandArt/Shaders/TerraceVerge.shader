Shader "Yunqi/TerraceVerge" {
Properties{
 _BaseMap("Mineral veins",2D)="white"{}
 _BaseColor("White marble",Color)=(.76,.756,.741,1)
 _Smoothness("Polish",Range(0,1))=.39
 _Growth("Edge moss",Range(0,1.5))=1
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
   half _Smoothness,_Relief,_Growth;
  CBUFFER_END
  struct V{float3 p:POSITION;float3 n:NORMAL;float2 uv:TEXCOORD0;};
  struct F{float4 p:SV_POSITION;float3 w:TEXCOORD0;float3 n:TEXCOORD1;float2 uv:TEXCOORD2;float fog:TEXCOORD3;float3 cell:TEXCOORD4;float3 local:TEXCOORD5;};
  F vert(V i){
   F o;o.w=TransformObjectToWorld(i.p);o.p=TransformWorldToHClip(o.w);o.n=TransformObjectToWorldNormal(i.n);
   o.local=i.p;o.cell=float3(.5,.5,0);o.uv=i.uv*.295;
   if(i.uv.x>95.){
    float n=floor(i.uv.x);
    float2 d=float2(cos(n*4.63),sin(n*4.63));
    o.uv=float2(dot(i.p.xz,d),dot(i.p.xz,float2(-d.y,d.x)))*.276+d*7.27;
    o.cell=float3((frac(i.uv.x)-.015)/.97,i.uv.y,.03*sin(n*154.874));
   }
   o.fog=ComputeFogFactor(o.p.z);return o;
  }

  float speck(float2 p){
    float3 a=frac(p.xyx*float3(.1031,.1030,.0973));
    a+=dot(a,a.yzx+33.33);
    return frac((a.x+a.y)*a.z);
  }
  float tufts(float2 p){
    float2 n=floor(p),s=frac(p);
    s=s*s*(3.-2.*s);
    return lerp(lerp(speck(n),speck(n+float2(1,0)),s.x),lerp(speck(n+float2(0,1)),speck(n+1.),s.x),s.y);
  }
  half4 frag(F i):SV_Target{
   float2 q=i.uv;
   float vein=SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,q).r;
   float dust=SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,q*4.34).g;
   float fleck=SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,q*21.4).r;
   float2 dist=min(i.cell.xy,1.-i.cell.xy);
   float edge=min(dist.x,dist.y*2.);
   float bevel=1.-smoothstep(.0,.014,edge);

   // Signed clearance from the two curved grass shoulders, the ramp and the end faces.
   float x=abs(i.local.x),z=i.local.z;
   float flare=max(0.,x-5.);
   float curve=4.5+.00562*flare*flare;
   float apron=5.+.24*max(0.,z-4.5);
   float corner=length(float2(max(0.,apron-x),max(0.,curve-z)));
   float shore=min(6.-z,corner);
   shore=min(shore,16.-x+.72*(1.-smoothstep(-2.6,3.1,z)));
   float walkway=1.-smoothstep(.32,1.67,x);
   float2 pos=i.local.xz+i.local.y*float2(.78,1.25);
   float clump=tufts(pos*1.37+5.61);
   float lobe=tufts(pos*3.77+clump*.71);
   float mid=tufts(pos*11.33+.41*lobe);
   float small=tufts(pos*32.86+.5*mid);
   float grain=tufts(pos*96.5+.78*small);
   float scatter=.39*(clump-.5)+.32*(lobe-.5)+.25*(mid-.5)+.16*(small-.5)+.093*(grain-.5);
   float joint=1.-smoothstep(.003,.109,edge+.049*(mid-.5));
   float wall=1.-smoothstep(.01,.30,i.n.y);
   float reach=shore-.32*joint-.09*wall-.12*(x>14.5?1.:0.);
   float fringe=.355+.21*(clump-.5)+scatter*2.37-reach-.39*walkway;
   float mask=saturate(_Growth)*(1.-smoothstep(1.03,1.76,shore))*smoothstep(2.48,3.57,z);
   float moss=smoothstep(-.057,.073,fringe+(_Growth-1.)*.45)*mask;
   float damp=smoothstep(-.32,.15,fringe)*mask;
   float h=.002*(vein+.28*dust+.13*fleck)-bevel*.0019;
   h+=moss*(.0075+.0045*mid+.005*small+.0027*grain);
   float3 n=normalize(i.n),dx=ddx(i.w),dy=ddy(i.w);
   float3 a=cross(dy,n),b=cross(n,dx);
   float det=dot(dx,a);
   float3 grad=(a*ddx(h)+b*ddy(h))*sign(det)/max(abs(det),.00000001);
   n=normalize(n-grad*_Relief);
   float shade=1.+.63*(vein-.278)+.27*(dust-.278)+.16*(fleck-.278)+i.cell.z;
   float3 albedo=_BaseColor.rgb*shade*(1.-.14*bevel);
   float polished=saturate(_Smoothness+(.28-dust)*.47+(.28-vein)*.31-.09*bevel);
   float hue=saturate(-.45+.51*clump+.63*mid+.61*small+.34*grain);
   float3 carpet=lerp(float3(.019,.041,.006),float3(.133,.212,.034),hue);
   carpet*=.67+.45*grain+.26*small;
   carpet*=1.-.38*wall-.18*joint;
   albedo=lerp(albedo,float3(.177,.181,.065),damp*.46);
   albedo=lerp(albedo,carpet,moss);
   polished=lerp(polished,.12,moss);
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
