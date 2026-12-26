using System;
using UnityEngine;

namespace Chaochi
{
    [RequireComponent(typeof(Camera)), DisallowMultipleComponent]
    public sealed class ChaochiControls : MonoBehaviour
    {
        public ChaochiReplay replay;
        public Shader glass, lettering;
        enum Menu { None, Sites, Editions, Settings }
        Menu menu;
        Material lens;
        HarbourInk ink;
        Texture2D[] icons;
        Rect dock, site, dates, options, panel, row, slider;
        readonly Rect[] pins=new Rect[7];
        readonly Vector2[] anchors=new Vector2[7];
        readonly Vector4[] pinBoxes=new Vector4[7];
        float width,height,scale,cell,position,velocity;
        bool changing, dragging;
        int dragIndex;
        string[] clockLabels;
        const float LineHeight=32;
        const int PinCount=7;
        // Logical points keep the controls compact inside the editor's Game tab.
        void OnEnable()
        {
            if(replay) position=replay.view;
        }
        void Start()
        {
            if(glass && glass.isSupported)
                lens=new Material(glass){hideFlags=HideFlags.HideAndDontSave};
            ink=new HarbourInk(lettering);
            icons=HarbourIcons.Create();
            clockLabels=Array.ConvertAll(replay.Current.editions,x=>x.Edition);
            position=replay.view;
        }
        void OnApplicationFocus(bool focused)
        {
            if(!focused) changing=dragging=false;
        }
        void OnDisable()
        {
            changing=dragging=false;
            menu=Menu.None;
        }
        void OnDestroy()
        {
            if (lens) Destroy(lens);
            if (icons!=null) foreach (var icon in icons) if(icon) Destroy(icon);
            ink?.Dispose();
        }
        void Update()
        {
            float target=dragging?dragIndex:replay.view;
            if(replay.reduceMotion){position=target;velocity=0;}
            else position=Mathf.SmoothDamp(position,target,ref velocity,.105f,40f,Time.unscaledDeltaTime);
        }
        static Rect At(float x,float y,float w,float h) => new Rect(x-w*.5f,y-h*.5f,w,h);
        void Layout(int w,int h)
        {
            scale=Mathf.Clamp(Mathf.Min(w/1120f,h/680f),.86f,1.65f);
            scale=Mathf.Min(scale,Mathf.Min(w/560f,h/455f));
            width=w/scale; height=h/scale;
            cell=width<800?72:82;
            dock=At(width*.5f,height-35,cell*5+10,62);
            site=new Rect(14,width<890?height-126:height-59,207,48);
            dates=new Rect(width-219,14,153,42);
            options=new Rect(width-56,14,42,42);
            float menuHeight=menu==Menu.Settings?226:260;
            panel=menu==Menu.Sites?new Rect(site.x,site.y-menuHeight-9,259,menuHeight):
                new Rect(width-14-259,dates.yMax+9,259,menuHeight);
            if(panel.y<4) panel.y=4;
            row=new Rect(panel.x+8,panel.y+29,panel.width-16,LineHeight-1);
            slider=new Rect(panel.x+20,panel.y+58,panel.width-40,25);
            if(replay.view!=0) return;
            for(int i=0;i<PinCount;i++)
            {
                Vector3 screen=replay.output.WorldToViewportPoint(replay.stations[i].root.position);
                anchors[i]=new Vector2(screen.x*width,(1-screen.y)*height);
            }
            for(int i=0;i<PinCount;i++)
            {
                var anchor=anchors[i];
                float best=float.MaxValue;
                for(int k=0;k<18;k++)
                {
                    float dx=(k/2%3==0?0:k/2%3==1?-1:1)*69;
                    float dy=(k%2==0?-1:1)*(29+k/6*48);
                    var p=At(Mathf.Clamp(anchor.x+dx,68,width-68),Mathf.Clamp(anchor.y+dy,86,height-105),122,41);
                    var pad=new Rect(p.x-4,p.y-4,p.width+8,p.height+8);
                    float score=(p.center-anchor).sqrMagnitude+(dy>0?16f:0);
                    for(int j=0;j<PinCount;j++)if(pad.Contains(anchors[j]))score+=120000;
                    for(int j=0;j<i;j++)if(pad.Overlaps(pins[j]))score+=70000;
                    if(pad.Overlaps(site)||pad.Overlaps(dock))score+=200000;
                    if(score>=best) continue;
                    best=score; pins[i]=p;
                }
                pinBoxes[i]=Box(pins[i]);
            }
        }
        static Vector4 Box(Rect r)=> new Vector4(r.center.x,r.center.y,r.width*.5f,r.height*.5f);
        Rect Row(int i) => new Rect(row.x,row.y+i*LineHeight,row.width,row.height);
        Rect Cell(int i) => new Rect(dock.x+5+i*cell,dock.y+5,cell,52);
        void OnRenderImage(RenderTexture source,RenderTexture destination)
        {
            if(!replay || !lens || !replay.showControls) {Graphics.Blit(source,destination);return;}
            Layout(source.width,source.height);
            var blur=RenderTexture.GetTemporary(Mathf.Max(2,source.width/5),Mathf.Max(2,source.height/5),0,source.format);
            try
            {
                blur.wrapMode=TextureWrapMode.Clamp;
                blur.filterMode=FilterMode.Bilinear;
                Graphics.Blit(source,blur);
                lens.SetTexture("_Soft",blur);
                lens.SetVector("_Viewport",new Vector4(width,height,0,0));
                lens.SetVector("_Dock",Box(dock));
                lens.SetVector("_Site",Box(site));
                lens.SetVector("_Archive",Box(dates));
                lens.SetVector("_Options",Box(options));
                lens.SetVector("_Panel",menu!=Menu.None?Box(panel):Vector4.zero);
                lens.SetVector("_Selected",menu==Menu.Sites?Box(Row(replay.station)):menu==Menu.Editions?Box(Row(replay.edition)):Vector4.zero);
                float stretch=replay.reduceMotion?0:Mathf.Min(1f,Mathf.Abs(velocity)*.043f);
                float head=dock.x+5+cell*(position+.5f);
                float radius=cell*.5f+Mathf.Min(10*stretch,Mathf.Min(head-dock.x-5,dock.xMax-head-5)-cell*.5f);
                lens.SetVector("_Pill",new Vector4(head,dock.center.y,radius,26-stretch*3));
                lens.SetFloat("_Opacity",replay.opacity);
                lens.SetFloat("_Overview",replay.view==0?1f:0f);
                lens.SetVectorArray("_Pins",pinBoxes);
                Graphics.Blit(source,destination,lens);
                var old=RenderTexture.active;
                RenderTexture.active=destination;
                ink.Begin(width,height);
                try { Draw(); }
                finally { ink.End(); RenderTexture.active=old; }
            }
            finally{ RenderTexture.ReleaseTemporary(blur); }
        }

        void Change(int s,int v,int e)
        {
            replay.Select((s+7)%7,Mathf.Clamp(v,0,4),Mathf.Clamp(e,0,6));
            menu=Menu.None;
        }
        void Toggle(Menu which){menu=menu==which?Menu.None:which;}
        void SetOpacity(float x){replay.opacity=Mathf.Lerp(.05f,.95f,Mathf.Clamp01((x-slider.x)/slider.width));}
        int LensAt(Vector2 p)=>Mathf.Clamp(Mathf.FloorToInt((p.x-dock.x-5)/cell),0,4);

        internal bool Handle(EventType type,Vector2 pointer,KeyCode key=KeyCode.None)
        {
            int s=replay.station,v=replay.view,a=replay.edition;
            if (type==EventType.KeyDown)
            {
                var k=key;
                if (k>=KeyCode.Alpha1 && k<=KeyCode.Alpha5) Change(s,(int)k-(int)KeyCode.Alpha1,a);
                else if (k==KeyCode.UpArrow) Change(s-1,v,a);
                else if (k==KeyCode.DownArrow) Change(s+1,v,a);
                else if (k==KeyCode.LeftArrow) Change(s,v,a-1);
                else if (k==KeyCode.RightArrow) Change(s,v,a+1);
                else if (k==KeyCode.Escape) menu=Menu.None;
                else if (k==KeyCode.H) { replay.showControls=!replay.showControls; menu=Menu.None; }
                else return false;
                return true;
            }
            if(!replay.showControls || scale<=0) return false;
            var p=pointer/scale;
            if (type==EventType.MouseDrag || type==EventType.MouseUp)
            {
                if (changing) SetOpacity(p.x);
                if (dragging) dragIndex=LensAt(p);
                bool handled=changing||dragging;
                if(type==EventType.MouseUp)
                {
                    if(dragging) Change(s,dragIndex,a);
                    changing=dragging=false;
                }
                return handled;
            }
            if(type!=EventType.MouseDown) return false;
            if(menu!=Menu.None && panel.Contains(p))
            {
                if(menu==Menu.Settings)
                {
                    if(slider.Contains(p)) {changing=true;SetOpacity(p.x);}
                    else if(SettingsRow(0).Contains(p)) replay.reflections=!replay.reflections;
                    else if(SettingsRow(1).Contains(p)) replay.reduceMotion=!replay.reduceMotion;
                }
                else for(int i=0;i<7;i++)
                {
                    if (!Row(i).Contains(p)) continue;
                    if(menu==Menu.Sites) Change(i,v==0?1:v,a); else Change(s,v,i);
                    return true;
                }
            }
            else if(dock.Contains(p)) {menu=Menu.None;dragging=true;dragIndex=LensAt(p);}
            else if(options.Contains(p)) Toggle(Menu.Settings);
            else if(site.Contains(p))
            {
                if (p.x<site.x+38) Change(s-1,v,a);
                else if(p.x>site.xMax-38) Change(s+1,v,a);
                else Toggle(Menu.Sites);
            }
            else if(dates.Contains(p))
            {
                if(p.x<dates.x+34) Change(s,v,a-1);
                else if(p.x>dates.xMax-34) Change(s,v,a+1);
                else Toggle(Menu.Editions);
            }
            else if(menu!=Menu.None) menu=Menu.None;
            else if(v==0)
            {
                for(int i=0;i<7;i++) if(pins[i].Contains(p)) {Change(i,1,a);return true;}
            }
            else return false;
            return true;
        }
        Rect SettingsRow(int i)=>new Rect(panel.x+13,panel.y+84+33*i,panel.width-26,33);
        static readonly Color Ink=new Color(.026f,.075f,.108f,.73f);
        static readonly Color Pearl=new Color(.94f,.996f,1f);
        static readonly Color SeaFoam=new Color(.79f,.966f,.906f);
        static Rect Shift(Rect r,float x,float y){r.x+=x;r.y+=y;return r;}
        void Write(Rect rect,string message,int size,bool bold=false,float alpha=1f,TextAnchor align=TextAnchor.MiddleCenter)
        {
            var shade=Ink;shade.a*=alpha;
            ink.Text(Shift(rect,0,1.05f),message,size,shade,align);
            ink.Text(Shift(rect,.82f,1.4f),message,size,shade,align);
            var bright=Pearl;bright.a=alpha;
            ink.Text(rect,message,size,bright,align);
            if(bold)ink.Text(Shift(rect,.53f,0),message,size,bright,align);
        }
        void Icon(int index,float x,float y,float size,float a=1f)
        {
            Rect r=At(x,y,size,size);
            var shade=Ink;shade.a*=a;
            ink.Texture(Shift(r,0,1.22f),icons[index],shade);
            var bright=Pearl; bright.a=a;
            ink.Texture(r,icons[index],bright);
        }
        void ArrowPair(Rect r,float pad,bool start=true,bool end=true)
        {
            Icon(HarbourIcons.Previous,r.x+pad,r.center.y,20,start?1:.34f);
            Icon(HarbourIcons.Next,r.xMax-pad,r.center.y,20,end?1:.34f);
        }
        void Line(Rect bounds,Color color)
        {
            ink.Texture(bounds,Texture2D.whiteTexture,color);
        }
        void Draw()
        {
            if (replay.view==0)
            {
                for(int j=0;j<7;j++)
                {
                    var station=replay.stations[j];
                    var info=station.editions[replay.edition];
                    if (menu!=Menu.None && panel.Overlaps(pins[j]))continue;
                    var center=pins[j].center;
                    Write(At(center.x,center.y-7,113,20),station.label+"   "+(info.Missing?"缺测":info.heightText+" m"),13,true);
                    Write(At(center.x,center.y+9,112,15),"观测  "+info.Time,11,false,.94f);
                    if (menu==Menu.None || !panel.Contains(anchors[j]))
                    {
                        Vector2 from=anchors[j];
                        Vector2 to=new Vector2(Mathf.Clamp(from.x,pins[j].x+19,pins[j].xMax-19),
                            Mathf.Clamp(from.y,pins[j].y,pins[j].yMax));
                        ink.Segment(from,to,2.8f,Ink);
                        ink.Segment(from,to,1.14f,Pearl);
                        Icon(HarbourIcons.Dot,from.x,from.y,j==replay.station?8:5);
                    }
                }
            }
            Icon(HarbourIcons.Crest,29,33,25);
            Write(new Rect(49,12,86,42),"潮 尺",22,true,1,TextAnchor.MiddleLeft);
            if(width>705)Write(new Rect(115,14,270,40),"2025.09.24    香港时间   /   离线档案",13,false,.98f,TextAnchor.MiddleLeft);
            else Write(new Rect(114,13,195,40),"09.24  /  档案",12,false,.96f,TextAnchor.MiddleLeft);
            Icon(HarbourIcons.Settings,options.center.x,options.center.y,21);
            ArrowPair(dates,19,replay.edition>0,replay.edition<6);
            Write(At(dates.center.x,dates.center.y-3,94,24),"档案 "+replay.Record.Edition,14,true);
            float start=dates.center.x-25;
            for(int i=0;i<7;i++)
            {
                if(i==replay.edition){Line(At(start+5,dates.center.y+11,10,2.8f),Pearl);start+=10;}
                else {Icon(HarbourIcons.Dot,start+1.5f,dates.center.y+11,3.6f,.61f);start+=3;}
                start+=4;
            }
            ArrowPair(site,22);
            Write(At(site.center.x,site.center.y-8,146,22),replay.Current.label+"   "+replay.Record.Display,15,true);
            Write(At(site.center.x,site.center.y+10,140,19),"观测  "+replay.Record.Time,12,false,.96f);
            for(int k=0;k<5;k++)
            {
                var rc=Cell(k);
                Icon(k,rc.center.x,rc.center.y-9,21);
                Write(At(rc.center.x,rc.center.y+12,cell,21),ChaochiReplay.Lenses[k],12,replay.view==k);
            }
            if(menu==Menu.None)return;
            if(menu==Menu.Settings)
            {
                float l=panel.x+20;
                Write(new Rect(l,panel.y+7,216,27),"显示设置",15,true,1,TextAnchor.MiddleLeft);
                Write(new Rect(l,panel.y+33,216,24),"玻璃不透明度",13,false,.95f,TextAnchor.MiddleLeft);
                Write(new Rect(l,panel.y+33,216,24),Mathf.RoundToInt(replay.opacity*100)+"%",13,true,1,TextAnchor.MiddleRight);
                float f=Mathf.InverseLerp(.05f,.95f,replay.opacity);
                Line(At(slider.center.x,slider.center.y,slider.width,3),new Color(1,1,1,.32f));
                Line(new Rect(slider.x,slider.center.y-1.5f,f*slider.width,3),SeaFoam);
                Icon(HarbourIcons.Dot,slider.x+f*slider.width,slider.center.y,19);
                for(int i=0;i<2;i++)
                {
                    Rect rc=SettingsRow(i);
                    bool on=i==0?replay.reflections:replay.reduceMotion;
                    Write(Shift(rc,7,0),i==0?"水面倒影":"减弱控件动效",13,false,1,TextAnchor.MiddleLeft);
                    Write(Shift(rc,-10,0),on?"开启":"关闭",13,true,on?1:.73f,TextAnchor.MiddleRight);
                }
                Line(new Rect(l,panel.y+155,217,1),new Color(1,1,1,.26f));
                Write(new Rect(l,panel.y+161,224,23),"1–5  机位     ↑↓  测站     ←→  档案",12,false,.98f,TextAnchor.MiddleLeft);
                Write(new Rect(l,panel.y+183,226,32),"H  收起与恢复控件     Esc  关闭",12,false,.98f,TextAnchor.MiddleLeft);
            }
            else
            {
                Write(new Rect(panel.x+20,panel.y+3,232,26),menu==Menu.Sites?"选择测站    ·    观测时间与潮位":"选择档案    ·    "+replay.Current.label+" 观测",12,true,.97f,TextAnchor.MiddleLeft);
                for(int j=0;j<7;j++)
                {
                    var key=menu==Menu.Sites?replay.stations[j]:replay.Current;
                    var rec=key.editions[menu==Menu.Sites?replay.edition:j];
                    var r=Row(j);
                    Write(new Rect(r.x+12,r.y,75,r.height),menu==Menu.Sites?key.label:clockLabels[j],14,true,1,TextAnchor.MiddleLeft);
                    Write(At(r.center.x-8,r.center.y,83,r.height),"观测 "+rec.Time,12,false,.94f);
                    Write(new Rect(r.xMax-80,r.y,68,r.height),rec.Display,14,true,1,TextAnchor.MiddleRight);
                }
            }
        }
        void OnGUI()
        {
            if(!replay || icons==null || Screen.width<=0 || Screen.height<=0) return;
            Layout(Screen.width,Screen.height);
            var e=Event.current;
            if(!e.control && !e.command && !e.alt && (e.type==EventType.KeyDown || (e.isMouse && e.button==0)) &&
               Handle(e.type,e.mousePosition,e.keyCode)){e.Use();return;}

        }
    }
}
