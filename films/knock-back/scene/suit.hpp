#pragma once
#include "camera.hpp"
namespace suit {
// The limb frames run from the proximal joint to the distal joint along local z.
// Local +y on the sleeves always faces the camera side of the suit.
enum Joint { CORE=1, HEAD, PELVIS, ARM, FORE, GLOVE, THIGH, CALF, BOOT, OTHER=6 };
constexpr float hum=.355f,rad=.298f,femur=.443f,tibia=.432f;
struct Bend{V hinge;Frame upper,lower;};
Bend solve(V a,V c,float l1,float l2,V pole){
    V e=norm(c-a),ortho=axial(pole,e);
    float d=std::max(.001f,len(c-a));
    float x=(d*d+l1*l1-l2*l2)/(2*d);
    V b=a+x*e+sqrtf(std::max(.00001f,l1*l1-x*x))*ortho;
    return {b,between(a,b,l1,Z),between(b,c,l2,Z)};
}
float breathing(float t){
    float phase=t*1.86f+1.42f*std::max(0.f,t-13.f)+.94f*std::max(0.f,t-21.f);
    return sinf(phase)*.0048f*(1-.84f*ease(9.78f,10.2f,t)*(1-ease(13,13.64f,t)));
}
void pose(const Shot&s,Poses &b){
    float t=s.time.x,walk=s.person.x,k=s.person.y,g=s.person.z,f=s.time.y;
    float active=1-ease(5.11f,5.82f,t),travel=(walk+.193f)*T/1.31f;
    float relax=ease(10.03f,10.93f,t);
    float compress=liftHand(f,HUMAN_CALL)*(1-relax);
    float knockReady=ease(6.63f,7.926f,t)*(1-ease(15.14f,17.94f,t));
    float look=.11f*ease(6.62f,7.65f,t)+.065f*ease(10,10.7f,t);
    float pivot=.07f+.06f*g+.739f*k+.108f*knockReady-.055f*compress+.008f*s.knock.y;
    float sway=.082f*sinf(travel)*active;
    float in=breathing(t);
    V hip={walk-.056f*k,.982f-.479f*k+.022f*cosf(2*travel)*active,.031f*active*cosf(travel)-.017f*k};
    Frame trunk=move(hip+Y*in)*turn(Y,sway-.032f*k)*turn(X,.044f*k+.026f*sinf(travel)*active)*turn(Z,-pivot);
    b.f[CORE]=trunk;
    b.f[HEAD]=trunk*move(V{.027f,.727f,0})*turn(Y,-.092f*g-.03f*sinf(t*2.f))*turn(Z,-.013f-.472f*g-look+.063f*k+.024f*sinf(t*3));
    b.f[PELVIS]=move(hip)*turn(Z,-pivot*.25f);
    for(int side=0;side<2;side++){
        int id=side*OTHER;
        float r=side?-1.f:1.f;
        float off=side?-.848f:-.193f;
        float wave=std::remainder((walk-off)/1.31f,1.f);
        float step=ease(.236f,.764f,wave<0?wave+1:wave);
        float swing=step-(wave<0?1.f:0.f);
        float arc=sinf(step*Pi);
        V ankle={walk+1.31f*(swing-wave),.1505f+.112f*arc,.146f*r};
        float pitch=(.2f*step-.17f)*arc*2.21f;
        V planted=V{side?.27f:-.199f,.1505f,r*.156f};
        float settle=ease(4.956f,5.696f,t);
        ankle=mixLinear(ankle,planted,settle);pitch*=1-settle;
        if(side==0){
            float toe=ease(6.47f,7.782f,t)*(1-ease(16.15f,17.72f,t));
            pitch-=1.279f*toe;
            ankle=mixLinear(ankle,V{-.309f,.1505f,.182f},k);
            ankle.y=std::max(ankle.y,.1505f*cosf(pitch)-.229f*sinf(pitch));
        }else{
            float slide=ease(5.84f,6.78f,t)*(1-ease(17.39f,18.25f,t));
            ankle=mixLinear(ankle,V{.425f,.1505f,-.176f},slide);
            ankle.y+=.059f*sinf(slide*Pi);
        }
        V socket=hip+Z*(.118f*r);
        auto leg=solve(socket,ankle,femur,tibia,X+.07f*r*Z);
        b.f[THIGH+id]=leg.upper;b.f[CALF+id]=leg.lower;
        b.f[BOOT+id]=move(ankle)*turn(Y,-.089f*r)*turn(Z,pitch);

        V shoulder=trunk(V{.014f,.438f,.237f*r});
        V wrist=shoulder+V{.087f+.224f*sinf(travel-.46f)*active*r,-.551f+.068f*active*sq(sinf(travel-.46f)),.129f*r};
        float angle=.38f+.21f*sinf(travel)*active*r;
        if(side==0){
            float height=.139f+.069f*ease(HUMAN_CALL+GAP_ONE+3,HUMAN_CALL+GAP_ONE+9,f);
            float after=.23f*relax;
            V w=tracePt+V{-.031f-.039f*compress-.197f*relax,.16095f+height*compress+after,.021f*relax};
            wrist+=X*(.163f*ease(5.45f,6.97f,t)*(1-ease(16,18,t)));
            wrist=mixLinear(wrist,w,knockReady);
            angle=mixLinear(angle,.104f+.54f*compress+.476f*relax,knockReady);
        }else{
            V w=leg.hinge+V{.021f,.142f,-.084f};
            float brace=ease(5.94f,7.22f,t)*(1-ease(16.51f,18.09f,t));
            wrist=mixLinear(wrist,w,brace);angle=mixLinear(angle,.78f,brace);
        }
        // Shoulder translation absorbs the last centimetres of reach.
        float reach=len(wrist-shoulder);
        V axis=norm(wrist-shoulder);
        float excess=std::max(0.f,reach-(hum+rad-.014f));
        shoulder+=axis*std::min(.029f,excess);
        wrist-=axis*std::max(0.f,excess-.029f);
        auto arm=solve(shoulder,wrist,hum,rad,-X+.45f*Z*r+.13f*Y);
        b.f[ARM+id]=arm.upper;b.f[FORE+id]=arm.lower;
        // In the glove coordinate system z points down, y faces outward (+Z).
        b.f[GLOVE+id]=move(wrist)*turn(Z,angle)*turn(X,Pi*.5f);
    }
}
void trim(float z,float radius,float width,int m,float v=1){
    rim(Z*z,Z,radius,.0074f,width,m,48,v);
}
// Pressurised restraint fabric is cut as a closed bellows. A fold is a valley
// with two shoulders. Its tilt and width vary with azimuth and position.
struct Shell{
    float a,b,r0,r1,seed,amount,aspect;
    V at(float u,float v,float offset=0) const{
        float angle=u*T,x=cosf(angle),y=sinf(angle),h=mixLinear(a,b,v);
        float d=mixLinear(r0,r1,v)+.0037f*sinf(v*Pi);
        float crease=0;
        float phi=seed+angle;
        for(int i=0;i<9;i++){
            float a=seed+i*3.835f;
            float p=.037f+i*.115f+.052f*sinf(a*1.97f)+(.032f+.042f*sinf(a))*sinf(phi+a)+.019f*cosf(2*phi-a);
            float width=.019f+.018f*sq(cosf(a*2.848f));
            float q=(v-p)/width;
            float h=(.61f+.31f*sinf(phi+a*1.733f)+.137f*cosf(phi*4-a));
            crease+=h*(.0098f*bell((q-1.41f)*.84f)-.014f*bell(q*1.2f)+.0044f*bell((q+1.39f)*1.33f));
        }
        float knots=.0026f*sinf(11*phi+5*v)+.00182f*cosf(16*phi-17*v+.81f*sinf(23*v));
        d+=amount*(crease+knots+.0027f*sinf(3*angle+seed+8*v));
        d+=offset;
        return V{x*d*aspect,y*d,h};
    }
    void make(int m,float tone=1,int n=56,int k=91)const{
        patch(n,k,[&](float u,float v){return at(u,v);},m,tone,1,true);
    }
    void strip(float a,float b,int m,float tone=1)const{
        patch(52,12,[&](float u,float v){return at(u,mixLinear(a,b,v),.0018f+.0012f*sinf(Pi*v));},m,tone,1,true);
        for(float k:{a,b})strand(59,5,[&](float u){return at(u,k,.0021f);},[](float){return .00168f;},PIPING,tone*.88f);
    }
    void seam(float t,int m,float radius=.0021f)const{
        strand(89,5,[&](float v){return at(t+.006f*sinf(8*v+seed),v,.0009f);},[=](float){return radius;},m,.76f);
    }
};
void wrap(V p,V size,float radius,int m,float f=1){
    rounded(p,size,radius,m,f,3);
}
void stud(V p,V d,float r=.0048f){
    disc(p,d,r*1.1f,.0023f,RUBBER,14);
    disc(p+d*.0016f,d,r,.0029f,ALLOY,12);
    disc(p+d*.0032f,d,r*.49f,.0017f,RUBBER,6);
}
void helmet(){
    Scope S({},HEAD);
    // Rigid pressure shell and a laminated, wraparound visor.
    orb(V{-.026f,.005f,0},V{.194f,.213f,.206f},SHELL,88);
    auto window=[](float a,float h,float d){
        float phi=a*(1.18f-.147f*powf(fabsf(h),4));
        float theta=(h*.817f+.015f)*(1-.143f*powf(fabsf(a),6));
        return V{.024f+(.214f+d)*cosf(phi)*cosf(theta),(.213f+d)*sinf(theta)-.003f,(.21f+d)*sinf(phi)*cosf(theta)};
    };
    auto glass=[&](float size,float d,int m){
        patch(86,52,[&](float u,float v){return window(size*(1-2*u),size*(v*2-1),d);},m);
    };
    glass(1.109f,-.0092f,RUBBER);glass(1.019f,0,VISOR);
    for(int w=0;w<2;w++)for(float a:{-1.f,1.f}){
        auto border=[&](float k,float r,float rad,int m){
            strand(71,9,[&](float t){return w?window(k*(t*2-1),a*k,r):window(a*k,k*(t*2-1),r);},[=](float){return rad;},m);
        };
        border(1.077f,-.007f,.021f,SHELL_EDGE);
        border(1.039f,-.001f,.0111f,BRONZE);
        border(1.018f,.001f,.0082f,SEAL);
        border(1.001f,.001f,.0023f,ALLOY);
    }
    // Articulated sun hood with side hinges.
    patch(76,22,[&](float u,float v){
        float a=1.238f*(1-2*u),h=.717f+v*.84f+.064f*cosf(2*a);
        return V{.014f+.247f*cosf(a)*cosf(h),.224f*sinf(h),.222f*sinf(a)*cosf(h)};
    },CREAM);
    for(float i:{-1.f,1.f}){
        V z=Z*i,p=V{-.002f,.001f,.201f*i};
        disc(p,z,.086f,.022f,SEAL,60);
        disc(p+.012f*z,z,.073f,.017f,ALLOY,60,.59f);
        rim(p+.021f*z,z,.069f,.007f,.011f,SHELL,62);
        disc(p+.023f*z,z,.061f,.008f,RUBBER,56);
        disc(p+.028f*z,z,.046f,.007f,SHELL,48,.84f);
        rim(p+.031f*z,z,.038f,.0032f,.0041f,BRASS,48);
        disc(p+.031f*z,z,.021f,.008f,PLASTIC,36);
        fasteners(p+.029f*z,z,.054f,8,.0039f,ALLOY,.16f);
        wrap(V{-.107f,-.019f,.17f*i},V{.078f,.108f,.059f},.017f,SEAL);
        wrap(V{-.112f,-.022f,.191f*i},V{.071f,.094f,.032f},.011f,CREAM);
        for(int j=0;j<7;j++)box(V{-.108f,-.047f+.008f*j,.207f*i},V{.046f,.004f,.003f},RUBBER);
        V unit={.061f,.126f,.151f*i};
        {
            Scope E(move(unit)*turn(Z,-.144f));
            wrap(O,V{.146f,.049f,.063f},.009f,RUBBER);
            wrap(Y*.008f,V{.13f,.046f,.065f},.0067f,ALLOY,.84f);
            wrap(V{.014f,.012f,.002f*i},V{.111f,.047f,.065f},.008f,SHELL);
            for(int j=0;j<4;j++)box(V{-.028f+j*.017f,.012f,.034f*i},V{.008f,.028f,.006f},PLASTIC);
            disc(V{.072f,.008f,0},X,.023f,.014f,SEAL,32);
            rim(V{.081f,.008f,0},X,.0195f,.0035f,.006f,ALLOY);
            disc(V{.084f,.008f,0},X,.015f,.003f,LIGHT,32);
        }
        cord(p-z*.04f-X*.027f,p+z*.011f-X*.128f-Y*.097f,V{-.137f,-.186f,.181f*i},V{-.043f,-.17f,.108f*i},.011f,CABLE,24,9);
        for(float a:{-.64f,.54f}){
            V r=window(i*1.068f,a,-.008f);stud(r+z*.021f,z);
        }
    }
    // Chin catch and crown seams.
    wrap(V{.145f,-.158f,0},V{.082f,.041f,.156f},.015f,PLASTIC);
    wrap(V{.161f,-.163f,0},V{.06f,.034f,.112f},.009f,SHELL);
    for(int j=0;j<5;j++)box(V{.192f,-.163f,(j-2)*.016f},V{.004f,.016f,.009f},SEAL);
    for(float i:{-1.f,1.f})strand(57,7,[&](float u){
        float h=mixLinear(-.55f,1.75f,u);
        return V{-.024f-.19f*cosf(h),.009f+.206f*sinf(h),.063f*i};
    },[](float){return .0035f;},SHELL_EDGE);
}
void backpack(){
    wrap(V{-.194f,.312f,0},V{.181f,.606f,.439f},.033f,SEAL);
    wrap(V{-.263f,.305f,0},V{.162f,.64f,.446f},.028f,CREAM,.81f);
    wrap(V{-.327f,.332f,0},V{.078f,.54f,.398f},.022f,SHELL);
    wrap(V{-.349f,.345f,0},V{.048f,.419f,.332f},.016f,RUBBER);
    for(int i=0;i<16;i++)box(V{-.377f,.164f+.024f*i,0},V{.012f,.013f,.277f},ALLOY);
    for(float i:{-1.f,1.f}){
        V z=i*Z;
        wrap(V{-.239f,.296f,.212f*i},V{.15f,.53f,.067f},.02f,PLASTIC);
        wrap(V{-.241f,.304f,.224f*i},V{.139f,.488f,.074f},.013f,SHELL);
        wrap(V{-.252f,.485f,.257f*i},V{.082f,.081f,.014f},.007f,RUBBER);
        for(int j=0;j<5;j++)box(V{-.25f,.459f+.013f*j,.267f*i},V{.073f,.0055f,.009f},METAL);
        for(float y:{.073f,.417f,.563f}){
            wrap(V{-.265f,y,.227f*i},V{.154f,.034f,.082f},.006f,ALLOY,.556f);
            for(float x:{-.218f,-.316f})stud(V{x,y,.271f*i},z,.0051f);
        }
        wrap(V{-.232f,.33f,.256f*i},V{.107f,.109f,.021f},.008f,CREAM);
        wrap(V{-.236f,.336f,.266f*i},V{.073f,.067f,.009f},.006f,RUBBER);
        for(int k=0;k<3;k++)disc(V{-.263f+.021f*k,.351f,.273f*i},z,.0054f,.005f,k==0?SIGNAL:LIGHT,16,k==2?.06f:.85f);
        for(int j=0;j<8;j++)box(V{-.264f+j*.008f,.32f,.272f*i},V{.004f,.011f,.003f},j%4?BRASS:CARMINE);
        disc(V{-.246f,.193f,.268f*i},z,.051f,.016f,SEAL,40);
        rim(V{-.246f,.193f,.279f*i},z,.046f,.008f,.008f,ALLOY);
        disc(V{-.246f,.193f,.284f*i},z,.034f,.013f,PLASTIC,40);
        fasteners(V{-.246f,.193f,.286f*i},z,.042f,8,.0039f,BRASS);
        // Convoluted hoses run from the regulator to the ventral bridge.
        auto air=[&](float u){
            return cubic(V{-.247f,.194f,.28f*i},V{-.34f,-.073f,.366f*i},
                         V{.04f,-.112f,.27f*i},V{.164f,.139f,.167f*i},u);
        };
        strand(226,12,air,[](float t){return .0191f+.002f*cosf(T*t*51);},CABLE,.81f);
        for(int j=0;j<50;j++){
            float u=(j+.5f)/51;
            V p=air(u),a=norm(air(u+.003f)-air(u-.003f));
            disc(p,a,.0213f,.0042f,j<4||j>45?ALLOY:METAL,15,j<4||j>45?.93f:.49f);
        }
        for(float h:{.04f,.349f})cord(V{-.329f,h,.206f*i},V{-.41f,h,.254f*i},V{-.415f,h+.141f,.249f*i},V{-.322f,h+.146f,.227f*i},.008f,ALLOY,17,7);
        V p=V{-.267f,.62f,i*.169f};
        disc(p,Y,.027f,.043f,PLASTIC,28);
        rod(p+Y*.02f,p+Y*(i>0?.143f:.092f),.0081f,RUBBER,16,1,.004f);
        disc(p+Y*.027f,Y,.017f,.022f,ALLOY,24);
        disc(p+Y*(i>0?.146f:.095f),Y,.005f,.014f,CARMINE,18);
    }
    wrap(V{-.239f,.62f,0},V{.14f,.08f,.25f},.014f,PLASTIC);
    wrap(V{-.239f,.661f,0},V{.107f,.024f,.206f},.007f,CREAM);
}
void torso(){
    {
        Scope S({},PELVIS);
        orb(V{-.012f,.01f,0},V{.162f,.148f,.231f},SUIT,46,.73f,X,Y,Z,.68f);
        for(float i:{-1.f,1.f}){
            wrap(V{.032f,.016f,.206f*i},V{.18f,.148f,.067f},.026f,WEBBING);
            wrap(V{.045f,-.013f,.236f*i},V{.141f,.117f,.062f},.016f,SUIT,.81f);
            wrap(V{.044f,.026f,.251f*i},V{.15f,.057f,.049f},.01f,WEAVE);
            wrap(V{.045f,.013f,.277f*i},V{.036f,.053f,.011f},.005f,PLASTIC);
        }
    }
    Scope S({},CORE);
    {
        Scope A(turn(X,-Pi/2));
        Shell tunic{.026f,.525f,.213f,.224f,4.03f,.94f,.762f};
        tunic.make(SUIT,1,78,107);tunic.strip(.047f,.157f,WEBBING);tunic.strip(.607f,.651f,SEAL);
        tunic.seam(.169f,PIPING);tunic.seam(.319f,PIPING);
    }
    orb(V{-.015f,.47f,0},V{.167f,.119f,.274f},SUIT,46,.91f,X,Y,Z,.82f);
    for(float i:{-1.f,1.f}){
        V z=i*Z;
        auto route=[&](float u){
            return cubic(V{.164f,.093f,.127f*i},V{.148f,.406f,.185f*i},V{.107f,.641f,.1505f*i},V{-.148f,.561f,.17f*i},u);
        };
        patch(8,39,[&](float u,float v){return route(v)+z*((u-.5f)*.052f);},WEBBING);
        for(float a:{-.022f,.022f})strand(35,6,[&](float u){return route(u)+a*z;},[](float){return .0026f;},THREAD);
        wrap(V{.141f,.243f,.142f*i},V{.042f,.078f,.056f},.005f,ALLOY);
        wrap(V{.162f,.247f,.142f*i},V{.018f,.047f,.043f},.005f,WEBBING);
        disc(V{.15f,.117f,.161f*i},X,.046f,.066f,SEAL,36);
        disc(V{.186f,.117f,.161f*i},X,.041f,.021f,ALLOY,36);
        rim(V{.197f,.117f,.161f*i},X,.038f,.004f,.007f,BRASS);
        disc(V{.199f,.117f,.161f*i},X,.028f,.008f,CARMINE,36);
        for(int j=0;j<3;j++)cord(V{-.1505f,.472f,.174f*i},V{-.06f,.606f+j*.009f,.211f*i},V{.155f,.589f+j*.012f,.173f*i},V{.194f,.393f,.114f*i},.007f,j==1?BRONZE:SEAL);
    }
    wrap(V{.167f,.352f,0},V{.073f,.19f,.279f},.018f,RUBBER);
    wrap(V{.213f,.348f,0},V{.05f,.167f,.26f},.011f,CREAM);
    wrap(V{.238f,.374f,0},V{.009f,.067f,.178f},.004f,PANEL);
    for(int j=0;j<8;j++)box(V{.246f,.375f,(j-3.5f)*.019f},V{.003f,.022f+.016f*sinf(j),.009f},LIGHT,.43f);
    for(float i:{-1.f,1.f}){
        disc(V{.246f,.307f,.078f*i},X,.023f,.029f,ALLOY);
        disc(V{.261f,.307f,.078f*i},X,.014f,.006f,PLASTIC);
    }
    wrap(V{.175f,.101f,0},V{.051f,.127f,.113f},.008f,PLASTIC);
    for(int j=0;j<5;j++)box(V{.204f,.061f+.019f*j,0},V{.01f,.008f,.081f},METAL);
    disc(Y*.53f,Y,.185f,.077f,SEAL,64);
    for(int j=0;j<3;j++){
        disc(Y*(.534f+.019f*j),Y,.201f-j*.003f,.017f,j==0?ALLOY:j==1?RUBBER:SHELL,72);
        torus(Y*(.529f+.019f*j),Y,.199f-j*.003f,.0037f,BRONZE,70,7);
    }
    for(int j=0;j<12;j++){
        Scope D(turn(Y,j*T/12+.062f));
        wrap(V{0,.555f,.197f},V{.047f,.044f,.016f},.004f,j%3?METAL:SHELL);
        stud(V{0,.552f,.206f},Z,.004f);
    }
    backpack();
}
void hand(int offset,float side){
    Scope S({},GLOVE+offset);
    float a=side;
    // Reinforced knuckles and a curled thumb. The dorsal surface remains
    // visible when the astronaut knocks with the side of the fist.
    orb(V{0,0,.062f},V{.071f,.056f,.077f},WEAVE,36,1,X,Y,Z,.77f);
    orb(V{0,.031f*a,.059f},V{.065f,.031f,.051f},CERAMIC,32,.81f,X,Y,Z,.69f);
    for(int i=0;i<4;i++){
        float x=(1.5f-i)*.032f,q=1-.071f*fabsf(1.24f-i);
        V p={x,.025f*a,.086f},bend={x*1.13f,.028f*a,.14f*q+.004f},pad={x*1.12f,-.018f*a,.143f*q+.004f},curl={x,-.044f*a,.104f*q};
        rod(p,bend,.0197f,CREAM,18,.89f,.0176f);ball(bend,.0189f,PLASTIC,18);
        rod(bend,pad,.0193f,RUBBER,18,1,.0185f);ball(pad,.0185f,RUBBER,18);
        rod(pad,curl,.0184f,SEAL,18);ball(curl,.0178f,RUBBER,18);
        egg(p+Y*(.019f*a),bend+Y*(.015f*a),.0141f,.008f,SHELL,16,.81f);
        for(int j=0;j<4;j++)disc(mixLinear(bend,pad,.16f+j*.211f),norm(bend-pad),.0197f,.003f,TREAD,13);
        for(int j=0;j<3;j++)disc(mixLinear(p,bend,.283f+j*.183f),norm(bend-p),.0204f,.0031f,PIPING,13);
    }
    V a0={.051f,-.012f*a,.043f},a1={.073f,-.052f*a,.08f},a2={.039f,-.069f*a,.118f};
    rod(a0,a1,.026f,WEAVE,20);ball(a1,.025f,CREAM,20);rod(a1,a2,.024f,RUBBER,20,.8f,.022f);ball(a2,.022f,RUBBER,20);
    for(float x:{-.039f,0.f,.039f})cord(V{x*.61f,.05f*a,.028f},V{x,.062f*a,.042f},V{x,.062f*a,.074f},V{x,.052f*a,.093f},.0026f,PLASTIC,10,5);
    disc(O,Z,.069f,.032f,SEAL,48);trim(.013f,.07f,.009f,SHELL);trim(.024f,.068f,.005f,RUBBER);
}
void arms(int id,float a){
    {
        Scope S({},ARM+id);
        orb(V{0,0,.034f},V{.122f,.113f,.118f},SUIT,45,1,X,Y,Z,.92f);
        Shell upper{.021f,hum,.114f,.093f,3.387f+a,.85f,1.11f};
        upper.make(SUIT,1.11f);upper.strip(.236f,.266f,SEAL);upper.strip(.272f,.303f,REFLECTOR);
        upper.strip(.733f,.787f,WEAVE);
        upper.seam(.126f,PIPING);upper.seam(.37f,PIPING);
        // Embroidered eclipse insignia, geometric and unlettered.
        V p=V{0,.11f*a,.178f};
        wrap(p,V{.111f,.021f,.108f},.01f,WEBBING);
        disc(p+.013f*a*Y,Y,.0465f,.012f,SEAL,48);
        torus(p+.019f*a*Y,Y,.0425f,.0019f,THREAD,48,6);
        disc(p+.020f*a*Y,Y,.028f,.002f,REFLECTOR,42);
        disc(p+.022f*a*Y+.008f*X-.005f*Z,Y,.025f,.002f,PLASTIC,42);
        for(int k=0;k<3;k++)rod(p+V{-.035f,.024f*a,.008f+.006f*k},p+V{.034f,.024f*a,-.018f+.006f*k},.0016f,k?CARMINE:THREAD,7);
        orb(Z*hum,V{.093f,.09f,.085f},WEAVE,34);
        orb(V{-.071f,0,hum},V{.051f,.092f,.069f},KNEEPAD,26,1,X,Y,Z,.77f);
    }
    {
        Scope S({},FORE+id);
        Shell lower{.003f,rad-.034f,.092f,.076f,2.61f+a,.812f,1.015f};
        lower.make(SUIT);lower.strip(.27f,.348f,REFLECTOR);lower.strip(.354f,.399f,CARMINE);
        disc(Z*.024f,Z,.104f,.073f,WEBBING,54);
        for(int j=0;j<4;j++)trim(.001f+j*.016f,.104f,.008f,PLASTIC);
        lower.seam(.186f,PIPING);lower.seam(.397f,PIPING);
        disc(Z*(rad-.028f),Z,.079f,.074f,SEAL,52);
        for(int j=0;j<4;j++)trim(rad-.06f+.016f*j,.081f,.011f,j==2?BRASS:j==1?RUBBER:ALLOY);
        for(int i=0;i<24;i++){
            Scope C(turn(Z,T*i/24));
            box(V{.084f,0,rad-.043f},V{.006f,.011f,.012f},KNEEPAD);
        }
        V p={.015f,.084f*a,.151f};
        wrap(p,V{.116f,.053f,.118f},.011f,SEAL);
        wrap(p+.021f*a*Y,V{.103f,.028f,.108f},.007f,CREAM);
        wrap(p+.037f*a*Y,V{.082f,.009f,.071f},.004f,PANEL);
        for(int j=0;j<6;j++)box(p+V{-.024f+j*.009f,.042f*a,-.009f},V{.006f,.003f,.013f+.011f*sinf(j)},LIGHT,.38f);
        for(int j=0;j<4;j++)disc(p+V{-.03f+j*.02f,.038f*a,.043f},Y,.006f,.007f,j==1?SIGNAL:PLASTIC,12);
        for(float i:{-1.f,1.f})stud(p+V{.046f*i,.036f*a,-.041f},a*Y,.0037f);
    }
    hand(id,a);
}
void legs(int id,float a){
    {
        Scope S({},THIGH+id);
        Shell thigh{-.046f,femur,.139f,.107f,6.896f+a,.83f,1.09f};
        thigh.make(SUIT);thigh.strip(.285f,.378f,WEBBING);thigh.strip(.667f,.717f,WEBBING);
        thigh.seam(.126f,PIPING);thigh.seam(.34f,PIPING);
        V p={0,.119f*a,.205f};
        wrap(p,V{.176f,.056f,.184f},.023f,WEAVE);
        wrap(p+.022f*a*Y,V{.16f,.051f,.156f},.018f,SUIT,.81f);
        wrap(p+V{0,.041f*a,-.042f},V{.167f,.03f,.069f},.008f,PIPING);
        for(float d:{-.055f,.055f}){
            wrap(p+V{d,.051f*a,.003f},V{.021f,.018f,.131f},.004f,WEBBING);
            wrap(p+V{d,.062f*a,.018f},V{.026f,.011f,.031f},.003f,METAL);
        }
        orb(Z*femur,V{.122f,.114f,.12f},RUBBER,32);
        orb(V{.075f,0,femur},V{.069f,.112f,.115f},KNEEPAD,36,1,X,Y,Z,.66f);
        orb(V{.121f,0,femur},V{.031f,.086f,.092f},CERAMIC,26,.63f,X,Y,Z,.69f);
        for(int i=0;i<3;i++)beam(V{.154f,-.049f,femur-.042f+.04f*i},V{.154f,.049f,femur-.042f+.04f*i},.008f,PLASTIC);
        disc(Z*femur+.111f*a*Y,Y,.061f,.015f,SEAL,32);
        disc(Z*femur+.121f*a*Y,Y,.045f,.012f,ALLOY,32);
        disc(Z*femur+.131f*a*Y,Y,.037f,.008f,PLASTIC,32);
    }
    {
        Scope S({},CALF+id);
        Shell shin{-.034f,tibia-.037f,.102f,.099f,1.03f+a,.94f,1.09f};
        shin.make(SUIT);shin.strip(.29f,.35f,REFLECTOR);shin.strip(.593f,.648f,WEBBING);
        shin.strip(.69f,.91f,WEAVE);shin.seam(.24f,PIPING);shin.seam(.369f,PIPING);
        trim(tibia-.128f,.106f,.023f,RUBBER);
        disc(Z*(tibia-.06f),Z,.103f,.125f,SEAL,43);
        for(int i=0;i<7;i++)trim(tibia-.111f+.016f*i,.104f,.011f,i==2?METAL:KNEEPAD);
    }
    {
        Scope S({},BOOT+id);
        orb(V{.013f,.003f,0},V{.124f,.107f,.105f},SEAL,34,1,X,Y,Z,.86f);
        wrap(V{.056f,-.066f,0},V{.315f,.108f,.204f},.038f,WEAVE);
        wrap(V{.055f,-.112f,0},V{.344f,.052f,.212f},.018f,RUBBER);
        wrap(V{.049f,-.091f,0},V{.341f,.018f,.211f},.008f,SHELL_EDGE);
        wrap(V{.1505f,-.053f,0},V{.139f,.083f,.192f},.031f,KNEEPAD);
        for(int j=0;j<9;j++)for(float i:{-1.f,1.f}){
            float x=-.09f+j*.036f;
            beam(V{x,-.14f,.005f*i},V{x+.021f,-.14f,.095f*i},.021f,TREAD);
        }
        for(float i:{-1.f,1.f}){
            wrap(V{.015f,-.015f,.101f*i},V{.145f,.038f,.013f},.006f,PLASTIC);
            stud(V{-.026f,-.011f,.112f*i},Z*i,.0081f);
        }
        for(int j=0;j<3;j++)beam(V{.084f+.024f*j,.036f-.018f*j,-.077f},V{.084f+.024f*j,.036f-.018f*j,.077f},.013f,PLASTIC);
    }
}
void build(){
    seed=753;torso();helmet();
    for(int i=0;i<2;i++){arms(i*OTHER,i?-1.f:1.f);legs(i*OTHER,i?-1.f:1.f);}
}
}
