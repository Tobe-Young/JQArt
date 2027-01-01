Shader "Demigod/Block02/Architecture"
{
    Properties
    {
        [Toggle(_PLAZA)] _Paving ("Plaza surface", Float) = 0
        _Glass ("Glass", Color) = (0.24,0.39,0.47,1)
        _Deep ("Spandrel glass", Color) = (0.16,0.28,0.34,1)
        _Frame ("Mullions", Color) = (0.31,0.36,0.385,1)
        _Stone ("Limestone", Color) = (0.8,0.78,0.73,1)
        _Silver ("Brushed aluminium", Color) = (0.69,0.735,0.755,1)
        _Bronze ("Champagne metal", Color) = (0.725,0.566,0.37,1)
        _Reflect ("Window reflection", Range(0,0.65)) = 0.19
        _Roughness ("Window roughness", Range(0.18,0.8)) = 0.38
        _Bay ("Mullion width", Range(0.02,0.12)) = 0.06
        _WindowLight ("Office lights", Range(0,1)) = 0.2
        [NoScaleOffset] _City ("City reflections", Cube) = "" {}
        [NoScaleOffset] _ContactMap ("Square occlusion", 2D) = "white" {}
        _Contact ("Square contact strength", Range(0,1)) = 0.92
        [NoScaleOffset] _Aggregate ("Paving grain", 2D) = "gray" {}
    }
    SubShader
    {
        Tags { "RenderPipeline"="UniversalPipeline" "RenderType"="Opaque" "Queue"="Geometry" }
        Cull Back
        ZWrite On
        HLSLINCLUDE
        #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
        #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
        CBUFFER_START(UnityPerMaterial)
        half4 _Glass, _Deep, _Frame, _Stone, _Silver, _Bronze;
        half _Reflect, _Roughness, _Bay, _WindowLight, _Paving, _Contact;
        CBUFFER_END
        TEXTURECUBE(_City); SAMPLER(sampler_City);
        TEXTURE2D(_ContactMap); SAMPLER(sampler_ContactMap);
        TEXTURE2D(_Aggregate); SAMPLER(sampler_Aggregate);
        struct Attributes
        {
            float4 pos : POSITION;
            float3 normal : NORMAL;
            float2 uv : TEXCOORD0;
            half4 color : COLOR;
            UNITY_VERTEX_INPUT_INSTANCE_ID
        };
        struct Varyings
        {
            float4 pos : SV_POSITION;
            float3 world : TEXCOORD0;
            half3 normal : TEXCOORD1;
            float2 uv : TEXCOORD2;
            half2 finishFog : TEXCOORD3;
            UNITY_VERTEX_OUTPUT_STEREO
        };
        Varyings BuildVertex(Attributes v)
        {
            Varyings o=(Varyings)0;
            UNITY_SETUP_INSTANCE_ID(v);
            UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);
            o.world=TransformObjectToWorld(v.pos.xyz);
            o.pos=TransformWorldToHClip(o.world);
            o.uv=v.uv;
            o.normal=TransformObjectToWorldNormal(v.normal);
            // Alpha stores the surface index. UV0 measures whole bays and storeys.
            o.finishFog=half2(round(v.color.a*12.0h)-1.0h, ComputeFogFactor(o.pos.z));
            return o;
        }
        half Noise21(float2 p)
        {
            float3 q=frac(p.xyx*float3(0.1031,0.11369,0.13787));
            q+=dot(q,q.yzx+19.19);
            return frac((q.x+q.y)*q.z);
        }
        // Box-filter a periodic strip. Thin details fade to their mean coverage.
        half Stripe(float d, float width, float fw)
        {
            fw=max(fw,0.0001);
            float w=max(fw,width);
            return lerp(saturate((0.5*(fw+width)-d)/min(fw,width))*width/w,width,saturate((fw-0.5)*2.0));
        }
        half3 StonePaving(float3 world,half3 lighting)
        {
            float2 xz=world.xz;
            float2 uv=xz/float2(2.4,1.2);
            float2 fw=fwidth(uv);
            uv.x+=frac(floor(uv.y)*0.5);
            float2 d=0.5-abs(frac(uv)-0.5);
            half cuts=max(Stripe(d.x,0.005,fw.x),Stripe(d.y,0.010,fw.y));
            half tone=(Noise21(floor(uv)+42.0)-0.5)*saturate(1.0-max(fw.x,fw.y));
            half grain=SAMPLE_TEXTURE2D(_Aggregate,sampler_Aggregate,xz*0.115).r;
            // The coverage map is centred at the plaza origin and spans 800 metres.
            half shadow=lerp(1.0h,SAMPLE_TEXTURE2D(_ContactMap,sampler_ContactMap,xz/800.0+0.5).r,_Contact);
            half3 slab=_Stone.rgb;
            slab*=1.0h+0.165h*tone+0.13h*(grain-0.40h)-0.43h*cuts;
            return slab*lighting*shadow;
        }
        half3 Facade(Varyings i,half3 n,half3 viewDir,half3 lighting,half sun)
        {
            half id=i.finishFog.x;
            float2 uv=i.uv;
            float2 fw=max(fwidth(uv),float2(0.0001,0.0001));
            float2 p=frac(uv);
            float2 d=min(p,1.0-p);
            half visible=saturate(1.2-max(fw.x,fw.y)*1.8);
            half3 surface;
            half height=saturate(i.world.y*0.009h);
            half facing=saturate(dot(n,viewDir));
            half rim=(1.0h-facing)*(1.0h-facing);
            UNITY_BRANCH if(id<2.5h)
            {
                bool shop=id>1.5h;
                half3 tint=(id<0.5h)?_Glass.rgb:_Deep.rgb;
                half vFrame=Stripe(d.x,_Bay,fw.x);
                half hFrame=Stripe(d.y,shop?0.036:0.048,fw.y);
                half shadowLine=Stripe(d.y,shop?0.09:0.205,fw.y);
                half fine=Stripe(abs(p.y-0.81),0.017,fw.y);
                float2 cell=floor(uv);
                half randomBay=Noise21(float2(floor(cell.x*0.5),cell.y)+float2(5.63,2.91));
                half randomPane=Noise21(cell+float2(33.31,14.12));
                half covering=step(0.69h,randomBay)*smoothstep(0.49-randomPane*0.23,0.64-randomPane*0.23,p.y)*visible;
                half3 r=reflect(-viewDir,n);
                r.y+=0.012h*(randomPane-0.5h)*visible;
                // LOD broadens city reflections without a planar camera or a transparent pass.
                r.y=clamp(r.y*0.76h+height*0.21h-0.125h,-0.92h,0.94h);
                half3 env=SAMPLE_TEXTURECUBE_LOD(_City,sampler_City,r,0.67h+_Roughness*4.0h).rgb;
                // Compress bright clouds to retain pane detail around the sun.
                env=env/(0.55h+env*0.90h);
                half sky=smoothstep(-0.13h,0.54h,r.y);
                half3 reflected=env*half3(0.76h,0.93h,1.0h)+half3(0.28h,0.38h,0.47h)*sky;
                half interior=(0.54h+0.12h*height+0.24h*sun)+(randomBay-0.5h)*0.42h*visible;
                interior*=1.0h-(0.23h*smoothstep(0.58,0.95,p.y)+0.13h*smoothstep(0.30,0.5,abs(p.x-0.5)))*visible;
                surface=tint*interior+reflected*_Reflect*(0.63h+0.81h*rim+0.64h*height);
                surface=lerp(surface,surface*0.76h+half3(0.059h,0.064h,0.064h),covering);
                // A shallow recessed backing slides behind each pane at a grazing angle.
                half shift=dot(viewDir,half3(n.z,0,-n.x));
                half reveal=smoothstep(0.38h,0.49h,abs(p.x-0.5h+0.14h*shift));
                half ceiling=smoothstep(0.63h,0.93h,p.y+0.18h*viewDir.y);
                surface*=1.0h-visible*(0.18h*reveal+0.16h*ceiling);
                half office=step(0.914h,randomBay)*_WindowLight*(0.75h+0.25h*randomPane)*visible;
                if(shop)
                {
                    half valance=Stripe(abs(p.y-0.73),0.028,fw.y);
                    half rail=Stripe(abs(p.y-0.28),0.018,fw.y);
                    office=(0.094h+0.13h*randomBay)*visible+0.052h;
                    surface*=0.85h+0.2h*randomPane;
                    surface=lerp(surface,_Frame.rgb*0.32h, max(valance,rail));
                    half spots=Stripe(abs(p.y-0.804),0.022,fw.y)*saturate(3.6h*d.x-0.35h);
                    surface+=half3(0.80h,0.49h,0.19h)*spots*visible;
                }
                surface+=half3(0.46h,0.245h,0.089h)*office*(0.20h+0.80h*smoothstep(0.45,0.92,p.y));
                surface=lerp(surface,surface*0.54h+_Deep.rgb*0.17h,shadowLine);
                surface=lerp(surface,_Frame.rgb*lighting, max(vFrame,hFrame));
                surface+=_Silver.rgb*lighting*(0.24h*Stripe(abs(p.x-0.047),0.019,fw.x)+0.16h*fine);
            }
            else
            {
                half3 baseColor=id<3.5h?_Stone.rgb:(id<4.5h?_Silver.rgb:(id<5.5h?_Frame.rgb*0.42h:(id<6.5h?_Bronze.rgb:_Frame.rgb*0.70h)));
                half seams=Stripe(d.y,0.014,fw.y)*0.17h+Stripe(d.x,0.009,fw.x)*0.12h;
                surface=baseColor*lighting*(1.0h-seams)*(0.81h+0.19h*height);
                if(id>3.5h && id<6.5h)
                {
                    half sheen=0.34h*height+0.26h*rim+0.12h;
                    surface+=baseColor*(sheen-0.09h);
                }
                if(id>7.5h && abs(n.y)<0.5h)
                    surface*=1.08h-0.42h*Stripe(0.5-abs(frac(uv.y*5.0)-0.5),0.38,fw.y*5.0);
                if(id>6.5h && id<7.5h)surface=half3(1.32h,0.82h,0.38h);
            }
            half contact=lerp(0.53h,1.0h,saturate(i.world.y/8.0));
            return surface*contact;
        }
        ENDHLSL
        Pass
        {
            Name "Forward"
            Tags { "LightMode"="UniversalForwardOnly" }
            HLSLPROGRAM
            #pragma target 3.0
            #pragma vertex BuildVertex
            #pragma fragment Frag
            #pragma shader_feature_local_fragment _PLAZA
            #pragma multi_compile_instancing
            #pragma multi_compile_fog
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE
            #pragma multi_compile_fragment _ _SHADOWS_SOFT
            half4 Frag(Varyings i):SV_Target
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(i);
                half3 n=normalize(i.normal);
                half3 viewDir=GetWorldSpaceNormalizeViewDir(i.world);
                Light key=GetMainLight(TransformWorldToShadowCoord(i.world));
                half sun=saturate(dot(n,key.direction))*key.shadowAttenuation;
                half3 lighting=half3(0.385h,0.432h,0.49h)+n.y*0.19h+key.color*sun*0.435h;
                #ifdef _PLAZA
                    half3 c=StonePaving(i.world,lighting);
                #else
                    half3 c=Facade(i,n,viewDir,lighting,sun);
                #endif
                return half4(MixFog(c,i.finishFog.y),1.0h);
            }
            ENDHLSL
        }
        Pass
        {
            Name "ShadowCaster"
            Tags { "LightMode"="ShadowCaster" }
            ColorMask 0
            HLSLPROGRAM
            #pragma vertex ShadowVertex
            #pragma fragment Empty
            #pragma multi_compile_instancing
            #pragma multi_compile_vertex _ _CASTING_PUNCTUAL_LIGHT_SHADOW
            float3 _LightDirection;
            float3 _LightPosition;
            float4 ShadowVertex(Attributes v):SV_POSITION
            {
                UNITY_SETUP_INSTANCE_ID(v);
                float3 ws=TransformObjectToWorld(v.pos.xyz);
                float3 normal=TransformObjectToWorldNormal(v.normal);
                #if defined(_CASTING_PUNCTUAL_LIGHT_SHADOW)
                    float3 dir=normalize(_LightPosition-ws);
                #else
                    float3 dir=_LightDirection;
                #endif
                float4 pos=TransformWorldToHClip(ApplyShadowBias(ws,normal,dir));
                #if UNITY_REVERSED_Z
                    pos.z=min(pos.z,pos.w*UNITY_NEAR_CLIP_VALUE);
                #else
                    pos.z=max(pos.z,pos.w*UNITY_NEAR_CLIP_VALUE);
                #endif
                return pos;
            }
            half4 Empty():SV_Target{return 0;}
            ENDHLSL
        }
        Pass
        {
            // Include the plaza when deferred URP copies depth for intersection effects.
            Name "PlazaDepth"
            Tags { "LightMode"="UniversalGBuffer" }
            ColorMask 0
            HLSLPROGRAM
            #pragma vertex PlazaDepthVertex
            #pragma fragment PlazaDepthFragment
            #pragma multi_compile_instancing
            #pragma shader_feature_local_vertex _PLAZA
            float4 PlazaDepthVertex(Attributes v):SV_POSITION
            {
                #ifdef _PLAZA
                    UNITY_SETUP_INSTANCE_ID(v);
                    return TransformObjectToHClip(v.pos.xyz);
                #else
                    return float4(0,0,0,1);
                #endif
            }
            half4 PlazaDepthFragment():SV_Target{return 0;}
            ENDHLSL
        }
        Pass
        {
            Name "DepthOnly"
            Tags { "LightMode"="DepthOnly" }
            ColorMask R
            HLSLPROGRAM
            #pragma vertex BuildVertex
            #pragma fragment Depth
            #pragma multi_compile_instancing
            half Depth(Varyings i):SV_Target{return i.pos.z;}
            ENDHLSL
        }
        Pass
        {
            Name "DepthNormals"
            Tags { "LightMode"="DepthNormalsOnly" }
            HLSLPROGRAM
            #pragma vertex BuildVertex
            #pragma fragment Normals
            #pragma multi_compile_instancing
            #pragma multi_compile_fragment _ _GBUFFER_NORMALS_OCT
            half4 Normals(Varyings i):SV_Target
            {
                float3 n=normalize(i.normal);
                #if defined(_GBUFFER_NORMALS_OCT)
                    n=PackFloat2To888(saturate(PackNormalOctQuadEncode(n)*0.5+0.5));
                #endif
                return half4(n,0);
            }
            ENDHLSL
        }
    }
}



