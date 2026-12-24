#pragma once
#include "scene.hpp"
namespace caretaker {
// A portrait sculpted in horizontal cross-sections. Positive Z points out of the face.
// The jaw, cheek bones, eye sockets, bridge and tip of the nose share one surface.
constexpr float width=.099f;
float profile(float y,const float *k){
    float s=std::clamp((y+.135f)/.025f,0.f,11.99995f);
    int i=int(s);float u=s-i;
    float a=k[std::max(0,i-1)],b=k[i],c=k[i+1],d=k[std::min(12,i+2)];
    return b+.5f*u*((c-a)+u*((2*a-5*b+4*c-d)+u*(3*(b-c)+d-a)));
}
float skull(float y){
    static const float k[]={.018,.056,.077,.085,.094,.099,.098,.095,.094,.09,.077,.049,.001};
    return profile(y,k);
}
float depth(float y){
    static const float k[]={.024,.055,.079,.091,.103,.106,.111,.113,.114,.112,.10,.07,.001};
    return profile(y,k);
}
float offset(float y){
    static const float k[]={.04,.035,.016,.006,.001,-.005,-.009,-.012,-.014,-.013,-.013,-.011,-.01};
    return profile(y,k);
}
float features(float x,float y){
    float w=fabsf(x);
    auto bump=[&](float a,float b,float u,float v){return bell((w-a)/u)*bell((y-b)/v);};
    float nose=.021f*bump(0,.011,.016,.05)+.043f*bump(0,-.013,.022,.022)+.011f*bump(.019,-.024,.013,.011);
    float brow=.01f*bump(.04,.05,.03,.012)-.0115f*bump(.038,.023,.023,.017);
    float cheek=.009f*bump(.056,-.005,.024,.024)-.005f*bump(.066,-.041,.018,.029);
    float lips=.008f*bump(0,-.052,.045,.018)+.007f*bump(0,-.094,.04,.019);
    float folds=-.0025f*bell((w-.041f+(y+.048f)*.334f)/.0056f)*bell((y+.049f)/.026f);
    float line=.00092f*(cosf(503*(y+.006f*cosf(32*x))))*bump(0,.078,.067,.019);
    return nose+brow+cheek+lips+folds+line;
}
float skinZ(float x,float y){
    float u=x/skull(y),w=sqrtf(std::max(0.f,1-u*u));
    return offset(y)+depth(y)*w+features(x,y)*ease(.03f,.61f,w);
}
V onFace(float x,float y,float e=0){return V{x,y,skinZ(x,y)+e};}
void wrinkle(V a,V b,float bow,float r,float tint=.82f,int m=FURROW){
    strand(18,5,[&](float t){
        V p=mixLinear(a,b,t);return onFace(p.x,p.y+bow*sinf(t*Pi),.00014f);
    },[&](float t){return r*(.04f+.96f*sinf(t*Pi));},m,tint);
}
void featuresOfAge(){
    patch(176,129,[&](float a,float v){
        float u=(a-.5f)*T,y=mixLinear(-.135f,.16485f,v),x=skull(y)*sinf(u);
        return V{x,y,offset(y)+depth(y)*cosf(u)+features(x,y)*ease(.03f,.61f,cosf(u))};
    },SKIN,1,1,true);
    for(int i=0;i<4;i++){
        float h=.067f+.0104f*i,w=.052f-.0051f*i;
        wrinkle(V{-w,h-.002f,0},V{w,h+.001f,0},-.0052f,.00032f,.98f);
    }
    for(float k:{-1.f,1.f}){
        // Nose wings, nostrils and nasolabial lines.
        orb(V{k*.0187f,-.021f,.119f},V{.0128f,.0112f,.0148f},REDSKIN,24,.95f);
        orb(V{k*.0187f,-.028f,.129f},V{.0069f,.0043f,.0041f},LIP,16,.35f);
        wrinkle(V{k*.025f,-.026f,0},V{k*.047f,-.073f,0},-.006f,.00083f);
        wrinkle(V{k*.029f,-.028f,0},V{k*.052f,-.067f,0},-.004f,.0004f);
        // Ears and helix.
        V ear=V{k*.097f,-.004f,-.0085f};
        orb(ear,V{.024f,.041f,.022f},REDSKIN,28);
        orb(ear+V{.006f*k,.006f,.010f},V{.0172f,.031f,.012f},LIP,22);
        strand(29,9,[&](float u){return ear+V{.02f*k*cosf(T*u)*(.84f+.34f*sinf(T*u)),.0365f*sinf(T*u),.013f};},
               [&](float){return .0055f;},SKIN);
        orb(ear+V{k*.002f,-.025f,.018f},V{.011f,.015f,.011f},SKIN,18);
        // Lids form an aperture that follows the expression. Iris sits behind the brass rims.
        float x=k*.0375f,y=.020f;
        for(int i=0;i<3;i++)wrinkle(V{x-k*.019f,y-.014f-i*.0047f,0},V{x+k*.023f,y-.01f-i*.005f,0},-.0062f,.00057f);
        for(int j=0;j<4;j++)wrinkle(V{k*.057f,.022f-j*.002f,0},V{k*.079f,.029f-j*.0074f,0},.0012f,.00043f);
        auto lidcurve=[=](float u,float v){
            float a=(u-.5f)*.043f;
            float b=.0021f*(-k*a/.021f)+sinf(u*Pi)*(.014f*v-.0065f);
            float dz=.0021f+.0054f*sinf(u*Pi)*(1-.22f*sq(2*v-1));
            return onFace(x+a,y+b,dz);
        };
        patch(36,12,lidcurve,SCLERA,.65f);
        V pupil=lidcurve(.54,.483);
        orb(pupil+Z*.0001f,V{.0071f,.0066f,.0018f},EYE,28);
        orb(pupil+Z*.00145f,V{.0041f,.0049f,.0013f},PUPIL,24);
        ball(pupil+V{-.0022f,.0027f,.00293f},.00122f,BUTTON,10,1.22f);
        strand(29,6,[&](float u){return lidcurve(u,0)+Z*.00068f;},
            [](float u){return (.31f+.69f*sinf(Pi*u))*.00117f;},REDSKIN,.6f);
        {
            Scope lid({},LID);
            patch(30,10,[&](float u,float v){
                float a=x+.044f*(u-.5f),b=y+.0021f*(-k*(u-.5f)*2)+sinf(Pi*u)*(.0075f+.019f*v);
                return onFace(a,b,.0029f+(.0083f-.011f*v)*sinf(Pi*u));
            },SKIN);
            strand(28,6,[&](float u){return lidcurve(u,1)+Z*.0064f;},
                [](float u){return .00152f*(.21f+.79f*sinf(u*Pi));},HAIRDARK);
        }
        // Tufted white eyebrows made of individually tapered fibres.
        Scope eyebrow({},BROW);
        for(int i=0;i<68;i++){
            float a=rnd(.009f,.055f),b=std::min(.081f,a+rnd(.016f,.035f));
            float h=rnd(-.005f,.005f);
            strand(8,4,[&](float u){
                float q=mixLinear(a,b,u);
                return onFace(k*q,.045f+.009f*sinf((q+.006f)*51.f)+h+.0036f*sinf(Pi*u),.0064f+h*.36f+.004f*sinf(Pi*u));
            },[&](float u){return .00136f*(1-u*.96f);},HAIR,rnd(.44f,1.12f));
        }
    }
    wrinkle(V{-.032f,-.061f,0},V{.032f,-.061f,0},-.004f,.0033f,.45f,LIP);
    wrinkle(V{-.027f,-.065f,0},V{.027f,-.065f,0},-.0048f,.0038f,1,REDSKIN);
}
void silver(){
    // Fitted, swept-back hairline; the larger locks are overlaid with finer silver strands.
    auto cap=[](float u,float v,float extra){
        float a=(u-.5f)*T;
        float bottom=.011f+.103f*powf(sat(cosf(a)*.83f+.27f),1.62f)-.061f*sat(-cosf(a));
        float y=mixLinear(bottom,.163f,v);
        float w=sinf(v*Pi);
        return V{(skull(y)+.008f+extra)*sinf(a),y+.005f+v*v*.009f+.012f*w,
                 offset(y)+(depth(y)+.0075f+.007f*w+extra)*cosf(a)};
    };
    patch(96,32,[&](float u,float v){return cap(u,v,0);},HAIR,.68f,1,true);
    for(int i=0;i<1240;i++){
        float x=rnd(.012,.988f),y=rnd(0,.61),a=x<.5f?-1:1;
        float d=rnd(.038f,.145f)*a,h=rnd(.165f,.4f),l=rnd(.0011f,.011f);
        if(i<110)y=0;
        strand(10,4,[&](float t){
            return cap(x+t*d,y+t*h,l*sinf(Pi*t)+.0012f)+Y*(l*.41f*sinf(Pi*t)-.008f*bell(t*8));
        },[&](float u){return (.00013f+(i%7==0?.0024f:.00081f)*sinf(Pi*u));},HAIR,rnd(.46f,1.17f));
    }
    for(int i=0;i<340;i++){
        float x=rnd(-.081,.052),d=rnd(.008,.037),h=rnd(.002,.019);
        V a=onFace(x,.099f+.02f*(1-fabsf(x/.081f)),.004f);
        if(fabsf(x)>.07f)a.z-=.032f;
        V b=V{x-.021f,.17f+h,a.z+.014f},c=V{x+d,.189f+h,-.041f},end=V{x+d,.127f,-.096f};
        float radius=rnd(.00051f,.00154f);
        cord(a,b,c,end,radius,HAIR,14,5,rnd(.51f,1.27f),.00013f);
    }
    // Sides, beard and goatee, with a silver edge breaking up the silhouette.
    auto jaw=[](float u,float v,float extra){
        float a=(u-.5f)*3.21f;
        float y=mixLinear(-.158f+.066f*fabsf(sinf(a)), -.074f+.014f*bell((fabsf(a)-.61f)*4)+.074f*powf(sat(fabsf(a)/1.58f),3.f),v);
        float x=(.071f+.029f*v)*sinf(a);
        float z=.004f+.003f*v+(.092f+.013f*sinf(v*Pi))*cosf(a);
        return V{x,y,z}+(extra-.004f*(1-sinf(Pi*v)))*az(a)-Y*extra*(1-v);
    };
    patch(64,21,[&](float u,float v){return jaw(u,v,0);},HAIR,.54f,1,false);
    for(int i=0;i<1620;i++){
        float u=rnd(),v=i%2==0?1:rnd(.24,.98),e=rnd(0,.013f),w=rnd(.00042f,i%5==0?.0026f:.0017f);
        float length=std::min(v+.019f,rnd(.26,.83));
        strand(9,4,[&](float t){
            float a=u+(.5f-u)*.098f*t+e*sinf(t*4);
            return jaw(a,v-length*t,e+.0025f*sinf(t*Pi)) + V{.0017f*sinf(t*7+u*46),-.011f*t*t,.0013f*sinf(t*6+u*32)};
        },[&](float t){return w*(.12f+.88f*sqrtf(1-t));},HAIR,rnd(.41f,1.12f));
    }
    {Scope whiskers({},STACHE);
        for(float k:{-1.f,1.f}){
            auto whisker=[&](float t,float q,float z){
                return cubic(V{.0025f*k,-.043f+q,.116f+z},V{.022f*k,-.039f+q,.137f+z},
                             V{.038f*k,-.07f+q,.121f+z},V{.063f*k,-.066f+q*.73f,.079f+z},t);
            };
            strand(21,16,[&](float t){return whisker(t,0,0);},[&](float t){return .014f*(1-.914f*t*t);},HAIR,.77f);
            for(int j=0;j<92;j++){
                float q=rnd(-.014f,.012f),z=rnd(.0035f,.018f),h=rnd(.82,1.08);
                strand(11,4,[&](float u){return whisker(u*h,q,z*(1-.46f*u))+Y*(.003f*sinf(u*Pi));},
                       [&](float u){return .0016f*(1-u*.961f);},HAIR,rnd(.57f,1.19f));
            }
        }
    }
}
void glasses(){
    V pivot=V{0,.009f,.12f};
    for(float k:{1.f,-1.f}){
        float tilt=k*.31f;V center=pivot+X*(.048f*k);
        V axis=az(tilt);
        V tangent=V{axis.z,0,-axis.x};
        torus(center,axis,.0347f,.0026f,BRASS,64,10);
        torus(center-axis*.0028f,axis,.0345f,.00141f,INK,56,7);
        // Narrow arcs of reflected work light on the lenses.
        for(int i=0;i<2;i++)strand(13,5,[&](float u){
            float a=.36f+Pi*(i+u*.281f);
            return center+axis*.0013f+(tangent*cosf(a)+Y*sinf(a))*(.031f-.0012f*i);
        },[&](float u){return .00035f*sinf(u*Pi);},SPECS,.73f);
        V a=center+tangent*k*.034f+Y*.007f;
        cord(a,a+V{k*.018f,.013f,-.032f},V{k*.097f,.023f,.014f},V{k*.099f,.026f,-.018f},.00267f,BRASS);
        bolt(a,axis,.0031f,NICKEL);
        rod(a+V{k*.011f,.007f,-.028f},V{k*.098f,.025f,-.017f},.0034f,LEATHER,9);
    }
    cord(pivot+V{-.019f,.016f,.006f},pivot+V{-.009f,.026f,.015f},pivot+V{.009f,.026f,.015f},pivot+V{.019f,.016f,.006f},.00222f,BRASS);
    // Single-ear industrial radio with a leather strap, knurled cup and wire boom.
    V e=V{-.119f,-.002f,-.008f};
    for(float a:{-.014f,.014f}){
        cord(e+Z*a,V{-.13f,.12f,a},V{-.089f,.17f,a-.034f},V{-.037f,.184f,a-.041f},.0041f,LEATHER);
        cord(V{-.037f,.184f,a-.041f},V{.085f,.20f,a-.054f},V{.128f,.094f,a-.016f},V{.104f,.015f,a-.015f},.00356f,IRON);
    }
    orb(e,V{.022f,.059f,.049f},LEATHER,28);
    disc(e-X*.018f,X,.048f,.014f,INK,40);
    disc(e-X*.026f,X,.043f,.014f,WARNING,40);
    rim(e-X*.032f,-X,.034f,.008f,.009f,BRASS,42);
    disc(e-X*.035f,X,.030f,.005f,IRON,42);
    torus(e-X*.0381f,X,.0238f,.002f,NICKEL);
    for(float i:{-1.f,0.f,1.f})rounded(e-X*.038f+Y*i*.007f,V{.003f,.003f,.032f},.0014f,INK);
    fasteners(e-X*.038f,-X,.033f,6,.0028f,NICKEL);
    V base=e+V{-.014f,-.021f,.031f};
    V mic=V{-.069f,-.087f,.112f};
    cord(base,V{-.148f,-.077f,.07f},V{-.112f,-.09f,.115f},mic,.0033f,INK,26,10);
    disc(base,X,.013f,.029f,BRASS,24);
    egg(mic-X*.014f,mic+X*.023f,.012f,.012f,RUBBER,18,1,Y,.74f);
    disc(mic-X*.009f,X,.0123f,.004f,STEEL,18);
    ball(mic-X*.007f+Z*.011f,.00194f,RED,10);
    cord(e-Y*.031f,e+V{-.031f,-.079f,-.007f},V{-.11f,-.19f,-.077f},V{0,-.24f,-.12f},.00445f,INK);
}
void head(){
    seed=835;
    Scope frame({},HEAD);
    featuresOfAge();silver();glasses();
}
}
