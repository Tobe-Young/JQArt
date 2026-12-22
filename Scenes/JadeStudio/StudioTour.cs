using System;
using UnityEngine;
using UnityEngine.Rendering;
using System.Collections.Generic;

namespace WhiteJade
{
    [RequireComponent(typeof(Animator))]
    public class StudioTour : MonoBehaviour
    {
        [Serializable]
        sealed class Layout
        {
            public Vector3[] stroke, normals, fixedEdges, fixedNormals;
            public int secondCurl;
        }

        public Transform tool;
        public GameObject finishedOrnament;
        public Material metal;
        public TextAsset layout;
        public ReflectionProbe room;
        public AudioSource soundtrack;

        // JadeCraftLoop animates both values. Each whole number starts a new operation.
        [SerializeField, HideInInspector] float craftPhase;
        [SerializeField, HideInInspector] float soundTime = 13f;
        enum Operation { Engrave, Inlay, Level, Polish, Display }
        Layout data;
        Mesh stroke, fixedCurls;
        GameObject curlObject;
        Quaternion graverRest;
        static readonly Vector3 graverAxis=new Vector3(.64f,1,.27f).normalized;
        Vector3[] path;
        void Start()
        {
            data=JsonUtility.FromJson<Layout>(layout.text);
            path=data.stroke;
            graverRest=tool.rotation;
            CreateInlay();
            ApplyCraft();
            if(room && room.refreshMode==ReflectionProbeRefreshMode.ViaScripting)room.RenderProbe();
        }

        Mesh Ribbon(string name,Material m)
        {
            var part=new GameObject(name);
            if(!Application.isPlaying)part.hideFlags=HideFlags.HideAndDontSave;
            part.transform.parent=transform;
            var mesh=new Mesh{name=name};
            mesh.MarkDynamic();
            part.AddComponent<MeshFilter>().sharedMesh=mesh;
            part.AddComponent<MeshRenderer>().sharedMaterial=m;
            return mesh;
        }
        Vector3 Point(float u)
        {
            float x=Mathf.Clamp01(u)*(path.Length-1);
            int k=Mathf.Min((int)x,path.Length-2);
            return Vector3.Lerp(path[k],path[k+1],x-k);
        }
        Mesh feed;
        readonly List<Vector3> vv=new List<Vector3>(1300), nn=new List<Vector3>(1300);
        readonly List<Vector2> stripUV=new List<Vector2>(500);
        readonly List<int> ii=new List<int>(6600);
        Vector3 N(float u){
            float f=Mathf.Clamp01(u)*(path.Length-1);
            int j=Mathf.Min((int)f,path.Length-2);
            return Vector3.Lerp(data.normals[j],data.normals[j+1],f-j).normalized;
        }
        Vector3 T(float u){return (Point(u+.003f)-Point(u-.003f)).normalized;}
        void BeginMesh(){vv.Clear();nn.Clear();ii.Clear();}
        void EndMesh(Mesh m){
            m.Clear();if(vv.Count==0)return;
            m.SetVertices(vv);m.SetNormals(nn);m.SetTriangles(ii,0);m.RecalculateBounds();
        }
        void Quad(int a,int b,int c,int d){
            if(Vector3.Dot(Vector3.Cross(vv[b]-vv[a],vv[c]-vv[a]),nn[a]+nn[b]+nn[c])<0){int j=b;b=d;d=j;}
            ii.Add(a);ii.Add(b);ii.Add(c);ii.Add(a);ii.Add(c);ii.Add(d);
        }
        // Only the lower U is worked. Keep the two upper spirals in the same
        // position and material as the corresponding rails on the finished FBX.
        void BuildFixedCurls(){
            if(data.fixedEdges==null || data.fixedEdges.Length==0)return;
            fixedCurls=Ribbon("Upper scrolls",metal);
            curlObject=transform.Find("Upper scrolls").gameObject;
            curlObject.transform.position=new Vector3(0,.87f,-.136f);
            BeginMesh();
            vv.AddRange(data.fixedEdges);
            nn.AddRange(data.fixedNormals);
            for(int i=2;i<vv.Count;i+=2){
                if(i!=data.secondCurl*2)Quad(i-2,i-1,i+1,i);
            }
            EndMesh(fixedCurls);
        }
        // Match the brush finish at the two upturned ends.
        static float WireRadius(float u)=>Mathf.Lerp(.09f,WireRadiusMM,Ease(0,.053f,Mathf.Min(u,1-u)));
        const float WireRadiusMM=.218f;
        // The solid jade shader carries the tool mark. Only the metal needs geometry.
        void SetWire(float hi,float polish){
            BeginMesh();
            if(hi<.00001f){EndMesh(stroke);return;}
            stripUV.Clear();
            const int cols=6;
            int count=path.Length-1,last=Mathf.CeilToInt(hi*count);
            for(int i=0;i<=last;i++){
                float u=i==last?hi:(float)i/count;
                Vector3 center=Point(u),up=N(u),side=Vector3.Cross(up,T(u)).normalized;
                float crown=.000036f*(1-Ease(u-.025f,u+.025f,polish));
                float radius=WireRadius(u)*mm;
                float matte=Ease(u-.025f,u+.025f,polish)*(1-Ease(1-u-.025f,1-u+.025f,buffed));
                int baseIndex=vv.Count;
                for(int j=0;j<cols;j++){
                    float sign=j<cols/2?-1:1;
                    int q=Mathf.Min(j,cols-1-j);
                    float x=radius*(q==0?.85f:q==1?1f:.89f);
                    float y=q==0?-.000321f:q==1?.000006f:.000024f+crown;
                    stripUV.Add(new Vector2(j<3?0:1,-1-matte));
                    vv.Add(center+side*(x*sign)+up*y);
                    nn.Add(q==0?side*sign:q==1?(up+side*sign*(crown*22500f)).normalized:up);
                    if(baseIndex!=0&&j>0){
                        int b=baseIndex+j;
                        Quad(b-cols-1,b-1,b,b-cols);
                    }
                }
            }
            int endRow=vv.Count-cols;
            RoundEnd(0,cols,0);
            if(hi==1)RoundEnd(endRow,cols,1);
            EndMesh(stroke);
            stroke.SetUVs(0,stripUV);
        }
        void RoundEnd(int first,int cols,float u){
            Vector3 n=N(u),center=Point(u),outward;
            Vector3 side=Vector3.Cross(n,T(u)).normalized;
            outward=Vector3.Cross(side,n)*(u==0?-1:1);
            int width=cols/2,inner=first+width-1;
            float height=Vector3.Dot(vv[inner]-center,n);
            int hub=vv.Count;vv.Add(center+n*height);nn.Add(n);
            stripUV.Add(new Vector2(.5f,stripUV[inner].y));
            int last=first;
            for(int i=1;i<=24;i++){
                float a=i*(Mathf.PI/24f),c=Mathf.Cos(a);
                Vector3 radial=-side*c+outward*Mathf.Sin(a);
                int row=vv.Count;
                for(int k=0;k<width;k++){
                    int src=first+k;
                    Vector3 d=vv[src]-center;
                    vv.Add(center+radial*Mathf.Abs(Vector3.Dot(d,side))+n*Vector3.Dot(d,n));
                    nn.Add((radial*Vector3.Dot(nn[src],-side)+n*Vector3.Dot(nn[src],n)).normalized);
                    stripUV.Add(new Vector2(.5f-.5f*c,stripUV[src].y));
                    if(k>0)Quad(last+k-1,last+k,row+k,row+k-1);
                }
                int b=last+width-1,dst=row+width-1;
                ii.Add(hub);
                if(Vector3.Dot(Vector3.Cross(vv[b]-vv[hub],vv[dst]-vv[hub]),n)>0){ii.Add(b);ii.Add(dst);}
                else{ii.Add(dst);ii.Add(b);}
                last=row;
            }
        }

        // Original 30 fps contact samples and the corresponding taps in the sound recording.
        static readonly int[] strikes={106,114,122,131,138,145,152,160,169,176,183,191,199,209,217,224,231,238,247,254,261,268,275,283,291,300};
        static readonly int[] shortHits={73,79,85,91,96,101,107,112,119,124,129,135,141,148,154,159,164,169,175,181,186,191,196,202,207,214};
        static float HammerFrame(float progress){
            float f=Mathf.Lerp(65.5f,224.5f,progress);
            int i=0;
            while(i<shortHits.Length && f>shortHits[i])i++;
            float x0=i==0?65.5f:shortHits[i-1],x1=i==shortHits.Length?224.5f:shortHits[i];
            float y0=i==0?95.5f:strikes[i-1],y1=i==shortHits.Length?314.5f:strikes[i];
            return Mathf.Lerp(y0,y1,Mathf.InverseLerp(x0,x1,f));
        }
        float[] arc;
        Transform hammer;
        Mesh hammerHead,hammerCollar;
        const float mm=.001f;
        static float Ease(float a,float b,float t)=>Mathf.SmoothStep(0,1,Mathf.InverseLerp(a,b,t));
        float Station(int i)=>arc[arc.Length-1]*(i/(float)strikes.Length);
        float ToU(float s){
            int hi=Array.BinarySearch(arc,s);
            if(hi>=0)return hi/(float)(path.Length-1);
            hi=Mathf.Clamp(~hi,1,path.Length-1);
            return (hi-1+Mathf.InverseLerp(arc[hi-1],arc[hi],s))/(path.Length-1);
        }
        float Mid(int k)=>.5f*(Station(k)+Station(k+1));

        // Ease into and out of the tip contacts, then carve at constant speed.
        float CutDistance(float t){
            const float ramp=.105f;
            float edge=Mathf.Min(t,1-t);
            float d=(edge<ramp?.5f*edge*edge/ramp:edge-.5f*ramp)/(1-ramp);
            return arc[arc.Length-1]*(t>.5f?1-d:d);
        }
        float Carve(float progress,out Vector3 head,out Vector3 shaft){
            const float enter=.42f, exit=2.2f-.31f;
            float t=progress*2.2f;
            float approach=1-Ease(0,enter,t);
            float retreat=Ease(exit,2.2f,t);
            float cutTime=Mathf.InverseLerp(enter+.035f,exit-.025f,t);
            float distance=CutDistance(cutTime),at=ToU(distance);
            Vector3 tip=Point(at);
            Vector3 n=N(at);
            // A short curved approach, then a separate pressure stroke into the jade.
            float pressure=Ease(enter-.045f,enter+.035f,t)*(1-Ease(exit-.025f,exit+.06f,t));
            float arcIn=approach*(1-approach),arcOut=retreat*(1-retreat);
            head=tip+mm*(new Vector3(10f,27,-6.5f)*approach+
                new Vector3(9,20,-4)*retreat+Vector3.right*(4*arcIn-3*arcOut)-.26f*pressure*n);
            Vector3 drift=Point(ToU(distance+.0025f))-Point(ToU(distance-.0025f));
            shaft=(graverAxis+.24f*n-drift*13f+new Vector3(.17f,-.08f,0)*approach+
                new Vector3(-.13f,.07f,-.04f)*retreat).normalized;
            return at;
        }
        // Millimetre profiles. The head keeps its four flats all the way to the dressed face.
        // A ring has four sides with a small, real radius at each corner. UVs use face distance.
        Mesh Turn(string name,Material mat,Vector2[] rings,int sides,bool handle=false){
            var mesh=Ribbon(name,mat);
            var tr=transform.Find(name);
            tr.SetParent(hammer,false);
            tr.localPosition=Vector3.zero;
            tr.localRotation=Quaternion.identity;
            BeginMesh();stripUV.Clear();
            bool socket=handle&&name=="Handle seat";
            float[] coord={0,.224f,.415f,.445f,.465f,.485f,.515f,.535f,.555f,.585f,.776f,1};
            for(int i=0;i<rings.Length;i++){
                var pt=rings[i];
                var prev=(pt-rings[Mathf.Max(0,i-1)]).normalized;
                var next=(rings[Mathf.Min(i+1,rings.Length-1)]-pt).normalized;
                var dir=(prev+next).normalized;
                for(int j=0;j<=sides;j++){
                    float v=j/(float)sides,a=v*2*Mathf.PI;
                    Vector3 vertex,normal;
                    Vector2 uv;
                    if(!handle){
                        int k=j/11,b=j%11;
                        float theta=k*.5f*Mathf.PI;
                        Vector3 primary=new Vector3(Mathf.Cos(theta),0,Mathf.Sin(theta));
                        Vector3 other=new Vector3(-primary.z,0,primary.x);
                        float ratio=Mathf.Lerp(.158f,.52f,Ease(2.65f,4.32f,pt.x));
                        float f=Mathf.Clamp01((b-2f)/7f),phi=f*.5f*Mathf.PI;
                        Vector3 bevel=primary*Mathf.Cos(phi)+other*Mathf.Sin(phi);
                        Vector3 p=(primary+other)*(1-ratio)+bevel*ratio;
                        if(b<=1)p=primary+other*((1-ratio)*b*.54f);
                        if(b==10)p=other+primary*((1-ratio)*.54f);
                        float uneven=.009f*Mathf.Sin(3*a+.7f*pt.x)+.006f*Mathf.Sin(5*a-pt.x);
                        vertex=new Vector3(p.x*.9f,0,p.z)*(pt.y*(1+uneven))+Vector3.up*pt.x;
                        normal=(dir.x*new Vector3(bevel.x/.9f,0,bevel.z).normalized-dir.y*Vector3.up).normalized;
                        uv=new Vector2((k+coord[b])*.25f,.024f+pt.x*.208f);
                    }else{
                        Vector3 radial=new Vector3(0,Mathf.Cos(a),Mathf.Sin(a));
                        vertex=Vector3.up*3.48f+Vector3.right*pt.x+radial*pt.y;
                        normal=dir.x*radial-dir.y*Vector3.right;
                        uv=socket?new Vector2(v,.64f+(pt.x-.64f)*.176f):new Vector2(.23f+pt.x*.011f,v*.33f+.185f);
                    }
                    vv.Add(vertex*mm);nn.Add(normal);stripUV.Add(uv);
                    if(i>0&&j>0){int x=vv.Count-1;Quad(x-sides-2,x-1,x,x-sides-1);}
                }
            }
            EndMesh(mesh);mesh.SetUVs(0,stripUV);mesh.RecalculateTangents();return mesh;
        }
        // Handle parts on the reference graver share an origin at the engraving point.
        // The first brass ring is centred 56 mm along the shaft. Reuse both the
        // turned geometry and its original grain UVs, leaving out the steel point.
        void FitHandle(Transform head,Vector3 seatMM,Vector3 axis,float neckMM,float scale,string gripSource){
            var wood=tool.Find("ActiveTool_001__Elm");
            var brass=tool.Find("ActiveTool_002__AgedBrass");
            var reference=tool.parent.Find("Gravers/"+gripSource);
            var timber=reference?reference.GetComponent<Renderer>().sharedMaterial:wood.GetComponent<Renderer>().sharedMaterial;
            var steel=tool.Find("ActiveTool__Steel").GetComponent<Renderer>().sharedMaterial;
            var adapter=new GameObject("Ferrule and grip").transform;
            if(!Application.isPlaying)adapter.gameObject.hideFlags=HideFlags.HideAndDontSave;
            adapter.SetParent(head,false);
            adapter.localPosition=seatMM*mm;
            adapter.localRotation=Quaternion.FromToRotation(Vector3.forward,axis.normalized);
            var align=Quaternion.FromToRotation(graverAxis,Vector3.forward)*graverRest;
            void Instance(Transform source,string label,Material finish){
                var part=new GameObject(label);
                if(!Application.isPlaying)part.hideFlags=HideFlags.HideAndDontSave;
                part.transform.SetParent(adapter,false);
                part.transform.localRotation=align*source.localRotation;
                part.transform.localScale=source.localScale*scale;
                part.transform.localPosition=Vector3.forward*((neckMM-56*scale)*mm)+align*source.localPosition*scale;
                part.AddComponent<MeshFilter>().sharedMesh=source.GetComponent<MeshFilter>().sharedMesh;
                part.AddComponent<MeshRenderer>().sharedMaterial=finish;
            }
            Instance(wood,"Turned wood",timber);
            Instance(brass,"Brass bands",brass.GetComponent<Renderer>().sharedMaterial);

            // A stepped, closed steel tenon seats inside the working head and
            // flares into the underside of the original brass and wood.
            float heel=head==hammer?.72f:head==stone?1.43f:1.01f;
            float collar=4.16f*scale;
            var profile=new[]{
                new Vector2(0,0),new Vector2(0,heel*.94f),
                new Vector2(.32f,heel),new Vector2(.81f,heel),
                new Vector2(neckMM*.43f,Mathf.Lerp(heel,collar,.20f)),
                new Vector2(neckMM*.73f,Mathf.Lerp(heel,collar,.59f)),
                new Vector2(neckMM-.52f,collar*.94f),
                new Vector2(neckMM,collar),new Vector2(neckMM+2*scale,scale*4.46f),
                new Vector2(neckMM+4.35f*scale,scale*4.88f),new Vector2(neckMM+4.35f*scale,0)
            };
            const int sides=32;
            var mesh=Ribbon("Steel grip socket",steel);
            sockets.Add(mesh);
            var socket=transform.Find("Steel grip socket");
            socket.SetParent(adapter,false);
            socket.localPosition=Vector3.zero;
            socket.localRotation=Quaternion.identity;
            BeginMesh();stripUV.Clear();
            for(int i=0;i<profile.Length;i++){
                var p=profile[i];
                var slope=((p-profile[Mathf.Max(0,i-1)]).normalized+
                    (profile[Mathf.Min(profile.Length-1,i+1)]-p).normalized).normalized;
                for(int j=0;j<=sides;j++){
                    float angle=2*Mathf.PI*j/sides;
                    var radial=new Vector3(Mathf.Cos(angle),Mathf.Sin(angle),0);
                    vv.Add((Vector3.forward*p.x+radial*p.y)*mm);
                    nn.Add(radial*slope.x-Vector3.forward*slope.y);
                    stripUV.Add(new Vector2(j/(float)sides,p.x/neckMM));
                    if(i==0||j==0)continue;
                    int k=vv.Count-1;
                    if(i==1){ii.Add(k-sides-1);ii.Add(k);ii.Add(k-1);}
                    else if(i==profile.Length-1){ii.Add(k-sides-2);ii.Add(k-sides-1);ii.Add(k);}
                    else Quad(k-sides-2,k-1,k,k-sides-1);
                }
            }
            EndMesh(mesh);mesh.SetUVs(0,stripUV);mesh.RecalculateTangents();
        }
        readonly List<Mesh> sockets=new List<Mesh>(3);


        void MakeHammer(){
            arc=new float[path.Length];
            for(int i=1;i<arc.Length;i++)arc[i]=arc[i-1]+Vector3.Distance(path[i],path[i-1]);
            hammer=new GameObject("Inlay hammer").transform;
            if(!Application.isPlaying)hammer.gameObject.hideFlags=HideFlags.HideAndDontSave;
            hammer.SetParent(transform,false);
            Material ToolFinish(string id){
                var finish=Resources.Load<Material>("JadeTool/"+id);
                if(finish)return finish;
                return tool.Find(id=="Pearwood"?"ActiveTool_001__Elm":"ActiveTool_002__AgedBrass").GetComponent<Renderer>().sharedMaterial;
            }
            var iron=ToolFinish("BrownedMetal");
            hammerHead=Turn("Square setting face",iron,new[]{
                new Vector2(0,0),new Vector2(.006f,.78f),new Vector2(.018f,1.064f),
                new Vector2(.046f,1.135f),new Vector2(.102f,1.183f),new Vector2(.17f,1.194f),
                new Vector2(.30f,1.186f),new Vector2(.86f,1.16f),new Vector2(1.71f,1.122f),
                new Vector2(2.45f,1.088f),new Vector2(2.95f,1.084f),new Vector2(3.42f,1.075f),
                new Vector2(3.81f,1.052f),new Vector2(4.04f,1.017f),new Vector2(4.21f,.966f),
                new Vector2(4.305f,.89f),new Vector2(4.34f,.78f),new Vector2(4.35f,0)},44);
            hammerCollar=Turn("Handle seat",iron,new[]{
                new Vector2(.62f,.81f),new Vector2(.91f,.826f),new Vector2(1.018f,.802f),
                new Vector2(1.23f,.77f),new Vector2(1.30f,.749f),new Vector2(1.34f,.711f),
                new Vector2(1.34f,.657f)},24,true);
            FitHandle(hammer,new Vector3(1.01f,3.48f,0),new Vector3(1,.245f,0),5.8f,.52f,"Gravers_005__Elm");
            hammer.gameObject.SetActive(false);
        }


        // The last seated station is constant during recoil and travel. Only the downstroke
        // deforms the next length of round wire. All state is seekable for frame rendering.
        void Strike(float progress,out float seated,out float lead,out Vector3 contact){
            float frame=HammerFrame(progress);
            int last=strikes.Length-1;
            int k=0;
            while(k<last&&frame>strikes[k]+.001f)k++;
            float hit=strikes[k],prior=k==0?95:strikes[k-1];
            float phase=Mathf.InverseLerp(prior,hit,frame);
            float shift=k==0?1:Ease(.14f,.69f,phase);
            float s=Mathf.Lerp(Mid(Math.Max(0,k-1)),Mid(k),shift);
            float u=ToU(s);
            Vector3 n=N(u);
            float compression=Ease(hit-1.18f,hit,frame);
            seated=Mathf.Lerp(Station(k),Station(k+1),compression);
            lead=Mathf.Min(arc[arc.Length-1],Mathf.Lerp(Station(k),Station(k+1),shift)+.00145f);
            float amplitude=3.45f+.32f*Mathf.Sin(2.33f*k);
            float up=k==0?Mathf.Lerp(8,amplitude,Ease(.02f,.68f,phase)):
                amplitude*(1-Mathf.Pow(1-Mathf.Clamp01((phase-.075f)/.55f),2));
            float fall=Mathf.Clamp01((frame-(hit-3.4f))/2.22f);
            float clearance=up*(1-fall*fall);
            if(k==last&&frame>hit)clearance=12*Ease(hit+.48f,hit+12,frame);
            float height=clearance+Mathf.Lerp(.438f,.038f,compression);
            Vector3 along=Vector3.ProjectOnPlane(new Vector3(-.34f,1,.70f),n).normalized;
            // Follow a short wrist arc about a pivot 41 mm down the handle.
            float angle=Mathf.Asin(height/41);
            Vector3 shaft=along*Mathf.Cos(angle)-n*Mathf.Sin(angle);
            Vector3 face=n*Mathf.Cos(angle)+along*Mathf.Sin(angle);
            contact=Point(u)+mm*(height*n+41*(1-Mathf.Cos(angle))*along);
            hammer.SetPositionAndRotation(contact,Quaternion.LookRotation(Vector3.Cross(shaft,face),face));
        }

        void Wire(float seated,float lead){
            BeginMesh();
            float length=arc[arc.Length-1];
            if(length-seated<.000002f){EndMesh(feed);return;}
            float exit=ToU(lead);
            Vector3 n=N(exit),axis=(Point(ToU(lead+.00083f))-Point(ToU(lead-.00083f))).normalized;
            Vector3 start=Point(exit)+n*(.18f*mm);
            float free=length-lead;
            // Thread lies directly over the open groove for the next blow. The remaining
            // length bends clear of the work, leaving a short pre-shaped tip.
            float endBend=1-Ease(.68f,.91f,lead/length);
            Vector3 guide=Vector3.Lerp(new Vector3(-.65f,-.95f,-.65f),new Vector3(.83f,-.74f,-.72f),Ease(.12f,.52f,lead/length));
            guide=Vector3.Lerp(guide,new Vector3(.92f,.19f,-.91f),Ease(.61f,.88f,lead/length));
            Vector3 side=Vector3.Cross(T(ToU(seated)),N(ToU(seated))).normalized;
            int count=Mathf.Clamp(Mathf.CeilToInt((lead-seated)/.000095f),2,60);
            int tail=Mathf.CeilToInt(Mathf.Min(.034f,free)/.00048f);
            Vector3 pos=start,run=axis,loose=start;
            const int sides=14;
            for(int i=0;i<=count+tail;i++){
                float d=i<=count?(lead-seated)*i/count:(lead-seated)+free*(i-count)/tail;
                float param=ToU(seated+d);
                float round=seated<.000001f?1:Ease(0,.0006f,d);
                if(i<=count){
                    run=T(param);pos=Point(param)+N(param)*Mathf.Lerp(-.00012f,.00018f,round);
                    side=Vector3.Cross(run,N(param)).normalized;
                }else{
                    float dist=d-(lead-seated);
                    float bend=Ease(0,.0065f,dist);
                    Vector3 aim=Vector3.Lerp(axis,guide.normalized,bend)+n*(.71f*Ease(0,.0035f,dist));
                    loose+=aim.normalized*(free/tail);
                    Vector3 held=Point(param)+N(param)*(.00018f+.00018f*Ease(0,.002f,dist));
                    Vector3 next=Vector3.Lerp(held,loose,endBend);
                    run=(next-pos).normalized;
                    pos=next;
                    side=Vector3.ProjectOnPlane(side,run).normalized;
                }
                Vector3 top=Vector3.Cross(side,run).normalized;
                for(int j=0;j<sides;j++){
                    float a=j*(2*Mathf.PI/sides);
                    Vector3 radial=side*Mathf.Cos(a)+top*Mathf.Sin(a);
                    vv.Add(pos+side*(Mathf.Cos(a)*Mathf.Lerp(WireRadius(param)*mm,.000225f,round))+
                               top*(Mathf.Sin(a)*Mathf.Lerp(.000158f,.000225f,round)));
                    nn.Add(radial);
                }
                if(i>0)for(int j=0;j<sides;j++){
                    int b=i*sides+j,c=i*sides+(j+1)%sides;Quad(b-sides,c-sides,c,b);
                }
            }
            int end=vv.Count;
            vv.Add(pos);nn.Add(run);
            // side x top points back along the wire. Wind the cut face outwards.
            for(int j=0;j<sides;j++){ii.Add(end);ii.Add(end-sides+(j+1)%sides);ii.Add(end-sides+j);}
            EndMesh(feed);
        }

        // The bottom 2 mm are lapped flat. The rest of the tool clears the cabochon.
        Mesh oilMesh,hideMesh,backMesh;
        Transform stone,strop,backing;
        float leveled=-1,buffed=-1;
        static float Grid(float r,float h,int j,bool longitudinal){
            if(j<3)return -h+r*j/3;
            if(j>7)return h-r*(10-j)/3;
            if(longitudinal && j>3 && j<7)return j==4?-h+1.32f:j==5?-h+1.70f:-h+2.13f;
            return Mathf.Lerp(-h+r,h-r,(j-3)*.25f);
        }
        void ShapeBlock(Mesh mesh,int part){
            // Rectangular abrasive, soft leather shoe and its maple support. Dimensions in mm.
            var half=part==0?new Vector3(1.67f,1.88f,4.4f):part==1?new Vector3(2.46f,1.13f,4.2f):new Vector3(1.71f,1.09f,3.55f);
            float r=part==0?.245f:part==1?.51f:.34f;
            BeginMesh();stripUV.Clear();
            for(int f=0;f<6;f++){
                int k=f/2,a=(k+1)%3,b=(k+2)%3;
                for(int j=0;j<=10;j++)for(int i=0;i<=10;i++){
                    Vector3 v=Vector3.zero,c=Vector3.zero;
                    v[k]=(f%2==0?-1:1)*half[k];
                    v[a]=Grid(r,half[a],i,a==2);v[b]=Grid(r,half[b],j,b==2);
                    for(int h=0;h<3;h++)c[h]=Mathf.Clamp(v[h],-half[h]+r,half[h]-r);
                    Vector3 n=(v-c).normalized;
                    float wear=(.011f+.007f*Mathf.Sin(c.x*9+c.z*3.5f)+.004f*Mathf.Cos(c.y*8.9f))*Mathf.Abs(n.x*n.y+n.z*n.x);
                    Vector3 q=c+n*(r-wear);
                    float z=q.z+half.z-(part==2?-1.46f:1.35f);
                    float slope=part==0?.64f:.70f;
                    float ramp=slope*(z-.35f);
                    float bottom=part==2?2.20f+ramp:Mathf.Max(ramp,0);
                    float top=(part==2?2.20f:0)+2*half.y+ramp;
                    float t=(q.y/half.y+1)*.5f;
                    float y=Mathf.Lerp(bottom,top,t);
                    float dy=(ramp>=0||part==2)?slope:slope*t;
                    float ny=n.y*(2*half.y)/(top-bottom);
                    vv.Add(new Vector3(q.x,y,z)*mm);
                    nn.Add(new Vector3(n.x,ny,n.z-ny*dy).normalized);
                    Vector2 uv=k==2?new Vector2(.55f+v.x*.074f,.14f+v.y*.036f):
                        new Vector2(.38f+v[k==1?0:1]*.074f+.047f*f,(v.z+half.z+.1f)/(2*half.z+.2f));
                    if(part==2)uv=new Vector2(uv.y,.16f+uv.x*.34f);
                    stripUV.Add(uv);
                    if(i>0&&j>0){int x=vv.Count-1;Quad(x-12,x-11,x,x-1);}
                }
            }
            EndMesh(mesh);mesh.SetUVs(0,stripUV);mesh.RecalculateTangents();
        }
        Mesh Block(string name,string finish,int part,out Transform body){
            var mesh=Ribbon(name,Resources.Load<Material>("JadeTool/"+finish));
            ShapeBlock(mesh,part);body=transform.Find(name);body.gameObject.SetActive(false);
            return mesh;
        }
        // Measured arc fractions, alternating strokes. The second value is the
        // furthest point already worked, independent of playback direction or seek.
        static readonly float[] honing={0,.231f,.142f,.443f,.351f,.649f,.557f,.858f,.769f,1};
        static readonly float[] buffing={0,.303f,.19f,.556f,.444f,.81f,.697f,1};
        static float Stroke(float t,float[] steps,out float done){
            float total=0;for(int i=1;i<steps.Length;i++)total+=Mathf.Sqrt(Mathf.Abs(steps[i]-steps[i-1]));
            float left=t*total;done=0;
            for(int i=1;i<steps.Length;i++){
                float a=steps[i-1],b=steps[i],span=Mathf.Sqrt(Mathf.Abs(b-a));
                if(left<=span||i==steps.Length-1){
                    float at=Mathf.Lerp(a,b,Ease(0,span,left));
                    done=Mathf.Max(done,at);
                    return at;
                }
                done=Mathf.Max(done,b);left-=span;
            }
            done=1;return 1;
        }
        void FinishPose(bool leather,float t,out Vector3 anchor,out Vector3 up,out Vector3 along){
            float enter=leather?.06f:.05f,exit=leather?.91f:.94f;
            float phase=Mathf.InverseLerp(enter,exit,t);
            float at=Stroke(phase,leather?buffing:honing,out float done);
            float len=arc[arc.Length-1];
            float u=ToU((leather?1-at:at)*len);
            float coverage=ToU((leather?1-done:done)*len);
            // Margin covers the full width of the contact patch even at either terminal.
            leveled=leather?1.028f:coverage+.028f*Ease(.94f,1,done)-.028f*(1-Ease(0,.06f,done));
            buffed=leather?1-coverage+.028f*Ease(.94f,1,done)-.028f*(1-Ease(0,.06f,done)):-1;
            up=N(u);Vector3 surface=Point(u);
            Vector3 direction=leather?new Vector3(-.87f,.81f,.61f):new Vector3(.86f,.83f,.59f);
            along=Vector3.ProjectOnPlane(direction,up).normalized;
            float rise=1-Ease(0,enter,t)+Ease(exit,1,t);
            float remaining=leather?0:1-Ease(u-.026f,u+.026f,leveled);
            anchor=surface+up*mm*(.001f+.036f*remaining+rise*9.2f)+along*mm*(rise*5);
        }
        void Tools(bool show,bool leather,float progress,out Vector3 contact){
            stone.gameObject.SetActive(show&&!leather);
            strop.gameObject.SetActive(leather);
            backing.gameObject.SetActive(leather);
            contact=Vector3.zero;
            if(!show)return;
            FinishPose(leather,progress,out contact,out var up,out var along);
            Quaternion pose=Quaternion.LookRotation(along,up);
            if(leather){
                strop.SetPositionAndRotation(contact,pose);backing.SetPositionAndRotation(contact,pose);
            }else stone.SetPositionAndRotation(contact,pose);
        }

        Texture2D polishTrack;
        void BuildTrack(){
            // Map surface position to the nearest station and a feathered tool footprint.
            // Project onto the imported shoulder tangent plane. Blue is the cut line.
            const int size=512;
            var pixels=new Color32[size*size];
            // Up the shoulder both Y and Z increase. Match the shader's tangent.
            Vector2 Project(Vector3 p) => new Vector2(p.x,(p.y-.964f)*.64f+(p.z+.19f)*.768375f)*1000f;
            const float pitch=28f/size;
            for(int i=0;i<path.Length-1;i++){
                Vector2 a=Project(path[i]), b=Project(path[i+1]), delta=b-a;
                Vector2 min=(Vector2.Min(a,b)+Vector2.one*12f)/pitch;
                Vector2 max=(Vector2.Max(a,b)+Vector2.one*16f)/pitch;
                for(int j=Mathf.Max(0,(int)min.y);j<=Mathf.Min(size-1,(int)max.y+1);j++)
                for(int k=Mathf.Max(0,(int)min.x);k<=Mathf.Min(size-1,(int)max.x+1);k++){
                    var offset=new Vector2((k+.5f)*pitch-14,(j+.5f)*pitch-14)-a;
                    float f=Mathf.Clamp01(Vector2.Dot(offset,delta)/Mathf.Max(1e-9f,delta.sqrMagnitude));
                    float dist=(offset-f*delta).magnitude;
                    byte coverage=(byte)(255*Mathf.Clamp01(1-dist*dist*.25f));
                    float radius=WireRadius((i+f)/(path.Length-1));
                    byte slot=(byte)(255*Mathf.Clamp01(.5f+(radius-dist)/.096f));
                    int index=j*size+k;
                    if(slot>pixels[index].b || (slot==pixels[index].b && coverage>pixels[index].g))
                        pixels[index]=new Color32((byte)(255*(i+f)/(path.Length-1)),coverage,slot,255);
                }
            }
            polishTrack=new Texture2D(size,size,TextureFormat.RGBA32,false,true){name="Polish footprint",wrapMode=TextureWrapMode.Clamp,hideFlags=HideFlags.HideAndDontSave};
            polishTrack.SetPixels32(pixels);polishTrack.Apply(false,true);
            Shader.SetGlobalTexture("_JadeTrack",polishTrack);
        }
        void CreateInlay(){
            BuildTrack();
            BuildFixedCurls();
            oilMesh=Block("Grey green oilstone","Oilstone",0,out stone);
            hideMesh=Block("Leather polishing shoe","Leather",1,out strop);
            backMesh=Block("Strop maple core","Pearwood",2,out backing);
            MakeHammer();
            FitHandle(stone,new Vector3(0,5.56f,6.10f),new Vector3(0,.64f,1),3.45f,.61f,"Gravers_007__Beech");
            FitHandle(backing,new Vector3(0,8.08f,7.20f),new Vector3(0,.70f,1),3.65f,.61f,"Gravers_006__Wenge");
            stroke=Ribbon("Compressed gold",metal);
            feed=Ribbon("Uncompressed wire",metal);
        }

        void LateUpdate()
        {
            ApplyCraft();
            if(!soundtrack || !soundtrack.clip || Time.timeScale<=0f)return;
            if(!soundtrack.isPlaying || Mathf.Abs(soundtrack.time-soundTime)>.058f)
            {
                soundtrack.time=Mathf.Clamp(soundTime,0,soundtrack.clip.length-.01f);
                if(!soundtrack.isPlaying)soundtrack.Play();
            }
        }

        void ApplyCraft()
        {
            int index=Mathf.Clamp(Mathf.FloorToInt(craftPhase),0,(int)Operation.Display);
            var operation=(Operation)index;
            float progress=Mathf.Clamp01(craftPhase-index);
            bool carving=operation==Operation.Engrave;
            bool setting=operation==Operation.Inlay;
            bool leather=operation==Operation.Polish;
            bool finishing=operation==Operation.Level || leather;
            bool working=operation!=Operation.Display;
            tool.gameObject.SetActive(carving);
            hammer.gameObject.SetActive(setting);
            finishedOrnament.SetActive(!working);
            if(curlObject)curlObject.SetActive(working);

            leveled=buffed=-1;
            Tools(finishing,leather,progress,out var head);
            float cutTo=setting||finishing?1:0;
            float set=finishing?1:0;
            if(carving)
            {
                cutTo=Carve(progress,out head,out var shaft);
                tool.SetPositionAndRotation(head,Quaternion.FromToRotation(graverAxis,shaft)*graverRest);
            }
            if(setting)
            {
                Strike(progress,out float seated,out float lead,out head);
                set=ToU(seated);
                Wire(seated,lead);
            }
            else if(feed.vertexCount>0)feed.Clear();
            if(working)SetWire(set,leveled);
            else if(stroke.vertexCount>0)stroke.Clear();

            Shader.SetGlobalVector("_JadePass",new Vector4(leveled,buffed,finishing?1:0,working?1:0));
            Shader.SetGlobalVector("_JadeCutAndSeat",new Vector4(cutTo,set,0,0));
            Shader.SetGlobalVector("_InlayTipWS",new Vector4(head.x,head.y,head.z,working?1:0));
        }

        void OnDisable()
        {
            if(soundtrack && soundtrack.isPlaying)soundtrack.Stop();
        }

        static void DisposeGenerated(UnityEngine.Object asset){
            if(!asset)return;
            if(Application.isPlaying)Destroy(asset);
            else DestroyImmediate(asset);
        }
        void OnDestroy(){
            Shader.SetGlobalVector("_InlayTipWS",Vector4.zero);
            DisposeGenerated(hammerHead);
            foreach(var socket in sockets)DisposeGenerated(socket);
            DisposeGenerated(hammerCollar);
            DisposeGenerated(stroke);
            DisposeGenerated(fixedCurls);
            DisposeGenerated(feed);
            DisposeGenerated(oilMesh);
            DisposeGenerated(hideMesh);
            DisposeGenerated(backMesh);
            Shader.SetGlobalVector("_JadePass",Vector4.zero);
            Shader.SetGlobalVector("_JadeCutAndSeat",Vector4.zero);
            Shader.SetGlobalTexture("_JadeTrack",null);
            DisposeGenerated(polishTrack);

        }
    }
}
