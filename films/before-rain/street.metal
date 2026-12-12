// Rain-lit glass, anodised panels and projected lights, all in linear colour.
constant float3 stAqua=float3(.025f,.732f,1.0f);
constant float3 stLight=float3(.591f,.879f,1.12f);
constant float3 stCrimson=float3(1.02f,.011f,.034f);
constant float3 stHoney=float3(1.f,.397f,.117f);
float stBand(float x,float width,float aa){
    return 1-smoothstep(width-aa,width+aa,abs(x));
}
float3 stTower(float3 p,float3 N,float3 R,float2 plane,float tint,float id){
    float floorH=3.31f+.7f*fract(id);
    if(abs(N.y)>.82f){
        float2 a=fract(p.xz*.23f);
        return float3(.013,.029,.052)*tint*(.38f+.51f*step(.03f,min(a.x,a.y)));
    }
    float2 w=plane/float2(1.676f+.35f*fract(id*.58f),floorH)+float2(id*.65f,0);
    float2 cell=floor(w),coord=fract(w),d=abs(coord-.5f);
    float2 filt=max(.012f,fwidth(w));
    float blur=smoothstep(.16f,.84f,max(filt.x,filt.y));
    float lit=hash21(floor(cell/float2(3,1))+id);
    float slot=hash21(cell+id);
    float room=step(.562f,lit+.36f*(slot-.48f));
    float window=stBand(d.x,.454f,min(.36f,filt.x))*stBand(d.y,.32f,min(.36f,filt.y));
    float frame=stBand(d.x,.043f,filt.x);
    float shelf=stBand(coord.y-.795f,.025f,filt.y)+.3f*stBand(coord.y-.37f,.019f,filt.y);
    float lamp=(.041f+.79f*slot*slot)*(.21f+.34f*coord.y+2.43f*shelf)*(1-.65f*frame);
    lamp=mix(lamp*window,.038f,blur);
    float3 tube=lit>.911f?stHoney:slot>.318f?stLight:stAqua;
    float3 shell=float3(.005,.013,.027)*(.56f+.54f*N.y+.47f*abs(N.z));
    float3 sheen=float3(.011,.026,.039)*smoothstep(-.71f,.9f,R.y)*window;
    float bank=hash21(floor(cell/float2(5,8))+id);
    float beacon=stBand(fract(w.y*.125f)-.792f,.003f,.001f);
    float3 color=mix(tube,stAqua,.78f*step(.71f,bank));
    return tint*(shell+sheen+color*room*lamp)+(bank>.9f?stCrimson:stAqua)*beacon*.297f;
}
float3 stSign(float2 uv,float3 base,float phase,float t){
    // Three overlapping light gates and a pulsed LED perimeter, no typography.
    float2 p=(uv-.5f)*float2(1,3.8f);
    float aa=max(.007f,length(fwidth(p))*.44f);
    float line=stBand(abs(p.x)-.459f,.017f,aa)+stBand(abs(p.y)-1.86f,.017f,aa);
    float ring=length(float2(p.x,fract(p.y+.5f)-.5f));
    float fade=(1-smoothstep(1.36f,1.84f,abs(p.y)));
    float glow=stBand(ring-.341f,.021f,aa)+.51f*stBand(ring-.257f,.033f,aa);
    float tick=.86f+.12f*sin(p.y*6.4f+t*2.29f+phase);
    float type=fract(phase*.877f);
    float radiance=.2f+type*.89f;
    if(type<.34f){
        float2 q=rot(p,.77f);
        float slit=stBand(fract(6.163f*q.x)-.5f,.117f,.058f);
        float bars=stBand(p.x,.31f,aa)*slit*.824f;
        return base*(.02f+.54f*line+fade*bars)*(.4f+.6f*tick)+stLight*stBand(p.x-.353f,.017f,aa)*.7f;
    }
    if(type<.6f){
        float cell=floor(uv.y*33);
        float mark=hash21(float2(cell,phase));
        float bars=stBand(p.x,mark*.38f,aa)*stBand(fract(33*uv.y)-.5f,.173f,.041f);
        float beam=stBand(abs(p.x)-.222f,.013f,aa);
        return (base*.64f+stLight*.095f)*(.05f+1.42f*bars+beam+line*.28f);
    }
    if(type>.876f){
        float ring=length(p);
        return base*(.056f+line*.515f)+stLight*(.76f*stBand(ring-.301f,.018f,aa)+.25f*stBand(p.x,.018f,aa));
    }
    return radiance*base*(.036f+line*.42f+fade*glow*.78f*tick)+stLight*fade*.25f*stBand(ring-.162f,.017f,aa);
}
float3 streetShade(Out v,float3 N,float3 V,int m,float tone,constant Shot &s,texture2d<float> noise){
    float3 p=v.pos,L=v.local;
    float t=s.time.x,id=v.prop.z;
    float2 uv=v.uv;
    float2 plane=abs(N.x)>abs(N.z)?p.zy:p.xy;
    float3 R=reflect(-V,N);
    float rim=powr(saturate(1.f-abs(dot(N,V))),3.2f);
    if(m==ST_BLOCK)return stTower(p,N,R,plane,tone,id);
    if(m==ST_COLD)return stAqua*tone*2.12f;
    if(m==ST_BLOOD)return stCrimson*tone*2.64f;
    if(m==ST_TUBE)return stLight*tone*2.02f;
    if(m==ST_FIRE)return stHoney*tone*1.63f;
    if(m==ST_INDIGO)return float3(.12f,.26f,1.27f)*tone;
    if(m==ST_AVIATION)return stCrimson*(.16f+4.f*powr(saturate(cos(t*5.6f+id)),7.f));
    if(m==ST_PEARL){
        float2 bulb=fract(uv*float2(22,21))-.5f;
        float r=length(bulb);
        return (.74f+.43f*N.y+.65f*g(5*r))*stCrimson+rim*stLight;
    }
    float3 hue=p.x>.0f?stCrimson:stAqua;
    if(m==ST_SHUTTER){
        float rib=powr(saturate(.47f+.53f*cos(p.y*79)),3.f);
        float spec=stBand(fract(1.97f*plane.x)-.6f,.038f,.007f);
        return hue*(.008f+rib*.024f)+stLight*(.006f+spec*.009f);
    }
    if(m==ST_SUITE){
        // A vertical light installation: rose window set into a directional scan.
        float2 q=uv*2-1;
        float2 pt=q*float2(1,3.1f);
        float r=length(pt);
        float angle=atan2(pt.y,pt.x);
        float f=abs(fract(16*uv.y)-.5f);
        float crescent=stBand(r-.518f-.141f*sin(3*angle+t*.254f),.057f,.021f);
        float rails=stBand(abs(q.x)-.81f,.042f,.018f)*stBand(f,.39f,.007f);
        float chips=stBand(abs(q.y)-.671f,.122f,.009f)*stBand(abs(q.x),.508f,.018f);
        float dotty=stBand(fract(uv.x*17)-.5f,.139f,.016f);
        float3 lit= tone>0?stCrimson:stAqua;
        return lit*(.042f+.88f*crescent+.5f*rails+.518f*dotty*chips)+stLight*.39f*stBand(r-.33f,.025f,.011f);
    }
    if(m==ST_BIN){
        float2 q=uv*float2(7,5);
        float2 shift=fract(q)-.5f;
        float chip=stBand(shift.x,.329f,.061f)*stBand(shift.y,.342f,.042f);
        float k=hash21(floor(q)+id);
        float3 glass=k>.59f?stLight:k>.29f?stHoney:hue;
        return glass*(.08f+chip*(.4f+.29f*k+.23f*shift.x));
    }
    if(m==ST_SIGN){
        if(abs(N.z)<.51f)return hue*.085f;
        return stSign(uv,tone>0?stAqua:stCrimson,id,t);
    }
    if(m==ST_SEAL){
        float2 a=2.f*uv-1;
        if(dot(a,a)>.95f)discard_fragment();
        float r=length(a);
        float aa=max(.01f,length(fwidth(a))*.51f);
        float disc=stBand(r-.803f,.031f,aa)+stBand(r-.68f,.01f,aa);
        float motif=0;
        for(int j=0;j<5;j++){
            float2 q=rot(a,(tau*j)/5+.24f*t);
            motif+=stBand(length((q-float2(0,.32f))*float2(1.72,1))-.33f,.027f,aa);
        }
        return hue*(.016f+disc+motif*.83f)+stLight*stBand(r-.576f,.018f,aa)*.37f;
    }
    if(m==ST_ARROW){
        float2 u=uv-.5f;
        float rimMark=stBand(max(abs(u.x),abs(u.y))-.471f,.016f,.008f);
        float arrow=stBand(fract((u.x*tone+abs(u.y)*.55f)*(id==9?3:4))-.5f,.176f,.037f)*(1-smoothstep(.30f,.32f,abs(u.y)));
        return float3(.006,.016,.027)+hue*(.089f+1.44f*arrow)+stLight*(.39f*rimMark+.116f*arrow);
    }
    if(m==ST_KOI||m==ST_TAIL||m==ST_JEWEL){
        float3 primary=id<.5f?float3(1.38f,.062f,.025f):stAqua;
        if(m==ST_JEWEL)return primary*.44f+stLight*.22f;
        float lit=.36f+.35f*rim+.29f*N.y;
        float pattern=noise.sample(rpt,(L.xy*17.3f+L.z*3.88f)*.001953125f).g;
        float spots=smoothstep(.53f,.68f,pattern+.213f*sin(8.4f*L.x+5*L.y));
        float2 fish=uv*float2(19,27);
        fish.y+=.5f*step(.5f,fract(.5f*floor(fish.x)));
        float scale=stBand(length(fract(fish)-.5f)-.425f,.087f,.051f);
        float scan=smoothstep(-.5f,.28f,sin(p.y*126.f-t*3.95f));
        float stripe=fract(p.y*22.7f-t*.18f);
        if(stripe<.17f || (m==ST_TAIL && stripe<.39f))discard_fragment();
        float3 sheen=mix(primary,stLight,spots*.36f);
        float bands=.66f+.31f*scan;
        if(m==ST_TAIL){
            float gill=sin(uv.x*89.f);
            return (.123f+.64f*sq(gill))*(1.31f-uv.y)*bands*primary+.043f*stLight*rim;
        }
        return bands*(sheen*(lit+.11f*scale)+.17f*rim*stLight);
    }
    if(m==ST_AD){
        float line=stBand(abs(uv.y-.5f)-.446f,.019f,.006f);
        float arc=sin(25.f*uv.x+.83f*t+id)*.19f;
        float wave=stBand(uv.y-.5f+arc,.028f,.018f);
        float beat=.5f+.5f*sin(17*uv.x+1.43f*t);
        float symbol=fract(id*.51f);
        float3 theme=mix(hue,stLight,symbol>.75f?.58f:.045f);
        if(symbol<.3f){
            wave=stBand(fract(uv.x*23)-.5f,.117f,.064f);
            wave*=stBand(uv.y-.5f,.326f*beat,.018f);
        }else if(symbol<.72f){
            wave=stBand(abs(uv.y-.5f)-.14f,.041f,.013f)*stBand(fract(uv.x*5.98f)-.5f,.437f,.036f);
            beat=.592f;
        }
        return theme*(line*.68f+.062f+.69f*wave*beat)+stLight*.162f*wave;
    }
    if(m==ST_STORE){
        float2 cell=plane*float2(8.26f,2.48f);
        float products=hash21(floor(cell)+id);
        float mullion=stBand(fract(cell.y)-.061f,.054f,.027f);
        float lit=step(.141f,products);
        float3 lamp=fract(id)>.6f?stHoney:stLight;
        float glow=stBand(fract(plane.x*.657f)-.14f,.019f,.013f);
        float2 gap=fract(cell)-.5f;
        float shape=stBand(gap.x,.365f,.087f)*stBand(gap.y,.36f,.081f);
        float tube=stBand(gap.y-.384f,.046f,.032f);
        return lamp*((.011f+shape*lit*.159f*products)*(1-.73f*mullion)+.25f*glow+tube*.106f)+hue*(.011f+.032f*shape);
    }
    float3 base=float3(.052,.069,.093);
    float gloss=.43f;
    if(m==ST_GLASS){base=float3(.008,.013,.036);gloss=.55f;}
    if(m==ST_ALLOY){base=float3(.173,.21,.26);gloss=.92f;}
    if(m==ST_PORCELAIN){base=float3(.32,.37,.42);gloss=.8f;}
    if(m==ST_TIRE||m==ST_GRAPHITE){base=float3(.017,.021,.033);gloss=.107f;}
    if(m==ST_WET){base=fract(id*.257f)>.71f?float3(.26,.012,.012):float3(.017,.028,.038);gloss=.921f;}
    if(m==ST_CASING){base=float3(.077,.126,.142);gloss=.501f;}
    if(m==ST_TAXI){base=float3(.471,.153,.027);gloss=1.12f;}
    if(m==ST_PANEL||m==ST_FINS||m==ST_CROWN){
        float seam=step(.043f,min(fract(plane.x*.311f),fract(plane.y*.657f)));
        if(m==ST_FINS)seam*=.26f+.74f*smoothstep(-.5f,.6f,cos(plane.y*80));
        base*=.52f+seam*.67f;
        gloss=.288f;
    }
    float2 q=L.xy+L.z*float2(.314f,-.676f);
    float grime=noise.sample(rpt,q*.078125f).g;
    float patina=noise.sample(rpt,q*.371429f).x;
    float3 lightA=normalize(float3(-.91f,.617f,.12f));
    float3 lightB=normalize(float3(.84f,.48f,-.327f));
    float3 ambient=float3(.088,.136,.18)*(.64f+.49f*N.y);
    float3 cool=stAqua*(.38f+.24f*cos(p.z*.76f));
    float3 ruby=stCrimson*(.42f+.263f*sin(p.z*1.43f));
    float3 bounce=cool*saturate(dot(N,lightA))+ruby*saturate(dot(N,lightB));
    float3 diff=base*tone*(ambient+bounce)*(.65f+.35f*grime+.12f*patina);
    float3 edge=mix(stAqua,stCrimson,smoothstep(-.12f,.53f,R.x));
    float l=smoothstep(-.04f,.57f,R.y);
    float strip=g((R.z+.22f)*13.f)+.45f*g((R.z-.74f)*22.f)+.51f*g((R.z-.28f)*5.84f);
    float trim=g((R.y-.196f)*39.43f)+.21f*g((R.y-.632f)*16.f);
    float3 spec=edge*(.17f*strip+.12f*trim)*(.12f+.84f*l)+.014f*stLight*l;
    if(m==ST_WET||m==ST_GLASS||m==ST_TAXI){
        float stripLight=g((R.y-.734f)*34.f)*stBand(R.z,.45f,.21f);
        float w=R.z/max(.108f,abs(R.x));
        float panel=.032f*g((w-.316f)*3.2f)+.232f*g((w+.59f)*14.1f);
        spec+=stLight*.272f*stripLight+edge*panel;
    }
    spec+=rim*(edge*.307f+stLight*.055f);
    spec*=.62f+.45f*grime+.18f*patina;
    return diff+spec*gloss;
}
