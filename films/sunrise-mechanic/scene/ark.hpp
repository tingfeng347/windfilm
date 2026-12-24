#pragma once
#include "habitat.hpp"
namespace ark {
// The garden is re-rendered in the new camera, using exactly the same cross-section and city plan.
const V garden=V{-13,4.09f,0};
constexpr float factor=.0127f;
constexpr float R=habitat::span*factor,H=habitat::height*factor;
struct Section{
    float x,y,w,h,taper;
    V at(int i)const{
        float a=std::min(w,h)*taper;
        const float u[]={w-a,w,w,w-a,-w+a,-w,-w,-w+a};
        const float v[]={h,h-a,-h+a,-h,-h,-h+a,h-a,h};
        return V{x,v[i&7]+y,u[i&7]};
    }
};
void casing(V a,V b,V c,V d,V n,int m,float height,bool hardware){
    float f=rnd(.677,1.13);
    face(a+n*height,b+n*height,c+n*height,d+n*height,n,m,f);
    V u=norm(b-a+c-d),v=norm(d-a+c-b);
    face(a,b,b+n*height,a+n*height,-v,IRON,f);
    face(c,d,d+n*height,c+n*height,v,STEEL,f);
    face(a,d,d+n*height,a+n*height,-u,IRON,f);
    face(b,c,c+n*height,b+n*height,u,STEEL,f);
    if(!hardware||rnd()<.245f)return;
    float w=std::min(len(b-a),len(c-d)),h=std::min(len(d-a),len(c-b));
    if(w<.44f||h<.36f)return;
    V p=(a+b+c+d)*.25f+n*height;
    auto pad=[&](float x,float y,float dx,float dy,float z,int mat,float tone=1){
        box(p+u*w*x+v*h*y+n*(z*.462f),V{dx*w,dy*h,z},mat,tone,u,v,n);
    };
    float type=rnd();
    if(type<.167f){
        pad(.046f,0,.65f,.731f,.067f,INK);
        for(int i=0;i<6;i++)pad(.049f,(i-2.5f)*.106f,.611f,.052f,.145f,STEEL);
    }else if(type<.43f){
        for(int i=0;i<4;i++)for(int j=0;j<2;j++){
            float x=(i-1.5f)*.185f,y=(j-.5f)*.341f;
            float height=rnd(.06,.291f);
            auto material=rnd()<.44f?STEEL:HULLGRAY;
            pad(x,y,.164f,.293f,height,material,rnd(.51,1.16));
        }
        if(rnd()<.39f)pad(0,.38f,.789f,.037f,.07f,WARM);
    }else if(type<.63f){
        pad(.09f,0,.51f,.84f,.051f,HULLGRAY);
        pad(-.17f,-.14f,.052f,.46f,.143f,HULLRED);
        pad(-.05f,.338f,.309f,.027f,.098f,INK);
        pad(.16f,-.217f,.218f,.212f,.09f,STEEL);
    }else if(type<.83f){
        pad(0,.088f,.877f,.188f,.067f,INK);
        for(int i=0;i<6;i++)if(rnd()<.79f){
            auto material=rnd()>.36f?WARM:COOL;
            pad((i-2.5f)*.138f,.09f,.097f,.089f,.082f,material,rnd(.42f,1.24f));
        }
    }else{
        pad(.33f,.0f,.061f,.78f,.09f,BRASS);
        pad(-.28f,.0f,.121f,.84f,.14f,STEEL);
        pad(-.19f,.0f,.046f,.79f,.144f,INK);
        if(rnd()<.42f)pad(.0f,.0f,.114f,.93f,.022f,HULLRED);
    }
}
// Plate strips follow the changing cross-section. Inset surfaces remain visible between them.
void vessel(std::initializer_list<Section> sections,int mat,float grid,bool detailing=true){
    auto end=sections.end()-1;
    for(auto p:{sections.begin(),end}){
        V n=p==end?X:-X;
        for(int i=0;i<8;i++)face(V{p->x,p->y,0},p->at(i),p->at(i+1),V{p->x,p->y,0},n,mat);
    }
    for(auto p=sections.begin();p!=end;p++){
        for(int j=0;j<8;j++){
            V a=p->at(j),b=p[1].at(j),c=p[1].at(j+1),d=p->at(j+1);
            V n=norm(cross(b-a,d-a));
            if(dot(n,a-V{p->x,p->y,0})<0)n=-n;
            face(a,b,c,d,n,INK);
            float w=std::max(len(b-a),len(c-d)),h=std::max(len(d-a),len(c-b));
            int cols=std::max(1,int(w/grid+.485f)),rows=std::max(1,int(h/grid+.58f));
            auto get=[&](float u,float v){return mixLinear(mixLinear(a,b,u),mixLinear(d,c,u),v);};
            for(int y=0;y<rows;y++)for(int x=0;x<cols;x++){
                float l=(x+.015f)/cols,r=(x+.985f)/cols,f=(y+.016f)/rows,t=(y+.984f)/rows;
                int type=mat;
                if(rnd()<.125f)type=HULLGRAY;
                if(mat==HULL&&rnd()<.049f)type=HULLRED;
                casing(get(l,f),get(r,f),get(r,t),get(l,t),n,type,rnd(.07f,.209f),detailing);
            }
        }
    }
}
void mast(V a,float L,V axis=Y,float r=.13f){
    rod(a,a+axis*L,r,STEEL,7,.887f,r*.233f);
    for(int k=0;k<4;k++)disc(a+axis*(L*(.075f+.11f*k)),axis,r*(k==0?2.7f:1.47f),L*.045f,k==1?BRASS:IRON,9);
    disc(a+axis*L,axis,r*.637f,r*1.28f,BEACON,8);
}
void outerHull(){
    vessel({{-65,1.18f,1.25f,1.97f,.6f},{-60,.49f,4.31f,3.32f,.56f},{-48,-.72f,7.85f,5.1f,.81f},
            {-39,-1.76f,9.13f,5.74f,.91f},{-22,-3,12.13f,6.41f,.88f},{-.32f,-3.1f,11.35f,6.37f,.77f},
            {12.6f,-1.296f,8.88f,5.72f,.73f},{19,.1f,7.25f,4.381f,.7f},{32,0,6.89f,4.48f,.56f},{46,0,8.382f,5.69f,.731f}},
            HULL,2.58f);
    // Raised armoured prow, lower cargo bays and recessed observation decks.
    vessel({{-62,3.48f,2.26f,1.26f,.59f},{-54,4.1f,5.26f,2.08f,.35f},{-49,4.381f,5.32f,2.03f,.54f},{-42,4.12f,4.25f,.528f,.56f}},HULL,1.66f);
    vessel({{-47,-5.71f,3.4f,1.16f,.52f},{-29,-8.21f,8.12f,3.46f,.7f},{-7,-8.52f,8.17f,3.11f,.74f},{9,-6.11f,4.8f,2.37f,.683f}},HULLGRAY,1.9f);
    vessel({{9.6f,3.71f,3.51f,.93f,.61f},{19.3f,4.77f,5.369f,2.1f,.68f},{36.1f,5.97f,5.416f,2.421f,.41f},{43.1f,5.371f,3.879f,1.81f,.6f}},HULLGRAY,1.617f);
    rod(V{-72.31f,1.8f,0},V{-57,1.8f,0},.159f,BRASS);
    for(int k=0;k<4;k++)disc(V{-66.31f-.933f*k,1.8f,0},X,.631f-.071f*k,.43f,STEEL,12);
    mast(V{-67.4f,1.8f,0},7.88f,-X,.16f);
    for(int k:{-1,1}){
        V a=V{-59,4.23f,k*4.751f};
        box(a+X*3.11f,V{8.1f,1.361f,1.552f},INK);
        box(a+X*3.11f-Y*.58f,V{9.1f,.21f,1.78f},BRASS);
        for(int i=0;i<17;i++){
            box(a+X*(i*.443f-.2f)+Z*(.785f*k),V{.332f,.591f,.112f},i%7?WARM:INK,.76f);
        }
        for(int i=0;i<4;i++){
            V c={-44.27f+1.88f*i,4.09f,k*1.62f};
            mast(c,2.8f+1.33f*(i%3),Y,.122f);
        }
        for(int i=0;i<10;i++){
            V c=V{-38.f+i*3.52f,-7.41f,8.19f*k};
            box(c,V{3.16f,2.21f,1.43f},i%3?STEEL:HULLRED);
            for(int j=0;j<7;j++)box(c+X*(j-3)*.413f+Z*k*.721f,V{.215f,2.14f,.36f},IRON);
            if(i%2==0)box(c+Y*.673f+Z*k*.932f,V{2.98f,.139f,.21f},COOL,.63f);
        }
        for(int j=0;j<5;j++){
            V a=V{12,2.367f-.75f*j,k*7.772f};
            rod(a,a+X*32,.263f,j%3?STEEL:COPPER,12);
            for(int i=0;i<12;i++)disc(a+X*(2.53f*i),X,.332f,.317f,IRON,12);
        }
    }
    for(int i=0;i<5;i++){
        V u=V{-18.5f+i*2.5f,-11.4f,0};
        mast(u,6.8f-i*.671f,-Y,.18f);
    }
    mast(V{-51,6.27f,-.53f},4.85f);
}
void conservatory(){
    // Circular drydock with exposed compressors, promenade windows and load-bearing ribs.
    Scope g(move(garden));
    rod(-Y*9,Y*.03f,15.17f,HULLGRAY,96,1,R+.87f);
    for(int j=0;j<6;j++){
        float y=-8.64f+1.39f*j,r=16.48f+j*1.256f;
        disc(Y*y,Y,r,.81f,j%2?HULL:IRON,96);
        disc(Y*(y+.477f),Y,r*.992f,.14f,j%2?BRASS:HULLRED,96);
    }
    disc(-Y*.81f,Y,R+1.36f,1.43f,INK,132);
    rim(-Y*.02f,Y,R+.844f,2.01f,.74f,HULL,124);
    rim(Y*.381f,Y,R+.57f,.54f,.289f,BRASS,128);
    for(int i=0;i<84;i++){
        V n=az(T*i/84),u=cross(Y,n);
        V a=n*(R+1.54f)-Y*.53f;
        box(a,V{1.611f,1.53f,.651f},i%5?HULLGRAY:HULLRED,1,u,Y,n);
        box(a+n*.34f,V{1.385f,.76f,.17f},INK,.84,u,Y,n);
        for(int j=0;j<4;j++)if(rnd()>.16f)
            box(a+n*.431f+u*(j-1.5f)*.312f,V{.216f,.319f,.091f},i%3?WARM:COOL,rnd(.46f,1.24f),u,Y,n);
        beam(a-n*.4f-Y,a-n*7.54f-Y*8.15f,.466f,i%4?HULLGRAY:HULL,u,.71f);
        if(i%3==0){
            box(a-Y*1.31f,V{1.43f,3.88f,1.051f},HULL,1,u,Y,n);
            box(a-Y*1.8f+n*.561f,V{1.14f,1.367f,.144f},HULLRED,1,u,Y,n);
            disc(a+Y*.82f,Y,.48f,.588f,STEEL,10);
            if(i%2)mast(a+Y,1.73f,Y,.069f);
        }
    }
    auto arc=[](float a,float b){return az(a)*(R*cosf(b))+Y*(H*sinf(b));};
    for(int i=0;i<20;i++){
        float a=T*i/20+.24f;
        V n=az(a),w=cross(Y,n);
        for(int j=0;j<17;j++){
            float b=(Pi*.493f)*j/17;
            V start=arc(a,b),end=arc(a,b+Pi*.493f/17);
            V u=norm(end-start),v=cross(w,u);
            beam(start,end,.271f,i%5==0?HULL:IRON,v,.399f);
            if(j%3==0)box(start,V{.456f,.241f,.52f},BRASS,1,w,u,v);
            if(j==3||j==9)box(start+v*.27f,V{.253f,.371f,.19f},WARM,.71,w,u,v);
        }
    }
    for(int i=0;i<4;i++){
        float v=.242f+i*.332f;
        rim(Y*H*sinf(v),Y,R*cosf(v),.243f,.164f,i==0?BRASS:IRON,112);
    }
    disc(Y*(H-.096f),Y,3.94f,.853f,IRON,53);
    disc(Y*(H+.346f),Y,3.39f,.27f,HULL,53);
    disc(Y*(H+.53f),Y,2.08f,.196f,BRASS,47);
    torus(Y*(H+.63f),Y,1.93f,.063f,WARM,54);
    // The luminous rear surface, in front of which the city has physical depth.
    { Scope world(turn(Y,.51f));
        channel=733;
        patch(96,43,[&](float u,float v){return arc((u-.5f)*Pi+Pi,v*Pi*.499f)*.993f;},SKYLIGHT);
        Scope miniature(Frame{X*factor,Y*factor,Z*factor,-habitat::centre*factor});
        channel=731;
        habitat::landscape(true);
        channel=732;
        habitat::lightEngine();
    }
}
// Inboard power trunk and folded radiators.
void fins(int side){
    V p=V{29.16f,1.38f,5.2f*side};
    V v=norm(V{.33f,.273f,.97f*side}),u=norm(cross(Y,v))*float(side),n=norm(cross(v,u))*float(side);
    for(int i=0;i<3;i++){
        V b=p+u*(i-1)*4.68f;
        rod(b,b+v*24,.244f,STEEL,12);
        for(int j=0;j<11;j++)disc(b+v*(1.58f+j*1.92f),v,.284f,.35f,BRASS,10);
    }
    for(int i=0;i<2;i++)for(int j=0;j<7;j++){
        V a=p+u*(i-.5f)*4.66f+v*(5.09f+j*2.699f);
        box(a,V{4.257f,2.541f,.162f},ARRAY,.8f+.16f*(i%2),u,v,n);
        box(a+n*.094f,V{.081f,2.53f,.052f},BRASS,1,u,v,n);
        box(a-n*.096f,V{4.25f,.14f,.096f},IRON,1,u,v,n);
    }
    mast(p+v*23.3f,4.172f,v,.098f);
    V b=V{14,-2.82f,7.86f*side},z=norm(V{.56f,-.66f,.78f*side});
    V x=norm(cross(Y,z))*float(side),y=norm(cross(z,x))*float(side);
    for(int i=0;i<4;i++){
        V h=b+x*(3.11f*i);
        beam(h,h+z*(15-i),.28f,HULL,y,.431f);
        if(i<3)for(int j=0;j<4;j++)box(h+x*1.55f+z*(4.28f+j*2.492f),V{2.958f,2.27f,.217f},ARRAY,.671f,x,z,y);
    }
}
V nozzle(int i){
    return i==0?V{62,1,0}:V{57,1+(i<=2?5.36f:-5.36f),i%2?7.5f:-7.5f};
}
float bore(int i){return i==0?5.34f:3.43f;}
void drive(int index){
    V P=nozzle(index);float r=bore(index);
    Scope F(Frame{Y*r,Z*r,X*r,P});
    rod(-Z*6,-Z*3.31f,.527f,HULLGRAY,32,1,1.03f);
    rod(-Z*3.31f,-Z*1.55f,1.03f,HULLGRAY,32,1,.752f);
    rod(-Z*1.55f,-Z*.094f,.752f,IRON,40,1,1.036f);
    for(int i=0;i<6;i++){
        float z=-3.433f+.261f*i;
        float s=1.12f-i*.043f;
        disc(Z*z,Z,s,.17f,i==2?HULLRED:STEEL,44);
        disc(Z*(z+.091f),Z,s+.031f,.034f,HULL,40);
    }
    for(int i=0;i<20;i++){
        V u=radial(i*T/20),v=cross(Z,u);
        V a=-Z*1.773f+u*.85f,b=-Z*.104f+u*1.057f;
        beam(a,b,.21f,i%3?HULLGRAY:HULL,v,.192f);
        beam(a+u*.084f,b+u*.084f,.086f,INK,v,.135f);
        if(i%2==0)beam(a+u*.148f,b+u*.148f,.061f,STEEL,v,.036f);
        rod(-Z*4.34f+u*.934f,-Z*2.81f+u*1.026f,.056f,COPPER,7);
    }
    rim(-Z*.207f,Z,1.041f,.156f,.173f,HULL,56);
    rim(-Z*.052f,Z,1.068f,.146f,.176f,IRON,56);
    rim(Z*.038f,Z,1.026f,.069f,.073f,BRASS,64);
    fasteners(Z*.074f,Z,1.024f,23,.02f,STEEL);
    disc(-Z*.048f,Z,.989f,.13f,THRUSTER,72,index+1);
}
void spine(){
    for(int side:{1,-1}){
        V p=V{37.61f,.269f,7.267f*side};
        for(int j=0;j<2;j++){
            V a=p+Y*(j?5.237f:-5.521f);
            for(int i=0;i<4;i++){
                box(a+X*i*2.7f,V{2.673f,4.62f,4.64f},i%2?HULLGRAY:HULL);
                for(int k=0;k<8;k++){
                    box(a+X*i*2.7f+Y*(k-3.5f)*.502f+Z*(side*2.372f),V{2.45f,.253f,.52f},STEEL);
                }
                if(i==2)box(a+X*i*2.7f+Z*(side*2.39f),V{.771f,4.66f,.722f},HULLRED);
            }
        }
        for(int i=0;i<7;i++){
            V a=p+X*1.81f*i+Z*(2.01f*side);
            box(a,V{.285f,11.41f,.349f},STEEL);
            box(a+Z*.23f*side,V{1.74f,1.76f,1.77f},HULLGRAY);
            box(a+Z*1.19f*side,V{1.52f,1.48f,.43f},i%3?IRON:HULL);
        }
    }
    for(int i=0;i<9;i++){
        float h=3.6f+.61f*i;
        V u=V{19.02f+i*2.506f,7,1.14f};
        rod(u,u+Y*h,.84f,i%2?STEEL:IRON,12);
        mast(u+Y*h,h*.43f,Y,.11f);
        disc(u+Y*(h-1.2f),Y,.93f,.17f,BRASS,18);
    }
    for(int i=0;i<5;i++)drive(i);
}
void build(){
    seed=46127;
    outerHull();conservatory();fins(1);fins(-1);spine();
}
void pose(Shot &s,Poses &){
    s.working=q(garden,R);s.data.x=H;s.data.y=factor;
}
}
