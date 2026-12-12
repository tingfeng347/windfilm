#pragma once
#include "scene.hpp"
#include "street_ids.h"
namespace street {
struct Traffic{V end; float speed,lag;};
inline Traffic cars[28],signs[18],drones[18];
constexpr int CAR=425,ARROW=453,DRONE=471,KOI=489;
inline int lamps(float chance){
    float u=rnd();return u<chance?ST_BLOOD:u<.74f?ST_COLD:u<.84f?ST_FIRE:ST_TUBE;
}
void saloon(int id){
    Scope vehicle({},CAR+id);
    // Stacked lower sill, curved front haunches, and a swept black sunroof.
    int body=id%5==3?ST_TAXI:ST_WET;
    float f=id%3==2?1.2f:.75f;
    channel=id;
    int n=40;
    bool van=id%5==3,sedan=id%3==0;
    float h=van?.411f:sedan?.098f:0;
    float tail=van?.218f:sedan?.161f:0;
    float incline=van?.48f:sedan?.64f:.71f;
    orb(-Y*.298f,V{.909f,.159f,2.121f},ST_TIRE,22,1,X,Y,Z,.38f);
    orb(-Y*.081f,V{.968f,.273f,2.257f},body,n,f,X,Y,Z,.32f);
    orb(Y*.075f,V{.994f,.152f,2.181f},body,n,f,X,Y,Z,.37f);
    orb(V{0,.246f,-.14f-tail*.46f},V{.841f,.433f+h,1.571f+tail},ST_GLASS,n,1,X,Y,Z,incline);
    orb(V{0,.617f+h,-.227f-tail},V{.723f,.072f,.949f+tail},body,n,1,X,Y,Z,.55f);
    if(van){
        rounded(V{0,.692f+h,-.272f},V{.786f,.261f,.219f},.073f,ST_TIRE,1,1);
        box(V{0,.722f+h,-.265f},V{.684f,.101f,.232f},ST_FIRE,.431f);
        box(V{0,.71f+h,-.814f},V{1.2f,.078f,.16f},ST_ALLOY);
    }
    for(int j=-3;j<=3;j++)box(V{.146f*j,-.147f,-2.239f},V{.084f,.019f,.047f},ST_ALLOY);
    for(int j=-1;j<=1;j++)box(V{0,-.454f,.524f*j},V{1.53f,.063f,.133f},ST_ALLOY);
    for(float a:{-1.f,1.f}){
        box(V{a*.969f,-.22f,0},V{.035f,.035f,2.31f},ST_ALLOY);
        box(V{a*.968f,.082f,-.098f},V{.077f,.038f,2.937f},ST_ALLOY);
        orb(V{a*.952f,.301f,.696f},V{.177f,.061f,.082f},ST_WET,10);
        beam(V{a*.868f,.11f,.7f},V{a*.713f,.559f+h,.4f},.052f,ST_ALLOY);
        beam(V{a*.869f,.13f,-.014f},V{a*.733f,.612f+h,-.053f},.09f,ST_GRAPHITE);
        beam(V{a*.825f,.142f,-1.23f-tail},V{a*.656f,.611f+h,-.722f-tail},.092f,body);
        box(V{a*.982f,-.164f,-.114f},V{.026f,.025f,2.22f},van?ST_FIRE:ST_ALLOY,.34f);
        box(V{a*.983f,-.013f,-.257f},V{.034f,.019f,.321f},ST_ALLOY);
        box(V{a*.989f,-.072f,0},V{.03f,.15f,.019f},ST_TIRE);
        box(V{a*.906f,-.353f,-.112f},V{.101f,.091f,2.433f},ST_WET);
        if(sedan)box(V{a*.684f,-.476f,-.112f},V{.112f,.018f,2.433f},ST_COLD,.21f);
        for(float c:{-1.f,1.f}){
            V p={a*.871f,-.32f,c*1.485f};
            disc(p,X,.364f,.299f,ST_TIRE,24);
            disc(p+X*a*.152f,X,.261f,.023f,ST_ALLOY,24);
            disc(p+X*a*.172f,X,.215f,.027f,ST_TIRE,20);
            disc(p+X*a*.197f,X,.119f,.023f,ST_WET,16);
            for(int j=0;j<8;j++){
                V d={0,cosf(T*j/8),sinf(T*j/8)};
                V center=p+X*a*.191f;
                beam(center+d*.083f,center+d*.245f,.032f,ST_ALLOY,X);
            }
            V l={.675f*a,.034f,c*2.19f};
            orb(l,V{.284f,.067f,.098f},ST_TIRE,14,1,X,Y,Z,.33f);
            orb(l+Z*c*.046f,V{.252f,.032f,.082f},c>0?ST_TUBE:ST_BLOOD,16,c>0?8.34f:3.18f,X,Y,Z,.42f);
            if(c>0)box(l-Y*.175f+Z*.076f,V{.146f,.033f,.032f},ST_TUBE,1.5f);
        }
    }
    box(V{0,.036f,-2.261f},V{1.43f,.028f,.054f},ST_BLOOD,1.02f);
    for(int i=-2;i<=2;i++)box(V{0,-.153f+.029f*i,2.251f},V{.875f,.021f,.021f},ST_GRAPHITE);
}
void scout(int id){
    Scope craft({},DRONE+id);
    orb(O,V{.242f,.098f,.291f},ST_ALLOY,14,1,X,Y,Z,.62f);
    orb(V{0,-.076f,.15f},V{.132f,.113f,.145f},ST_GLASS,14);
    disc(V{0,-.095f,.291f},Z,.053f,.03f,ST_COLD,10,.87f);
    for(float i:{-1.f,1.f})for(float j:{-1.f,1.f}){
        V p=V{i*.339f,.066f,j*.308f};
        beam(O,p,.059f,ST_WET);disc(p,Y,.051f,.103f,ST_GRAPHITE,10);
        rim(p,Y,.181f,.023f,.059f,ST_ALLOY,18);
        for(int k=0;k<3;k++)beam(p,p+az(T*k/3+1.2f*j)*.168f,.024f,ST_ROTOR,Y,.008f);
        rim(p+Y*.025f,Y,.176f,.012f,.017f,ST_GRAPHITE,18);
        V arm=p-Y*.034f;
        beam(arm*.62f,arm-Y*.077f,.019f,ST_ALLOY);
        disc(p+Y*.052f,Y,.017f,.029f,ST_COLD,7,.32f);
        box(p+X*i*.19f,V{.03f,.022f,.067f},j>0?ST_COLD:ST_BLOOD,1.26f);
    }
}
void transport(){
    seed=2184;
    for(int i=0;i<28;i++){
        float side=i%2?1:-1,z=(i/2-6.5f)*10.05f+rnd(-1.21f,1.15f);
        cars[i]={V{6.55f*side,.69f,z},side*6.39f,rnd(.45f,.78f)};
        if(i==15){ cars[i].end.z=8.34f;cars[i].lag=.876f; }
        if(i==14){ cars[i].end.z=7.1f;cars[i].lag=.84f; }
        if(i==16)cars[i].lag=.66f;
        saloon(i);
    }
    for(int i=0;i<18;i++){
        float side=i%2?1:-1;
        V base={rnd(1.24f,6.31f)*side,rnd(4.8f,20.58f),rnd(-28,28)};
        if(i==0)base={-1.843f,5.916f,2.87f};if(i==1)base={2.664f,9.23f,3.83f};
        drones[i]={base,side*rnd(-3.7f,3.14f),rnd(.81f,.96f)};
        if(i==1)drones[i].speed=.193f;
        scout(i);
        float z=((i/2)-4)*12.36f+(i%2?2.73f:-3.16f);
        if(i==9)z=4.92f;
        if(i==10)z=11.18f;
        V stem={side*4.64f,0,z};
        rod(stem,stem+Y*3.93f,.046f,ST_ALLOY,8);
        disc(stem+Y*.32f,Y,.104f,.62f,ST_GRAPHITE,10);
        disc(stem+Y*.60f,Y,.107f,.03f,ST_COLD,10,.4f);
        signs[i]={stem+Y*3.51f-X*side*.479f,side,rnd(.7f,.87f)};
        if(i==9)signs[i].lag=.895f;
        Scope plate({},ARROW+i);
        channel=i;
        box(O,V{1.127f,.534f,.071f},ST_GRAPHITE);
        box(O,V{1.066f,.478f,.074f},ST_ARROW,side);
        for(float d:{-1.f,1.f}){
            box(V{.551f*d,0,0},V{.044f,.541f,.089f},ST_ALLOY);
            for(float u:{-1.f,1.f})disc(V{.551f*d,.202f*u,0},Z,.016f,.106f,ST_TUBE,8,.24f);
        }
    }
}
void koi(int id){
    // Projected carp. Each segmented fin meets a different row of scales.
    Scope scope({},KOI+id);
    channel=id;
    patch(56,33,[&](float u,float v){
        float a=T*u,w=powf(.001f+sinf(v*Pi),.534f)*(.69f-.54f*v+.085f*cosf(4*v));
        return V{-1.54f+3.15f*v,.06f+.135f*sinf(v*T)+w*cosf(a),.18f*sinf(5.4f*v)+.655f*w*sinf(a)};
    },ST_KOI,1,1,true);
    for(float s:{1.f,-1.f}){
        patch(26,14,[&](float u,float v){
            float l=v*(1.36f-.37f*u+.1f*sinf(u*12.2f));
            return V{1.057f+l,.04f+l*s*(.65f-.69f*u)-.049f*u,.263f*sinf(l*2.92f-1.3f)+.12f*cosf(u*4)};
        },ST_TAIL,1);
        patch(24,14,[&](float u,float v){
            return V{-.705f+.89f*v+.32f*u,.005f-(.376f+.306f*u)*v+.16f*v*v,.327f*s+.51f*s*sinf(1.71f*v)*(.96f-.67f*u)};
        },ST_TAIL,.67f);
        V eye={-1.208f,.207f,s*.294f+.105f};
        ball(eye,.077f,ST_JEWEL,16,1.65f);
        ball(eye+Z*s*.062f,.037f,ST_GRAPHITE,12);
        cord(V{-1.51f,.041f,s*.07f},V{-1.91f,-.048f,s*.12f},V{-1.754f,-.45f,s*.31f},V{-1.452f,-.52f,s*.33f},.014f,ST_JEWEL,18,5,1,.002f);
    }
    patch(27,8,[&](float u,float v){
        return V{-.51f+1.41f*u+v*.358f,.482f-.391f*u+.307f*v*(1-.68f*u),.158f*cosf(3.012f*u)};
    },ST_TAIL,.8f);
}
void pearlTower(){
    Scope loc(move(V{.69f,0,115.18f}));
    for(int i=0;i<3;i++){
        V a=az(T*i/3+.48f);
        V c=a*1.183f;
        rod(c,a*1.12f+Y*37.2f,.593f,ST_ALLOY,11);
        rod(c+a*.528f,a*1.652f+Y*37.2f,.091f,ST_COLD,6,1.56f);
        rod(a*7.275f,c+Y*16.518f,.61f,ST_ALLOY,12);
        rod(a*7.275f+a*.413f,c+a*.437f+Y*16.518f,.199f,ST_COLD,6,.83f);
    }
    for(int i=0;i<6;i++){
        V c=Y*(20.62f+i*2.21f);
        disc(c,Y,2.022f,.582f,ST_PANEL,16);
        disc(c+Y*.146f,Y,2.087f,.132f,ST_COLD,18,.86f);
    }
    rod(Y*34.74f,Y*55.31f,1.129f,ST_PORCELAIN,16,1,.248f);
    for(int i=0;i<3;i++){
        V c=Y*(i==0?14.64f:i==1?36.42f:46.17f);
        float r=i==0?3.61f:i==1?3.09f:1.24f;
        ball(c,r,ST_PEARL,48);
        for(int a=0;a<14;a++){
            float rad=T*a/14;
            strand(18,4,[&](float u){
                float pitch=2.031f*u-1.015f;
                return c+(az(rad)*cosf(pitch)+Y*sinf(pitch))*(1.008f*r);
            },[&](float){return .011f*r;},ST_TUBE,.76f);
        }
        for(int j=-1;j<=1;j++){
            float h=.138f*j;
            disc(c+Y*r*h,Y,r*sqrtf(1-.82f*h*h)*1.013f,.082f*r,ST_GRAPHITE,38);
            disc(c+Y*r*(h+.03f),Y,r*sqrtf(1-.80f*h*h)*1.023f,.029f*r,ST_TUBE,38,1.62f);
        }
        disc(c+Y*r*.74f,Y,.82f*r,.055f*r,ST_BLOOD,42,1.26f);
        disc(c-Y*r*.367f,Y,.94f*r,.121f*r,ST_PANEL,38);
        disc(c+Y*r*.301f,Y,1.066f*r,.065f*r,ST_BLOOD,42,.98f);
        disc(c-Y*r*.311f,Y,1.096f*r,.082f*r,ST_TUBE,42,1.12f);
    }
    for(int k=0;k<6;k++)disc(Y*(49.3f+k*1.44f),Y,.78f-.082f*k,.51f,ST_BLOOD,12,.86f);
    rod(Y*53.76f,Y*61.49f,.16f,ST_TUBE,7,1,.027f);
    ball(Y*61.49f,.195f,ST_AVIATION,7);
}
void skyscraper(V p,float w,float d,float h,bool near){
    Scope place(move(p));
    float k=rnd(.39f,1.11f),tint=rnd();
    channel=rnd(0,250);
    int m=tint<.28f?ST_BLOOD:tint<.81f?ST_COLD:ST_INDIGO;
    int family=int(rnd(0,6));
    V top=Y*h;
    if(family==0){
        float r=std::min(d,w)*.487f;
        rod(O,top,r,ST_BLOCK,28,k,r*.941f);
        disc(top,Y,r*.96f,.724f,ST_PANEL,28);
        if(near){
            for(int i=0;i<11;i++){
                V e=az(T*i/11)*r;
                rod(e,e*.943f+top,.137f,ST_ALLOY,6);
                if(i%3==0)rod(e*1.014f+Y*(.32f*h),e*.971f+top,.096f,m,5,.415f);
            }
        }
    }else{
        box(top*.5f,V{w,h,d},ST_BLOCK,k);
        if(near&&fabsf(p.x)<39.f){
            float side=sign(p.x);
            for(int i=0;i<=3;i++){
                V plane={-side*(w*.5f+.52f),h*(.194f+i*.221f),d*.31f*(i%2?-1:1)};
                box(plane,V{.58f,h*.136f,2.98f},ST_GRAPHITE);
                box(plane-X*.321f*side,V{.1f,h*.129f,2.845f},ST_SUITE,side);
                box(plane+Z*2.28f,V{.42f,h*.171f,.41f},ST_ALLOY);
                box(plane+Z*2.28f-X*.235f*side,V{.091f,h*.157f,.14f},m,.75f);
            }
            for(float y=19.f;y<h-9;y+=32.204f){
                V level={-side*w*.5f,y,0};
                box(level,V{2.5f,.48f,d},ST_ALLOY);
                box(level+Y*.816f-X*1.164f*side,V{.175f,.174f,d},ST_CASING);
                box(level-X*side*1.285f,V{.065f,.07f,d*.882f},m,.456f);
                for(int i=0;i<13;i++){
                    V a=level+Z*d*(float(i)/13-.472f);
                    box(a-X*side*1.169f+Y*.327f,V{.113f,.913f,.14f},ST_ALLOY);
                    if(i%3==0)box(a+Y*.808f-X*.621f*side,V{1.076f,1.296f,2.405f},ST_FINS);
                }
            }
        }
        if(near){
            for(float a:{-1.f,1.f})for(float b:{-1.f,1.f}){
                V corner={w*a*.493f,0,d*b*.493f};
                box(corner+top*.5f,V{.72f,h,.7f},ST_ALLOY);
                if(family==2||b<0)
                    box(corner+top*.73f+V{.34f*a,0,.35f*b},V{.14f,.53f*h,.14f},m,.433f);
            }
            for(float y=7.69f;y<h-2;y+=family==2?16.44f:4.11f){
                box(Y*y,V{w+.582f,.244f,d+.582f},ST_PANEL,.59f);
                if(family==4||family==2)box(Y*(y+.238f),V{w+.538f,.125f,d+.538f},m,.137f);
            }
            int ribs=family==1?6:2;
            for(int i=0;i<ribs;i++){
                float u=(i+.5f)/ribs-.5f;
                box(top*.5f+X*(w*u),V{.256f,h,d+.54f},ST_ALLOY);
                box(top*.5f+Z*(d*u),V{w+.61f,h,.23f},ST_ALLOY);
            }
        }
        box(top,V{w+.44f,1.04f,d+.44f},ST_CROWN,k);
        if(family==2||family==5)box(top-Y*1.57f,V{w+.46f,.243f,d+.46f},m,.875f);
    }
    if(near||h>80){
        for(int i=0;i<(near?8:2);i++){
            V loc={w*rnd(-.31f,.31f),h,d*rnd(-.311f,.311f)};
            float height=rnd(1.22f,5.48f);
            box(loc+Y*(height*.5f),V{w*.23f,height,d*.18f},ST_FINS,.776f);
            if(i==0||i==5){
                float y=height+rnd(3.7f,12.34f);
                rod(loc+Y*height,loc+Y*y,.176f,ST_ALLOY,6,1,.025f);
                ball(loc+Y*y,.137f,ST_AVIATION,5,.837f);
            }
        }
    }
}
void skyline(int stage){
    seed=2690;
    for(float side:{-1.f,1.f})for(int i=0;i<5;i++)for(int j=-7;j<=7;j++){
        seed=2690+int(903*side)+6153*i+31*(7+j);
        float x=(23.6f+i*31.f+rnd(-.88f,1.58f))*side;
        float z=29.f*j+rnd(-2.16f,2.16f),w=rnd(18,25),d=rnd(21.72f,25.24f);
        float h=35.f+rnd(25,165);
        if(!i&&abs(j)<=1)h=(side==-1?182.f:293.f)-51.f*j;
        if(i==0&&j==2)h=86.f;
        if(!i&&j>=4)w=17.67f;
        if(stage!=CLIMB&&i>=2)continue;
        skyscraper(V{x,0,z},w,d,h,i<=1&&abs(j)<=3);
    }
    pearlTower();
    if(stage==CLIMB){
        seed=944;
        for(int i=-18;i<=18;i++)for(int j=-18;j<=18;j++){
            if(abs(i)<=3&&abs(j)<=4)continue;
            float x=i*49.f+rnd(-4,4),z=j*51.f+rnd(-4,4);
            float h=rnd(32,210);
            if(rnd()>.883f)h*=2.12f;
            float width=rnd(27.8,39.4);
            skyscraper(V{x,0,z},width,rnd(29.17,43.87),h,false);
        }
    }
}
void shop(int index,float side){
    float z=index*7.31f;
    Scope place(move(V{side*9.58f,0,z})*turn(Y,-side*Pi*.5f));
    float h=rnd(7.46f,17.34f);
    channel=rnd(0,31);
    int neon=lamps(side<0?.142f:.481f);
    int light=lamps(side<0?.081f:.614f);
    box(V{0,h*.5f,-1.56f},V{7.23f,h,3.11f},ST_PANEL,rnd(.45f,1.4f));
    int theme=(index+10+(side>0?2:0))%5;
    float led=theme==1?.279f:theme==4?1.4f:.61f;
    box(V{0,1.57f,.021f},V{6.58f,3.11f,.082f},theme==1?ST_SHUTTER:ST_STORE);
    if(theme==2||theme==4){
        for(int k=0;k<3;k++){
            V unit={-.459f+1.125f*k,1.171f,.381f};
            box(unit,V{1.097f,2.306f,.629f},ST_CASING);
            box(unit+Z*.334f+Y*.314f,V{.894f,1.389f,.132f},ST_GLASS);
            box(unit+Z*.402f+Y*.314f,V{.888f,1.377f,.045f},ST_BIN,theme==2?1.f:-1.f);
            box(unit+Z*.405f-Y*.653f,V{.816f,.236f,.048f},ST_GRAPHITE);
            box(unit+Z*.406f-Y*.513f,V{.804f,.042f,.051f},light,.48f);
        }
    }
    if(theme==0||theme==3){
        for(int k=0;k<2;k++){
            V u=V{-1.66f+3.35f*k,1.46f,.211f};
            box(u,V{2.634f,2.522f,.225f},ST_GRAPHITE);
            box(u+Z*.117f,V{2.545f,2.463f,.067f},ST_STORE);
            for(int n=-2;n<=2;n++)box(u+Z*.16f+Y*(n*.531f),V{2.47f,.045f,.106f},ST_ALLOY);
            box(u+Z*.193f+Y*1.05f,V{2.37f,.044f,.068f},light,.87f);
        }
    }
    if(theme!=3){
        V w={-2.75f,1.33f,.351f};
        box(w,V{.97f,2.54f,.617f},ST_CASING);
        box(w+Z*.317f,V{.854f,2.358f,.097f},ST_SUITE,side);
        box(w+Y*1.39f,V{1.11f,.291f,.96f},ST_GRAPHITE);
    }
    box(V{0,3.72f,.16f},V{6.91f,.92f,.4f},theme==3?ST_FINS:ST_AD,side);
    if(theme==2||theme==0){
        for(int j=0;j<6;j++){
            V rodTop={-2.81f+j*.911f,3.09f,1.32f};
            rod(rodTop,rodTop-Y*.171f,.009f,ST_GRAPHITE,5);
            orb(rodTop-Y*.332f,V{.117f,.158f,.117f},theme==0?ST_FIRE:ST_BLOOD,12,.76f);
            disc(rodTop-Y*.486f,Y,.065f,.054f,ST_GRAPHITE,8);
        }
    }
    box(V{0,3.159f,.63f},V{7.15f,.176f,1.53f},ST_GRAPHITE);
    box(V{0,3.033f,.87f},V{6.88f,.046f,.19f},light,led);
    box(V{0,4.189f,.199f},V{7.05f,.076f,.44f},ST_ALLOY);
    box(V{0,h,.06f},V{7.178f,.37f,.47f},ST_ALLOY);
    for(int j=0;j<7;j++)box(V{(j-3)*1.07f,1.59f,.086f},V{.097f,3.11f,.128f},ST_GRAPHITE);
    for(float a:{-1.f,1.f}){
        box(V{3.455f*a,1.679f,.134f},V{.263f,3.22f,.383f},ST_FINS);
        box(V{3.466f*a,1.884f,.332f},V{.044f,2.24f,.048f},light,.52f);
        rod(V{3.39f*a,3.36f,.143f},V{3.39f*a,h,.143f},.091f,ST_ALLOY,7);
    }
    {
        for(int j=0;j<3;j++){
            float y=4.36f+.113f*j;
            rod(V{-3.65f,y,.212f},V{3.65f,y,.212f},.038f,ST_ALLOY,6);
        }
        for(float sign:{-1.f,1.f}){ V a={sign*2.538f,h,.132f};
        rod(a,V{a.x,4.17f,.132f},.056f,ST_ALLOY,8); }
    }
    for(int j=0;j<2;j++){
        V p={rnd(-2.41f,2.41f),5.24f+2.24f*j,.32f};
        box(p,V{1.789f,.875f,.776f},ST_FINS);
        disc(p+Z*.395f,X*.001f+Z,.315f,.105f,ST_GRAPHITE,16);
        disc(p+Z*.436f,Z,.127f,.071f,ST_ALLOY,12);
        if(abs(index)<=4)for(int l=0;l<6;l++){
            V dir=radial(T*l/6);
            beam(p+Z*.438f,p+Z*.446f+dir*.291f,.034f,ST_ALLOY);
        }
    }
    float height=rnd(1.83f,7.31f),width=rnd(.547f,1.814f);
    V c={2.731f,rnd(3.57f,5.21f)+height*.5f,1.53f};
    if(theme!=4){
        Scope signFrame({});
        channel=theme*.31f+index*.83f+(side>0?.48f:.09f);
        for(float k:{-1.f,1.f})box(c+Y*height*.382f*k-Z*.483f,V{.132f,.194f,2.23f},ST_ALLOY);
        box(c,V{.286f,height+.16f,width+.153f},ST_GRAPHITE);
        box(c,V{.31f,height,width},ST_SIGN,neon==ST_BLOOD?-1.f:1.f);
        for(float a:{-1.f,1.f}){
            box(c+Z*a*(width*.5f+.091f),V{.326f,height+.19f,.056f},ST_ALLOY);
            box(c+Y*a*(height*.5f+.068f),V{.326f,.078f,width+.25f},ST_CASING);
        }
    }else{
        V p={-1.734f,6.36f,1.268f};
        box(p,V{.673f,2.912f,2.179f},ST_CASING);
        for(float a:{1.f,-1.f})panel(p+X*.346f*a,Z*1.987f,Y*2.638f,ST_SUITE,-side);
    }
    if(index%3==0){
        V center={-2.411f,rnd(4.36f,6.23f),1.72f};
        beam(center,center-Z*1.8f,.107f,ST_GRAPHITE);
        disc(center,X,1.114f,.259f,ST_GRAPHITE,36);
        torus(center,X,1.016f,.043f,neon,45,6,.98f);
        for(float a:{-1.f,1.f})panel(center+X*.134f*a,Z*1.86f,Y*1.86f,ST_SEAL,side);
    }
    if(index%4==0){
        V c={0,11.44f,.49f};
        for(float a:{-1.f,1.f}){
            box(c+X*3.095f*a,V{.096f,12.21f,.448f},ST_ALLOY);
            for(int j=0;j<5;j++)box(c+X*3.104f*a+Y*(j*2.37f-4.7f),V{.131f,.813f,.468f},neon,.389f);
        }
        box(c,V{6.088f,12.11f,.31f},ST_GRAPHITE);
        panel(c+Z*.17f,X*5.68f,Y*11.58f,ST_SEAL,side);
    }
    if(abs(index)<6){
        // Vent stacks, maintenance spine and a small substation behind each parapet.
        V roof={0,h,-1.42f};
        box(roof+Y*.063f,V{7.23f,.157f,3.27f},ST_CASING);
        for(float k:{-1.f,1.f}){
            V a=roof+X*k*2.033f;
            box(a+Y*.557f,V{2.043f,1.067f,1.863f},ST_FINS);
            box(a+Y*1.143f,V{2.172f,.122f,1.981f},ST_ALLOY);
            disc(a+Y*1.229f,Y,.723f,.087f,ST_TIRE,20);
            rim(a+Y*1.298f,Y,.688f,.063f,.122f,ST_ALLOY,28);
            disc(a+Y*1.314f,Y,.137f,.15f,ST_CASING,16);
            for(int i=0;i<10;i++){
                V b=a+Y*1.289f;
                beam(b,b+az(i*T/10)*.644f,.081f,ST_FINS,Y,.033f);
            }
            for(int j=0;j<3;j++){
                V p=a+Z*1.233f-X*1.104f*k;
                V q=p+Y*(1.196f+.206f*j);
                rod(p+Z*.092f*j,q+Z*.092f*j,.048f,ST_ALLOY,6);
                rod(q+Z*.092f*j,q+Z*.092f*j+X*2.773f*k,.048f,ST_ALLOY,6);
            }
            V r=roof+X*k*.488f;
            rod(r,r+Y*2.092f,.114f,ST_ALLOY,12);
            disc(r+Y*2.116f,Y,.168f,.2f,ST_FINS,12);
        }
        for(int i=0;i<9;i++){
            V pos=V{-3.36f+i*.83f,4.81f,.178f};
            box(pos,V{.109f,1.205f,.261f},ST_CASING);
            if(i%3==2)box(pos+Y*.277f+Z*.168f,V{.123f,.057f,.06f},neon,.37f);
        }
    }
}
void streetFurniture(){
    seed=1894;
    for(float side:{-1.f,1.f}){
        for(int i=-9;i<=10;i++)shop(i,side);
        for(int i=-19;i<=19;i++){
            V p={side*4.769f,0,i*3.146f};
            box(p+Y*.04f,V{.152f,.08f,2.99f},ST_GRAPHITE);
            box(p+Y*.083f,V{.067f,.013f,1.344f},side>0?ST_BLOOD:ST_COLD,.19f);
            if(i%2)continue;
            rod(p,p+Y*.714f,.071f,ST_ALLOY,9);
            disc(p+Y*.684f,Y,.073f,.051f,ST_TUBE,9,.38f);
        }
    }
    for(float side:{-1.f,1.f}){
        int tint=side>0?ST_BLOOD:ST_COLD;
        for(int i=-6;i<=6;i++){
            V pos={4.73f*side,0,i*9.438f+1.578f};
            // Shielded fender rails and isolated induction charging sockets.
            for(float d:{-1.f,1.f}){
                V a=pos+Z*d*1.441f;
                box(a+Y*.344f,V{.196f,.688f,.183f},ST_ALLOY);
                box(a+Y*.243f,V{.238f,.481f,.205f},ST_GRAPHITE);
                box(a+Y*.61f,V{.216f,.046f,.197f},ST_FIRE,.36f);
            }
            box(pos+Y*.64f,V{.144f,.135f,2.963f},ST_CASING);
            box(pos+Y*.64f-X*.081f*side,V{.024f,.052f,2.73f},tint,.591f);
            box(pos+Y*.281f,V{.128f,.269f,2.763f},ST_FINS);
            for(int j=0;j<10;j++)box(pos+Z*(j-4.5f)*.25f+Y*.491f,V{.063f,.175f,.038f},ST_ALLOY);
            if(i%3==0){
                V e=pos+Z*2.45f;
                rounded(e+Y*.486f,V{.356f,.97f,.521f},.039f,ST_CASING,1,1);
                box(e+Y*1.167f,V{.291f,.49f,.399f},ST_GRAPHITE);
                box(e+Y*1.362f,V{.31f,.057f,.425f},tint,.48f);
                for(float a:{-1.f,1.f}){
                    V socket=e+Y*1.113f+Z*a*.199f;
                    disc(socket,Z,.104f,.042f,ST_ALLOY,18);
                    disc(socket+Z*.023f*a,Z,.085f,.042f,ST_GRAPHITE,16);
                    torus(socket+Z*.057f*a,Z,.068f,.009f,tint,16,4,.52f);
                }
                cord(e+Y*.824f+Z*.23f,e+Z*.887f-Y*.35f,e+Z*.71f,e+Y*.461f+Z*.156f,.017f,ST_TIRE);
            }
            if((i+(side>0?1:0))%3!=0)continue;
            V pole=pos-Z*3.716f;
            rod(pole,pole+Y*6.98f,.083f,ST_ALLOY,10,1,.057f);
            disc(pole+Y*.387f,Y,.153f,.774f,ST_FINS,14);
            beam(pole+Y*5.29f,pole+Y*6.38f+X*1.448f*side,.116f,ST_ALLOY);
            beam(pole+Y*6.926f,pole+Y*6.32f+X*1.448f*side,.052f,ST_ALLOY);
            V c=pole+Y*6.374f+X*1.638f*side;
            box(c,V{1.154f,.184f,.484f},ST_GRAPHITE);
            box(c-Y*.123f,V{.961f,.067f,.29f},ST_TUBE,3.65f);
            for(int j=-1;j<=1;j++){
                V a=pole+Y*(4.344f+j*.318f);
                box(a,V{.345f,.33f,.281f},ST_TIRE);
                for(float z:{-1.f,1.f}){
                    disc(a+Z*z*.184f,Z,.129f,.101f,ST_GRAPHITE,14);
                    disc(a+Z*z*.245f,Z,.103f,.034f,j==1?ST_BLOOD:ST_GLASS,16,1.32f);
                }
            }
        }
    }
    for(int i=-3;i<=3;i++){
        float z=i*17.731f+5.92f;
        for(int j=0;j<5;j++){
            float y=rnd(8.62f,11.82f),h=rnd(1.46f,3.1f);
            V a={-11,y,z+rnd(-1.93f,1.73f)},b={11,y+rnd(-1.02f,1.2f),z+rnd(-1.3f,1.2f)};
            V c=mixLinear(a,b,.34f)-Y*h,d=mixLinear(a,b,.66f)-Y*h;
            cord(a,c,d,b,rnd(.012f,.052f),ST_GRAPHITE,18,5);
            if(j==1)for(int l=0;l<16;l++){
                V pos=cubic(a,c,d,b,(l+.5f)/16);
                rod(pos,pos-Y*.21f,.024f,ST_GRAPHITE,5);
                orb(pos-Y*.21f,V{.071f,.131f,.071f},i%2?ST_BLOOD:ST_FIRE,8,.92f);
            }
        }
        if(abs(i)<2||i==3)continue;
        float h=i>0?21.97f:10.61f;
        V deck=V{0,h,z};
        box(deck,V{38,.781f,3.17f},ST_PANEL);
        for(int j=0;j<26;j++){
            V p=deck+X*(j-12.5f);
            box(p-Y*.42f,V{.153f,.145f,3.42f},ST_FINS);
            if(j%4==0)box(p-Y*.439f,V{.168f,.16f,2.99f},ST_TUBE,.224f);
        }
        for(float a:{-1.f,1.f}){
            V u=deck+X*a*5.35f-Y*.36f,v=deck+X*a*10.643f-Y*4.915f;
            beam(u,v,.67f,ST_CASING,Z,1.42f);
            for(int k=0;k<7;k++){
                V p=mixLinear(u,v,float(k+1)/8);
                box(p+Y*(.283f*k),V{.127f,.61f*(k+1),1.264f},ST_ALLOY);
            }
            beam(u+Z*.742f,v+Z*.742f,.103f,ST_TUBE,Z,.081f,.24f);
        }
        for(float s:{-1.f,1.f}){
            box(deck+Y*.874f+Z*1.47f*s,V{25,.92f,.15f},ST_GLASS);
            box(deck+Y*1.38f+Z*1.47f*s,V{25,.071f,.19f},ST_ALLOY);
            box(deck+Z*1.584f*s,V{25,.098f,.156f},i>0?ST_COLD:ST_BLOOD,.476f);
            for(int j=-10;j<=10;j++)box(deck+Y*.897f+Z*1.47f*s+X*float(j),V{.071f,1.19f,.22f},ST_ALLOY);
        }
    }
}
void build(int stage){
    Scope restore({});
    transport();koi(0);koi(1);koi(2);
    skyline(stage);streetFurniture();
}
void pose(const Shot&s,Poses&p){
    float t=s.time.x;
    float u=sat((t-6.43f)/1.06f);
    float dt=std::min(t,6.43f)+1.06f*(u-u*u*u+.5f*u*u*u*u)-6.96f;
    // The same displacement field as the umbrella. The load threshold changes
    // the release time; continuous acceleration avoids a jerk at detachment.
    float field=std::max(0.f,s.umbrella.y-4.33f);
    auto ascent=[&](float threshold,float susceptibility){
        float y=std::max(0.f,field-threshold);
        return susceptibility*y*y/(y+1.65f);
    };
    auto tumble=[](float y){return sqrtf(y+.67f)-.818535277f;};
    for(int i=0;i<28;i++){
        auto a=cars[i];
        float y=ascent(2.27f,a.lag);
        float motion=tumble(y);
        V pos=a.end+Z*(a.speed*dt)+Y*y;
        pos.x*=1-(i==15?.206f:.476f)*ease(0,31,y);pos.x+=.12f*motion;
        if(fabsf(a.end.z)<6)pos.z-=2.14f*sign(pos.z)*ease(0,7,y);
        p[CAR+i]=move(pos)*turn(Y,(a.speed<0?Pi:0)+.152f*motion)*turn(Z,.092f*motion*sign(a.speed))*turn(X,.087f*motion*sinf(i+.473f));
    }
    for(int i=0;i<18;i++){
        auto a=signs[i];
        float y=ascent(.563f,a.lag);
        float motion=tumble(y);
        V pos=a.end+Y*y;
        pos.x=(1-.45f*ease(0,45,y))*pos.x;
        float yaw=(i==9?-1.f:1.f)*.144f*motion*a.speed;
        p[ARROW+i]=move(pos)*turn(Y,yaw)*turn(Z,.132f*motion)*turn(X,.122f*motion);
        auto b=drones[i];
        y=ascent(0,b.lag);motion=tumble(y);
        pos=b.end+Y*(y+.135f*cosf(dt*2.84f+i))+Z*(b.speed*dt)+X*(.126f*motion);
        p[DRONE+i]=move(pos)*turn(Y,.45f*i+.192f*motion)*turn(X,-.24f*motion);
    }
    for(int i=0;i<3;i++){
        V pos=i==0?V{4.82f+dt*.279f,5.179f+.28f*cosf(dt*1.02f),10.49f+.17f*dt}:
            i==1?V{-4.37f-dt*.39f,4.25f+.35f*sinf(dt),-8.87f}:V{-4.56f-dt*.112f,9.29f+.346f*sinf(dt),19.78f};
        float a=i==0?Pi:0,scale=i==0?1.235f:i==1?1.12f:1.566f;
        p[KOI+i]=move(pos)*turn(Y,a+.21f*cosf(.81f*dt))*turn(Z,.122f*sinf(dt*1.02f)+.126f)
            *turn(X,.162f*cosf(dt+.83f))*Frame{X*scale,Y*scale,Z*scale,O};
    }
}
}
