Shader "Jade Studio/Window Light" {
 Properties {
  _Dust("Light scatter", Range(0,.28))=.076
  _Tint("Sunlight tint",Color)=(1,.885,.728,1)
 }
 SubShader {
  Tags{"Queue"="Transparent-40" "RenderType"="Transparent" "RenderPipeline"="UniversalPipeline"}
  Pass{
   Tags{"LightMode"="SRPDefaultUnlit"}
   Cull Front ZWrite Off ZTest Always Blend One One ColorMask RGB
   HLSLPROGRAM
   #pragma editor_sync_compilation
            #pragma target 4.5
   #pragma vertex Vert
   #pragma fragment Frag
   #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE
   #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
   #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
   #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareDepthTexture.hlsl"
   CBUFFER_START(UnityPerMaterial)
    float _Dust;
    float4 _Tint;
   CBUFFER_END
   struct Out{float4 pos:SV_POSITION;float3 ws:TEXCOORD0;};
   Out Vert(float4 v:POSITION){Out o;o.ws=TransformObjectToWorld(v.xyz);o.pos=TransformWorldToHClip(o.ws);return o;}
   half4 Frag(Out i):SV_Target{
    float2 uv=GetNormalizedScreenSpaceUV(i.pos);
    float depth=LinearEyeDepth(SampleSceneDepth(uv),_ZBufferParams);
    if(depth<.26||_Dust<.0001)return 0;
    float3 start=GetCameraPositionWS();
    float3 d=normalize(i.ws-start);
    float3 src=TransformWorldToObject(start);
    float3 inv=rcp(TransformWorldToObjectDir(d,false)+1e-7);
    float3 a=(-.5-src)*inv,b=(.5-src)*inv;
    float3 enter=min(a,b),leave=max(a,b);
    float t0=max(0,max(enter.x,max(enter.y,enter.z)));
    float t1=min(min(leave.x,min(leave.y,leave.z)),depth/max(.01,-TransformWorldToViewDir(d).z));
    if(t1<=t0)return 0;
    float jitter=frac(52.982*frac(dot(i.pos.xy,float2(.06711056,.00583715))));
    float stepLen=(t1-t0)/36.0;
    float sum=0;
    [loop] for(int k=0;k<36;k++){
      float3 p=start+d*(t0+(k+jitter)*stepLen);
      float away=p.x+2.58;
      float height=p.y+away*.568;
      float z=p.z+away*.62;
      float mask=smoothstep(.69,.91,height)*(1-smoothstep(2.24,2.52,height))*smoothstep(-2.57,-2.3,z)*(1-smoothstep(1.19,1.5,z));
      if(mask>.01){
        float shadow=MainLightRealtimeShadow(TransformWorldToShadowCoord(p));
        sum+=mask*saturate((shadow-.16)*1.2)/(1+.46*away);
      }
    }
    return half4(_Tint.rgb*_Dust*sum*stepLen*(.5+.82*saturate(-d.x)),0);
   }
   ENDHLSL
  }
 }
}
