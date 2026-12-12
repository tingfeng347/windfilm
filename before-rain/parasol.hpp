#pragma once
namespace prop {
constexpr int ribs=12;
V shell(float i,float u){
    float a=T*i/ribs;
    float s=sq(sinf(i*Pi)),r=u*(.638f-.021f*s);
    return az(a)*r-Y*(.313f*sq(u)-.011f*s*u+.006f*u+.012f*sq(u)*sq(1-u)*s);
}
void build(int stage){
    Scope base({},PARASOL);
    rod(-Y*.9f,Y*.052f,.0085f,SHAFT,32);
    lathe(O,Y,{{0,-.046f},{.018f,-.046f},{.022f,-.038f},{.022f,.007f},{.014f,.023f},{.01f,.046f},{0,.05f}},CARBON,40);
    for(int i=0;i<7;i++)disc(Y*(.01f+i*.003f),Y,.022f-.0014f*i,.0016f,i==1?AMBER:STAY,32);
    disc(Y*.048f,Y,.0102f,.011f,BEACON);
    orb(Y*.053f,V{.01f,.005f,.01f},AMBER,20);
    for(int i=0;i<48;i++){
        auto r=az(T*i/48);beam(r*.022f-Y*.01f,r*.021f-Y*.038f,.0017f,STAY);
    }
    for(float h:{.275f,.608f,.724f}){
        lathe(-Y*h,Y,{{.008f,-.045f},{.015f,-.038f},{.015f,.012f},{.021f,.015f},{.021f,.024f},{.008f,.032f}},CARBON,32);
        for(int j=0;j<4;j++)disc(-Y*(h+j*.006f),Y,.0156f,.002f,j==1?AMBER:STAY,24);
        disc(-Y*(h-.022f),Y,.021f,.005f,GUIDE,24);
    }
    rod(-Y*.72f,-Y*.925f,.0155f,LACQUER,32,1,.018f);
    for(int i=0;i<25;i++){
        float h=.74f+i*.0064f;
        torus(-Y*h,Y,.0162f+.00009f*i,.0013f,(i%9==0)?AMBER:ENAMEL,32,6);
    }
    strand(48,22,[](float u){return V{.059f*(1-cosf(Pi*u)),-.922f-.059f*sinf(Pi*u),0};},
        [](float u){return .018f+.003f*sinf(Pi*u);},LACQUER);
    V hook=V{.118f,-.924f,0};
    rod(hook,hook+.055f*Y,.018f,LACQUER,28);
    disc(hook+.047f*Y,Y,.0184f,.009f,AMBER);
    orb(hook+.053f*Y,V{.018f,.014f,.018f},ENAMEL,24);
    for(int i=0;i<ribs;i++){
        V a=az(T*i/ribs),b=cross(Y,a);
        auto rib=[&](float u){return shell(i,u)-Y*.004f;};
        strand(44,8,rib,[](float u){return .0036f-.0014f*u;},CARBON);
        strand(38,6,[&](float u){return shell(i,u)-Y*.0008f;},[](float u){return .00096f*(1.f-.4f*u);},STAY);
        V fast=rib(.59f);
        for(int k:{-1,1}){
            V off=b*(k*.0025f);
            beam(-Y*.257f+off,fast+off,.0024f,STAY,b,.004f);
        }
        rod(fast,-Y*.256f,.00165f,CABLE,7);
        rod(-Y*.26f+(fast+Y*.26f)*.73f,rib(.36f),.00158f,SHAFT,8);
        for(float u:{.16f,.359f,.59f,.81f,.968f}){
            auto p=rib(u),d=norm(rib(u+.001f)-p);
            disc(p,d,.0046f,.015f,STAY,12);
            disc(p,d,.0048f,.0046f,AMBER,12);
            if(u==.59f){disc(p,b,.0062f,.015f,CARBON,16);bolt(p+b*.008f,b,.003f,SHAFT);}
        }
        V tip=shell(i,1),D=norm(a-Y*.59f);
        rod(tip-D*.033f,tip+D*.001f,.0067f,CARBON,24);
        for(int j=0;j<6;j++)disc(tip-D*(.028f-.0044f*j),D,.007f,.00126f,j==4?GUIDE:AMBER,24);
        ball(tip+D*.004f,.0072f,AMBER,24);
        ball(tip+D*.009f,.0058f,BEACON,22);
        auto edge=[&](float v){return shell(i+v,1);};
        strand(36,10,edge,[](float){return .0044f;},ENAMEL);
        strand(36,7,[&](float v){return edge(v)+az(T*(i+v)/ribs)*.0038f;},[](float){return .00143f;},GUIDE);
        strand(36,6,[&](float v){return edge(v)-Y*.0039f;},[](float){return .0012f;},STAY);
        strand(36,6,[&](float v){return shell(i+v,.978f);},[](float){return .0011f;},AMBER,.89f);
        if(stage==CLOSE){
            for(int k=0;k<57;k++){
                float u=(k+.22f)/57;rod(shell(i+u,.991f),shell(i+u+.009f,.991f),.00032f,STAY,5);
            }
        }
    }
}
void glass(int stage){
    Scope base({},PARASOL);
    for(int i=0;i<ribs;i++){
        channel=i;
        patch(26,49,[&](float u,float v){return shell(i+u,v);},FILM,1,-1);
    }
    if(stage==CLOSE||stage==ORBIT){
        Scope bead({},PEARL);channel=0;
        orb(O,V{.0098f,.0102f,.0098f},DRIP,68);
    }
}
void pose(const Shot&s,Poses&p){
    float t=s.time.x;
    p[PARASOL]=parasol(t);
    float v=.56f+.44f*ease(6,6.35f,t);
    float wave=1+.36f*bell((t-6.35f)*9)+.087f*sinf(t*33.f)*expf(-4*std::max(0.f,t-6.28f));
    p[PEARL]={X*v/sqrtf(wave),Y*v*wave,Z*v/sqrtf(wave),beadAt(t)};
}
}
