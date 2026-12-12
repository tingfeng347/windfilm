#pragma once
#include "clothing.hpp"
// All gripping poses share coordinates with the corresponding moving parts.
namespace action {
const V lock={-.277f,1.316f,.088f},hinge={.54f,1.304f,.026f};
const V cell={-.065f,1.319f,-.087f},pivot={.287f,1.291f,-.204f};
const V boxCentre={-.087f,.719f,.855f};
float open(float t){
    return 1.84f*ease(15.033f,15.876f,t)+.033f*bell((t-15.804f)*18);
}
Frame door(float t){return turn(Y,open(t),hinge);}
float wrenchAngle(float t){return .161f-1.583f*ease(14.482f,14.944f,t);}
Frame key(float t){
    auto inHand=move(boxCentre+V{.136f,.103f,.028f})*turn(X,-Pi*.5f)*turn(Z,Pi-.033f);
    float u=ease(13.485f,14.384f,t),r=ease(13.776f,14.34f,t);
    Frame target=door(t)*move(lock)*turn(Z,wrenchAngle(t));
    if(t<=13.485f)return inHand;
    if(t>=14.5f)return target;
    V pos=mixLinear(inHand.o,lock,u)+V{-.019f,.089f,.063f}*sinf(u*Pi)+Z*.099f*(ease(14.10f,14.213f,t)-ease(14.216f,14.483f,t));
    return move(pos)*turn(X,-Pi*.5f*(1-r))*turn(Z,mixLinear(Pi-.033f,wrenchAngle(t),r));
}
Frame old(float t){
    float a=ease(16.191f,16.489f,t),u=ease(16.366f,16.954f,t),v=ease(16.565f,17.18f,t);
    if(t>18.5f)return move(V{-.22f,.45f,-.12f});
    return move(cell+V{-.48f*v,-.471f*v,.324f*u+.041f*v})*turn(Y,-.41f*u)*turn(Z,.37f*a);
}
Frame fresh(float t){
    float r=1-ease(16.831f,17.436f,t),u=1-ease(17.461f,17.99f,t),a=1-ease(17.99f,18.232f,t);
    V at=cell+V{.196f*r+.064f*u,-.499f*r-.021f*u,.231f*u+.059f*r};
    if(t<16)at=V{.04f,.61f,-.21f};
    return move(at)*turn(X,.21f*u)*turn(Y,.62f*u)*turn(Z,-.47f*a);
}
Frame handle(float t){
    float a=.651f+.34f*ease(18.785f,19.084f,t)+1.52f*ease(19.051f,19.367f,t)-.052f*bell((t-19.409f)*49.f);
    return move(pivot)*turn(X,a);
}
float ignition(float t){return ease(19.294f,19.393f,t);}
float glow(float t){return .06f+.11f*ease(16.71f,17.479f,t)+.67f*ease(17.9f,18.26f,t)+.41f*ignition(t);}
}
namespace caretaker {
// The local origin of a glove is the centre of the gripped cylinder.
// Local +Y is dorsal. Fingers extend along +Z and curl down around local X.
int palmId(int s){return s>0?PALM_R:PALM_L;}
int fingerId(int s,int finger,int link){return FINGERS+(s>0?20:0)+4*finger+link;}
void hand(int s){
    Scope k({},palmId(s));
    egg(V{0,.043f,-.138f},V{0,.039f,-.043f},.053f,.048f,LEATHER,18);
    rounded(V{0,.039f,-.037f},V{.117f,.062f,.121f},.025f,GLOVE,.93f,4);
    egg(V{0,.04f,-.103f},V{0,.033f,.016f},.059f,.038f,GLOVE,24);
    rounded(V{0,.069f,-.039f},V{.1f,.014f,.069f},.007f,LEATHER,1,3);
    rounded(V{0,.078f,-.044f},V{.068f,.006f,.034f},.002f,KNIT);
    decal(V{0,.0812f,-.044f},-X*.05f,Z*.03f,2,.51f);
    for(int i=0;i<5;i++)box(V{(i-2)*.016f,.075f,-.007f},V{.006f,.005f,.019f},GLOVE);
    for(float j:{-1.f,1.f})cord(V{j*.047f,.061f,-.089f},V{j*.056f,.062f,-.038f},V{j*.054f,.058f,-.011f},V{j*.054f,.05f,.001f},.0018f,LEMON,11,5,.6f);
    for(int i=0;i<4;i++){
        for(int j=0;j<3;j++){
            Scope link({},fingerId(s,i,j));
            float w=i==3?.0124f:.0142f;
            float l=(j==0?.041f:j==1?.029f:.024f)*(i==3?.83f:1.f);
            egg(-Z*.0099f,Z*(l+.0109f),w,w*1.15f,GLOVE,16,1,Y,.69f);
            rounded(Y*(w*.945f)+Z*(l*.5f),V{w*1.555f,.0061f,l*.764f},.003f,j<2?LEATHER:KNIT,.842f);
            if(j<2)disc(Z*(l-.002f),Z,w*1.082f,.004f,LEATHER,13);
        }
    }
    for(int i=0;i<3;i++){
        Scope thumb({},fingerId(s,4,i));
        float w=(.022f-.0021f*i);
        egg(-Z*.016f,Z*.046f,w,w,GLOVE,16,.94f,Y,.8f);
        if(i==2)egg(Z*.008f-Y*w*.55f,Z*.039f-Y*w*.61f,w*.74f,w*.54f,LEATHER,12);
    }
}
Frame clasp(V p,V x,V up){
    x=norm(x);V y=axial(up,x);return {x,y,cross(x,y),p};
}
// Use the largest quaternion component to avoid division by a near-zero trace.
Q orientation(Frame f) {
    V a=f.x, b=f.y, c=f.z;
    float trace=a.x+b.y+c.z;
    if (trace>0) return windfilm::normalized(Q{b.z-c.y,c.x-a.z,a.y-b.x,1+trace});
    if (a.x>b.y && a.x>c.z)
        return windfilm::normalized(Q{1+a.x-b.y-c.z,b.x+a.y,c.x+a.z,b.z-c.y});
    if (b.y>c.z)
        return windfilm::normalized(Q{b.x+a.y,1+b.y-a.x-c.z,c.y+b.z,c.x-a.z});
    return windfilm::normalized(Q{c.x+a.z,c.y+b.z,1+c.z-a.x-b.y,a.y-b.x});
}

Frame tween(Frame a,Frame b,float t) {
    if (t<=0) return a;
    if (t>=1) return b;
    Q p=orientation(a), r=orientation(b);
    float d=windfilm::inner(p,r);
    if (d<0) { r=-r; d=-d; }
    Q q;
    if (d>.9995f) q=windfilm::normalized(p*(1-t)+r*t);
    else {
        float theta=acosf(d);
        q=(p*sinf((1-t)*theta)+r*sinf(t*theta))/sinf(theta);
    }
    auto rotate=[&](V v) {
        V u=q.xyz();
        return v+2*cross(u,cross(u,v)+v*q.w);
    };
    return {rotate(X),rotate(Y),rotate(Z),mixLinear(a.o,b.o,t)};
}
void glove(int s,Frame G,float closed,Poses &p){
    p[palmId(s)]=G;
    for(int i=0;i<4;i++){
        Frame F=G*move(V{(.0414f-.02765f*i)*s,.044f,.007f-std::abs(i-1)*.0051f});
        for(int j=0;j<3;j++){
            float l=(j==0?.041f:j==1?.029f:.024f)*(i==3?.83f:1.f);
            float bend=j==0?.548f:j==1?1.112f:1.154f;
            F=F*turn(X,.149f+(bend-.129f)*closed+.045f*(i-1))*turn(Y,(1-closed)*s*(1.5f-i)*.049f);
            p[fingerId(s,i,j)]=F;
            F=F*move(Z*l);
        }
    }
    Frame F=G*move(V{.042f*s,.028f,-.066f})*turn(Y,.545f*s)*turn(X,.71f);
    p[fingerId(s,4,0)]=F;
    F=F*move(Z*.035f)*turn(Y,-s*(.35f+.55f*closed))*turn(X,.19f);
    p[fingerId(s,4,1)]=F;
    F=F*move(Z*.036f)*turn(Y,-s*(.21f+.64f*closed))*turn(X,-.51f*closed);
    p[fingerId(s,4,2)]=F;
}
void arm(int s,float t,Frame trunk,Poses &p){
    V shoulder=trunk(V{-.207f*s,1.343f,-.012f});
    V elbowPole=trunk.vec(V{-.379f*s,-1,-.623f});
    Frame rest=clasp(shoulder+trunk.vec(V{-.102f*s,-.644f,.158f}),trunk.z,-trunk.x*s);
    rest=move(rest.o)*turn(Y,2.28f)*turn(X,1.275f)*turn(Z,-1.34f*s);
    Frame palm=rest;float curl=.51f;
    if(s>0){
        using namespace action;
        Frame wrench=key(t);
        V grip=wrench(V{.169f,0,.008f});
        Frame holding=clasp(grip,-wrench.x,wrench.z+.34f*wrench.y);
        float grab=ease(13.002f,13.379f,t),drop=ease(15.39f,15.84f,t);
        if(t<16){
            holding.o+=Y*((1-grab)*.235f)+Z*(.099f*drop);
            palm=tween(palm,holding,grab*(1-drop));
            curl+=.49f*ease(13.21f,13.55f,t)-.44f*drop;
        }
        if(t>=16&&t<18.5f){
            Frame B=fresh(t);
            V c=B(V{.123f,0,.062f});
            Frame hand=clasp(c,-B.x,B.z*.91f+B.y*.37f);
            float depart=ease(18.2f,18.555f,t);
            palm=tween(hand,rest,depart);
            curl=.99f-.54f*depart;
        }
        if(t>=18.5f&&t<21.36f){
            Frame F=handle(t);
            Frame pull=clasp(F(V{0,.247f,0}),-X,F.y*.84f+Z*.94f);
            float r=1-ease(18.42f,18.864f,t);
            pull.o+=V{-.273f*r,.061f*r,.112f*r};
            palm=tween(pull,rest,ease(19.78f,20.69f,t));
            curl=1-.87f*ease(18.88f,18.604f,t);
        }
    }else if(t>=15.46f&&t<17.59f){
        Frame B=action::old(t);
        Frame hand=clasp(B(V{-.112f,0,.056f}),-B.x,B.z+.54f*B.y);
        float arrive=ease(15.48f,16.115f,t),away=ease(17.17f,17.56f,t);
        hand.o+=V{-.06f,0,.115f}*(1-arrive);
        palm=tween(rest,hand,arrive*(1-away));curl=.24f+.73f*ease(16,16.243f,t);
    }
    glove(s,palm,curl,p);
    V wrist=palm(V{0,.043f,-.099f});
    V d=wrist-shoulder;
    float l=len(d),a=.338f,b=.301f;
    float k=std::clamp((l*l+a*a-b*b)/(2*std::max(l,.033f)),.017f,std::max(l-.01f,.017f));
    float h=sqrtf(std::max(.001f,a*a-k*k));
    V elbow=shoulder+norm(d)*k+axial(elbowPole,norm(d))*h;
    V axis=norm(cross(norm(d),elbowPole));
    p[s>0?RIGHT:LEFT]=between(shoulder,elbow,a,axis);
    p[s>0?R_FORE:L_FORE]=between(elbow,wrist,b,axis);
}
void build(){
    head();jacket();legs();
    for(int s:{1,-1}){
        hand(s);sleeve(s>0?RIGHT:LEFT,.338f,false,s);sleeve(s>0?R_FORE:L_FORE,.301f,true,s);
    }
}
void pose(Shot &s,Poses &p){
    float t=s.time.x;
    float sigh=ease(11.79f,12.61f,t),breath=.008f*sinf(t*3.77f)+.022f*bell((t-11.816f)*5.17f)-.016f*sigh;
    float stoop=ease(12.748f,13.356f,t)-ease(13.558f,14.17f,t);
    float cabinet=ease(13.72f,14.44f,t)-ease(19.705f,21.16f,t);
    float load=ease(18.341f,18.9f,t)-ease(19.563f,20.22f,t);
    float release=ease(19.995f,21.96f,t);
    float pull=ease(15.01f,15.53f,t)-ease(15.571f,16.19f,t);
    float walk=ease(19.87f,21.5f,t);
    float y=2.21f-.83f*stoop+.16f*cabinet-.451f*pull-.128f*load+1.145f*release;
    V hip=V{-.559f+.054f*cabinet+.072f*load-.228f*walk,0,.422f-.09f*cabinet-.711f*walk};
    Frame base=move(hip)*turn(Y,2.31f+release*.819f);
    float dip=.028f-breath+.148f*cabinet+.085f*load+.255f*stoop+.07f*pull;
    Frame upper=move(hip+Y*(breath-.037f*stoop))*turn(Y,y)*turn(X,dip,Y*.89f);
    // The coat and the head follow the exhalation before the wrist moves.
    V neck=upper(V{0,1.573f,.027f})+V{.025f,0,-.013f};
    float yaw=2.364f-.562f*ease(10.78f,11.802f,t)-.71f*ease(12.41f,13.366f,t)+1.21f*ease(13.513f,14.33f,t)-.438f*pull+1.016f*release;
    float tilt=-.14f+.228f*sigh+.114f*bell((t-12.458f)*4.71f)+.547f*ease(12.573f,13.362f,t)-.398f*ease(13.622f,14.348f,t)+.085f*load-.314f*release;
    float turnHead=.034f*sinf(3.6f*t)-.063f*bell((t-12.817f)*4);
    Frame face=move(neck)*turn(Y,yaw)*turn(X,tilt)*turn(Z,turnHead);
    p[HEAD]=face;p[BODY]=upper;
    float blink=ease(11.815f,11.95f,t)-ease(12.224f,12.458f,t)+bell((t-14.22f)*22)+bell((t-21.81f)*18);
    s.stage.z=blink;
    p[LID]=face;
    s.spectacles[0]=q(face(V{0,.009f,.12f}));
    s.spectacles[1]=q(face.x);s.spectacles[2]=q(face.z);
    p[BROW]=face*move(Y*(.004f-.006f*blink-.003f*sigh));
    p[STACHE]=face*move(-Y*.0028f*bell((t-12.11f)*5));
    for(int i=0;i<2;i++)p[TROUSER_L+i]=base;
    arm(1,t,upper,p);arm(-1,t,upper,p);
}
}
