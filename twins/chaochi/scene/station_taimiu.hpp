#pragma once
#include "station_bays.hpp"

namespace chaochi::site {

constexpr Coat vermilion{0xa34231,Paint}, gilded{0xc49851,Metal}, jade{0x46655b,Roof},
    blueTile{0x586062,Roof}, granite{0xb3aa99,Rock};

// The shoreline landmark uses the three-bay massing of a southern Chinese
// temple. Curving rows of tiles turn up at the tips of the eaves. Each hall
// has its own ridge and is modelled on both sides for the return view.
inline void hallRoof(Builder g, float halfWidth, float halfDepth, bool ceremonial) {
    float h=ceremonial?1.982f:1.467f;
    auto tile=[&](float u,float v){
        float kick=std::pow(std::abs(u),6.f);
        float rise=(1-std::abs(v));
        float y=h*(.544f*rise+.456f*rise*rise)+kick*(.19f+.247f*v*v);
        return Vec{halfWidth*u,y,halfDepth*v};
    };
    for(float s:{-1.f,1.f}){
        for(int i=0;i<24;++i){
            float u=i/12.f-1, next=(i+1)/12.f-1;
            Vec a=tile(u,s),b=tile(next,s);
            g.beam(a,b,.177f,.224f,jade);
            g.beam(a-Y*.152f,b-Y*.152f,.123f,.112f,vermilion);
            g.beam(a-Y*.069f+Z*(s*.082f),b-Y*.069f+Z*(s*.082f),.039f,.043f,gilded);
            for(int k=0;k<4;++k){
                float v0=s*(k/4.f),v1=s*((k+1)/4.f);
                Vec p=tile(u,v0),q=tile(u,v1),r=tile(next,v1),t=tile(next,v0);
                Vec lining=Y*.087f;
                Vec nearEdge=s>0?q:t, farEdge=s>0?t:q;
                g.face(p,nearEdge,r,farEdge,blueTile);
                g.face(p-lining,farEdge-lining,r-lining,nearEdge-lining,tone(blueTile,.868f));
                if(ceremonial||i%2==0)
                    g.rod(p+Y*.039f,q+Y*.039f,.062f,jade,5,-1,false);
                if(i==0||i==23){
                    g.beam(i==0?p:t,i==0?q:r,.188f,.317f,whitewash);
                    Vec l=i==0?p:t,h1=i==0?q:r;
                    if((i==0)==(s>0))std::swap(l,h1);
                    g.triangle(l,h1,{l.x,-.12f,0},whitewash);
                }
            }
        }
    }
    for(int i=0;i<12;++i) {
        Vec a=tile(i/6.f-1,0),b=tile((i+1)/6.f-1,0);
        g.beam(a,b,.296f,.338f,jade);
        g.beam(a+Y*.192f,b+Y*.192f,.169f,.075f,gilded);
    }
    if(!ceremonial)return;
    // Glazed ridge ornament, twin scrolling silhouettes and central pearl.
    Vec pearl=Y*(h+.794f);
    g.rod(pearl-Y*.628f,pearl,.096f,jade);
    g.oval(pearl,{.258f,.266f,.228f},gilded,12,6);
    for(float s:{-1.f,1.f}){
        Vec a=tile(s,0)+Y*.059f;
        g.cable(a,a+X*(s*.502f),a+Vec{s*.687f,.313f,0},a+Vec{s*.599f,.983f,0},
                .127f,jade,8);
        Vec b=pearl+Vec{s*.764f,0,0};
        g.cable(b,b+Vec{s*1.131f,1.506f,0},b+Vec{s*2.559f,-1.038f,0},
                b+Vec{s*4.863f,-.511f,0},.115f,jade,18);
        g.oval(b,{.267f,.143f,.147f},tone(jade,1.086f));
        for(int j=0;j<5;++j){
            Vec p=b+Vec{s*(j*.213f+.185f),.117f+.251f*std::sin(j*.642f),0};
            g.rod(p,p+Vec{s*.168f,.238f,0},.056f,gilded,6,.017f);
        }
    }
}

inline void tinHau(Builder g) {
    g.box({0,-.607f,-4.711f},{30.973f,1.262f,22.863f},granite);
    for(int i=0;i<7;++i){
        Vec p{0,-.119f-i*.166f,6.763f+i*.319f};
        g.box(p,{9.416f,.243f,.342f},tone(granite,1.032f));
    }
    for(int hall=0;hall<3;++hall){
        float h=4.594f+hall*.277f, z=-5.674f*hall;
        auto f=g.placed({0,0,z});
        f.box(Y*(h*.5f),{13.802f,h,4.505f},whitewash);
        f.box(Y*.581f,{14.018f,1.183f,4.576f},granite);
        f.box(Y*(h-.311f),{14.243f,.638f,4.873f},vermilion);
        hallRoof(f.placed(Y*h),7.596f,3.118f,hall==0);
        for(float x:{-4.629f,0.f,4.629f}){
            Vec p{x,0,2.266f};
            f.box(p+Y*1.996f,{3.471f,3.971f,.094f},vermilion);
            f.box(p+Y*1.958f+Z*.046f,{3.059f,3.805f,.095f},tone(pile,.563f));
            f.box(p+Y*4.001f+Z*.157f,{2.392f,.621f,.148f},gilded);
            f.box(p+Y*4.001f+Z*.231f,{2.196f,.507f,.059f},tone(vermilion,.561f));
            for(float dx:{-1.455f,-.797f,.797f,1.455f}){
                f.box(p+Y*1.877f+X*dx+Z*.172f,{.156f,3.647f,.169f},vermilion);
                if(hall==0)for(int i=0;i<9;++i){
                    Vec q=p+Vec{dx,.337f+i*.352f,.268f};
                    f.rod(q,q+Z*.049f,.041f,gilded,6);
                }
            }
        }
        for(float x:{-6.781f,-2.301f,2.301f,6.781f}){
            Vec p{x,0,2.803f};
            f.rod(p,p+Y*h,.196f,vermilion,12);
            f.rod(p,p+Y*.493f,.323f,granite,8,.282f);
            f.rod(p+Y*.517f,p+Y*.692f,.219f,gilded);
            f.rod(p+Y*(h-.489f),p+Y*(h-.275f),.239f,gilded);
            for(float s:{-1.f,1.f})f.beam(p+Y*(h-.712f),p+Y*h+X*(s*.761f),.262f,.264f,jade);
        }
    }
    for(float s:{-1.f,1.f}){
        auto wing=g.placed({s*10.863f,0,-3.922f},turn*.25f);
        wing.box(Y*1.847f,{14.029f,3.696f,5.586f},tone(whitewash,.89f));
        hallRoof(wing.placed(Y*3.693f),7.294f,2.927f,false);
        for(int j=0;j<3;++j){
            Vec p{s*(1.608f+j*1.988f),3.137f,3.215f};
            g.rod(p,p+Y*1.184f,.024f,iron,6);
            g.oval(p,{.317f,.436f,.309f},vermilion,12,6);
            for(float y:{-.392f,.392f})g.rod(p+Y*y,p+Y*(y+.084f),.147f,gilded,9);
            g.rod(p-Y*.728f,p-Y*.428f,.077f,gilded,8,.029f);
        }
    }
    Vec incense{0,.116f,5.014f};
    for(float x:{-.566f,.566f})g.rod(incense+X*x,incense+X*x+Y*.817f,.102f,iron);
    g.rod(incense+Y*.548f,incense+Y*1.217f,.564f,iron,14,.946f);
    g.rod(incense+Y*1.109f,incense+Y*1.243f,.981f,tone(gilded,.647f),14);
    g.rod(incense+Y*1.251f,incense+Y*1.296f,.858f,basalt,14);
}

inline void taiMiuWan(Builder g, Builder water) {
    Random rng{7442};
    landing(g,rng,true);
    headland(g,rng,-1,10,true);
    headland(g,rng,1,8,true);
    tinHau(g.placed({16.86f,5.557f,44.107f},turn*.5f));
    // Auxiliary landing and mast, kept low and narrow to leave a clear
    // view along the full length of the pier into the wooded bay.
    pierSlab(g,{-4.322f,4.35f,3.32f},2.259f,5.872f,.289f);
    Vec left{-5.326f,4.35f,.525f};
    handrail(g,left,left+Z*5.571f,4,blueSteel,SharedPost::Both);
    for(float z:{0.f,5.571f})handrail(g,left+Z*z,left+Z*z+X*2.221f,2,blueSteel);
    auto sign=g.placed({-3.454f,4.35f,2.588f},turn*.168f);
    for(float x:{-.532f,.532f}){
        Vec base=X*x;
        sign.rod(base,base+Y*2.112f,.041f,blueSteel,9);
        sign.box(base+Y*.026f,{.183f,.055f,.194f},zinc,.008f);
    }
    signboard(sign,{0,1.792f,.052f},1.361f);
    sign.box({0,2.121f,.037f},{1.59f,.059f,.244f},blueSteel,.012f);
    Vec mast{-4.912f,4.35f,1.659f};
    g.rod(mast,mast+Y*3.698f,.072f,paleSteel,12,.041f);
    g.rod(mast,mast+Y*.132f,.176f,iron);
    for(float y:{.731f,1.445f,2.036f}){
        Vec a=mast+Y*y;
        g.rod(a,a+Y*.061f,.084f,zinc);
        g.box(a+X*.111f,{.173f,.046f,.051f},iron);
    }
    Vec p=mast+Vec{.212f,1.352f,0};
    g.box(p,{.252f,1.426f,.928f},tone(inox,.914f),.022f);
    g.box(p+X*.129f,{.048f,1.387f,.86f},paleSteel,.013f);
    g.box(p+Vec{.157f,.184f,-.268f},{.043f,.191f,.057f},iron,.008f);
    g.cable(p-Y*.712f,p-Y*1.51f,mast+Y*.348f,mast+Y*.892f,.022f,cableBlack,10);
    g.box(mast+Y*3.125f+X*.461f,{1.112f,.136f,.092f},zinc);
    g.rod(mast+Y*3.163f+X*.907f,mast+Y*3.482f+X*.907f,.047f,inox);
    g.oval(mast+Y*3.5f+X*.907f,{.087f,.138f,.087f},enamel);
    solarArray(g,mast+Y*4.047f,.852f);
    sampan(water.placed({-10.618f,0,-19.211f},-.667f),6.212f,{0x426655,Wood},{0x955340,Paint},true);
    sampan(water.placed({12.261f,0,-13.486f},-1.151f),5.934f,{0x825042,Wood},{0x6a8576,Paint},true);
    sampan(water.placed({17.397f,0,-31.226f},1.129f),6.492f,{0x566e73,Wood},{});
}
} // namespace chaochi::site
