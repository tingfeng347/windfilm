using System;
using System.Collections.Generic;
using UnityEngine;

namespace Chaochi
{
    // A single font atlas plus small line-icon textures. Draw after refraction so neither
    // the UI text nor the values from the 3D scene are blurred into a second UI layer.
    internal sealed class HarbourInk : IDisposable
    {
        readonly Material material;
        readonly Font font;
        readonly Dictionary<char,CharacterInfo> atlas=new Dictionary<char,CharacterInfo>();
        const int Size=32;
        const string Characters=" 0123456789.:%/-–↑↓←→·mHEsc"+
            "潮尺香港时间离线档案观测缺米全域鸟瞰站上空栈桥漫游临水回望近景"+
            "鰂鱼涌石壁尖鼻咀大庙湾埔滘澳横澜岛选择与位"+
            "显示设置玻璃不透明度面倒影减弱控件动效开启关闭机收起恢复";
        bool dirty=true, begun;
        float baseY;
        Texture active;
        public HarbourInk(Shader shader)
        {
            material=new Material(shader){hideFlags=HideFlags.HideAndDontSave};
            font=Font.CreateDynamicFontFromOSFont(new[]{"Microsoft YaHei UI","Microsoft YaHei","PingFang SC","Noto Sans CJK SC","SimHei","Arial"},Size);
            Font.textureRebuilt+=Rebuild;
        }
        public void Dispose()
        {
            Font.textureRebuilt-=Rebuild;
            if(font)UnityEngine.Object.Destroy(font);
            if(material)UnityEngine.Object.Destroy(material);
        }
        void Rebuild(Font f){if(f==font)dirty=true;}
        void SyncAtlas()
        {
            if(!dirty) return;
            font.RequestCharactersInTexture(Characters,Size,FontStyle.Normal);
            foreach(char c in Characters)
            {
                if(font.GetCharacterInfo(c,out var glyph,Size,FontStyle.Normal)) atlas[c]=glyph;
                else if (c!=' ') Debug.LogWarning("Chaochi font missing glyph "+c);
            }
            baseY=atlas.TryGetValue('潮',out var sample)?(sample.maxY+sample.minY)*.5f:Size*.35f;
            dirty=false;
        }
        public void Begin(float width,float height)
        {
            SyncAtlas();
            GL.PushMatrix();
            GL.LoadPixelMatrix(0,width,height,0);
            active=null;
        }
        public void End()
        {
            if(begun) GL.End();
            begun=false;
            GL.PopMatrix();
        }
        void Use(Texture texture,Color color)
        {
            if(active!=texture || !begun)
            {
                if(begun)GL.End();
                material.mainTexture=texture;
                material.SetPass(0);
                GL.Begin(GL.QUADS);
                active=texture;
                begun=true;
            }
            GL.Color(color);
        }
        static void Vertex(float x,float y,Vector2 uv)
        {
            GL.TexCoord2(uv.x,uv.y); GL.Vertex3(x,y,0);
        }
        public void Segment(Vector2 a,Vector2 b,float width,Color ink)
        {
            var d=b-a;
            var n=new Vector2(-d.y,d.x).normalized*(width*.5f);
            Use(Texture2D.whiteTexture,ink);
            Vertex(a.x-n.x,a.y-n.y,Vector2.zero);
            Vertex(a.x+n.x,a.y+n.y,Vector2.up);
            Vertex(b.x+n.x,b.y+n.y,Vector2.one);
            Vertex(b.x-n.x,b.y-n.y,Vector2.right);
        }
        public void Texture(Rect r,Texture texture,Color ink)
        {
            Use(texture,ink);
            Vertex(r.x,r.y,Vector2.up);
            Vertex(r.xMax,r.y,Vector2.one);
            Vertex(r.xMax,r.yMax,Vector2.right);
            Vertex(r.x,r.yMax,Vector2.zero);
        }
        public void Text(Rect rect,string message,float size,Color color,TextAnchor alignment)
        {
            float width=0;
            foreach(var c in message)
                width+=atlas.TryGetValue(c,out var info)?info.advance:Size*.35f;
            float ratio=Mathf.Min(size/Size,rect.width/Mathf.Max(1,width));
            float x=alignment==TextAnchor.MiddleLeft?rect.x:alignment==TextAnchor.MiddleRight?
                    rect.xMax-width*ratio:rect.center.x-width*ratio*.5f;
            float y=rect.center.y+ratio*baseY;
            Use(font.material.mainTexture,color);
            foreach(var c in message)
            {
                if(!atlas.TryGetValue(c,out var glyph)){x+=ratio*Size*.35f;continue;}
                float left=x+ratio*glyph.minX,right=x+ratio*glyph.maxX;
                float top=y-ratio*glyph.maxY,bottom=y-ratio*glyph.minY;
                if(c!=' ')
                {
                    Vertex(left,top,glyph.uvTopLeft);
                    Vertex(right,top,glyph.uvTopRight);
                    Vertex(right,bottom,glyph.uvBottomRight);
                    Vertex(left,bottom,glyph.uvBottomLeft);
                }
                x+=ratio*glyph.advance;
            }
        }
    }
}
