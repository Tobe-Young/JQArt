#ifndef SKY_TREETOP_INCLUDED
#define SKY_TREETOP_INCLUDED
#include "UnityCG.cginc"

samplerCUBE _Tex, _Clouds;
half4 _Tex_HDR, _Tint;
float _From, _To, _Exposure;

// Shared sky color keeps the island silhouettes continuous as the forest lifts.
half3 TreetopColor(float3 d)
{
    half3 woods = DecodeHDR(texCUBE(_Tex,d),_Tex_HDR) * _Tint.rgb * unity_ColorSpaceDouble.rgb * _Exposure;
    float3 ray = float3(-.891*d.x+.454*d.z, d.y*.86-.054,-.891*d.z-.454*d.x);
    float3 raw = texCUBE(_Clouds,ray).rgb;
    float lum=dot(raw,float3(.42,.44,.14));
    float cloudMask=smoothstep(.055,.34,raw.r-.32*raw.b);
    float3 cool=float3(.042,.104,.191)+lum*float3(.69,.959,1.38);
    float3 warm=float3(.056,.095,.15)+lum*float3(1.18,1.115,1.01);
    float3 sky=lerp(cool,warm,cloudMask);
    sky=lerp(sky,raw,.18);
    float horizon=exp(-abs(ray.y)*6.8);
    float sun=saturate(dot(d,normalize(float3(-.48,.095,-1))));
    sky=lerp(sky,float3(.715,.768,.787),.36*horizon);
    sky+=float3(.26,.139,.074)*pow(sun,14);
    sky+=float3(.67,.35,.133)*pow(sun,240);
    sky=lerp(sky,float3(.31,.409,.549),.32*smoothstep(.38,.91,-d.y));
    // A cloud layer hides the tree line before opening onto the upper sky.
    float layer=saturate((_WorldSpaceCameraPos.y-_From)/max(.01,_To-_From));
    float depth=layer+sin(3.14159*layer)*(.065*d.y+.047*(saturate(lum)-.35));
    float fogIn=smoothstep(0,.69,depth);
    float fogOut=smoothstep(.41,1,depth);
    float3 vapor=lerp(float3(.49,.575,.694),float3(.894,.806,.703),saturate(.33+pow(sun,5)*.65));
    vapor*=.77+.31*saturate(lum*1.19);
    float peak=max(woods.r,max(woods.g,woods.b));
    woods/=1+max(peak-1,0)*fogIn*.88;
    return lerp(lerp(woods,vapor,fogIn),sky,fogOut);
}
#endif
