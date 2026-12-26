#pragma once
#include "station_boats.hpp"
#include "station_coast.hpp"

namespace chaochi::site {

// A double-deck harbour launch. Port and starboard share the same swept
// sections. All decks, framing, wheelhouse windows and fenders are modelled.
inline void launch(Builder g, Coat paint) {
    constexpr Coat greenGlass{0x314849,Glass};
    auto hull=[](float t,int level,float side){
        float u=std::abs(t);
        float neck=1-.03f*t*t-.924f*std::pow(u,6.f);
        constexpr float rise[]={-1.28f,-.126f,.369f,1.022f,1.413f,1.563f,1.662f};
        constexpr float beam[]={2.27f,2.85f,3.14f,3.274f,3.38f,3.465f,3.318f};
        return Vec{side*beam[level]*neck,rise[level]+.531f*std::pow(u,4.f),
                   t*(13.819f+rise[level]*.458f)};
    };
    const Coat bands[]{tarred,{0x884d3c,Metal},paint,paint,tarred,whitewash};
    for(int i=0;i<32;++i){
        float t=i/16.f-1, next=(i+1)/16.f-1;
        for(float s:{-1.f,1.f}){
            for(int j=0;j<6;++j){
                auto a=[&](int k){return hull(s>0?t:next,k,s);};
                auto b=[&](int k){return hull(s>0?next:t,k,s);};
                g.face(a(j),a(j+1),b(j+1),b(j),bands[j]);
                if(i==0)g.face(hull(s,j,-s),hull(s,j,s),hull(s,j+1,s),hull(s,j+1,-s),bands[j]);
            }
            Vec p=hull(t,6,s)-X*(s*.124f),q=hull(next,6,s)-X*(s*.124f);
            g.rod(p,p+Y*.946f,.041f,enamel,5);
            for(float y:{.393f,.936f})g.beam(p+Y*y,q+Y*y,.047f,.059f,enamel);
        }
        g.face(hull(t,6,1),hull(t,6,-1),hull(next,6,-1),hull(next,6,1),tone(timber,.85f));
        g.face(hull(t,0,-1),hull(t,0,1),hull(next,0,1),hull(next,0,-1),tarred);
    }
    for(int j=0;j<2;++j){
        float y=1.66f+2.427f*j, width=5.489f-.126f*j,length=19.518f-1.66f*j;
        g.box({0,y+.461f,0},{width,.926f,length},j?enamel:paint,.047f);
        g.box({0,y+1.601f,0},{width-.072f,1.524f,length-.079f},greenGlass);
        g.box({0,y+2.325f,0},{width+.786f,.216f,length+1.326f},enamel,.039f);
        g.box({0,y+2.284f,0},{width+.822f,.078f,length+1.361f},j?paint:tarred);
        for(float s:{-.5f,.5f}){
            for(int i=0;i<15;++i) {
                Vec p{width*s,y+1.573f,length*(i/14.f-.5f)};
                g.box(p,{.124f,1.412f,.154f},enamel);
                if(i==1||i==12){
                    g.box(p-Y*.495f,{.138f,2.107f,1.204f},paint);
                    g.box(p+X*(s*.124f),{.062f,1.151f,.738f},greenGlass);
                }
                if((i==2||i==7||i==12)&&j==0){
                    Vec a=p+Vec{s*.411f,-1.583f,0};
                    g.ring(a,X,.274f,.061f,safety,14,6);
                    g.ring(a+Vec{s*1.238f,-.728f,.144f},X,.367f,.106f,tarred,14,6);
                    g.rod(a+Y*.266f,a+Vec{s*1.228f,-.36f,.141f},.025f,canvas,5);
                }
            }
            for(int k=0;k<6;++k)
                g.box({width*(k/5.f-.5f),y+1.57f,length*s},{.105f,1.374f,.113f},enamel);
            g.box({width*s,y+1.852f,0},{.076f,.072f,length},enamel);
        }
    }
    g.box({0,6.95f,6.793f},{3.926f,1.698f,3.831f},enamel,.127f);
    windowFrame(g,{0,7.028f,8.68f},3.381f,1.089f,inox,4);
    g.box({0,7.915f,6.934f},{4.54f,.249f,4.332f},paint,.043f);
    for(float x:{-1.336f,1.336f}){
        Vec p{x,6.451f,-3.591f};
        g.rod(p,p+Y*1.909f,.525f,paint,12,.463f);
        g.rod(p+Y*1.736f,p+Y*2.188f,.485f,tarred,12);
        g.rod(p+Y*1.854f,p+Y*1.952f,.497f,enamel,12);
    }
    g.rod({0,6.39f,1.164f},{0,10.616f,1.164f},.096f,enamel,8,.063f);
    for(float h:{8.725f,9.818f})g.rod({-1.147f,h,1.164f},{1.147f,h,1.164f},.057f,enamel,7);
    g.rod({0,10.564f,1.164f},{0,10.883f,1.164f},.185f,whitewash);
    g.box({0,11.004f,1.164f},{1.43f,.253f,.27f},whitewash,.04f);
    for(float z:{-6.938f,-.834f})for(float x:{-2.024f,2.024f}){
        Vec p{x,6.994f,z};
        g.box(p-Y*.409f,{1.003f,.132f,2.048f},zinc);
        g.rod(p-Z*.945f,p+Z*.945f,.394f,enamel,9);
        for(float s:{-.64f,.64f})g.rod(p+Z*s,p+Z*(s+.063f),.403f,zinc,9);
    }
}

// Sea-facing front of an urban block. Deep mullions and differing lightness
// across bays keep scale and parallax instead of a tiled facade photograph.
inline void urbanBlock(Builder g, Random& rng, float width, float depth, int storeys,
                       Coat wall, bool office, bool detailed) {
    float floor=office?3.95f:3.133f, h=storeys*floor;
    Coat glass=office?Coat{0x537784,Glass}:Coat{0x4a5c63,Glass};
    g.box({0,h*.5f,0},{width,h,depth},office?glass:wall,.139f);
    for(int j=0;j<4;++j){
        float w=j%2?depth:width,d=j%2?width:depth;
        auto f=g.placed({},turn*j*.25f);
        int cols=int(w/(office?2.23f:3.86f));
        for(int k=0;k<storeys;++k){
            Vec p{0,floor*(k+.491f),d*.5f+.041f};
            if(office){
                f.box(p-Y*(floor*.401f),{w+.184f,.66f,.217f},wall);
                if(k%8==0)f.box(p-Y*(floor*.32f),{w+.447f,.364f,.452f},tone(wall,1.063f));
            }
            if(!detailed&&j<2)continue;
            for(int i=0;i<cols;++i){
                Vec m=p+X*(w*((i+.5f)/cols-.5f));
                float factor=rng(.793f,1.25f);
                if(office&&factor>.949f&&factor<1.147f) continue;
                auto pane=tone(glass,factor);
                f.panel(m,X*((office?.974f:.7f)*w/cols),Y*((office?.793f:.532f)*floor),pane);
                if(!office&&detailed&&j==2&&rng()>.64f){
                    f.box(m+Vec{-.496f,-1.043f,.222f},{1.115f,.531f,.513f},tone(wall,.876f));
                    f.panel(m+Vec{-.552f,-1.047f,.481f},X*.89f,Y*.364f,zinc);
                }
            }
        }
        for(int i=0;i<=cols;++i){
            float x=w*(float(i)/cols-.5f);
            Vec p{x,h*.5f,d*.5f+.065f};
            if(office)f.box(p,{.143f,h,.273f},tone(wall,.805f));
            else if(i%2==0)f.box(p,{.363f,h,.472f},wall);
        }
        f.box({0,h+.474f,d*.5f},{w+.33f,1.024f,.33f},wall);
    }
    g.box({0,h+1.959f,0},{width*.658f,3.923f,depth*.626f},tone(wall,.857f));
    g.box({0,h+4.03f,0},{width*.671f,.313f,depth*.632f},wall);
    if(office) {
        g.box({0,h+5.198f,0},{width*.436f,2.861f,depth*.491f},zinc);
        for(int i=0;i<4;++i)
            g.box({0,h+4.687f+i*.556f,0},{width*.448f,.171f,depth*.497f},iron);
    }
    Vec antenna{width*.287f,h+3.924f,0};
    g.rod(antenna,antenna+Y*rng(5,9),.087f,zinc,5);
}

inline void squarePlanter(Builder g, Vec p, Random& rng) {
    constexpr Coat clay{0x9f573f,Brick};
    g.box(p+Y*.266f,{.799f,.532f,.797f},clay,.023f);
    g.box(p+Y*.516f,{.872f,.152f,.871f},tone(clay,1.14f),.019f);
    g.box(p+Y*.596f,{.773f,.012f,.766f},{0x443e35,Rock});
    g.box(p+Y*.161f,{.826f,.033f,.83f},tone(clay,.839f));
    broadLeaves(g,rng,p+Y*.603f,.735f);
}

// Small white rooftop observatory adjoining the paved promenade.
inline void quarryBay(Builder g, Builder water) {
    Random rng{884};
    g.box({-7.599f,1.542f,9.13f},{8.812f,5.584f,13.74f},tone(cement,.803f));
    for(int i=0;i<9;++i)for(int j=0;j<14;++j) {
        Vec p{-3.684f-i*.979f,4.301f,2.75f+j*.982f};
        g.box(p,{.973f,.098f,.976f},tone({0xb9a692,Brick},rng(.93f,1.085f)),.004f);
    }
    auto room=g.placed({-5.596f,4.35f,4.981f});
    room.box(Y*1.568f,{4.331f,3.136f,4.613f},whitewash,.016f);
    room.box(Y*.164f,{4.376f,.327f,4.665f},tone(cement,.876f),.009f);
    room.box(Y*3.027f,{4.673f,.127f,4.917f},tone(whitewash,.771f));
    room.box(Y*3.193f,{5.317f,.252f,5.476f},whitewash,.023f);
    room.box(Y*3.344f,{5.156f,.067f,5.39f},tone(whitewash,.855f));
    room.box(Y*3.412f,{4.968f,.084f,5.216f},tone(whitewash,.789f));
    auto entry=room.placed({2.167f,0,0},turn*.25f);
    serviceDoor(entry,{0,0,.043f},paleSteel);
    signboard(entry,{1.576f,1.908f,.034f},1.127f);
    bulkheadLamp(entry,{.03f,2.691f,.019f});
    windowFrame(entry,{-1.446f,1.832f,.019f},.972f,.788f,paleSteel,2);
    auto front=room.placed({0,0,-2.308f},turn*.5f);
    windowFrame(front,{-.711f,1.661f,.032f},2.118f,1.306f,paleSteel);
    ladder(front,{1.397f,.09f,.016f},3.352f,.573f);
    for(float x:{-1.95f,1.964f}){
        Vec p{x,0,-2.374f};
        room.rod(p,p+Y*3.082f,.066f,paleSteel);
        for(float y:{.44f,1.816f,2.794f})
            room.rod(p+Y*y,p+Y*(y+.031f),.073f,zinc);
    }
    for(float x:{-1.216f,1.216f}) {
        Vec p{x,3.45f,1.032f};
        room.box(p+Y*.456f,{1.053f,.936f,.672f},tone(whitewash,.942f),.017f);
        room.rod(p+Y*.487f+Z*.324f,p+Y*.487f+Z*.362f,.349f,zinc,18);
        for(int i=0;i<9;++i)
            room.box(p+Vec{0,.207f+.071f*i,.363f},{.802f,.027f,.047f},inox);
    }
    for(float z:{3.573f,6.16f,8.171f,13.762f}) squarePlanter(g,{-10.784f,4.35f,z},rng);
    squarePlanter(g,{-4.12f,4.35f,7.984f},rng);
    // Mooring access and drainage channels face the water.
    ladder(g.placed({-8.584f,0,2.264f},turn*.5f),{},4.35f);
    for(float z:{4.514f,7.361f,10.455f,14.119f}){
        Vec p{-11.994f,4.091f,z};
        g.rod(p,p-X*.124f,.102f,iron,9);
        g.rod(p-X*.113f,p-X*.128f,.088f,tarred,9);
    }
    handrail(g,{-11.885f,4.35f,2.404f},{-3.335f,4.35f,2.404f},5,paleSteel);
    handrail(g,{-11.885f,4.35f,2.404f},{-11.885f,4.35f,16},8,paleSteel,SharedPost::Start);
    // Promenade and raised planting beds continue into the shore mesh.
    g.box({0,1.458f,25.992f},{292,5.772f,19.984f},cement);
    for(float s:{1.f,-1.f}){
        Vec p{s>0?-.866f:-12.06f,4.35f,16.209f};
        handrail(g,p,p+X*(76.f*s),36,paleSteel);
    }
    for(int i=-7;i<=7;++i){
        Vec p{9.64f*i,4.35f,24.375f};
        g.box(p+Y*.256f,{5.583f,.516f,3.487f},tone(cement,.873f));
        g.box(p+Y*.566f,{5.747f,.131f,3.627f},whitewash);
        g.box(p+Y*.646f,{5.479f,.061f,3.223f},bark);
        slatBench(g.placed(p-Z*2.527f,turn*.5f),{});
        if(i%2==0) {
            float h=rng(4.847f,7.419f);
            palm(g,rng,p+Y*.607f,h,12);
        }else{
            float h=rng(5.46f,8.86f);
            tree(g,rng,p+Y*.607f,h,std::abs(i)<=3);
        }
        if(std::abs(i)<5){
            postLight(g,p+Vec{4.44f,0,-6.474f},3.24f);
            for(float x:{-1.824f,1.973f})
                broadLeaves(g,rng,p+Vec{x,.643f,0},1.383f,23);
        }
    }
    for(int i=-4;i<=4;++i){
        bool office=(i==-2||i==1||i==4);
        Vec p{i*34.5f,-1,rng(51.f,69.f)};
        int floors=int(rng(19,39));
        float w=rng(23,31);
        auto m=tone(i%3==0?Coat{0xc4b3a3,Concrete}:whitewash,rng(.75f,1.03f));
        urbanBlock(g.placed(p),rng,w,19.1f,floors,m,office,std::abs(i)<3);
    }
    launch(water.placed({26.35f,0,-68.4f},1.229f),{0x33604f,Metal});
    launch(water.placed({-102,0,-157.4f},-1.803f),{0x375975,Metal});
}
} // namespace chaochi::site
