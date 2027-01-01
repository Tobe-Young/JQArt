Shader "Jade Studio/Atelier"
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
        _DetailAlbedoMapScale("Surface profile",Float)=1
        [Normal] _BumpMap("Normal",2D)="bump"{}
        _OcclusionMap("Roughness",2D)="gray"{}
        _DetailAlbedoMap("Fibre variation",2D)="gray"{}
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
            #pragma fragment JadeFragment
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE _MAIN_LIGHT_SHADOWS_SCREEN
            #pragma multi_compile _ _ADDITIONAL_LIGHTS_VERTEX _ADDITIONAL_LIGHTS
            #pragma multi_compile_fragment _ _ADDITIONAL_LIGHT_SHADOWS
            #pragma multi_compile_fragment _ _SHADOWS_SOFT _SHADOWS_SOFT_LOW _SHADOWS_SOFT_MEDIUM _SHADOWS_SOFT_HIGH
            #pragma multi_compile _ LIGHTMAP_ON
            #pragma multi_compile _ DIRLIGHTMAP_COMBINED
            #pragma multi_compile _ LIGHTMAP_SHADOW_MIXING
            #pragma multi_compile _ SHADOWS_SHADOWMASK
            #pragma multi_compile_fog
            #pragma multi_compile_fragment _ _SCREEN_SPACE_OCCLUSION
            #define _NORMALMAP 1
            #include "Packages/com.unity.render-pipelines.universal/Shaders/LitInput.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/Shaders/LitForwardPass.hlsl"
            float4 _JadeFootA, _JadeFootB;
            half SoleShadow(float2 p, float4 foot)
            {
                float2 delta=(p-foot.xy)*float2(8.5,6.2);
                return (half)(exp2(-dot(delta,delta))*foot.w);
            }
            half3 CompressSpecular(half3 c, half knee, half span)
            {
                half peak=max(c.r,max(c.g,c.b));
                half extra=max(0.0h,peak-knee);
                half mapped=min(peak,knee)+span*extra/(span+extra);
                return c*(mapped/max(peak,0.0001h));
            }
            half4 JadeFragment(Varyings i) : SV_Target {
                SurfaceData s;
                InitializeStandardLitSurfaceData(i.uv,s);
                InputData d;
                InitializeInputData(i,s.normalTS,d);
                half3 n=normalize(d.normalWS);
                half3 v=normalize(d.viewDirectionWS);
                half3 ray=reflect(-v,n);
                half nv=saturate(dot(n,v));
                float2 uv=i.uv;
                half3 colorTex=SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,uv).rgb;
                half rough=SAMPLE_TEXTURE2D(_OcclusionMap,sampler_OcclusionMap,uv).r;
                half pattern=SAMPLE_TEXTURE2D(_DetailAlbedoMap,sampler_DetailAlbedoMap,uv*float2(.73,1.33)).r;
                half fibers=SAMPLE_TEXTURE2D(_DetailAlbedoMap,sampler_DetailAlbedoMap,uv*float2(2.783,3.202)).r;
                half broad=pattern-.852h;
                half fine=fibers-.852h;
                half3 tint=_BaseColor.rgb;
                half grazing=pow(1-nv,3);
                half3 bounce=half3(1,.84,.666);
                half3 reflected=half3(0,0,0);
                half3 pbr;
                if(_DetailAlbedoMapScale<.5h){
                    // Porous satin walnut, including variations between the growth rings.
                    half grain=dot(colorTex,half3(.32,.58,.1))-.416h;
                    half density=clamp(1+grain*2.02h+broad*1.37h+fine*.71h,.35h,1.62h);
                    s.albedo=tint*density*lerp(half3(.978,.927,.862),half3(1.018,1.073,1.154),saturate(.5h+grain*4));
                    s.smoothness=clamp(_Smoothness+(.438h-rough)*1.28h+broad*.72h+fine*.51h,.2h,.77h);
                    s.occlusion=saturate(1+grain*1.47h);
                    half glancing=pow(saturate(dot(ray,normalize(half3(-1,.42,-.32)))),7);
                    half sky=pow(saturate(dot(ray,normalize(half3(-.37,.38,.91)))),6);
                    reflected=bounce*(glancing*(.06h+.21h*grazing)+sky*(.014h+.13h*grazing)*saturate(n.y))*s.smoothness
                        +s.albedo*(.12h+.11h*saturate(n.y));

                    // Six planks form one work surface. Keep marks continuous across the joints.
                    float3 pos=d.positionWS;
                    if (_Parallax>.05 && abs(pos.y-.803)<.038 && abs(pos.x)<1.212 && abs(pos.z)<.535) {
                        float2 coord=pos.xz/float2(2.42,1.068)+.5;
                        half4 map=SAMPLE_TEXTURE2D(_DetailMask,sampler_DetailMask,coord);
                        half trace=(map.r-.5h)*_Parallax;
                        half sheen=map.g;
                        half2 slopes=(map.ba-.5h)*_Parallax;
                        half flat=saturate(abs(n.y)*1.6);
                        float seam=abs(frac(pos.z/.178+.5)-.5)*.178;
                        half bevel=1-smoothstep(.00075,.0037,seam);
                        half lip=1-smoothstep(.0006,.009,min(1.21-abs(pos.x),.5335-abs(pos.z)));
                        half scar=saturate((trace-.063h)*3.6h);
                        half rubbed=saturate(sheen-.41h);
                        half joint=1-.52h*bevel;
                        half3 finish=s.albedo*half3(.203,.247,.297);
                        finish*=max(.18h,1+trace*2.75h+grain*.82h);
                        finish=lerp(finish,half3(.184,.092,.038)*density,scar*.81h);
                        finish+=half3(.019,.011,.005)*rubbed;
                        s.albedo=finish*joint*(1+lip*.29h);
                        s.smoothness=clamp(.36h+sheen*.384h+(.44h-rough)*.84h+.052h*lip-.21h*scar+.23h*grain,.22h,.79h);
                        s.occlusion*=joint*saturate(1+trace*1.5h);
                        n=normalize(n+float3(slopes.x,0,slopes.y)*flat*.77);
                        d.normalWS=n;
                        half3 r=reflect(-v,n);
                        half day=pow(saturate(dot(r,normalize(half3(-.83,.43,.36)))),7);
                        half side=pow(saturate(dot(r,normalize(half3(-.5,.54,.8)))),12);
                        half shine=smoothstep(.35h,.76h,s.smoothness);
                        reflected=s.albedo*(.055h+.065h*flat)+bounce*(day*.052h+side*.028h)*shine*joint;
                    }
                }else if(_DetailAlbedoMapScale<1.5h){
                    // Linen warp and weft. The silver edge is the diffuse return from very short fibres.
                    s.albedo=colorTex*tint*(.995h+fine*.66h);
                    s.smoothness=.15h+(.83h-rough)*.45h;
                    reflected=half3(.20,.22,.25)*pow(1-nv,2.3h)*saturate(.54h+n.y*.48h)+s.albedo*.265h+half3(.008,.009,.012)*(.6h+.4h*n.y);
                }else if(_DetailAlbedoMapScale<2.5h){
                    s.albedo=tint*(1+(colorTex.r-.565h)*.81h);
                    s.smoothness=saturate(_Smoothness+(.246h-rough)*1.84h);
                    half thin=pow(saturate(dot(ray,normalize(half3(-1,.59,-.26)))),18);
                    reflected=half3(.93,.939,.924)*(.032h+thin*.27h+grazing*.091h);
                    // Wide softbox reflected in the polished, brushed steel of the tool.
                    half steel=smoothstep(.44h,.60h,tint.g)*smoothstep(.44h,.60h,tint.b);
                    half softbox=pow(saturate(dot(ray,normalize(half3(-.74,.33,-.54)))),3.5h);
                    half backfill=pow(saturate(dot(ray,normalize(half3(.8,-.36,-.45)))),5.0h);
                    reflected+=steel*half3(.94,.978,1.02)*(.156h+.36h*softbox+.20h*backfill+.072h*nv+(.35h-rough)*.26h);
                }else{
                    s.albedo=tint*colorTex;
                    reflected=s.albedo*.055h;
                    s.smoothness=clamp(_Smoothness+(.71h-rough)*.72h,.23h,.44h);
                }
                pbr=UniversalFragmentPBR(d,s).rgb;
                half3 result=CompressSpecular(pbr,.76h,1.24h)+reflected;
                if (_DetailAlbedoMapScale>=2.5h)
                {
                    // The screen shadow of this forward-only floor can be empty
                    // in deferred rendering. Read the actual moving casters from
                    // the main atlas, independently of the baked window lattice.
                    half vis=1.0h;
                    if (GetMainLightShadowParams().x > 0)
                    {
                        half slice = _CascadeShadowSplitSphereRadii.x > 0 ? ComputeCascadeIndex(d.positionWS) : 0;
                        float4 coord=mul(_MainLightWorldToShadow[slice],float4(d.positionWS,1));
                        vis=SampleShadowmap(TEXTURE2D_ARGS(_MainLightShadowmapTexture, sampler_LinearClampCompare),
                                            coord,GetMainLightShadowSamplingData(),GetMainLightShadowParams(),false);
                    }
                    half contact=max(SoleShadow(d.positionWS.xz,_JadeFootA),SoleShadow(d.positionWS.xz,_JadeFootB));
                    float wall=min(d.positionWS.x+2.53,2.81-d.positionWS.x);
                    half edge=smoothstep(0,.52,wall);
                    half window=1-smoothstep(-2.6,2.6,d.positionWS.x);
                    result*=lerp(.49h,1.0h,vis)*(1.0h-.46h*contact);
                    result*=lerp(.69h,1.0h,edge)*lerp(.94h,1.13h,window);
                }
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
