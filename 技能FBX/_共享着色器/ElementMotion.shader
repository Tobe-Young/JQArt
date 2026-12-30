Shader "SkillFX/Element Motion URP" {
    Properties {
        [NoScaleOffset] _BaseMap("Colour",2D)="white"{}
        [NoScaleOffset] _Motion("Motion data (linear)",2D)="black"{}
        _Playhead("Animation progress",Range(0,1))=0
        [HDR] _Tint("Tint",Color)=(1,1,1,1)
        [Toggle(_EMBER_WAKE)] _Wake("Flame distortion",Float)=0
        [HideInInspector] _Seconds("Duration",Float)=1
        [HideInInspector] _Src("Source",Float)=1
        [HideInInspector] _Dst("Destination",Float)=0
        [HideInInspector] _Depth("Depth",Float)=1
    }
    SubShader {
        Tags { "RenderPipeline"="UniversalPipeline" "RenderType"="Opaque" "Queue"="Geometry+10" "DisableBatching"="True" }
        Pass {
            Tags { "LightMode"="SRPDefaultUnlit" }
            Blend [_Src] [_Dst]
            ZWrite [_Depth] ZTest LEqual Cull Off
            HLSLPROGRAM
            #pragma target 3.5
            #pragma vertex Vert
            #pragma fragment Frag
            #pragma shader_feature_local_vertex _ _EMBER_WAKE
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            TEXTURE2D(_BaseMap); SAMPLER(sampler_BaseMap);
            TEXTURE2D_FLOAT(_Motion); SAMPLER(sampler_Motion);
            CBUFFER_START(UnityPerMaterial)
                float4 _Motion_TexelSize;
                float4 _Tint;
                float _Playhead, _Seconds, _Wake, _Src, _Dst, _Depth;
            CBUFFER_END
            struct Input {
                float4 position : POSITION;
                half4 color : COLOR;
                float2 uv : TEXCOORD0;
                float2 address : TEXCOORD1;
                float2 track : TEXCOORD2;
            };
            struct Output {
                float4 position : SV_POSITION;
                half4 color : COLOR;
                float3 uv : TEXCOORD0;
                half3 sphere : TEXCOORD1;
            };
            float4 ReadTrack(float x, float y) {
                return SAMPLE_TEXTURE2D_LOD(_Motion,sampler_Motion,float2(x,y+.5)*_Motion_TexelSize.xy,0);
            }
            Output Vert(Input v) {
                Output o;
                // Four adjacent rows per moving part. Hardware interpolation between time samples.
                float t=saturate(_Playhead);
                float x=t*(_Motion_TexelSize.z-1)+.5;
                float y=abs(v.track.x)-1;
                float4 a=ReadTrack(x,y), b=ReadTrack(x,y+1), c=ReadTrack(x,y+2);
                float4 phase=ReadTrack(x,y+3);
                bool halo=v.track.y>12;
                float shapes=halo ? 1.0 : abs(v.track.y);
                // The electrical channels hold a different branching shape on every beat.
                float k=phase.x + ((v.track.y<0) ? floor(13*t*_Seconds) : 0);
                float baseKey=floor(k);
                float low=baseKey-shapes*floor(baseKey/shapes);
                float high=low+1>=shapes ? 0 : low+1;
                int2 start=int2(v.address+.5);
                float4 p0=LOAD_TEXTURE2D(_Motion,start+int2(0,(int)low));
                float4 p1=LOAD_TEXTURE2D(_Motion,start+int2(0,(int)high));
                float4 p=lerp(p0,p1,frac(k));
                #if defined(_EMBER_WAKE)
                    p.y+=phase.y*p.w;
                    p.xz+=phase.zw*(.14*pow(max(0.0,p.w),1.65));
                #endif
                p.w=1;
                float3 local=float3(dot(a,p),dot(b,p),-dot(c,p));
                o.position=TransformObjectToHClip(local);
                o.color=v.color*_Tint;
                // Interpolated ellipsoid direction. No facing quads or camera-shaped mesh.
                float3 dir=float3(v.uv,v.track.y-16.0);
                float3 basis=rsqrt(max(a.xyz*a.xyz+b.xyz*b.xyz+c.xyz*c.xyz,1e-8));
                dir*=basis;
                o.sphere=halo ? float3(dot(a.xyz,dir),dot(b.xyz,dir),-dot(c.xyz,dir)) : 0;
                o.uv=float3(v.uv,halo ? -1.0 : step(0,v.track.x));
                return o;
            }
            half4 Frag(Output i):SV_Target {
                half4 tex=SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,i.uv.xy);
                half4 color=lerp(half4(1,1,1,1),tex,saturate(i.uv.z))*i.color;
                if (i.uv.z<0) {
                    half3 d=TransformObjectToWorldDir(i.sphere);
                    half3 eye=GetWorldToViewMatrix()[2].xyz;
                    half edge=saturate(dot(d,eye)*dot(d,eye));
                    edge*=edge; edge*=edge;
                    color.a*=edge;
                }
                #ifdef UNITY_COLORSPACE_GAMMA
                  color.rgb=LinearToSRGB(max(0,color.rgb));
                #endif
                return color;
            }
            ENDHLSL
        }
    }
    FallBack Off
}
