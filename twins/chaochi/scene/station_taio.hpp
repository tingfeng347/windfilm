#pragma once
#include "station_boats.hpp"
#include "station_fittings.hpp"
#include "station_coast.hpp"

namespace chaochi::site {

inline void pierHouse(Builder g) {
    constexpr Coat sage{0xa2bdae,Roof}, aged{0xb6a990,Wood}, zincRoof{0x899497,Roof};
    Random rng{2127};
    constexpr float w=4.06f,d=6.76f,h=2.974f;
    plankSupport(g,{-.349f,0,.95f},w+.998f,d+2.361f);
    g.box(Y*(h*.5f),{w,h,d},sage);
    for(int i=0;i<4;++i) {
        float width=i%2?d:w, length=i%2?w:d;
        auto f=g.placed({},turn*i*.25f);
        // Corrugated wall seams, old galvanized edges and rust stains.
        for(float x=.063f-width*.5f;x<width*.5f;x+=.121f) {
            float high=rng(.081f,.385f);
            f.box({x,h*.5f,length*.5f+.012f},{.031f,h,.026f},tone(sage,rng(.79f,1.12f)));
            if(rng()>.29f) {
                float y=rng(.032f,h-.012f),r=rng(.002f,.016f);
                f.triangle({x-r,y,.5f*length+.026f},{x+.004f,y-high,.5f*length+.026f},
                           {x+r,y,.5f*length+.026f},tone(oxide,rng(.81f,1.25f)));
            }
        }
        f.box({0,h-.051f,length*.5f+.027f},{width+.13f,.145f,.098f},tone(pile,.8f));
        f.box({0,.052f,length*.5f+.028f},{width+.14f,.106f,.078f},aged);
        f.box({-width*.5f,.5f*h,length*.5f},{.098f,h,.108f},tone(aged,.77f));
    }
    pitchedRoof(g,w,d,h,.832f,sage,zincRoof,true);
    // End facing the water, and the side seen on the approach.
    auto front=g.placed({},turn*.5f);
    windowFrame(front,{.115f,1.64f,d*.5f+.023f},2.147f,1.248f,aged,2);
    bulkheadLamp(front,{-1.471f,2.53f,d*.5f+.036f});
    auto sidewall=g.placed({},turn*.25f);
    signboard(sidewall,{2.811f,1.986f,w*.5f+.063f},1.024f);
    bulkheadLamp(sidewall,{2.084f,2.629f,w*.5f+.04f});
    for(float y:{.169f,.77f,1.57f,2.5f})
        sidewall.rod({3.448f,y,w*.5f+.208f},{3.448f,y+.036f,w*.5f+.208f},.076f,oxide,10);
    windowFrame(sidewall,{1.052f,1.544f,w*.5f+.037f},1.475f,1.163f,aged,2);
    windowFrame(sidewall,{-1.071f,1.544f,w*.5f+.037f},1.43f,1.163f,aged,2);
    windowFrame(g,{-.779f,1.533f,d*.5f+.037f},1.354f,1.146f,aged,2);
    g.box({.871f,1.151f,d*.5f+.054f},{1.117f,2.298f,.086f},pile);
    for(int i=0;i<6;++i)
        g.box({.466f+.162f*i,1.118f,d*.5f+.098f},{.159f,2.214f,.039f},tone(timber,rng(.88f,1.2f)));
    g.rod({1.199f,1.024f,d*.5f+.086f},{1.199f,1.024f,d*.5f+.191f},.041f,iron);
    auto west=g.placed({},-turn*.25f);
    for(float x:{-1.48f,1.48f})windowFrame(west,{x,1.52f,w*.5f+.03f},1.681f,1.028f,aged);
    planter(g,{-2.49f,0,-2.62f},false);
    planter(g,{-2.62f,0,2.52f},true);
    planter(g,{-1.37f,0,3.865f},true);
    crate(g,{-.69f,0,3.953f},{0xc79954,Paint});
    crate(g,{-2.55f,0,-1.91f},{0x58778a,Paint});
    crate(g,{-2.51f,.324f,-1.88f},{0x96835b,Wood});
    for(float z:{-1.13f,-.63f})g.beam({-3.815f,-3.97f,z},{-3.011f,.391f,z},.062f,.082f,timber);
    for(int i=0;i<14;++i)g.box({-3.74f+i*.057f,-3.52f+i*.306f,-.88f},{.103f,.042f,.593f},timber);
}

// Variable-height stilt houses leave open water and piles below. Further
// buildings keep only their silhouettes and fenestration.
inline void stiltHouse(Builder g, Random& rng, float w, bool near) {
    float h=rng(2.7f,3.45f), d=rng(5.85f,8.45f);
    bool upper=rng()>.682f;
    float top=upper?h+2.648f:h;
    constexpr std::array<Coat,8> siding{{
        {0x98afa4,Roof},{0xb7b6ae,Roof},{0xd0c5b7,Roof},{0x8ca5af,Roof},
        {0xc9cbc3,Roof},{0xb1aca1,Roof},{0xc4aa8c,Roof},{0x91a4a2,Roof}}};
    int finish=int(rng(0,8));
    Coat wall=tone(siding[finish],rng(.921f,1.075f));
    Coat roof=rng()>.77f?Coat{0x925747,Roof}:tone({0x828480,Roof},rng(.75f,1.34f));
    Coat frame=rng()>.48f?enamel:timber;
    // The face of the house is at local z=0. A separate gallery projects
    // into the channel, staggered in depth from one dwelling to the next.
    g.box({0,top*.5f,-d*.5f},{w,top,d},wall);
    pitchedRoof(g.placed({0,0,-d*.5f}),w,d,top,rng(.38f,1.17f),wall,roof);
    float porch=rng(1.f,2.224f);
    g.box({0,-.103f,(porch-d)*.5f},{w+.096f,.206f,d+porch+.05f},pile);
    int piers=near?5:3;
    for(int j=0;j<piers;++j) {
        float t=float(j)/(piers-1);
        float x=(t-.5f)*(w-.28f);
        Vec p{x,0,porch-.127f};
        g.rod(p-Y*6,p,.102f,pile,6,-1,false);
        g.rod({x,-6,-d*.76f},{x,0,-d*.76f},.108f,pile,5,-1,false);
        g.box({x,.484f,porch-.044f},{.087f,.969f,.08f},timber);
        if(near) {
            g.rod({x,-6,-.06f},{x,0,-.06f},.087f,tone(pile,.76f),6,-1,false);
            g.beam(p-Y*1.114f,p-Z*.954f,.084f,.105f,pile);
        }
    }
    g.box({0,.972f,porch-.047f},{w,.079f,.08f},frame);
    g.box({0,.44f,porch-.047f},{w,.054f,.061f},tone(frame,.8f));
    for(int floor=0;floor<=(upper?1:0);++floor){
        Vec p{0,1.517f+floor*h,0};
        if(near) {
            windowFrame(g,p+Vec{w*.083f,0,.017f},w*.492f,1.135f,frame,3);
            windowFrame(g.placed({w*.5f,0,0},turn*.25f),
                        {d*.448f,p.y,.025f},d*.329f,1.195f,zinc,2);
            for(int j=0;j<8;++j){
                float x=w*(j/8.f-.5f);
                g.box({x,p.y,.006f},{.043f,2.66f,.039f},tone(wall,.729f));
            }
        }else{
            for(int j=0;j<3;++j)
                g.panel(p+Vec{(j-1)*w*.241f,0,.025f},X*(w*.207f),Y*1.083f,{0x465558,Glass});
        }
    }
    g.box({-w*.351f,1.086f,.032f},{w*.191f,2.182f,.075f},tone(pile,.84f));
    float awning=h-.227f;
    Coat cloth=rng()>.3f?Coat{0x446f69,Paint}:Coat{0x557187,Paint};
    if(rng()>.32f) {
        g.beam({0,awning,0},{0,awning-.368f,porch+.113f},w*.90f,.071f,cloth);
        for(float s:{-.429f,.429f})
            g.rod({w*s,0,porch-.13f},{w*s,awning-.332f,porch-.13f},.033f,iron,5);
        if(near){
            for(int i=0;i<13;++i){
                float x=w*(i/13.f-.5f)*.899f;
                Vec p{x,awning-.368f,porch+.143f};
                g.panel(p+Vec{.0345f*w,-.077f,0},X*(.069f*w),Y*.216f,tone(cloth,i%2?.912f:1.18f));
            }
        }
    }
    if(near&&rng()>.45f){
        float y=upper?h+1.24f:h-.966f;
        g.box({w*.371f,y,.206f},{.789f,.566f,.467f},tone(enamel,.85f));
        g.rod({w*.354f,y,.414f},{w*.354f,y,.462f},.201f,zinc,9);
        for(int k=0;k<4;++k)
            g.panel({w*.354f,y-.118f+k*.071f,.466f},X*.357f,Y*.025f,iron);
    }
    if(near) {
        float y=h-.666f;
        Vec anchor{0,y,.724f*porch};
        // Laundry and utility conduits provide human-scale landmarks.
        if(rng()>.52f){
            g.rod(anchor-X*(w*.373f),anchor+X*(w*.373f),.013f,iron,4);
            for(int j=0;j<3;++j){
                Coat fabric[]{tone(enamel,.889f),{0x5c7887,Paint},{0xb46d58,Paint}};
                g.box(anchor+Vec{.507f*j-.701f,-.292f,0},{.436f,.598f,.034f},fabric[j]);
            }
        }
        if(rng()>.44f) {
            Vec p{w*.346f,top,-d*.221f};
            g.rod(p,p+Y*3.18f,.037f,iron,5);
            g.rod(p+Y*3-X*.499f,p+Y*3+X*.499f,.025f,iron,4);
        }
        for(float x:{-.497f,.494f})g.box({x*w,top*.5f,.031f},{.087f,top,.112f},tone(pile,1.04f));
        g.box({0,-.261f,porch-.123f},{w,.179f,.162f},tone(timber,.662f));
        for(float s:{-.423f,.413f}){
            Vec low{w*s,-2.976f,porch+.348f},high{w*s*.82f,-.223f,porch-.191f};
            g.rod(low,high,.085f,tone(pile,.738f),5);
            g.rod(low-Y*3,low,.067f,tone(pile,.771f),5);
        }
        if(upper){
            g.box({0,h,.154f},{w+.26f,.136f,.437f},tone(roof,.782f));
            g.beam({0,h+2.278f,0},{0,h+2.081f,.648f},w*.629f,.063f,roof);
        }
        if(w>6.223f){
            Vec p{w*.281f,0,porch-.364f};
            g.rod(p,p+Y*.411f,.189f,{0xb57854,Brick},8,.254f);
            broadLeaves(g,rng,p+Y*.409f,.852f,12);
        }
    }
}

inline void footbridge(Builder g) {
    auto arch=[](float t) {
        return Vec{t*27.f,5.08f+2.37f*std::pow(1-t*t,2.f),0};
    };
    constexpr Coat rail{0x515f5a,Metal};
    for(int i=0;i<36;++i){
        Vec a=arch(i/18.f-1), b=arch((i+1)/18.f-1);
        g.beam(a,b,2.986f,.388f,cement);
        for(float end:{-1.f,1.f}){
            Vec p=Z*(end*1.37f);
            g.rod(a+p,a+p+Y*1.24f,.043f,rail,5);
            for(float y:{.716f,1.233f})g.beam(a+p+Y*y,b+p+Y*y,.068f,.066f,rail);
            if(i%9==0)g.rod(a+p-Y*8,a+p,.291f,tone(cement,.693f),7);
        }
    }
}

// A spreading branch carries a broken skirt of leaf clusters. Successive
// shoots vary in height, radius and azimuth around a tilted, off-centre
// ridge. Shared normals keep the volume soft behind the serrated outline.
inline void canalCanopy(Builder g, Random& rng, Vec p, float radius, Coat leaves) {
    constexpr int count=8;
    float phase=rng(0,turn), slope=rng(-.307f,.36f), spread=rng(.637f,1.21f);
    Vec across=spoke(phase), along=cross(across,Y);
    auto pos=[&](Vec d){
        return p+(d+across*(dot(across,d)*(spread-1))+Y*(dot(along,d)*slope))*radius;
    };
    auto tip=g.vertex(pos(across*.107f+Y*.841f),Y,tone(leaves,1.283f));
    auto base=g.vertex(pos(-Y*.477f),-Y,tone(leaves,.563f));
    std::array<std::uint32_t,count> ridge{}, upper{}, under{};
    std::array<Vec,count> rim{}, shoulder{};
    for(int i=0;i<count;++i){
        float theta=phase+turn*(i+rng(-.174f,.174f))/count;
        Vec u=spoke(theta);
        float a=rng(.34f,.503f),b=rng(.756f,1.282f);
        shoulder[i]=u*a+Y*rng(.427f,.785f);
        rim[i]=u*b+Y*rng(-.177f,.218f);
        ridge[i]=g.vertex(pos(shoulder[i]),unit(u*.47f+Y),tone(leaves,rng(.944f,1.311f)));
        upper[i]=g.vertex(pos(rim[i]),unit(u+Y*.468f),tone(leaves,rng(.697f,1.119f)));
        under[i]=g.vertex(pos(rim[i]),unit(u-Y*.584f),tone(leaves,rng(.586f,.824f)));
    }
    for(int i=0;i<count;++i){
        int j=(i+1)%count;
        g.tri(tip,ridge[i],ridge[j]);
        g.quad(ridge[i],upper[i],upper[j],ridge[j]);
        g.tri(base,under[j],under[i]);
        // Uneven sprays on the lower skirt and above the branch forks.
        for(int k=0;k<2;++k) {
            Vec branch=k?shoulder[i]:rim[i], u=unit(branch-Y*branch.y), v=cross(u,Y);
            float reach=rng(.167f,.36f), rise=rng(.047f,.226f);
            Vec a=pos(branch-u*.143f),b=pos(branch+v*.177f+u*.046f+Y*rise);
            Vec c=pos(branch-v*.189f+u*.053f+Y*(rise*.841f));
            Vec t=pos(branch+u*reach+Y*(rise*.598f));
            auto color=tone(leaves,rng(.743f,1.262f)*(k?1.085f:.923f));
            g.triangle(a,b,t,color);
            g.triangle(a,t,c,tone(color,.873f));
            g.triangle(a,c,b,tone(color,.775f));
            g.triangle(b,c,t,tone(color,.828f));
        }
    }
}

// Stagger the upper storeys and service lanes behind the open galleries.
// Their roof lines break up the long canal silhouette in the walk camera.
inline void canalBackstreet(Builder g, int n, Random& rng) {
    Vec anchor{};
    for(int i=0;i<n;++i){
        Vec p{i*9.832f,4.016f,rng(-8.218f,-6.788f)};
        float h=rng(4.567f,8.212f);
        auto house=g.placed(p);
        auto wall=tone(i%3?Coat{0xd1d1c3,Roof}:Coat{0xa3b6b4,Roof},rng(.926f,1.057f));
        house.box(Y*(h*.5f)-Z*3.451f,{9.523f,h,6.926f},wall);
        house.box(Y*h-Z*3.423f,{9.989f,.195f,7.588f},tone(zinc,.827f));
        house.box(Y*(h+.718f)-Z*4.177f,{5.756f,1.437f,3.456f},wall);
        house.box(Y*(h+1.493f)-Z*4.137f,{6.069f,.186f,3.842f},blueSteel);
        for(float x:{-3.141f,0.f,3.141f}){
            house.rod({x,-5.283f,-1.193f},{x,0,-1.193f},.136f,pile,5,-1,false);
            Vec q{x,h-1.281f,.033f};
            house.box(q,{1.904f,1.109f,.073f},tone(wall,.765f));
            for(float k:{-.452f,.452f})
                house.panel(q+Vec{k,0,.041f},X*.828f,Y*.936f,{0x435660,Glass});
        }
        if(i%2==0){
            Vec q=p+Vec{-3.627f,h+2.054f,.733f};
            g.rod({q.x,-1.195f,q.z},q,.065f,tone(pile,.721f),6);
            g.rod(q-Z*.487f,q+Z*.487f,.042f,zinc,5);
            if(i)for(float z:{.416f,-.416f}){
                Vec start=anchor+Z*z,end=q+Z*z;
                g.cable(start,start+Vec{4.601f,-1.821f,0},end+Vec{-5.725f,-2.042f,0},
                        end,.013f,cableBlack,7,4);
            }
            anchor=q;
        }
        // Clumped coastal woodland from which masts and upper storeys emerge.
        Vec root=p+Vec{rng(-3.124f,3.054f),-4.928f,rng(-11.f,-6.62f)};
        Vec fork=root+Vec{rng(-1.77f,1.608f),rng(7.916f,14.378f),0};
        g.rod(root,fork,.274f,bark,6,.163f,false);
        float seed=rng(0,turn);
        for(int k=0;k<4+(i%3==0);++k) {
            float reach=rng(1.483f,4.186f), rise=rng(.691f,4.669f);
            Vec a=fork+spoke(seed+k*2.4f)*reach+Y*rise;
            g.rod(fork,a,.132f,bark,4,.051f,false);
            float r=rng(2.388f,4.327f);
            auto c=tone(i%3?broadleaf:Coat{0x435e3e,Leaf},rng(.794f,1.19f));
            canalCanopy(g,rng,a,r,c);
            if(k%2==0){
                Vec crownTip=a+(spoke(seed+k)*.187f+Y*.663f)*r;
                crown(g,rng,crownTip,Vec{.472f,.319f,.392f}*r,tone(c,1.076f),5);
            }
        }
    }
}

inline void jettyDetails(Builder g) {
    // Protective timber at the edge, nails, a loose rope and two turns
    // hanging over the coping. All remain outside the scale sight line.
    for(int i=0;i<4;++i){
        Vec p{-.957f,4.379f,2.006f+4.f*i};
        g.box(p,{.129f,.059f,3.986f},tone(timber,.917f+i*.031f),.006f);
        for(int j=0;j<7;++j){
            Vec nail=p+Y*.03f+Z*(j*.602f-1.769f);
            g.rod(nail,nail+Y*.004f,.013f,iron,6);
        }
    }
    for(int j=0;j<3;++j){
        Vec a{-.828f-.026f*j,4.434f,1.171f+.062f*j};
        Vec b{-1.273f,4.491f,.997f+.029f*j};
        Coat line=tone({0xc9ad81,Wood},1.f-j*.078f);
        g.cable(b,b+Vec{.216f,-.115f,0},a-X*.136f,a,.029f,line,8);
        g.cable(a,a+X*.091f,a+Vec{.18f,-1.191f,.016f},a+Vec{-.019f,-1.324f,.019f},
                .028f,line,9);
    }
    Vec p{-.633f,4.596f,-.832f};
    g.box(p,{.204f,.479f,.153f},inox,.012f);
    g.box(p-Z*.636f,{.111f,.097f,1.414f},zinc,.005f);
    g.beam(p-Y*.207f,p-Z*.639f,.066f,.061f,inox);
    Vec end=p-Z*1.193f;
    g.box(end-Y*.168f,{.323f,.258f,.286f},inox,.013f);
    g.rod(end-Y*.438f,end-Y*.279f,.083f,iron,12);
    g.rod(end-Y*.476f,end-Y*.425f,.103f,zinc,12);
    g.cable(p+Y*.147f,p-Z*.361f+Y*.237f,end+Y*.291f,end-Y*.068f,.012f,cableBlack,12);
}

inline void taiO(Builder g, Builder water) {
    pierHouse(g.placed({-5.268f,4.35f,5.495f}));
    fishingFleet(water);
    footbridge(g.placed({4,0,-78.6f}));
    Random rng{912233};
    for(float s:{-1.f,1.f}) {
        // Leave a turning basin around the footbridge.
        for(int j=0;j<21;++j){
            if(j==13)continue;
            float z=16.3f-7.296f*j;
            float x=s*(25.498f+rng(-1.19f,1.46f))+.052f*std::max(-z,0.f);
            Vec p{x,rng(4.128f,4.917f),z};
            float yaw=-s*turn*.25f+rng(-.05f,.05f),width=rng(5.868f,7.016f);
            stiltHouse(g.placed(p,yaw),rng,width,j<=10);
        }
    }
    for(int j=0;j<6;++j){
        Vec p{j*7.1f-19.2f,rng(4.29f,4.747f),20.622f};
        stiltHouse(g.placed(p,turn*.5f),rng,6.648f,true);
    }
    for(int j=0;j<8;++j) {
        Vec p{j*7.36f-19.12f,rng(4.562f,5.195f),-137.546f};
        stiltHouse(g.placed(p),rng,7.11f,false);
    }
    plankSupport(g,{-2.043f,4.337f,17.86f},2.323f,3.85f);
    jettyDetails(g);
    canalBackstreet(g.placed({-23.693f,0,11.778f},turn*.25f),14,rng);
    canalBackstreet(g.placed({31.063f,0,-119.885f},-turn*.25f),14,rng);
    canalBackstreet(g.placed({-24.73f,0,-137.632f}),7,rng);
    canalBackstreet(g.placed({18.874f,0,22.578f},turn*.5f),5,rng);
}
} // namespace chaochi::site
