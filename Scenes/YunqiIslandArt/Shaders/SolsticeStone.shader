Shader "Yunqi/SolsticeStone" {
Properties{
 _Mode("Floor / shaft / arch",Float)=0
 _BaseMap("Mineral / height / grain",2D)="white"{}
 _BaseColor("Chalk colour",Color)=(.76,.756,.741,1)
 _Smoothness("Polish",Range(0,1))=.39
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
   half _Smoothness,_Relief;float _Mode;
  CBUFFER_END
  struct V{float3 p:POSITION;float3 n:NORMAL;float2 uv:TEXCOORD0;};
  struct F{float4 p:SV_POSITION;float3 w:TEXCOORD0;float3 n:TEXCOORD1;float2 uv:TEXCOORD2;float fog:TEXCOORD3;};
  F vert(V i){
   F o;o.w=TransformObjectToWorld(i.p);o.p=TransformWorldToHClip(o.w);o.n=TransformObjectToWorldNormal(i.n);o.uv=i.uv;
   o.fog=ComputeFogFactor(o.p.z);return o;
  }
  float3 mineral(float3 p,float3 w){
   return SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,p.zy).rgb*w.x+
          SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,p.xz).rgb*w.y+
          SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,p.xy).rgb*w.z;
  }
  half4 frag(F i):SV_Target{
   float3 n=normalize(i.n),dx=ddx(i.w),dy=ddy(i.w);
   float3 w=pow(abs(n),4.);w/=dot(w,float3(1,1,1));
   float3 q=i.w*.39;
   float3 rock=mineral(q,w);
   float3 grit=mineral(q*4.73+float3(.17,.29,.11),w);
   float3 patina=mineral(q*float3(.39,.35,.44)+.42,w);
   float noise=(rock.r-.48)*.64+(patina.b-.45)*.26+(grit.g-.48)*.35+(rock.b-.48)*.37;
   float broad=(patina.r-.486)*.7+(rock.r-.49)*.62;
   float chip=(grit.g-.48)*.032+(rock.g-.48)*.054;
   float3 p=i.w;
   float2 xz=p.xz-float2(1,34);
   float r=length(xz);
   float az=atan2(xz.y,xz.x+.00001)/6.2831853;
   float2 xy=p.xy-float2(1,24.90);
   float theta=atan2(xy.y,xy.x+.00001);
   if(theta<-.3)theta+=6.2831853;
   float arc=length(xy);
   chip+=.075*(rock.b-.49)+.038*(rock.r-.5);
   float d=4.,m=-1.,var=0.,rim=0.,age=0.;
   if(_Mode<.5){
    float row=clamp(floor((16.46-p.y)/.18),0.,3.);
    if(abs(n.y)<.5) row=clamp(round((r-8.2)/.6),0.,3.);
    float cnt=row<.5?20.:row==1.?32.:row==2.?36.:40.;
    // Keep one tint per slab. Integer coordinates are the actual radial joints.
    float cell=az*cnt+row*.316;
    float panel=floor(cell);
    panel-=cnt*step(.5*cnt,panel);
    float sides=abs(frac(cell+.5)-.5)*6.2831853*r/cnt;
    float ds=abs(r-3.54);
    d=min(ds,r>3.54?sides:8.)+chip*.86;
    var=step(3.54,r)*(frac(sin(panel+row*32.)*3711.3)-.5);
    float endR=8.2+.6*row;
    float upper=16.38-.18*row;
    rim=abs(n.y)>.6?abs(r-endR+.012):abs(p.y-upper);
    float base=abs(n.y)>.6 ? r-endR+.60 : p.y-upper+.18;
    age=.15+.42*exp(-abs(base)*13.)*step(.5,row)+.39*exp(-abs(d)*9.);
    m=-.49+.56*smoothstep(6.68,8.73,r)+.39*age+.14*sin(az*75.39822369+row*1.45)+.13*cos(az*31.41592654)+.25*step(2.7,row);
    m+=.13*exp(-abs(base)*12.)+.14*broad;if(r<6.7)m=-2.;if(p.y>17.){m=-2.;d=4.;age=.0;rim=1.;}
   }else if(_Mode<1.5){
    float shaft=step(25.,i.uv.y);
    float a=atan2(n.z,n.x+.00001);
    float e=min(i.uv.x,i.uv.y-shaft*32.);
    float flute=pow(saturate(.5+.5*cos(a*12.)),5.);
    age=shaft*(.36*exp(-abs(e)*4.)+.27*flute)+.18;
    float ground=16.45;
    if(p.x>10.)ground=15.46;
    if(p.x<-8.)ground=14.65;
    m=.25-1.28*max(0.,p.y-ground)+.14*max(0.,n.y)+.13*sin(p.x*3.+p.z*2.1)+.35*broad;
    if(p.y>20.)m=-.26+.34*max(0.,n.y)+.10*sin(p.x*5.);
    if(p.y<14.)m=-.24+.21*max(n.y,0.);
    if(p.y<15.2 && p.x>10.7 && p.z>34.){m+=.35;age+=.37;}
    if(shaft<.5 && p.y>17.75){
     float top=p.y>23.8?24.775:(p.y>22.?23.07:(p.y>20.3?21.78:18.38));
     float cut=abs(p.y-top+.195);
     age+=.48*exp(-cut*12.)+.12*max(0.,n.y);
     d=.67*cut+.022*(rock.b-.47);
     m+=.086+.13*max(n.y,0.);
    }
    age+=.12*abs(sin(a*6.))+.15*step(.78,n.y);
    rim=2.;
   }else{
    float stepAngle=theta<2.5 ? 131./7. : 26./2.;
    float a=(theta*57.29578+(theta<2.5?1.:-155.))/stepAngle;
    float b=abs(frac(a+.5)-.5)*stepAngle*.017453*arc;
    d=b+chip;
    rim=min(abs(arc-8.70),abs(arc-6.67));
    var=frac(sin(floor(a)+32.)*333.)-.5;
    float crown=smoothstep(8.18,8.7,arc);
    age=.31*exp(-abs(d)*8.)+.29*exp(-abs(arc-7.08)*7.)+.11;
    float vines=exp(-abs(theta-2.11)*5.1)+exp(-abs(theta-.32)*4.6)+.4*exp(-abs(theta-1.27)*9.);
    m=-.42+.54*crown+.48*vines+.24*age+.36*broad;
    if(abs(p.z-37.65)>1.3){m=-2.;age=.16;d=1.;rim=1.;}
   }
   float aa=clamp(.6*max(length(dx),length(dy)),.002,.08);
   float joint=1.-smoothstep(.008,.019+aa,d);
   float edge=1.-smoothstep(.012,.048+aa,d);
   float lip=1.-smoothstep(.004,.046+aa,abs(rim+chip));
   float grain=rock.b-.47;
   float moss=smoothstep(.445,.585,m+noise*.97+.21*joint);
   float pits=1.-smoothstep(.075,.41,rock.g);
   float stain=smoothstep(.247,.69,age+noise+.26*broad);
   float fleck=smoothstep(.084,.28,abs(grit.b-.5)+.26*abs(grain));
   float fault=abs(patina.r-.509+.052*(rock.r-.52)+.049*(rock.g-.5)+.009*(grit.g-.49));
   float cracks=(1.-smoothstep(.002,.006+min(.012,fwidth(fault)*.56),fault))*smoothstep(.04,.24,.6*noise+.67*age+.54*(grit.r-.31))*saturate(1.5-aa*13.);
   float abrasion=smoothstep(.21,.51,noise+.26*edge+.13*lip+.45*age);
   float3 base=_BaseColor.rgb*(.844+.226*noise+.21*grain+.175*var+.09*(grit.b-.46)+.214*broad);
   base=lerp(base,base*float3(.61,.63,.62),.48*abrasion+.51*cracks+.078*fleck);
   if(_Mode<.5){
     float footDist=min(length(p.xz-float2(-6.63,37.65)),length(p.xz-float2(8.63,37.65)));
     base*=.95-.135*smoothstep(6.,10.,r)-.16*(1.-smoothstep(1.2,2.43,footDist));
     base*=1.-.096*exp(-abs(r-8.24)*12.)-.145*exp(-abs(r-8.84)*12.)-.167*exp(-abs(r-9.44)*12.);
   }
   base=lerp(base,base*float3(.51,.47,.38),.7*stain);
   base*=1.-.24*pits-.073*age;
   base*=1.+.13*lip-.095*edge-.46*joint;
   float3 veg=lerp(float3(.044,.075,.012),float3(.31,.44,.051),saturate((grit.g*.48+rock.g*.59-.29)*1.98));
   base=lerp(base,veg*(1.-.25*joint),moss);
   float h=-.0014*cracks-.002*abrasion+.006*(rock.g+.17*grit.g+.10*grain)-.002*stain-.011*edge-.005*joint-.007*lip+moss*(.009+.017*grit.g);
   float3 u=cross(dy,n),v=cross(n,dx);
   float det=dot(dx,u);
   float3 grad=(u*ddx(h)+v*ddy(h))*sign(det)/max(abs(det),1.e-8);
   n=normalize(n-clamp(grad,-.82,.82)*_Relief);
   InputData inp=(InputData)0;
   inp.positionWS=p;inp.normalWS=n;inp.viewDirectionWS=GetWorldSpaceNormalizeViewDir(p);
   inp.shadowCoord=TransformWorldToShadowCoord(p);inp.bakedGI=SampleSH(n);
   inp.normalizedScreenSpaceUV=GetNormalizedScreenSpaceUV(i.p);
   inp.shadowMask=1.;
   SurfaceData surf=(SurfaceData)0;
   surf.albedo=base;surf.specular=.04;surf.smoothness=_Smoothness*(1.-.7*moss);surf.normalTS=float3(0,0,1);surf.occlusion=1.;surf.alpha=1.;
   float3 col=UniversalFragmentPBR(inp,surf).rgb;
   col=col*float3(1.016,.997,.997)+base*float3(.072,.048,.041);
   col=col/(1.+max(0.,col-.64)*.81);
   return half4(MixFog(col,i.fog),1);
  }

  ENDHLSL
 }
 UsePass "Universal Render Pipeline/Lit/ShadowCaster"
 UsePass "Universal Render Pipeline/Lit/DepthOnly"
}
}
