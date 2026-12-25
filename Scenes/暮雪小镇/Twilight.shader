Shader "Demigod/Alpine/Twilight"
{
    Properties { _Grain ("Cloud noise", 2D) = "gray" {} }
    SubShader
    {
        Tags { "Queue"="Background" "RenderType"="Background" "PreviewType"="Skybox" }
        ZWrite Off Cull Off
        Pass
        {
            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            TEXTURE2D(_Grain); SAMPLER(sampler_Grain);
            struct F {float4 p:SV_POSITION;float3 ray:TEXCOORD0;};
            F vert(float4 p:POSITION)
            {
                F o;o.p=TransformObjectToHClip(p.xyz);o.ray=p.xyz;return o;
            }
            half4 frag(F i) : SV_Target
            {
                float3 d=normalize(i.ray);
                float2 uv=d.xz/(.25+max(.0,d.y));
                half4 n=SAMPLE_TEXTURE2D(_Grain,sampler_Grain,uv*.76);
                half haze=smoothstep(.14,.8,d.y);
                half3 c=lerp(half3(.48,.75,.84),half3(.029,.09,.19),haze);
                c*=1+.17*(n.g-.5)+.09*(n.b-.5);
                float r=distance(d,normalize(float3(-.44,.46,1)));
                c+=half3(.58,.65,.55)*(1-smoothstep(.023,.025,r))+.09*exp(-11*r);
                return half4(c,1);
            }
            ENDHLSL
        }
    }
}