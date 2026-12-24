#pragma once
#include "caretaker.hpp"
namespace caretaker {
// Heavy canvas with tailoring at the shoulder and compression folds above the belt.
V coat(float a,float y,float r=0){
    float v=ramp(.769f,1.45f,y);
    float s=1-.19f*ease(1.15f,1.41f,y)-.06f*ease(1.12f,.89f,y)+.153f*bell((y-.981f)*14);
    float band=bell((y-.915f)*33);
    float fold1=cosf(89*y+3*sinf(2*a+5*y)+.52f*sinf(7*a+y));
    float fold2=sinf(9*a+6*y)+.63f*sinf(15*a-4.31f*y);
    float delta=.0067f*fold1*bell((y-1.012f)*10)+.004f*fold2+.0015f*sinf(27*a+18*y);
    float x=.223f-.056f*band+.019f*bell((y-1.315f)*9)-.122f*ease(1.337f,1.451f,y);
    float z=.153f*s-.011f*band;
    x+=.043f*bell((y-1.055f)*8);
    return V{(x+delta+r)*powS(sinf(a),.89f),y+.0029f*fold2, (z+delta+r)*powS(cosf(a),.944f)-.042f*v};
}
void belt(){
    for(float sy:{-.036f,.036f,0.f}){
        patch(76,4,[&](float u,float v){float a=u*T;
            return az(a)*V{sy==0?.245f:.246f,.1f,.166f}+Y*(.91f+sy+(v-.5f)*(sy==0?.072f:.007f))-Z*.005f;
        },sy==0?LEATHER:INK,1,1,true);
    }
    rounded(V{0,.91f,.169f},V{.107f,.073f,.024f},.008f,BRASS);
    rounded(V{0,.91f,.182f},V{.078f,.053f,.012f},.004f,INK);
    for(float k:{-1.f,1.f}){
        for(int j=0;j<4;j++){
            float a=k*(.44f+.67f*j);
            V q=az(a)*V{.242f,1,.169f}+Y*.907f;
            Scope g(move(q)*turn(Y,a));
            if(j==2||j==0){
                rounded(-Y*.052f,V{.113f,.153f,.073f},.015f,LEATHER);
                rounded(Z*.0402f-Y*.011f,V{.115f,.06f,.014f},.006f,GLOVE);
                bolt(Z*.048f-Y*.021f,Z,.0078f,BRASS);
            }else{
                rounded(O,V{.042f,.087f,.024f},.006f,DENIM);
                bolt(Z*.014f+Y*.027f,Z,.006f,BRASS);
            }
        }
    }
}
void jacket(){
    Scope style({},BODY);
    patch(98,108,[&](float u,float v){return coat(T*u,.76f+.69f*v);},SUIT,1,1,true);
    auto seam=[&](float y,float w,int m,float extra){
        patch(112,6,[&](float u,float v){return coat(T*u,y+w*(v-.5f),extra);},m,1,1,true);
    };
    seam(1.193f,.059f,DENIM,.003f);seam(1.193f,.035f,REFLECT,.005f);
    seam(.81f,.018f,LEMON,.003f);seam(.786f,.021f,SEAM,.0024f);
    for(float a:{-.027f,.027f,1.39f,-1.39f,2.21f,-2.21f}){
        strand(44,6,[&](float u){return coat(a,.79f+.616f*u,.004f);},[](float){return .0043f;},SEAM);
    }
    for(int j=0;j<78;j++){
        V p=coat(0,.88f+j*.0065f,.008f);
        box(p,V{.013f,.003f,.009f},STEEL);
    }
    for(float k:{-1.f,1.f}){
        Scope patchplace(turn(Y,.30f*k,V{.094f*k,1.262f,.112f}));
        rounded(V{k*.094f,1.253f,.112f},V{.124f,.098f,.031f},.009f,SUIT,.86f);
        rounded(V{k*.094f,1.287f,.131f},V{.123f,.044f,.012f},.005f,LEMON);
        disc(V{k*.094f,1.278f,.141f},Z,.008f,.005f,BRASS,10);
    }
    // Curved stencilled back patch seen when the lens pulls away.
    {
        Scope back({},BODY);
        channel=0;
        patch(40,20,[&](float u,float v){return coat(Pi+(u-.5f)*1.26f,.941f+v*.226f,.009f);},LOGO,-.8f);
        channel=2;
        patch(40,16,[&](float u,float v){return coat(Pi+(u-.5f)*.813f,1.226f+v*.087f,.009f);},LOGO,-.86f);
    }
    // Neck seal and rolled collar.
    rod(V{0,1.32f,-.03f},V{0,1.55f,.012f},.097f,KNIT,32,1,.082f);
    patch(76,33,[&](float u,float v){
        float a=u*T;
        V e=az(a);
        float h=1.301f+v*(.145f-.057f*e.z)+.049f*(1-v)*std::max(0.f,-e.z);
        float w=.158f-.048f*v-.018f*(1-v)*std::max(0.f,-e.z)+.0045f*sinf(7*a+v*8)+.01f*cosf(14*v+cosf(a*3.5f));
        return V{0,h,-.037f}+e*w;
    },LEMON,.88f,1,true);
    for(int i=0;i<4;i++){
        float r=.123f+i*.0031f;
        strand(68,11,[&](float t){
            V a=az(t*T);
            return V{0,1.398f-.048f*a.z+.023f*i,-.030f}+a*r;
        },[&](float t){return .027f+.003f*sinf(27*t+i);},i==0?SEAM:DENIM,.91f);
    }
    belt();
}
void legs(){
    for(float k:{-1.f,1.f}){
        Scope lower({},k>0?TROUSER_L:TROUSER_R);
        V a=V{k*.12f,.826f,-.012f},b=V{k*.152f,.445f,.004f},c=V{k*.179f,.168f,k*.087f-.059f};
        for(int j=0;j<2;j++){
            V u=j==0?a:b,v=j==0?b:c;
            patch(48,38,[&](float x,float t){
                float ang=T*x;
                float w=.111f-.018f*(t+j)+.011f*bell((t-.92f)*11)+.005f*sinf(t*38+ang*2)+.003f*sinf(8*ang+t*8);
                return mixLinear(u,v,1.16f*t-.085f)+az(ang)*V{w,w,w*1.09f};
            },j==0?DENIM:WOOL,.88f,-1,true);
        }
        rounded(b+Z*.08f,V{.15f,.181f,.087f},.033f,LEATHER);
        rounded(b+Z*.122f,V{.113f,.13f,.026f},.012f,RUBBER);
        rounded(a+V{.093f*k,-.155f,0},V{.046f,.164f,.159f},.015f,WOOL);
        Scope boot(move(c-Y*c.y)*turn(Y,k*.17f));
        rod(Y*.022f,Y*.291f,.084f,BOOT,22,1,.088f);
        disc(Y*.267f,Y,.094f,.032f,WARNING,22);
        disc(Y*.241f,Y,.096f,.021f,LEATHER,22);
        rounded(V{0,.085f,.056f},V{.184f,.113f,.325f},.054f,BOOT,.81f,4);
        rounded(V{0,.034f,.055f},V{.193f,.049f,.338f},.018f,RUBBER);
        for(int i=0;i<8;i++)box(V{0,.012f,-.072f+.038f*i},V{.183f,.021f,.028f},INK);
        for(int i=0;i<4;i++){
            rod(V{-.066f,.136f+i*.015f,.133f-.011f*i},V{.066f,.136f+i*.015f,.119f-.011f*i},.006f,INK,7);
        }
    }
}
void sleeve(int part,float length,bool lower,int side){
    Scope band({},part);
    auto cloth=[&](float a,float v,float delta){
        float pulse=.5f+.5f*cosf(8.42f*v+.78f*sinf(4*a));
        float fold=.0048f*sinf(37*v+.83f*sinf(2*a+v*4)+1.3f*sinf(a*5-2*v))+.0031f*cosf(a*7+v*4.7f);
        float w=(lower?.081f:.1f)-.022f*v+fold+.008f*pulse;
        if(lower)w-=.018f*ease(.72f,.97f,v);
        else w*=.18f+.82f*sqrtf(1-sq(1-ramp(-.231f,.142f,v)));
        float h=length*v;
        return radial(a)*(w+delta)+Z*h;
    };
    if(lower)ball(O,.084f,SUIT,24);
    else ball(O,.096f,SUIT,20);
    float start=lower?-.093f:-.231f;
    patch(52,59,[&](float u,float v){return cloth(u*T,mixLinear(start,1.046f,v),0);},SUIT,.986f,1,true);
    auto stripe=[&](float b,float w,int m,float dx){
        patch(52,8,[&](float u,float v){return cloth(u*T,b+w*(v-.5f),dx);},m,1,1,true);
    };
    stripe(lower?.621f:.68f,.186f,DENIM,.003f);stripe(lower?.621f:.68f,.109f,REFLECT,.006f);
    stripe(.915f,.031f,SEAM,.003f);
    for(float a:{0.f,Pi})strand(40,5,[&](float u){return cloth(a,u,.0029f);},[](float){return .0023f;},SEAM);
    if(!lower){
        float a=side>0?0:Pi;
        for(int j=0;j<2;j++){
            if(j)channel=0;
            patch(21,16,[&](float u,float v){return cloth(a+(u-.5f)*1.1f,.164f+.31f*v,.004f+j*.002f);},j?LOGO:DENIM);
        }
    }else{
        disc(Z*(length*.93f),Z,.06f,.053f,KNIT,26);ball(Z*length,.057f,LEATHER,24);
        for(int i=0;i<21;i++){
            V p=radial(T*i/21)*.058f;
            rod(p+Z*(length-.058f),p+Z*(length+.001f),.0031f,LEATHER,5);
        }
        disc(Z*(length-.034f),Z,.064f,.027f,LEATHER,28);
    }
}
}
