Shader "NZ/Crimson Paw URP"
{
    Properties
    {
        _Pulse ("Stroke time", Range(0,1)) = 0.48
        _Style ("Line style", Float) = 0
        _Power ("Energy", Float) = 1
    }
    SubShader
    {
        Tags { "RenderType" = "Transparent" "Queue" = "Transparent+26" }
        Pass
        {
            Tags { "LightMode" = "SRPDefaultUnlit" }
            Blend One OneMinusSrcAlpha Cull Off ZWrite Off ZTest LEqual
            HLSLPROGRAM
            #pragma target 3.0
            #pragma vertex vert
            #pragma fragment frag
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            CBUFFER_START(UnityPerMaterial)
                float _Pulse, _Style, _Power;
            CBUFFER_END
            struct Input { float4 vertex : POSITION; float2 uv : TEXCOORD0; half4 color : COLOR; };
            struct Output { float4 pos : SV_POSITION; float2 uv : TEXCOORD0; half4 color : COLOR; };
            Output vert(Input v)
            {
                Output o;
                o.pos = TransformObjectToHClip(v.vertex.xyz);
                o.uv = v.uv;
                o.color = v.color;
                return o;
            }
            half4 frag(Output i) : SV_Target
            {
                float t=saturate(_Pulse);
                float u=saturate(i.uv.x);
                float v=i.uv.y*2.0-1.0;
                float e=abs(v);
                float s=sin(14.1*u-8.3*t+4.0*v)*sin(25.0*u-6.1*t+7.0*v);
                float life=smoothstep(0,0.15,t)*(1-smoothstep(0.68,1,t));
                float d=e;
                float core=0, fog=0, op=0;
                if(_Style>4.5)
                {
                    // Volumetric lobes of the descending paw and the luminous three-lobed centre.
                    float2 xy=float2(v,2*u-1);
                    float r=length(xy);
                    float pad=(_Style>5.5 ? 1.0:0.0);
                    if(pad>.5)
                    {
                        float2 h=abs(xy.x)*float2(1.0,0.0)+float2(0.0,xy.y);
                        float p0=length(float2(h.x,h.y-.20)*float2(1.39,.86))-.43;
                        float p1=length((h-float2(.35,-.12))*float2(1.0,.91))-.32;
                        float k=saturate(1-abs(p0-p1)*3.7);
                        r=min(p0,p1)-.0675*k*k+.68;
                    }
                    float edge=abs(r-.68);
                    float rim=pow(saturate(1-edge*7),2.6);
                    float intensity=saturate(1-r*.92);
                    float inner=1-smoothstep(.64,.72,r);
                    float glow=saturate(1-edge*3);
                    float3 baseCol=lerp(float3(.39,.003,.039),float3(1.36,.23,.19),pad);
                    float3 fire=(baseCol*(.56+intensity*.68+.13*s)*inner+
                          float3(.93,.085,.058)*glow*glow+
                          float3(1.85,1.1,1.08)*rim)*life*_Power;
                    #ifdef UNITY_COLORSPACE_GAMMA
                    fire=LinearToSRGB(max(0,fire));
                    #endif
                    return half4(fire,saturate(life*(inner+.33*glow)));
                }
                if(_Style<0.5)
                {
                    // The advancing crest slides along the measured path of the fingertip or foot.
                    float q=(t*1.65-u)/0.65;
                    float cut=smoothstep(0,.075,q)*(1-smoothstep(.25,1,q));
                    float ridge=abs(v-.065*s);
                    d=ridge;
                    core=(1-smoothstep(.03,.14,ridge))*cut;
                    fog=saturate(1-d)*cut;
                    fog *= fog*(1+.36*s);
                    op=.44*fog;
                }
                else if(_Style<1.5)
                {
                    // Twin white rims around a translucent crimson talon.
                    d=abs(e-.34);
                    core=(1-smoothstep(.014,.086,d))*(.42+.58*u);
                    fog=(1-smoothstep(.28,1,e))*(.77+.18*s);
                    op=1-smoothstep(.31,.52,e);
                    life*=smoothstep(0,.12,u);
                }
                else if(_Style<2.5)
                {
                    d=abs(v+.03*s);
                    core=(1-smoothstep(.035,.21,d));
                    fog=pow(saturate(1-d),2.6);
                    op=fog*.4;
                }
                else if(_Style<3.5)
                {
                    // A wider flame behind each digit, with a soft broken fringe.
                    d=abs(v+.068*sin(11*u-7*t+1.3*v)*sin(17*u-9*t));
                    fog=pow(saturate(1-d),2.5)*(.84+.17*s);
                    op=.2*fog;
                }
                else
                {
                    float str=saturate(1-e);
                    float fissure=abs(sin(u*19.0+t*4.0)+.2*s);
                    core=(1-smoothstep(.018,.062,e))*(.32+.68*fissure);
                    fog=str*str*str*(.7+.35*s);
                    op=.45*fog;
                }
                float energy=life*_Power*i.color.a;
                float3 color=(float3(1.77,.012,.085)*fog+float3(2.45,1.45,1.12)*core)*energy;
                #ifdef UNITY_COLORSPACE_GAMMA
                color=LinearToSRGB(max(0,color));
                #endif
                return half4(color,saturate((op+.31*core)*energy));
            }
            ENDHLSL
        }
    }
}