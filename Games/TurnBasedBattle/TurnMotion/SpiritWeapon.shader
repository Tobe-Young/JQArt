Shader "Demigod/Turn/SpiritWeapon"
{
    Properties
    {
        [HDR] _Color0 ("Soul", Color) = (0.039215688,1.4980392,0,1)
        _Reveal ("Manifest", Range(0,1)) = 1
        [HideInInspector] _Halo ("Radiance", Float) = 0
        _Length ("Extent", Float) = 1
    }
    SubShader
    {
        Tags { "Queue"="Transparent+100" "RenderType"="Transparent" "IgnoreProjector"="True" }
        Pass
        {
            Blend One One, Zero Zero
            Cull Back
            ZWrite Off
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"

            half4 _Color0;
            float _Length, _Reveal, _Halo;
            float _Float0, _Float1, _Float2;
            struct v2f
            {
                float4 pos : SV_POSITION;
                float3 local : TEXCOORD0;
                half4 color : COLOR;
                float2 uv : TEXCOORD3;
                half3 normal : TEXCOORD1;
                float3 view : TEXCOORD2;
            };
            v2f vert(appdata_full v)
            {
                v2f o;
                o.color=v.color;
                o.uv=v.texcoord.xy;
                o.pos=UnityObjectToClipPos(v.vertex);
                o.local=v.vertex.xyz / max(_Length,.001);
                o.view=WorldSpaceViewDir(v.vertex);
                o.normal=UnityObjectToWorldNormal(v.normal);
                return o;
            }
            half4 frag(v2f i) : SV_Target
            {
                if(_Halo>.5)
                {
                    half x=i.uv.x, y=abs(i.uv.y*2-1);
                    half body=saturate(x*8)*saturate((1-x)*10);
                    half glow=exp2(-y*y*6.5h);
                    half vein=sin(15*x-_Time.y*7)*.11h;
                    half trace=exp2(-abs(y-.32h-vein)*45);
                    half energy=(.24h+.05h*sin(9*x-_Time.y*5))*glow+.18h*trace;
                    return half4(_Color0.rgb*body*energy,0);
                }
                float d=length(i.local);
                float filaments=sin(dot(i.local,float3(67,43,13))+_Time.y*9)
                    +.6*sin(dot(i.local,float3(-42,116,8))-_Time.y*12);
                float open=_Reveal*1.33-.09-d+.034*filaments;
                clip(open);
                half front=1-smoothstep(.0,.085,open);
                float rim=1-dot(normalize(i.normal),normalize(i.view));
                half fresnel=(_Float0+_Float1*rim*rim*rim*rim*rim)/max(.01,_Float2);
                half3 soul=_Color0.rgb*fresnel*_Color0.a*i.color.rgb*i.color.a;
                return half4(soul+front*(_Color0.rgb+.45h),_Color0.a);
            }
            ENDCG
        }
    }
}
