#pragma once
// A toroidal plate made of branched tension fractures. Red is a hairline
// reflection, green is the open seam, blue is crushed ice, alpha is a second
// family of smaller inclusions that will be projected at varying depths.
namespace plates {
constexpr int D=4096;
struct Mark {uint8_t rim,voids,spray,inside;};
using P=windfilm::Vec2;
std::vector<Mark> texels;
// Round the same way with or without hardware multiply-add. A one-texel
// change to a crack's footprint advances the random stream of every branch.
inline float betweenFloats(float lo,float hi){
    return std::fma(hi-lo,rnd(),lo);
}
inline P d2(float a){return {float(std::cos(double(a))),float(std::sin(double(a)))};}
inline P addScaled(P a,P v,float s){
    return {std::fma(v.x,s,a.x),std::fma(v.y,s,a.y)};
}
inline float product(P a,P b){
    float x=a.x*b.x,y=a.y*b.y;
    return x+y;
}
inline void plot(uint8_t &dst,float v){dst=std::max(dst,uint8_t(255*sat(v)));}
void line(P a,P b,float r,float strength,int kind){
    P v=b-a;
    float rr=1.f/std::max(.0001f,product(v,v));
    float spread=std::fma(r,3.54f,2.4f);
    int j0=floorf(std::min(a.x,b.x)-spread),j1=ceilf(std::max(a.x,b.x)+spread);
    int i0=floorf(std::min(a.y,b.y)-spread),i1=ceilf(std::max(a.y,b.y)+spread);
    float peak=std::min(1.f,r+.32f)*strength;
    for(int i=i0;i<=i1;i++)for(int j=j0;j<=j1;j++){
        P p=P{float(j),float(i)}-a;
        float x=sat(product(v,p)*rr);
        P delta=addScaled(p,v,-x);
        float d=sqrtf(product(delta,delta));
        if(d>=spread)continue;
        auto& dst=texels[(i&(D-1))*D+(j&(D-1))];
        float q=rnd();
        if(kind){
            plot(dst.inside,peak*sat(1.f+r*.62f-d)*(.54f+.56f*q));
        }else{
            float t=std::max(0.f,d-.69f*r);
            plot(dst.voids,sat(.67f+.78f*r-d)*strength);
            float glint=sat(1.22f+.23f*r-fabsf(d-r*.88f))*(.64f+.66f*q);
            plot(dst.rim,glint*peak);
            plot(dst.spray,peak*sat(1-t/(spread*.73f))*(.16f+.81f*q*q));
        }
    }
}
void split(P a,P b,float r,float val,int kind,int depth){
    float d=windfilm::length(a-b);
    if(d<7.6f||depth>12){line(a,b,r,val,kind);return;}
    P v=b-a;
    P mid=addScaled(a,v,betweenFloats(.38f,.62f));
    P corner=addScaled(mid,P{-v.y,v.x},betweenFloats(-.077f,.077f));
    split(a,corner,r*betweenFloats(.836f,1.099f),val,kind,depth+1);
    split(corner,b,r*betweenFloats(.87f,1.1f),val,kind,depth+1);
}
void path(P p,float a,float dist,float r,float val,int kind,int generation){
    int n=4+int(betweenFloats(0,6));
    float heading=a;
    for(int i=0;i<n;i++){
        float h=betweenFloats(.69f,1.24f)*dist/n;
        float strength=val*std::fma(.27f,rnd(),.87f);
        float wave=float(std::sin(double(Pi*(i+.4f)/n)));
        float width=r*std::fma(.42f,wave,.51f)*betweenFloats(.67f,1.26f);
        a+=std::fma(.29f,heading-a,betweenFloats(-.26f,.26f));
        P next=addScaled(p,d2(a),h);
        split(p,next,width,strength,kind,0);
        if(generation>0&&h>15&&rnd()<.41f){
            float side=rnd()<.5f?1:-1;
            float direction=std::fma(side,betweenFloats(.31f,1.31f),a);
            float length=dist*betweenFloats(.086f,.4f);
            float radius=r*betweenFloats(.2f,.61f);
            path(next,direction,length,radius,strength*betweenFloats(.52f,.94f),kind,generation-1);
        }
        p=next;
    }
}
std::vector<Mark> build(){
    seed=27185;texels.resize(D*D);
    for(int i=0;i<2590;i++){
        float d=i<15?betweenFloats(953,3450):i<104?betweenFloats(180,916):i<611?betweenFloats(40,286):betweenFloats(9,62);
        float r=std::min(13.f,std::fma(d,betweenFloats(.00094f,.0056f),.294f));
        float a=betweenFloats(-Pi,Pi);if(i<17)a=betweenFloats(-.51f,.096f)+(i%4==1?1.18f:0);
        P origin{betweenFloats(0,D),betweenFloats(0,D)};
        path(origin,a,d,r,betweenFloats(.38f,1.f),i%3==1,i<47?3:1);
    }
    for(int i=0;i<167;i++){
        P start={betweenFloats(0,D),betweenFloats(0,D)};float x=betweenFloats(-Pi,Pi);
        for(int k=0;k<13;k++){
            P p=addScaled(start,d2(x+.85f),betweenFloats(-24,24));
            p=addScaled(p,d2(x),betweenFloats(-45,81));
            P direction=d2(x+betweenFloats(-.108f,.108f));
            P end=addScaled(p,direction,betweenFloats(9,159));
            float radius=betweenFloats(.3f,1.9f);
            split(p,end,radius,betweenFloats(.12f,.59f),k%2,0);
        }
    }
    return std::move(texels);
}
}
