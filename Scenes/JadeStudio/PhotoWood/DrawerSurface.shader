Shader "Jade Studio/Drawer Timber"
{
    Properties
    {
        [MainTexture] _BaseMap("Base texture",2D)="white"{}
        [MainColor] _BaseColor("Base tint",Color)=(0.85,0.9,0.85,1)
        _Smoothness("Polish",Range(0,1))=.78
        _Metallic("Metallic",Range(0,1))=0
        [HideInInspector] _Cull("Cull",Float)=2
        [HideInInspector] _Surface("Surface",Float)=0
        [HideInInspector] _Cutoff("Cutoff",Float)=.5
        [HideInInspector] _SpecColor("Specular",Color)=(.2,.2,.2,1)
        _DetailAlbedoMapScale("Profile 0 wood, 1 worktop, 2 grip",Float)=1
        [Normal] _BumpMap("Normal",2D)="bump"{}
        _OcclusionMap("Roughness",2D)="gray"{}
        _DetailAlbedoMap("Turned bands",2D)="gray"{}
        [NoScaleOffset] _DetailMask("Bench wear / polish / slope XZ",2D)="gray"{}
        _Parallax("Bench wear strength",Range(0,1.4))=0
        _BumpScale("Bump",Float)=1
        [HideInInspector] _EmissionColor("Emission",Color)=(0,0,0,0)
    }
    SubShader
    {
        Tags {"RenderPipeline"="UniversalPipeline" "RenderType"="Opaque" "Queue"="Geometry"}
        Pass
        {
            Name "JadeForward"
            Tags {"LightMode"="UniversalForwardOnly"}
            Cull Back ZWrite On
            HLSLPROGRAM
            #pragma editor_sync_compilation
            #pragma target 3.5
            #pragma vertex LitPassVertex
            #pragma fragment WoodFragment
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE _MAIN_LIGHT_SHADOWS_SCREEN
            #pragma multi_compile _ _ADDITIONAL_LIGHTS_VERTEX _ADDITIONAL_LIGHTS
            #pragma multi_compile_fragment _ _ADDITIONAL_LIGHT_SHADOWS
            #pragma multi_compile_fragment _ _SHADOWS_SOFT _SHADOWS_SOFT_LOW _SHADOWS_SOFT_MEDIUM _SHADOWS_SOFT_HIGH
            #pragma multi_compile_fog
            #pragma multi_compile_fragment _ _SCREEN_SPACE_OCCLUSION
            #define _NORMALMAP 1
            #include "Packages/com.unity.render-pipelines.universal/Shaders/LitInput.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/Shaders/LitForwardPass.hlsl"
            half3 CompressSpecular(half3 c, half knee, half span)
            {
                half peak=max(c.r,max(c.g,c.b));
                half extra=max(0.0h,peak-knee);
                half mapped=min(peak,knee)+span*extra/(span+extra);
                return c*(mapped/max(peak,0.0001h));
            }
            half4 WoodFragment(Varyings i) : SV_Target {
                SurfaceData s;
                half bench=step(.5h,_DetailAlbedoMapScale)*(1-step(1.5h,_DetailAlbedoMapScale));
                float2 uv=i.uv;
                float3 pos=i.positionWS;
                half top=bench*step(.68h,abs(i.normalWS.y));
                if(top>.5h) uv=(pos.xz/float2(2.42,1.068))*float2(.973,.965)+.5;
                InitializeStandardLitSurfaceData(uv,s);
                half r=SAMPLE_TEXTURE2D(_OcclusionMap,sampler_OcclusionMap,uv).r;
                s.smoothness=saturate(1-r+_Smoothness-.5h);
                InputData d;
                InitializeInputData(i,s.normalTS,d);
                half3 n=normalize(d.normalWS);
                half3 v=normalize(d.viewDirectionWS);
                half rub=0;
                if(bench>.5h){
                    float2 coord=pos.xz/float2(2.42,1.068)+.5;
                    half4 m=SAMPLE_TEXTURE2D(_DetailMask,sampler_DetailMask,coord);
                    half a=(m.r-.5h)*_Parallax;
                    half stripe=saturate((a-.058h)*3.2h);
                    float join=abs(frac(pos.z/.178+.5)-.5)*.178;
                    half lip=1-smoothstep(.0008,.008,min(1.21-abs(pos.x),.5335-abs(pos.z)));
                    half seam=top*(1-smoothstep(.0007,.0037,join));
                    rub=saturate(m.g-.35h);
                    s.albedo*=max(.19h,1+a*2.04h);
                    s.albedo=lerp(s.albedo,half3(.329,.177,.087),stripe*.71);
                    s.albedo*=1+lip*.12h-.45h*seam;
                    s.smoothness=clamp(s.smoothness+(m.g-.46h)*.36h+lip*.056h-stripe*.21h,.22h,.755h);
                    n=normalize(n+half3(m.b-.5h,0,m.a-.5h)*.62h*top);
                    d.normalWS=n;
                    s.occlusion=saturate(1+a*1.15h-.39h*seam);
                }
                if(_DetailAlbedoMapScale>1.5h){
                    half2 bands=SAMPLE_TEXTURE2D(_DetailAlbedoMap,sampler_DetailAlbedoMap,float2(i.uv.x/_BaseMap_ST.x,.5)).rg;
                    s.albedo=lerp(s.albedo,half3(.026,.014,.008),bands.x*.91h);
                    s.smoothness=saturate(s.smoothness+bands.y*.056h);
                }
                // Original local FBX axes keep the wood UV and the projected metal independent.
                float3 panel = TransformWorldToObject(pos);
                float2 tile = frac(panel.xz/float2(.293,.141)+float2(0,.5))-.5;
                float2 trimUV = .5+tile*float2(.293/.232,.141/.101);
                half3 trim=SAMPLE_TEXTURE2D(_DetailMask,sampler_DetailMask,trimUV).rgb;
                half frontOnly=step(.005,abs(panel.y))*step(.75,abs(i.normalWS.z));
                half pin=trim.g*frontOnly;
                half oxide=trim.r*frontOnly;
                s.albedo=lerp(s.albedo,half3(.046,.024,.012),oxide);
                s.albedo=lerp(s.albedo,half3(.37,.17,.044)*(.45+1.2*trim.b),pin);
                s.metallic=lerp(s.metallic,.79h,max(pin,oxide));
                s.smoothness=lerp(s.smoothness,.55h,max(pin,oxide));
                half3 ray=reflect(-v,n);
                half fres=pow(1-saturate(dot(v,n)),4);
                half side=pow(saturate(dot(ray,normalize(half3(-.84,.53,.42)))),8);
                half glow=pow(saturate(dot(ray,normalize(half3(-.43,.41,.84)))),11);
                half3 pbr=UniversalFragmentPBR(d,s).rgb;
                half3 reflected=half3(1,.839,.68)*(.014h+fres*.125h+rub*.039h)*(side+.6h*glow)*smoothstep(.18h,.72h,s.smoothness);
                half3 result=CompressSpecular(pbr,.79h,1.27h)+s.albedo*(.105h+.078h*saturate(n.y))+reflected;
                return half4(MixFog(result,d.fogCoord),1);
            }
            ENDHLSL
        }
        UsePass "Universal Render Pipeline/Lit/ShadowCaster"
        UsePass "Universal Render Pipeline/Lit/DepthOnly"
        UsePass "Universal Render Pipeline/Lit/DepthNormals"
    }
    FallBack "Universal Render Pipeline/Lit"
}
