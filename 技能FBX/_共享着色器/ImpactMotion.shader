Shader "SkillFX/Impact Motion URP"
{
    Properties
    {
        [NoScaleOffset] _BaseMap ("Surface", 2D)="white"{}
        [NoScaleOffset] _Motion ("Animation data", 2D)="black"{}
        _Age ("Impact time (seconds)",Float)=0
        [HDR] _Tint ("Tint",Color)=(1,1,1,1)
        [HideInInspector] _Depth ("Depth", Float)=0
        [HideInInspector] _Dst ("Destination blend",Float)=10
    }
    SubShader
    {
        Tags { "RenderPipeline"="UniversalPipeline" "RenderType"="Transparent" "Queue"="Transparent+35" "DisableBatching"="True" }
        Pass
        {
            Tags { "LightMode"="SRPDefaultUnlit" }
            ZWrite [_Depth] ZTest LEqual Cull Off
            Blend One [_Dst]
            HLSLPROGRAM
            #pragma target 3.5
            #pragma vertex Vert
            #pragma fragment Frag
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            TEXTURE2D(_BaseMap); SAMPLER(sampler_BaseMap);
            TEXTURE2D_FLOAT(_Motion); SAMPLER(sampler_Motion);
            CBUFFER_START(UnityPerMaterial)
                float4 _Motion_TexelSize;
                float4 _Tint;
                float _Age, _Depth, _Dst;
            CBUFFER_END
            struct Input {
                float4 position : POSITION;
                float2 uv : TEXCOORD0;
                float2 texel : TEXCOORD1;
                float2 life : TEXCOORD2;
                float2 style : TEXCOORD3;
                half4 color : COLOR;
            };
            struct Output {
                float4 position : SV_POSITION;
                float3 uv : TEXCOORD0;
                half4 color : COLOR;
                half3 sphere : TEXCOORD1;
            };
            Output Vert(Input v) {
                Output o;
                float t=(_Age-v.life.x)/max(v.life.y,.0001);
                float2 addr=(v.texel+float2(saturate(t)*v.style.x,0)+.5)*_Motion_TexelSize.xy;
                // One bilinear fetch interpolates each vertex between consecutive samples.
                float4 samplePos=SAMPLE_TEXTURE2D_LOD(_Motion,sampler_Motion,addr,0);
                float3 pos=(t>=0 && t<1) ? samplePos.xyz : float3(0,0,0);
                o.position=TransformObjectToHClip(pos);
                float mode=v.style.y;
                bool fog=mode < -3.5;
                o.sphere=half3(v.uv, mode+(fog?5:2));
                o.uv=float3(v.uv, mode<0?(fog?-2:-1):mode);
                o.color=v.color*max(0,samplePos.w)*_Tint;
                return o;
            }
            half4 Frag(Output i) : SV_Target {
                half4 c=i.color;
                half type=i.uv.z;
                half4 tex=SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,i.uv.xy);
                if(type<-.5h){
                    half3 n=TransformObjectToWorldDir(i.sphere);
                    half3 eye=GetWorldToViewMatrix()[2].xyz;
                    half edge=dot(n,eye);
                    edge*=edge;
                    if(type< -1.5h) {
                        half dust=saturate(tex.g*2.35h+.18h);
                        c*=edge*edge*dust;
                    } else {
                        edge*=edge;
                        c*=edge*edge;
                    }
                } else if(type>2.5h){
                    half g=abs(i.uv.x*2-1);
                    half vein=pow(saturate(1-g),18.0h);
                    half rim=pow(saturate(g),9.0h);
                    c.rgb=c.rgb*(.37h+.83h*tex.rgb)+half3(1,.59,.223)*(.35h*vein+.32h*rim);
                } else if(type>1.5h) {
                    half detail=saturate(tex.g*2.17h+.17h);
                    c.rgb*=.19h+1.53h*tex.rgb;
                    c.rgb+=half3(.35,.63,.73)*max(0,tex.r-.25h)*c.a;
                    c.a*=detail;
                    c.a*=.87h;
                } else if(type>.5h){
                    c.rgb*=tex.rgb*tex.a; c.a*=tex.a;
                }
                #ifdef UNITY_COLORSPACE_GAMMA
                    c.rgb=LinearToSRGB(max(0,c.rgb));
                #endif
                return half4(c.rgb,saturate(c.a));
            }
            ENDHLSL
        }
    }
    FallBack Off
}
