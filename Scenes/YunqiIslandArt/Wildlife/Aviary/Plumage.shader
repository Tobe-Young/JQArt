Shader "Yunqi/Plumage"
{
    SubShader
    {
        Tags { "RenderType"="Opaque" "Queue"="Geometry" }
        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"
            struct app { float4 p : POSITION; half3 n : NORMAL; half4 c : COLOR; };
            struct v2f { float4 p : SV_POSITION; half3 n : TEXCOORD0; half3 v : TEXCOORD1; half3 c : COLOR; };
            v2f vert(app a)
            {
                v2f o;
                o.p = UnityObjectToClipPos(a.p);
                o.n = UnityObjectToWorldNormal(a.n);
                o.v = normalize(WorldSpaceViewDir(a.p));
                o.c = a.c.rgb;
                #ifndef UNITY_COLORSPACE_GAMMA
                    o.c = GammaToLinearSpace(o.c);
                #endif
                return o;
            }
            half4 frag(v2f i) : SV_Target
            {
                half3 n = normalize(i.n), v = normalize(i.v);
                half3 sun = normalize(half3(-0.35,0.82,0.46));
                half shade = saturate(dot(n,sun)*0.65h+0.45h);
                half rim = pow(1-saturate(dot(n,v)),3.0h);
                half gloss = pow(saturate(dot(n,normalize(v+sun))),30.0h);
                half3 base = i.c * lerp(half3(.46,.52,.66),half3(1.2,1.13,1.04),shade);
                return half4(base + rim * half3(.14,.12,.08) + gloss*.13h,1);
            }
            ENDCG
        }
    }
}