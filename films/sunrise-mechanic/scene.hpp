#pragma once
#include "mesh.hpp"
#include "shared.h"
enum Bone {
    ROOT=0, TRAM=1, TRAM2, BODY, HEAD, COLLAR, JACKET, PELVIS, TROUSER_L, TROUSER_R,
    LEFT, RIGHT, L_FORE, R_FORE, PALM_L, PALM_R, WRENCH, HATCH, BAR, CELL, SPENT, 
    BAIL, NEEDLE, NEEDLE2, FLICK, PUPILS, LID, BROW, STACHE, ORRERY, SHIELD, COG=40, 
    FINGERS=70, WINGS=150, SPARKS=220, JOINTS=320
};
using Poses=std::array<Frame,JOINTS>;
enum Cut { DAWN, LANDING, BREATH, TOOLS, UNLOCK, INSTALL, BREAKER, POWER, WIDEN, OUTSIDE };
Cut edit(float t){
    if(t<10)return DAWN;
    if(t<11.625f)return LANDING;
    if(t<13)return BREATH;
    if(t<14.20833f)return TOOLS;
    if(t<16)return UNLOCK;
    if(t<18.5f)return INSTALL;
    if(t<19.625f)return BREAKER;
    if(t<21.25f)return POWER;
    if(t<27)return WIDEN;
    return OUTSIDE;
}
int stageFor(float t){
    auto c=edit(t);
    return c==DAWN?TOWN:c<=BREAKER?DECK:c==POWER?MACHINE:c==WIDEN?VAULT:ARK;
}
float luxAt(float t){
    if(t<10){
        auto dip=[&](float a,float b,float rise){
            return 1-.984f*ease(a,a+.086f,t)*(1-ease(b,b+.092f,t))+.185f*bell((t-rise)*11);};
        return (.385f+.615f*ease(-.2,5.4,t))*dip(6.07,6.38,6.55)*dip(7.06,7.52,7.68)*
               (1-ease(8.21f,8.38f,t))*(1+.14f*bell((t-8.188f)*14));
    }
    return ease(21.36f,21.94f,t)+.66f*bell((t-21.96f)*5);
}
void decal(V p,V x,V y,int id,float tone=1){Scope k({});channel=id;panel(p,x,y,LOGO,tone);}
