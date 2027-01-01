#ifndef JADE_WORKSHOP_REFLECTIONS
#define JADE_WORKSHOP_REFLECTIONS
// The millimetre layout and the procedural tools use the original bench frame.
float4x4 _JadeRestFromWorld;
float _JadeLift;
float3 JadeBenchPoint(float3 positionWS)
{
    return _JadeLift > 0 ? mul(_JadeRestFromWorld,float4(positionWS,1)).xyz : positionWS;
}
// All distances in metres. The workshop table is at y = .87.
// The normal accounts for the reduced view of skylight on the underside;
// the last few millimetres have additional table contact occlusion.
half WorkshopReturn(float3 positionWS, half3 N)
{
    float z = positionWS.y - .87;
    half table = smoothstep(.0005,.059,z);
    half sky = smoothstep(-.83h,.15h,N.y);
    return lerp(.138h,.74h,table) + .26h*sky;
}

// Extended emitters in the workshop. Project the reflection onto each
// aperture in its tangent frame, including the frosted edges.
half WorkshopPanel(half3 R, half3 axis, half2 extent, half feather)
{
    half3 right = normalize(half3(axis.z,0,-axis.x));
    half3 up = cross(axis,right);
    half2 p = abs(half2(dot(R,right),dot(R,up)));
    half2 fade = 1.0h-smoothstep(extent*(1-feather),extent*(1+feather),p);
    return fade.x*fade.y*smoothstep(.47h,.78h,dot(axis,R));
}
half2 WorkshopWindows(half3 R, half blur)
{
    return half2(WorkshopPanel(R,normalize(half3(-.68,.712,.23)),half2(.24,.222),blur),
                 WorkshopPanel(R,normalize(half3(.542,.562,.622)),half2(.207,.186),blur));
}
half WorkshopGoldGrain(float3 p)
{
    float3 cell=p*float3(7800,4300,6900);
    float3 rnd=frac(floor(cell)*float3(.1031,.1030,.0973));
    rnd+=dot(rnd,rnd.yzx+33.33);
    return (frac((rnd.x+rnd.y)*rnd.z)-.5)*(1-smoothstep(.17,1.23,length(fwidth(cell))));
}
half3 WorkshopGold(float3 p, half3 N, half3 V, Light key)
{
    half3 R=reflect(-V,N);
    half2 pane=WorkshopWindows(R,.48h);
    half vis=key.shadowAttenuation*key.distanceAttenuation;
    half sky=saturate(.5h+.5h*R.y);
    half lamp=pow(saturate(dot(R,key.direction)),64.0h)*vis;
    half sweep=pow(saturate(dot(half3(abs(R.x),R.y,abs(R.z)),normalize(half3(.82,.32,.51)))),6.0h);
    half glint=dot(pane,half2(.61h,.73h))+.23h*lamp;
    half grain=WorkshopGoldGrain(JadeBenchPoint(p));
    half3 alloy=half3(.93h,.711h,.336h)*(.275h+.15h*sky+.11h*saturate(dot(N,key.direction))*vis+.324h*sweep);
    alloy=lerp(alloy,alloy*half3(.94h,.70h,.43h),_JadeLift);
    alloy+=glint*half3(.67h,.62h,.515h);
    half falloff=WorkshopReturn(p,N);
    return min(alloy,half3(.963h,.886h,.712h))*(.54h+.46h*falloff)*(1.0h+.39h*grain);
}
half3 WorkshopCabochon(float3 p, half3 N, half3 V, half3 color, Light key)
{
    half3 R=reflect(-V,N);
    half nv=saturate(dot(N,V));
    half fresnel=pow(1-nv,4.0h);
    half blue=step(color.r,color.b);
    half coral=step(.30h,color.g)*(1-blue);
    half3 stone=lerp(color*half3(1.05h,.55h,.66h),color*half3(.944h,.842h,.814h),coral);
    stone=lerp(stone,color*half3(.69h,1.09h,1.48h),blue);
    half catchlight=dot(WorkshopWindows(R,.26h),half2(.85h,.68h));
    catchlight+=.62h*WorkshopPanel(R,normalize(half3(.43,.62,-.66)),half2(.125,.153),.30h);
    half scatter=saturate(.51h+.29h*dot(N,key.direction)+.23h*N.y);
    half3 bulk=stone*(.645h+.46h*scatter)*(.68h+.32h*nv);
    half3 light=bulk + stone*.15h*pow(saturate(dot(R,normalize(half3(.52h,-.6h,-.55h)))),5.0h);
    light*=.48h+.52h*WorkshopReturn(p,N);
    half sun=pow(saturate(dot(R,key.direction)),120.0h)*key.shadowAttenuation;
    half bead=.11h*pow(saturate(R.y),9.0h)+.16h*fresnel+.38h*sun+catchlight;
    return light+(1.0h-light)*min(bead,.94h)*(.51h+.49h*WorkshopReturn(p,N));
}
#endif

