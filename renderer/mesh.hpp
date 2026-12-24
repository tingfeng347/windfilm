#pragma once
#include "vec.hpp"
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <vector>
#include <initializer_list>
#include <random>
#include <utility>
using V = windfilm::Vec3;
using Q = windfilm::Vec4;
struct UV { float x,y; };
constexpr float Pi=3.14159265358979323846f,T=2*Pi;
inline constexpr V O{0,0,0}, X{1,0,0},Y{0,1,0},Z{0,0,1};
inline Q q(V v,float f=0){return {v.x,v.y,v.z,f};}
inline float len(V a){return windfilm::length(a);}
inline float dot(V a,V b){return windfilm::inner(a,b);}
inline V cross(V a,V b){return windfilm::crossProduct(a,b);}
inline V norm(V a){return dot(a,a)<1.e-18f ? Y : windfilm::normalized(a);}
inline V axial(V ref,V axis){return norm(ref-axis*dot(ref,axis));}
inline V radial(float a){return X*cosf(a)+Y*sinf(a);}
inline V az(float a){return X*sinf(a)+Z*cosf(a);}
inline float mixLinear(float a,float b,float d){return a+(b-a)*d;}
inline V mixLinear(V a,V b,float d){return a+(b-a)*d;}
inline float sat(float f){return std::clamp(f,0.f,1.f);}
inline float ramp(float a,float b,float t){return sat((t-a)/(b-a));}
inline float ease(float a,float b,float t){float d=ramp(a,b,t);return d*d*(3-2*d);}
inline float sq(float x){return x*x;}
inline float bell(float x){return expf(-x*x);}
inline float powS(float v,float p){return copysignf(powf(fabsf(v),p),v);}
inline float sign(float x){return x>0?1:x<0?-1:0;}
inline uint32_t seed=1;
inline float rnd(){seed=seed*1664525u+1013904223u;return float(seed>>8)/16777216.f;}
inline float rnd(float lo,float hi){return mixLinear(lo,hi,rnd());}
inline V randV(){return {rnd(-1,1),rnd(-1,1),rnd(-1,1)};}
inline float noise2(float x,float y){
    int u=floorf(x),v=floorf(y);
    auto hash=[](int x,int y){uint32_t z=x*325371473u+y*177631393u+5023u;
        z=(z^(z>>15))*2246822519u;z=(z^(z>>13))*3266489917u;
        return float((z^(z>>16))>>8)/16777216.f;};
    x=ease(0,1,x-u); y=ease(0,1,y-v);
    return mixLinear(mixLinear(hash(u,v),hash(u+1,v),x),mixLinear(hash(u,v+1),hash(u+1,v+1),x),y);
}
// Rigid (or bone-length scaled) affine frame. Same layout on CPU and in WGSL.
struct Frame{
    V x=X,y=Y,z=Z,o=O;
    V vec(V p)const{return p.x*x+p.y*y+p.z*z;}
    V operator()(V p)const{return vec(p)+o;}
    Frame operator*(Frame f)const{return {vec(f.x),vec(f.y),vec(f.z),(*this)(f.o)};}
};
inline Frame move(V p){return {X,Y,Z,p};}
inline Frame turn(V u,float a,V p=O){
    u=norm(u);auto fn=[&](V w){return w*cosf(a)+cross(u,w)*sinf(a)+u*(dot(u,w)*(1-cosf(a)));};
    return {fn(X),fn(Y),fn(Z),p-fn(p)};
}
inline Frame along(V a,V b,V ref=Y){
    V z=norm(b-a),x=norm(cross(fabsf(dot(z,ref))>.999f?(fabsf(z.z)>.95f?X:Z):ref,z));
    return {x,cross(z,x),z,a};
}
inline Frame between(V a,V b,float l,V ref=Y){
    Frame f=along(a,b,ref);f.z*=len(b-a)/l;return f;
}
struct Vertex{Q p,n,a;};
static_assert(sizeof(Frame)==64 && sizeof(Vertex)==48);
inline std::vector<Vertex> verts;
inline std::vector<uint32_t> inds;
inline int joint=0;
inline float channel=0;
inline Frame local;

namespace windfilm {
// Isolate a whole procedural mesh, even if generation or upload throws.
// Scopes nest on the scene thread. Use Scope below to append to the current mesh.
class MeshScope {
    std::vector<Vertex> vertices;
    std::vector<uint32_t> indices;
    Frame frame;
    int bone = 0;
    float tag = 0;
    uint32_t randomSeed = 1;

    void swapState() noexcept {
        vertices.swap(verts);
        indices.swap(inds);
        std::swap(frame, local);
        std::swap(bone, joint);
        std::swap(tag, channel);
        std::swap(randomSeed, seed);
    }
public:
    MeshScope() noexcept { swapState(); }
    ~MeshScope() { swapState(); }
    MeshScope(const MeshScope&) = delete;
    MeshScope& operator=(const MeshScope&) = delete;
};
} // namespace windfilm

struct Scope{
    Frame old=local;int oldid=joint;float tag=channel;
    Scope(Frame tr,int bone=-1){local=local*tr;if(bone!=-1)joint=bone;}
    ~Scope(){local=old;joint=oldid;channel=tag;}
};
using MeshKey=uint32_t;
inline MeshKey point(V p,V n,int m,float tone,UV uv={0,0}){
    verts.push_back({q(local(p),m),q(norm(local.vec(n)),tone),Q{uv.x,uv.y,float(joint),channel}});
    return MeshKey(verts.size()-1);
}
inline void tri(MeshKey a,MeshKey b,MeshKey c){inds.insert(inds.end(),{a,b,c});}
inline void quad(MeshKey a,MeshKey b,MeshKey c,MeshKey d){inds.insert(inds.end(),{a,b,c,c,d,a});}
inline void face(V a,V b,V c,V d,V n,int m,float f=1){
    auto i=point(a,n,m,f,{0,0});point(b,n,m,f,{1,0});point(c,n,m,f,{1,1});point(d,n,m,f,{0,1});
    quad(i,i+1,i+2,i+3);
}
inline void panel(V p,V x,V y,int m,float f=1){
    x*=.5f;y*=.5f;face(p-x-y,p+x-y,p+x+y,p-x+y,norm(cross(x,y)),m,f);
}
inline void box(V p,V size,int m,float f=1,V x=X,V y=Y,V z=Z){
    V a=x*size.x*.5f,b=y*size.y*.5f,c=z*size.z*.5f;
    for(float i:{1.f,-1.f}){
        V u=a*i,v=b*i,w=c*i;
        face(p+w-u-b,p+w+u-b,p+w+u+b,p+w-u+b,z*i,m,f);
        face(p+u+w-b,p+u-w-b,p+u-w+b,p+u+w+b,x*i,m,f);
        face(p+v-a+w,p+v+a+w,p+v+a-w,p+v-a-w,y*i,m,f);
    }
}
inline void beam(V a,V b,float w,int m,V ref=Y,float h=-1,float f=1){
    Frame F=along(a,b,ref);box((a+b)*.5f,V{w,h<0?w:h,len(b-a)},m,f,F.x,F.y,F.z);
}
// Smooth surface with normals inferred from the parametric patch, including seams.
template<class Map>
void patch(int nu,int nv,Map xyz,int m,float f=1,int flip=1,bool closed=false){
    auto id=uint32_t(verts.size());int s=nu+1;
    for(int j=0;j<=nv;j++)for(int i=0;i<=nu;i++){
        float u=float(i)/nu,v=float(j)/nv;point(xyz(u,v),Y,m,f,{u,v});
        if(j*i){int k=id+s*j+i;quad(k-s-1,k-s,k,k-1);}
    }
    for(int j=0;j<=nv;j++)for(int i=0;i<=nu;i++){
        auto at=[&](int x,int y){if(closed){if(x<0)x+=nu;if(x>nu)x-=nu;}
            return verts[id+std::clamp(x,0,nu)+s*std::clamp(y,0,nv)].p.xyz();};
        auto d=at(i+1,j)-at(i-1,j);
        if(dot(d,d)<1.e-14f){int k=j==0?1:j-1;d=at(i+1,k)-at(i-1,k);}
        V N=norm(cross(d,at(i,j+1)-at(i,j-1)))*float(flip);
        verts[id+i+j*s].n.setXYZ(N);
    }
}
// Ellipsoid or softly squared form, defined by a centre and three radii.
inline void orb(V p,V r,int m,int n=16,float f=1,V x=X,V y=Y,V z=Z,float power=1){
    patch(n,std::max(4,n/2),[&](float u,float v){
        float t=T*u,a=(v-.5f)*(Pi-.0003f),w=powS(cosf(a),power);
        return p+(x*(r.x*powS(sinf(t),power))+z*(r.z*powS(cosf(t),power)))*w+y*(r.y*powS(sinf(a),power));},m,f,1,true);
}
inline void ball(V p,float r,int m,int n=12,float f=1){orb(p,V{r,r,r},m,n,f);}
inline void egg(V a,V b,float w,float d,int m,int n=16,float f=1,V ref=Y,float power=1){
    Frame F=along(a,b,ref);orb((a+b)*.5f,V{w,d,len(a-b)*.5f},m,n,f,F.x,F.y,F.z,power);
}
inline void rod(V a,V b,float r,int m,int N=12,float f=1,float rb=-1,bool caps=true){
    if(rb<0)rb=r;
    auto F=along(a,b);V k=F.z;
    V slope=k*((r-rb)/std::max(.000001f,len(b-a)));
    MeshKey A=0,B=0;if(caps){A=point(a,-k,m,f);B=point(b,k,m,f);}
    for(int i=0;i<=N;i++){
        float u=float(i)/N;V e=F.vec(radial(T*u)),s=norm(e+slope);
        V c=a+e*r,d=b+e*rb;
        auto j=point(c,s,m,f,{u,0});point(d,s,m,f,{u,1});
        if(caps){
            point(c,-k,m,f);point(d,k,m,f);
            if(i){quad(j-4,j,j+1,j-3);tri(A,j+2,j-2);tri(B,j-1,j+3);}
        }else if(i)quad(j-2,j,j+1,j-1);
    }
}
inline void disc(V p,V axis,float r,float w,int m,int N=32,float f=1){
    rod(p-axis*(w*.5f),p+axis*(w*.5f),r,m,N,f);
}
// Turned stock, with a bore, bevel and machined lip.
inline void lathe(V p,V axis,std::initializer_list<UV> path,int m,int N=32,float f=1){
    auto F=along(O,axis);auto a=path.begin();
    while(a+1!=path.end()){
        UV b=a[1];int k=0;
        for(int i=0;i<=N;i++){
            float u=float(i)/N;V v=F.vec(radial(T*u)),n=norm(v*(b.y-a->y)+axis*(a->x-b.x));
            auto j=point(p+v*a->x+axis*a->y,n,m,f,{u,0});
            point(p+v*b.x+axis*b.y,n,m,f,{u,1});
            if(k++)quad(j-2,j,j+1,j-1);
        }
        ++a;
    }
}
inline void rim(V p,V axis,float r,float width,float depth,int m,int n=48,float f=1){
    float w=width*.5f,h=depth*.5f,s=std::min(h,w)*.37f;
    lathe(p,axis,{{r-w,-h},{r+w,-h},{r+w,h-s},{r+w-s,h},{r-w+s,h},{r-w,h-s},{r-w,-h}},m,n,f);
}
inline void torus(V p,V axis,float r,float thickness,int m,int n=48,int v=8,float f=1){
    Frame F=along(O,axis);
    patch(n,v,[&](float u,float a){return p+F.vec(radial(u*T))*(r+thickness*cosf(T*a))+axis*(thickness*sinf(a*T));},m,f,1,true);
}
inline void rounded(V p,V size,float r,int m,float f=1,int n=2){
    V h=size*.5f; r=std::min({r,h.x*.99f,h.y*.99f,h.z*.99f});
    for(int w=0;w<3;w++)for(float side:{-1.f,1.f}){
        int a=(w+1)%3,b=(w+2)%3;
        auto step=[&](int i,float l){return i<=n?-l+r*i/n:l-r*(2*n+1-i)/n;};
        for(int i=0;i<=2*n+1;i++)for(int j=0;j<=2*n+1;j++){
            V v=O;v[w]=side*h[w];v[a]=step(i,h[a]);v[b]=step(j,h[b]);
            V c=windfilm::clampPoint(v,-h+r,h-r);V normal=norm(v-c);
            int k=point(p+c+r*normal,normal,m,f);
            if(i*j)quad(k-2*n-3,k-1,k,k-2*n-2);
        }
    }
}
// Parallel transport along a spline keeps all strands untwisted.
template<class Map,class Profile>
void strand(int steps,int sides,Map xyz,Profile radius,int m,float f=1,V ref=Y){
    V old=O;
    for(int i=0;i<=steps;i++){
        float u=float(i)/steps;
        V p=xyz(u),z=norm(xyz(sat(u+.001f))-xyz(sat(u-.001f)));
        V x=i?axial(old,z):along(O,z,ref).x,y=cross(z,x); old=x;
        float r=radius(u);
        float slope=(radius(sat(u-.001f))-radius(sat(u+.001f)))/std::max(1.e-6f,len(xyz(sat(u+.001f))-xyz(sat(u-.001f))));
        for(int j=0;j<=sides;j++){
            float a=float(j)/sides;V d=x*cosf(a*T)+y*sinf(a*T);
            auto k=point(p+r*d,norm(d+slope*z),m,f,{a,u});
            if(i*j)quad(k-sides-2,k-sides-1,k,k-1);
        }
    }
}
inline V cubic(V a,V b,V c,V d,float u){
    float v=1-u;return a*(v*v*v)+b*(3*v*v*u)+c*(3*u*u*v)+d*(u*u*u);
}
inline void cord(V a,V b,V c,V d,float r,int m,int steps=16,int sides=7,float f=1,float r2=-1){
    strand(steps,sides,[&](float t){return cubic(a,b,c,d,t);},[&](float u){return mixLinear(r,r2<0?r:r2,u);},m,f);
}
inline void bolt(V p,V axis,float r,int m,float f=1){
    disc(p,axis,r*1.31f,r*.3f,m,12,.63f*f);disc(p+axis*r*.37f,axis,r,r*.67f,m,6,f);
}
inline void fasteners(V p,V axis,float r,int n,float h,int m,float shift=0){
    Frame F=along(O,axis);
    for(int i=0;i<n;i++)bolt(p+F.vec(radial(T*i/n+shift))*r,axis,h,m);
}
