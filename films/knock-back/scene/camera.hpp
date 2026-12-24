#pragma once
#include "mesh.hpp"
#include "beats.h"
#include "shared.h"
constexpr int bones=64;
struct Poses {Frame f[bones];};
constexpr float stop=5.61f, speed=.925f;
const V tracePt{.657f,0,.286f};
inline float stride(float t) {
    float u=t-stop;
    constexpr float half=.34f;
    return speed*(u<-half?u:u<half?-sq(u-half)/(4*half):0.f);
}
inline float kneel(float t){return ease(6.06f,7.83f,t)*(1-ease(15.94f,18.28f,t));}
inline float listen(float t){return ease(5.27f,6.22f,t)*(1-ease(19.f,23.f,t)*.72f);}
inline float hitAge(float f,int first,int k){return f-(first+(k?GAP_ONE:0)+(k==2?GAP_TWO:0));}
// A slow lift followed by acceleration into contact, then a shorter recoil.
inline float liftHand(float f,int first){
    float h=1;
    for(int i=0;i<3;i++){
        float a=hitAge(f,first,i);
        float down=1-sq(sat(1+a/(i==2?8.8f:5.3f)));
        float up=ease(.45f,i==2?18.f:6.8f,a);
        h=std::min(h,a<0?down:up);
    }
    return h;
}
inline float shock(float f,int first,float decay){
    float a=0;
    for(int i=0;i<3;i++){
        float d=hitAge(f,first,i);
        if(d>=0)a+=(i==2?1.7f:1.f)*expf(-d/decay);
    }
    return a;
}
inline Shot camera(float ft,int width,int height,float jx,float jy,float ax,float ay){
    float t=ft/FPS;
    float walk=stride(t),k=kneel(t),glance=listen(t);
    int take=t<5?HORIZON:t<10?LISTEN:t<17?BENEATH:t<24?ASCENT:ANSWER;
    V eye=Z,at=O;
    float lens=.7f,roll=0,near=.032f,focus=0,stopRadius=0,defocus=0,shake=0;
    float blue=ease(5.25f,6.35f,t)*(1-ease(9.41f,10.48f,t));
    float glow=ease(12.92f,16.8f,t);
    float hit=shock(ft,HUMAN_CALL,3.6f),echo=shock(ft,OCEAN_CALL,4.5f);
    float lift=liftHand(ft,HUMAN_CALL),finger=liftHand(ft,OCEAN_CALL);
    float arrival=ease(23.76f,27.64f,t);
    V lure=tracePt+V{.163f+.016f*sinf(t*2),-.54f-6.4f*sq(1-glow)-ease(17,23,t)*3,-.106f+.018f*sinf(t*1.83f)};
    if(take==HORIZON){
        float f=t*.2f;
        eye={-13.65f+6.84f*f,2.91f-1.52f*f+.15f*sinf(4.3f*f),38.9f-14.38f*f};
        at=eye+V{.017f-.034f*f,.063f+.008f*f,-1.f};
        lens=.944f-.061f*f; focus=eye.z; near=.12f;
        roll=.012f-.015f*f;stopRadius=.006f;defocus=.009f;
    }else if(take==LISTEN){
        float f=(t-5)*.2f, follow=ease(5.93f,7.88f,t),push=ease(7.46f,10.2f,t);
        float lower=ease(5.31f,6.86f,t);
        eye={.514f-.13f*lower-.262f*follow-.09f*push+walk*.69f,1.f+.42f*lower-.468f*follow-.339f*push,3.04f-.435f*follow-.835f*push};
        at={.417f-.032f*follow+.177f*push+walk*.5f,.961f-.04f*lower-.352f*follow-.292f*push,.013f+.151f*follow+.026f*push};
        lens=.939f-.19f*follow-.142f*push;
        roll=-.016f+.032f*lower-.046f*follow;
        V roi=mixLinear(V{walk+.1f,1.65f,.126f},V{.592f,.26f,.246f},ease(6.23f,8.24f,t));
        focus=dot(roi-eye,norm(at-eye));stopRadius=.0064f; defocus=.012f;
        shake=.00038f+hit*.00125f;near=.016f;
    }else if(take==BENEATH){
        float f=(t-10)/7, u=ease(10,17.91f,t);
        eye=tracePt+V{.349f-.334f*f,.424f-.132f*u,.54f-.21f*f};
        at=tracePt+V{.104f+.085f*f,-.012f-.079f*f,-.065f-.04f*u};
        lens=.792f-.159f*f;
        focus=len(at-eye)+.016f+.24f*ease(12.62f,15.53f,t);
        near=.003f;roll=-.093f+.125f*f;stopRadius=.0016f;defocus=.0037f-.0029f*ease(13.2f,16.8f,t);
    }else if(take==ASCENT){
        float f=(t-17)/7, a=f*f*(3-2*f);
        float d=4.83f*expf((.32f*f+.68f*(1-powf(1-f,2.36f)*(1.f+2.36f*f)))*3.963f);
        float turn=.33f-.25f*a;
        float el=.84f+.582f*ease(0, .81f,f);
        at={.28f+.055f*d*a,.26f*(1-a),.14f-.011f*d*a};
        eye=at+V{sinf(turn)*cosf(el),sinf(el),cosf(turn)*cosf(el)}*d;
        lens=.663f+.219f*a;focus=d;near=.072f;
        roll=-.079f+.177f*a;
    }else{
        float f=(t-24)/5.68f, glide=ease(25.34f,30.41f,t);
        float d=63.f-43.3f*glide;
        float el=1.042f-.466f*glide;
        float a=-.18f+.33f*glide;
        at={d*(.313f-.092f*glide),-2.5f+1.9f*glide,1.4f+1.55f*f-2.3f*glide};
        eye=at+V{sinf(a)*cosf(el),sinf(el),cosf(a)*cosf(el)}*d;
        lens=.742f-.079f*glide;focus=d;near=.086f;
        shake=echo*.0035f;roll=-.047f+.104f*glide;
    }
    V dir=norm(norm(at-eye)+shake*V{.73f*sinf(23*t),cosf(39*t)+.23f*sinf(7*t),.13f*sinf(15*t)});
    V right=norm(cross(dir,Y)),up=cross(right,dir);
    if(take==BENEATH){
        // Survey the last metres of the photophore's approach along a refracted sightline.
        float u=ease(12.6f,16.94f,t);
        V r=norm(dir+right*(.055f+.104f*(1-u)+.016f*sinf(t*2.2f))+up*(.014f-.078f*(1-u)+.011f*sinf(t*2)));
        V origin=eye-r*(eye.y/r.y);
        V ray=r*.762f;ray.y=-sqrtf(1-ray.x*ray.x-ray.z*ray.z);
        lure=origin-ray*((.588f+5.21f*sq(1-u))/ray.y);
    }
    right=cosf(roll)*right+sinf(roll)*up;up=norm(cross(right,dir));
    V offset=stopRadius*(ax*right+ay*up);
    V light=norm(V{.928f,.262f,-.27f}),lx=norm(cross(light,Y)),ly=cross(lx,light);
    V shadow={walk,.86f,0};
    return {
        q(eye+offset,lens),q(right,float(height)/width),q(up,near),q(dir,focus),
        q(light,1),q(lx,0),q(ly,0),q(shadow,2.42f),
        {float(width),float(height),jx-ax*stopRadius*width/(2*lens*focus),jy+ay*stopRadius*width/(2*lens*focus)},
        {t,ft,0,1},{float(take),defocus,stopRadius,0},{lift,hit,finger,echo},
        {walk,k,glance,blue},q(tracePt,0),q(lure,glow),{arrival,0,0,0},{}
    };
}
