Shader "Yunqi/SkyLanding"
{
    Properties { _Grain ("Cut stone", 2D) = "gray" {} }
    SubShader
    {
        Tags {"RenderPipeline"="UniversalPipeline" "RenderType"="Opaque"}
        Pass
        {
            Cull Off
            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            TEXTURE2D(_Grain); SAMPLER(sampler_Grain);
            struct A{float3 p:POSITION;float3 n:NORMAL;float2 uv:TEXCOORD0;};
            struct V{float4 pos:SV_POSITION;float3 n:TEXCOORD0;float3 w:TEXCOORD1;float3 p:TEXCOORD2;float tag:TEXCOORD3;};
            V vert(A i){
                V o;
                o.p=i.p;o.w=TransformObjectToWorld(i.p);o.n=TransformObjectToWorldNormal(i.n);
                o.pos=TransformWorldToHClip(o.w);o.tag=i.uv.x;return o;
            }
            half4 frag(V i):SV_Target
            {
                float3 n=normalize(i.n);
                float3 view=normalize(GetCameraPositionWS()-i.w);
                float3 L=normalize(float3(-.22,.39,-1));
                float2 uv=i.p.xz+float2(.42,.94)*i.p.y;
                float r=length(i.p.xz),ang=atan2(i.p.z,i.p.x);
                float sector=floor(ang*3.81972);
                half3 rock=SAMPLE_TEXTURE2D(_Grain,sampler_Grain,uv*.355+sector*.21).rgb;
                half soil=SAMPLE_TEXTURE2D(_Grain,sampler_Grain,uv*.852+1.34).g;
                half facing=saturate(.32+.45*n.y+.39*dot(n,L));
                half spec=pow(saturate(dot(n,normalize(view+L))),18);
                half3 col=rock*(.47+.48*soil+.55*facing);
                if(i.tag<.5)
                {
                    float a=abs(sin(ang*12))*r/12;
                    float join=min(abs(r-2.7),a);
                    float groove=(1-smoothstep(.006,.023,join))*smoothstep(1.34,1.5,r);
                    col*=.9+.103*sin(sector*24.08)+.08*soil;
                    col*=1-.68*groove;
                    col+=.075*spec;
                }
                else if(i.tag<1.5)
                {
                    col=half3(.48,.309,.143)*(.47+rock.g)*(.42+.72*facing);
                    col+=half3(.74,.538,.292)*spec;
                }
                else col*=half3(.092,.129,.149)*(.82+.26*facing);
                col*=1-.29*smoothstep(4.83,5.38,r);
                // Contact shading immediately below the existing round gate.
                float2 offset=(i.p.xz-float2(0,-.9))/float2(2.42,.59);
                col*=1-.62*exp(-dot(offset,offset))*smoothstep(220,250,i.w.y);
                return half4(col,1);
            }
            ENDHLSL
        }
    }
}