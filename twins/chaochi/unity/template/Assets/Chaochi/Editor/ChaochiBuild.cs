using System;
using System.IO;
using System.Linq;
using System.Collections.Generic;
using System.Globalization;
using System.Security.Cryptography;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.SceneManagement;
using static Chaochi.Editor.ChaochiGlb;

namespace Chaochi.Editor
{
    public static class ChaochiBuild
    {
        public const string Base="Assets/Chaochi";
        public const string SceneFile=Base+"/Chaochi.unity";
        public const string Master="Source/chaochi.glb";
        const string Archive=Base+"/Archive/";
        public class Manifest { public Asset[] assets; }
        public class Asset { public string file, sha256; public long bytes; }

        [MenuItem("Chaochi/打开潮尺场景")]
        public static void Open()
        {
            if (!EditorSceneManager.SaveCurrentModifiedScenesIfUserWantsTo()) return;
            var scene=EditorSceneManager.OpenScene(SceneFile);
            var replay=scene.GetRootGameObjects().Single(g=>g.name=="Chaochi").GetComponent<ChaochiReplay>();
            Selection.activeGameObject=replay.gameObject;
            ChaochiInspector.Focus(replay);
        }
        [MenuItem("Chaochi/从全域 GLB 重建到新目录…")]
        public static void Rebuild()
        {
            string file=EditorUtility.OpenFilePanel("选择随包的全域 chaochi.glb",Path.GetFullPath("Source"),"glb");
            if (string.IsNullOrEmpty(file) || !EditorSceneManager.SaveCurrentModifiedScenesIfUserWantsTo()) return;
            string folder=AssetDatabase.GenerateUniqueAssetPath(Base+"/Rebuilt");
            AssetDatabase.CreateFolder(Base,Path.GetFileName(folder));
            Create(file,folder);
        }
        // Batch entry only for the standalone project. Never overwrite edited scenes.
        public static void Build()
        {
            Require(Application.isBatchMode && File.Exists(Master) && !File.Exists(SceneFile),
                    "批处理入口只适用于尚未生成场景的独立工程");
            Create(Master,Base);
            EditorBuildSettings.scenes=new[]{new EditorBuildSettingsScene(SceneFile,true)};
            PlayerSettings.companyName="WindWorld";
            PlayerSettings.productName="Chaochi";
            PlayerSettings.defaultScreenWidth=1440;
            PlayerSettings.defaultScreenHeight=900;
            PlayerSettings.fullScreenMode=FullScreenMode.Windowed;
            PlayerSettings.resizableWindow=true;
            AssetDatabase.SaveAssets();
        }
        static void Create(string path,string root)
        {
            // Different compilers can round positions differently. Bind to this export, not a machine-specific GLB.
            Manifest manifest;
            using (var stream=File.OpenRead(Archive+"manifest.json"))
                manifest=(Manifest)new System.Runtime.Serialization.Json.DataContractJsonSerializer(typeof(Manifest)).ReadObject(stream);
            var master=manifest.assets.Single(a=>a.file=="chaochi.glb");
            Require(new FileInfo(path).Length==master.bytes && Checksum(path)==master.sha256,
                    "模型与当前档案清单不匹配，请选择本次导出的全域 chaochi.glb。");
            var records=ReadData();
            var scene=EditorSceneManager.NewScene(NewSceneSetup.EmptyScene,NewSceneMode.Single);
            var holder=new GameObject("Chaochi");
            var replay=holder.AddComponent<ChaochiReplay>();
            replay.world=new GameObject("Hong Kong · EPSG 2326").transform;
            replay.world.SetParent(holder.transform,false);
            string folder=root+"/Generated";
            Require(!AssetDatabase.IsValidFolder(folder),"生成目录已经存在，请保留现有工程并使用新目录");
            AssetDatabase.CreateFolder(root,"Generated");
            using (var glb=new ChaochiGlb(path))
            {
                var cameras=glb.CreateHierarchy(replay.world,folder);
                replay.overview=cameras.Single(c=>c.name=="Overview");
                var nodes=replay.world.GetComponentsInChildren<Transform>().ToDictionary(t=>t.name);
                var sites=new List<TideStation>();
                foreach (var node in glb.doc.nodes.Where(n=>n.name.StartsWith("Station_")))
                {
                    var meta=node.extras;
                    string id=meta.stationId;
                    nodes.TryGetValue("Level_"+id,out var level);
                    nodes.TryGetValue("Staff_"+id,out var staff);
                    var site=new TideStation
                    {
                        id=id, label=meta.stationName, root=nodes[node.name], level=level, staff=staff,
                        longitude=meta.longitude, latitude=meta.latitude,
                        board=nodes["Reading_"+id].GetComponent<MeshRenderer>(),
                        cameras=ChaochiReplay.LensKeys.Skip(1).Select(k=>nodes[k+"_"+id].GetComponent<Camera>()).ToArray(),
                        editions=records[id].OrderBy(o=>o.archiveAt,StringComparer.Ordinal).ToArray()
                    };
                    Require(site.editions.Length==7 && site.editions[2].archiveAt==meta.archiveAt &&
                            site.editions.All(o=>o.sourceName==meta.sourceName && o.Missing==(level==null)),id+" 档案不匹配");
                    if(level) Require(Mathf.Abs(level.localPosition.y-site.editions[2].Height)<.0001f,"米数不符");
                    sites.Add(site);
                }
                replay.stations=sites.ToArray();
            }
            var sky=new Material(Shader.Find("Chaochi/Sky")){name="Harbour sky"};
            AssetDatabase.CreateAsset(sky,folder+"/HarbourSky.mat");
            RenderSettings.skybox=sky;
            var sun=new GameObject("Sunlight").AddComponent<Light>();
            sun.transform.SetParent(holder.transform,false);
            sun.type=LightType.Directional;
            sun.transform.rotation=Quaternion.LookRotation(new Vector3(-.53f,-.69f,-.51f));
            sun.shadows=LightShadows.Soft;
            sun.shadowStrength=.81f;
            sun.shadowBias=.064f;
            sun.shadowNormalBias=.17f;
            RenderSettings.sun=sun;
            var camera=new GameObject("Main Camera").AddComponent<Camera>();
            camera.tag="MainCamera";
            camera.transform.SetParent(holder.transform,false);
            camera.allowHDR=false;
            camera.allowMSAA=true;
            camera.useOcclusionCulling=false;
            camera.renderingPath=RenderingPath.Forward;
            camera.clearFlags=CameraClearFlags.Skybox;
            replay.output=camera;
            camera.gameObject.AddComponent<Skybox>().material=sky;
            camera.gameObject.AddComponent<HarbourMirror>().replay=replay;
            BindControls(replay);
            replay.Select(Array.FindIndex(replay.stations,s=>s.id=="tai_o"),1,ChaochiReplay.Snapshot);
            AssetDatabase.SaveAssets();
            string prefab=root+"/Chaochi.prefab";
            Require(PrefabUtility.SaveAsPrefabAsset(holder,prefab)!=null,"无法保存预制体");
            Require(EditorSceneManager.SaveScene(scene,root+"/Chaochi.unity"),"无法保存场景");
            AssetDatabase.SaveAssets();
            Debug.Log("CHAOCHI_NATIVE_CREATED "+root+" "+replay.stations.Length+" stations");
        }
        public static void BindControls(ChaochiReplay replay)
        {
            var controls=replay.output.GetComponent<ChaochiControls>();
            if(!controls) controls=replay.output.gameObject.AddComponent<ChaochiControls>();
            controls.glass=Shader.Find("Hidden/Chaochi/Glass");
            controls.lettering=Shader.Find("Hidden/Chaochi/Ink");
            controls.replay=replay;
            Require(controls.lettering,"文字着色器未加载");
            Require(controls.glass, "玻璃着色器未加载");
        }
        public static string Checksum(string path)
        {
            using (var sha=SHA256.Create())
            using (var file=File.OpenRead(path))
                return BitConverter.ToString(sha.ComputeHash(file)).Replace("-","").ToLowerInvariant();
        }
        public class Entry { public string version, file, sha256; }
        static Dictionary<string,List<Observation>> ReadData()
        {
            const string source=Archive+"data/";
            Entry[] files;
            using (var stream=File.OpenRead(source+"archive.json"))
                files=(Entry[])new System.Runtime.Serialization.Json.DataContractJsonSerializer(typeof(Entry[])).ReadObject(stream);
            Require(files.Length==7,"档案索引不全");
            var csv=new Dictionary<string,string[]>();
            foreach (var entry in files)
            {
                Require(entry.file==entry.version.Substring(11,5).Replace(":","")+".csv" &&
                        Checksum(source+entry.file)==entry.sha256,"原始表校验失败 "+entry.file);
                csv.Add(entry.file,File.ReadAllLines(source+entry.file));
            }
            var sites=new Dictionary<string,List<Observation>>();
            // This is the fixed schema exported with the project. Fields never contain commas.
            foreach (var line in File.ReadAllLines(Archive+"observations.csv").Skip(1))
            {
                var parts=line.Split(',');
                Require(parts.Length==8,"观测表格式变化");
                var o=new Observation { key=parts[0], archiveAt=parts[2], observedAt=parts[3],
                    heightText=parts[4],status=parts[5],archiveCsv=parts[6],sourceLine=int.Parse(parts[7],CultureInfo.InvariantCulture)};
                string id=parts[1];
                var raw=csv[o.archiveCsv][o.sourceLine-1].Split(',');
                o.sourceName=raw[0];
                Require(o.archiveAt==files.Single(f=>f.file==o.archiveCsv).version && o.observedAt==raw[1]+"T"+raw[2]+":00+08:00" &&
                        o.heightText==raw[3] && o.status==(raw[3]=="----"?"missing":"observed") &&
                        o.key==id+"_"+Path.GetFileNameWithoutExtension(o.archiveCsv), "原始行不符 "+o.key);
                if(!sites.ContainsKey(id)) sites.Add(id,new List<Observation>());
                sites[id].Add(o);
            }
            Require(sites.Count==7 && sites.Values.All(r=>r.Count==7 && r.Select(o=>o.archiveAt).Distinct().Count()==7), "缺少站点或版本");
            return sites;
        }
    }
}
