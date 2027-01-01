Shader "NZ/Ember Familiar"
{
 Properties {
    _Pulse ("Life",Range(0,1))=.49
    _Part ("Form",Float)=0
    [HideInInspector]_Cull ("Cull",Float)=2
    [HideInInspector]_Depth ("Depth",Float)=1
 }
 SubShader{
  Tags { "RenderPipeline"="UniversalPipeline" "RenderType"="Transparent" "Queue"="Transparent+10" "DisableBatching"="True" }
  Pass{
   Tags { "LightMode"="SRPDefaultUnlit" }
   Cull [_Cull] ZWrite [_Depth] ZTest LEqual Blend One OneMinusSrcAlpha
   HLSLPROGRAM
   #pragma vertex vert
   #pragma fragment frag
   #pragma target 3.5
   #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
   CBUFFER_START(UnityPerMaterial)
     float _Part, _Pulse, _Depth, _Cull;
   CBUFFER_END
   struct V {float3 p:POSITION;float3 n:NORMAL;};
   struct O {float4 c:SV_POSITION;float3 p:TEXCOORD0;float3 n:TEXCOORD1;float3 ws:TEXCOORD2;};
   float hash(float2 p){float3 h=frac(p.xyx*float3(.1031,.1030,.0973));h+=dot(h,h.yzx+33.33);return frac((h.x+h.y)*h.z);}
   float noise(float2 p){
       float2 i=floor(p),f=frac(p);f=f*f*(3-2*f);
       return lerp(lerp(hash(i),hash(i+float2(1,0)),f.x),lerp(hash(i+float2(0,1)),hash(i+1),f.x),f.y);
   }
   O vert(V i){
       O o; o.p=i.p;float3 p=i.p;
       float t=saturate(_Pulse);
       if(_Part>=6){
           float plume=.078+.005*sin(9*p.z+3*sin(14*p.x+t*8)+t*11);
           if(_Part>6.5&&_Part<7.5)plume*=1.35;
           p+=normalize(i.n)*plume;
       }
       o.ws=TransformObjectToWorld(p);
       o.n=TransformObjectToWorldNormal(i.n);
       o.c=TransformWorldToHClip(o.ws);
       return o;
   }
   half4 frag(O i):SV_Target{
       float t=saturate(_Pulse);
       float life=smoothstep(.01,.12,t)*(1-smoothstep(.825,.956,t));
       float3 v=GetWorldSpaceNormalizeViewDir(i.ws);
       float3 n=normalize(i.n);
       float nv=dot(n,v);
       float edge=saturate(1-nv);
       float3 q=i.p;
       float2 st=float2(q.x+.39*q.y+.16*q.z,-q.z-.52*q.y);st.x+=.031*sin(st.y*8+q.x*11);
       float a=noise(st*6+float2(.4,-t*1.5));
       float b=noise(1.4*st*9+2.8*a+float2(-.8,-t*1.8));
       float stripe=noise(float2(st.x*160+7*a+.64*b,st.y*31-t*10));
       float streak=noise(float2(st.x*72+5.6*a,st.y*23-t*7));
       float heat=.46*a+.24*b+.20*streak+.10*stripe;
       float light=saturate(.51+dot(n,normalize(float3(-.4,.73,.43)))*.45);
       float shape=pow(saturate(edge+(stripe-.5)*.106),1.56);
       float luster=pow(saturate(dot(n,normalize(v+float3(-.41,.60,.57)))),15);
       if(abs(_Part-4)<.2||_Part>7.5)life*=(1-smoothstep(.52,1.97,q.y+.17*(heat-.5)))*(1-smoothstep(.8,.914,t));
       if(_Part>=6){
           float glow=pow(saturate(-nv),2.4)*life*(.18+heat*.22);
           return half4(float3(1.49,.024,.033)*glow,.056*glow);
       }
       float3 col;
       float w=.12+.88*light;
       float3 pearl=float3(2.65,1.88,1.48);
       if(_Part<1.5||_Part>3.5){
           float emb=.23*w+heat*.5+.075*luster;
           float reach=step(4.5,_Part);
           col=float3(.059,.00059,.006)+float3(.51,.011,.012)*emb*emb;
           col+=float3(.58,.03,.018)*pow(heat,3.72)*(.45+light);
           col*=lerp(float3(.87,.91,.89),float3(1.74,.28,.76),reach);
           col+=float3(.37,.026,.023)*luster;
           col+=float3(1.17,.173,.082)*shape*(.5+.85*heat);
           col+=pearl*pow(saturate(edge*1.075+(stripe-.5)*.063),3.94);
           if(_Part>4.5)col=col*float3(1.14,.38,.58)+float3(.54,.001,.022)*heat*heat+pearl*pow(edge,4.35);
       }else if(_Part<2.5){
           col=lerp(float3(.6,.019,.016),float3(1.68,.259,.191),saturate(.81*heat+.33*w));
           col+=float3(.87,.206,.152)*b*b+pearl*pow(edge,2.3);
       }else{
           col=lerp(float3(.29,.003,.015),float3(1.13,.144,.12),light*light);
           col+=float3(1.22,.61,.40)*shape+pearl*(.42*luster+pow(edge,2.65));
       }
       float alpha=smoothstep(.11,.78,life);
       float glow=smoothstep(.81,.91,t);
       col+=float3(1.03,.25,.115)*glow;
       if(abs(_Part-4)<.2){
           col+=float3(1.11,.17,.085)*smoothstep(.22,1.68,q.y);
           alpha=life*.976;
       }
       else if(t>.81){
           float burn=saturate((t-.826)*8.3);
           float limit=.89-.78*burn;
           col+=float3(1.88,.76,.54)*(smoothstep(limit-.14,limit,heat));
           clip(limit-heat);
       }
       clip(alpha-.003);
       #ifdef UNITY_COLORSPACE_GAMMA
       col=LinearToSRGB(max(0,col));
       #endif
       return half4(col*alpha,alpha);
   }
   ENDHLSL
  }
 }
}