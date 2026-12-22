#ifndef SKY_CLOUD_BANK_INCLUDED
#define SKY_CLOUD_BANK_INCLUDED

#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
TEXTURE3D(_Shape); SAMPLER(sampler_Shape);
CBUFFER_START(UnityPerMaterial)
    half4 _Light, _Shade, _Bounce;
    float _Fade, _Density, _Drift;
CBUFFER_END

struct Input { float3 p : POSITION; float2 uv : TEXCOORD0; };
struct Ray
{
    float4 pos : SV_POSITION;
    float3 p : TEXCOORD0;
    float3 eye : TEXCOORD1;
    float3 offset : TEXCOORD2;
#ifdef MIST
    float3 origin : TEXCOORD3;
#endif
};

#ifdef MIST
    static const float3 extent = float3(2.32,1.77,2.325);
#else
    static const float3 extent = float3(3.97,.78,1.018);
#endif

Ray vert(Input i)
{
    Ray o;
    float time = _Time.y * _Drift;
    float key = GetObjectToWorldMatrix()._m13*2.713+i.uv.y*3.81;
#ifdef MIST
    float3 center = float3(3.713*i.uv.x,.17,0);
    o.origin = center;
    o.offset = float3(.43*sin(key*1.42+i.uv.x*1.86+.36*time),
                      .29*sin(key+i.uv.x*3.42+.53*time),0);
#else
    float3 center = float3(0,-.14,0);
    o.offset = frac(float3(key*.317,key*.947,key*.112));
#endif
    o.p = i.p - center;
    center.y -= .16*(1-_Fade);
    o.eye = TransformWorldToObject(GetCameraPositionWS()) - center;
    // Reverse the shell when the camera enters it, so only one face is shaded.
    if (unity_OrthoParams.w<.5 && all(abs(o.eye)<extent+_ProjectionParams.y)) o.p=-o.p;
    o.pos = TransformObjectToHClip(o.p+center);
    return o;
}

// The FBX encloses a density field. Integrate only between the near and far faces.
half4 frag(Ray i) : SV_Target
{
    clip(_Fade-.001);
    float3 eye = i.eye;
    float3 ray = normalize(i.p-eye);
    bool ortho = unity_OrthoParams.w>.5;
    if (ortho)
    {
        ray = TransformWorldToObjectDir(-UNITY_MATRIX_V[2].xyz);
        eye = i.p - ray*16;
    }
    float3 inv = (step(0,ray)*2-1)/max(abs(ray),.00001);
    float3 dist0 = (-extent-eye)*inv;
    float3 dist1 = (extent-eye)*inv;
    float3 nearT = min(dist0,dist1), farT = max(dist0,dist1);
    float start = max(0,max(nearT.x,max(nearT.y,nearT.z)));
    float end = min(farT.x,min(farT.y,farT.z));
    clip(end-start-.0001);
    float3 entry = eye+start*ray;
    float time = _Time.y * _Drift;
    float3 worldRay = TransformObjectToWorldDir(ray);
    float warmth = pow(saturate(dot(worldRay,normalize(float3(-.48,.27,-1)))),3);
    float distanceToCamera = length(eye);
    float lod = saturate((distanceToCamera-16)*.011);
    float3 wind = float3(-.063,.015,.029)*time;
#ifdef MIST
    int count = (int)lerp(10,4,lod);
    float side = sign(i.origin.x);
    float3 windShift = float3(-.135,-.055,.082)*time;
    float lift = i.offset.y;
    float slide = i.offset.x;
    float3 startWS = TransformObjectToWorld(entry+i.origin)+windShift;
#else
    int count = (int)lerp(16,6,lod);
    float3 phase = i.offset;
    float3 origin = phase + wind*.47;
#endif
#if defined(SHADER_API_MOBILE) || defined(SHADER_API_GLES3)
// On tile-based GPUs sample the closest part of the cloud once, then
// approximate its optical thickness from the length of the crossing.
#ifdef MIST
    float3 axes = float3(.69,.995,.564);
    float3 originLocal = float3(slide,lift,0);
#else
    float3 axes = float3(.29,2.87,1.70);
    float3 originLocal = float3(0,0,0);
#endif
    float3 v = ray*axes;
    float3 e = (entry-originLocal)*axes;
    float s = clamp(-dot(v,e)/max(dot(v,v),.0001),0,end-start);
    float3 p = entry+s*ray;
#ifdef MIST
    float3 q = p-originLocal;
    q.y -= side*.16*p.x;
    q *= axes;
    float edge = saturate(1-dot(q,q)*.72);
    float3 volume = (startWS+worldRay*s)*float3(.239,.36,.223);
    half3 noise = SAMPLE_TEXTURE3D_LOD(_Shape,sampler_Shape,volume,lod).rgb;
    half mist = saturate((noise.r-.124h)*15.0h+(noise.g-.064h)*9.0h+(noise.b-.066h)*6.0h+.33h);
    half a = saturate(_Density*1.23h*mist*edge*edge)*saturate(end-start);
    half3 shade = lerp(_Shade.rgb,_Light.rgb,saturate(.4h+.24h*q.y+.37h*mist));
    half3 color = lerp(shade,half3(1,.86,.71),warmth*.54h);
#else
    float3 volume = p*float3(.313,.355,.38)+origin;
    half3 n = SAMPLE_TEXTURE3D_LOD(_Shape,sampler_Shape,volume,lod).rgb;
    half2 f = SAMPLE_TEXTURE3D_LOD(_Shape,sampler_Shape,volume*2.81-wind*1.17,lod).rg;
    half puff = (n.r-.124h)*15.0h;
    half curl = (n.g-.064h)*7.0h+(f.r-.124h)*6.0h+(f.g-.064h)*3.0h;
    half side = smoothstep(1.48h,3.14h,abs(p.x));
    half x = p.x*.308h;
    half y = (p.y-(.045h+.149h*side)*puff-.08h*side)/(.30h+.132h*side);
    half z = (p.z+.083h*puff+.06h*side*curl)/(.545h+.056h*side);
    half field = 1.0h-x*x*x*x*x*x-y*y-z*z+.55h*puff+.86h*curl;
    half3 fade = saturate((extent-abs(p))*float3(2.4,4.6,4.25));
    half a = smoothstep(-.47h,.47h,field)*fade.x*fade.y*fade.z*saturate((end-start)*1.18h)*saturate(_Density*.104h);
    half travel = sqrt(saturate(field)/max(dot(v,v),.001));
    half lit = saturate(.33h+.49h*(y-travel*v.y)-.105h*(z-travel*v.z)+.08h*puff+.26h*curl);
    half3 color = lerp(_Shade.rgb,_Bounce.rgb,saturate(lit*1.86h));
    color = lerp(color,_Light.rgb,smoothstep(.4h,1.0h,lit));
    color += half3(.139,.096,.034)*warmth*(.53h+lit*.47h);
#endif
    a *= _Fade;
    return half4(color*a,a);
#else
    float dt = (end-start)/count;
    float transmission=1;
    float3 radiance=0;
    [loop] for (int j=0; j<count; j++)
    {
        float s = (j+.5)*dt;
        float3 p = entry+s*ray;
#ifdef MIST
        float3 wp = startWS+worldRay*s;
        float3 v = wp*float3(.235,.34,.227);
        float3 noise = SAMPLE_TEXTURE3D_LOD(_Shape,sampler_Shape,v,lod).rgb;
        float billow = (noise.r-.124)*15+(noise.g-.064)*6;
        float detail = SAMPLE_TEXTURE3D_LOD(_Shape,sampler_Shape,v*2.53-wind*1.08,lod).r;
        float wisp = billow+.21+(detail-.124)*9;
        float3 rel = float3((p.x-slide)*.67,(p.y-lift-.16*side*p.x)*1.38,p.z*.65);
        float envelope = saturate(1-dot(rel,rel)*.49+.16*billow);
        float3 fade = saturate((extent-abs(p))*float3(1.74,1.65,1.4));
        float density = envelope*fade.x*fade.y*fade.z*saturate(wisp);
        float lit = saturate(.58+.26*p.y+.26*billow+.13*wisp);
        float3 col = lerp(_Shade.rgb,_Light.rgb,lit);
        col = lerp(col,float3(1,.859,.69),warmth*.54);
#else
        float3 samplePos = p*float3(.313,.355,.38)+origin;
        float3 n = SAMPLE_TEXTURE3D_LOD(_Shape,sampler_Shape,samplePos,lod).rgb;
        float2 fine = SAMPLE_TEXTURE3D_LOD(_Shape,sampler_Shape,samplePos*2.81-wind*1.17,lod).rg;
        float puff = (n.r-.124)*15;
        float curl = (n.g-.064)*8+(fine.r-.124)*7+(fine.g-.064)*3;
        float side = smoothstep(1.48,3.14,abs(p.x));
        float crown = (.045+.149*side)*puff+.08*side;
        float z = (p.z+.083*puff+.06*side*curl)/(.546+.056*side);
        float y = (p.y-crown)/(.297+.141*side);
        float ax = p.x*.308;
        float field = 1-ax*ax*ax*ax*ax*ax-y*y-z*z+(.57+.11*side)*puff+.86*curl;
        float3 fade = saturate((extent-abs(p))*float3(2.5,5.3,4.6));
        float density = smoothstep(-.51,.84,field)*fade.x*fade.y*fade.z;
        float lit = saturate(.33+.5*y+.09*puff+.22*curl-.11*z);
        float3 col = lerp(_Shade.rgb,_Bounce.rgb,saturate(lit*1.86));
        col = lerp(col,_Light.rgb,smoothstep(.4,1,lit));
        col += float3(.139,.096,.034)*warmth*(.53+lit*.47);
#endif
        float absorb = 1-exp2(-density*dt*_Density);
        radiance += transmission*absorb*col;
        transmission *= 1-absorb;
        if(transmission<.01)break;
    }
    return half4(radiance*_Fade,(1-transmission)*_Fade);
#endif
}
#endif
