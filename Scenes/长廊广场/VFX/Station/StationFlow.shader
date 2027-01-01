Shader "Plaza/Station Flow"
{
    Properties
    {
        [NoScaleOffset] _Conduits("Pipe emission",2D)="black"{}
        [HDR] _Tint("Light tint",Color)=(1,1,1,1)
        _Intensity("Brightness",Range(0,3))=1
        _Rate("Speed",Range(0,3))=1
        _Offset("Cycle offset",Range(0,1))=0
    }
    SubShader
    {
        Tags { "RenderPipeline"="UniversalPipeline" "RenderType"="Transparent" "Queue"="Transparent+42" "DisableBatching"="True" "IgnoreProjector"="True" }
        Pass
        {
            Tags { "LightMode"="SRPDefaultUnlit" }
            ZTest LEqual ZWrite Off Cull Off Blend One OneMinusSrcAlpha ColorMask RGB
            HLSLPROGRAM
            #pragma target 3.0
            #pragma vertex Vert
            #pragma fragment Frag
            #pragma multi_compile_instancing
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            TEXTURE2D(_Conduits); SAMPLER(sampler_Conduits);
            CBUFFER_START(UnityPerMaterial)
                half4 _Tint;
                float _Rate, _Offset, _Intensity;
            CBUFFER_END
            struct Vertex {
                float4 pos : POSITION;
                float2 uv : TEXCOORD0;
                float2 part : TEXCOORD1;
                float2 motion : TEXCOORD2;
                float2 size : TEXCOORD3;
                half4 tint : COLOR;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };
            struct Varying {
                float4 pos : SV_POSITION;
                float4 data : TEXCOORD0;
                half3 light : TEXCOORD1;
                UNITY_VERTEX_OUTPUT_STEREO
            };
            #define ROUNDTRIP 6.28318530718
            float2 rot(float2 p,float a){
                float s,c;sincos(a,s,c);return float2(c*p.x-s*p.y,s*p.x+c*p.y);
            }
            Varying Vert(Vertex v){
                Varying o;
                UNITY_SETUP_INSTANCE_ID(v);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);
                float k=round(v.part.x);
                float tt=frac(_Time.y*(_Rate/6.0)+_Offset);
                float f=frac(tt*v.motion.x+v.part.y);
                float a=tt*ROUNDTRIP;
                float3 p=v.pos.xyz;
                float2 card=0;
                float intensity=v.motion.y;
                if(k>=13){
                    f=k==15?tt*6:tt*v.motion.x-v.size.x;
                } else if(k==0 || k==12){
                    p.xz=rot(p.xz,a*v.motion.x);
                    f=v.size.x;
                } else if(k==5 || k==9) {
                    // Fixed mesh. Light travels along the projector or the frame.
                } else if(k==7 || k==8){
                    bool dotHead=k==8;
                    if(dotHead)p.xy-=v.uv*.01;
                    float r=dotHead?p.x:length(p.xz);
                    float u=dotHead?0:v.uv.x;
                    float ang=(f-.28*u)*ROUNDTRIP;
                    float s,c;sincos(ang,s,c);
                    float3 d=float3(c,0,s);
                    d.yz=rot(d.yz,v.size.x);
                    d.xz=rot(d.xz,v.size.y);
                    if(dotHead) {
                        card=v.uv*.047;
                        p=float3(0,p.y,0)+r*d;
                    } else {
                        float3 n=float3(0,cos(v.size.x),sin(v.size.x));
                        n.xz=rot(n.xz,v.size.y);
                        p=float3(0,p.y-v.uv.y*.013,0)+r*d+n*v.uv.y*(.017-.010*u);
                    }
                } else {
                    p.xy-=v.uv*v.size;
                    card=v.uv*v.size;
                    if(k==6 || k==10){
                        p.y+=f*v.tint.a;
                        p.xz=rot(p.xz,.28*f+.051*sin(ROUNDTRIP*f+v.part.y*17));
                        intensity*=smoothstep(0,.17,f)*(1-smoothstep(.62,1,f));
                        card*=.69+.31*sin(f*3.141593);
                    } else {
                        if(k>=2 && k<=4)p.y+=.022*sin(a*2);
                        intensity*=.91+.09*sin(a*3);
                        f=tt;
                    }
                }
                float3 ws=TransformObjectToWorld(p);
                float scale=length(TransformObjectToWorldDir(float3(1,0,0),false));
                ws+=(UNITY_MATRIX_V[0].xyz*card.x+UNITY_MATRIX_V[1].xyz*card.y)*scale;
                o.pos=TransformWorldToHClip(ws);
                if(k==13 || k==14){
                    // Bias only the close-fitting light layer in clip space.
                    #if UNITY_REVERSED_Z
                        o.pos.z+=.000002;
                    #else
                        o.pos.z-=.000002;
                    #endif
                }
                o.data=float4(v.uv,k,f);
                o.light=v.tint.rgb*_Tint.rgb*(intensity*_Intensity);
                if(k==13 || k==14){
                    float3 normal=TransformObjectToWorldNormal(float3(v.part.y,v.motion.y,v.size.y));
                    float3 view=GetWorldSpaceNormalizeViewDir(ws);
                    o.light=half3(saturate(abs(dot(normal,view))),saturate(dot(normal,half3(.25,.91,-.32))),0);
                }
                return o;
            }
            half plusDist(half2 q,half span,half bar){
                q=abs(q);
                return max(max(q.x,q.y)-span,min(q.x,q.y)-bar);
            }
            half4 Frag(Varying i):SV_Target {
                float2 q=i.data.xy;
                float k=i.data.z, f=i.data.w;
                half3 col=i.light;
                half power=1;
                half x=abs(q.y);
                half r2=dot(q,q);
                half feather=max(.009h,(half)fwidth(q.x)*.67h);
                if(k>12.5){
                    // Scalar distance is continuous through the bends and around the back seam.
                    float s=frac((k>14.5?f-3*q.x:f)+.194)-.194;
                    half head=exp2(-245*s*s);
                    half trail=smoothstep(-.126,.018,s)*exp2(-5.7h*max(s,0))*(1-smoothstep(.65,.8,s));
                    if(k>14.5){
                        half flare=saturate(1-x);
                        return half4(col*(.08h+1.25h*head+.82h*trail)*flare*flare,0);
                    }
                    half mask=SAMPLE_TEXTURE2D(_Conduits,sampler_Conduits,q).g;
                    half cover=smoothstep(.014h,.49h,mask)*saturate(_Intensity*2);
                    half n=saturate(i.light.x);
                    half strip=exp2(-34*(1-n));
                    half side=exp2(-17*n);
                    half shine=pow(saturate(i.light.y),6);
                    half spark=exp2(-1580*(s-.168)*(s-.168));
                    half3 wave=half3(.003h,.073h,.14h)*(.6h+n)+half3(.0h,.22h,.15h)*(strip+.8h*side+shine);
                    wave+=half3(.014h,1.22h,.67h)*(trail+.28h*spark)*(.2h+.92h*n);
                    wave+=half3(.66h,1.62h,1.39h)*head*(.35h+n*.66h+shine*.46h);
                    wave+=half3(.11h,.09h,.136h)*strip*(.4h+2.4h*trail);
                    return half4(_Tint.rgb*wave*cover*_Intensity,cover);
                } else if(k<.5){
                    half endFade=f>.98?1:saturate(10*min(q.x,1-q.x));
                    power=(.92h*(1-smoothstep(.04h,.34h,x))+.27h*saturate(1-x))*endFade;
                } else if(k<1.5 || (k>3.5 && k<4.5)){
                    power=saturate(1-r2);
                    power=power*power*exp2(-5.7h*r2);
                } else if(k<2.5){
                    half d=plusDist(q,.525h,.174h);
                    half fill=1-smoothstep(-feather,feather,d);
                    half rim=1-smoothstep(.018h,.026h+feather,abs(d));
                    half scan=saturate(1-abs(q.y-(frac(f*3)*1.6-.8))*7);
                    half lines=.855h+.145h*sin(q.y*103-f*ROUNDTRIP*8);
                    col=col*((.88h+.26h*q.y+scan*.68h)*lines*fill+.45h*exp2(-16*abs(d)))+col.g*half3(.48h,1,.89h)*(rim+.48h*fill*scan);
                    col*=saturate((1-r2)*4);
                } else if(k<3.5){
                    half r=sqrt(r2);
                    half edge=1-smoothstep(.005h,.012h+feather,abs(r-.69h));
                    half tick=1-smoothstep(.008h,.018h+feather,abs(r-.79h));
                    float2 v=rot(q,ROUNDTRIP*f);
                    half w=min(abs(v.x),abs(v.y));
                    half gate=smoothstep(.08,.14,w);
                    half pin=(1-smoothstep(.015,.025+feather,w))*(1-smoothstep(.027,.038+feather,abs(r-.791)));
                    power=.73h*edge*gate+1.28h*tick*smoothstep(.41,.44,w)+1.44h*pin;
                } else if(k<5.5){
                    half y=q.y*.5+.5;
                    half beam=pow(abs(sin((q.x*12-f)*3.14159)),12);
                    half pulse=saturate(1-abs(y-f)*12);
                    power=(.23h+beam*.58h+pulse*.48h)*saturate(1-y*y)*saturate((1-y)*3);
                } else if(k<6.5){
                    power=saturate(1-r2);power*=power;
                } else if(k<7.5){
                    power=(1-q.x)*(1-q.x)*(.32h*saturate(1-x)+1.6h*exp2(-22*x*x));
                } else if(k<8.5){
                    power=(exp2(-6*r2)+2.5h*exp2(-42*r2))*saturate((1-r2)*4);
                    col+=half3(.5h,.48h,.36h)*col.b*saturate(1-14*r2);
                } else if(k<9.5){
                    half u=frac(q.x-f);
                    half v=1-u;v*=v;v*=v;
                    power=(.2h+v*1.6h)*(.3h*saturate(1-x)+exp2(-27*x*x))*saturate(min(q.x,1-q.x)*11);
                } else if(k<10.5){
                    half d=plusDist(q,.584h,.175h);
                    power=(1-smoothstep(-feather,feather,d)+.25h*exp2(-14*abs(d)))*saturate(4.0h*(.88-r2));
                } else if(k<11.5){
                    half r=sqrt(r2);
                    half shell=exp2(-44*abs(r-.816h))+.55h*exp2(-15*abs(r-.79h));
                    half beam=exp2(-69*abs(q.y-frac(f*3)*1.64+.82));
                    power=(.78h*shell+.48h*beam*saturate((.815-r)*17))*saturate((1-r)*9);
                } else power=saturate(1-x)*saturate(1-x);
                return half4(col*power,0);
            }
            ENDHLSL
        }
    }
    Fallback Off
}
