#pragma once
#include "tools.hpp"
namespace scaffold {
using namespace action;
void flange(V p,V a,float r,int m,int n=8){
    disc(p,a,r*1.366f,r*.37f,m,24);
    disc(p-a*.22f*r,a,r*1.371f,r*.12f,IRON,24);
    disc(p+a*.238f*r,a,r*1.371f,r*.073f,NICKEL,24);
    fasteners(p+a*.283f*r,a,r*1.177f,n,r*.088f,BRASS);
}
void rail(V a,V b,int count,float height=.99f){
    V up=Y*height;
    rod(a+up,b+up,.033f,WARNING,10);
    rod(a+up*.5f,b+up*.5f,.018f,IRON,9);
    beam(a+Y*.076f,b+Y*.076f,.05f,STRIPE,Y,.147f);
    for(int j=0;j<=count;j++){
        V p=mixLinear(a,b,float(j)/count);
        rod(p,p+up,.031f,CHIP,10);
        disc(p+up*.53f,Y,.034f,.162f,WARNING,10);
        disc(p+Y*.038f,Y,.079f,.088f,IRON,10);
        disc(p+up-Y*.015f,Y,.042f,.098f,IRON,10);
        if(j%3==0){
            disc(p+up+Y*.038f,Y,.058f,.048f,STEEL,10);
            disc(p+up+Y*.074f,Y,.039f,.043f,WARM,12);
        }
    }
}
void deck(){
    float front=1.625f,back=-1.41f;
    seed=56;
    // Deck plates are bolted to two opposing cantilever trusses.
    for(int i=-3;i<15;i++){
        for(int j=0;j<3;j++){
            V p=V{i+.5f,-.059f,j-.894f};
            int mat=i%3==0||j==1?PANEL:MESH;
            rounded(p,V{.99f,.092f,.98f},.012f,mat,rnd(.6f,1.18f),1);
            for(float x:{-.433f,.433f})for(float z:{-.435f,.435f})bolt(p+V{x,.046f,z},Y,.018f,IRON);
            if(j!=1){
                box(p+V{0,.049f,.399f*(j-1)},V{.981f,.003f,.064f},WARNING,.857f);
                box(p+V{0,.049f,.297f*(j-1)},V{.981f,.003f,.015f},IVORY,.684f);
            }
        }
        for(float z:{front,back}){
            V p=V{float(i),-.093f,z};
            box(p+X*.5f,V{1,.158f,.131f},CHIP);
            box(p+X*.5f-Y*.502f,V{1,.118f,.105f},IRON);
            box(p+X*.5f-Y*.625f,V{1,.081f,.165f},STEEL);
            for(float k:{0.f,.49f}){
                V a=p+X*k;
                beam(a-Y*.033f,a+X*.48f-Y*.515f,.064f,STEEL,Z);
                beam(a+X*.48f-Y*.041f,a-Y*.511f,.054f,RUST,Z);
            }
            box(p-Y*.28f,V{.117f,.63f,.152f},IRON);
            if(z>0){
                bolt(p+Z*.081f,Z,.033f,BRASS);
                bolt(p-Y*.54f+Z*.081f,Z,.026f,STEEL);
                if(i%2==0)box(p+X*.5f+Z*.082f,V{.394f,.04f,.023f},COOL,.49f);
            }
        }
        box(V{float(i),-.242f,.108f},V{.113f,.24f,3.06f},IRON);
    }
    for(int i=0;i<4;i++){
        V a=V{-2.924f,-.309f,.972f-.378f*i};
        rod(a,a+X*18,.119f,i==0?COPPER:STEEL,16);
        for(int j=0;j<9;j++)disc(a+X*(j*2.f+.3f),X,.146f,.107f,BRASS,14);
    }
    for(int i=0;i<4;i++){
        V a={-2.84f,-.616f,1.57f-.036f*i};
        cord(a,V{-1.8f,-1.822f-.28f*i,1.44f},V{1.8f,-2.133f-.18f*i,1.46f},V{3.31f,-.52f,.965f},i==0?.035f:.018f,i==1?COPPER:WIRE,36,6);
    }
    rail(V{-2.953f,0,back},V{14.99f,0,back},15);
    rail(V{-2.96f,0,back},V{-2.96f,0,front},3);
    rail(V{-2.96f,0,front},V{-1.68f,0,front},1);
    rail(V{1.53f,0,front},V{14.99f,0,front},12);
    // The gap at the lift landing has a breakaway chain below the eyeline.
    for(int i=0;i<37;i++){
        float v=float(i)/36;
        V c=V{mixLinear(-1.66f,1.53f,v),.52f-.318f*4*v*(1-v),front};
        torus(c,i%2?Y:Z,.052f,.0075f,BRASS,12,5);
    }
    for(int j=0;j<2;j++){
        V a=V{-2.71f,-.55f,1.221f-2.23f*j};
        V b=V{4.3f,-5.67f,a.z};
        beam(a,b,.248f,IRON,Z,.138f);
        beam(a-Y*.18f,b-Y*.18f,.13f,RUST,Z,.07f);
        for(int i=1;i<=5;i++){
            V p=mixLinear(a,b,float(i)/6);
            rod(p,V{p.x,-.24f,p.z},.051f,STEEL,8);
            beam(p,V{p.x+1.16f,-.35f,p.z},.115f,IRON,Z,.084f);
        }
    }
}
void cabinetStand(){
    V p=V{.056f,.433f,-.225f};
    rounded(p,V{.642f,.896f,.314f},.03f,ENAMEL);
    for(int i:{1,-1}){
        V a=p+X*i*.322f;
        rod(a-Y*.41f,a+Y*.435f,.065f,STEEL,18);
        flange(a+Y*.193f,Y,.067f,BRASS);
        flange(a-Y*.292f,Y,.067f,IRON);
    }
    for(int i=0;i<8;i++)rounded(p+V{0,.27f-i*.037f,.157f},V{.382f,.024f,.028f},.011f,IRON);
    rounded(p-Y*.389f,V{.892f,.093f,.629f},.023f,IRON);
    for(int i=0;i<6;i++){
        V a=V{.558f,1.069f+i*.111f,-.261f};
        disc(a,X,.050f,.104f,BRASS,16);
        cord(a,a+X*(.823f+.194f*i),V{.361f+.18f*i,.05f,-.512f},V{2.98f,.148f+.088f*i,-.507f},.033f,i%2?WIRE:COPPER,38,9);
    }
    for(int j=0;j<3;j++){
        V a=V{-.186f+j*.258f,1.386f,-.38f};
        cord(a,a-Z*.561f+Y*.23f,V{-.052f,.053f,-.837f},V{.62f,.12f,-.831f+j*.07f},.063f,IRON,27,10);
    }
    disc(V{.341f,1.791f,-.25f},Y,.081f,.064f,IRON);
    disc(V{.341f,1.872f,-.25f},Y,.065f,.125f,RUBY,24);
    disc(V{.341f,1.948f,-.25f},Y,.078f,.033f,IRON);
    for(int j=0;j<6;j++){
        V p=V{.341f,1.85f,-.25f}+az(T*j/6)*.068f;
        rod(p-Y*.051f,p+Y*.1f,.0061f,BRASS,7);
    }
}
const V bulb=V{-.895f,2.71f,-.167f};
void lamp(){
    V stem=V{-2.819f,0,.533f};
    rod(stem,stem+Y*3.196f,.056f,STEEL,18);
    for(float h:{.073f,.84f,1.985f,2.84f,3.13f})flange(stem+Y*h,Y,.064f,BRASS);
    V a=stem+Y*3.186f,b=bulb+Y*.413f;
    rod(a,b,.049f,IRON,16);rod(a-Y*.433f,mixLinear(a,b,.58f),.024f,STEEL);
    cord(a,a-Y*.583f,b-Y*.376f,b,.013f,WIRE);
    rod(b,bulb,.058f,BRASS,16);
    disc(b,Y,.077f,.066f,STEEL,20);
    V p=bulb;
    orb(p,V{.093f,.127f,.093f},LAMP,24);
    rod(p+Y*.049f,p+Y*.228f,.296f,ENAMEL,36,1,.078f,false);
    disc(p+Y*.048f,Y,.274f,.023f,LAMP,32);
    torus(p+Y*.049f,Y,.286f,.0187f,BRASS,36);
    torus(p-Y*.051f,Y,.141f,.0065f,IRON,26);
    for(int i=0;i<8;i++)rod(p-Y*.104f+az(T*i/8)*.071f,p+Y*.046f+az(T*i/8)*.206f,.005f,IRON,5);
    for(int i=0;i<6;i++){
        V a=V{3.181f,3.19f+.16f*i,-.708f};
        cord(a,a+X*3-Y*(.71f+.33f*i),a+X*34+Y*7.37f,Z*(-1.714f-i*.59f)+X*51.23f+Y*(26.811f+.13f*i),i%2?.033f:.014f,i%3?WIRE:COPPER,52,7);
    }
}
}
