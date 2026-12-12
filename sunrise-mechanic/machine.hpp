#pragma once
#include "workshop.hpp"
namespace engine {
// Pitch radii are multiples of the common 32 mm module. Angular velocities follow the tooth count.
struct Wheel {V c;int teeth,spokes,metal;float speed,phase;};
constexpr float module=.032f;
const Wheel works[]={
    {{-.72f,1.61f,-.49f},37,8,BRASS,1.f,0},
    {{1.069f,1.712f,-.49f},19,6,STEEL,-37.f/19,.087f},
    {{-2.779f,1.384f,-.49f},28,7,COPPER,-37.f/28,.083f},
    {{-.275f,3.579f,-.49f},26,6,IRON,-37.f/26,.073f},
    {{-.052f,-.337f,-.49f},27,6,STEEL,-37.f/27,.039f},
    {{1.845f,.158f,-.49f},35,8,BRASS,37.f/35,.05f},
    {{-1.12f,2.16f,-1.46f},61,12,COPPER,-.494f,.02f},
    {{1.118f,2.22f,-1.46f},9,5,STEEL,3.346f,.01f},
    {{-2.68f,3.273f,-.02f},23,6,STEEL,1.34f,0},
    {{-2.096f,-.048f,.28f},27,6,BRASS,.87f,0},
};
void gear(V p,float radius,int teeth,int spokes,int mat,float z,float indexing=0){
    Scope centre(move(p)*turn(Z,indexing));
    float r=radius;
    float m=radius/teeth;
    float v=z*.5f;
    float h=r-m*1.22f;
    int n=teeth*3;
    rim(O,Z,h-r*.08f,.163f*r,z,mat,n);
    rim(Z*(v-.0001f),Z,h-r*.132f,.018f*r,.023f,STEEL,n);
    rim(Z*v,Z,h-.046f*r,.019f*r,.011f,NICKEL,n,.68f);
    torus(Z*(v*.89f),Z,h-.167f*r,r*.016f,IRON,n,7);
    for(int i=0;i<teeth;i++){
        float a=T*i/teeth;
        V x=radial(a-Pi*.5f),y=radial(a);
        Scope teethFrame(Frame{x,y,Z,y*h});
        // Slightly relieved tooth tips, steel contact lands.
        float f=rnd(.62f,1.09f);
        float height=m*2.32f;
        V c=V{0,height,0};
        V b=X*m*.959f,d=X*m*.578f;
        face(-b+Z*v,b+Z*v,c+d+Z*v,c-d+Z*v,Z,mat,f);
        face(b-Z*v,-b-Z*v,c-d-Z*v,c+d-Z*v,-Z,mat,f);
        for(float k:{-1.f,1.f}){
            V u=b*k,w=c+d*k;
            face(u+Z*v,u-Z*v,w-Z*v,w+Z*v,norm(X*k+Y*.171f),STEEL,f);
            rod(u+Z*v,w+Z*v,m*.039f,NICKEL,4,.71f);
        }
        box(c,V{m*1.147f,.006f,z},NICKEL,f*.6f);
        if(i%2==0)bolt(-Y*(r*.093f)+Z*v,Z,r*.012f,IRON);
    }
    for(int i=0;i<spokes;i++){
        float a=T*i/spokes;
        V x=radial(a),y=cross(Z,x);
        box(x*.536f*r,V{.617f*r,.088f*r,z*.68f},mat,.86f,x,y,Z);
        for(float k:{-.5f,.5f})box(x*.541f*r+y*(k*.099f*r),V{.615f*r,.018f*r,z*.932f},mat,1,x,y,Z);
        box(x*r*.471f+Z*v*.681f,V{r*.25f,r*.05f,.007f},INK,1,x,y,Z);
        bolt(x*.715f*r+Z*v*.732f,Z,r*.023f,STEEL);
    }
    disc(O,Z,r*.308f,z*1.174f,mat,38);
    rim(Z*v*1.22f,Z,r*.204f,.157f*r,z*.18f,STEEL,44);
    fasteners(Z*v*1.41f,Z,r*.225f,spokes,r*.023f,BRASS);
    disc(Z*v*1.56f,Z,r*.188f,z*.46f,INK,21);
    disc(Z*v*1.97f,Z,r*.135f,z*.31f,mat,9);
    rim(Z*v*2.36f,Z,r*.111f,r*.026f,z*.069f,NICKEL,36);
    disc(Z*v*2.42f,Z,r*.09f,z*.064f,IRON,32);
    for(int j=0;j<3;j++){
        V a=radial(T*j/3);
        box(a*.07f*r+Z*v*2.49f,V{r*.038f,r*.024f,.022f},INK,1,a,cross(Z,a),Z);
    }
}
void manifold(){
    V base=V{3.19f,.64f,-.692f};
    rounded(base,V{.62f,1.32f,.823f},.058f,ENAMEL);
    rounded(base+Z*.438f,V{.541f,1.198f,.084f},.035f,IRON);
    for(int i=0;i<6;i++){
        V q=V{2.98f,.148f+.088f*i,-.507f};
        disc(q,X,.058f,.274f,BRASS,14);
        rounded(base+V{0,.471f-i*.126f,.472f},V{.43f,.079f,.074f},.016f,i==1?STRIPE:STEEL);
    }
    V c=V{3.192f,1.31f,-.739f};
    for(int i=0;i<4;i++)disc(c+Y*.164f*i,Y,.35f-i*.047f,.154f,i%2?IRON:COPPER,30);
    rod(c+Y*.48f,c+Y*6.68f,.147f,STEEL,20);
    for(int j=0;j<6;j++){
        scaffold::flange(c+Y*(.74f+.92f*j),Y,.149f,IRON);
    }
    for(int j=0;j<3;j++){
        V a=c+Y*(.256f+.32f*j)-Z*.341f;
        cord(a,a-Z*.531f,a+X*1.9f-Z*1.142f,a+X*2.74f-Z*1.21f,.126f,STEEL,28,12);
        rod(a+X*2.73f-Z*1.21f,a+X*53.f-Z*1.21f,.126f,IRON,12);
    }
    for(float v:{-.24f,.24f}){
        V a=V{3.191f+v,.01f,-1.23f};
        beam(a,a+Y*7.87f,.096f,IRON,X);
        for(int j=0;j<7;j++)beam(a+Y*(j*1.089f),a+Y*(j*1.089f+1.089f)-X*(2*v),.061f,STEEL);
    }
}
}
namespace machine {
using namespace engine;
using namespace scaffold;
void feed(V start,float r,int count,int mat,float progress){
    Scope rack(move(start));
    V a=O;float cell=2.324f;
    for(int i=0;i<count;i++){
        float f=i+progress;
        V b=a-Z*cell;
        disc(a-Z*cell*.49f,Z,r*.87f,cell,mat,24);
        // Each ceramic insulator is followed by a short luminous section.
        float startTime=19.85f+.076f*f;
        int n=24;
        for(int j=0;j<7;j++){
            V u=a-Z*(.116f+.134f*j);
            disc(u,Z,r*(1.14f+.066f*cosf(j*Pi*.33f)),.046f,j%3==1?COPPER:IRON,n);
            disc(u-Z*.043f,Z,r*.935f,.059f,FLUX,n,startTime+j*.0087f);
        }
        rod(a-Z*.984f,b+Z*.192f,r*.936f,CURRENT,n,startTime+.063f);
        for(int j=0;j<7;j++){
            V x=radial(T*j/7)*.957f*r;
            rod(a+x-Z*.953f,b+x+Z*.131f,.017f,mat,7);
        }
        disc(b+Z*.177f,Z,r*1.08f,.112f,STEEL,n);
        disc(b+Z*.036f,Z,r*1.218f,.121f,mat,n);
        disc(b+Z*.11f,Z,r*1.195f,.036f,FLUX,n,startTime+.072f);
        if(i<5)fasteners(b+Z*.133f,Z,r*1.064f,10,.024f,NICKEL);
        a=b;
    }
}
void build(){
    seed=883;
    int j=0;
    for(auto wheel:works){
        V p=wheel.c;
        rod(p-Z*1.69f,p,.127f,IRON,16);
        Scope part({},COG+j++);
        gear(p,wheel.teeth*module,wheel.teeth,wheel.spokes,wheel.metal,.237f);
    }
    // Multiple reduction stages are visible behind the first set.
    for(int i=0;i<6;i++){
        V c=V{-.16f,1.348f,-3.1f-i*2.71f};
        rod(c-X*2.47f,c+X*.72f,.299f,STEEL,16);
        Scope part({},COG+10+i);
        gear(c,1.071f,28,7,i%2?BRASS:IRON,.231f);
    }
    for(int i=0;i<4;i++){
        V c=V{.81f+.847f*i,.47f+.044f*(i%2),-1.449f};
        feed(c,.346f,17,i%2?COPPER:STEEL,i*.31f);
    }
    for(int i=0;i<4;i++){
        V c=V{4.36f,.42f+.78f*i,-.391f};
        feed(c,.287f,17,i%2?COPPER:IRON,i*.459f);
    }
    for(int i=0;i<3;i++){
        V start=V{i*.18f-.222f,2.012f+i*.642f,-2.482f};
        feed(start,.272f,15,i%2?COPPER:BRASS,.1f*i);
    }
    for(int j=0;j<16;j++){
        V c=V{2,-.24f,-2.4f*j-1.29f};
        box(c,V{9,.334f,2.381f},MESH);
        for(int k:{-1,1}){
            V a=c+X*k*3.04f;
            box(a+Y*2.53f,V{.31f,5.78f,.38f},IRON);
            box(a+Y*2.53f+X*k*.121f,V{.073f,6.91f,.515f},STEEL);
            box(a+Y*3.73f,V{.318f,.297f,.52f},STRIPE);
            beam(a+Y*3.62f,a+Y*5.683f-X*k*1.48f,.21f,STEEL);
            if(j%2==0)disc(a+Y*3.96f,Z,.08f,.56f,WARM);
        }
        box(c+Y*5.638f,V{8.7f,.282f,.412f},STEEL);
        if(j%3==0)box(c+Y*5.487f,V{2.07f,.065f,.184f},COOL,.73f);
    }
    for(int j=0;j<8;j++){
        V a=V{-.235f+.653f*j,5.77f,2.f};
        rod(a,a-Z*43,.184f,j%3?IRON:COPPER,12);
        if(j%2==0)cord(a-Z*4,a-Y*1.54f-Z*7,a-Y*1.481f-Z*8,a-Z*9.8f,.036f,WIRE);
    }
    for(int j=0;j<5;j++){
        V u=V{-3.3f,3.78f+.22f*j,-2.14f};
        rod(u,u+X*4,.074f,STEEL,12);
        flange(u+X*1.41f,X,.074f,BRASS);
    }
    // The busbars terminate in a common distribution header. The return pipes turn under its base.
    V plate=V{2.04f,2.49f,-40.58f};
    rounded(plate,V{7.6f,7.41f,1.13f},.2f,IRON);
    for(int j=0;j<4;j++){
        V a=plate+Z*(.55f+.14f*j);
        rim(a,Z,2.633f-j*.38f,.32f,.312f,j%2?COPPER:STEEL,64);
        fasteners(a+Z*.207f,Z,2.633f-j*.38f,13,.041f,BRASS);
        rim(a+Z*.18f,Z,2.503f-j*.38f,.067f,.036f,FLUX,64,21.079f+j*.026f);
    }
    for(int i=0;i<9;i++){
        V a=plate+V{.17f*(i-4),0,.86f};
        box(a,V{.157f,1.393f-.048f*std::abs(i-4),.789f},STEEL);
        box(a+Z*.413f,V{.081f,1.212f-.055f*std::abs(i-4),.071f},FLUX,21.139f+i*.0089f);
    }
    for(int i=0;i<16;i++){
        V a=V{2,4.7f,-2.4f*i-1.03f};
        for(int k:{1,-1}){
            V b=a+X*k*2.31f;
            box(b,V{.72f,.41f,1.353f},INK);
            for(int j=0;j<3;j++)box(b+Z*.681f+Y*(j-.99f)*.092f,V{.47f,.031f,.036f},FLUX,19.836f+i*.078f);
        }
    }
    embers::build();
}
void pose(Shot &s,Poses &p){
    embers::pose(s,p,true);
    float t=s.time.x,u=std::max(0.f,t-19.419f);
    float a=-1.83f*(u-.253f*(1-expf(-u/.253f)));
    int i=0;for(auto b:works)p[COG+i++]=turn(Z,a*b.speed+b.phase,b.c);
    for(int j=0;j<6;j++)p[COG+10+j]=turn(Z,a*(j%2?-1.27f:1.52f),V{-.16f,1.348f,-3.1f-j*2.71f});
}
}
