#pragma once
#include "station_boats.hpp"
#include "station_coast.hpp"

namespace chaochi::site {

// A stone apron at the landward end of the extended concrete pier. The
// terrain renderer supplies the mountains behind it and the open bay.
inline void landing(Builder g, Random& rng, bool tropical) {
    walkway(g,{-2.04f,4.35f,16},2.312f,18,tropical?blueSteel:inox);
    g.box({0,1.434f,45},{110,5.821f,22},tone(cement,.769f));
    for(float s:{-1.f,1.f}){
        Vec p{-2.04f+s*1.113f,4.35f,34.227f};
        Vec q=p+X*(29*s);
        handrail(g,p,q,14,tropical?blueSteel:paleSteel);
        rockLine(g,rng,p+X*(s*2)-Z*1.6f,q-Z*1.15f,1.626f,36);
        for(int i=0;i<8;++i){
            Vec b{rng(19,51)*s,rng(3.191f,4.18f),rng(31,37)};
            float h=rng(4.783f,8.236f);
            tree(g,rng,b,h,i==3);
            if(tropical)broadLeaves(g,rng,b,h*.246f,21);
        }
        for(int i=0;i<4;++i) {
            Vec a{rng(29,45)*s,1.847f,rng(19,34)};
            Vec size{rng(4.679f,11.085f),rng(2.186f,3.741f),rng(6.851f,10.671f)};
            outcrop(g,rng,a,size,tone(basalt,1.065f));
        }
    }
    for(float x:{-7.73f,4.61f})slatBench(g.placed({x,4.35f,36.619f},turn*.5f),{});
    // Smaller armour stones cover the toe of the seawall when exposed.
    for(float s:{-1.f,1.f}){
        Vec p{-2.04f+s*3.15f,.893f,30.68f};
        rockLine(g,rng,p,p+X*(s*26.02f),1.197f,22,{0x6b6556,Rock});
    }
}

inline void headland(Builder g, Random& rng, float s, int count, bool tropical) {
    for(int i=0;i<count;++i){
        float t=float(i)/count;
        Vec p{s*(36.273f+t*16.951f+rng(-4,4)),1.96f,28.412f-6.189f*i};
        Vec size{rng(7.468f,11.244f),rng(3.674f,6.197f),rng(7.437f,12.457f)};
        outcrop(g,rng,p,size,tropical?Coat{0x78755e,Rock}:basalt);
        Vec a=p-X*(s*size.x*.759f);
        rockLine(g,rng,a-Z*4,a+Z*4,2.923f,13);
        for(int j=0;j<(tropical&&i%3==0?2:1);++j){
            Vec b=p+Vec{rng(-1.387f,2.246f),size.y*.518f,rng(-2.74f,3.118f)};
            float height=rng(4.919f,9.813f);
            tree(g,rng,b,height);
            if(tropical)broadLeaves(g,rng,b-X*(s*4.816f),height*.219f,14);
        }
    }
}

// Shek Pik's three conspicuous batter piles are independent from the
// vertical piles under the long access walkway.
inline void shekPikHut(Builder g) {
    g.box(-Y*.176f,{5.936f,.352f,5.627f},tone(cement,.824f),.029f);
    for(float x:{-2.539f,0.f,2.539f}){
        Vec p{x,-.283f,-2.41f};
        // The inside pile rakes seaward only, clear of the walkway piles.
        Vec foot=p+Vec{std::min(0.f,x)*.578f,-6.145f,-2.682f};
        g.rod(foot,p,.363f,tone(cement,.846f),16);
        g.rod(p+(foot-p)*.111f,p+(foot-p)*.074f,.382f,iron,16);
        g.rod(p+Z*4.812f-Y*6.2f,p+Z*4.812f,.312f,cement,14);
        g.box({x,-.416f,0},{.593f,.416f,5.294f},tone(cement,.711f));
    }
    g.box({0,1.533f,0},{4.089f,3.066f,3.998f},whitewash,.029f);
    g.box({0,.219f,0},{4.151f,.443f,4.069f},tone(cement,.802f));
    g.box({0,2.912f,0},{4.333f,.197f,4.205f},tone(cement,.924f));
    g.box({0,3.124f,0},{4.689f,.264f,4.57f},whitewash,.024f);
    g.box({0,3.298f,0},{4.532f,.103f,4.433f},zinc,.017f);
    for(int i=0;i<4;++i){
        auto f=g.placed({},i*turn*.25f);
        handrail(f,{-2.137f,3.342f,2.137f},{2.137f,3.342f,2.137f},3,zinc,SharedPost::End,.922f);
        if(i==1)continue;
        Vec a{0,2.23f,i%2?2.076f:2.021f};
        windowFrame(f,a,2.189f,.729f,zinc,4);
        for(int j=0;j<6;++j)f.box(a+Y*(j*.121f-.302f)+Z*.161f,
                                  {2.441f,.056f,.223f},tone(inox,.892f));
    }
    auto east=g.placed({2.059f,0,0},turn*.25f);
    serviceDoor(east,{-1.066f,0,.014f},blueSteel);
    bulkheadLamp(east,{-1.065f,2.679f,.013f});
    signboard(east,{1.262f,1.811f,.031f},1.202f);
    g.box({-1.71f,3.674f,.806f},{.738f,.674f,1.072f},tone(inox,.829f));
    g.rod({-1.71f,4.023f,.806f},{-1.71f,4.297f,.806f},.196f,zinc);
    g.rod({-1.71f,4.286f,.806f},{-1.71f,4.397f,.806f},.287f,inox,14,.128f);
    ladder(g,{-1.547f,.104f,2.021f},3.257f,.584f);
    handrail(g,{-2.826f,0,-2.683f},{2.826f,0,-2.683f},4,paleSteel);
    handrail(g,{-2.826f,0,-2.683f},{-2.826f,0,2.683f},4,paleSteel,SharedPost::Both);
    handrail(g,{-2.826f,0,2.683f},{2.826f,0,2.683f},4,paleSteel);
    for(float x:{-2.22f,2.22f}){
        Vec a{x,0,-2.237f};
        g.rod(a,a+Y*3.032f,.067f,paleSteel);
        g.box(a+Y*1.484f,{.156f,.052f,.153f},iron);
        g.cable(a+Y*.208f,a+Y*.081f,a-Z*.267f+Y*.096f,a-Z*.308f+Y*.096f,.064f,zinc,8);
    }
    postLight(g,{2.688f,0,-2.667f},3.114f);
}

inline void shekPik(Builder g, Builder water) {
    Random rng{576};
    shekPikHut(g.placed({-6.161f,4.35f,3.816f}));
    for(int i=0;i<4;++i)
        postLight(g,{i%2?-1.039f:-3.036f,4.35f,8.889f+i*6.992f},3.11f);
    landing(g,rng,false);
    // Block-laid retaining wall with stepped flights and a fenced service
    // terrace. It serves as shoreline context, not a reservoir water surface.
    for(int j=0;j<3;++j){
        float z=37.89f+4.784f*j, base=4.35f+2.319f*j;
        g.box({0,base+1.121f,z+2.493f},{91.42f,2.391f,4.978f},tone(cement,.819f));
        for(int k=0;k<5;++k)for(int i=-36;i<=36;++i){
            Vec p{i*1.173f+(k%2)*.573f,base+.226f+k*.451f,z-.124f};
            g.box(p,{1.158f,.438f,.421f},tone({0x948c76,Rock},rng(.758f,1.191f)));
        }
        g.box({0,base+2.309f,z+.152f},{92.24f,.153f,1.032f},cement);
        Vec step{12.462f,base,z-3.204f};
        for(int k=0;k<14;++k){
            Vec p=step+Vec{0,.083f+.166f*k,.243f*k};
            g.box(p,{2.946f,.166f,.244f},tone(whitewash,.813f));
            if(k)g.box(p-Y*(.083f*k+.083f),{2.912f,.166f*k,.241f},cement);
        }
        for(float s:{-1.f,1.f}){
            Vec p=step+X*(1.381f*s);
            handrail(g,p,p+Vec{0,2.33f,3.308f},3,blueSteel);
            if(j==2){
                Vec a=p+Vec{0,2.33f,3.308f};
                handrail(g,a,a+X*(s>0?27.f:-51.f),18,zinc,SharedPost::Start);
            }
        }
    }
    for(int i=-6;i<=6;++i){
        float h=rng(4.624f,7.182f);
        tree(g,rng,{i*6.468f,11.257f,51.158f},h);
    }
    headland(g,rng,1,11,false);
    headland(g,rng,-1,6,false);
    rockLine(g,rng,{17.4f,2.415f,-13.6f},{21.3f,2.164f,-28.1f},2.271f,17);
    sampan(water.placed({-14.12f,0,-25.881f},.981f),6.408f,{0x486259,Wood},{0x4c6b73,Paint},true);
    sampan(water.placed({9.881f,0,-34.461f},-2.334f),6.855f,{0x426373,Wood},{});
}
} // namespace chaochi::site
