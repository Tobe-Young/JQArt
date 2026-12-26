using UnityEditor;
using UnityEngine;
using System.Collections.Generic;

// FBX UCX_ nodes are authored collision hulls, never renderable scene geometry.
public class ShopProxyCollisionImporter : AssetPostprocessor
{
    void OnPostprocessModel(GameObject model)
    {
        if (!assetPath.StartsWith("Assets/Arts/Scenes/姜记酒楼/Models/")) return;
        foreach (var filter in model.GetComponentsInChildren<MeshFilter>(true))
        {
            if (!filter.name.StartsWith("UCX_") || !filter.sharedMesh) continue;
            var collision = filter.gameObject.GetComponent<MeshCollider>();
            if (!collision) collision = filter.gameObject.AddComponent<MeshCollider>();
            collision.sharedMesh = filter.sharedMesh;
            collision.convex = true;
            collision.isTrigger = false;
            collision.enabled = true;
            foreach (var renderer in filter.gameObject.GetComponents<Renderer>())
                Object.DestroyImmediate(renderer);
            Object.DestroyImmediate(filter);
        }
        // Small bevel faces can be collapsed by Unity's automatic lightmap unwrap.
        // Repair only degenerate UV triangles; preserve positions, normals and UV0.
        var processed = new HashSet<Mesh>();
        foreach (var filter in model.GetComponentsInChildren<MeshFilter>(true))
            if (filter.sharedMesh && processed.Add(filter.sharedMesh))
            {
                if (assetPath.EndsWith("/SmallShop.fbx") || assetPath.EndsWith("/Linen_Reduced.fbx"))
                {
                    RepairCollapsedLightmapFaces(filter.sharedMesh);
                }
            }
    }

    static void RepairCollapsedLightmapFaces(Mesh mesh)
    {
        var uv = mesh.uv2;
        if (uv.Length != mesh.vertexCount) return;
        var vertices = mesh.vertices;
        var indices = mesh.triangles;
        var repair = new List<int>();
        for (int i = 0; i < indices.Length; i += 3)
        {
            int a = indices[i], b = indices[i + 1], c = indices[i + 2];
            var u = uv[b] - uv[a]; var v = uv[c] - uv[a];
            if (Mathf.Abs(u.x * v.y - u.y * v.x) < 1e-12f &&
                Vector3.Cross(vertices[b] - vertices[a], vertices[c] - vertices[a]).sqrMagnitude > 0)
                repair.Add(i);
        }
        if (repair.Count == 0) return;
        const float gap = .012f;
        int columns = Mathf.Min(8, repair.Count);
        int rows = Mathf.CeilToInt(repair.Count / (float)columns);
        float band = Mathf.Min(.3f, rows * .12f + gap);
        float scale = 1 - band - gap;
        var triangleUV = new Vector2[indices.Length];
        for (int i = 0; i < indices.Length; i++)
            triangleUV[i] = uv[indices[i]] * scale + new Vector2(gap * .5f, band + gap * .5f);
        for (int k = 0; k < repair.Count; k++)
        {
            int i = repair[k];
            var a = vertices[indices[i]];
            var ab = vertices[indices[i + 1]] - a;
            var ac = vertices[indices[i + 2]] - a;
            // FBX units can make bevels smaller than Vector3.normalized's epsilon.
            var xAxis = ab / ab.magnitude;
            var normal = Vector3.Cross(ab, ac);
            normal /= normal.magnitude;
            var yAxis = Vector3.Cross(normal, xAxis);
            var points = new[]{Vector2.zero, new Vector2(ab.magnitude, 0),
                new Vector2(Vector3.Dot(ac, xAxis), Vector3.Dot(ac, yAxis))};
            float minX = Mathf.Min(points[0].x, points[1].x, points[2].x);
            float maxX = Mathf.Max(points[0].x, points[1].x, points[2].x);
            float minY = Mathf.Min(points[0].y, points[1].y, points[2].y);
            float maxY = Mathf.Max(points[0].y, points[1].y, points[2].y);
            float cellW = 1f / columns, cellH = band / rows;
            float factor = Mathf.Min((cellW - 2 * gap) / Mathf.Max(maxX-minX, 1e-20f),
                (cellH - 2 * gap) / Mathf.Max(maxY-minY, 1e-20f));
            var origin = new Vector2((k % columns) * cellW + gap, (k / columns) * cellH + gap);
            for (int j = 0; j < 3; j++)
                triangleUV[i+j] = origin + (points[j] - new Vector2(minX,minY)) * factor;
        }
        MeshUtility.SetPerTriangleUV2(mesh, triangleUV);
    }
}
