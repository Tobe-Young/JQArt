Shader "Demigod/Alpine/Dusk"
{
    Properties {
        _Field ("Village light field", 2D) = "black" {}
        _Grain ("Surface detail", 2D) = "gray" {}
    }
    SubShader
    {
        Tags {"RenderPipeline"="UniversalPipeline" "RenderType"="Opaque"}
        Pass
        {
            Cull Off
            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma target 3.0
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            TEXTURE2D(_Field); SAMPLER(sampler_Field);
            TEXTURE2D(_Grain); SAMPLER(sampler_Grain);
            struct V {float4 p:POSITION; float3 n:NORMAL;float4 c:COLOR; float2 uv:TEXCOORD0;};
            struct F {float4 p:SV_POSITION; float3 ws:TEXCOORD0; float3 n:TEXCOORD1; half4 c:COLOR; float2 uv:TEXCOORD2;};
            F vert(V v)
            {
                F o;
                o.ws=TransformObjectToWorld(v.p.xyz);
                o.p=TransformWorldToHClip(o.ws);
                o.n=TransformObjectToWorldNormal(v.n);
                o.c=v.c;
                o.uv=v.uv;
                return o;
            }
            half4 frag(F i) : SV_Target
            {
                float3 p=i.ws;
                float3 view=_WorldSpaceCameraPos-p;
                float d=length(view);
                view/=max(.01,d);
                float3 n=normalize(i.n);
                n*=dot(n,view)<0?-1:1;
                int k=int(i.c.a*255+.5);
                float2 atlasUV=p.xz/220+.5;
                half4 field=SAMPLE_TEXTURE2D(_Field,sampler_Field,atlasUV);
                if(max(abs(p.x),abs(p.z))>109)field=0;
                float2 plan=abs(n.y)>.61?p.xz:float2(abs(n.x)>abs(n.z)?p.z:p.x,p.y);
                half4 tex=SAMPLE_TEXTURE2D(_Grain,sampler_Grain,plan*.11);
                half detail=tex.g-.5;
                half grit=tex.r-.5;
                half3 base=i.c.rgb*i.c.rgb;
                half3 color;
                half ndl=saturate(dot(n,normalize(float3(-.6,.72,-.35))));
                half3 cool=half3(.055,.082,.15)+half3(.043,.083,.115)*max(0,n.y)+half3(.048,.074,.083)*ndl;
                half3 warmth=half3(1,.43,.13);
                float delta=p.y-(field.g*48-8);
                half lit=field.r*2.7/(1+.063*delta*delta);
                half3 local=warmth*lit;
                float mist=smoothstep(45.,260.,d);
                if(k==8)
                {
                    // Snow adheres to ledges, with dark exposed rock on near-vertical slopes.
                    float2 face=float2(p.x+p.z*.38,p.y*.78+.18*p.x);
                    half micro=SAMPLE_TEXTURE2D(_Grain,sampler_Grain,face*.009).g;
                    half drift=SAMPLE_TEXTURE2D(_Grain,sampler_Grain,p.xz*.019).g;
                    half slope=n.y+(micro-.48)*.52+detail*.38+(drift-.52)*.48;
                    half ice=smoothstep(.27,.46,slope+.08*smoothstep(65.,140.,p.y));
                    half light=saturate(.18+ndl*.86+(drift-.5)*.31+detail*.23);
                    half3 rock=lerp(half3(.004,.009,.026),half3(.068,.115,.169),light*micro);
                    half3 frost=lerp(half3(.072,.144,.239),half3(.39,.59,.75),light*light);
                    color=lerp(rock,frost,ice)*(.95+detail*.66+grit*.11);
                    color=lerp(color,half3(.13,.27,.42),.157*smoothstep(145.,480.,d));
                }
                else if(k==7)
                {
                    color=base*1.68*(1+detail*.24);
                }
                else if(k==11)
                {
                    float v=i.uv.y;
                    float blade=frac(v*9.2+.15*detail+i.uv.x*.42);
                    float width=(1-v)*(.88-.44*blade)+.19*detail;
                    width=min(width,v*18.);
                    clip(width-abs(i.uv.x));
                    color=half3(.004,.012,.023)+half3(.09,.145,.19)*smoothstep(.36,.76,blade+detail*.37);
                }
                else if(k==9 || k==1)
                {
                    half road=k==9?field.a:0;
                    half wash=k==9?1-field.b*.84:1;
                    half grain=1+detail*.19+grit*.089;
                    half3 shade=k==9?half3(.86,.96,1):base;
                    shade*=1-road*.59;
                    if(k==9)
                    {
                        float cz=p.z;
                        float center=6.5*sin((cz+5)*.105)+3.3*sin(cz*.161-1)+1.8;
                        float slope=.6825*cos((cz+5)*.105)+.5313*cos(cz*.161-1);
                        float across=abs(p.x-center)*rsqrt(1+slope*slope);
                        float track=smoothstep(.44,.14,abs(across-1.31)+.11*detail)*road;
                        shade*=1.0-.18*track;
                    }
                    color=shade*grain*(cool*wash+local*(1.07-.27*field.b));
                    color+=shade*half3(.04,.053,.085)*smoothstep(.91,.99,tex.r);
                    if(k==9)
                        color+=road*warmth*lit*.41;
                }
                else
                {
                    half grain=.96+detail*.47+grit*.13;
                    if(k==2)
                    {
                        float2 grainUV=plan*float2(.09,1.2);
                        half veins=SAMPLE_TEXTURE2D(_Grain,sampler_Grain,grainUV).g;
                        grain*=.76+.46*veins+.12*smoothstep(.01,.045,frac(plan.y*4.2));
                    }
                    if(k==3)
                    {
                        float2 block=plan*float2(1.67,3.86);
                        block.x+=floor(block.y)*.5;
                        grain*=.73+.25*smoothstep(.014,.06,min(frac(block.x),frac(block.y)));
                    }
                    if(k==4 || k==2 || k==3)
                        local+=warmth*.052*max(0.,1.-field.b*.43);
                    color=base*grain*(cool+local*(.72+.28*ndl));
                    if(k==6)color+=half3(.16,.14,.09)*pow(1-abs(dot(n,view)),3);
                }
                if(k!=8)
                    color=lerp(color,half3(.14,.26,.4),mist*(k==7?.13:k==11?.16:.27));
                return half4(color,1);
            }
            ENDHLSL
        }
    }
}