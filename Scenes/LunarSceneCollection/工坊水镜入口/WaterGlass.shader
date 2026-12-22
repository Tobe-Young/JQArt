Shader "ArtCourtyard/Workshop Water Mirror"
{
 Properties
 {
   [MainTexture][NoScaleOffset] _Interior("Workshop RGB + depth atlas",2D)="gray"{}
   [Normal][NoScaleOffset] _Ripples("Water normal",2D)="bump"{}
   [HDR] _Foam("Foam",Color)=(0.62,0.94,1,1)
   _Speed("Current", Range(-2,2))=1
   _Depth("Parallax", Range(0,0.15))=0.115
   _Softness("Softness", Range(0,5))=1.8
   _Ripple("Refraction", Range(0,2))=1
   _Power("Brightness", Range(0,3))=1
   _Offset("Phase",Float)=0
   [Toggle(_POOL)] _Ground("Floor ripple",Float)=0
 }
 SubShader
 {
  Tags { "Queue"="Transparent+15" "RenderPipeline"="UniversalPipeline" "RenderType"="Transparent" "DisableBatching"="True" }
  Pass
  {
   Name "Flow"
   Tags { "LightMode"="SRPDefaultUnlit" }
   Cull Off ZWrite Off ZTest LEqual
   Blend One OneMinusSrcAlpha
   HLSLPROGRAM
   #pragma target 3.5
   #pragma vertex vert
   #pragma fragment frag
   #pragma multi_compile_instancing
   #pragma shader_feature_local_fragment _POOL
   #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
   TEXTURE2D(_Interior); SAMPLER(sampler_Interior);
   TEXTURE2D(_Ripples); SAMPLER(sampler_Ripples);
   CBUFFER_START(UnityPerMaterial)
    float4 _Foam;
    float _Speed, _Depth, _Softness, _Ripple, _Power, _Offset, _Ground;
   CBUFFER_END
   struct Attributes
   {
     float4 positionOS:POSITION;
     UNITY_VERTEX_INPUT_INSTANCE_ID
   };
   struct Varyings
   {
     float4 positionCS:SV_POSITION;
     float2 xy:TEXCOORD0;
     float3 look:TEXCOORD1;
     UNITY_VERTEX_OUTPUT_STEREO
   };
   Varyings vert(Attributes v)
   {
     Varyings o;
     UNITY_SETUP_INSTANCE_ID(v);
     UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);
     o.positionCS=TransformObjectToHClip(v.positionOS.xyz);
     o.xy=(v.positionOS.xy-float2(0,.5))*2.66;
     float3 cam=GetCameraPositionWS()-TransformObjectToWorld(float3(0,.5,0));
     float3 right=TransformObjectToWorldDir(float3(1,0,0));
     float3 up=TransformObjectToWorldDir(float3(0,1,0));
     o.look=float3(dot(cam,right),dot(cam,up),dot(cam,cross(up,right)));
     return o;
   }
   float2 flow(float2 uv,float mip)
   {
     return UnpackNormal(SAMPLE_TEXTURE2D_LOD(_Ripples,sampler_Ripples,uv,mip)).xy*5.2;
   }
   float2 hash2(float2 p)
   {
     float3 p3=frac(p.xyx*float3(.1031,.1030,.0973));
     p3+=dot(p3,p3.yzx+33.33);
     return frac((p3.xx+p3.yz)*p3.zy);
   }
   // Advect tiny independent droplets around the perimeter. Work in cyclic angular cells.
   float drops(float angle,float radius,float t,float k,float aa)
   {
     float2 p=float2((angle+t)*k,radius*k*.153);
     float2 cell=floor(p);
     cell.x-=floor(cell.x/k)*k;
     float2 rand=hash2(cell);
     float2 q=frac(p)-.18-.64*rand;
     q.y+=.095*sin(24*rand.x+_Time.y*1.8);
     float scale=lerp(.022,.129,rand.y*rand.y);
     float width=max(.017,aa*.12*k);
     float d=length(q*float2(.74,1.07));
     return (1-smoothstep(max(0.,scale-width),scale+width,d))*saturate(scale/width)
          *smoothstep(.23,.95,rand.x)*(.65+.35*sin(_Time.y*2.+31*rand.y));
   }
   // Atlas of nine off-axis renders. Each ray crosses the same physical opening.
   // RGB is the lit scene. Alpha is 1 - distanceToDoor / eyeDepth.
   float4 frameAt(float2 p, float2 tile, float lod)
   {
     float guard=exp2(lod)*1.45;
     float2 pixel=clamp(336.+p*(336./1.32),guard,672.-guard);
     return SAMPLE_TEXTURE2D_LOD(_Interior,sampler_Interior,(16.+tile*672.+pixel)/2048.,lod);
   }
   float4 projectFrame(float index,float2 p,float2 eye,float lod,out float quality)
   {
     float row=floor(index*(1./3.)+.0001);
     float2 tile=float2(index-row*3.,row);
     float2 delta=float2((index-4.)*.4,0.)-eye;
     // Vertical baselines have no adjacent camera. A low-frequency depth estimate
     // keeps edges continuous when looking up or down or leaning into the opening.
     float softZ=frameAt(p+delta*.54,tile,4.15).a;
     float guide=lerp(.55,softZ,.54);
     p.y=max(p.y+delta.y*guide,-1.047);
     delta.y=0.;
     // Iterate along this ray in the source depth, then measure its reprojection error.
     float z0=frameAt(p+delta*guide,tile,1.55).a;
     float z1=frameAt(p+delta*z0,tile,.77).a;
     float z2=frameAt(p+delta*z1,tile,0.).a;
     float4 hit=frameAt(p+delta*z2,tile,lod);
     float error=abs(hit.a-z2)*length(delta);
     quality=1./(1.+error*error*9500.);
     return hit;
   }
   float3 roomRay(float2 p,float3 cam,float lod)
   {
     float3 direction=normalize(cam);
     float gain=clamp(_Depth/.115,0.,1.29);
     float converge=clamp(5.1/(abs(cam.z)+.74)-1.,-.267,.402);
     float2 ray=(direction.xy*float2(1.86,1.34)-p*converge)*gain;
     ray=clamp(ray,float2(-1.6,-.375),float2(1.6,.375));
     float index=4.+ray.x*2.5;
     float lower=min(7.,floor(index));
     float f=index-lower;
     float leftQ,rightQ;
     float4 left=projectFrame(lower,p,ray,lod,leftQ);
     float4 right=projectFrame(lower+1.,p,ray,lod,rightQ);
     float edge=smoothstep(.022,.097,abs(left.a-right.a));
     // Prefer the visible (closer) surface when only one camera sees its silhouette.
     float nearWeight=lerp(1.,.087,edge);
     float a=(1.-f)*leftQ*(left.a>right.a?nearWeight:1.);
     float b=f*rightQ*(right.a>left.a?nearWeight:1.);
     return (left.rgb*a+right.rgb*b)/max(.000001,a+b);
   }
   half4 frag(Varyings i):SV_Target
   {
     UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(i);
     float2 p=i.xy;
     float r=length(p);
     float aa=max(.0002,length(fwidth(p))*.72);
     float t=_Time.y*_Speed+_Offset;
     float mip=clamp(log2(aa*231),0,5);
     float3 look=normalize(i.look);
     float3 cyan=_Foam.rgb;
     #ifdef _POOL
       float2 water=flow(p*.53+float2(.07*t,.13*t),mip);
       float dist=length(p+water*.041);
       float wav=sin(dist*38.-t*3.8+water.y*1.8);
       float glare=pow(saturate(wav*.5+.5),6)*exp(-dist*3.1);
       float glow=exp(-dist*dist*5.1);
       float3 color=cyan*(glare*.5+glow*.31+glow*abs(water.y)*.29);
       return half4(color*_Power*(1-smoothstep(.8,1.3,r)),glow*.1);
     #else
       clip(1.32-r);
       float a=atan2(p.y,p.x+1.e-6);
       float u=a*.15915494;
       float2 dir=p/max(.003,r);
       float2 broad=flow(float2(u+t*.045,r*.88-t*.052),mip);
       float2 curl=flow(float2(u*3+t*.209+r*.37,r*3.5+broad.x*.13-t*.12),mip+1.0);
       float2 fine=flow(float2(u*7+t*.59+curl.x*.024,r*8.1+curl.y*.16-t*.22),mip+2.1);
       float eddy=sin(a*5+t*2.28+.8*sin(3*a+t));
       float swell=sin(3*a+t*1.1)*.013+sin(7*a+t*3.2)*.009;
       float d=r-.996+swell+broad.x*.035+curl.y*.019+fine.x*.012;
       float surge=.5+.5*sin(a*4+t*1.75+broad.x*.74+sin(3*a+t*1.3)*1.2);
       float width=.048+.056*surge+.012*eddy+.018*broad.y+.01*curl.x;
       float rel=d/max(.041,width);

       float soft=exp(-abs(d)*12.8);
       float aura=exp(-abs(d)*7.5)*(1.-smoothstep(1.13,1.32,r));
       float flank=1-smoothstep(.8,1.38,abs(rel));
       float face=1-smoothstep(-.064,.047,d);
       float fresnel=pow(1.-saturate(abs(look.z)),2.);
       // Refract a stable view inside the portal. Distant parts move more than the floor.
       float2 wave=flow(p*.255+float2(.054*t,-.042*t),mip)
                 +.45*flow(p*.56+float2(-.052*t,-.081*t),mip);
       float2 refr=wave*.0035+soft*(float2(curl.y,broad.x)*.018+dir*(.021+fine.x*.03));
       float blur=clamp(max(_Softness-1.03+.5*soft+fresnel,log2(aa*182.)),.05,3.5);
       float3 scene=roomRay(p+refr*(2.24*_Ripple),i.look,blur);
       float haze=smoothstep(.37,1.,r);
       float3 through=scene*1.03*lerp(float3(.93,1.01,1.01),float3(.53,.94,1.1),haze)
                    +float3(.003,.016,.027)+cyan*(.09*haze*haze+.12*fresnel);
       // Successive sheets of water travel at different angular velocities.
       float bands=d*133+1.46*curl.x+2.83*broad.y+2.1*eddy+fine.y*.54;
       float strands=.5+.5*cos(bands+.6*sin(a*14+t*6.1));
       float spec=pow(strands,5)*(.19+1.32*saturate(fine.y+.33+curl.x));
       float caustic=1.-smoothstep(.04,.46,abs(.78*curl.x+fine.y*.49+broad.y*.61+sin(bands*.64)*.49));
       float inner=1.-smoothstep(.0,.22+aa*10,abs(abs(rel)-.84));
       float glint=pow(saturate(.5+.5*cos(a*8+t*3.3+curl.y)),5.);
       float ribbons=exp(-abs(rel)*1.95)*pow(saturate(.5+.5*sin(bands*1.45+fine.x)),8.);
       float sideArc=d+.106+.024*sin(a*4+t*2.48)+.013*curl.x;
       float arc=(1-smoothstep(.0,.005+aa,abs(sideArc)))*smoothstep(-.2,.52,eddy);
       float3 glass=float3(.006,.078,.123)+cyan*(.052+spec*.35+caustic*.36+glint*.16)
                                 +float3(.74,.95,1.)*(spec*.5+pow(caustic,5)*.44);
       float3 glow=cyan*(soft*.19+aura*.085+inner*(.27+.50*glint)+ribbons*1.28+arc*.55);
       // Narrow, detached sheets and a travelling caustic run along the outside of the current.
       float swept=sin(a*3.+t*1.4+curl.x*.6);
       float sheet=d-.068-.057*swept-.017*curl.y-.008*fine.x;
       float lineA=(1.-smoothstep(.0,.012+aa,abs(sheet)))*smoothstep(-.36,.88,eddy);
       float lineB=(1.-smoothstep(.0,.006+aa,abs(sheet-.02-.018*eddy)))*smoothstep(-.25,.6,swept);
       glow+=cyan*(.83*lineA+.74*lineB);
       float sparkle=pow(saturate(.5+.5*sin(5*a+t*2.62+broad.x)),22.);
       glow+=float3(1.,.98,.88)*sparkle*soft*(.25+spec*.63);
       float sparks=drops(u,r,t*.046,113.,aa)+drops(u,r,t*.063,193.,aa);
       sparks*=smoothstep(.78,.97,r)*(1-smoothstep(1.04,1.275,r))*(.53+.57*surge);
       float opacity=max(face*.995,flank*.96);
       float3 rgb=lerp(through*face,glass*(.61+.47*surge),flank)*opacity+glow*_Power+sparks*float3(2.6,3.5,3.8)*_Power;
       return half4(rgb*(1.-smoothstep(1.145,1.315,r)),opacity);
     #endif
   }
   ENDHLSL
  }
 }
}
