#ifndef YUNQI_MEADOW_TRAIL_INCLUDED
#define YUNQI_MEADOW_TRAIL_INCLUDED
  float2 TrailHash(float2 q){
   float3 a=frac(q.xyx*float3(.1031,.1030,.0973));
   a+=dot(a,a.yzx+33.33);
   return frac((a.xx+a.yz)*a.zy);
  }
  float TrailNoise(float2 p){
   float2 b=floor(p),f=frac(p);f=f*f*(3-2*f);
   return lerp(lerp(TrailHash(b).x,TrailHash(b+float2(1,0)).x,f.x),lerp(TrailHash(b+float2(0,1)).x,TrailHash(b+1).x,f.x),f.y);
  }
  float4 TrailSlabs(float2 p){
   float2 b=floor(p),f=frac(p);
   float nearSq=8.,second=8.,seed=0.,slope=0.;
   [unroll]for(int x=-1;x<=1;x++){
    [unroll]for(int y=-1;y<=1;y++){
     float2 g=float2(x,y),h=TrailHash(b+g),r=g+.085+.83*h-f;
     float dist=dot(r,r);
     if(dist<nearSq){second=nearSq;nearSq=dist;seed=h.y;slope=r.y+.39*r.x;}
     else second=min(second,dist);
    }
   }
   return float4(sqrt(second)-sqrt(nearSq),sqrt(nearSq),seed,slope);
  }
  float4 paintTrail(float2 p,float curve){
   float a=TrailNoise(p*float2(1.27,1.31)+2.4);
   float b=TrailNoise(p*float2(2.7,5.6));
   float c=TrailNoise(p*float2(5.1,15.63)+34.15);
   float d=TrailNoise(p*float2(15.4,36.2));
   float lane=abs(p.x+.30*(a-.5)+.16*(b-.5));
   float grit=.03*(d-.5)+.042*(c-.5);
   float edge=lane+.35*(b-.5)+.15*(c-.5)+grit;
   float patch=TrailNoise(p*float2(1.54,.98)+21.2);
   float core=curve*(1.-smoothstep(.08,.64,abs(p.x)));
   float coverage=saturate(.88+.090*core-edge*.73+.52*(patch-.5)+.34*(a-.5)+grit);
   float2 pt=p*float2(.97,1.94)/_Scale;
   pt+=float2(.195*b+.091*c+.036*d,.135*b+.056*c+.03*d)+float2(.31*a,.12*p.x);
   float4 stone=TrailSlabs(pt);
   float margin=stone.x-.115*stone.y-.041-.029*c;
   float reach=coverage+.32*(stone.z-.5)-.22*stone.y;
   // A chipped edge where a slab disappears beneath the verge.
   float cut=reach+.17*(b-.5)+.125*(c-.5)-.14*(d-.5);
   float exposure=.38*smoothstep(.17,.73,reach)+.62*smoothstep(.39,.463,cut);
   float block=exposure*smoothstep(.004,.049,margin);
   float warm=.9+.1*a+.085*b+.069*(c-.5)+grit;
   float3 green=_Moss.rgb*(.63+.34*a+.32*patch+.175*c);
   green*=.925+.125*smoothstep(.43,.476,.47*a+.36*b+.17*c);
   float3 earth=_Earth.rgb*warm;
   float3 col=lerp(green,earth,smoothstep(.117,.86,coverage));
   float accent=1.-smoothstep(.0,.043,abs(margin-.005));
   col*=1.-.255*accent*smoothstep(.34,.56,reach);
   col*=1.-.14*(1.-smoothstep(.0,.053,abs(cut-.39)))*smoothstep(.01,.055,margin);
   float3 ochre=_Rock.rgb*(.79+.194*stone.z+.156*b+.067*(d-.5)+.145*stone.w);
   float bevel=(1.-smoothstep(.016,.125,margin))*clamp(stone.w*2.85,-1.,1.);
   ochre*=1.+.53*bevel;
   ochre=lerp(ochre,earth,.53*smoothstep(.26,.59,stone.y));
   col=lerp(col,ochre,block);
   // Slivers of turf cross onto weathered edges, with a dark lip under the clipped grass.
   float blade=.35*b+.41*c+.24*d+.355*lane+.19*(patch-.5);
   float rim=smoothstep(.754,.796,blade-.103*core);
   col=lerp(col,green*(.91+.24*b),rim*.9);
   col*=1.-.155*(1.-smoothstep(.004,.041,abs(blade-.76)));
   float fleck=smoothstep(.682,.722,.43*c+.57*d);
   col+=float3(.037,.036,.008)*fleck*saturate(.32+rim);
   float alpha=(1.-smoothstep(.68,1.43,edge))*smoothstep(0.,.205,1.445-abs(p.x));
   alpha*=lerp(1.,.59,smoothstep(.34,1.26,lane)*(.56+.44*rim));
   return float4(col,alpha);
  }
#endif
