using System.Linq;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;

namespace Chaochi.Editor
{
    [CustomEditor(typeof(ChaochiReplay))]
    public sealed class ChaochiInspector : UnityEditor.Editor
    {
        bool showBindings;
        string[] labels,editions;
        static readonly string[] Settings={"showControls","opacity","reflections","reduceMotion"};
        static readonly string[] Bindings={"world","overview","output","stations"};

        void OnEnable()
        {
            var replay=(ChaochiReplay)target;
            if(!replay || replay.stations==null || replay.stations.Length!=7) return;
            labels=replay.stations.Select(x=>x.label+"   /   "+x.id).ToArray();
            editions=replay.Current.editions.Select(x=>x.Edition+"    "+x.archiveCsv).ToArray();
        }
        public override void OnInspectorGUI()
        {
            var replay=(ChaochiReplay)target;
            if(!replay || labels==null || !replay.output || !replay.world){DrawDefaultInspector();return;}
            serializedObject.Update();
            EditorGUILayout.Space(5);
            EditorGUILayout.LabelField("潮尺    /    七站档案",EditorStyles.boldLabel);
            EditorGUILayout.LabelField("2025 年 9 月 24 日    ·    香港时间");
            EditorGUILayout.Space(4);
            bool persistent=EditorUtility.IsPersistent(replay);
            using(new EditorGUI.DisabledScope(persistent))
            {
                EditorGUI.BeginChangeCheck();
                int station=EditorGUILayout.Popup("测站",replay.station,labels);
                int view=EditorGUILayout.Popup("机位",replay.view,ChaochiReplay.Lenses);
                int edition=EditorGUILayout.Popup("档案",replay.edition,editions);
                if(EditorGUI.EndChangeCheck())
                {
                    if(!Application.isPlaying)
                    {
                        Undo.RecordObject(replay,"切换潮尺档案");
                        Undo.RecordObject(replay.world,"调整场景原点");
                        Undo.RecordObject(replay.output.transform,"选择机位");
                        Undo.RecordObject(replay.output,"调整镜头");
                        foreach(var s in replay.stations) if(s.level) Undo.RecordObject(s.level,"切换观测高度");
                    }
                    replay.Select(station,view,edition);
                    if(!Application.isPlaying)
                    {
                        EditorUtility.SetDirty(replay);
                        EditorSceneManager.MarkSceneDirty(replay.gameObject.scene);
                    }
                    SceneView.RepaintAll();
                    serializedObject.Update();
                }
                EditorGUILayout.Space(7);
                var a=replay.Record;
                EditorGUILayout.LabelField("观测    "+a.Time+"    ·    "+a.Display,EditorStyles.boldLabel);
                EditorGUILayout.LabelField("出处    "+a.archiveCsv+"    第 "+a.sourceLine+" 行");
                if(a.Missing)EditorGUILayout.HelpBox("该观测缺测。背景海面不表示本站潮位。",MessageType.Info);
                using(new EditorGUILayout.HorizontalScope())
                {
                    if(GUILayout.Button("定位镜头")) Focus(replay);
                    if(GUILayout.Button("定位原始表"))
                        EditorGUIUtility.PingObject(AssetDatabase.LoadMainAssetAtPath(ChaochiBuild.Base+"/Archive/data/"+a.archiveCsv));
                }
            }
            EditorGUILayout.Space(6);
            foreach(string key in Settings)EditorGUILayout.PropertyField(serializedObject.FindProperty(key));
            showBindings=EditorGUILayout.Foldout(showBindings,"场景与档案绑定",true);
            if(showBindings) foreach(string key in Bindings) EditorGUILayout.PropertyField(serializedObject.FindProperty(key),true);
            serializedObject.ApplyModifiedProperties();
        }
        public static void Focus(ChaochiReplay replay)
        {
            var sceneView=SceneView.lastActiveSceneView;
            if(!sceneView || !replay || !replay.output)return;
            var camera=replay.output.transform;
            float distance=new[]{49500f,18f,6.5f,12f,1.3f}[replay.view];
            sceneView.orthographic=false;
            sceneView.LookAtDirect(camera.position+camera.forward*distance,camera.rotation,.50f*distance);
        }
    }
}
