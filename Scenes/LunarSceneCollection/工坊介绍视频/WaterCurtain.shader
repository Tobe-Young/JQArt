Shader "ArtCourtyard/Workshop Water Curtain"
{
 Properties
 {
   [MainTexture][NoScaleOffset] _BaseMap("Film or cover",2D)="black"{}
   [Normal][NoScaleOffset] _Ripples("Water normal",2D)="bump"{}
   [HDR] _Foam("Foam",Color)=(0.62,0.94,1,1)
   _Speed("Current", Range(-2,2))=1
   _Ripple("Refraction", Range(0,2))=1
   _Power("Brightness", Range(0,3))=1
   _Offset("Phase",Float)=0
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
   #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
   TEXTURE2D(_BaseMap); SAMPLER(sampler_BaseMap);
   TEXTURE2D(_Ripples); SAMPLER(sampler_Ripples);
   CBUFFER_START(UnityPerMaterial)
    float4 _Foam;
    float _Speed, _Ripple, _Power, _Offset;
   CBUFFER_END
   struct Attributes
   {
     float4 positionOS:POSITION;
     float2 uv:TEXCOORD0;
     UNITY_VERTEX_INPUT_INSTANCE_ID
   };
   struct Varyings
   {
     float4 positionCS:SV_POSITION;
     float2 xy:TEXCOORD0;
     UNITY_VERTEX_OUTPUT_STEREO
   };
   Varyings vert(Attributes v)
   {
     Varyings o;
     UNITY_SETUP_INSTANCE_ID(v);
     UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);
     // Only the light sheet moves. The entrance trigger stays fixed.
     float3 ws=TransformObjectToWorld(v.positionOS.xyz);
     ws.y+=.041*sin(_Time.y*1.36+_Offset);
     o.positionCS=TransformWorldToHClip(ws);
     o.xy=(v.uv-.5)*2.70*float2(1.26,1.);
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
   // The full 16:9 frame sits inside the oval. Only its outer wash bends
   // with the current, keeping captions straight and the subject in proportion.
   half3 film(float2 p,float aa,float t)
   {
     float2 uv=.5+p*float2(.48,.85333333);
     float lod=clamp(log2(aa*360.),0.,6.);
     float2 edge=abs(uv-.5);
     float outside=max(edge.x,edge.y);
     UNITY_BRANCH if(outside<=.487)
       return SAMPLE_TEXTURE2D_LOD(_BaseMap,sampler_BaseMap,uv,lod).rgb;

     // Use the colors of the current frame to fill the curved top and bottom.
     // Sample a narrow band inside the frame instead of mirroring the text.
     float2 wash=flow(p*.48+float2(.055*t,-.061*t),clamp(lod,1.,4.));
     float k=smoothstep(.487,.655,outside);
     float2 band=clamp(uv,.017,.983)+wash*.014*k;
     float2 axis=(edge.x>edge.y?float2(0,1):float2(1,0));
     float2 spread=axis*(.012+.07*k);
     half3 a=SAMPLE_TEXTURE2D_LOD(_BaseMap,sampler_BaseMap,saturate(band-spread),lod+1.).rgb;
     half3 b=SAMPLE_TEXTURE2D_LOD(_BaseMap,sampler_BaseMap,saturate(band+spread),lod+1.).rgb;
     half3 c=SAMPLE_TEXTURE2D_LOD(_BaseMap,sampler_BaseMap,saturate(uv),lod).rgb;
     // Fade highlights into a translucent-looking current before they can streak.
     half3 tint=(a+b)*.5;
     tint=tint/(1.+12.*tint);
     half3 water=float3(.009,.034,.047)+tint*.48
                +_Foam.rgb*(.025+.096*abs(wash.y)+.043*abs(wash.x));
     half3 border=lerp(c,tint,smoothstep(.487,.539,outside));
     return lerp(border,water,k);
   }
   half4 frag(Varyings i):SV_Target
   {
     UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(i);
     float2 p=i.xy;
     float aa=max(.0002,length(fwidth(p))*.72);
     float t=_Time.y*_Speed+_Offset;
     float mip=clamp(log2(aa*231),0,5);
     float3 cyan=_Foam.rgb;

     // A slightly full ellipse, with no straight sides or corner seams.
     float2 q=p/float2(1.26,1.);
     float2 q2=q*q;
     float r2=q2.x+q2.y;
     float r=sqrt(r2-.44*q2.x*q2.y/max(.00001,r2));
     UNITY_BRANCH if(r<.625) return half4(film(p,aa,t)*.995,.995);
     clip(1.32-r);
     float a=atan2(q.y,q.x+1.e-6);
     float u=a*.15915494;
     float2 dir=normalize(p+float2(.00001,0));
     float2 broad=flow(float2(u+t*.045,r*.88-t*.052),mip);
     float2 curl=flow(float2(u*3+t*.209+r*.37,r*3.5+broad.x*.13-t*.12),mip+1.0);
     float2 fine=flow(float2(u*7+t*.59+curl.x*.024,r*8.1+curl.y*.16-t*.22),mip+2.1);
     float eddy=sin(a*5+t*2.28+.8*sin(3*a+t));
     float swell=sin(3*a+t*1.1)*.013+sin(7*a+t*3.2)*.009;
     float d=r-.996+swell+broad.x*.035+curl.y*.019+fine.x*.012;
     float surge=.5+.5*sin(a*4+t*1.75+broad.x*.74+sin(3*a+t*1.3)*1.2);
     float width=.041+.044*surge+.012*eddy+.018*broad.y+.01*curl.x;
     float rel=d/max(.041,width);

     float soft=exp(-abs(d)*12.8);
     float aura=exp(-abs(d)*7.5)*(1.-smoothstep(1.13,1.32,r));
     float flank=1-smoothstep(.8,1.38,abs(rel));
     float face=1-smoothstep(-.064,.047,d);
     // Displace the reflected edge but keep details and captions steady.
     float2 refr=soft*(float2(curl.y,broad.x)*.028+dir*(.028+fine.x*.05));
     float3 scene=film(p+refr*_Ripple*smoothstep(.82,.98,r),aa,t);
     float haze=smoothstep(.76,1.,r);
     float3 through=scene*lerp(float3(1.,1.,1.),float3(.49,.95,1.05),haze)
                  +cyan*(.122*haze*haze);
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
     return half4(lerp(scene*.995,rgb,smoothstep(.625,.74,r))*(1.-smoothstep(1.145,1.315,r)),opacity);
   }
   ENDHLSL
  }
 }
}
