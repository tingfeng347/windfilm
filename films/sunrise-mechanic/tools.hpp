#pragma once
#include "gestures.hpp"
namespace shop {
using namespace action;
void ratchet(){
    Scope k({},WRENCH);
    disc(O,Z,.0435f,.023f,NICKEL,48);
    rim(Z*.011f,Z,.037f,.0065f,.009f,STEEL,42);
    disc(Z*.013f,Z,.029f,.008f,INK,36);
    disc(Z*.019f,Z,.018f,.012f,BRASS,32);
    torus(Z*.021f,Z,.0176f,.002f,STEEL,37);
    disc(Z*.026f,Z,.0091f,.009f,NICKEL,18);
    for(int i=0;i<24;i++){
        V a=radial(T*i/24);
        rod(a*.021f+Z*.017f,a*.027f+Z*.017f,.0011f,STEEL,6);
    }
    disc(-Z*.017f,Z,.033f,.018f,STEEL,28);
    rim(-Z*.031f,Z,.026f,.012f,.018f,NICKEL,12);
    for(float a:{-.91f,.91f})bolt(radial(a)*.0345f+Z*.015f,Z,.0035f,BRASS);
    rounded(X*.107f,V{.173f,.036f,.022f},.009f,NICKEL);
    rounded(X*.079f+Z*.011f,V{.084f,.022f,.002f},.00091f,STEEL);
    decal(X*.078f+Z*.0121f,X*.061f,Y*.018f,13,-.8f);
    rounded(X*.185f,V{.129f,.05f,.041f},.019f,GLOVE);
    for(int i=0;i<12;i++){
        float x=.131f+.0095f*i;
        rounded(X*x,V{.0048f,.053f,.042f},.002f,i==0||i==11?BRASS:LEATHER);
    }
    disc(X*.251f,X,.022f,.012f,BRASS,20);
}
void kit(){
    Scope a(move(boxCentre));
    rounded(-Y*.047f,V{.628f,.066f,.302f},.011f,OLDRED);
    box(-Y*.011f,V{.593f,.031f,.288f},RUBBER);
    for(int k:{-1,1}){
        rounded(Z*(k*.145f),V{.627f,.16f,.018f},.008f,OLDRED);
        rounded(X*(k*.307f),V{.018f,.161f,.297f},.008f,OLDRED);
        rod(V{-.311f,.076f,k*.144f},V{.311f,.076f,k*.144f},.0081f,STEEL,10);
        rod(V{k*.307f,.076f,-.144f},V{k*.307f,.076f,.144f},.0081f,STEEL,10);
        V center=V{k*.206f,.044f,.161f};
        rounded(center,V{.056f,.081f,.017f},.008f,BRASS);
        rounded(center+Z*.013f,V{.035f,.063f,.012f},.005f,IRON);
        for(int j:{-1,1}){
            bolt(center+Z*.012f+V{.0211f*j,-.03f,0},Z,.004f,NICKEL);
            V p=X*(k*.298f)+Z*.131f*j;disc(p,Y,.013f,.157f,RUST,12);
        }
    }
    {
        Scope cover(turn(X,-.30f,V{0,.07f,-.149f}));
        rounded(V{0,.217f,-.164f},V{.631f,.293f,.038f},.018f,OLDRED);
        rounded(V{0,.215f,-.141f},V{.57f,.246f,.011f},.0053f,LEATHER);
        for(int i=0;i<8;i++){
            V p=V{-.236f+.066f*i,.252f,-.127f};
            float length=.098f-.0036f*i;
            rod(p-Y*length,p+Y*length*.5f,.009f,NICKEL,9);
            rim(p+Y*length*.61f,Z,.016f,.013f,.022f,STEEL,12);
            disc(p+Y*length*.61f,Z,.01f,.012f,INK,6);
            rounded(p-Y*.041f,V{.047f,.039f,.029f},.005f,GLOVE);
            bolt(p-Y*.047f+Z*.015f,Z,.004f,BRASS);
        }
        rounded(V{0,.377f,-.166f},V{.231f,.03f,.031f},.013f,RUBBER);
        for(float k:{1.f,-1.f})rod(V{k*.113f,.323f,-.166f},V{k*.113f,.376f,-.166f},.011f,BRASS,12);
    }
    decal(Y*.004f+Z*.1546f,X*.207f,Y*.104f,2);
    for(int i=0;i<6;i++){
        V a=V{.246f,.032f,i*.045f-.105f};
        rim(a,Y,.018f,.007f,.067f,STEEL,9);
        disc(a,Y,.014f,.041f,INK,6);
        disc(a-Y*.008f,Y,.022f,.011f,BRASS,12);
    }
    for(int j:{-1,1}){
        V a=V{.16f*j,.043f,.087f};box(a,V{.039f,.033f,.119f},INK);
    }
    for(int i=0;i<3;i++){
        V p=V{-.221f,.047f,-.1f+.037f*i};
        rounded(p,V{.132f,.033f,.035f},.015f,i%2?INK:WARNING);
        rod(p+X*.062f,p+X*.349f,.006f,NICKEL,12);
        disc(p+X*.07f,X,.016f,.011f,BRASS,12);
    }
    for(int j=0;j<8;j++){
        V p=V{-.215f+.057f*j,.017f,.082f+.022f*cosf(j)};
        bolt(p,Y,.013f,BRASS);
    }
    // Folding workbench with a shallow tray.
    rounded(-Y*.100f,V{.703f,.042f,.371f},.017f,IRON);
    for(float x:{-.265f,.265f}){
        V p=V{x,-.102f,0};
        rod(p+Z*.11f,p-Y*.51f-Z*.11f,.019f,STEEL);
        rod(p-Z*.11f,p-Y*.51f+Z*.11f,.019f,STEEL);
        box(p-Y*.547f,V{.086f,.108f,.301f},IRON);
    }
}
void gauge(V center,float r,int id){
    Scope f(move(center));
    disc(O,Z,r,.053f,INK,44);
    rim(Z*.022f,Z,r*.943f,r*.12f,.032f,BRASS,48);
    disc(Z*.027f,Z,r*.873f,.015f,IVORY,48);
    decal(Z*.035f,X*(1.72f*r),Y*(1.72f*r),7,-1);
    for(int i=0;i<6;i++){
        V a=radial(2.75f+i*.101f);
        rod(Z*.036f+a*(r*.51f),Z*.036f+a*(r*.679f),.0011f,OLDRED,6);
    }
    {
        Scope needle({},id);
        rod(Z*.038f-X*r*.156f,Z*.038f+X*r*.73f,.0024f,OLDRED,8,1,.00082f);
    }
    disc(Z*.038f,Z,r*.112f,.008f,INK,24);
    disc(Z*.043f,Z,r*.064f,.003f,BRASS,16);
    fasteners(Z*.038f,Z,r*.945f,6,r*.036f,NICKEL);
}
void capsule(bool spent){
    Scope unit({},spent?SPENT:CELL);
    int metal=spent?IRON:BRASS;
    float k=spent?-1:1;
    // Bayonet fitting and a brass cage around the incandescent charge.
    disc(-Z*.109f,Z,.074f,.102f,INK,40);
    for(int i=0;i<7;i++)disc(-Z*(.076f+i*.011f),Z,.081f,.006f,metal,40);
    disc(-Z*.067f,Z,.093f,.024f,metal,48);
    disc(-Z*.049f,Z,.091f,.009f,STEEL);
    orb(-Z*.001f,V{.068f,.068f,.099f},spent?DEADCELL:PLASMA,48);
    for(int i=0;i<10;i++){
        float a=T*i/10;
        V v=radial(a);
        rod(v*.078f-Z*.051f,v*.086f+Z*.044f,.0044f,metal,10);
        if(!spent)rod(v*.069f-Z*.039f,v*.07f+Z*.039f,.0018f,GOLD,8);
    }
    rim(Z*.041f,Z,.075f,.024f,.017f,IRON,48);
    rim(Z*.053f,Z,.076f,.032f,.021f,metal,48);
    rim(Z*.069f,Z,.066f,.009f,.012f,NICKEL,48);
    torus(Z*.061f,Z,.084f,.0032f,spent?RUST:GOLD);
    fasteners(Z*.065f,Z,.078f,10,.0041f,STEEL);
    // The luminous centre and its guard are legible from the operator's side.
    for(int i=0;i<5;i++){
        float a=T*i/5+.26f;
        V b=radial(a),d=radial(a+.25f);
        cord(b*.065f+Z*.071f,b*.047f+Z*.102f,d*.037f+Z*.105f,d*.017f+Z*.105f,.0028f,metal,11,6);
    }
    torus(Z*.105f,Z,.017f,.0027f,metal,22);
    disc(Z*.105f,Z,.014f,.004f,spent?RUBBER:BULB,18);
    rod(X*(k*.081f)+Z*.055f,X*(k*.154f)+Z*.055f,.018f,metal,16);
    for(int i=0;i<6;i++)disc(X*(k*(.097f+i*.008f))+Z*.055f,X,.021f,.004f,STEEL,18);
    disc(X*(k*.155f)+Z*.055f,X,.023f,.009f,metal);
}
void lockDoor(){
    Scope lid({},HATCH);
    V p=V{.066f,1.31f,-.002f};
    rounded(p,V{.951f,.861f,.058f},.025f,RUST);
    rounded(p+Z*.025f,V{.942f,.85f,.028f},.013f,CHIP,.85f);
    rounded(p+Z*.036f,V{.863f,.773f,.019f},.008f,IRON);
    rounded(p+Z*.042f,V{.843f,.754f,.017f},.008f,ENAMEL);
    for(int j:{1,-1}){
        for(int i=0;i<=8;i++)bolt(p+V{(i-4)*.105f,.406f*j,.039f},Z,.009f,STEEL);
        for(int i=1;i<8;i++)bolt(p+V{.451f*j,(i-4)*.101f,.039f},Z,.009f,STEEL);
        rounded(p+Y*j*.341f+Z*.053f,V{.725f,.043f,.014f},.006f,STRIPE);
        rounded(p+X*.45f+Y*j*.258f+Z*.051f,V{.094f,.129f,.027f},.006f,RUST);
        for(float i:{-.036f,.036f})bolt(p+X*.433f+Y*(j*.258f+i)+Z*.067f,Z,.01f,BRASS);
        disc(p+X*.478f+Y*j*.258f+Z*.05f,Y,.031f,.16f,STEEL,19);
    }
    // Inset maintenance plate. No indication of what lies outside the city.
    V label=p+V{.0f,.158f,.059f};
    rounded(label,V{.296f,.211f,.018f},.008f,BRASS,.74f);
    rounded(label+Z*.011f,V{.274f,.19f,.012f},.005f,INK);
    decal(label+Z*.0176f,X*.242f,Y*.16f,2);
    for(int k:{-1,1})for(int j:{-1,1})bolt(label+V{.127f*k,.086f*j,.019f},Z,.005f,NICKEL);
    V caution=p+V{.228f,-.043f,.057f};
    rounded(caution,V{.173f,.203f,.012f},.005f,WARNING);
    decal(caution+Y*.027f+Z*.0067f,X*.157f,Y*.136f,9,-.56f);
    decal(caution-Y*.067f+Z*.0067f,X*.106f,Y*.044f,3,-.65f);
    for(int j=0;j<7;j++){
        float y=-.241f+j*.034f;
        V a=p+V{-.059f,y,.055f};
        rounded(a,V{.323f,.022f,.015f},.006f,INK);
        rounded(a+V{0,.008f,.007f},V{.335f,.017f,.021f},.007f,CHIP);
    }
    V L=lock-Z*.031f;
    disc(L,Z,.074f,.018f,INK,42);rim(L+Z*.005f,Z,.063f,.014f,.019f,BRASS,38);
    fasteners(L+Z*.016f,Z,.064f,7,.005f,NICKEL);
    disc(L+Z*.012f,Z,.042f,.024f,NICKEL,24);
    disc(L+Z*.019f,Z,.025f,.031f,IRON,6);
    disc(L+Z*.028f,Z,.012f,.022f,BRASS,7);
    V plaque=p+V{.232f,-.239f,.058f};
    rounded(plaque,V{.193f,.086f,.011f},.005f,IVORY,.54);
    decal(plaque+Z*.0057f,X*.168f,Y*.071f,8,-1);
    // Plain back of the door with a ribbed seal and a holder.
    for(int j:{1,-1}){
        box(p-Z*.032f+X*.431f*j,V{.017f,.789f,.017f},INK);
        box(p-Z*.032f+Y*.389f*j,V{.86f,.017f,.017f},INK);
    }
    for(int i=-2;i<=2;i++)box(p-Z*.041f+X*(i*.151f),V{.019f,.688f,.024f},CHIP);
}
void socket(){
    Scope mount(move(cell));
    disc(-Z*.143f,Z,.210f,.151f,IRON,46);
    rim(-Z*.086f,Z,.174f,.065f,.123f,COPPER,64);
    rim(-Z*.051f,Z,.142f,.029f,.11f,INK,54);
    rim(-Z*.014f,Z,.179f,.037f,.024f,STEEL,56);
    torus(-Z*.004f,Z,.16f,.006f,BRASS,52);
    fasteners(-Z*.002f,Z,.185f,14,.0103f,NICKEL);
    rim(-Z*.114f,Z,.105f,.031f,.088f,INK,48);
    torus(-Z*.061f,Z,.108f,.005f,NICKEL);
    disc(-Z*.065f,Z,.113f,.013f,RUBBER,44);
    disc(-Z*.052f,Z,.061f,.016f,STEEL);
    disc(-Z*.046f,Z,.05f,.023f,INK,13);
    for(int j=0;j<12;j++){
        V a=radial(T*j/12);
        rod(a*.070f-Z*.056f,a*.107f-Z*.058f,.009f,BRASS,6);
        V x=radial(T*j/12+.256f);
        box(x*.105f-Z*.023f,V{.026f,.031f,.049f},RUST,1,x,cross(Z,x),Z);
    }
    for(int j=0;j<44;j++){
        V a=radial(T*j/44);
        box(a*.15f,V{.007f,.013f,.012f},j%2==0?THROAT:BRASS,float(j)/44,cross(a,Z),a,Z);
    }
    for(int j=0;j<27;j++){
        V a=radial(T*j/27);
        box(a*.206f-Z*.123f,V{.025f,.039f,.138f},j%2?STEEL:INK,.81f,cross(a,Z),a,Z);
    }
}
void breaker(){
    {
        Scope back(move(pivot));
        rounded(-Z*.085f,V{.272f,.647f,.069f},.018f,RUST);
        rounded(-Z*.042f,V{.241f,.619f,.051f},.011f,INK);
        for(float k:{-1.f,1.f}){
            rounded(X*(.082f*k)-Z*.041f,V{.048f,.267f,.132f},.016f,STEEL);
            disc(X*k*.091f,X,.071f,.053f,BRASS,36);
            disc(X*k*.12f,X,.051f,.015f,STEEL,24);
            bolt(X*k*.13f,X*k,.021f,NICKEL);
            for(int j=0;j<9;j++)disc(X*k*.086f+Y*(.148f+.011f*j)-Z*.016f,Y,.026f,.007f,COPPER,14);
            for(int j:{-1,1})bolt(V{k*.094f,.276f*j,-.011f},Z,.0096f,NICKEL);
        }
        V top=V{0,.334f,-.03f};
        rounded(top,V{.212f,.082f,.046f},.01f,BRASS);
        rounded(top+Z*.023f,V{.204f,.069f,.011f},.005f,INK);
        decal(top+Z*.029f,X*.16f,Y*.053f,4);
        for(int i:{-1,1}){
            V a=Y*(i*.205f);
            disc(a,Z,.044f,.019f,STEEL,36);
            disc(a+Z*.01f,Z,.036f,.012f,i==1?OLDRED:ENAMEL,32);
            decal(a+Z*.0164f,X*.044f,Y*.046f,i==1?12:11);
        }
    }
    Scope lever({},BAIL);
    disc(O,X,.045f,.18f,NICKEL,36);
    for(float k:{1.f,-1.f}){
        rounded(V{.054f*k,.121f,0},V{.025f,.256f,.049f},.011f,BRASS);
        rounded(V{.054f*k,.141f,.026f},V{.018f,.154f,.008f},.0036f,STEEL);
        rod(X*(.054f*k)+Y*.088f,X*(.054f*k)+Y*.219f,.012f,INK,12);
    }
    V c=Y*.247f;
    disc(c,X,.029f,.23f,OLDRED,36);
    for(int j=0;j<18;j++){
        disc(c+X*((j-8.5f)*.0103f),X,.031f,.0052f,OLDRED,24,j%3==2?.76f:1.f);
    }
    for(float k:{-1.f,1.f}){
        disc(c+X*.107f*k,X,.035f,.018f,BRASS,22);
        disc(c+X*.117f*k,X,.028f,.012f,NICKEL,20);
        bolt(c+X*.123f*k,k*X,.014f,IRON);
    }
}
const V dials[2]={{-.206f,1.602f,-.164f},{.044f,1.602f,-.164f}};
void cabinet(){
    V c=V{.066f,1.309f,-.196f};
    rounded(c-Z*.161f,V{.957f,.877f,.094f},.021f,IRON);
    rounded(c-Z*.124f,V{.89f,.824f,.051f},.021f,RUBBER);
    for(float sign:{1.f,-1.f}){
        rounded(c+X*(sign*.468f),V{.044f,.885f,.345f},.009f,CHIP);
        rounded(c+Y*(sign*.422f),V{.952f,.046f,.354f},.011f,ENAMEL);
        box(c+Y*(sign*.395f)+Z*.143f,V{.894f,.014f,.038f},RUST);
        for(int i=0;i<14;i++){
            bolt(c+V{.455f*sign,i*.057f-.38f,.168f},Z,.0062f,BRASS);
        }
    }
    for(int i=0;i<2;i++){
        V a=dials[i];
        rounded(a-Z*.087f,V{.234f,.188f,.116f},.017f,IRON);
        disc(a-Z*.048f,Z,.097f,.086f,STEEL,36);
        gauge(a,.088f,i==0?NEEDLE:NEEDLE2);
    }
    for(int i=0;i<3;i++){
        V a=V{.168f,1.557f+i*.055f,-.156f};
        disc(a,Z,.0241f,.086f,BRASS,18);
        ball(a+Z*.044f,.019f,i==0?JADE:i==2?RUBY:OFF,14);
    }
    for(int i=0;i<7;i++){
        V a=V{-.278f+i*.067f,.982f,-.181f};
        rounded(a,V{.065f,.124f,.114f},.011f,IRON);
        rounded(a+Z*.056f,V{.048f,.096f,.029f},.007f,STEEL);
        bolt(a+V{0,.027f,.071f},Z,.008f,BRASS);
        disc(a+V{0,-.012f,.079f},Z,.014f,.022f,GUIDE,18,i/7.f);
        cord(a+V{0,-.036f,.057f},a-Y*.076f+Z*.256f,a+V{.078f,-.073f,.143f},a+V{.14f,-.038f,-.006f},.0047f,i%2?WIRE:COPPER,17,7);
    }
    for(int i=0;i<6;i++){
        float x=-.31f-.009f*i;
        cord(V{x,1.66f,-.173f},V{x-.035f,1.51f,-.146f},V{x-.017f,1.22f,-.019f},V{x+.078f,1.07f,-.204f},.007f,i%3==0?OLDRED:i%3==1?WIRE:COPPER,26);
    }
    socket();breaker();lockDoor();capsule(true);capsule(false);
}
void moveProps(Shot &s,Poses &p){
    float t=s.time.x;
    p[WRENCH]=key(t);
    p[HATCH]=door(t);
    p[CELL]=fresh(t);
    p[SPENT]=old(t);
    p[BAIL]=handle(t);
    for(int i=0;i<2;i++){
        float a=3.566f-.15f*i-(2.8f+.29f*i)*ease(18.07f+i*1.21f,18.46f+i*1.17f,t)+.033f*cosf(59*t);
        p[NEEDLE+i]=turn(Z,a,dials[i]);
    }
    s.emitter=q(fresh(t)(Z*.086f),glow(t)*ease(16.02f,16.81f,t));s.stage.w=ignition(t);
}
}
