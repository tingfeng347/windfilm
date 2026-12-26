using UnityEngine;

namespace Chaochi
{
    // Compact line icons drawn once at 3x. No icon font or network dependency.
    internal static class HarbourIcons
    {
        public const int Previous=5, Next=6, Settings=7, Crest=8, Tick=9, Dot=10;
        public static Texture2D[] Create()
        {
            const int size=72;
            var set=new Texture2D[11];
            for(int glyph=0;glyph<set.Length;glyph++)
            {
                var texture=new Texture2D(size,size,TextureFormat.RGBA32,true)
                {
                    filterMode=FilterMode.Trilinear, wrapMode=TextureWrapMode.Clamp,
                    hideFlags=HideFlags.HideAndDontSave, name="Tide icon "+glyph
                };
                var pixels=new Color32[size*size];
                for(int y=0;y<size;y++)
                for(int x=0;x<size;x++)
                {
                    var p=new Vector2((x+.5f)/3f,24-(y+.5f)/3f);
                    float dist=100, width=.96f;
                    void Line(float a,float b,float c,float d)
                    {
                        var u=p-new Vector2(a,b); var v=new Vector2(c-a,d-b);
                        dist=Mathf.Min(dist,(u-v*Mathf.Clamp01(Vector2.Dot(u,v)/Mathf.Max(.0001f,v.sqrMagnitude))).magnitude);
                    }
                    void Circle(float cx,float cy,float r)
                    {
                        dist=Mathf.Min(dist,Mathf.Abs((p-new Vector2(cx,cy)).magnitude-r));
                    }
                    void Wave(float cy)
                    {
                        float f=Mathf.Clamp(p.x,2,22);
                        dist=Mathf.Min(dist,(p-new Vector2(f,cy+1.35f*Mathf.Cos((f-2)*Mathf.PI*.2f))).magnitude);
                    }
                    switch(glyph)
                    {
                        case 0:
                            Line(2,17,9,5); Line(9,5,16,17); Line(2,17,22,17);
                            Line(12,10,15,6); Line(15,6,22,17); Line(4,21,20,21); break;
                        case 1:
                            Circle(12,12,4);
                            for(int a=-1;a<=1;a+=2)
                            for(int b=-1;b<=1;b+=2)
                            {
                                Line(12+a*9,12+b*8,12+a*9,12+b*5);
                                Line(12+a*8,12+b*9,12+a*5,12+b*9);
                                Line(12+a*9,12+b*8,12+a*8,12+b*9);
                            }
                            break;
                        case 2:
                            for(int a=6;a<=18;a+=6) Line(a,5,a,19);
                            for(int a=7;a<=17;a+=5) Line(2,a,22,a);
                            break;
                        case 3:
                            Wave(10); Wave(15); Wave(20); Circle(12,5,2.6f); break;
                        case 4:
                            Line(6,2,18,2); Line(6,22,18,22); Line(6,2,6,22); Line(18,2,18,22);
                            for(int a=6;a<=18;a+=4) Line(6,a,a==10||a==18?12:10,a);
                            break;
                        case Previous: Line(15,5,8,12); Line(8,12,15,19); width=1.19f; break;
                        case Next: Line(9,5,16,12); Line(16,12,9,19); width=1.19f; break;
                        case Settings:
                            for(int a=0;a<3;a++)
                            {
                                float cy=5+a*7, cx=a==1?15:8;
                                Line(3,cy,cx-2,cy); Circle(cx,cy,2.05f); Line(cx+2,cy,21,cy);
                            }
                            break;
                        case Crest: Wave(5); Wave(12); Wave(19); width=1.42f; break;
                        case Tick: Line(4,12,10,18); Line(10,18,20,6); width=1.3f; break;
                        case Dot: width=10; Circle(12,12,0); break;
                    }
                    pixels[x+y*size]=new Color(1,1,1,Mathf.Clamp01((width-dist)*3f+.5f));
                }
                texture.SetPixels32(pixels); texture.Apply(true,true);
                set[glyph]=texture;
            }
            return set;
        }
    }
}
