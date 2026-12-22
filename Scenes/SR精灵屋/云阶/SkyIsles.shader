Shader "Yunqi/SkyIsles"
{
    Properties
    {
        _BaseMap ("Rock", 2D) = "white" {}
        _Tex ("Forest", Cube) = "" {}
        _Tint ("Forest tint", Color) = (1,1,1,1)
        _Exposure ("Forest exposure", Float) = 1.5
        _Clouds ("Cloud sea", Cube) = "" {}
        _From ("Tree line", Float) = 168
        _To ("Clear sky", Float) = 196
    }
    SubShader
    {
        Tags { "RenderPipeline"="UniversalPipeline" "Queue"="Geometry+30" "RenderType"="Opaque" }
        Pass
        {
            Cull Off
            ZWrite On
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "TreetopColor.hlsl"
            sampler2D _BaseMap;
            struct A {float3 p:POSITION; float2 uv:TEXCOORD0;};
            struct V {float4 pos:SV_POSITION; float3 w:TEXCOORD0; float2 uv:TEXCOORD1; };
            V vert(A i)
            {
                V o;
                o.w=mul(unity_ObjectToWorld,float4(i.p,1)).xyz;
                o.pos=UnityObjectToClipPos(i.p);
                o.uv=i.uv;
                return o;
            }
            half4 frag(V i):SV_Target
            {
                float3 view=_WorldSpaceCameraPos-i.w;
                float dist=length(view);
                view/=max(.001,dist);
                float3 n=normalize(cross(ddy(i.w),ddx(i.w)));
                n=dot(n,view)<0 ? -n:n;
                float3 sun=normalize(float3(-.22,.39,-1));
                half light=saturate(dot(sun,n));
                float2 uv=(i.w.xz+float2(.43,1)*i.w.y)*.147;
                half tex=tex2D(_BaseMap,uv).g;
                half3 surface=i.uv.x<.5 ? half3(.268,.26,.247) :
                              i.uv.x<1.5 ? half3(.24,.255,.149) :
                              i.uv.x<2.5 ? half3(.078,.141,.136) : half3(.11,.09,.069);
                half3 ambient=half3(.44,.55,.66)*(.91+.72*n.y);
                half3 col=surface*(ambient+half3(1.4,1.2,.924)*light)*i.uv.y*(.75+1.63*tex);
                float forward=saturate(dot(-view,sun));
                half3 mist=lerp(half3(.51,.603,.722),half3(1,.793,.6),pow(forward,4)*.81);
                float haze=1-exp(-.00265*max(0,dist-12));
                haze+=.09*saturate(-view.y)*saturate(haze);
                half3 tint=lerp(col,mist,clamp(haze,.083,.71));
                float t=(_WorldSpaceCameraPos.y-_From)/max(.001,_To-_From);
                float fade=smoothstep(.55,1,t);
                clip(fade-.0001);
                if(fade<1) tint=lerp(TreetopColor(-view),tint,fade);
                return half4(tint,1);
            }
            ENDCG
        }
    }
}