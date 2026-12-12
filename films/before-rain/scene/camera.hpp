#pragma once
#include "scene.hpp"
#include "finale.hpp"
// The wind runs down the street. The inverted field takes over in stages.
float lift(float t){
    float a=std::max(t-15.25f,0.f);
    return t<17 ? 1.25f*a*a-.035f*a*a*a : 4.28f*expf(.820f*(t-17))-.63945f;
}
Frame parasol(float t){
    float a=lift(t),u=ease(15.28f,17.3f,t),d=sqrtf(a);
    float v=1-ease(4.12f,5.84f,t),w=(1-ease(-3.f,5.87f,t));
    V c=V{v*(.36f*sinf(1.58f*t)-.48f*w),.696f,-(5.79f-t)*v*1.28f};
    c+=V{.22f*d+.13f*sinf(t*3)*u,a,.086f*d+.0084f*a};
    float wave=v*(.045f*sinf(3.61f*t)+.019f*cosf(7.91f*t));
    float axis=.81f+wave-u*(.81f-.27f*sinf(1.66f*t));
    float roll=.42f+v*(.24f*sinf(t*2.01f)-.59f*w)+.57f*logf(1+a);
    float spin=.28f*u*sinf(t*2.08f)+v*(.38f*sinf(2.4f*t)+2.85f*w)+1.06f*sqrtf(d+.01f)-.106f;
    Frame F=turn(Y,roll)*turn(X,axis)*turn(Y,spin);
    float ground=0;
    for(int i=0;i<12;i++)ground=std::max(ground,-F(az(T*i/12)*.645f-Y*.321f).y);
    for(int i=0;i<=24;i++)ground=std::max(ground,-F(V{.059f*(1-cosf(Pi*i/24)),-.922f-.059f*sinf(Pi*i/24),0}).y+.009f);
    c.y+=.005f+(1-u)*(ground-.696f);
    return move(c)*F;
}
V tipOf(Frame f){return f(V{-.646f,-.321f,0});}
V beadAt(float t){
    float fall=ease(6.24f,6.85f,t);
    return tipOf(parasol(std::min(t,12.f)))-Y*(.0096f+.056f*fall)+V{.006f*fall,.19f*sq(std::max(0.f,t-13.2f)),.002f};
}
Shot camera(float t,int w,int h,float jx,float jy,float ax,float ay){
    int stage=stageFor(t);
    if(stage==RING)return finale::camera(t,w,h,jx,jy,ax,ay);
    float lens=.64f,roll=0,near=.01f,focus=1,iris=0,shake=.0012f,blur=0;
    Frame F=parasol(t);
    V eye=Z,at=O,can=F.o,pearl=beadAt(t);
    if(stage==STREET){
        float u=t/6,k=ease(.01f,6.61f,t);
        eye=can+V{1.22f-2.11f*k,.144f+.341f*k+.017f*sinf(3.81f*t)-can.y,-3.54f+1.21f*k};
        at=can+V{-.29f+.54f*k,.203f-.36f*k,.03f};
        lens=.699f-.14f*u;roll=.006f*cosf(t*1.84f)-.026f;iris=.006f;blur=.011f;
    }else if(stage==CLOSE){
        float u=(t-6)*.2f,k=ease(6,10.9f,t);
        V tip=tipOf(F);
        eye=tip+V{-.245f+.195f*k,-.087f-.021f*sinf(t*1.48f),-.302f+.089f*k};
        at=mixLinear(tip,pearl,.59f+.373f*ease(6.33f,8.71f,t))+V{-.025f+.028f*k,.0001f,0};
        lens=.249f-.043f*k;iris=.00075f;blur=.0062f;near=.005f;shake=.00031f;
        roll=.12f-.19f*u;
    }else if(stage==ORBIT){
        float u=(t-11)/6,k=u*u*(3-2*u),rise=ease(14.95f,17,t);
        float a=Pi*(.35f*u+.65f*k),r=1.94f+.91f*ease(10.96f,14.66f,t)-.8f*rise;
        eye=az(a)*r+Y*(.762f-.46f*ease(10.83f,14.45f,t)+.63f*rise+.51f*lift(t));
        at=V{.084f*rise,.457f+.143f*k+lift(t)*.88f,-.116f};
        lens=.54f+.108f*ease(10.7f,14.51f,t)+.03f*rise;roll=-.035f+.093f*sinf(u*4.3f);
        iris=.0046f;blur=.014f;
        // Land on the exact incoming camera at frame 408, with matched velocity.
        float blend=ease(15.85f,17,t);
        float dt=t-17;
        eye=mixLinear(eye,can+V{.66f*sinf(1.71f*dt)-.6f,-2.55f*cosf(.93f),-2.55f*sinf(.93f)},blend);
        at=mixLinear(at,can+V{.045f,.109f*sinf(dt*1.71f)-.418f,0},blend);
        lens=mixLinear(lens,.641f,blend);roll=mixLinear(roll,.12f*sinf(1.73f*dt),blend);
        iris=mixLinear(iris,.003f,blend);blur=mixLinear(blur,.0055f,blend);shake=mixLinear(shake,.0021f,blend);
    }else{
        float u=t-17,a=ease(17.48f,20.01f,t),b=ease(20.08f,22.94f,t);
        float pitch=.93f+1.65f*a-2.19f*b;
        float r=2.55f+2.49f*a-2.19f*b;
        eye=can+V{.66f*sinf(1.71f*u)-.6f*(1-a),-r*cosf(pitch),-r*sinf(pitch)};
        eye.x-=.55f*ease(20.9f,22.5f,t);
        at=can+V{.045f,.109f*sinf(u*1.71f)-.418f,0};
        lens=.641f+.096f*a-.19f*b;roll=.12f*sinf(1.73f*u)-.16f*b;shake=.0021f;
        iris=.003f;blur=.0055f;
    }
    V dir=norm(at-eye);
    focus=dot(can-F.y*.27f-eye,dir);
    if(stage==CLOSE)focus=dot(mixLinear(tipOf(F),pearl,.61f+.39f*ease(6.16f,6.93f,t))-eye,dir);
    dir=norm(dir+shake*V{sinf(12*t)+.26f*sinf(32*t),cosf(9*t)+.24f*sinf(37*t),.33f});
    V side=norm(cross(dir,Y)),up=cross(side,dir);
    side=cosf(roll)*side+sinf(roll)*up;up=norm(cross(side,dir));
    V offset=iris*(side*ax+up*ay);
    return {q(eye+offset,lens),q(side,float(h)/w),q(up,near),q(dir,focus),q(F.y),q(F.x),q(F.z),q(tipOf(F)),
            {float(w),float(h),jx-ax*iris*w/(2*lens*focus),jy+ay*iris*w/(2*lens*focus)},
            {t,float(int(t*24)),0,0},{},{float(stage),blur,0,0},q(O,lift(t)),q(can),q(pearl)};
}
