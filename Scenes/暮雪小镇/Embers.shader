Shader "Demigod/Alpine/Embers"
{
    SubShader
    {
        Tags {"RenderPipeline"="UniversalPipeline" "Queue"="Transparent+10" "RenderType"="Transparent"}
        Pass
        {
            ZWrite Off Cull Off Blend One One
            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            struct V {float4 p:POSITION; float3 data:NORMAL;float4 c:COLOR; float2 uv:TEXCOORD0;};
            struct F {float4 p:SV_POSITION; float2 uv:TEXCOORD0; half4 c:COLOR;};
            F vert(V v)
            {
                F o;
                float3 w=TransformObjectToWorld(v.p.xyz);
                float diameter=v.data.x;
                if(v.data.y>.5)
                {
                    float t=_Time.y;
                    float3 q=w+float3(sin(w.z+t*.73)*.74+t*.43,-t*(.7+.36*sin(w.z)),.43*sin(t+w.x));
                    float3 box=float3(34,19,34);
                    w=_WorldSpaceCameraPos+frac((q-_WorldSpaceCameraPos)/box+.5)*box-.5*box;
                    v.c.a*=1-smoothstep(8.,17.,distance(w,_WorldSpaceCameraPos));
                    v.c.a*=smoothstep(.35,2.,distance(w,_WorldSpaceCameraPos));
                }
                float3 view=TransformWorldToView(w);
                view.xy+=v.uv*diameter*.5;
                if(v.data.y<.5)view.z+=.21;
                o.p=mul(UNITY_MATRIX_P,float4(view,1));o.uv=v.uv;o.c=v.c;
                return o;
            }
            half4 frag(F i):SV_Target
            {
                half a=saturate(1-length(i.uv));
                half g=pow(a,3.4)*.68+pow(a,11.)*.58;
                return half4(g*i.c.a*i.c.rgb*i.c.rgb,0);
            }
            ENDHLSL
        }
    }
}