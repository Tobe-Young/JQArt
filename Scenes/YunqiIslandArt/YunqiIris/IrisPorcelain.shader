Shader "Yunqi/IrisPorcelain" {
 Properties {
 _BaseMap("Honed stone",2D)="white"{}
 }
 SubShader {
 Tags{"RenderPipeline"="UniversalPipeline" "RenderType"="Opaque"}
 Pass {
 Tags{"LightMode"="UniversalForwardOnly"}
 Cull Off
 HLSLPROGRAM
 #pragma vertex vert
 #pragma fragment frag
 #pragma target 3.5
 #pragma multi_compile_fog
 #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE
 #pragma multi_compile_fragment _ _SHADOWS_SOFT
 #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
 #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
 TEXTURE2D(_BaseMap); SAMPLER(sampler_BaseMap);
 struct A{float4 p:POSITION;float3 n:NORMAL;float2 uv:TEXCOORD0;};
 struct F{float4 p:SV_POSITION;float3 w:TEXCOORD0;float3 n:TEXCOORD1;float2 uv:TEXCOORD2;float fog:TEXCOORD3;};
 F vert(A a){
 F o;o.w=TransformObjectToWorld(a.p.xyz);o.p=TransformWorldToHClip(o.w);o.uv=a.uv;
 o.n=TransformObjectToWorldNormal(a.n);o.fog=ComputeFogFactor(o.p.z);return o;}
 float edgeLine(float v,float w,float aa){return 1.-smoothstep(max(0.,w-aa),w+aa,abs(v));}
 float blade(float2 p,float2 a,float2 b,float bend,float width){
 float2 axis=b-a;
 float f=saturate(dot(p-a,axis)/dot(axis,axis));
 float2 n=normalize(float2(-axis.y,axis.x));
 float arc=f*(1.-f)*4.;
 float s=length(p-a-axis*f-n*arc*bend)/width;
 return sqrt(saturate(arc-s*s))*.75+.25*arc*saturate(1.-s*7.);
 }
 float relief(float2 p){
 float x=p.x;float y=p.y;
 float leaf=blade(p,float2(.052,-.157),float2(.77,-.12),.085,.009);
 leaf=max(leaf,blade(p,float2(.088,-.132),float2(.37,-.002),.037,.021));
 leaf=max(leaf,blade(p,float2(.354,-.047),float2(.848,.044),.087,.032));
 leaf=max(leaf,blade(p,float2(.442,-.05),float2(.718,.17),.025,.022));
 leaf=max(leaf,blade(p,float2(.52,-.051),float2(.79,-.054),.068,.021));
 leaf=max(leaf,blade(p,float2(.317,-.046),float2(.633,-.184),-.027,.017));
 float2 q=p-float2(.343,.04);
 q.x=abs(q.x);float2 o=float2(0.,0.);
 float petals=blade(q,o,float2(0.,.16),0.,.043);
 petals=max(petals,blade(q,o,float2(.085,.115),.013,.035));
 petals=max(petals,blade(q,o,float2(.135,-.024),.046,.046));
 petals=max(petals,blade(q,o,float2(.008,-.151),-.004,.052));
 return max(leaf*.76,petals);
 }
 half4 frag(F i):SV_Target{
 float3 N=normalize(i.n);
 float x=sin((i.uv.x-.5)*3.141593),y=i.uv.y;
 float2 q=float2(abs(x),(y-.366)*.82);
 float aa=clamp(fwidth(q.y)*.62+fwidth(q.x)*.31,.0007,.014);
 float2 coord=float2(i.w.z+.46*i.w.x,i.w.y+.78*i.w.x);
 float m=SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,coord*.68).g-.226;
 float f=SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,coord*3.77).g-.226;
 float3 color=float3(.56,.516,.446)*(1.+.52*m+.27*f);
 float ridge=relief(q);
 float shadow=relief(q+float2(.005,.021));
 float emboss=relief(q-float2(.003,.013));
 float gem=abs(q.y)/.133+q.x/.056;
 float gold=max(max(edgeLine(y-.738,.027,aa),edgeLine(y-.686,.005,aa)),edgeLine(y-.985,.007,aa));
 gold=max(gold,edgeLine(gem-1.06,.145,aa*11.));
 float wire=blade(q,float2(.043,.016),float2(.212,.011),-.051,.008);
 wire=max(wire,blade(q,float2(.054,.008),float2(.147,.086),.021,.011));
 gold=max(gold,saturate(wire*2.));
 gold=max(gold,edgeLine(length(float2(q.x,q.y*.68))-.12,.006,aa)*smoothstep(.049,.088,q.x));
 gold=max(gold,step(.5,y)*(1.-smoothstep(.005,.009+aa,q.x))*(1.-step(.74,y)));
 float trim=1.-smoothstep(.003,.029,abs(y-.709));
 float grime=smoothstep(.30,.63,.51*pow(abs(x),3.)+.57*m+.45*f+.081*sin(i.w.z*18.)+.11*sin(i.w.x*12.)+.19*(1.-y));
 float stain=grime*(1.-smoothstep(.81,.905,y))*.83;
 color*=1.-.25*trim-.13*edgeLine(y-.905,.007,aa)-.59*shadow-.29*emboss;
 color=lerp(color,float3(.048,.104,.011)*(1.12+m+1.65*f),stain);
 color+=float3(.75,.671,.52)*ridge+.19*emboss;
 color*=1.-.26*edgeLine(gem-1.21,.118,aa*7.);
 float3 g=lerp(float3(.54,.241,.057),float3(.999,.749,.358),saturate(.5+.33*sin(y*10.+q.x*4.)+.16*m+.14*abs(x)));
 color=lerp(color,g,gold);
 float jade=1.-smoothstep(.845-aa*6.,.845+aa*6.,gem);
 float facet=.08+.4*step(0.,q.y)+.21*step(0.,x)+.22*step(q.x*1.98,abs(q.y))+.37*(1.-saturate(gem*1.6));
 color=lerp(color,lerp(float3(.002,.085,.023),float3(.036,.86,.29),facet),jade);
 float height=.014*ridge+.004*gold+.017*jade*(1.-gem)+m*.002;
 float3 a=ddx(i.w),b=ddy(i.w),tx=cross(b,N),ty=cross(N,a);
 float det=dot(a,tx);
 N=normalize(N-clamp((tx*ddx(height)+ty*ddy(height))*sign(det)/max(abs(det),1.e-9),-.74,.74));
 InputData inp=(InputData)0;
 inp.positionWS=i.w;inp.normalWS=N;inp.viewDirectionWS=GetWorldSpaceNormalizeViewDir(i.w);
 inp.shadowCoord=TransformWorldToShadowCoord(i.w);inp.bakedGI=SampleSH(N);inp.shadowMask=1.;
 inp.normalizedScreenSpaceUV=GetNormalizedScreenSpaceUV(i.p);
 SurfaceData surf=(SurfaceData)0;
 surf.albedo=color;surf.metallic=.51*gold;surf.specular=.04;surf.smoothness=.28+.32*gold+.51*jade;
 surf.normalTS=float3(0,0,1);surf.occlusion=1.;surf.alpha=1.;
 float3 lit=UniversalFragmentPBR(inp,surf).rgb;
 lit+=float3(.025,.127,.143)*(1.-smoothstep(.0,.24,y))+.145*g*gold+float3(.107,.083,.053)*ridge+float3(.48,.88,.59)*jade*(1.-smoothstep(.005,.024,length(float2(x+.011,q.y-.025))));
 lit=lit/(1.+max(0.,lit-.68)*.91);
 return half4(MixFog(lit,i.fog),1);
 }
 ENDHLSL
 }
 UsePass "Universal Render Pipeline/Lit/ShadowCaster"
 UsePass "Universal Render Pipeline/Lit/DepthOnly"
 }
}
