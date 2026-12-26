#pragma once
#include "station_mesh.hpp"

namespace chaochi::site {

inline constexpr Coat inox{0xc5c6bf,Metal}, zinc{0x8c9391,Metal}, oxide{0x915439,Metal},
    iron{0x474747,Metal}, cableBlack{0x252a2b,Rubber}, enamel{0xece9d8,Paint},
    pile{0x695542,Wood}, timber{0x997755,Wood}, cement{0xaaa596,Concrete},
    safety{0xca5032,Rubber}, canvas{0xe2dabe,Rubber};

inline void bolt(Builder g, Vec p, Vec axis, float r) {
    g.rod(p,p+axis*(r*.24f),r*1.55f,iron,10);
    g.rod(p+axis*(r*.24f),p+axis*r,r,inox,6);
}

// Chart datum and the ruler belong to the data layer. Leave the entire
// 240 mm strip on z=0 clear for that layer, even below chart datum.
inline void instrument(Builder g) {
    Random rng{127};
    g.box({-.48f,1.51f,-.47f},{1.52f,5.68f,.79f},cement,.029f);
    // Two brackets span the expansion joint between the separate gauge
    // foundation and the walkway, well to the left of the graduations.
    for(float x:{-1.178f,-.963f}){
        g.box({x,4.13f,-.046f},{.087f,.166f,.198f},tone(zinc,.734f),.009f);
        g.box({x,4.224f,-.047f},{.119f,.029f,.214f},zinc,.006f);
    }
    g.box({0,1.52f,-.254f},{.44f,5.75f,.43f},tone(cement,.84f),.018f);
    g.box({0,1.65f,-.025f},{.252f,5.314f,.031f},iron,.007f);
    for(float y:{-.75f,.65f,2.10f,3.285f,4.19f}){
        g.box({0,y,-.029f},{.373f,.062f,.023f},tone(zinc,.86f));
        for(float x:{-.155f,.155f}) bolt(g,{x,y,-.0175f},Z,.011f);
    }
    // Shallow mineral marks, salt stains and chipped corners on the caisson.
    for(int i=0;i<205;++i){
        // Oxide streaks follow the fixings. Recesses have a darker lower lip.
        float x=rng(-1.166f,.184f), y=rng(-.68f,4.22f);
        if(i<94)x=(i%2?1.f:-1.f)*rng(.139f,.192f);
        if(std::abs(x)<.137f || (x<-.196f&&x>-.24f)) continue;
        float a=rng(.001f,.008f),b=rng(.61f,2.52f)*a;
        Vec p{x,y,x<-.22f?-.075f:-.039f};
        Coat fleck=tone(y<2.25f?Coat{0x6e6945,Rock}:cement,rng(.62f,1.10f));
        Vec h=p+Z*rng(.0003f,.0021f);
        Vec e[]={p+Vec{a,0,0},p+Vec{a*.66f,b,0},p+Vec{-a,.47f*b,0},
                 p+Vec{-a*.38f,-b,0},p+Vec{.58f*a,-.71f*b,0}};
        for(int k=0;k<5;++k)g.triangle(h,e[k],e[(k+1)%5],tone(fleck,k>1?.93f:1.f));
    }
    for(float y:{.65f,2.1f,3.285f,4.19f}) for(float x:{.155f,-.155f})
        for(int i=0;i<5;++i) {
            float r=rng(.001f,.004f),dy=rng(.043f,.172f);
            Vec p{x+rng(-.012f,.012f),y-.029f,-.0388f+.00003f*i};
            g.triangle(p-X*r,p-Y*dy,p+X*r,tone({0xab855f,Rock},rng(.94f,1.065f)));
        }
    for(int i=0;i<52;++i){
        float x=rng(-.183f,.182f), y=rng(.05f,3.21f);
        if(std::abs(x)<.14f) continue;
        float r=rng(.004f,.014f);
        g.rod({x,y,-.041f},{x,y,-.041f+r},r,{0xb3a88c,Rock},5,r*.47f);
    }
    for(float x:{-.97f,-.42f}) {
        g.box({x,4.42f,-.415f},{.065f,.17f,.42f},tone(zinc,.76f),.006f);
        g.box({x,4.36f,-.405f},{.095f,.025f,.53f},zinc);
        bolt(g,{x,4.373f,-.18f},Y,.016f);
    }
    // Folded stainless housing, face seal, hinges, handle and rain louvers.
    g.box({-.695f,4.94f,-.425f},{.78f,.89f,.49f},tone(inox,.89f),.011f);
    g.box({-.695f,4.94f,-.176f},{.765f,.866f,.025f},cableBlack,.006f);
    g.box({-.695f,4.94f,-.146f},{.752f,.857f,.044f},inox,.009f);
    g.box({-.695f,5.395f,-.394f},{.841f,.048f,.59f},inox,.006f);
    g.box({-.695f,5.368f,-.108f},{.842f,.014f,.020f},iron);
    for(float y:{4.605f,5.245f}){
        g.rod({-.321f,y,-.135f},{-.321f,y+.080f,-.135f},.016f,zinc,10);
        g.box({-.352f,y+.04f,-.124f},{.046f,.062f,.011f},tone(inox,.9f));
        bolt(g,{-.358f,y+.04f,-.118f},Z,.006f);
    }
    for(int j=0;j<5;++j){
        float y=4.59f+j*.034f;
        g.panel({-.472f,y,-.122f},X*.137f,Y*.015f,cableBlack);
        g.beam({-.545f,y+.009f,-.115f},{-.399f,y+.009f,-.115f},.018f,.009f,inox);
    }
    g.box({-1.002f,4.936f,-.119f},{.048f,.145f,.016f},iron,.006f);
    g.cable({-1.002f,4.880f,-.106f},{-1.002f,4.877f,-.04f},
            {-1.002f,5.007f,-.04f},{-1.002f,5.002f,-.106f},.013f,inox,12,8);
    g.box({-.914f,5.272f,-.12f},{.196f,.072f,.011f},zinc,.004f);
    for(int i=0;i<3;++i)
        g.panel({-.957f+.014f*i,5.29f-i*.018f,-.113f},X*(.085f+.028f*i),Y*.007f,iron);
    // Mast, collars, shield stack and gland. No invented indicator lights.
    constexpr Vec foot{-.16f,4.35f,-.304f};
    g.rod(foot,foot+Y*1.84f,.041f,inox,16);
    for(float h:{0.f,.46f,.91f,1.72f}) {
        Vec p=foot+Y*h;
        g.rod(p,p+Y*.045f,.063f,zinc,14);
        g.box(p+Vec{-.06f,.022f,.003f},{.075f,.045f,.068f},inox,.004f);
        bolt(g,p+Vec{-.078f,.022f,.038f},Z,.009f);
    }
    Vec bracket=foot+Y*1.78f;
    g.rod(bracket,bracket+X*.204f,.024f,zinc);
    g.rod(bracket+X*.2f,bracket+X*.2f+Y*.212f,.033f,inox);
    g.rod(bracket+Y*.05f,bracket+Y*.15f,.052f,iron);
    g.rod(bracket+Y*.15f,bracket+Y*.17f,.054f,inox);
    for(int j=0;j<6;++j){
        Vec p=bracket+Vec{.2f,.12f+.032f*j,0};
        g.rod(p,p+Y*.023f,.096f,tone(enamel,1.f-j*.011f),18,.072f);
    }
    g.rod(bracket+Vec{.2f,.303f,0},bracket+Vec{.2f,.325f,0},.088f,enamel,18,.057f);
    g.cable({-.52f,4.51f,-.292f},{-.52f,4.297f,-.24f},
            {-.23f,4.321f,-.304f},{-.23f,4.513f,-.304f},.021f,cableBlack,14);
    g.rod({-.23f,4.51f,-.304f},{-.23f,6.111f,-.304f},.019f,cableBlack,8);
    g.rod({-.52f,4.45f,-.292f},{-.52f,4.5f,-.292f},.033f,zinc,10);
}

inline void lifebuoy(Builder g, Vec p) {
    constexpr float r=.315f, tube=.067f;
    g.ring(p,X,r,tube,safety,44,10);
    for(int i=0;i<4;++i) {
        float offset=turn*(i+.5f)*.25f;
        auto curve=[&](float t){
            float a=offset+.285f*(t-.5f);
            return p+Y*(r*std::cos(a))+Z*(r*std::sin(a));
        };
        g.tube(curve,tube+.0025f,canvas,4,10);
        float a=offset,b=a+turn*.25f;
        auto point=[&](float u){return p+Y*(.382f*std::cos(u))+Z*(.382f*std::sin(u));};
        Vec u=point(a),v=point(b);
        g.cable(u,u+Y*(-.235f*std::sin(a))+Z*(.235f*std::cos(a)),
                v+Y*(.235f*std::sin(b))-Z*(.235f*std::cos(b)),v,.0075f,canvas,8,5);
    }
    g.box(p+Vec{-.052f,.31f,0},{.166f,.038f,.085f},iron);
}

inline void bollard(Builder g, Vec p) {
    g.rod(p,p+Y*.052f,.178f,iron,16);
    g.rod(p+Y*.043f,p+Y*.316f,.115f,tone(iron,.71f),16,.093f);
    g.rod(p+Y*.301f,p+Y*.328f,.109f,oxide,16,.153f);
    g.rod(p+Y*.328f,p+Y*.385f,.153f,iron,16,.142f,false);
    g.rod(p+Y*.385f,p+Y*.399f,.142f,tone(oxide,.76f),16,.123f);
    Coat rope{0xc1a77c,Wood};
    // Loose coil with a bent tail. The rope never intersects the walking strip.
    auto coil=[&](float t){
        float a=turn*(t*5-.085f),r=.143f+.074f*t+.01f*std::cos(3*a);
        return p+Vec{r*std::cos(a),.214f-.19f*t,r*std::sin(a)};
    };
    g.tube(coil,.021f,rope,106,7);
    g.cable(coil(1),p+Vec{.35f,.027f,.21f},p+Vec{-.29f,.029f,.21f},
            p+Vec{-.12f,.026f,.52f},.021f,rope,18);
    g.cable(coil(0),p+Vec{.04f,.275f,-.348f},p+Vec{-.324f,.083f,-.32f},
            p+Vec{-.255f,.025f,.14f},.021f,rope,18);
}

inline void jetty(Builder g, bool wood, int gate=-1) {
    Random rng{102};
    if(wood){
        for(int i=0;i<80;++i){
            float z=.1f+.2f*i;
            g.box({-2.04f,4.294f,z},{2.312f,.112f,.196f},tone(timber,rng(.76f,1.18f)),.003f);
            for(float x:{-3.018f,-1.058f})
                g.rod({x,4.349f,z},{x,4.355f,z},.012f,iron,6);
        }
    } else {
        for(int i=0;i<10;++i)
            g.box({-2.04f,4.234f,.8f+1.6f*i},{2.312f,.232f,1.597f},tone(cement,rng(.94f,1.06f)),.004f);
    }
    Coat post=wood?pile:tone(cement,.83f), rail=wood?timber:zinc;
    for(float x:{-3.035f,-.967f}){
        g.box({x,4.082f,8},{.2f,.32f,16},post);
        for(int i=0;i<=8;++i){
            float z=.12f+i*1.96f;
            if(i||x<-2) {
                g.rod({x,-1.4f,z},{x,3.93f,z},wood?.106f:.16f,post,10);
                g.rod({x,3.71f,z},{x,3.89f,z},wood?.117f:.17f,iron,10);
                if(i<8)g.beam({x,3.18f,z},{x,3.953f,z+.78f},.13f,.14f,post);
            }
            if(x>-2&&i<4)continue;
            Vec p{x,4.86f,z};
            if(wood){
                g.box(p,{.134f,1.098f,.137f},tone(timber,rng(.85f,1.09f)),.006f);
                bolt(g,p+Y*.345f+X*.068f,X,.017f);
            }else{
                g.rod(p-Y*.54f,p+Y*.472f,.042f,zinc,8);
                g.box(p-Y*.484f,{.153f,.057f,.153f},iron);
            }
            if(wood&&i<8&&(i!=gate||x>-2))for(float y:{4.665f,4.987f,5.298f}){
                g.box({x+.015f,y,z+.98f},{.083f,.102f,1.96f},rail,.004f);
            }
        }
        // Continuous steel tube through each run of posts, with no interior
        // caps at bay boundaries. Timber rails retain their individual joints.
        if(!wood)for(float y:{4.665f,4.987f,5.298f}){
            auto span=[&](int first,int last){
                if(last>first)g.rod({x,y,.12f+first*1.96f},{x,y,.12f+last*1.96f},.031f,rail,8);
            };
            if(x>-2)span(4,8);
            else if(gate<0)span(0,8);
            else {span(0,gate);span(gate+1,8);}
        }
    }
    for(int i=0;i<=8;++i)g.box({-2.04f,4.022f,.12f+1.96f*i},{2.236f,.18f,.14f},post);
    lifebuoy(g,{-2.88f,4.907f,1.412f});
    bollard(g,{-1.277f,4.35f,.882f});
}
} // namespace chaochi::site
