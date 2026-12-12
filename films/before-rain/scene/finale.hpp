#pragma once
#include "scene.hpp"
#include "finale_ids.h"

// This set is in kilometres. The annulus has a 30 km outside diameter.
namespace finale {
inline V clockPoint(float a,float r,float h){return az(a)*r+Y*h;}
inline void strip(float a,float b,float r,float h,float j,float k,int m,float f=1,int n=1){
    for(int l=0;l<n;l++){
        float u=mixLinear(a,b,float(l)/n),v=mixLinear(a,b,float(l+1)/n);
        V normal=norm(az((u+v)*.5f)*(k-h)-Y*(j-r));
        face(clockPoint(u,r,h),clockPoint(v,r,h),clockPoint(v,j,k),clockPoint(u,j,k),normal,m,f);
    }
}
inline void arc(float a,float b,float r,float h,float j,float k,int m,float f=1,int n=1,float skew=0){
    auto corner=[&](float u,float radius,float y){return clockPoint(u+skew*(radius-r),radius,y);};
    for(int l=0;l<n;l++){
        float u=mixLinear(a,b,float(l)/n),v=mixLinear(a,b,float(l+1)/n);
        V e=az((u+v)*.5f);
        V A=corner(u,r,h),B=corner(v,r,h),C=corner(v,j,h),D=corner(u,j,h);
        V shift=Y*(k-h);
        face(A,B,C,D,-Y,m,f);face(A+shift,B+shift,C+shift,D+shift,Y,m,f);
        face(A,B,B+shift,A+shift,-e,m,f);face(D,C,C+shift,D+shift,e,m,f);
        if(l==0)face(A,D,D+shift,A+shift,norm(cross(D-A,Y)),m,f);
        if(l==n-1)face(B,C,C+shift,B+shift,norm(cross(Y,C-B)),m,f);
    }
}
void craft(){
    V hub=Y*9.25f;
    lathe(hub,Y,{{9.25f,.64f},{9.02f,.45f},{9.02f,-.43f},{9.38f,-.67f},
          {9.77f,-.88f},{11.40f,-.88f},{11.58f,-.72f},{12.15f,-.72f},
          {12.4f,-.86f},{13.63f,-.69f},{14.35f,-.49f},{14.52f,-.29f},
          {14.52f,.21f},{13.74f,.61f},{12.41f,.81f},{11.37f,.83f},{9.25f,.64f}},F_HULL,640);
    // Concentric trenches and tightly spaced lips. Most light comes from the inner wall.
    for(float r:{9.42f,9.55f,10.74f,10.80f,11.29f,11.68f,11.84f,12.01f,12.24f,12.41f,13.1f})
        rim(hub-Y*(r>=11.6f&&r<12.25f?.768f:r>=13?.822f:.905f),Y,r,.042f,.074f,F_BLADES,480,.7f);
    for(float r:{8.91f,8.8f,8.68f}){
        float h=.54f*(r-8.78f);
        rim(hub+Y*h,Y,r,.115f,.215f,F_BLADES,512);
        rim(hub+Y*(h-.11f),Y,r-.04f,.036f,.046f,F_CORE,512,1.5f);
    }
    for(float h:{-.58f,-.51f,.23f,.46f}){
        rim(hub+Y*h,Y,8.977f,.25f,.063f,F_BLADES,512);
        rim(hub+Y*(h-.03f),Y,8.866f,.04f,.016f,F_CORE,512,.73f);
    }
    for(int i=0;i<96;i++){
        float a=T*i/96.f,b=a+T/96.f;
        float f=rnd(.60f,1.1f),inter=i%4==0?.014f:.004f;
        strip(a+inter,b-.002f,14.91f,9.535f,14.04f,9.90f,F_BLADES,f,6);
        strip(a+inter,b-.002f,14.58f,8.907f,14.91f,9.10f,F_BLADES,.75f*f,6);
        arc(a+inter,b-.002f,14.14f,9.099f,14.90f,9.54f,F_HULL,f,5);
        arc(a+inter,b-.002f,14.74f,9.14f,14.947f,9.224f,F_BLADES,.88f,5);
        arc(a+inter,b-.002f,14.72f,9.32f,14.97f,9.375f,F_BLADES,1,5);
        strip(a+inter,b-.003f,14.94f,9.252f,14.94f,9.276f,F_ECLIPSE,rnd(.69f,1.24f),6);
        if(i%4==0){
            arc(a-.005f,a+.016f,13.64f,8.565f,15.036f,9.70f,F_BLADES,.53f,3,.008f);
            arc(a-.006f,a+.017f,14.61f,8.976f,15.066f,9.363f,F_HULL,1,2,.008f);
            strip(a-.002f,a+.015f,15.071f,9.05f,15.071f,9.09f,F_ECLIPSE,4,3);
            arc(a,a+.005f,14.88f,8.3f,14.938f,8.6f,F_BLADES,.88f);
            arc(a-.014f,a+.025f,9.24f,8.18f,10.93f,8.46f,F_HULL,.7f,3,-.003f);
        }
        // The curved nacelles are built in three strata and taper toward the intake.
        arc(a+.003f,b-.003f,9.61f,8.24f,10.61f,8.53f,F_BLADES,f,5,.016f);
        arc(a+.006f,b-.006f,12.45f,8.36f,13.65f,8.9f,F_BLADES,f,5,.012f);
        arc(a+.003f,b-.003f,10.88f,8.279f,11.22f,8.42f,F_HULL,.71f,5,.012f);
        strip(a+.004f,b-.009f,11.31f,8.33f,11.36f,8.33f,F_ECLIPSE,f*1.2f,7);
        strip(a+.009f,b-.007f,9.53f,8.31f,9.58f,8.31f,F_CORE,f,7);
        for(int j=0;j<9;j++){
            float u=a+j*T/864.f;
            arc(u,u+.0033f,12.52f,8.322f,13.37f,8.38f,F_HULL,rnd(.37f,.95f),1,.026f);
            arc(u,u+.0022f,8.77f,8.71f,9.19f,9.78f,F_BLADES,rnd(.6f,.9f),1,.026f);
            if(rnd()<.6f)strip(u,u+.003f,14.92f,9.427f,14.92f,9.438f,F_LUMEN,rnd(.35f,.93f));
        }
        for(int j=0;j<66;j++){
            float u=rnd(a,b),r=rnd(9.38f,14.86f),w=rnd(.018f,.084f);
            float base=r<10.7f?8.268f:r<11.48f?8.355f:r<12.38f?8.54f:r<13.69f?8.345f:8.50f+.41f*(r-13.69f);
            float z=rnd(.012f,.174f);
            if(rnd()<.1f)z*=2;
            V radial=az(u),tan=cross(Y,radial),p=clockPoint(u,r,base);
            box(p-Y*z*.37f,V{w*1.7f,z*1.42f,w},F_BLADES,rnd(.34f,.91f),tan,Y,radial);
            if(rnd()<.24f){
                auto material=rnd()>.7f?F_LUMEN:F_ECLIPSE;
                box(p-Y*z*1.1f,V{w*.42f,.009f,.018f},material,rnd(.34f,2),tan,Y,radial);
            }
        }
        if(i%4==0){
            float r=i%8==0?10.23f:13.71f;
            for(int j=0;j<28;j++){
                float angle=a+rnd(-.013f,.013f);
                V p=clockPoint(angle,r+rnd(-.27f,.27f),8.54f);
                float h=.32f+.79f*sq(rnd()),w=rnd(.009f,.038f);
                box(p-Y*(h*.5f),V{w,h,w},F_HULL,.68f);
                if(j%5==0)box(p-Y*h,V{.018f,.014f,.026f},F_ECLIPSE,1.8f);
            }
        }
    }
}
inline float shore(float z){return 1.45f*sinf(z*.83f+.57f)+.84f*cosf(z*1.18f)+.31f*sinf(z*2.28f)+.107f*z;}
void broadcast(){
    Scope f(move(V{-4.33f,0,20.46f}));
    // The Shanghai TV tower's three splayed legs, double spheres and red / silver mast.
    for(int j=0;j<3;j++){
        V n=az((.3f+j)*T/3);
        rod(n*.52f,n*.065f+Y*.33f,.034f,F_CITY,14);
        rod(n*.065f+Y*.17f,n*.065f+Y*.74f,.025f,F_CITY,14);
        rod(n*.088f+Y*.17f,n*.088f+Y*.74f,.006f,F_JADE,10,.62f);
        rod(n*.537f,n*.081f+Y*.33f,.004f,F_JADE,9);
        ball(n*.24f+Y*.16f,.036f,F_LANTERN,14);
    }
    for(UV pt: {UV{.265f,.145f},UV{.723f,.109f},UV{.923f,.043f}}){
        ball(Y*pt.x,pt.y,F_LANTERN,42);
        for(float b:{-.56f,-.03f,.07f,.51f})
            rim(Y*(pt.x+pt.y*b),Y,pt.y*sqrtf(1-b*b),.006f,.007f,F_JADE,44,.68f);
    }
    rod(Y*.706f,Y*1.16f,.018f,F_CITY,17,1,.005f);
    rod(Y*.706f+Z*.015f,Y*1.16f+Z*.002f,.004f,F_JADE,10,1.72f);
    rod(Y*1.13f,Y*1.32f,.006f,F_NAV,12,1.73f);
    for(int k=0;k<8;k++){
        float h=.405f+k*.027f;
        rim(Y*h,Y,.089f,.008f,.006f,k%2?F_CITY:F_NAV,24,.35f);
    }
}
void crown(V base,float w,float h,int mode,float tint){
    Scope f(move(base)*turn(Y,rnd(-.33f,.34f)));
    float depth=.79f*w;
    int stages=mode==0?3:mode==1?7:1;
    int neon=tint>.46f?F_JADE:F_NAV;
    for(int j=0;j<stages;j++){
        float y=h*(j==0?0.f:.59f+.41f*(j-1)/(stages-1));
        float top=h*(j+1==stages?1.f:.59f+.41f*j/(stages-1));
        float rad=w*(1-.48f*j/stages);
        box(Y*(y+top)*.5f,V{rad,top-y,depth},F_CITY,tint);
        if(mode>0)box(Y*top,V{rad+.003f,.004f,depth+.005f},neon,.43f);
        if(j==0){
            for(float side:{-1.f,1.f}){
                V edge=V{rad*.499f*side,top*.5f,depth*.501f};
                box(edge,V{.006f,top,.012f},F_CITY,.81f);
                if(mode==2)box(edge+Z*.007f,V{.004f,top,.004f},neon,.71f);
            }
        }
    }
    for(int i=0;i<8;i++){
        float loft=rnd(.008f,.079f);
        box(V{rnd(-.21f,.21f)*w,h+loft*.5f,rnd(-.31f,.31f)*depth},V{.018f,loft,.022f},F_CITY,.4f);
    }
    if(mode==0){
        box(V{0,h+.145f,0},V{.006f,.29f,.006f},F_CITY);
        box(V{0,h+.289f,0},V{.008f,.022f,.008f},F_NAV,3.1f);
    }
}
void skyline(){
    panel(O,X*200,-Z*200,F_DELTA);
    broadcast();
    {
        // Twisting double skin, beacon and the cut-out crown of the adjacent tower.
        Scope f(move(V{-2.85f,0,19.15f}));
        auto form=[](float u,float v){
            float a=u*T;
            float r=(.247f-.105f*v)*(1+.104f*cosf(3*a));
            return az(a+2.36f*v)*r+Y*(v*1.51f+.071f*v*v*sinf(a+2.36f));
        };
        patch(45,25,form,F_CITY,.72f,1,true);
        for(int i=0;i<=25;i++){
            float a=i/25.f;
            patch(42,1,[&](float u,float v){return form(u,a-.004f*v)*V{1.004f,1,1.004f};},F_JADE,i<24?.19f:1.94f);
        }
        for(int i=0;i<3;i++){
            strand(32,6,[&](float u){return form(i/3.f,u);},[](float){return .006f;},F_JADE);
        }
        disc(Y*1.44f,Y,.11f,.022f,F_LANTERN,20);rod(Y*1.29f,Y*1.66f,.007f,F_NAV,9);
    }
    {
        Scope f(move(V{-2.08f,0,18.84f}));
        box(Y*.465f,V{.263f,.93f,.192f},F_CITY,.53f);
        for(float s:{-1.f,1.f}){
            V A={s*.125f,.92f,0},B={s*.084f,1.135f,0};
            beam(A,B,.04f,F_CITY,Z,.19f);
            beam(A+Z*.099f,B+Z*.099f,.007f,F_JADE);
            beam(V{s*.132f,0,.097f},A+Z*.099f,.008f,F_JADE);
        }
        box(Y*1.146f,V{.206f,.061f,.19f},F_CITY);
        box(Y*1.178f,V{.211f,.008f,.196f},F_JADE);
    }
    // Small city towers preserve scale in the lee of the vessel.
    for(int iz=-34;iz<142;iz++)for(int ix=-108;ix<109;ix++){
        float x=ix*.165f+rnd(-.038f,.038f),z=iz*.165f+rnd(-.038f,.038f);
        if(fabsf(x)>(32-z)*.94f||rnd()<.33f||fabsf(x-shore(z))<.52f)continue;
        if((sq(x+4.33f)+sq(z-20.46f)<.115f)||(sq(x+2.85f)+sq(z-19.15f)<.078f)||(sq(x+2.08f)+sq(z-18.84f)<.032f))continue;
        float size=rnd(.031f,.095f),h=rnd(.032f,.14f);
        h+=.22f*sq(rnd());
        h*=.27f+1.2f*sq(noise2(x*.82f,z*.82f));
        if(z>15&&rnd()<.07f)h+=.37f*sq(rnd());
        if(z>17&&fabsf(x)>2.4f&&rnd()<.026f)h+=rnd(.36f,1.03f);
        if(x<-1.3f&&x>-5.f&&z>18.1f)h*=.44f;
        if(z>14.f&&fabsf(x)>2.7f)h*=1.41f;
        V p={x,0,z};float tint=rnd();
        box(p+Y*h*.5f,V{size,h,size*.86f},F_CITY,tint);
        if(h>.22f||rnd()<.06f){
            box(p+Y*h,V{size*1.014f,.0055f,size*.872f},tint>.67f?F_JADE:F_NAV,rnd(.3f,1.61f));
            box(p+Y*(h+.015f),V{size*.62f,.028f,size*.62f},F_CITY,tint);
            if(h>.31f&&rnd()>.28f){
                box(p+Y*(h+.056f),V{.006f,.101f,.006f},F_CITY);
                box(p+Y*(h+.107f),V{.009f,.011f,.009f},F_NAV,3.6f);
            }
        }
    }
    // Smaller clusters at the edge of frame give the camera its final parallax.
    seed=7341;
    for(int i=0;i<126;i++){
        float x=rnd(3.4f,8.7f)*(i%2?-1:1),z=rnd(13.5f,22.25f);
        if(x<0&&x>-4.91f&&z>18.1f)continue;
        if(fabsf(x-shore(z))<.63f)continue;
        float h=.34f+.78f*sq(rnd());
        float radius=rnd(.11f,.21f);
        crown(V{x,0,z},radius,h,i%3,rnd());
    }
    crown(V{-5.41f,0,20.89f},.248f,1.274f,0,.28f);
    crown(V{-3.86f,0,19.41f},.19f,.743f,1,.77f);
    crown(V{-3.49f,0,19.17f},.156f,.561f,0,.38f);
    crown(V{-1.63f,0,19.2f},.173f,.575f,1,.72f);
    crown(V{5.09f,0,21.74f},.251f,1.57f,0,.22f);
    crown(V{5.47f,0,21.33f},.19f,1.19f,2,.71f);
    crown(V{4.68f,0,22.12f},.21f,.846f,1,.79f);
    for(float z: {5.2f,11.8f,16.6f,21.42f}){
        float c=shore(z);
        box(V{c,.064f,z},V{1.45f,.018f,.065f},F_CITY);
        for(float s:{-1.f,1.f}){
            V a={c+s*.359f,.258f,z};
            box(a-Y*.129f,V{.016f,.258f,.024f},F_CITY);
            box(a,V{.025f,.015f,.032f},F_NAV,2);
            box(V{c,.075f,z+s*.032f},V{1.45f,.005f,.007f},F_PEGO);
            for(int k=-10;k<=10;k++)beam(a,V{a.x+.035f*k,.076f,z},.002f,F_JADE);
        }
    }
}
void build(){seed=71092;craft();skyline();}
void pose(const Shot &,Poses &){}
inline Shot camera(float t,int w,int h,float jx,float jy,float,float){
    float u=ramp(24,29.95f,t),v=1-powf(1-u,1.87f),e=ease(24,28.55f,t);
    V eye={-3.22f+3.56f*v,1.63f+.72f*ease(24,25.68f,t)-.27f*e,14.55f+15.56f*v};
    V target={-.25f+.29f*v,6.68f-.62f*(1-v),0};
    float lens=.756f+.018f*e;
    float roll=-.051f*sq(1-v)+.007f*sinf(4.7f*v);
    V d=norm(target-eye),right=norm(cross(d,Y)),up=cross(right,d);
    right=cosf(roll)*right+sinf(roll)*up;up=cross(right,d);
    return {q(eye,lens),q(right,float(h)/w),q(up,.014f),q(d,len(target-eye)),
        q(norm(V{.36f,.26f,-1.f}),1),q(X,50),q(Y,150),q(O),
        {float(w),float(h),jx,jy},{t,float(int(t*24)),0,0},q(O),{float(RING),0,0,0},{},{},{}};
}
}
