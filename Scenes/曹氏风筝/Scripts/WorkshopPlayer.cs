using UnityEngine;
using UnityEngine.UI;

// Only the table props are animated. The visiting player owns the view and all input.
[DisallowMultipleComponent]
public class WorkshopPlayer:MonoBehaviour {
    public AnimationClip sequence;
    public MeshFilter upper;
    public Renderer paper;
    public RawImage label;
    public Texture2D[] captions;
    public AudioSource music;
    public Light ember;
    double startedAt;
    public static readonly float[] starts={0,5,10,15,21,28,34,40,46,53,61,68,73};
    public const float Duration=80;
    [Range(0,80)]public float time;
    public bool hideCaptions = true;
    private Mesh working,original;
    private Vector3[] bent,vertices;
    private MaterialPropertyBlock brush;
    public static int Chapter(float t){
        for(int i=starts.Length-1;i>=0;i--) if(t>=starts[i])return i;
        return 0;
    }
    static float Ramp(float a,float b,float t)=>Mathf.SmoothStep(0,1,Mathf.InverseLerp(a,b,t));
    public void Sample(float t){
        time=Mathf.Clamp(t,0,Duration);
        sequence.SampleAnimation(gameObject,time);
        if(ember){
            ember.enabled=t>=15&&t<21;
            if(ember.enabled)ember.intensity=.063f+.008f*Mathf.Sin(t*17)+.0041f*Mathf.Sin(t*43);
        }
        if(label){
            label.enabled = !hideCaptions;
            if(!hideCaptions){
                int i=Chapter(time);
                label.texture=captions[i];
                float aspect=Screen.width/(float)Mathf.Max(1,Screen.height);
                float w=Mathf.Min(.8f,.55f*1.777778f/Mathf.Max(.6f,aspect));
                label.rectTransform.anchorMax=new Vector2(.031f+w,.032f+w*aspect*148/996);
                float next=i+1<starts.Length?starts[i+1]:Duration;
                float a=Ramp(0,.38f,t-(i==5?29.88f:starts[i]))*Ramp(0,.28f,next-t);
                label.color=new Color(1,1,1,a);
            }
        }
        if(brush==null)brush=new MaterialPropertyBlock();
        brush.SetFloat("_Open",t<5?1:Mathf.Lerp(-.14f,1,Ramp(40.25f,44.6f,t)));
        brush.SetFloat("_Draw",t<5?1.07f:Mathf.Lerp(-.05f,1.05f,Mathf.InverseLerp(46.38f,52.48f,t)));
        brush.SetFloat("_Fill",t<5?1.07f:Mathf.Lerp(-.05f,1.05f,Mathf.InverseLerp(53.72f,60.34f,t)));
        paper.SetPropertyBlock(brush);
        if(t>=15&&t<21)Bend(Ramp(16.4f,19.98f,t));
        else ResetMesh();
    }
    // Follow the measured arc length of the upper rib, preserving each strip section as it bends.
    public Vector3[] upperGuide;
    int[] ringIndex;
    Vector3[] localOffsets,spine;
    Quaternion[] curvature,rot;
    void Bend(float r){
        if(!working){
            original=upper.sharedMesh;working=Instantiate(original);working.name="Warm bamboo preview";working.hideFlags=HideFlags.HideAndDontSave;
            bent=original.vertices;vertices=new Vector3[bent.Length];
            ringIndex=new int[bent.Length];localOffsets=new Vector3[bent.Length];
            var line=upperGuide;
            int count=line.Length;
            spine=new Vector3[count];curvature=new Quaternion[count];rot=new Quaternion[count];
            for(int j=0;j<count;j++){
                var axis=line[Mathf.Min(j+1,count-1)]-line[Mathf.Max(0,j-1)];
                curvature[j]=Quaternion.FromToRotation(Vector3.right,axis.normalized);
            }
            for(int i=0;i<bent.Length;i++){
                Vector3 v=bent[i];v.x=Mathf.Abs(v.x);
                int slot=0;float nearest=999f;
                for(int j=0;j<count;j++){
                    float d=(line[j]-v).sqrMagnitude;
                    if(d<nearest){slot=j;nearest=d;}
                }
                ringIndex[i]=slot;
                localOffsets[i]=Quaternion.Inverse(curvature[slot])*(v-line[slot]);
            }
        }
        spine[0]=upperGuide[0];rot[0]=Quaternion.identity;
        for(int j=1;j<upperGuide.Length;j++){
            var d=upperGuide[j]-upperGuide[j-1];
            spine[j]=spine[j-1]+Vector3.Slerp(Vector3.right*d.magnitude,d,r);
            rot[j]=Quaternion.Slerp(Quaternion.identity,curvature[j],r);
        }
        for(int i=0;i<vertices.Length;i++){
            int index=ringIndex[i];
            Vector3 p=spine[index]+rot[index]*localOffsets[i];
            if(bent[i].x<0)p.x=-p.x;
            vertices[i]=p;
        }
        upper.sharedMesh=working;
        working.vertices=vertices;working.RecalculateBounds();working.RecalculateNormals();
    }

    public void ResetMesh(){
        if(working&&upper)upper.sharedMesh=original;
    }
    void OnDisable(){
       ResetMesh();
       if(working){if(Application.isPlaying)Destroy(working);else DestroyImmediate(working);}
    }
    void Start(){
        startedAt = Time.timeAsDouble;
        if(music && music.clip && music.isActiveAndEnabled){
            music.loop = true;
            music.Play();
        }
        Sample(0);
    }

    void Update(){
        // Loop even if no player, audio listener or soundtrack is present.
        Sample((float)((Time.timeAsDouble - startedAt) % Duration));
    }
}
