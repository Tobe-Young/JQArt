Shader "NZ/Scarlet Ground Impact"
{
 Properties {
    _Pulse ("Life",Range(0,1))=.39
    _PassId ("Layer",Float)=0
    _Reach ("Pounce",Float)=0
 }
 SubShader{
  Tags { "RenderPipeline"="UniversalPipeline" "RenderType"="Transparent" "Queue"="Transparent+23" "DisableBatching"="True" }
  Pass{
   Tags { "LightMode"="SRPDefaultUnlit" }
   Cull Back ZWrite Off ZTest LEqual Blend One OneMinusSrcAlpha
   HLSLPROGRAM
   #pragma vertex vert
   #pragma fragment frag
   #pragma target 3.5
   #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
   CBUFFER_START(UnityPerMaterial)
    float _Pulse,_PassId,_Reach;
   CBUFFER_END
   struct V{float3 p:POSITION;float3 n:NORMAL;};
   struct O{float4 c:SV_POSITION;float3 q:TEXCOORD0;float4 a:TEXCOORD1;float3 ws:TEXCOORD2;float3 normal:TEXCOORD3;};
   float seed(float n){return frac(52.9821289*frac(.06711056*n+frac(n*.0238197)*.57889));}
   float hsh(float2 p){float3 v=frac(p.xyx*float3(.1031,.1030,.0973));v+=dot(v,v.yzx+33.33);return frac((v.x+v.y)*v.z);}
   float N(float2 p){
       float2 i=floor(p),f=frac(p);f=f*f*(3-2*f);
       return lerp(lerp(hsh(i),hsh(i+float2(1,0)),f.x),lerp(hsh(i+float2(0,1)),hsh(i+1),f.x),f.y);
   }
   float fb(float2 p){
       float2x2 m=float2x2(1.6,-1.29,1.29,1.6);
       float v=.51*N(p);p=mul(m,p)+1.37;
       v+=.26*N(p);p=mul(m,p)+3.18;
       v+=.15*N(p);p=mul(m,p)+.381;
       return v+.08*N(p);
   }
   O vert(V v){
       O o;
       float t=saturate(_Pulse);
       float3 p=v.p;
       o.a=0;o.q=p;
       float3 n=v.n;
       if(_PassId<.5){o.q=p*2.42;}
       else if(_PassId<2.5){
           bool dust=_PassId<1.5;
           float2 grid=dust?float2(4,4):float2(12,8);
           float2 ix=floor((p.xz+.5)*grid);
           float3 center=float3((ix.x+.5)/grid.x-.5,0,(ix.y+.5)/grid.y-.5);
           float3 u=(p-center)/(dust?.085:.034);
           float j=ix.x+ix.y*grid.x;
           float k=seed(j*5+35),h=seed(j*17+319),r=seed(j*19+25),k2=seed(j*11+423);
           float theta=2.399963*j+.63*k+_Reach*.63;
           float3 dir=float3(cos(theta),0,sin(theta));
           float3 side=float3(-dir.z,0,dir.x);
           o.q=u;
           if(dust){
               float L=saturate(t*1.13-.086*k2);
               float spread=1-pow(1-L,4.25);
               float inner=step(11.5,j);
               float d=(.045+.279*spread)*(.83+.22*k)*(1-inner*.62);
               float extent=(.155+.045*r)*(.27+.83*spread)*(.98-.15*L);
               float high=extent*(.38+.22*h+.095*inner)*(1-.42*_Reach);
               p=dir*(d+u.x*extent*.79)+side*(u.z*extent);
               p.y=high*(.19+.5*L+.36*r+u.y);
               p.y=max(.001,p.y);
               p.z+=_Reach*.038*spread;
               o.a=float4(h,k,inner,r);
               n=normalize(dir*u.x+side*u.z+float3(0,u.y,0));
           }else{
               float L=saturate(t*1.12-.145*k);
               float hot=step(.42,r);
               float reach=.19+.32*k2;
               float d=.049+(.155+.845*L*(2-L))*reach*.81;
               float grav=(.062+.256*h)*(1-.39*_Reach);
               float life=saturate(L*(1.14+.86*k2));
               float launch=.016+grav*2.91*life*(1-life);
               float3 velocity=normalize(dir*(.94-.45*L)+float3(0,grav*4.0*(1-2*life),0));
               float3 crossaxis=cross(velocity,side);
               float spin=j+L*7;
               float radius=lerp(.0027+.0067*k2,.00065+.00145*k2,hot);
               float len=lerp(radius*1.38,(.018+.064*k)*pow(1-life,2)+.0013,hot);
               float sn=sin(spin),cs=cos(spin);
               float3 piece=(crossaxis*(u.x*cs+u.y*sn)*.64+side*(u.y*cs-u.x*sn))*radius+velocity*(u.z*len);
               p=dir*d+float3(0,launch,0)+piece;
               p.y=max(.001,p.y);
               o.a=float4(h,k,life,hot);
           }
       }else{
           // Backlit wisps on the cast. Mesh is a closed ellipsoid.
           float2 grid=float2(4,4);
           float2 ix=floor((p.xz+.5)*grid);
           float3 center=float3((ix.x+.5)*.25-.5,0,(ix.y+.5)*.25-.5);
           float3 u=(p-center)/.085;
           float j=ix.x+ix.y*4;
           float k=seed(j*8+47),h=seed(j*59+11);
           float a=j*2.39996+t*.146;
           float radius=.185+.13*k;
           float3 dir=float3(cos(a),sin(a),0);
           float travel=frac(t*2.63+h);
           p=dir*radius;
           p.z=-.031-travel*.23;
           p.y+=.035+travel*.105;
           p+=u*float3(.101,.184,.146)*(.66+.53*k);
           p.y+=.039*sin(16*t+6*h);
           o.a=float4(h,k,travel,j);o.q=u;n=u;
       }
       o.ws=TransformObjectToWorld(p);o.normal=TransformObjectToWorldNormal(n);o.c=TransformWorldToHClip(o.ws);return o;
   }
   half4 frag(O i):SV_Target{
       float t=saturate(_Pulse);
       float3 c=0;
       float alpha=0;
       float fade=1-smoothstep(.58,1,t);
       float3 ivory=lerp(float3(2.69,1.68,1.35),float3(2.71,.421,.334),_Reach);
       float3 red=lerp(float3(1.57,.101,.073),float3(1.62,.003,.021),_Reach);
       float3 n=normalize(i.normal);
       float3 v=GetWorldSpaceNormalizeViewDir(i.ws);
       if(_PassId<.5){
           float2 p=i.q.xz;
           float tex=fb(6*p+2);
           float grain=N(47*p+tex*1.2);
           float r=length(p)+.11*(tex-.5)+.041*(grain-.5);
           float reach=.29+.76*(1-pow(1-t,6));
           float cloud=1-smoothstep(reach*.5,reach+.062,r);
           float floorGlow=exp2(-3.68*r*r);
           float flash=(1-smoothstep(.04,.42,t))*cloud;
           float pinch=saturate(1-abs(p.y-.10)*1.03);
           float warp=p.x+.017*(tex-.5)+.015*(grain-.5)-.095*sin(2.7*p.y+.43);
           float lane=warp/(.225+.083*p.y);
           float digit=clamp(floor(lane+.5),-2,2);
           float dist=abs(lane-digit)*.21;
           float lengthwise=p.y+.061*digit*digit+.18*(tex-.52);
           float gate=smoothstep(-.62,-.29,lengthwise)*(1-smoothstep(.81,.96,lengthwise))*cloud;
           float etched=exp2(-2580*dist*dist)*gate*pinch;
           float bright=exp2(-16093*dist*dist)*gate*pow(pinch,.4);
           float split=abs(sin((atan2(p.y,p.x)+.41*tex+.17*grain)*7.0+4.1*tex));
           float crack=(1-smoothstep(.021,.121,split))*cloud*saturate(1.2-r)*smoothstep(.2,.66,t);
           c=(red*(.31*cloud*floorGlow+1.74*etched+crack*.52)+ivory*(bright*.89+flash*(.52+floorGlow)*(.53+tex)))*fade;
           float smoke=cloud*floorGlow*tex;
           alpha=saturate(.73*smoke+.75*etched+.9*flash+.34*crack)*fade;
       }else if(_PassId<1.5 || _PassId>2.5){
           float2 q=(i.q.xz+float2(.48,-.18)*i.q.y)*1.31+float2(i.a.x,i.a.y)*23;
           q.y+=.84*t-.93*i.q.y;
           float d=fb(q*1.25+float2(0,-t*1.7));
           float detail=fb(q*3.52+float2(d*2,-t*2.3));
           float surface=saturate(dot(n,v));
           float ridge=saturate(1.21*surface+.76*d+.44*detail-.83);
           ridge*=ridge*(3-2*ridge);
           if(_PassId>2.5){
               float life=smoothstep(.015,.135,t)*(1-smoothstep(.66,.99,t));
               float breath=sin(3.14159*i.a.z);
               float hot=life*breath*ridge*saturate(.12+detail)*(.42+.45*_Reach)*smoothstep(.26,.72,detail);
               c=red*hot*(.22+.69*d)*float3(1,.31,.38);
               alpha=.12*hot;
           }else{
               float life=smoothstep(.001,.134,t)*fade;
               float spark=1-smoothstep(.07,.465,t);
               float dark=saturate((t-.27)*2.18-.3*i.a.z);
               float thick=life*ridge*(.51+.73*detail)*saturate(1.72*detail+.15*d-.25)*(.81-.15*_Reach);
               float3 steam=lerp(float3(.88,.436,.335),float3(.106,.033,.05),dark);
               steam=lerp(steam,float3(.632,.006,.021),.84*_Reach);
               float3 radiance=lerp(steam,ivory,spark*(.48+.43*d));
               c=(radiance*(.52+detail*.84)+red*(.095*d+.22*i.a.z))*thick;
               alpha=saturate(thick*.87);
           }
       }else{
           float live=(1-smoothstep(.52,1,i.a.z))*smoothstep(.01,.095,t);
           float fire=i.a.w;
           float spec=saturate(dot(n,normalize(float3(.71,.83,.36))));
           c=lerp(float3(.061,.036,.045)+float3(.22,.108,.083)*spec*spec,ivory*(.14+.58*i.a.y)+red*.64,fire)*live;
           alpha=live;
       }
       #ifdef UNITY_COLORSPACE_GAMMA
       c=LinearToSRGB(max(0,c));
       #endif
       return half4(c,alpha);
   }
   ENDHLSL
  }
 }
}