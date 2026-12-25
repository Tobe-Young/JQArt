Shader "Yunqi/Spring" {
Properties {
    _BaseColor("Tint", Color)=(0.1,0.6,0.6,1)
    _Ripples("Ripples", 2D)="bump"{}
    _Clouds("Sky", Cube)="white"{}
    _Falls("Vertical current", Float)=0
}
SubShader {
    Tags {"RenderPipeline"="UniversalPipeline" "Queue"="Transparent" "RenderType"="Transparent"}
    Pass {
        Blend SrcAlpha OneMinusSrcAlpha
        Cull Off
        ZWrite Off
        HLSLPROGRAM
        #pragma vertex vert
        #pragma fragment frag
        #pragma multi_compile_fog
        #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
        TEXTURE2D(_Ripples); SAMPLER(sampler_Ripples);
        TEXTURECUBE(_Clouds); SAMPLER(sampler_Clouds);
        CBUFFER_START(UnityPerMaterial)
            half4 _BaseColor;
            float _Falls;
        CBUFFER_END
        struct V {float4 vertex:POSITION; float2 uv:TEXCOORD0;};
        struct F {float4 pos:SV_POSITION;float3 w:TEXCOORD0;float2 uv:TEXCOORD1;half fog:TEXCOORD2;};
        F vert(V v){
            F o;
            o.w=TransformObjectToWorld(v.vertex.xyz);
            o.pos=TransformWorldToHClip(o.w);
            o.uv=v.uv;o.fog=ComputeFogFactor(o.pos.z);
            return o;
        }
        half4 frag(F i):SV_Target {
            float t=_Time.y;
            float2 uv=lerp(i.w.xz*.16,float2(i.uv.x*1.8,i.w.y*.075),_Falls);
            half3 n1=UnpackNormal(SAMPLE_TEXTURE2D(_Ripples,sampler_Ripples,uv+float2(.011,t*lerp(.032,.54,_Falls))));
            half3 n2=UnpackNormal(SAMPLE_TEXTURE2D(_Ripples,sampler_Ripples,uv*1.6+float2(t*.02,t*lerp(-.017,1.5,_Falls))));
            float3 view=normalize(_WorldSpaceCameraPos-i.w);
            float2 wave=(n1.xy+n2.xy)*.18;
            float3 normal=normalize(float3(wave.x,1,wave.y));
            float3 ray=reflect(-view,normal);
            half3 sky=min(1.8,SAMPLE_TEXTURECUBE(_Clouds,sampler_Clouds,ray).rgb);
            half fresnel=pow(saturate(1-dot(view,normal)),3);
            half shine=pow(saturate(dot(ray,normalize(float3(-.56,.61,.45)))),160);
            float edge=length((i.w.xz+float2(6,3))/float2(20,18));
            half3 col=lerp(half3(.014,.199,.24),half3(.07,.63,.59),smoothstep(.45,1.02,edge));
            half3 reflection=lerp(half3(.15,.49,.77),half3(.88,.99,1),saturate(sky.r*1.23));
            col=lerp(col,reflection,fresnel*.68+.08)+shine*2.5;
            half alpha=.65+.32*fresnel;
            float2 contact=(i.w.xz-float2(0,12.62))/float2(7.5,2.9);
            float rim=length(contact)+wave.x*.85+.06*sin(i.w.x*5+t*.8);
            half impact=1-smoothstep(.45,1.1,rim);
            half rings=smoothstep(.83,.98,sin(rim*20-t*4));
            col=lerp(col,half3(.74,.97,1),saturate(impact*(.57+wave.y*3)+rings*impact));
            alpha=lerp(alpha,1.,impact);
            if (_Falls>.5){
                float stream=.12*sin(i.uv.x*69+sin(i.uv.y*2-t))+.095*sin(i.uv.x*135);
                float foam=saturate(.48+stream+wave.x*2.7+smoothstep(.86,1.,i.uv.y)*.42);
                col=lerp(half3(.03,.42,.51),half3(.84,1,1),foam);
                alpha=(.37+foam*.61)*smoothstep(-39.,-4.,i.w.y)*smoothstep(0.,.13,min(i.uv.x,1.-i.uv.x));
            }
            return half4(MixFog(col,i.fog),alpha);
        }
        ENDHLSL
    }
}
}