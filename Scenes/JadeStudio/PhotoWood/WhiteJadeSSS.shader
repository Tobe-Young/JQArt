Shader "Jade Studio/White Jade SSS"
{
    Properties
    {
        [Header(White Jade SSS)]
        [ToggleUI] _SSSEnabled("Enable SSS", Float)=1
        _SSSStrength("SSS Strength",Range(0,1))=1
        _SSSRadiusMM("SSS Radius (mm)",Range(0.2,12))=4.35
        [Header(Jade Refraction)]
        _JadeOptics("Strength / IOR / Blur / Depth mm",Vector)=(.85,1.61,.34,7.5)
        [Space(8)]
        [MainTexture] _BaseMap("Jade clouds",2D)="white"{}
        [MainColor] _BaseColor("Base tint",Color)=(.975,.974,.981,1)
        _Smoothness("Polish",Range(0,1))=.64
        _Metallic("Metallic",Range(0,1))=0
        [HideInInspector] _Cull("Cull",Float)=2
        [HideInInspector] _Surface("Surface",Float)=0
        [HideInInspector] _Cutoff("Cutoff",Float)=.5
        [HideInInspector] _SpecColor("Specular",Color)=(.2,.2,.2,1)
        _DetailAlbedoMapScale("Surface profile",Float)=1
        [Normal] _BumpMap("Normal",2D)="bump"{}
        _OcclusionMap("Roughness",2D)="gray"{}
        [NoScaleOffset] _DetailAlbedoMap("Fibre variation",2D)="gray"{}
        [NoScaleOffset] _DetailMask("Flush gold coverage (R)",2D)="black"{}
        [NoScaleOffset] _ParallaxMap("Stone micro finish RG, clouds B, crystals A",2D)="gray"{}
        _Parallax("Micro polish",Range(0,1.6))=1
        _OcclusionStrength("Jade light transmission", Range(0,1))=1
        _BumpScale("Mineral cloud contrast",Range(0,1.6))=1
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
            #pragma target 3.5
            #pragma editor_sync_compilation
            #pragma vertex JadeSurfaceVertex
            #pragma fragment JadeFragment
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE _MAIN_LIGHT_SHADOWS_SCREEN
            #pragma multi_compile _ _ADDITIONAL_LIGHTS_VERTEX _ADDITIONAL_LIGHTS
            #pragma multi_compile_fragment _ _ADDITIONAL_LIGHT_SHADOWS
            #pragma multi_compile_fragment _ _SHADOWS_SOFT _SHADOWS_SOFT_LOW _SHADOWS_SOFT_MEDIUM _SHADOWS_SOFT_HIGH
            #pragma multi_compile_fog
            #pragma multi_compile_fragment _ _SCREEN_SPACE_OCCLUSION
            // Reuse the unused URP clearcoat and detail-normal offsets. No coat pass.
            #define _ClearCoatMask _SSSStrength
            #define _ClearCoatSmoothness _SSSRadiusMM
            #define _DetailNormalMapScale _SSSEnabled
            // The fibre map uses object space. Its unused tiling vector keeps
            // the optics in the existing URP Lit per-material buffer layout.
            #define _DetailAlbedoMap_ST _JadeOptics
            #include "Packages/com.unity.render-pipelines.universal/Shaders/LitInput.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/Shaders/LitForwardPass.hlsl"
            half3 CompressSpecular(half3 c, half knee, half span)
            {
                half peak=max(c.r,max(c.g,c.b));
                half extra=max(0.0h,peak-knee);
                half mapped=min(peak,knee)+span*extra/(span+extra);
                return c*(mapped/max(peak,0.0001h));
            }
            
            #include "WorkshopReflections.hlsl"
            Varyings JadeSurfaceVertex(Attributes input, out float2 optical : TEXCOORD4){
                optical=input.dynamicLightmapUV;
                // Two imported parts have a uniform thickness tag. Recover a taper
                // from their measured cross sections in the local frame of this pot.
                float reach=length(input.positionOS.xy)*1000.0;
                float wall=optical.x*32.0;
                if(optical.y>.92 && optical.y<1.01 && reach>50.0){
                    if(abs(wall-4.2)<.005){
                        float tip=smoothstep(79.0,110.0,reach);
                        optical.x=lerp(5.6,2.15,tip)/32.0;
                    }else if(abs(wall-12.0)<.005){
                        float root=1.0-smoothstep(65.0,91.0,reach);
                        float curl=smoothstep(132.0,148.0,reach);
                        optical.x=(10.6+3.6*root-5.3*curl)/32.0;
                    }
                }
                Varyings o=LitPassVertex(input);
                // The inlay mask occupies UV1. UV2 carries the original optical thickness.
                o.uv=input.staticLightmapUV;
                return o;
            }
            float4 _InlayTipWS;
            float4 _JadePass;
            float4 _JadeCutAndSeat;
            TEXTURE2D(_JadeTrack); SAMPLER(sampler_JadeTrack);
            // Optical depth controls how much subsurface light survives through the wall.
            // Diffuse incoming light only. The two tangent-space rings approximate
            // a radial diffusion profile in metres, independent of screen size.
            half JadeShadowTap(float3 p, half center)
            {
                #if defined(MAIN_LIGHT_CALCULATE_SHADOWS) && !defined(_MAIN_LIGHT_SHADOWS_SCREEN)
                    float4 sc = TransformWorldToShadowCoord(p);
                    if (BEYOND_SHADOW_FAR(sc)) return center;
                    half vis = SAMPLE_TEXTURE2D_SHADOW(_MainLightShadowmapTexture, sampler_LinearClampCompare, sc.xyz);
                    return lerp(1.0h, vis, GetMainLightShadowParams().x);
                #else
                    return center;
                #endif
            }

            half JadeDisk(float3 p, float3 dx, float3 dy, half center)
            {
                return 0.25h * (JadeShadowTap(p + dx, center) + JadeShadowTap(p - dx, center)
                              + JadeShadowTap(p + dy, center) + JadeShadowTap(p - dy, center));
            }

            half3 JadeVisibility(float3 p, half3 n, float radius, half center)
            {
                float3x3 frame = GetLocalFrame(n);
                float3 x = frame[0] * radius;
                float3 y = frame[1] * radius;
                half nearLight = JadeDisk(p, x * 0.46, y * 0.46, center);
                half farLight = JadeDisk(p, (x+y) * 1.13, (y-x) * 1.13, center);
                // The blue channel has the shortest mean free path.
                return lerp(lerp(center,nearLight,0.61h),farLight,half3(0.42h,0.35h,0.26h));
            }

            // Work in linear light for the jade only. This project uses a gamma framebuffer.
            half3 JadeLinear(half3 c)
            {
                #if defined(UNITY_COLORSPACE_GAMMA)
                    return SRGBToLinear(c);
                #else
                    return c;
                #endif
            }
            half3 JadeOutput(half3 c)
            {
                #if defined(UNITY_COLORSPACE_GAMMA)
                    return LinearToSRGB(max(c,0.0h));
                #else
                    return c;
                #endif
            }

            // Single- and multiple-scatter contributions. Thin sections transmit most
            // when illuminated from behind, while a dense core retains its modelling.
            half3 JadeIrradiance(Light lamp, half3 visibility, half3 n, half3 v,
                                 half3 tau, half spread)
            {
                half mu=dot(n,lamp.direction);
                half3 flux=lamp.color*lamp.distanceAttenuation;
                half energy=dot(flux,half3(.2126,.7152,.0722));
                flux=lerp(energy.xxx,flux,.32h)/(1.0h+.19h*energy);
                half shallow=saturate((mu+.12h*spread)/(1.0h+.12h*spread));
                half deep=saturate((mu+.63h*spread)/(1.0h+.63h*spread));
                half front=lerp(shallow,deep,.46h);
                half back=smoothstep(-.10h,.88h,-mu);
                half alignment=saturate(dot(-lamp.direction,v));
                half phase=.20h+.46h*alignment*alignment;
                half3 incident=lerp(visibility,1.0h,back*.73h);
                return flux*(.132h*front*visibility + .71h*tau*incident*back*phase);
            }

            // Multiple optical depths sampled in object space, with a common refracted
            // direction. Aligned fine fibres lie inside a much slower cloud pattern.
            half JadeInclusions(float3 p)
            {
                float2 a=float2(p.x+.38*p.z, p.y-.59*p.z);
                float2 b=float2(p.x*-.36+p.y*.84+p.z*.42,p.z+.27*p.x);
                half2 field=SAMPLE_TEXTURE2D(_ParallaxMap,sampler_ParallaxMap,a*10.2).ba;
                // Warp with another low-frequency cloud. Crystal alpha is high frequency
                // and would alias the whole vein field at close range.
                half drift=SAMPLE_TEXTURE2D(_ParallaxMap,sampler_ParallaxMap,b*8.4+.38).b;
                float2 warp=(float2(field.x,drift)-.524)*.13;
                half tuft=SAMPLE_TEXTURE2D(_ParallaxMap,sampler_ParallaxMap,b*21.0+warp).b;
                half fibre=SAMPLE_TEXTURE2D(_ParallaxMap,sampler_ParallaxMap,
                              float2(a.x+.53*a.y,a.y-.53*a.x)*float2(23,94)+warp*1.9).b;
                return (field.x-.525h)*.54h+(tuft-.525h)*.31h+(fibre-.525h)*.15h;
            }

            half3 JadeScatter(InputData d, Light key, half3 n, half3 v, float mm,
                              half density, half limb, half amount, half3 body)
            {
                float radiusMM=max(.2,_SSSRadiusMM)/density;
                half spread=saturate(radiusMM*.18)*amount;
                // Peripheral paths shorten most where a small cross section curves away.
                half taper=1.0h-smoothstep(2.8h,8.5h,mm);
                float path=mm*(1.0-limb*(.34h+.18h*taper));
                half3 tau=exp(-path/(radiusMM*float3(1.042,1.022,.977)));
                tau*=amount*_OcclusionStrength;
                half3 vis=JadeVisibility(d.positionWS,n,radiusMM*.001*amount,key.shadowAttenuation);
                half3 direct=JadeIrradiance(key,vis,n,v,tau,spread);
                #if defined(_ADDITIONAL_LIGHTS)
                    uint count=GetAdditionalLightsCount();
                    for(uint ix=0u; ix<count; ++ix)
                    {
                        Light localLamp=GetAdditionalLight(ix,d.positionWS,half4(1,1,1,1));
                        direct+=JadeIrradiance(localLamp,localLamp.shadowAttenuation.xxx,n,v,tau,spread);
                    }
                #endif
                half sky=saturate(.5h+.5h*n.y);
                // Indirect subsurface return saturates in thick pieces, whereas
                // the window transmission dies out exponentially with path length.
                half aperture=saturate(dot(n,normalize(half3(.87h,.46h,-.16h)))*.5h+.5h);
                half3 ambient=lerp(half3(.079h,.081h,.099h),half3(.325h,.329h,.359h),sky);
                ambient*=.67h+.40h*aperture;
                half3 multi=(1.0h-tau)*half3(1.0h,.98h,.946h)*spread*(.058h-.024h*sky+.112h*smoothstep(7.5h,14.0h,mm));
                half3 through=tau*half3(1.044h,1.026h,.974h)
                              *(.135h+.192h*limb+.127h*taper)*(.59h+.5h*aperture);
                // Thin sections receive more of the sky through the opposite surface.
                half skyBack=smoothstep(-.24h,.91h,dot(-n,key.direction));
                through+=tau*taper*(.058h+.125h*skyBack)*(.23h+.77h*limb);
                // Indirect return is obstructed by the cloth under the vessel.
                // Direct illumination is still driven by URP and shadow-map visibility.
                half bounce=WorkshopReturn(d.positionWS,n);
                return body*((ambient+multi+through)*bounce+direct*lerp(.52h,1.0h,bounce));
            }

            // The small polished finial spreads the same incoming light over a
            // curved surface. Use a broad wing and a softer core, in reflection
            // space, so the glints travel with the view rather than the texture.
            half LidGlint(half3 r, half3 axis, half falloff)
            {
                half spread = 1.0h-saturate(dot(r,axis));
                return .64h*exp2(-spread*falloff)+.36h*exp2(-spread*falloff*.325h);
            }
            half LidSheen(half3 r, half3 v, half polish)
            {
                half finish=lerp(.52h,1.16h,polish);
                half facing=smoothstep(-.62h,.62h,v.z);
                half keyA=LidGlint(r,normalize(half3(-.792h,.605h,.144h)),19.0h*finish);
                half keyB=LidGlint(r,normalize(half3(.792h,.605h,-.144h)),19.0h*finish);
                half fillA=LidGlint(r,normalize(half3(.606h,.424h,.674h)),39.0h*finish);
                half fillB=LidGlint(r,normalize(half3(-.606h,.424h,-.674h)),39.0h*finish);
                return lerp(.533h*keyB+.265h*fillB,.51h*keyA+.23h*fillA,facing);
            }

            // Sample the workshop along the bent light path. The body is a
            // scattering wall, the finial is approximately a solid sphere.
            half3 RefractedWorkshop(half3 diffuse, float3 pos, float3 T, float3 N,
                                    float ior, float wallMM, half density, half knob,
                                    half3 tint, half strength)
            {
                float cosT = saturate(-dot(N,T));
                float pathMM = wallMM / max(.5,cosT);
                // For a sphere the outward normal at the far intersection is
                // N + 2 cos(theta_t) T. Follow the exit ray back into air.
                float3 exitNormal = normalize(N + 2.0*cosT*T);
                float3 exitRay = refract(T,-exitNormal,ior);
                float3 dir = normalize(lerp(T,exitRay,knob));
                float attenuation = max(1.0,_JadeOptics.w) / density;
                half trans = exp(-pathMM / attenuation);
                half blur = clamp(_JadeOptics.z + .23h*(1.0h-trans),.16h,.95h);
                half3 env = JadeLinear(GlossyEnvironmentReflection(dir,pos,blur,1.0h));
                env = CompressSpecular(env,.67h,.48h);
                half luma = dot(env,half3(.2126h,.7152h,.0722h));
                // Multiple scattering washes out recognisable background detail.
                half3 incoming = lerp(luma.xxx,env,.25h);
                half2 panes = WorkshopWindows(dir,min(.98h,blur+.42h));
                incoming += dot(panes,half2(.56h,.43h))*half3(.95h,.98h,1.0h);
                half3 filtered = tint * (.19h + 1.13h*incoming);
                half bend = saturate(length(T+N)*1.61h);
                half weight = strength * trans * (.32h+.55h*bend);
                return lerp(diffuse,filtered*WorkshopReturn(pos,N),weight);
            }

            half4 JadeFragment(Varyings i, float2 optical : TEXCOORD4) : SV_Target {
                SurfaceData s;
                InitializeStandardLitSurfaceData(i.uv,s);
                InputData d;
                InitializeInputData(i,s.normalTS,d);
                float3 bench=JadeBenchPoint(d.positionWS);
                half3 n=normalize(d.normalWS);
                half3 v=normalize(d.viewDirectionWS);
                half3 r=reflect(-v,n);
                half nv=saturate(dot(n,v));
                half edge=pow(1-nv,3);
                Light key=GetMainLight(d.shadowCoord);
                half ndl=dot(n,key.direction);
                // Large rectangular window reflection and a broad, softer return from the wall.
                half3 neutral=half3(1.0,.946,.83);
                half3 L=normalize(half3(-1,.57,-.21));
                half3 rimL=normalize(half3(.55,.86,.43));
                half win=smoothstep(.60,.84,-r.x)*smoothstep(-.13,.21,r.y)*(1-smoothstep(.57,.79,r.y));
                half rim=pow(saturate(dot(r,rimL)),18);
                half3 src=UniversalFragmentPBR(d,s).rgb;
                float3 p=TransformWorldToObject(d.positionWS)*8.75;
                half3 weights=pow(abs(TransformWorldToObjectNormal(n)),5.0h);
                weights/=max(dot(weights,half3(1,1,1)),.001h);
                half cloud=dot(weights,half3(SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,p.yz).r,
                                             SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,p.xz).r,
                                             SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,p.xy).r));
                half vein=SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,p.xy*3.2+p.z*.65).r;
                half flecks=SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,p.xz*9.1+p.y*4.7).r;
                half tone=cloud-.936h;
                half3 result=0;
                if(_Metallic>.9h)
                {
                    result=WorkshopGold(d.positionWS,n,v,key);
                }
                else if(_DetailAlbedoMapScale>1.5h)
                {
                    half3 gem=_BaseColor.rgb;
                    half gleam=saturate(.54h+.44h*dot(n,-L));
                    half3 inner=gem*(.36h+gleam*.74h+tone*1.6h)*(.84h+.16h*nv);
                    result=CompressSpecular(src,.39h,.64h)*.46h+inner*1.18h;
                    result+=neutral*(win*.36h+edge*.135h+pow(saturate(dot(L,r)),89)*.55h+rim*.15h);
                }
                else
                {
                    half amount=step(.5h,_SSSEnabled)*saturate(_SSSStrength);
                    float mm=lerp(5.8,clamp(32.0*optical.x,.35,32.0),step(.6,optical.y));
                    float3 localPos=p/8.75;
                    half limb=1.0h-smoothstep(.04h,.78h,nv);
                    half refraction=saturate(_JadeOptics.x)*saturate(_OcclusionStrength);
                    float ior=clamp(_JadeOptics.y,1.01,2.4);
                    float3 bent=refract(-normalize((float3)v),normalize((float3)n),refraction>0.0h?rcp(ior):.637);
                    float3 ray=TransformWorldToObjectDir(bent,true);
                    float travelMM=mm/lerp(1.0,max(.5,-dot(bent,n)),refraction);
                    float3 travel=ray*(.001*min(travelMM,_SSSRadiusMM*1.55));
                    half fibres=.46h*JadeInclusions(localPos+travel*.11)
                               +.34h*JadeInclusions(localPos+travel*.45)
                               +.20h*JadeInclusions(localPos+travel*.86);
                    // Semi-opaque white tufts return more diffuse light, while clearer
                    // material admits more light from behind. Keep the two effects distinct.
                    half inclusions=clamp(fibres*.65h+tone*.98h+(vein-.936h)*.64h,-.235h,.235h)*_BumpScale;
                    half density=clamp(1.0h+inclusions*.59h,.73h,1.30h);
                    half3 body=JadeLinear(_BaseColor.rgb);
                    body*=half3(1.012h,1.005h,1.007h)+inclusions*half3(1.08h,.95h,.81h)+(flecks-.936h)*.265h;
                    half3 stoneLight=JadeScatter(d,key,n,v,mm,density,limb,amount,body);
                    // A broad window key and a cool edge return, independent of
                    // the optional URP additional-light pass on mobile.
                    half window=saturate(dot(n,half3(-.64h,.66h,-.39h)));
                    half edgeLight=saturate(dot(n,half3(.77h,.45h,.45h)));
                    half3 softLight=half3(1.0h,.87h,.66h)*(.175h*window)
                                   +half3(.54h,.76h,.98h)*(.22h*edgeLight*limb);
                    stoneLight=lerp(stoneLight,stoneLight*.91h+body*softLight,_JadeLift);
                    // This model is Z-up in object space. Feather into the
                    // stepped lid seat at 108-113 mm; the gem is a separate mesh.
                    half knob=smoothstep(.1082,.1130,localPos.z)
                              *(1.0h-smoothstep(.0165,.0190,length(localPos.xy)));
                    UNITY_BRANCH if(refraction>0.0h)
                    {
                        stoneLight=RefractedWorkshop(stoneLight,d.positionWS,bent,normalize((float3)n),
                                                    ior,mm,density,knob,body,refraction);
                    }
                    // Preserve the tool and base contact shadows on transmitted light.
                    stoneLight*=lerp(.45h,1.0h,smoothstep(.8698,.884,d.positionWS.y));
                    // Indirect return from the ivory seat under the knob.
                    // Cosine-weighted diffuse bounce plus short-range scattering.
                    half seat=1.0h-smoothstep(-.82h,.58h,n.y);
                    half3 bounce=half3(.269h,.262h,.245h)*seat*(.42h+.58h*amount);
                    stoneLight+=knob*bounce*body;

                    float3 q=localPos*37.5;
                    half4 yz=SAMPLE_TEXTURE2D(_ParallaxMap,sampler_ParallaxMap,q.yz);
                    half4 xz=SAMPLE_TEXTURE2D(_ParallaxMap,sampler_ParallaxMap,q.xz);
                    half4 xy=SAMPLE_TEXTURE2D(_ParallaxMap,sampler_ParallaxMap,q.xy);
                    half4 micro=yz*weights.x+xz*weights.y+xy*weights.z;
                    half3 slope=half3(0,yz.r-.5,yz.g-.5)*weights.x+half3(xz.r-.5,0,xz.g-.5)*weights.y+half3(xy.r-.5,xy.g-.5,0)*weights.z;
                    half3 pn=normalize(n+TransformObjectToWorldDir(slope,true)*min(.014h,length(slope)*.09h)*_Parallax);
                    half crystal=(micro.a-.5h)*_Parallax;
                    half3 refl=reflect(-v,pn);
                    // Diffuse body, polished surface and gold see the same apertures.
                    half polish=saturate(_Smoothness+.052h*crystal);
                    half2 glass=WorkshopWindows(refl,lerp(.78h,.18h,polish));
                    half2 satin=WorkshopWindows(refl,.94h);
                    half3 reflected=JadeLinear(CompressSpecular(src,.32h,.59h))*.038h;
                    half skyLobe=pow(saturate(dot(refl,normalize(half3(.60h,.758h,-.255h)))),15.0h);
                    half lit=key.distanceAttenuation*key.shadowAttenuation*saturate(ndl*3.5h);
                    half keyGloss=pow(saturate(dot(refl,key.direction)),lerp(24.0h,84.0h,polish));
                    half rear=WorkshopPanel(refl,normalize(half3(.71,.62,-.33)),half2(.217,.21),.47h);
                    half peak=dot(glass,half2(.304h,.238h))+dot(satin,half2(.24h,.127h))+.41h*rear;
                    half fresnel=.042h+.21h*edge;
                    half sheen=(.49h+.68h*polish)*(peak+.189h*skyLobe+.147h*keyGloss*lit);
                    UNITY_BRANCH if(knob>0.0h)
                    {
                        half curved=LidSheen(refl,v,polish)+.066h*keyGloss*lit+.028h*skyLobe;
                        sheen=lerp(sheen,curved,knob);
                    }
                    sheen*=1.0h+(.30h-.18h*knob)*crystal;
                    reflected+=half3(.969h,.985h,1.0h)*(sheen+fresnel*.294h)*WorkshopReturn(d.positionWS,n);
                    half grain=(micro.b-.524h)*.068h+crystal*.057h;
                    half3 lightOut=stoneLight*(1.0h-.37h*fresnel+grain*_BumpScale)+reflected;
                    result=JadeOutput(CompressSpecular(lightOut,.72h,.32h));
                    half seatedGold=0;
                    if((_JadePass.w>.5 || _JadePass.z>.5) && bench.z<-.176 && optical.y>.65 && optical.y<.82){
                        float2 patchUV=float2(bench.x,dot(bench.yz-float2(.964,-.19),float2(.64,.768375)))/.028+.5;
                        // Preserve a solid channel floor for oblique visitor views.
                        // R is the station along the stroke, B its narrow footprint.
                        half3 track=SAMPLE_TEXTURE2D_LOD(_JadeTrack,sampler_JadeTrack,patchUV,0).rgb;
                        half cutMask=track.b*smoothstep(-.003h,.003h,_JadeCutAndSeat.x-track.r)
                                     *step(.0001h,_JadeCutAndSeat.x);
                        seatedGold=track.b*smoothstep(-.003h,.003h,_JadeCutAndSeat.y-track.r)
                                   *step(.0001h,_JadeCutAndSeat.y);
                        half lip=4.0h*track.b*(1.0h-track.b);
                        half3 bed=result*(.42h+.22h*lip)+half3(.046h,.039h,.026h);
                        result=lerp(result,bed,saturate(cutMask-seatedGold));
                        half ground=smoothstep(track.r-.025,track.r+.025,_JadePass.x);
                        half buff=smoothstep(.975-track.r,1.025-track.r,_JadePass.y);
                        half haze=smoothstep(.04h,.75h,track.g)*ground*(1-buff)*_JadePass.z;
                        result=lerp(result,result*.78h+half3(.106,.104,.098)+crystal*.069h,haze);
                    }
                    // R is the original workshop ornament, G is the supplied model's UV-mapped gold.
                    half3 patterns=SAMPLE_TEXTURE2D(_DetailMask,sampler_DetailMask,i.uv).rgb;
                    half imported=step(.90h,optical.y);
                    half cover=lerp(patterns.r*step(.01h,i.uv.y),patterns.g,imported);
                    // These two returns are now continuous gold ribbons in the
                    // model. Suppress just their obsolete tips in the shoulder mask.
                    float2 curl=float2(abs(i.uv.x*4096-1024),(1-i.uv.y)*4096);
                    if(optical.y>.65 && optical.y<.82 && curl.x>87 && curl.x<115 && curl.y>216 && curl.y<284)
                        cover=0;
                    if(imported>.5h){
                        half3 stone=WorkshopCabochon(d.positionWS,n,v,half3(.66,.175,.086),key);
                        result=lerp(result,stone,patterns.b);
                        cover*=1-patterns.b;
                    }
                    if(optical.y>1.2)cover=1;
                    cover=max(cover,seatedGold);
                    half3 alloy=WorkshopGold(d.positionWS,n,v,key);
                    result=lerp(result,alloy,saturate(cover));
                }
                if(_InlayTipWS.w>0.0){
                    // Millimetre-scale, penumbra-softened contact term, limited to the moving tip.
                    float3 q=(bench-_InlayTipWS.xyz)*1000;
                    float3 direction=normalize(float3(.95,-.23,-.26));
                    float along=clamp(dot(q,direction),0,10);
                    float3 delta=q-direction*along;
                    float radius=.52+.16*along;
                    float occlusion=.31*exp(-dot(delta,delta)/(radius*radius))*saturate(1-along*.095);
                    occlusion+=.24*exp(-dot(q,q)*.52);
                    result*=1-occlusion;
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


