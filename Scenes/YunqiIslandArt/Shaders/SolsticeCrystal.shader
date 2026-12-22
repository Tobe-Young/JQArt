Shader "Yunqi/SolsticeCrystal" {
Properties {
    _Clouds("Sky",Cube)="white"{}
    _BaseColor("Crystal tint",Color)=(.12,.9,.8,1)
    _Density("Density",Range(.1,2))=.82
    _Spark("Edge light",Range(0,2))=.68
}
SubShader {
    Tags {"RenderPipeline"="UniversalPipeline" "Queue"="Transparent+20" "RenderType"="Transparent"}
    Pass {
        Cull Back ZWrite On Blend SrcAlpha OneMinusSrcAlpha
        HLSLPROGRAM
        #pragma target 3.5
        #pragma vertex vert
        #pragma fragment frag
        #pragma multi_compile_fog
        #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
        TEXTURECUBE(_Clouds);SAMPLER(sampler_Clouds);
        CBUFFER_START(UnityPerMaterial)
        float4 _BaseColor;
        float _Density,_Spark;
        CBUFFER_END
        struct V {float3 p:POSITION;float3 n:NORMAL;float2 uv:TEXCOORD0;};
        struct F {float4 p:SV_POSITION;float3 local:TEXCOORD0;float3 world:TEXCOORD1;float3 n:TEXCOORD2;float2 uv:TEXCOORD3;half fog:TEXCOORD4;};
        F vert(V i){
            F o;o.world=TransformObjectToWorld(i.p);o.p=TransformWorldToHClip(o.world);
            o.local=(i.p-float3(1.,24.90,37.65))/float3(1.135,1.15,1.135);o.uv=i.uv;o.n=i.n;
            o.fog=ComputeFogFactor(o.p.z);return o;
        }
        float traceGem(float3 p,float3 d,out float3 n){
            float dist=100.;n=float3(0,1,0);
            [unroll]for(int k=0;k<6;k++){
                float a=(k+.5)*1.04719755;
                float3 plane=float3(cos(a),.40158,sin(a));
                [unroll]for(int j=0;j<2;j++){
                    plane.y=-plane.y;
                    float den=dot(d,plane);
                    float len=(.99593-dot(p,plane))/max(.0001,den);
                    if(den>.0001 && len>0.0001 && len<dist){dist=len;n=plane;}
                }
            }
            n=normalize(n);return dist;
        }
        half3 env(float3 d){
            float3 w=TransformObjectToWorldDir(d);
            half3 sky=SAMPLE_TEXTURECUBE_LOD(_Clouds,sampler_Clouds,w,0).rgb;
            float glowBand=smoothstep(.92,.993,abs(dot(w,normalize(float3(.73,.62,.26)))));
            float rim=exp(-abs(w.y+.14)*27.);
            return min(sky,1.45)*(.17+.45*saturate(w.y+.38))+float3(.85,.95,1)*glowBand+float3(.86,.66,.36)*rim;
        }
        half4 frag(F i):SV_Target{
            float3 view=normalize(TransformWorldToObjectDir(_WorldSpaceCameraPos-i.world));
            float3 N=normalize(i.n);
            float fres=pow(1.-saturate(dot(view,N)),3.);
            float3 ray=refract(-view,N,.665);
            float3 p=i.local*.9985;
            float3 back;
            float d=traceGem(p,ray,back);
            p+=ray*d;
            float3 bounce=reflect(ray,back);
            float3 farN;
            float d2=traceGem(p*.9985,bounce,farN);
            float3 through=reflect(bounce,farN);
            float band=saturate(.4+.57*farN.x+.54*back.z+.36*through.y);
            float facets=saturate(.5+.45*sin(back.x*5+farN.y*3+through.x*4)+.2*N.x);
            float3 light=env(bounce)*.57+env(through)*.65;
            float3 tint=lerp(float3(.008,.067,.185),_BaseColor.rgb,band);
            float3 atten=exp(-float3(1.65,.29,.22)*(d+.52*d2)*_Density);
            float3 col=tint*(.19+.62*band)+atten*(.035+light*1.35);
            col*=lerp(float3(.12,.14,.37),float3(1.06,1.25,1.18),facets);
            float3 inside=p+d2*bounce;
            float shard=pow(saturate(1.-abs(inside.y+.56*inside.x-.48*inside.z)*1.74),4.);
            col+=shard*float3(.28,.76,.85)+float3(.005,.034,.09);
            float3 outside=reflect(-view,N);
            col+=env(outside)*(.055+.81*fres);
            float2 q=i.uv;
            float edge=min(q.y,min(q.x,1.-q.x-q.y));
            float glint=pow(saturate(dot(outside,normalize(float3(.51,.63,-.57)))),65.);
            float glowBand=1.-smoothstep(.0,.008+fwidth(edge)*.96,edge);
            float spark=pow(saturate(1.-abs(i.local.y-.67*sin(.92*_Time.y)-.12*i.local.x)*2.4),4.);
            col+=_Spark*(glowBand*(.52+spark)+glint*1.65+fres*.27)*float3(.76,.97,1);
            
            float3 basis=normalize(cross(float3(.0001,1,0),view));
            float2 pos=abs(float2(dot(i.local,basis),dot(i.local,cross(view,basis))));
            float r=length(pos);
            float rays=exp(-pos.x*21.-pos.y*3.8)+exp(-pos.y*24.-pos.x*3.9);
            float crossRay=exp(-abs(pos.x-pos.y)*48.-r*3.1);
            float source=exp(-r*12.)*5.+rays*1.94+crossRay*2.42;
            col*=float3(.73,.91,1.02)*(1.-.3*saturate(i.local.y*.7));
            source+=.36*exp(-r*3.4);
            col=col*float3(.72,1.04,1.17)+float3(1.0,.91,.41)*source+float3(.15,.63,.55)*exp(-r*2.85);
            return half4(MixFog(col,i.fog),saturate(.905+.09*fres+.15*glowBand));
        }
        ENDHLSL
    }
}
}
