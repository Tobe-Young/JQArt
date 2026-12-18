using System;
using System.IO;
using System.Linq;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.SceneManagement;

public static class SpiritCatVfxBuilderV3
{
    const string AssetRoot = "Assets/Arts/Character/元宇宙/人物/幽狸/灵猫特效_v3";
    static string OutputRoot => Path.Combine(Directory.GetParent(Application.dataPath).FullName, "Artifacts", "SpiritCatVfxV3");
    static string WorkRoot => Path.Combine(OutputRoot, "Inspection");
    const string RootName = "灵猫粒子特效_30FPS";
    static ParticleSystem[] previewSystems;
    static double previousTime;
    static double previewStarted;
    static double lastReport;
    static bool haveModelBounds;
    static Bounds cachedModelBounds;

    [Serializable] class Inspection
    {
        public string status, error, scenePath, parentName, parentPath, modelName;
        public bool sceneDirty, playing;
        public Vector3 parentPosition, parentScale, boundsCenter, boundsSize;
        public Vector3 viewRight, viewForward;
        public string[] materials;
        public string[] hierarchy;
        public float catQuadSize, visibleCatHeightEstimate, characterHeight;
        public int particleSystems;
        public double previewElapsed;
        public int[] liveParticleCounts;
        public float[] simulationTimes;
        public string[] sequenceTimings;
    }

    static Transform FindParent()
    {
        var chosen = Selection.activeTransform;
        if (chosen != null && chosen.name == "GameObject (1)" && chosen.Find("幽狸虚像") != null)
            return chosen;
        var matches = Resources.FindObjectsOfTypeAll<Transform>()
            .Where(t => t.gameObject.scene.IsValid() && t.gameObject.scene.isLoaded
                && t.name == "GameObject (1)" && t.Find("幽狸虚像") != null).ToArray();
        if (matches.Length != 1) throw new InvalidOperationException("Expected exactly one GameObject (1) containing 幽狸虚像, found " + matches.Length);
        return matches[0];
    }

    static Bounds ModelBounds(Transform parent)
    {
        if (haveModelBounds) return cachedModelBounds;
        var model = parent.Find("幽狸虚像");
        var renderers = model.GetComponentsInChildren<Renderer>(true)
            .Where(r => !(r is ParticleSystemRenderer)).ToArray();
        if (renderers.Length == 0) throw new InvalidOperationException("Target character has no mesh renderers.");
        Bounds bounds = new Bounds();
        bool first = true;
        foreach (var renderer in renderers)
        {
            Mesh mesh = null;
            bool temporary = false;
            var skin = renderer as SkinnedMeshRenderer;
            if (skin != null) { mesh = new Mesh(); skin.BakeMesh(mesh); temporary = true; }
            else { var filter = renderer.GetComponent<MeshFilter>(); if (filter != null) mesh = filter.sharedMesh; }
            if (mesh == null) continue;
            foreach (var vertex in mesh.vertices)
            {
                Vector3 world = renderer.transform.TransformPoint(vertex);
                if (first) { bounds = new Bounds(world,Vector3.zero); first=false; }
                else bounds.Encapsulate(world);
            }
            if (temporary) UnityEngine.Object.DestroyImmediate(mesh);
        }
        if (first) throw new InvalidOperationException("No visible character mesh vertices were available.");
        if (bounds.size.y < .1f || bounds.size.y > 20f) throw new InvalidOperationException("Unexpected character height: " + bounds.size.y);
        cachedModelBounds=bounds;
        haveModelBounds=true;
        return bounds;
    }

    static string HierarchyPath(Transform item)
    {
        string path = item.name;
        while (item.parent != null) { item = item.parent; path = item.name + "/" + path; }
        return path;
    }

    static Inspection Collect(string status)
    {
        var parent = FindParent();
        var bounds = ModelBounds(parent);
        var camera = SceneView.lastActiveSceneView != null ? SceneView.lastActiveSceneView.camera : Camera.main;
        var root = parent.Find(RootName);
        var systems = root == null ? new ParticleSystem[0] : root.GetComponentsInChildren<ParticleSystem>(true);
        return new Inspection {
            status = status, scenePath = parent.gameObject.scene.path,
            sceneDirty = parent.gameObject.scene.isDirty, playing = EditorApplication.isPlaying,
            parentName = parent.name, parentPath = HierarchyPath(parent), modelName = "幽狸虚像",
            parentPosition = parent.position, parentScale = parent.lossyScale,
            boundsCenter = bounds.center, boundsSize = bounds.size,
            viewRight = camera != null ? camera.transform.right : Vector3.right,
            viewForward = camera != null ? camera.transform.forward : Vector3.forward,
            materials = new [] { "Spirit_Cat_Upright", "Spirit_Cat_Curled", "Spirit_Cat_Leaping", "Spirit_Light", "Spirit_Mist" }
                .Select(n => { var m = LoadMaterial(n); return n + " | " + m.shader.name + " | supported=" + m.shader.isSupported + " | texture=" + m.mainTexture.width + "x" + m.mainTexture.height; }).ToArray(),
            hierarchy = root == null ? new string[0] : root.GetComponentsInChildren<Transform>().Select(HierarchyPath).ToArray(),
            characterHeight = bounds.size.y, catQuadSize = bounds.size.y * .72f,
            visibleCatHeightEstimate = bounds.size.y * .58f,
            particleSystems = systems.Length,
            previewElapsed = previewSystems == null ? 0 : EditorApplication.timeSinceStartup-previewStarted,
            liveParticleCounts = systems.Select(s => s.particleCount).ToArray(),
            simulationTimes = systems.Select(s => s.time).ToArray(),
            sequenceTimings = systems.Select(s => HierarchyPath(s.transform)+" | duration="+s.main.duration+" | lifetime="+s.main.startLifetime.constant+" | fps="+s.textureSheetAnimation.fps+" | grid="+s.textureSheetAnimation.numTilesX+"x"+s.textureSheetAnimation.numTilesY+" | loop="+s.main.loop+" | active="+s.gameObject.activeInHierarchy).ToArray()
        };
    }

    static Material LoadMaterial(string name)
    {
        var material = AssetDatabase.LoadAssetAtPath<Material>(AssetRoot + "/Materials/M_" + name + ".mat");
        if (material == null || material.shader == null || material.mainTexture == null)
            throw new InvalidOperationException("Material or texture is missing: " + name);
        return material;
    }

    static void WriteReport(Inspection report)
    {
        Directory.CreateDirectory(WorkRoot);
        File.WriteAllText(WorkRoot + "/unity-spirit-inspection.json", JsonUtility.ToJson(report,true));
    }

    [MenuItem("Tools/Spirit Cat VFX/Inspect Target")]
    public static void Inspect()
    {
        try { WriteReport(Collect("ready")); }
        catch (Exception e) { WriteReport(new Inspection {status="error",error=e.ToString()}); }
    }

    [MenuItem("Tools/Spirit Cat VFX/Build Selected Hierarchy %#F8")]
    public static void Build()
    {
        try
        {
            if (EditorApplication.isPlayingOrWillChangePlaymode) throw new InvalidOperationException("Build only in Edit Mode.");
            var parent = FindParent();
            if (parent.Find(RootName) != null) throw new InvalidOperationException("The effect already exists; refusing to create a duplicate.");
            var before = Collect("before-build");
            Directory.CreateDirectory(OutputRoot + "/Unity场景记录");
            File.WriteAllText(OutputRoot + "/Unity场景记录/创建前记录.json", JsonUtility.ToJson(before,true));
            string projectRoot = Directory.GetParent(Application.dataPath).FullName;
            string sceneFile = Path.Combine(projectRoot, before.scenePath);
            if (File.Exists(sceneFile))
                File.Copy(sceneFile, OutputRoot + "/Unity场景记录/小半神之境_创建特效前.unity", false);
            if (before.sceneDirty) throw new InvalidOperationException("Scene has unsaved edits; disk backup is not sufficient.");

            Undo.IncrementCurrentGroup();
            int undoGroup = Undo.GetCurrentGroup();
            Undo.SetCurrentGroupName("Create Spirit Cat Particle Effect");
            var bounds = ModelBounds(parent);
            float h = bounds.size.y;
            var view = SceneView.lastActiveSceneView;
            Vector3 right = view != null ? view.camera.transform.right : parent.right;
            right.y = 0; right.Normalize();
            Vector3 towardView = view != null ? -view.camera.transform.forward : -parent.forward;
            towardView.y = 0; towardView.Normalize();
            Vector3 baseline = new Vector3(bounds.center.x,bounds.min.y,bounds.center.z);
            var root = new GameObject(RootName);
            Undo.RegisterCreatedObjectUndo(root,"Create Spirit Cat Particle Effect");
            root.transform.SetParent(parent,false);
            root.layer = parent.gameObject.layer;
            string[] slotNames = {"01_立姿灵猫","02_蜷身灵猫","03_横跃灵猫"};
            string[] catMaterials = {"Spirit_Cat_Upright","Spirit_Cat_Curled","Spirit_Cat_Leaping"};
            float[] horizontal = {-.61f,.61f,-.66f};
            float[] heights = {1.05f,1.02f,.35f};
            Bounds framing = bounds;
            for (int i=0;i<3;i++)
            {
                var slot = new GameObject(slotNames[i]);
                Undo.RegisterCreatedObjectUndo(slot,"Create Spirit Cat Particle Effect");
                slot.transform.SetParent(root.transform,false);
                slot.transform.position = baseline + right*(horizontal[i]*h) + Vector3.up*(heights[i]*h) + towardView*(.20f*h);
                slot.layer = root.layer;
                float catSize = .72f*h;
                float outerSize = catSize*448f/360f;
                CreateParticle(slot.transform,"猫体_64帧_30FPS",LoadMaterial(catMaterials[i]),8,8,catSize,0,i*101+11);
                CreateParticle(slot.transform,"流光_128帧_30FPS",LoadMaterial("Spirit_Light"),16,8,outerSize,10,i*101+23);
                CreateParticle(slot.transform,"薄雾_128帧_30FPS",LoadMaterial("Spirit_Mist"),16,8,outerSize,-10,i*101+37);
                framing.Encapsulate(new Bounds(slot.transform.position,Vector3.one*outerSize));
            }
            Undo.CollapseUndoOperations(undoGroup);
            EditorSceneManager.MarkSceneDirty(parent.gameObject.scene);
            if (!EditorSceneManager.SaveScene(parent.gameObject.scene)) throw new IOException("Scene save failed.");
            string prefabPath = AssetRoot + "/Prefabs/SpiritCatVFX_30FPS.prefab";
            Directory.CreateDirectory(Path.Combine(projectRoot,AssetRoot,"Prefabs"));
            AssetDatabase.Refresh();
            PrefabUtility.SaveAsPrefabAsset(root,prefabPath);
            AssetDatabase.SaveAssets();
            Selection.activeGameObject = root;
            EditorGUIUtility.PingObject(root);
            if (view != null) view.Frame(framing,false);
            StartPreview();
            WriteReport(Collect("created-and-saved"));
            Debug.Log("[SpiritCatVFX] Created 9 particle systems under " + HierarchyPath(root.transform) + "; 30 FPS; saved scene and prefab.");
        }
        catch (Exception e)
        {
            WriteReport(new Inspection {status="build-error",error=e.ToString()});
            Debug.LogError("[SpiritCatVFX] " + e);
        }
    }

    static void CreateParticle(Transform parent,string name,Material material,int columns,int rows,float size,int sorting,int seed)
    {
        var go = new GameObject(name);
        Undo.RegisterCreatedObjectUndo(go,"Create Spirit Cat Particle Effect");
        go.transform.SetParent(parent,false);
        go.layer = parent.gameObject.layer;
        var ps = go.AddComponent<ParticleSystem>();
        ps.Stop(true,ParticleSystemStopBehavior.StopEmittingAndClear);
        ps.useAutoRandomSeed = false;
        ps.randomSeed = (uint)seed;
        float period = columns*rows/30f;
        var main = ps.main;
        main.duration = period;
        main.loop = true;
        main.prewarm = false;
        main.startDelay = 0;
        main.startLifetime = period;
        main.startSpeed = 0;
        main.startSize = size;
        main.startRotation = 0;
        main.startColor = Color.white;
        main.gravityModifier = 0;
        main.simulationSpace = ParticleSystemSimulationSpace.Local;
        main.simulationSpeed = 1;
        main.scalingMode = ParticleSystemScalingMode.Shape;
        main.maxParticles = 1;
        main.playOnAwake = true;
        main.cullingMode = ParticleSystemCullingMode.AlwaysSimulate;
        var emission = ps.emission;
        emission.enabled = true;
        emission.rateOverTime = 0;
        emission.rateOverDistance = 0;
        emission.SetBursts(new [] {new ParticleSystem.Burst(0,1)});
        var shape = ps.shape; shape.enabled = false;
        var velocity = ps.velocityOverLifetime; velocity.enabled = false;
        var color = ps.colorOverLifetime; color.enabled = false;
        var sizeLife = ps.sizeOverLifetime; sizeLife.enabled = false;
        var noise = ps.noise; noise.enabled = false;
        var sheet = ps.textureSheetAnimation;
        sheet.enabled = true;
        sheet.mode = ParticleSystemAnimationMode.Grid;
        sheet.numTilesX = columns;
        sheet.numTilesY = rows;
        sheet.animation = ParticleSystemAnimationType.WholeSheet;
        sheet.timeMode = ParticleSystemAnimationTimeMode.FPS;
        sheet.fps = 30;
        sheet.startFrame = 0;
        sheet.cycleCount = 1;
        sheet.uvChannelMask = UVChannelFlags.UV0;
        var renderer = go.GetComponent<ParticleSystemRenderer>();
        renderer.sharedMaterial = material;
        renderer.renderMode = ParticleSystemRenderMode.Billboard;
        renderer.alignment = ParticleSystemRenderSpace.View;
        renderer.sortMode = ParticleSystemSortMode.None;
        renderer.sortingOrder = sorting;
        renderer.minParticleSize = 0;
        renderer.maxParticleSize = 3;
        renderer.shadowCastingMode = ShadowCastingMode.Off;
        renderer.receiveShadows = false;
        renderer.lightProbeUsage = LightProbeUsage.Off;
        renderer.reflectionProbeUsage = ReflectionProbeUsage.Off;
        ps.Simulate(1f/30f,false,true,false);
    }

    [MenuItem("Tools/Spirit Cat VFX/Start Scene Preview %#F9")]
    public static void StartPreview()
    {
        var root = FindParent().Find(RootName);
        if (root == null) return;
        previewSystems = root.GetComponentsInChildren<ParticleSystem>();
        foreach (var ps in previewSystems) ps.Simulate(1f/30f,false,true,false);
        previousTime = previewStarted = EditorApplication.timeSinceStartup;
        lastReport = 0;
        EditorApplication.update -= UpdatePreview;
        EditorApplication.update += UpdatePreview;
    }

    [MenuItem("Tools/Spirit Cat VFX/Fit Effects Below Ceiling %#F10")]
    public static void FitEffectsBelowCeiling()
    {
        var parent=FindParent();
        var root=parent.Find(RootName);
        if(root==null) return;
        var bounds=ModelBounds(parent);
        float[] heights={.70f,.70f,.28f};
        string[] slots={"01_立姿灵猫","02_蜷身灵猫","03_横跃灵猫"};
        for(int i=0;i<slots.Length;i++)
        {
            var slot=root.Find(slots[i]);
            Undo.RecordObject(slot,"Fit Spirit Cats Below Ceiling");
            var position=slot.position;
            position.y=bounds.min.y+bounds.size.y*heights[i];
            slot.position=position;
        }
        EditorSceneManager.MarkSceneDirty(parent.gameObject.scene);
        EditorSceneManager.SaveScene(parent.gameObject.scene);
        PrefabUtility.SaveAsPrefabAsset(root.gameObject,AssetRoot+"/Prefabs/SpiritCatVFX_30FPS.prefab");
        AssetDatabase.SaveAssets();
        Selection.activeGameObject=root.gameObject;
        StartPreview();
        WriteReport(Collect("room-placement-saved"));
        Debug.Log("[SpiritCatVFX] Adjusted particle positions below the room ceiling and saved scene/prefab.");
    }

    [MenuItem("Tools/Spirit Cat VFX/Stop Scene Preview")]
    public static void StopPreview()
    {
        EditorApplication.update -= UpdatePreview;
        previewSystems = null;
    }

    [MenuItem("Tools/Spirit Cat VFX/Set Cat Loops To One Second %#F11")]
    public static void SetCatLoopsToOneSecond()
    {
        try
        {
            if(EditorApplication.isPlayingOrWillChangePlaymode) throw new InvalidOperationException("Apply timing in Edit Mode.");
            var parent=FindParent();
            var root=parent.Find(RootName);
            if(root==null) throw new InvalidOperationException("Particle root was not found.");
            var cats=root.GetComponentsInChildren<ParticleSystem>(true).Where(p=>p.name.StartsWith("猫体_")).OrderBy(p=>p.transform.parent.name).ToArray();
            if(cats.Length!=3) throw new InvalidOperationException("Expected three cat body particle systems.");
            string[] bases={"Spirit_Cat_Upright","Spirit_Cat_Curled","Spirit_Cat_Leaping"};
            var textures=new Texture2D[3];
            for(int i=0;i<3;i++)
            {
                string path=AssetRoot+"/Textures/"+bases[i]+"_30frames_1s.png";
                AssetDatabase.ImportAsset(path,ImportAssetOptions.ForceSynchronousImport);
                var importer=(TextureImporter)AssetImporter.GetAtPath(path);
                importer.textureType=TextureImporterType.Default;
                importer.npotScale=TextureImporterNPOTScale.None;
                importer.maxTextureSize=2048;
                importer.mipmapEnabled=false;
                importer.alphaIsTransparency=true;
                importer.textureCompression=TextureImporterCompression.Uncompressed;
                importer.wrapMode=TextureWrapMode.Clamp;
                importer.filterMode=FilterMode.Bilinear;
                importer.SaveAndReimport();
                textures[i]=AssetDatabase.LoadAssetAtPath<Texture2D>(path);
                if(textures[i]==null || textures[i].width!=1536 || textures[i].height!=1280)
                    throw new InvalidOperationException("The 30-frame atlas did not import at its correct dimensions.");
            }
            Directory.CreateDirectory(OutputRoot+"/灵猫1秒循环");
            File.WriteAllText(OutputRoot+"/灵猫1秒循环/修改前参数.json",JsonUtility.ToJson(Collect("before-retime"),true));
            StopPreview();
            Undo.IncrementCurrentGroup();
            int undoGroup=Undo.GetCurrentGroup();
            Undo.SetCurrentGroupName("Set Spirit Cats To One Second");
            for(int i=0;i<3;i++)
            {
                var ps=cats[i];
                var renderer=ps.GetComponent<ParticleSystemRenderer>();
                Undo.RecordObject(ps,"Set Cat Sequence To One Second");
                Undo.RecordObject(renderer,"Assign One Second Cat Sequence");
                Undo.RecordObject(ps.gameObject,"Rename One Second Cat Sequence");
                ps.Stop(false,ParticleSystemStopBehavior.StopEmittingAndClear);
                var main=ps.main;
                main.duration=1f;
                main.startLifetime=1f;
                main.simulationSpeed=1f;
                var sheet=ps.textureSheetAnimation;
                sheet.numTilesX=6;
                sheet.numTilesY=5;
                sheet.timeMode=ParticleSystemAnimationTimeMode.FPS;
                sheet.fps=30f;
                sheet.startFrame=0;
                sheet.cycleCount=1;
                string materialPath=AssetRoot+"/Materials/M_"+bases[i]+"_1s.mat";
                var material=AssetDatabase.LoadAssetAtPath<Material>(materialPath);
                if(material==null)
                {
                    material=new Material(renderer.sharedMaterial);
                    material.name="M_"+bases[i]+"_1s";
                    AssetDatabase.CreateAsset(material,materialPath);
                }
                material.mainTexture=textures[i];
                EditorUtility.SetDirty(material);
                renderer.sharedMaterial=material;
                ps.gameObject.name="猫体_30帧_1秒";
                EditorUtility.SetDirty(ps);
                EditorUtility.SetDirty(renderer);
            }
            Undo.FlushUndoRecordObjects();
            Undo.CollapseUndoOperations(undoGroup);
            EditorSceneManager.MarkSceneDirty(parent.gameObject.scene);
            if(!EditorSceneManager.SaveScene(parent.gameObject.scene)) throw new IOException("Scene save failed.");
            PrefabUtility.SaveAsPrefabAsset(root.gameObject,AssetRoot+"/Prefabs/SpiritCatVFX_30FPS.prefab");
            AssetDatabase.SaveAssets();
            StartPreview();
            WriteReport(Collect("one-second-cats-saved"));
            Debug.Log("[SpiritCatVFX] Three cat body sequences changed to 30 frames at 30 FPS, one second per cycle. Light and mist timings preserved.");
        }
        catch(Exception e)
        {
            WriteReport(new Inspection {status="retime-error",error=e.ToString()});
            Debug.LogError("[SpiritCatVFX] "+e);
        }
    }

    static void UpdatePreview()
    {
        if (EditorApplication.isPlayingOrWillChangePlaymode || EditorApplication.isCompiling)
        {
            StopPreview();
            return;
        }
        double now = EditorApplication.timeSinceStartup;
        float dt = Mathf.Clamp((float)(now-previousTime),0,.1f);
        previousTime = now;
        bool active = false;
        foreach (var ps in previewSystems)
        {
            if (ps == null) continue;
            active = true;
            ps.Simulate(dt,false,false,false);
        }
        if (!active)
        {
            StopPreview();
            return;
        }
        SceneView.RepaintAll();
        if (now-lastReport>2)
        {
            lastReport=now;
            try { WriteReport(Collect("preview-running")); } catch { }
        }
    }
}
