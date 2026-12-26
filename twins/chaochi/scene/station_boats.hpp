#pragma once
#include "station_mesh.hpp"

namespace chaochi::site {

// Sampans are complete meshes in Station::afloat. Their hulls cross the local
// waterline and their footwells sit clear of it. No inferred tracks or wakes.
inline void sampan(Builder g, float length, Coat hull, Coat awning, bool close=false) {
    float w=length*.143f, h=length*.087f;
    Coat gunwale{0xb28b61,Wood}, trim{0xede5cd,Paint}, liner{0x669294,Wood};
    Coat rail{0xc3bdb0,Metal}, willow{0x805836,Wood}, tar{0x3e3b35,Rubber};
    auto skin=[&](float t,float side,int level){
        float s=t*2-1, f=s*s;
        float breadth=w*(1.03f-.24f*f-.16f*f*f-.569f*std::pow(t,8.f));
        float sheer=h*(1.f+.19f*f+.35f*std::pow(t,6.f));
        // Profiles walk up the outside, across the rim, and down to the deck.
        constexpr float reach[]={.45f,.72f,.81f,.85f,.968f,1.04f,1.05f,.956f,.63f};
        constexpr float rise[]={-.62f,-.26f,.06f,.22f,.84f,.9f,1,1,.39f};
        return Vec{side*breadth*reach[level],sheer*rise[level],
                   s*length*(.45f+.05f*rise[level])};
    };
    const Coat bands[]={tar,tone(hull,.72f),trim,hull,tone(hull,.73f),gunwale,trim,liner};
    int cuts=close?16:9;
    for(int i=0;i<cuts;++i) {
        float t0=float(i)/cuts,t1=float(i+1)/cuts;
        for(int j=0;j<8;++j){
            for(float right:{1.f,-1.f}){
                float a=right>0?t0:t1,b=right>0?t1:t0;
                g.face(skin(a,right,j),skin(a,right,j+1),skin(b,right,j+1),skin(b,right,j),bands[j]);
            }
            if(i==0 && j!=6) for(float end:{0.f,1.f}){
                float side=end==1.f ? 1.f : -1.f;
                g.face(skin(end,-side,j),skin(end,side,j),skin(end,side,j+1),skin(end,-side,j+1),
                       bands[j]);
            }
        }
        for(int j:{0,8}){
            float side=j==0?1.f:-1.f;
            g.face(skin(t0,-side,j),skin(t0,side,j),skin(t1,side,j),skin(t1,-side,j),willow);
        }
    }
    // Slatted thwarts and inboard ribs.
    for(int i=0;i<4;++i){
        float t=.14f+i*.223f;
        Vec p=skin(t,1,5);
        g.box({0,p.y*.80f,p.z},{p.x*1.66f,.063f,.208f},gunwale);
    }
    for(float s:{-1.f,1.f}){
        for(int i=0;i<5;++i){
            float t=.14f+i*.176f;
            Vec lo=skin(t,s,8),hi=skin(t,s,7);
            g.beam(lo,hi,.043f,.042f,willow);
        }
        if(close) {
            for(float t:{.22f,.655f}){
                Vec p=skin(t,s,6);
                g.ring(p+Vec{s*.024f,-.23f,0},X,.117f,.037f,tar,12,5);
                g.rod(p,p+Vec{s*.023f,-.12f,0},.011f,trim,5);
            }
        }
    }
    // Slender hoops supporting a bowed canvas sunshade, open on all sides.
    if(awning.color) {
        auto hoop=[&](float u,float v){
            return Vec{w*.831f*u,h+1.036f+.196f*(1-u*u)-.052f*std::sin(v*turn*.5f),
                       length*(v*.389f-.369f)};
        };
        for(int j=0;j<=2;++j){
            float v=j*.5f;
            for(float i:{-1.f,1.f}){
                Vec edge=hoop(i,v);
                g.rod({edge.x,h*.72f,edge.z},edge,.021f,rail,6);
            }
            for(int i=0;i<6;++i){
                float u=i/3.f-1;
                Vec a=hoop(u,v),b=hoop(u+1/3.f,v);
                if(close)g.rod(a-Y*.022f,b-Y*.022f,.016f,rail,5);
                if(j<2){
                    Vec c=hoop(u+1/3.f,v+.5f),d=hoop(u,v+.5f);
                    // Separate the lining from the outer canvas. Coplanar
                    // back faces shimmer when both sides are rasterised.
                    Vec hem=Y*.019f;
                    g.face(b,a,d,c,awning);
                    g.face(a-hem,b-hem,c-hem,d-hem,tone(awning,.68f));
                    if(j==0)g.face(a,b,b-hem,a-hem,awning);
                    else g.face(c,d,d-hem,c-hem,awning);
                }
            }
        }
        for(float s:{-1.f,1.f})
            g.box(hoop(s,.5f)-Y*.047f,{.042f,.126f,length*.391f},tone(awning,.85f));
    }
    g.box({0,h*.77f,-length*.219f},{w*.916f,h*.68f,length*.171f},tone(hull,.87f));
    g.box({0,h*1.156f,-length*.219f},{w*.954f,.06f,length*.187f},trim);
    g.rod({0,h*.48f,-length*.428f},{0,h+.31f,-length*.428f},.044f,tar,7);
    if(close){
        // A coil of rope, oil can and outboard tiller.
        Vec p{w*.18f,h*.88f,length*.289f};
        g.tube([&](float t){
            return p+Vec{.138f*std::cos(turn*3*t),t*.095f,.115f*std::sin(turn*3*t)};
        },.019f,trim,40,5);
        g.box({-.21f,h*.4f+.147f,.119f},{.218f,.283f,.144f},{0xc49647,Paint},.021f);
        g.rod({-.27f,h*.4f+.287f,.119f},{-.27f,h*.4f+.326f,.119f},.03f,tar);
        g.rod({0,h+.27f,-length*.428f},{.43f,h+.34f,-length*.34f},.023f,rail);
        for(float s:{-1.f,1.f}){
            Vec p0=skin(.57f,s,6),p1=skin(.86f,s,6);
            g.rod(p0,p0+Y*.41f,.021f,rail,6);
            g.rod(p1,p1+Y*.338f,.019f,rail,6);
            g.rod(p0+Y*.407f,p1+Y*.334f,.018f,rail,6);
            if(!awning.color){
                Vec pole=skin(.22f,s,6);
                g.rod(pole,pole+Vec{s*.067f,.978f,-.179f},.022f,willow,6);
            }
        }
        Vec pot{.215f,h*.411f,length*.214f};
        g.rod(pot,pot+Y*.367f,.135f,{0xd39035,Paint},10,.193f);
        g.rod(pot+Y*.337f,pot+Y*.373f,.201f,gunwale,10);
        g.rod(pot+Y*.374f,pot+Y*.378f,.178f,tar,10);
        if(awning.color) {
            Vec p2{w*.571f,h*.824f,-length*.39f};
            g.rod(p2,p2+Y*1.753f,.017f,rail,6);
            g.rod(p2+Y*1.221f,p2+Y*1.384f,.037f,trim,6);
        }
    }
}

inline void fishingFleet(Builder water) {
    constexpr Coat sea{0x366fa0,Paint}, malachite{0x387272,Wood}, tan{0xa86545,Wood},
        green{0x38665d,Paint}, blue{0x4b6b79,Paint}, bare{};
    sampan(water.placed({-4.862f,0,-12.726f},1.371f),6.472f,sea,green,true);
    sampan(water.placed({12.85f,0,-14.8f},-1.918f),5.85f,sea,bare,true);
    sampan(water.placed({-10.05f,0,5.93f},-2.725f),6.1f,sea,green,true);
    sampan(water.placed({4.84f,0,6.45f},-2.357f),5.72f,tan,blue,true);
    sampan(water.placed({17.95f,0,2.6f},-.27f),6.85f,malachite,blue);
    sampan(water.placed({17.54f,0,-23.26f},-2.775f),6.f,sea,green);
    sampan(water.placed({-18.28f,0,-11.85f},.15f),5.7f,tan,bare);
    sampan(water.placed({-16.36f,0,-24.26f},1.872f),6.92f,sea,bare);
    sampan(water.placed({-12.42f,0,-35.56f},1.782f),6.85f,malachite,green);
    sampan(water.placed({18.16f,0,-45.26f},-.7f),7.f,tan,bare);
    sampan(water.placed({11.34f,0,-59.85f},.86f),5.63f,sea,blue);
}
} // namespace chaochi::site
