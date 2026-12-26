using System;
using System.Globalization;
using UnityEngine;

namespace Chaochi
{
    [Serializable]
    public sealed class Observation
    {
        public string key, archiveAt, observedAt, heightText, status, archiveCsv, sourceName;
        public int sourceLine;
        public bool Missing => status == "missing";
        public float Height => !Missing ? float.Parse(heightText, CultureInfo.InvariantCulture)
            : throw new InvalidOperationException("缺测记录没有观测高度");
        public string Time => observedAt.Substring(11,5);
        public string Edition => archiveAt.Substring(11,5);
        public string Display => Missing ? "缺测" : heightText + " 米";
    }

    [Serializable]
    public sealed class TideStation
    {
        public string id, label;
        public double longitude, latitude;
        public Transform root, level, staff;
        public MeshRenderer board;
        public Camera[] cameras;
        public Observation[] editions;
    }

    // Data changes are atomic. Only ambient light patterns and UI can animate between editions.
    [ExecuteAlways, DisallowMultipleComponent]
    public sealed class ChaochiReplay : MonoBehaviour
    {
        public const int Snapshot = 2;
        public static readonly string[] Lenses = {"全域鸟瞰","测站上空","栈桥漫游","临水回望","水尺近景"};
        public static readonly string[] LensKeys = {"Overview","Aerial","Walk","Reverse","Close"};
        [Header("离线档案  ·  2025 年 9 月 24 日  ·  香港时间")]
        [Range(0,6)] public int station = 5;
        [Range(0,4)] public int view = 1;
        [Range(0,6)] public int edition = Snapshot;
        [Header("显示")]
        public bool showControls = true;
        [Range(.05f,.95f)] public float opacity = .3f;
        public bool reflections = true;
        public bool reduceMotion;
        [Header("场景绑定")]
        public Transform world;
        public Camera overview, output;
        public TideStation[] stations;
        public TideStation Current => stations[station];
        public Observation Record => Current.editions[edition];
        public Camera Source => view == 0 ? overview : Current.cameras[view-1];

        MaterialPropertyBlock props;
        static readonly int MapST = Shader.PropertyToID("_MainTex_ST");
        int lastStation=-1, lastView=-1, lastEdition=-1;
        public event Action SelectionChanged;

        void OnEnable()
        {
            if (!Ready) return;
            if (Application.isPlaying) Apply();
            else RestoreBoards();
        }
        bool Ready => world && output && stations!=null && stations.Length==7 && stations[0]?.board;
        void RestoreBoards()
        {
            // Unity does not persist MaterialPropertyBlock in scenes and prefabs.
            foreach(var s in stations) if(s.board) SetBoard(s);
            lastStation=station; lastView=view; lastEdition=edition;
        }
        void SetBoard(TideStation site)
        {
            if (props==null) props=new MaterialPropertyBlock();
            site.board.GetPropertyBlock(props);
            props.SetVector(MapST, new Vector4(1,1,0,(Snapshot-edition)/(float)site.editions.Length));
            site.board.SetPropertyBlock(props);
            props.Clear();
        }
        void OnDisable() { lastStation=lastView=lastEdition=-1; }
        void Update()
        {
            if (!Ready || (lastStation==station && lastView==view && lastEdition==edition)) return;
            if(Application.isPlaying) Apply(); else RestoreBoards();
        }
        public void Select(int stationIndex, int lensIndex, int archiveIndex)
        {
            station=stationIndex;
            view=lensIndex;
            edition=archiveIndex;
            Apply();
        }
        public void Apply()
        {
            station=Mathf.Clamp(station,0,stations.Length-1);
            view=Mathf.Clamp(view,0,Lenses.Length-1);
            edition=Mathf.Clamp(edition,0,Current.editions.Length-1);
            foreach (var site in stations)
            {
                var row=site.editions[edition];
                if(site.level)
                {
                    site.level.gameObject.SetActive(!row.Missing);
                    site.staff.gameObject.SetActive(!row.Missing);
                    if (!row.Missing) site.level.localPosition=Vector3.up*row.Height;
                }
                // PNG row 2 was the initial glTF viewport. Unity uses bottom-left UV coordinates.
                SetBoard(site);
            }
            // Leave projected station positions intact. Move the common origin to keep cm ticks stable.
            world.localPosition = view==0 ? Vector3.zero : -Current.root.localPosition;
            var lens=Source;
            output.transform.SetPositionAndRotation(lens.transform.position,lens.transform.rotation);
            output.fieldOfView=lens.fieldOfView;
            output.nearClipPlane=lens.nearClipPlane;
            output.farClipPlane=lens.farClipPlane;
            lastStation=station; lastView=view; lastEdition=edition;
            SelectionChanged?.Invoke();
        }
    }
}
