using System;
using System.IO;
using System.Linq;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.SceneManagement;
using UnityEngine.Rendering;

public static class SmallShopLightmapRepair
{
    const string ScenePath = "Assets/Arts/Scenes/姜记酒楼/Scenes/姜记酒楼.unity";
    const string ModelFolder = "Assets/Arts/Scenes/姜记酒楼/Models";
    [MenuItem("Tools/Small Shop/Rebuild Lightmap and Model Settings")]
    static void RunFromMenu()
    {
        if (!EditorSceneManager.SaveCurrentModifiedScenesIfUserWantsTo()) return;
        var scene = EditorSceneManager.OpenScene(ScenePath, OpenSceneMode.Single);
        if (!scene.IsValid())
            throw new InvalidOperationException("Could not open Small Shop scene.");

        ConfigureModelImporters();
        AssetDatabase.Refresh(ImportAssetOptions.ForceSynchronousImport);
        scene = EditorSceneManager.OpenScene(ScenePath, OpenSceneMode.Single);
        ConfigureRenderers(scene);
        ConfigureLightingSettings();

        EditorSceneManager.MarkSceneDirty(scene);
        AssetDatabase.SaveAssets();

        Lightmapping.Clear();
        Lightmapping.Bake();
        EditorSceneManager.SaveScene(scene);
        Debug.Log("[SmallShopLightmapRepair] Model import settings, renderer lightmap settings, and baked lighting rebuilt.");
    }

    static void ConfigureModelImporters()
    {
        foreach (var guid in AssetDatabase.FindAssets("t:Model", new[] { ModelFolder }))
        {
            var path = AssetDatabase.GUIDToAssetPath(guid);
            var importer = AssetImporter.GetAtPath(path) as ModelImporter;
            if (importer == null)
                continue;

            importer.isReadable = false;
            importer.importBlendShapes = false;
            importer.importAnimation = false;
            importer.animationType = ModelImporterAnimationType.None;
            importer.generateSecondaryUV = true;
            importer.secondaryUVHardAngle = 88f;
            importer.secondaryUVMinLightmapResolution = 24;
            importer.secondaryUVMinObjectScale = 1f;
            importer.secondaryUVPackMargin = 4;
            importer.SaveAndReimport();
        }
    }

    static void ConfigureRenderers(Scene scene)
    {
        foreach (var renderer in UnityEngine.Object.FindObjectsOfType<MeshRenderer>(true))
        {
            if (renderer.gameObject.scene != scene)
                continue;

            var flags = GameObjectUtility.GetStaticEditorFlags(renderer.gameObject);
            if (IsSmallPropWithUnstableUV(renderer.name))
            {
                flags &= ~StaticEditorFlags.ContributeGI;
                GameObjectUtility.SetStaticEditorFlags(renderer.gameObject, flags);
                renderer.scaleInLightmap = 0f;
                renderer.lightProbeUsage = LightProbeUsage.BlendProbes;
                renderer.motionVectorGenerationMode = MotionVectorGenerationMode.Object;
                continue;
            }

            if ((flags & StaticEditorFlags.ContributeGI) == 0)
            {
                renderer.lightProbeUsage = LightProbeUsage.BlendProbes;
                renderer.motionVectorGenerationMode = MotionVectorGenerationMode.Object;
                continue;
            }

            renderer.scaleInLightmap = LightmapScale(renderer);
            renderer.receiveGI = ReceiveGI.Lightmaps;
            renderer.lightProbeUsage = LightProbeUsage.Off;
            renderer.motionVectorGenerationMode = MotionVectorGenerationMode.ForceNoMotion;
        }
    }

    static bool IsSmallPropWithUnstableUV(string objectName)
    {
        var name = objectName.ToLowerInvariant();
        return name.Contains("bench_splayed_leg") ||
               name.Contains("bench_end_stretcher") ||
               name.Contains("part00_jar_binding") ||
               name.Contains("part01_jar_red_cloth") ||
               name.Contains("part03_wine_jar") ||
               name.Contains("table_foot") ||
               name.Contains("tea_tray") ||
               name.Contains("wainscot_rail") ||
               name.Contains("ceiling_joist");
    }
    static float LightmapScale(MeshRenderer renderer)
    {
        var name = renderer.name.ToLowerInvariant();
        if (name.Contains("地面") || name.Contains("floor") || name.Contains("墙") || name.Contains("wall") ||
            name.Contains("屋顶") || name.Contains("roof") || name.Contains("柜台") || name.Contains("counter") ||
            name.Contains("门") || name.Contains("door") || name.Contains("窗") || name.Contains("window") ||
            name.Contains("柱") || name.Contains("column") || name.Contains("梁") || name.Contains("beam"))
            return 1f;

        var size = renderer.bounds.size;
        var extent = Mathf.Max(size.x, Mathf.Max(size.y, size.z));
        if (extent < 0.3f)
            return 0.25f;
        if (extent < 0.7f)
            return 0.5f;
        if (extent < 1.4f)
            return 0.75f;
        return 1f;
    }

    static void ConfigureLightingSettings()
    {
        var settings = Lightmapping.lightingSettings;
        if (settings == null)
            throw new InvalidOperationException("Small Shop scene has no Lighting Settings asset.");

        settings.lightmapResolution = 24f;
        settings.lightmapPadding = 4;
        settings.lightmapMaxSize = 1024;
        settings.directSampleCount = 32;
        settings.indirectSampleCount = 256;
        settings.environmentSampleCount = 128;
        settings.maxBounces = 2;
        EditorUtility.SetDirty(settings);
    }
}
