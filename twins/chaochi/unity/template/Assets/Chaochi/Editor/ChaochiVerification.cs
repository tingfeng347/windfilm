using System;
using System.Linq;
using System.IO;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using static Chaochi.Editor.ChaochiGlb;

namespace Chaochi.Editor
{
    public static class ChaochiVerification
    {
        public static void Package()
        {
            Require(Application.isBatchMode, "仅在独立工程的批处理中导出");
            CaptureAll();
            var target=Path.GetFullPath("Chaochi.unitypackage");
            Require(!File.Exists(target),"导出目标已存在");
            AssetDatabase.ExportPackage(ChaochiBuild.Base,target,ExportPackageOptions.Recurse);
            Require(File.Exists(target) && new FileInfo(target).Length>0,"导出失败");
            Debug.Log("CHAOCHI_PACKAGE_OK");
        }

        static ChaochiReplay Load()
        {
            var scene=EditorSceneManager.OpenScene(ChaochiBuild.SceneFile);
            var r=scene.GetRootGameObjects().Single(g=>g.name=="Chaochi").GetComponent<ChaochiReplay>();
            Require(r && r.stations.Length==7 && r.output.enabled,"场景入口");
            var asset=AssetDatabase.LoadAssetAtPath<GameObject>(ChaochiBuild.Base+"/Chaochi.prefab");
            Require(asset && asset.GetComponent<ChaochiReplay>() && asset.GetComponentsInChildren<Camera>().Length==30,"预制体");
            return r;
        }

        public static void Check()
        {
            var r=Load();
            var native=r.GetComponentsInChildren<MeshFilter>();
            long triangles=native.Sum(f=>Enumerable.Range(0,f.sharedMesh.subMeshCount).Sum(i=>(long)f.sharedMesh.GetIndexCount(i)/3));
            Require(triangles==1730304 && native.Select(f=>f.sharedMesh).Distinct().Count()==27,"模型数量异常 "+triangles);
            Require(native.All(f=>f.sharedMesh && f.sharedMesh.HasVertexAttribute(UnityEngine.Rendering.VertexAttribute.Color)),"缺少顶点色");
            var mats=native.SelectMany(t=>t.GetComponent<MeshRenderer>().sharedMaterials).Distinct().ToArray();
            Require(mats.Length==30 && mats.All(m=>m && m.shader.isSupported && !ShaderUtil.ShaderHasError(m.shader)),"材质异常");
            Require(mats.Count(m=>m.mainTexture)!=0 && mats.Count(m=>m.mainTexture && m.mainTexture.width==512)==14,"站牌贴图");
            var names=r.GetComponentsInChildren<Camera>().Where(c=>!c.enabled).Select(c=>c.name).Distinct().ToArray();
            Require(names.Length==29,"机位丢失");
            var block=new MaterialPropertyBlock();
            int ok=0,missing=0;
            for (int s=0;s<7;++s)
            for (int e=0;e<7;++e)
            {
                r.Select(s,4,e);
                var site=r.Current;
                var record=r.Record;
                var src=File.ReadAllLines(ChaochiBuild.Base+"/Archive/data/"+record.archiveCsv)[record.sourceLine-1];
                Require(src==record.sourceName+","+record.observedAt.Substring(0,10)+","+record.Time+","+record.heightText,record.key);
                Require(site.root.position.magnitude<.001f,"局部原点错误");
                site.board.GetPropertyBlock(block);
                float offset=block.GetVector("_MainTex_ST").w;
                Require(Mathf.Abs(offset-(2-e)/7f)<.00001f,"档案贴图偏移");
                Require(site.board.enabled && site.board.gameObject.activeInHierarchy,"读数牌");
                if (record.Missing)
                {
                    Require(site.id=="wag" && !site.level && !site.staff && !site.root.Find("Indicator_wag"),"错误的缺测几何");
                    missing++;
                }
                else
                {
                    Require(site.level && site.staff && Mathf.Abs(site.level.position.y-record.Height)<.0001f,"水位错误");
                    Require(site.level.Find("Indicator_"+site.id) && site.board.transform.parent==site.level &&
                            r.Source.transform.parent==site.level,"父子层级错误");
                    ok++;
                }
                for(int v=1; v<=4; ++v)
                {
                    r.Select(s,v,e);
                    Require(r.Source.name==ChaochiReplay.LensKeys[v]+"_"+site.id && r.output.transform.position==r.Source.transform.position &&
                            Vector3.Dot(r.output.transform.forward,r.Source.transform.forward)>.99999f,"相机映射错误");
                }
            }
            Require(ok==42 && missing==7,"档案计数错误");
            r.Select(5,0,2);
            Require(r.world.localPosition==Vector3.zero && r.Source.name=="Overview","全景");
            Debug.Log("CHAOCHI_OK 7 stations 29 cameras 27 meshes "+triangles+" triangles, 30 materials, 14 textures, "+ok+" observations + "+missing+" missing");
            r.Select(5,1,2);
        }

        public static void Capture()
        {
            Check();
            var r=UnityEngine.Object.FindObjectOfType<ChaochiReplay>();
            Directory.CreateDirectory("Verification");
            foreach (int[] triplet in new[]{new[]{5,1,2},new[]{5,2,2},new[]{5,3,2},new[]{5,4,2},new[]{5,4,3},new[]{6,4,2},new[]{5,0,2},new[]{0,1,6}})
            {
                r.Select(triplet[0],triplet[1],triplet[2]);
                CaptureOne(r,"Verification/"+r.Source.name+"_"+r.Record.archiveCsv.Substring(0,4)+".png",1280,720);
            }
            ValidateShaders();
            Debug.Log("CHAOCHI_CAPTURED "+SystemInfo.graphicsDeviceName);
        }

        public static void CaptureAll()
        {
            Capture();
            var r=UnityEngine.Object.FindObjectOfType<ChaochiReplay>();
            Directory.CreateDirectory("Verification/Views");
            for(int station=0;station<7;station++)
            for(int view=station==0?0:1;view<=4;view++)
            {
                r.Select(station,view,2);
                CaptureOne(r,"Verification/Views/"+r.Source.name+".png",960,540);
            }
            ValidateShaders();
            Debug.Log("CHAOCHI_ALL_VIEWS 29");
        }

        public static void ValidateShaders()
        {
            foreach(var guid in AssetDatabase.FindAssets("t:Shader",new[]{ChaochiBuild.Base+"/Shaders"}))
            {
                var shader=AssetDatabase.LoadAssetAtPath<Shader>(AssetDatabase.GUIDToAssetPath(guid));
                foreach (var message in ShaderUtil.GetShaderMessages(shader))
                    Debug.Log("CHAOCHI_SHADER "+message.severity+" "+shader.name+" line "+message.line+" "+message.message);
                Require(shader.isSupported && !ShaderUtil.ShaderHasError(shader),shader.name);
            }
        }
        public static void CaptureOne(ChaochiReplay r, string file, int w,int h)
        {
            var target=new RenderTexture(w,h,24,RenderTextureFormat.ARGB32){antiAliasing=4};
            var pixels=new Texture2D(w,h,TextureFormat.RGB24,false);
            var old=RenderTexture.active;
            try
            {
                r.output.targetTexture=target;
                r.output.Render();
                RenderTexture.active=target;
                pixels.ReadPixels(new Rect(0,0,w,h),0,0);
                pixels.Apply();
                File.WriteAllBytes(file,pixels.EncodeToPNG());
            }
            finally
            {
                r.output.targetTexture=null;
                RenderTexture.active=old;
                target.Release();
                UnityEngine.Object.DestroyImmediate(target);
                UnityEngine.Object.DestroyImmediate(pixels);
            }
        }
    }
}
