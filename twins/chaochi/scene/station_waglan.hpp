#pragma once
#include "station_coast.hpp"

namespace chaochi::site {

// Sixteen-metre red and white cast-iron tower on the ridge. Its static
// lantern is an architectural landmark, not a functioning navigation light.
inline void lighthouse(Builder g) {
    constexpr Coat red{0xb34530,Paint}, white{0xeeeadd,Paint};
    g.rod(-Y*.21f,Y*.584f,2.638f,cement,24,2.546f);
    g.rod(Y*.45f,Y*1.013f,2.488f,white,28,2.352f);
    for(int i=0;i<12;++i){
        Vec p=Y*(.961f+i*.916f);
        float r=2.267f-.063f*i;
        Coat c=i<6?white:red;
        g.rod(p,p+Y*.916f,r,c,32,r-.063f,false);
        g.rod(p,p+Y*.063f,r+.023f,tone(c,.921f),32,r+.022f,false);
    }
    for(int j=0;j<4;++j){
        auto f=g.placed({},turn*j*.25f);
        float y=3.277f+1.874f*j;
        Vec p{0,y,2.385f-y*.07f};
        f.box(p,{.479f,1.033f,.232f},j>1?red:white,.058f);
        f.box(p+Z*.117f,{.304f,.784f,.046f},{0x344951,Glass});
        f.box(p+Z*.133f,{.365f,.047f,.047f},white);
    }
    g.rod(Y*11.516f,Y*12.183f,1.546f,tone(red,.921f),32,2.063f);
    g.rod(Y*12.179f,Y*12.448f,2.228f,white,32);
    g.rod(Y*12.448f,Y*12.516f,2.239f,iron,32);
    g.rod(Y*12.517f,Y*13.136f,1.263f,red,24,1.181f);
    g.rod(Y*13.13f,Y*14.47f,1.109f,{0x6b888a,Glass},24);
    for(int i=0;i<18;++i){
        Vec d=spoke(turn*i/18.f);
        g.rod(d*2.131f+Y*12.452f,d*2.131f+Y*13.502f,.032f,white,6);
        if(i%2==0){
            g.rod(d*1.12f+Y*13.115f,d*1.12f+Y*14.492f,.055f,white,6);
            g.beam(d*1.514f+Y*11.216f,d*2.063f+Y*12.191f,.123f,.139f,red);
        }
    }
    for(float y:{12.887f,13.477f})g.ring(Y*y,Y,2.131f,.033f,white,36,6);
    g.rod(Y*14.416f,Y*14.533f,1.388f,red,24);
    g.oval(Y*14.548f,{1.223f,.843f,1.223f},tone(red,.858f),24,12);
    g.rod(Y*15.371f,Y*15.664f,.135f,white);
    g.rod(Y*15.662f,Y*16.f,.097f,iron,8,.043f);
    auto f=g.placed({0,0,2.369f});
    serviceDoor(f,{0,.54f,0},blueSteel);
    for(int i=0;i<4;++i)f.box({0,.064f+.133f*i,1.055f-.281f*i},{1.794f,.135f,.312f},cement);
}

inline void weatherMast(Builder g, int segments) {
    for(int i=0;i<segments;++i){
        float w=.637f-i*.026f;
        for(int j=0;j<3;++j){
            Vec a=spoke(turn*j/3.f), b=spoke(turn*(j+1)/3.f);
            Vec p=Y*(i*1.712f)+a*w,q=Y*((i+1)*1.712f)+a*(w-.026f);
            Vec t=Y*(i*1.712f)+b*w;
            Coat m=i/3%2?enamel:Coat{0xb45c4c,Paint};
            g.rod(p,q,.054f,m,6,-1,false);
            g.rod(p,t,.034f,m,5);
            g.rod(t,q,.036f,m,5);
        }
    }
    Vec top=Y*(segments*1.712f);
    g.rod(top-Y*.181f,top+Y*.038f,.512f,iron,8);
    g.rod(top,top+Y*1.696f,.046f,zinc,7);
    g.rod(top-X*1.686f,top+X*1.692f,.048f,inox,6);
    for(float side:{-1.48f,1.48f}) {
        Vec p=top+X*side;
        g.rod(p,p+Y*.682f,.047f,enamel);
        g.rod(p+Y*.681f,p+Y*1.003f,.069f,enamel,7,.047f);
    }
}

inline void keeperHouse(Builder g) {
    g.box(Y*1.589f,{7.986f,3.19f,4.927f},whitewash,.03f);
    g.box(Y*.211f,{8.112f,.446f,5.11f},cement);
    g.box(Y*3.062f,{8.234f,.273f,5.262f},tone(whitewash,.795f));
    g.box(Y*3.325f,{8.358f,.268f,5.346f},whitewash);
    g.box(Y*3.495f,{8.177f,.097f,5.296f},zinc);
    g.box(Y*3.529f+X*2.413f,{1.878f,.246f,2.068f},iron);
    for(int i=0;i<4;++i){
        auto f=g.placed({},turn*i*.25f);
        if(!i)serviceDoor(f,{0,0,2.484f},blueSteel);
        for(float x:{-1.f,1.f}){
            Vec p{(i%2?1.079f:2.428f)*x,1.674f,i%2?4.009f:2.469f};
            windowFrame(f,p,1.272f,1.336f,blueSteel,2);
            for(int j=0;j<6;++j)f.box(p+Vec{j*.241f-.61f,0,.107f},{.031f,1.434f,.037f},zinc);
        }
    }
}

// Switchbacks are constructed from real treads with two stringers. The
// lateral handrails follow the pitch and terminate on level landings.
inline void cliffSteps(Builder g, int n, float rise, float run) {
    float step=rise/n, depth=run/n;
    for(int i=0;i<n;++i){
        Vec p{0,(i+.483f)*step,(i+.5f)*depth};
        g.box(p,{1.882f,step*1.033f,depth},cement,.009f);
        g.box(p+Vec{0,step*.49f,-depth*.408f},{1.762f,.012f,.046f},tone(whitewash,.86f));
    }
    for(float x:{-.843f,.843f}){
        Vec a=X*x,b=a+Y*rise+Z*run;
        g.beam(a-Y*.114f,b-Y*.114f,.184f,.274f,tone(cement,.771f));
        handrail(g,a,b,n/5,paleSteel);
    }
    for(int i=3;i<n;i+=6) {
        Vec p=Y*(step*i-.154f)+Z*(depth*i);
        Vec foot=p-Y*(p.y+g.origin.y+1.185f);
        g.box(p,{1.831f,.277f,.329f},tone(cement,.894f));
        for(float x:{-.598f,.598f}){
            Vec u=X*x;
            g.rod(foot+u,p+u,.167f,tone(cement,.779f),7);
            g.beam(p+u-Y*1.451f,p+u-Z*.972f-Y*(.972f*rise/run),.142f,.143f,cement);
        }
    }
}

// Retaining walls sit on the bedrock and step through the different levels.
// Joints, weep holes and coping stones give the terraces a readable scale.
inline void terrace(Builder g, Vec p, float w, float d, int courses, bool stairs=false) {
    Random rng{std::uint32_t(w*71)};
    g.box(p-Y*((p.y+1)*.5f),{w,p.y+1,d},tone(basalt,.815f));
    g.box(p-Y*.17f,{w+.317f,.34f,d+.294f},tone(cement,.941f));
    for(int j=0;j<4;++j){
        auto f=g.placed(p,turn*j*.25f);
        float width=j%2?d:w,depth=j%2?w:d;
        int blocks=int(std::ceil(width/1.41f));
        float bw=width/blocks;
        for(int row=0;row<courses;++row) {
            for(int i=0;i<blocks+row%2;++i) {
                float x0=std::max(0.f,(i-.5f*(row%2))*bw);
                float x1=std::min(width,(i+1-.5f*(row%2))*bw);
                Vec q{(x0+x1-width)*.5f,-.671f-.666f*row,depth*.5f};
                float z=rng(.106f,.177f);
                auto stone=tone({0x8a8072,Rock},rng(.781f,1.087f));
                f.box(q,{x1-x0-.027f,.639f,z},stone);
                if(row%5==2&&i%3==1){
                    f.rod(q+Z*.063f,q+Z*.139f,.085f,iron,7);
                    f.rod(q+Z*.139f,q+Z*.146f,.068f,cableBlack,7);
                }
            }
        }
        if(!stairs||j!=2) {
            Vec a{.143f-width*.5f,0,depth*.5f-.143f};
            auto joint=stairs&&j==1?SharedPost::None:SharedPost::End;
            handrail(f,a,a+X*(width-.286f),blocks/2+1,paleSteel,joint,.941f);
        }
    }
    if(stairs){
        Vec a=p+Vec{.143f-w*.5f,0,.143f-d*.5f};
        handrail(g,a,a+X*8.921f,5,paleSteel,SharedPost::Start,.941f);
        handrail(g,a+X*10.859f,a+X*(w-.286f),1,paleSteel,SharedPost::End,.941f);
    }
}

inline void waglanRidge(Builder g, Random& rng) {
    // Successive shelves join the L-shaped walkway at the leeward landing.
    g.box({-6.853f,4.189f,17.021f},{11.933f,.322f,2.046f},cement);
    for(float x:{-3.036f,-7.423f,-11.746f}){
        for(float z:{16.291f,17.765f}){
            Vec p{x,4.147f,z};
            g.rod(p-Y*5.664f,p,.222f,tone(cement,.823f),10);
        }
    }
    handrail(g,{-12.679f,4.35f,16.119f},{-3.087f,4.35f,16.119f},6,paleSteel);
    handrail(g,{-10.879f,4.35f,17.923f},{-.977f,4.35f,17.923f},6,paleSteel);
    handrail(g,{-12.679f,4.35f,16.119f},{-12.679f,4.35f,17.921f},1,paleSteel,SharedPost::Start);
    handrail(g,{-.977f,4.35f,15.918f},{-.977f,4.35f,17.923f},1,paleSteel,SharedPost::End);
    cliffSteps(g.placed({-11.758f,4.35f,18.044f}),20,3.481f,5.944f);
    g.box({-11.761f,6.095f,25.003f},{2.054f,3.472f,2.048f},cement);
    cliffSteps(g.placed({-12.787f,7.831f,25.004f},-turn*.25f),31,5.411f,8.944f);
    g.box({-22.744f,8.103f,25.005f},{2.031f,10.278f,2.048f},cement);
    cliffSteps(g.placed({-22.743f,13.242f,26.027f}),25,4.376f,7.255f);
    terrace(g,{-26.722f,17.618f,38.027f},12.056f,9.504f,14,true);
    lighthouse(g.placed({-27.438f,17.618f,37.366f},turn*.5f));
    terrace(g,{-16.052f,14.129f,39.227f},9.822f,7.836f,11);
    keeperHouse(g.placed({-16.047f,14.129f,39.086f},turn*.5f));
    terrace(g,{-35.176f,14.31f,31.724f},9.31f,7.093f,11);
    keeperHouse(g.placed({-35.515f,14.31f,31.791f},turn*.5f));
    weatherMast(g.placed({-38.673f,17.849f,32.338f}),8);
    weatherMast(g.placed({-12.98f,17.642f,39.027f}),5);
    // Granite ribs and fissured ledges reveal layers at low water.
    constexpr Vec shelf[]={{-26.819f,5.563f,38.521f},{-34.614f,4.789f,31.414f},
                           {-15.897f,4.827f,39.142f},{-18.724f,3.247f,28.369f}};
    constexpr Vec extent[]={{13.411f,11.291f,13.687f},{12.542f,9.248f,10.032f},
                            {10.838f,8.869f,9.548f},{10.73f,6.186f,9.471f}};
    for(int i=0;i<4;++i){
        outcrop(g,rng,shelf[i],extent[i],tone(basalt,.912f));
        for(int j=0;j<83;++j){
            float a=rng(-1.879f,1.777f),t=rng(.53f,1.053f);
            Vec p=shelf[i]+Vec{std::sin(a)*extent[i].x*t,-extent[i].y*(t-.577f),
                               -std::cos(a)*extent[i].z*t};
            Vec r{rng(1.121f,3.911f),rng(2.821f,6.317f),rng(1.691f,3.748f)};
            outcrop(g,rng,p,r,tone({0x887965,Rock},rng(.626f,1.176f)));
            if(j%7==0)broadLeaves(g,rng,p+Y*r.y,.826f,12);
        }
    }
    for(int i=0;i<16;++i){
        Vec p{-45.839f-i*4.333f,1.686f,30.178f-i*5.134f};
        Vec r{rng(6.618f,11.432f),rng(3.411f,11.683f),rng(7.39f,12.981f)};
        outcrop(g,rng,p,r);
        rockLine(g,rng,p-Z*5.77f,p+X*5.683f,3.971f,29);
    }
    rockLine(g,rng,{-43.119f,2.043f,16.321f},{-13.642f,2.38f,18.396f},2.362f,44);
    rockLine(g,rng,{-.121f,2.385f,22.631f},{31.247f,2.306f,20.461f},3.74f,55);
    rockLine(g,rng,{13.612f,2.691f,-11.389f},{20.877f,2.701f,-26.839f},2.648f,22);
}

inline void rubberFender(Builder g, Vec p) {
    g.box(p+Y*2.269f,{.489f,4.273f,.119f},iron,.024f);
    g.box(p+Y*2.313f+Z*.136f,{.335f,4.287f,.304f},cableBlack,.044f);
    for(float x:{-.133f,.133f})
        g.box(p+Y*2.307f+X*x+Z*.286f,{.053f,4.172f,.033f},tone(tarred,.684f),.012f);
    for(int i=0;i<6;++i){
        Vec q=p+Y*(.336f+i*.764f)+Z*.312f;
        g.rod(q,q+Z*.012f,.065f,iron,10);
        bolt(g,q+Z*.012f,Z,.027f);
    }
}

inline void waglan(Builder g) {
    Random rng{1883};
    g.box({-4.136f,1.216f,3.251f},{6.38f,5.391f,6.373f},tone(whitewash,.795f),.059f);
    g.box({-4.136f,4.095f,3.251f},{6.497f,.412f,6.495f},whitewash,.023f);
    for(int i=0;i<6;++i)for(int j=0;j<6;++j){
        Vec p{-6.843f+i*1.083f,4.309f,.541f+j*1.083f};
        g.box(p,{1.079f,.082f,1.079f},tone(cement,rng(.951f,1.07f)),.005f);
    }
    auto berth=g.placed({0,0,.024f},turn*.5f);
    for(float x:{1.946f,4.289f,6.637f})rubberFender(berth,{x,0,0});
    handrail(g,{-7.233f,4.35f,.11f},{-1.471f,4.35f,.11f},4,inox);
    handrail(g,{-7.233f,4.35f,.11f},{-7.233f,4.35f,3.51f},2,inox,SharedPost::Start);
    handrail(g,{-7.233f,4.35f,5.37f},{-7.233f,4.35f,6.371f},1,inox);
    handrail(g,{-7.233f,4.35f,6.371f},{-3.111f,4.35f,6.371f},3,inox,SharedPost::Start);
    ladder(g.placed({-7.365f,.073f,4.422f},-turn*.25f),{},4.258f,.228f);
    walkway(g,{-2.04f,4.35f,6.501f},2.312f,9.499f,inox);
    Vec p{-3.187f,4.35f,1.704f};
    handrail(g,p-Z*.737f,p+Z*.713f,1,inox);
    lifebuoy(g,p+Vec{.11f,.569f,-.083f});
    auto f=g.placed({-3.246f,4.35f,2.579f},turn*.249f);
    for(float x:{-.467f,.467f}){
        Vec a=X*x;
        f.rod(a,a+Y*2.086f,.037f,inox,10);
        f.box(a+Y*.034f,{.159f,.069f,.164f},zinc,.01f);
    }
    signboard(f,{0,1.797f,.044f},1.241f);
    bollard(g,{-1.331f,4.35f,.937f});
    bollard(g,{-6.452f,4.35f,5.596f});
    postLight(g,{-6.732f,4.35f,.923f},4.227f,true);
    // Painted dock edge dashes and fairleads. The gauge face stays clear.
    for(int i=0;i<12;++i)
        g.panel({-6.955f+i*.466f,4.352f,.213f},X*.287f,-Z*.125f,{0xd9ab53,Paint});
    for(float x:{-5.622f,-2.881f}){
        Vec q{x,4.35f,.531f};
        g.box(q+Y*.062f,{.663f,.128f,.313f},iron,.027f);
        for(float s:{-.208f,.208f}){
            Vec t=q+X*s;
            g.rod(t+Y*.122f,t+Y*.324f,.071f,zinc,10);
            g.rod(t+Y*.306f,t+Y*.353f,.102f,iron,10);
        }
    }
    waglanRidge(g,rng);
}
} // namespace chaochi::site
