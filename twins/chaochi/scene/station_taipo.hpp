#pragma once
#include "station_harbour.hpp"

namespace chaochi::site {

inline void yacht(Builder g, Coat hull, bool raised) {
    constexpr Coat topside{0xe6e3d5,Paint}, dark{0x263e48,Glass};
    auto point=[](float t,int level,float s){
        constexpr float rails[]={.33f,.841f,1.28f,1.338f,1.375f,1.397f};
        constexpr float heights[]={-.813f,-.29f,.09f,.625f,.739f,.83f};
        float fullness=(1.f-.037f*t-.911f*std::pow(t,5.f))*(1.f-.217f*(2*t-1)*(2*t-1));
        return Vec{rails[level]*fullness*s,heights[level]+.168f*t*t,(2*t-1)*(4.342f+heights[level]*.429f)};
    };
    const Coat band[]={tarred,tone(hull,.69f),hull,topside,tone(timber,.967f)};
    for(int i=0;i<14;++i){
        float a=i/14.f,b=(i+1)/14.f;
        for(float s:{1.f,-1.f}){
            for(int j=0;j<5;++j){
                float t=s>0?a:b,u=s>0?b:a;
                g.face(point(t,j,s),point(t,j+1,s),point(u,j+1,s),point(u,j,s),band[j]);
                float end=(s+1)*.5f;
                if(i==0)g.face(point(end,j,-s),point(end,j,s),point(end,j+1,s),
                               point(end,j+1,-s),band[j]);
            }
            Vec p=point(a,5,s), q=point(b,5,s);
            if(i%2==0)g.rod(p,p+Y*.483f,.017f,inox,5);
            g.rod(p+Y*.483f,q+Y*.483f,.009f,inox,4);
        }
        g.face(point(a,5,1),point(a,5,-1),point(b,5,-1),point(b,5,1),topside);
        g.face(point(a,0,-1),point(a,0,1),point(b,0,1),point(b,0,-1),tarred);
    }
    g.box({0,1.062f,.115f},{1.864f,.494f,3.85f},topside,.126f);
    g.box({0,1.304f,.111f},{1.709f,.179f,2.742f},dark,.059f);
    g.box({0,1.442f,.112f},{1.757f,.138f,2.816f},topside,.061f);
    Vec base{0,1.496f,.806f},head=base+Y*10.42f;
    g.rod(base,head,.073f,inox,8,.041f);
    for(float s:{-1.f,1.f}){
        g.rod(point(.55f,5,s),head,.009f,inox,4);
        g.rod(point((s+1)*.5f,5,s),head,.011f,cableBlack,4);
    }
    Vec boom=base+Y*.592f;
    g.rod(boom,boom-Z*3.936f,.064f,paleSteel,8);
    if(!raised){
        g.rod(boom+Y*.185f,boom+Y*.185f-Z*3.767f,.162f,hull);
        return;
    }
    // Ruled panels share their luff and foot but bow out at mid-chord.
    for(float s:{-1.f,1.f}){
        auto sail=[&](float u,float v){
            float height=s<0?9.572f:8.864f;
            float width=(s<0?3.812f:3.408f)*(1-v*.996f);
            Vec p=boom+Z*(s*.071f)+Y*(v*height);
            if(s>0)p=p+Z*(width*(1-u));
            else p=p-Z*(width*u);
            return p+X*(std::sin(turn*.5f*u)*width*.141f);
        };
        for(int i=0;i<10;++i)for(int j=0;j<8;++j){
            Vec a=sail(i/10.f,j/8.f), b=sail((i+1)/10.f,j/8.f);
            Vec c=sail((i+1)/10.f,(j+1)/8.f), d=sail(i/10.f,(j+1)/8.f);
            auto cloth=(j==5||i==0)?tone(hull,1.13f):canvas;
            Vec gap=X*.008f;
            g.face(a+gap,b+gap,c+gap,d+gap,cloth);
            g.face(a-gap,d-gap,c-gap,b-gap,tone(cloth,.958f));
        }
    }
}

// A folded metal rain screen evokes Tai Po Kau's "tip of the iceberg" design.
// Each large face has an inset triangular panel field over a recessed base.
// Thin reveals, a perforation pattern and small facets survive a side view.
inline void iceFace(Builder g, Vec a, Vec b, Vec c, Coat tint, int divisions) {
    Vec n=unit(cross(b-a,c-a));
    g.triangle(a,b,c,tone(tint,.663f));
    auto point=[&](int i,int j){
        return a+(b-a)*(float(i)/divisions)+(c-a)*(float(j)/divisions);
    };
    auto panel=[&](Vec p,Vec q,Vec r,bool cut) {
        Vec mid=(p+q+r)*(1/3.f);
        auto edge=[&](Vec v){return mid+(v-mid)*.966f+n*.014f;};
        p=edge(p);q=edge(q);r=edge(r);
        Vec t=mid+n*(cut?.021f:.013f);
        g.triangle(p,q,t,tint);
        g.triangle(q,r,t,tone(tint,cut?.945f:.992f));
        g.triangle(r,p,t,tone(tint,cut?1.045f:1.015f));
        if(!cut)return;
        for(float f:{.335f,.677f}){
            Vec e=t+(p-t)*f,h=t+(q-t)*f,k=t+(r-t)*f;
            for(auto v:{e,h,k}){
                Vec dot=v+n*.003f;
                g.triangle(dot+(p-mid)*.072f,dot+(q-mid)*.072f,dot+(r-mid)*.072f,
                           tone(tint,.56f));
            }
        }
    };
    for(int j=0;j<divisions;++j)for(int i=0;i<divisions-j;++i){
        Vec p=point(i,j), q=point(i+1,j), r=point(i,j+1);
        panel(p,q,r,(i+j)%3==0);
        if(i+j<divisions-1)panel(q,point(i+1,j+1),r,i%4==2);
    }
}

inline void iceberg(Builder g) {
    constexpr Coat ice{0xdfe5e5,Paint}, cool{0xc5d2d6,Paint};
    // The plan is ordered counterclockwise when viewed from above.
    constexpr std::array<Vec,6> low{{
        {-.791f,.264f,2.385f},{2.169f,.476f,2.016f},{2.444f,.19f,-1.584f},
        {.547f,.303f,-2.494f},{-2.222f,.334f,-1.917f},{-2.494f,.159f,1.086f}}};
    constexpr std::array<Vec,6> belt{{
        {-.373f,2.623f,2.972f},{2.866f,2.223f,2.511f},{2.975f,1.402f,-1.89f},
        {1.026f,2.429f,-3.071f},{-2.591f,1.934f,-2.871f},{-3.291f,2.791f,1.536f}}};
    constexpr std::array<Vec,6> high{{
        {-.641f,4.033f,2.078f},{2.637f,3.482f,1.963f},{1.604f,5.362f,-.979f},
        {-.412f,6.184f,-2.036f},{-2.442f,4.33f,-1.488f},{-2.061f,4.734f,1.216f}}};
    g.box(Y*.286f,{3.838f,.568f,3.749f},blueSteel,.039f);
    for(int i=0;i<6;++i){
        int j=(i+1)%6;
        Vec a=low[i]-Y*low[i].y,b=low[j]-Y*low[j].y;
        g.face(a,b,low[j],low[i],blueSteel);
        g.beam(low[i],low[j],.059f,.054f,paleSteel);
        iceFace(g,low[i],low[j],belt[j],i%2?ice:cool,6);
        iceFace(g,belt[j],belt[i],low[i],i%2?cool:ice,6);
        iceFace(g,belt[i],belt[j],high[i],tone(ice,i%2?.907f:1.f),9);
        iceFace(g,belt[j],high[j],high[i],tone(ice,i%2?1.f:.945f),8);
        iceFace(g,high[i],high[j],{-.001f,5.964f,-.472f},ice,6);
        g.beam(high[i],high[j],.045f,.048f,enamel);
        g.beam(belt[j],high[i],.037f,.041f,ice);
        g.beam(belt[i],belt[j],.033f,.043f,ice);
    }
    // Recessed service vestibule on the landward side. The environmental
    // panels and the access door are separate from the tide-reading surface.
    g.box({.947f,1.423f,2.598f},{1.716f,2.846f,.619f},cool,.02f);
    g.box({.947f,2.895f,2.836f},{1.817f,.136f,.869f},whitewash,.018f);
    serviceDoor(g,{.947f,0,2.912f},paleSteel);
    bulkheadLamp(g,{.949f,2.732f,2.913f});
}

inline void taiPoKau(Builder g, Builder water) {
    Random rng{9881};
    pierSlab(g,{-7.133f,4.35f,4.231f},7.923f,8.382f,.583f,blueSteel);
    iceberg(g.placed({-7.026f,4.35f,3.912f}));
    Vec a{-10.931f,4.35f,.21f},b{-10.931f,4.35f,8.248f};
    handrail(g,a,b,5,paleSteel,SharedPost::Both);
    handrail(g,a,{-3.093f,4.35f,.212f},5,paleSteel);
    handrail(g,b,{-3.093f,4.35f,8.246f},5,paleSteel);
    auto sign=g.placed({-3.162f,4.35f,2.853f},turn*.25f);
    for(float x:{-.452f,.452f}){
        Vec p=X*x;
        sign.rod(p,p+Y*1.987f,.033f,paleSteel,9);
        sign.box(p,{.163f,.022f,.163f},zinc);
    }
    signboard(sign,{0,1.799f,.047f},1.278f);
    walkway(g,{-2.04f,4.35f,16},2.312f,6.21f,paleSteel);
    g.box({0,1.431f,31.687f},{130,5.827f,18.965f},cement);
    for(float s:{-1.f,1.f}){
        Vec start{-2.04f+s*1.153f,4.35f,22.326f};
        handrail(g,start,start+X*(s*60.f),25,blueSteel);
    }
    rockLine(g,rng,{-64,2.891f,21.373f},{-4,3.12f,21.056f},1.427f,68);
    rockLine(g,rng,{4,3.211f,21.126f},{65,2.943f,21.102f},1.443f,71);
    // Campus blocks are massing studies on the landward side.
    for(int i=-2;i<=2;++i){
        float x=i*33.57f, yaw=i%2?.242f:-.105f;
        Vec p{x,-1.349f,rng(54.f,85.f)};
        int floors=int(rng(6,13));
        urbanBlock(g.placed(p,yaw),rng,30.286f,14.54f,floors,whitewash,false,i%2==0);
    }
    for(int i=-9;i<=9;++i){
        Vec p{i*6.652f,4.31f,rng(27.f,34.4f)};
        float h=rng(5.62f,10.15f);
        tree(g,rng,p,h,i%4==0);
        if(i%3==0)slatBench(g.placed({p.x,4.35f,24.06f},turn*.5f),{});
        if(i%4==1)postLight(g,{p.x+2.33f,4.35f,25.372f},3.022f);
    }
    yacht(water.placed({18.729f,0,-54.17f},1.765f),{0x496574,Metal},true);
    yacht(water.placed({-24.536f,0,-18.738f},-.434f),{0x356457,Metal},false);
    yacht(water.placed({72.055f,0,-73.632f},-1.328f),{0x926048,Metal},true);
    yacht(water.placed({-15.017f,0,-95.693f},-1.762f),{0x495e72,Metal},true);
    yacht(water.placed({21.361f,0,2.426f},-.199f),{0x6f5449,Metal},false);
}
} // namespace chaochi::site
