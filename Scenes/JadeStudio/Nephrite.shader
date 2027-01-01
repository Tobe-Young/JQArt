Shader "Jade Studio/Nephrite"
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
            #pragma vertex LitPassVertex
            #pragma fragment JadeFragment
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE _MAIN_LIGHT_SHADOWS_SCREEN
            #pragma multi_compile _ _ADDITIONAL_LIGHTS_VERTEX _ADDITIONAL_LIGHTS
            #pragma multi_compile_fragment _ _ADDITIONAL_LIGHT_SHADOWS
            #pragma multi_compile_fragment _ _SHADOWS_SOFT _SHADOWS_SOFT_LOW _SHADOWS_SOFT_MEDIUM _SHADOWS_SOFT_HIGH
            #pragma multi_compile_fog
            #pragma multi_compile_fragment _ _SCREEN_SPACE_OCCLUSION
            #include "Packages/com.unity.render-pipelines.universal/Shaders/LitInput.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/Shaders/LitForwardPass.hlsl"
            half3 CompressSpecular(half3 c, half knee, half span)
            {
                half peak=max(c.r,max(c.g,c.b));
                half extra=max(0.0h,peak-knee);
                half mapped=min(peak,knee)+span*extra/(span+extra);
                return c*(mapped/max(peak,0.0001h));
            }
            float4 _InlayTipWS;
            #include "PhotoWood/WorkshopReflections.hlsl"
            float4 _JadePass;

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
            float HoneGrain(float3 p){
                // Anchored to the workpiece. Fade below the projected pixel footprint.
                float3 cell=p*float3(4800,7100,5500);
                float3 f=frac(floor(cell)*float3(.1031,.1030,.0973));
                f+=dot(f,f.yzx+33.33);
                float mask=1-smoothstep(.18,1.02,length(fwidth(cell)));
                return (frac((f.x+f.y)*f.z)-.5)*mask;
            }
            half4 JadeFragment(Varyings i) : SV_Target {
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
                // StudioTour writes UV.y = -1 - abrasion only on the set wire.
                // During return strokes the coverage stays at the furthest contact.
                float ribbon=step(.9,_Metallic)*step(i.uv.y,-.5);
                float honed=ribbon*saturate(-i.uv.y-1);
                float buffed=(ribbon-honed)*step(.5,_JadePass.z)*step(-.5,_JadePass.y);
                float grain=HoneGrain(bench);
                float gloss=lerp(.645,.295,honed)+.223*buffed;
                s.smoothness=lerp(s.smoothness,gloss-grain*(.045+.128*honed-.04*buffed),ribbon);
                half3 src=UniversalFragmentPBR(d,s).rgb;
                float3 p=bench*8.75;
                half3 weights=pow(abs(n),4.0h);
                weights/=max(dot(weights,half3(1,1,1)),.001h);
                half cloud=dot(weights,half3(SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,p.yz).r,
                                             SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,p.xz).r,
                                             SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,p.xy).r));
                half vein=SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,p.xy*3.2+p.z*.65).r;
                half flecks=SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,p.xz*9.1+p.y*4.7).r;
                half tone=cloud-.936h;
                half3 result=0;
                // The workshop's pot pieces share one pivot. Table decorations,
                // loose stones and shelf props keep their original finish.
                float3 anchor=JadeBenchPoint(TransformObjectToWorld(float3(0,0,0)))-float3(0,.87,-.136);
                bool vessel=dot(anchor,anchor)<.0004;
                if(_Metallic>.9h)
                {
                    half3 gold=(vessel || ribbon>.5) ? WorkshopGold(d.positionWS,n,v,key)
                                                            : FlushGold(d.positionWS,n,v,key);
                    half3 pressed=lerp(gold,CompressSpecular(src,.40h,.52h),.28h);
                    half3 satin=half3(.82h,.505h,.188h)*(.39h+.09h*horizon+.11h*saturate(ndl)+grain*.13h);
                    result=lerp(gold,lerp(lerp(pressed,satin,honed),gold,buffed),ribbon);
                }
                else if(_DetailAlbedoMapScale>1.5h && vessel)
                {
                    result=WorkshopCabochon(d.positionWS,n,v,_BaseColor.rgb,key);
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
                    bulk*=lerp(half3(.895,.837,.72),half3(1.0,.993,.972),horizon);
                    bulk*=1+tone*.70h+(vein-.936h)*.33h+(flecks-.936h)*.20h;
                    half glint=pow(saturate(dot(r,L)),139)*.48h+win*.25h+soft*.079h+rim*.16h;
                    half scatter=edge*(.08h+.106h*side)+.07h*pow(saturate(dot(v,-key.direction)),4);
                    result=absorb*(bulk+CompressSpecular(src,.45h,.60h)*.214h)+neutral*glint+base*scatter;
                    result*=lerp(.70h,1.0h,smoothstep(.8698,.878,d.positionWS.y));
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
