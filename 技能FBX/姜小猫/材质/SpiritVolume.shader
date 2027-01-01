Shader "NZ/Spirit Paw Volume URP"
{
    Properties
    {
        _Pulse ("Life", Range(0,1)) = 0.42
        _Part ("Part", Float) = 0
        [HideInInspector] _Cull ("Cull",Float) = 2
        [HideInInspector] _ZWrite ("Depth",Float) = 1
        _Rail ("Trajectory index", Float) = -1
        [NoScaleOffset] _Rails ("Motion field", 2D) = "black" {}
    }
    SubShader
    {
        Tags { "RenderPipeline"="UniversalPipeline" "RenderType"="Transparent" "Queue"="Transparent+10" "DisableBatching"="True" }
        Pass
        {
            Tags { "LightMode"="SRPDefaultUnlit" }
            Blend One OneMinusSrcAlpha
            ZWrite [_ZWrite] ZTest LEqual Cull [_Cull]
            HLSLPROGRAM
            #pragma target 3.5
            #pragma vertex vert
            #pragma fragment frag
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            CBUFFER_START(UnityPerMaterial)
                float _Pulse,_Part,_Rail;
            CBUFFER_END
            TEXTURE2D(_Rails); SAMPLER(sampler_Rails);
            struct Attributes { float3 pos : POSITION; float3 norm : NORMAL; };
            struct Varyings { float4 pos : SV_POSITION; float3 ws : TEXCOORD0; half3 norm : TEXCOORD1; float3 q : TEXCOORD2; };
            float3 getRail(float u,float k)
            {
                return SAMPLE_TEXTURE2D_LOD(_Rails,sampler_Rails,float2((u*96+.5)/97.,(floor(_Rail+.5)*3+k+.5)/768.),0).xyz;
            }
            Varyings vert(Attributes v)
            {
                Varyings o;
                float3 p=v.pos;
                float3 n=v.norm;
                o.q=p;
                if(_Part>6.5)p+=normalize(n)*.122;
                else if(_Part>2.5 && _Rail>=0)
                {
                    float t=saturate(_Pulse);
                    float u=saturate(.5-p.z);
                    float3 c=getRail(u,0), x=getRail(u,1), y=getRail(u,2);
                    float ramp=sin(3.1415926*u);
                    float fac=pow(max(.0005,ramp),.7);
                    if(_Part<3.5){
                        float f=(t*1.65-u)/.65;
                        fac*=.03+smoothstep(0,.14,f)*(1-smoothstep(.20,.98,f));
                    }else if(_Part<4.5){
                        fac=max(.001,min(u*1.6,(1-u)*2.6));
                        
                    }else if(_Part<5.5){
                        fac*=.99-u*.72;
                        c+=u*(x*sin(u*10-t*18)+y*cos(u*7-t*29))*.42;
                    }else fac=1;
                    p=c+(x*v.pos.x+y*v.pos.y)*fac;
                    n=normalize(x*v.pos.x/dot(x,x)+y*v.pos.y/dot(y,y)+1e-7);
                    o.q=float3(u,v.pos.x,v.pos.y);
                }
                o.ws=TransformObjectToWorld(p);
                o.pos=TransformWorldToHClip(o.ws);
                o.norm=TransformObjectToWorldNormal(n);
                return o;
            }
            half4 frag(Varyings i):SV_Target
            {
                float t=saturate(_Pulse);
                float life=smoothstep(0,.135,t)*(1-smoothstep(.68,1,t));
                float3 v=GetWorldSpaceNormalizeViewDir(i.ws);
                float3 n=normalize(i.norm);
                float fri=saturate(1-dot(n,v)), rim=pow(fri,2.15);
                float3 light=normalize(float3(-.52,.8,.55));
                float l=saturate(.42+.56*dot(n,light));
                float spec=pow(saturate(dot(n,normalize(v+light+.0001))),27);
                float3 q=i.q;
                float3 col=0;
                float a=life;
                if(_Part>6.5){
                    float glow=saturate(-dot(n,v));
                    float e=glow*glow*glow*life*.61;
                    return half4(float3(1.0,.009,.048)*e,.1*e);
                }
                if(_Part<2.5)
                {
                    float st=q.z*6+t*4;
                    float eddy=sin(q.x*9+2*sin(st+q.y*6))*sin(8*q.y+st+1.5*cos(q.x*12+t*8));
                    float vein=pow(saturate(.5+.5*eddy),4.);
                    float heat=l*l+.14*vein;
                    float3 body=lerp(float3(.046,.0002,.007),float3(.69,.0015,.018),heat)+float3(.33,.008,.026)*vein;
                    float3 pad=lerp(float3(.74,.008,.032),float3(1.56,.105,.095),heat);
                    float3 fang=lerp(float3(.41,.004,.028),float3(1.35,.116,.127),l*l);
                    col=_Part<.5?body:(_Part<1.5?pad:fang);
                    col+=float3(1.42,.33,.24)*spec*(_Part>1.5?.78:.49);
                    col+=float3(1.28,.019,.061)*pow(fri,1.77)+float3(2.66,1.83,1.77)*pow(fri,3.91);
                    if(_Part>1.5)col+=float3(.83,.69,.64)*pow(l,4);
                    a=smoothstep(.09,.61,life);
                }
                else
                {
                    float u=q.x;
                    float swirl=.5+.5*sin(17*u-13*t+q.y*5+sin(12*u+q.z*8-5*t));
                    float cut=(t*1.65-u)/.65;
                    float z=smoothstep(.005,.089,cut)*(1-smoothstep(.21,.98,cut));
                    float hot=.38*l+.24*swirl+.38*spec;
                    col=lerp(float3(.41,.002,.021),float3(1.79,.043,.052),hot)+float3(2.34,.85,.72)*rim;
                    if(_Part<3.5){
                        a*=z*(.39+.36*swirl);
                        col+=float3(1.3,.66,.52)*pow(saturate(1-abs(cut-.18)*3),3);
                    }
                    else if(_Part<4.5){
                        a*=.91;
                        col+=float3(1.2,.31,.21)*(.26+.8*u);
                    }
                    else if(_Part<5.5){
                        a*=(1-u*u)*(.39+.25*swirl);
                        col+=float3(.6,.023,.04)*swirl;
                    }
                    else { a*=.63+.25*swirl; }
                }
                clip(a-.032);
                #ifdef UNITY_COLORSPACE_GAMMA
                col=LinearToSRGB(max(0,col));
                #endif
                return half4(col*a,a);
            }
            ENDHLSL
        }
    }
}