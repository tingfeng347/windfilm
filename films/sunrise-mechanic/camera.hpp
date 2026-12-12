#pragma once
#include "scene.hpp"
// Master time lives in seconds. Distances are in metres in the workshop.
Shot camera(float t,int w,int h,float jx,float jy,float ax,float ay){
    int stage=stageFor(t);
    Cut cut=edit(t);
    float d=luxAt(t),lens=.65f,roll=0,near=.012f,focus=1,iris=0,shake=0;
    float scale=4,extent=12;
    V eye=Z,at=O,light=norm(V{.75f,1.25f,.68f}),origin={0,1,0};
    V sun=norm(V{.135f,.054f+.129f*ease(-.65f,6.9f,t),-1});
    float radius=.059f, sunVisible=1;
    if(stage==TOWN){
        float u=t/10.f,v=(1.62f-.62f*u)*u;
        eye={-13.3f+13.1f*v,23.5f+17.0f*v,64-45*v};
        at=eye+V{.106f-.114f*v,.054f-.095f*v,-1}*170;
        lens=.673f-.087f*v;roll=-.012f+.015f*v;
        near=.3f;iris=.046f;
        origin={0,44,-187};light=norm(V{.135f,sun.y+.075f,-1});
        scale=248;extent=1180;
    }else if(stage==DECK){
        sunVisible=0;light=norm(V{.69f,1.06f,.35f});
        if(cut==LANDING){
            float u=(t-10)/1.625f;
            eye={4.15f-1.95f*u,3.17f-1.146f*u,7.565f-2.111f*u};
            at={-.48f,.957f+.169f*u,0.f};
            lens=.695f;roll=-.037f+.02f*u;iris=.013f;light=norm(V{-.19f,1,-.14f});
        }else if(cut==BREATH){
            float u=(t-11.625f)/1.375f;
            eye={.49f+.015f*u,1.668f-.096f*u,.91f+.129f*u};
            at={-.382f,1.568f-.066f*u,.334f};
            lens=.454f;iris=.012f;light=norm(V{.51f,.55f,-.65f});origin=V{-.42f,1.55f,.331f};scale=.66f;extent=2.54f;
        }else if(cut==TOOLS){
            float u=(t-13)/1.20833f;
            eye={.245f+.058f*u,1.29f+.278f*u,1.48f-.055f*u};
            float follow=ease(13.45f,14.236f,t);at={-.09f-.125f*follow,.811f+.612f*follow,.852f-.519f*follow};lens=.498f;roll=.064f;
            iris=.008f;
        }else if(cut==UNLOCK){
            float u=(t-14.20833f)/1.79167f;
            eye={.425f-.303f*u,1.41f+.196f*u,1.21f+.287f*u};
            at={-.181f+.244f*u,1.304f,.058f};lens=.413f+.166f*u;
            roll=.04f*(1-u);iris=.006f;
        }else if(cut==INSTALL){
            float u=(t-16)/2.5f;
            eye={.13f+.217f*u,1.549f+.072f*u,1.002f-.163f*u};
            at={-.052f,1.317f,.019f};lens=.41f+.068f*bell((t-17.327f)*3);
            roll=-.075f+.114f*u;iris=.007f;
        }else if(cut==BREAKER){
            float u=(t-18.5f)/1.125f;
            eye={.636f-.074f*u,1.574f-.25f*u,.787f-.085f*u};
            at={.191f,1.365f-.217f*ease(18.954f,19.46f,t),-.08f};lens=.551f;
            iris=.006f;roll=-.078f+.038f*u;shake=.0044f*bell((t-19.365f)*13);
        }
        if(cut==TOOLS){origin=V{-.16f,.95f,.75f};scale=1;extent=4.1f;}
        if(cut==UNLOCK||cut==INSTALL||cut==BREAKER){
            origin=V{-.05f,1.28f,0.f};scale=1.06f;extent=3.86f;
        }
    }else if(stage==MACHINE){
        float u=(t-19.625f)/1.625f;
        eye={-.6f+2.52f*u,1.67f+1.78f*u,3.49f-4.27f*u};
        at={.13f+3.65f*u,1.82f+.3f*u,-1.66f-14.7f*u*u};
        lens=.81;roll=-.18f+.22f*u;light=norm(V{.47f,1,.7f});origin={0,1,-6};scale=16;extent=53;
        iris=.033;sunVisible=0;
    }else if(stage==VAULT){
        // One continuous camera move, from shoulder height to the hatch above the aft bulkhead.
        float u=ramp(21.25f,27.f,t),f=ease(21.68f,25.36f,t);
        float path=.173f*u+.827f*ease(21.53f,26.53f,t);
        float z=1.244f*expf(7.346f*path);
        float rise=ease(41,1720,z);
        float baseX=-1.073f+.249f*ease(1,22,z);
        eye={baseX-z*.055f+z*.119f*rise,1.482f+.094f*z+.086f*rise*z,z-.202f};
        float a=ease(21.94f,24.29f,t);
        at=eye+V{.061f-.032f*a-.095f*rise,.038f-.068f*a-.082f*rise,-1}*std::min(1.08f*z,1460.f);
        lens=.53f+.268f*f;roll=.011f-.037f*sinf(Pi*u);near=.016f+.00058f*z;
        V disk={-246,205,-1557};sun=norm(disk-eye);radius=135/len(disk-eye);
        light=norm(V{-.234f,.318f,-1});
        iris=.00121f;origin={0,1,0};scale=std::min(1920.f,5.1f+z*1.214f);extent=z<14?31.f+8.f*z:6300.f;
    }else{
        float u=(t-27)/3;
        eye={66+61*u,33+20*u,119+84*u};at={7.42f+4.88f*u,2.39f+.83f*u,0};
        lens=.524f;roll=.078f-.043f*u;near=.32f;
        light=norm(V{-.798f,.543f,-.623f});origin=O;scale=79;extent=186;sunVisible=0;
    }
#ifdef KEY_ART
    if(stage==TOWN){
        at=eye+V{-.075f,.064f,-1}*171;
        lens=.614f;roll=0;iris=.014f;
    }
    if(stage==DECK&&cut==BREATH){
        jx+=w*.125f;jy-=h*.015f;
        iris=.0054f;lens=.478f;
        light=norm(V{.39f,.361f,-.775f});
    }
#endif
    V dir=norm(at-eye);
    focus=len(at-eye);
    dir=norm(dir+shake*V{sinf(97*t),cosf(82*t),.33f});
    V side=norm(cross(dir,Y)),up=cross(side,dir);
    side=cosf(roll)*side+sinf(roll)*up;up=norm(cross(side,dir));
    V lx=norm(cross(light,Y)),ly=cross(lx,light);
    V offset=iris*(side*ax+up*ay);
    // Shift the film back by the projected entrance-pupil offset.
    return {q(eye+offset,lens),q(side,float(h)/w),q(up,near),q(dir,focus),q(light,d),q(lx,scale),
            q(ly,extent),q(origin,sunVisible),{float(w),float(h),jx-ax*iris*w/(2*lens*focus),jy+ay*iris*w/(2*lens*focus)},
            {t,float(int(t*24)),0,0},q(sun,radius),{float(stage),float(cut),0,0},{},{},{},{}};
}
