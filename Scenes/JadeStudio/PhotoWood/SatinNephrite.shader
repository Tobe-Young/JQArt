Shader "Jade Studio/Satin Nephrite"
{
    Properties
    {
        [MainTexture] _BaseMap("Jade clouds",2D)="white"{}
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
        [NoScaleOffset] _DetailMask("Flush gold coverage (R)",2D)="black"{}
        [NoScaleOffset] _ParallaxMap("Stone micro finish RG, clouds B, crystals A",2D)="gray"{}
        _Parallax("Micro polish",Range(0,1.6))=1
        _OcclusionStrength("Jade light transmission", Range(0,1))=1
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
            #include "Packages/com.unity.render-pipelines.universal/Shaders/LitInput.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/Shaders/LitForwardPass.hlsl"
            #include "WorkshopReflections.hlsl"
            half3 CompressSpecular(half3 c, half knee, half span)
            {
                half peak=max(c.r,max(c.g,c.b));
                half extra=max(0.0h,peak-knee);
                half mapped=min(peak,knee)+span*extra/(span+extra);
                return c*(mapped/max(peak,0.0001h));
            }
            
            // Both engraved masks and the final set wire use the jade's shading plane.
            // Variation comes from polish grain, the sun and the window, never the distance to an outline.
            half3 FlushGold(float3 posWS, half3 N, half3 V, Light key) {
                half3 R=reflect(-V,N);
                float3 cell=posWS*float3(7800,4300,6900);
                float3 rnd=frac(floor(cell)*float3(.1031,.1030,.0973));
                rnd+=dot(rnd,rnd.yzx+33.33);
                half grain=(frac((rnd.x+rnd.y)*rnd.z)-.5)*(1-smoothstep(.17,1.23,length(fwidth(cell))));
                half nl=saturate(dot(N,key.direction));
                half visibility=key.shadowAttenuation*key.distanceAttenuation;
                half sun=pow(saturate(dot(R,key.direction)),72.0h)*visibility;
                half pane=pow(saturate(dot(R,normalize(half3(-.88,.42,-.25)))),13.0h);
                half sky=pow(saturate(dot(R,normalize(half3(.28,.82,-.48)))),8.0h);
                half grazing=pow(1.0h-saturate(dot(N,V)),4.0h);
                // Opposing reflected window openings on the two faces of the vessel.
                half box=(1-smoothstep(.17h,.35h,abs(abs(R.x)-.76h)))*(1-smoothstep(.26h,.48h,abs(R.y-.39h)));
                half3 metal=half3(.96h,.622h,.216h);
                half3 light=metal*(.132h+.142h*saturate(.48h+R.y*.52h)+.16h*nl*visibility);
                light+=metal*(.76h*pane+.44h*sky+.74h*box)+key.color*metal*(.69h*sun);
                return light*(1.0h+grain*.50h)+half3(1,.88,.63)*(.092h*grazing+.115h*pane+.19h*box);
            }
            Varyings JadeSurfaceVertex(Attributes input, out float2 optical : TEXCOORD4){
                optical=input.dynamicLightmapUV;
                Varyings o=LitPassVertex(input);
                o.uv=input.staticLightmapUV;
                return o;
            }
            float4 _InlayTipWS;
            float4 _JadePass;
            TEXTURE2D(_JadeTrack); SAMPLER(sampler_JadeTrack);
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
                half horizon=saturate(n.y*.5+.5);
                half win=smoothstep(.60,.84,-r.x)*smoothstep(-.13,.21,r.y)*(1-smoothstep(.57,.79,r.y));
                half soft=pow(saturate(dot(r,L)),10);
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
                    result=FlushGold(d.positionWS,n,v,key);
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
                    // Layered nephrite: cloudy mineral inclusions and a soft optical transition at grazing angles.
                    half3 base=_BaseColor.rgb;
                    half wrap=saturate((ndl+.52h)/1.52h);
                    half side=saturate(dot(n,L)*.5h+.5h);
                    half absorb=1.0h-(1-horizon)*(1-horizon)*.16h;
                    half3 bulk=base*(.505h+.225h*horizon+.095h*side+.23h*wrap*lerp(.69h,1.0h,key.shadowAttenuation));
                    bulk*=lerp(half3(.86,.89,.945),half3(1.0,1.0,1.015),horizon);
                    bulk*=1+tone*.48h+(vein-.936h)*.16h+(flecks-.936h)*.062h;
                    half glint=pow(saturate(dot(r,L)),139)*.48h+win*.25h+soft*.079h+rim*.16h;
                    // UV3.x stores inward ray thickness in units of 32 mm. Procedural ribbons
                    // without this channel inherit a body-wall value rather than glowing.
                    float mm=lerp(5.8,clamp(32.0*optical.x,.35,32.0),step(.6,optical.y));
                    half forwardScatter=pow(saturate(dot(-key.direction,v)),3.0h);
                    half limb=1.0h-smoothstep(.04h,.74h,nv);
                    half back=smoothstep(-.28h,.84h,-ndl);
                    half density=clamp(1.0h+.67h*tone+.16h*(vein-.936h),.82h,1.13h);
                    // Shorter optical path at grazing angles, longer through massive stone.
                    half3 through=exp2(-mm*density*(1.0h-.46h*limb)*half3(.142,.169,.208));
                    half lightGate=lerp(key.shadowAttenuation,1.0h,back*.66h);
                    half3 transmission=through*key.color*key.distanceAttenuation*lightGate*
                        ((.105h+.166h*limb+.215h*forwardScatter)*back+.055h*wrap);
                    half3 fill=through*half3(.80h,.94h,1.0h)*(.069h+.164h*limb)*(.55h+.45h*side);
                    half3 milk=bulk*half3(.91h,.983h,1.196h);
                    result=absorb*(milk*.957h+CompressSpecular(src,.45h,.60h)*.16h)
                        +half3(1,.99,.985)*glint+base*edge*.059h+_OcclusionStrength*(transmission+fill);
                    result*=lerp(.70h,1.0h,smoothstep(.8698,.878,d.positionWS.y));
                    // Object-locked polish, independent of the ornament UV seam.
                    float3 q=TransformWorldToObject(d.positionWS)*37.5;
                    half4 yz=SAMPLE_TEXTURE2D(_ParallaxMap,sampler_ParallaxMap,q.yz);
                    half4 xz=SAMPLE_TEXTURE2D(_ParallaxMap,sampler_ParallaxMap,q.xz);
                    half4 xy=SAMPLE_TEXTURE2D(_ParallaxMap,sampler_ParallaxMap,q.xy);
                    half4 micro=yz*weights.x+xz*weights.y+xy*weights.z;
                    half4 sub=SAMPLE_TEXTURE2D(_ParallaxMap,sampler_ParallaxMap,float2(q.x*.74+q.z*.33,q.y*.68-q.x*.36)*.43);
                    half3 slope=half3(0,yz.r-.5,yz.g-.5)*weights.x+half3(xz.r-.5,0,xz.g-.5)*weights.y+half3(xy.r-.5,xy.g-.5,0)*weights.z;
                    half3 pn=normalize(n+TransformObjectToWorldDir(slope,false)*.073h*_Parallax);
                    half crystal=(micro.a-.5h)*_Parallax;
                    half cloudlet=(micro.b-.5h)*.071h+(sub.b-.5h)*.078h+(sub.a-.5h)*.034h;
                    half detail=saturate((.46h-length(_WorldSpaceCameraPos-d.positionWS))/.21h);
                    half3 refl=reflect(-v,pn);
                    // Slightly frosted rectangular reflections follow the polished surface.
                    half aperture=1-smoothstep(.126h,.252h,abs(abs(refl.x)-.773h));
                    aperture*=1-smoothstep(.246h,.394h,abs(refl.y-.40h));
                    aperture*=smoothstep(.08h,.32h,abs(refl.z));
                    result+=half3(.94h,.973h,1.0h)*aperture*lerp(.155h,.298h,step(0,refl.x));
                    half3 disk=normalize(half3(-.245,.625,-.746));
                    half reflected=pow(saturate(dot(refl,disk)),23);
                    half lightstrip=exp2(-44*abs(refl.x+.228h))*smoothstep(.15,.71,refl.y)*saturate(-refl.z);
                    
                    half satin=pow(saturate(dot(refl,normalize(half3(-.42,.79,-.45)))),7);
                    half mote=smoothstep(.146,.331,crystal+.15h*(sub.a-.5h));
                    half lustre=(.031h+.19h*reflected+.075h*satin+.081h*lightstrip)*(.92h+.55h*crystal);
                    result*=1+cloudlet*.78h+crystal*.039h;
                    result=lerp(result,result*half3(.886,.902,.936),detail);
                    result=CompressSpecular(result,.79h,.34h);
                    half amber=pow(saturate(dot(refl,normalize(half3(-.36,.71,-.60)))),18);
                    half oval=pow(saturate(dot(refl,normalize(half3(-.28,.71,-.635)))),120);
                    half bounce=pow(saturate(dot(refl,normalize(half3(-.68,.508,-.54)))),74);
                    half facing=smoothstep(-.19,.30,refl.x);
                    result*=lerp(1.0h,1.0h-.158h*facing,detail);
                    result+=half3(1,.985,.972)*(.115h*amber+.17h*oval+.20h*bounce);
                    
                    result+=half3(1,.981,.952)*(lustre*lerp(.31h,1.0h,detail)+mote*(.032h+.43h*reflected+.07h*satin+.17h*amber)*detail);
                    if((_JadePass.w>.5 || _JadePass.z>.5) && bench.z<-.176 && optical.y>.65 && optical.y<.82){
                        float2 patchUV=float2(bench.x,dot(bench.yz-float2(.964,-.19),float2(.64,-.768375)))/.028+.5;
                        half slot=SAMPLE_TEXTURE2D_LOD(_JadeTrack,sampler_JadeTrack,patchUV,0).b;
                        if(_JadePass.w>.5) clip(.5h-slot);
                        half2 track=SAMPLE_TEXTURE2D_LOD(_JadeTrack,sampler_JadeTrack,patchUV,0).rg;
                        half ground=smoothstep(track.r-.025,track.r+.025,_JadePass.x);
                        half buff=smoothstep(.975-track.r,1.025-track.r,_JadePass.y);
                        half haze=smoothstep(.04h,.75h,track.g)*ground*(1-buff)*_JadePass.z;
                        result=lerp(result,result*.78h+half3(.106,.104,.098)+crystal*.069h,haze);
                    }
                    // R is the original workshop ornament, G is the supplied model's UV-mapped gold.
                    half3 patterns=SAMPLE_TEXTURE2D(_DetailMask,sampler_DetailMask,i.uv).rgb;
                    half imported=step(.90h,optical.y);
                    half cover=lerp(patterns.r*step(.01h,i.uv.y),patterns.g,imported);
                    if(imported>.5h){
                        half3 stone=half3(.44,.012,.006)*(.48h+.63h*saturate(ndl))+neutral*(win*.39h+edge*.16h+rim*.16h);
                        result=lerp(result,stone,patterns.b);
                        cover*=1-patterns.b;
                    }
                    if(optical.y>1.2)cover=1;
                    half3 alloy=FlushGold(d.positionWS,n,v,key);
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


