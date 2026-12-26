#pragma once
#include "station_coast.hpp"

namespace chaochi::site {

// Resting egret. The long tarsus, bent neck, folded wings and bill are
// separate solids, so the silhouette holds from both banks.
inline void egret(Builder g, float turnHead) {
    constexpr Coat feathers{0xf1ede1,Paint}, leg{0x464941,Rock}, bill{0xc79a47,Paint};
    for(float s:{-1.f,1.f}){
        Vec foot{.036f*s,.006f,-.032f*s};
        Vec knee=foot+Vec{0,.144f,-.041f}, hip{.038f*s,.322f,0};
        g.rod(foot,knee,.006f,leg,6,.008f);
        g.rod(knee,hip,.008f,leg,6,.012f);
        for(float f:{-.032f,0.f,.032f})g.rod(foot,foot+Vec{f,0,.074f},.005f,bill,5,.003f);
        Vec wing{.041f*s,.372f,-.061f};
        g.oval(wing,{.043f,.079f,.186f},tone(feathers,.907f),10,5);
    }
    g.oval({0,.364f,0},{.081f,.095f,.197f},feathers,12,6);
    g.rod({0,.377f,-.154f},{0,.414f,-.302f},.042f,feathers,8,.017f);
    g.cable({0,.368f,.123f},{0,.473f,.203f},{0,.507f,.052f},
            {0,.642f,.107f},.028f,feathers,11,8);
    auto head=g.placed({0,.639f,.104f},turnHead);
    head.oval({0,0,.029f},{.041f,.042f,.065f},feathers,10,6);
    for(float x:{-.039f,.039f}){
        head.rod({x*.75f,.005f,.049f},{x,.005f,.049f},.009f,bill,7);
        head.rod({x,.005f,.049f},{x*1.08f,.005f,.049f},.0056f,tarred,7);
    }
    head.rod({0,0,.078f},{0,-.023f,.212f},.015f,bill,9,.0017f);
}

// A small tidal stand. Stilt roots extend below datum to keep every tree
// seated at low water. Neither root height nor mud elevation encodes a tide.
inline void rootStand(Builder g, Random& rng, Vec p, float size, int detail) {
    const float seed=rng(0,turn);
    Vec foot=p+Y*(size*.221f);
    int arms=detail==2?10:detail==1?5:3;
    Coat trunk=tone(bark,rng(.705f,.964f));
    g.rod(p-Y*(size*.33f),foot,size*.051f,trunk,7,size*.038f,false);
    for(int i=0;i<arms;++i){
        Vec d=spoke(seed+i*2.39996f);
        Vec a=foot-Y*(size*rng(.026f,.184f));
        float reach=rng(.194f,.483f), drop=rng(.043f,.211f);
        Vec b=p+(d*reach-Y*drop)*size;
        Vec c=(a+b)*.5f+Y*(size*.073f);
        Vec end=b+d*(size*.144f);
        end.y=-.93f;
        g.rod(a,c,.036f*size,trunk,5,.024f*size,false);
        g.rod(c,b,.024f*size,trunk,5,.018f*size,false);
        g.rod(b,end,.018f*size,tone(trunk,.783f),5,.012f*size,false);
        if(detail==2){
            Vec t=c+cross(d,Y)*rng(-.47f,.47f);
            g.rod(c,t-Y*.595f,.014f*size,trunk,5,.009f*size,false);
            g.rod(t-Y*.595f,{t.x,-.82f,t.z},.009f*size,trunk,5,.007f*size,false);
        }
    }
    int branches=detail==2?7:4;
    Coat leaves=tone(mangrove,rng(.727f,1.093f));
    for(int i=0;i<branches;++i){
        Vec d=spoke(seed-i*2.39996f);
        float reach=rng(.128f,.381f), rise=rng(.326f,.51f);
        Vec a=foot+(d*reach+Y*rise)*size;
        g.rod(foot,a,size*.021f,trunk,5,size*.007f,false);
        float r=size*rng(.192f,.368f);
        auto shade=tone(leaves,rng(.785f,1.237f));
        crown(g,rng,a,{r,r*.624f,r},shade,6);
        if(detail) spray(g,rng,a,r*.884f,shade,detail==2?11:4);
        if(detail!=2)for(int k=0;k<3;++k){
            Vec b=a+(spoke(k*2.4f+seed)*.691f+Y*rng(-.141f,.391f))*r;
            auto tint=tone(shade,rng(.838f,1.164f));
            crown(g,rng,b,Vec{.562f,.434f,.579f}*r,tint,5);
        }
        if(detail==2){
            for(float s:{-1.f,1.f}){
                Vec tip=a+(cross(d,Y)*s+d)*(.516f*r);
                crown(g,rng,tip,Vec{.502f,.473f,.517f}*r,shade,5);
                spray(g,rng,tip,r*.55f,shade,4);
            }
        }
    }
}

inline void elevatedTower(Builder g) {
    pierSlab(g,{},5.608f,5.876f,1.687f,whitewash);
    Vec a{-2.679f,0,-2.797f},b{-2.679f,0,2.797f};
    handrail(g,a,b,4,paleSteel,SharedPost::Both);
    handrail(g,a,a+X*5.348f,4,paleSteel);
    handrail(g,b,b+X*5.348f,4,paleSteel);
    // The smaller lower storey opens into a flared apron supporting an
    // enclosed upper instrument room. Dark shadow lines separate the slabs.
    g.box(Y*1.223f,{3.176f,2.448f,3.299f},whitewash,.016f);
    g.box(Y*.204f,{3.227f,.411f,3.35f},tone(cement,.722f),.013f);
    g.box(Y*2.264f,{3.328f,.198f,3.468f},blueSteel);
    g.box(Y*3.989f,{4.16f,2.312f,4.16f},whitewash,.021f);
    g.box(Y*2.845f,{4.453f,.188f,4.453f},tone(whitewash,.882f),.011f);
    g.box(Y*5.088f,{4.362f,.174f,4.362f},tone(whitewash,.726f));
    g.box(Y*5.236f,{4.591f,.181f,4.591f},whitewash,.019f);
    g.box(Y*5.341f,{4.473f,.059f,4.473f},zinc);
    g.box(Y*5.395f,{4.351f,.064f,4.351f},whitewash);
    for(int i=0;i<4;++i) {
        auto f=g.placed({},turn*i*.25f);
        f.face({-1.654f,2.308f,1.654f},{1.654f,2.308f,1.654f},
               {2.181f,2.814f,2.181f},{-2.181f,2.814f,2.181f},whitewash);
        for(float x:{-1.552f,1.548f}){
            f.box({x,1.13f,1.659f},{.118f,2.261f,.106f},tone(whitewash,.95f));
            f.box({x,3.991f,2.084f},{.106f,2.176f,.059f},tone(whitewash,.935f));
        }
        if(i!=3){
            windowFrame(f,{0,4.385f,2.081f},2.379f,.652f,paleSteel,4);
            for(float y:{4.16f,4.354f,4.548f})f.box({0,y,2.219f},{2.548f,.039f,.133f},zinc);
        }
        if(i==1)serviceDoor(f,{-1.015f,0,1.688f},paleSteel);
        if(i==2){
            f.box({0,1.29f,1.683f},{1.211f,.733f,.063f},blueSteel,.026f);
            for(int j=0;j<7;++j)f.box({0,.976f+j*.101f,1.743f},{1.07f,.046f,.083f},inox);
        }
    }
    ladder(g,{.828f,0,1.655f},5.415f,.889f);
    auto side=g.placed({2.61f,0,-1.103f},turn*.25f);
    for(float x:{-.46f,.46f})side.rod(X*x,X*x+Y*1.953f,.029f,paleSteel);
    signboard(side,{0,1.753f,.041f},1.246f);
    postLight(g,{-1.785f,5.428f,1.601f},2.834f,true);
    g.rod({1.315f,5.359f,-1.498f},{1.315f,7.238f,-1.498f},.036f,zinc);
    g.rod({1.315f,7.238f,-1.498f},{1.315f,7.483f,-1.498f},.067f,inox);
    solarArray(g.placed({-.285f,6.015f,.158f},-.346f),{},1.255f);
    g.rod({-.285f,5.378f,.158f},{-.285f,5.713f,.158f},.109f,zinc);
}

inline void tsimBeiTsui(Builder g) {
    Random rng{7049};
    elevatedTower(g.placed({-5.992f,4.35f,4.032f}));
    postLight(g,{-3.479f,4.35f,1.564f},3.466f,true);
    plankSupport(g,{-2.042f,4.35f,20.044f},2.312f,8.088f);
    for(float x:{-3.038f,-1.045f})handrail(g,{x,4.35f,16},{x,4.35f,24},4,pile);
    // Mud banks flank the observation landing. The open throat of Deep Bay
    // is left free for the distant coast rendered by the landscape layer.
    for(float s:{1.f,-1.f}) {
        Vec bend{s*23,1.739f,7.019f};
        outcrop(g,rng,bend,{18,2.545f,14},{0x756c57,Rock});
        for(int i=0;i<27;++i){
            float x=s*rng(12,49), z=rng(-10,21);
            if(x<0&&x>-18&&z<-2)z+=18;
            Vec p{x,rng(2.179f,3.918f),z};
            float size=rng(3.117f,5.823f);
            rootStand(g,rng,p,size,i%5?0:1);
        }
        for(int i=0;i<8;++i) {
            Vec p{s*rng(6,13),rng(3.018f,3.759f),rng(3.16f,17.294f)};
            if(s<0)p.x-=4.723f;
            float size=rng(2.337f,4.481f);
            rootStand(g,rng,p,size,i%2?2:1);
        }
        for(int i=0;i<9;++i) {
            Vec p{s*rng(1.1f,14.858f),rng(2.193f,3.774f),rng(17,34)};
            if(s<0)p.x-=4.799f;
            float size=rng(3.006f,5.307f);
            rootStand(g,rng,p,size,1);
        }
        for(int i=0;i<32;++i) {
            Vec p{s*rng(10.51f,18),rng(.717f,1.79f),rng(-2.1f,18)};
            if(s<0)p.x-=3.047f;
            Vec size{rng(1.461f,4.619f),rng(1.178f,2.238f),rng(1.832f,4.551f)};
            outcrop(g,rng,p,size,{0x73694f,Rock},true);
        }
    }
    for(int i=0;i<10;++i) {
        Vec p{rng(11.834f,18.913f),rng(2.831f,3.43f),-13.745f-i*1.515f};
        float size=rng(2.281f,4.136f);
        rootStand(g,rng,p,size,i%3?1:0);
        outcrop(g,rng,p-Y*1.748f,{3.452f,2.073f,2.927f},{0x695f4a,Rock});
    }
    // Timbers and perched egrets are static landmarks. No wildlife is
    // presented as an observation, count or real-time movement.
    constexpr Vec posts[]={{3.74f,4.417f,-5.275f},{5.822f,4.115f,-8.824f},
                           {8.838f,4.021f,-9.656f},{-8.937f,4.491f,-4.972f}};
    for(int i=0;i<4;++i){
        Vec p=posts[i];
        g.rod({p.x+.129f,-1.227f,p.z},p,.163f,tone(pile,.838f),10,.135f);
        g.rod(p-Y*.103f,p-Y*.046f,.146f,oxide);
        if(i!=1)egret(g.placed(p,i*1.687f-1.052f),i?.451f:-.524f);
    }
}
} // namespace chaochi::site
