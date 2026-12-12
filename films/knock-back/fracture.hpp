#pragma once
// A toroidal plate made of branched tension fractures. Red is a hairline
// reflection, green is the open seam, blue is crushed ice, alpha is a second
// family of smaller inclusions that will be projected at varying depths.
namespace plates {
constexpr int D=4096;
struct Mark {uint8_t rim,voids,spray,inside;};
using P=simd_float2;
std::vector<Mark> texels;
inline P d2(float a){return {cosf(a),sinf(a)};}
inline void plot(uint8_t &dst,float v){dst=std::max(dst,uint8_t(255*sat(v)));}
void line(P a,P b,float r,float strength,int kind){
    P v=b-a;
    float rr=1.f/std::max(.0001f,simd_dot(v,v));
    float spread=r*3.54f+2.4f;
    int j0=floorf(std::min(a.x,b.x)-spread),j1=ceilf(std::max(a.x,b.x)+spread);
    int i0=floorf(std::min(a.y,b.y)-spread),i1=ceilf(std::max(a.y,b.y)+spread);
    float peak=std::min(1.f,r+.32f)*strength;
    for(int i=i0;i<=i1;i++)for(int j=j0;j<=j1;j++){
        P p=P{float(j),float(i)}-a;
        float x=sat(simd_dot(v,p)*rr);
        float d=simd_length(p-v*x); if(d>=spread)continue;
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
    float d=simd_length(a-b);
    if(d<7.6f||depth>12){line(a,b,r,val,kind);return;}
    P v=b-a;
    P corner=a+rnd(.38f,.62f)*v+P{-v.y,v.x}*rnd(-.077f,.077f);
    split(a,corner,r*rnd(.836f,1.099f),val,kind,depth+1);
    split(corner,b,r*rnd(.87f,1.1f),val,kind,depth+1);
}
void path(P p,float a,float dist,float r,float val,int kind,int generation){
    int n=4+int(rnd(0,6));
    float heading=a;
    for(int i=0;i<n;i++){
        float h=rnd(.69f,1.24f)*dist/n;
        float strength=val*(.87f+.27f*rnd());
        float width=r*(.51f+.42f*sinf(Pi*(i+.4f)/n))*rnd(.67f,1.26f);
        a+=rnd(-.26f,.26f)+.29f*(heading-a);
        P next=p+h*d2(a);
        split(p,next,width,strength,kind,0);
        if(generation>0&&h>15&&rnd()<.41f){
            float side=rnd()<.5f?1:-1;
            path(next,a+side*rnd(.31f,1.31f),dist*rnd(.086f,.4f),r*rnd(.2f,.61f),strength*rnd(.52f,.94f),kind,generation-1);
        }
        p=next;
    }
}
std::vector<Mark> build(){
    seed=27185;texels.resize(D*D);
    for(int i=0;i<2590;i++){
        float d=i<15?rnd(953,3450):i<104?rnd(180,916):i<611?rnd(40,286):rnd(9,62);
        float r=std::min(13.f,.294f+d*rnd(.00094f,.0056f));
        float a=rnd(-Pi,Pi);if(i<17)a=rnd(-.51f,.096f)+(i%4==1?1.18f:0);
        path(P{rnd(0,D),rnd(0,D)},a,d,r,rnd(.38f,1.f),i%3==1,i<47?3:1);
    }
    for(int i=0;i<167;i++){
        P start={rnd(0,D),rnd(0,D)};float x=rnd(-Pi,Pi);
        for(int k=0;k<13;k++){
            P p=start+d2(x+.85f)*rnd(-24,24)+d2(x)*rnd(-45,81);
            split(p,p+d2(x+rnd(-.108f,.108f))*rnd(9,159),rnd(.3f,1.9f),rnd(.12f,.59f),k%2,0);
        }
    }
    return std::move(texels);
}
}
