using UnityEngine;

namespace Chaochi
{
    [ExecuteAlways, RequireComponent(typeof(Camera)), DisallowMultipleComponent]
    public sealed class HarbourMirror : MonoBehaviour
    {
        public ChaochiReplay replay;
        Camera mirror;
        RenderTexture buffer;
        static bool drawing;
        const string MirrorEnabled = "_ChaochiMirrorOn";

        void OnPreCull()
        {
            if (drawing || !replay || !replay.world) return;
            var source=GetComponent<Camera>();
            if(replay.view==4 || replay.view==0)
            {
                float aspect=Mathf.Max(.2f,source.aspect);
                source.fieldOfView=Mathf.Rad2Deg*2f*Mathf.Atan(Mathf.Tan(replay.Source.fieldOfView*Mathf.Deg2Rad*.5f)*Mathf.Max(1,(replay.view==0?1.69f:1.32f)/aspect));
            }
            if (!replay.reflections || replay.view==0 || replay.view==4 || replay.Record.Missing)
            {
                Shader.SetGlobalFloat(MirrorEnabled,0);
                return;
            }
            float height=replay.Current.level.position.y;
            if(source.transform.position.y <= height+.02f) return;
            if (!mirror)
            {
                var go=new GameObject("Chaochi reflection",typeof(Camera)){hideFlags=HideFlags.HideAndDontSave};
                mirror=go.GetComponent<Camera>();
                mirror.enabled=false;
            }
            int w=Mathf.Clamp((source.pixelWidth*2/3+1)&~1,64,1440);
            int h=Mathf.Max(64,Mathf.RoundToInt(w/Mathf.Max(.3f,source.aspect)));
            if (!buffer || buffer.width!=w || buffer.height!=h)
            {
                if (buffer) { mirror.targetTexture=null; Release(buffer); }
                buffer=new RenderTexture(w,h,24,RenderTextureFormat.ARGB32)
                {
                    hideFlags=HideFlags.HideAndDontSave, name="Chaochi optics",wrapMode=TextureWrapMode.Clamp
                };
            }
            mirror.CopyFrom(source);
            mirror.enabled=false; mirror.allowMSAA=false; mirror.allowHDR=false;
            mirror.useOcclusionCulling=false; mirror.targetTexture=buffer;
            var reflect=Matrix4x4.identity;
            reflect.m11=-1f; reflect.m13=2f*height;
            var pos=source.transform.position;
            mirror.transform.position=reflect.MultiplyPoint(pos);
            mirror.transform.rotation=Quaternion.LookRotation(reflect.MultiplyVector(source.transform.forward),reflect.MultiplyVector(source.transform.up));
            var mat=source.worldToCameraMatrix*reflect;
            mirror.worldToCameraMatrix=mat;
            var point=mat.MultiplyPoint(new Vector3(0,height+.018f,0));
            var normal=mat.MultiplyVector(Vector3.up).normalized;
            var clip=new Vector4(normal.x,normal.y,normal.z,-Vector3.Dot(point,normal));
            mirror.projectionMatrix=source.CalculateObliqueMatrix(clip);
            bool invert=GL.invertCulling;
            try
            {
                drawing=true;
                Shader.SetGlobalFloat(MirrorEnabled,0);
                GL.invertCulling=!invert;
                mirror.Render();
                Shader.SetGlobalTexture("_ChaochiMirror",buffer);
                Shader.SetGlobalFloat(MirrorEnabled,1);
            }
            finally { GL.invertCulling=invert; drawing=false; }
        }
        void OnPostRender() { Shader.SetGlobalFloat(MirrorEnabled,0); }
        static void Release(Object o)
        {
            if (Application.isPlaying) Destroy(o); else DestroyImmediate(o);
        }
        void OnDisable()
        {
            Shader.SetGlobalFloat(MirrorEnabled,0);
            if (mirror) { mirror.targetTexture=null; Release(mirror.gameObject); }
            if (buffer) { buffer.Release(); Release(buffer); }
        }
    }
}
