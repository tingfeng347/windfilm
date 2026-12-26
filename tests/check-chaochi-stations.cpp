// Compile as C++20. No rendering device or live observations are required.
#include "../twins/chaochi/scene/station.hpp"
#include <iostream>
#include <stdexcept>

using namespace chaochi;
using namespace chaochi::site;

static void check(bool ok, const char* message) {
    if(!ok) throw std::runtime_error(message);
}

static void checkMesh(const Mesh& mesh) {
    check(mesh.indices.size()%3==0,"partial triangle");
    // Reject overlaid faces regardless of vertex IDs, winding or material.
    // They can flicker in a two-sided pass even if a culled preview is clean.
    using Point=std::array<float,3>;
    using Triangle=std::array<Point,3>;
    std::vector<Triangle> faces;
    faces.reserve(mesh.indices.size()/3);
    auto point=[](Vec p){return Point{p.x,p.y,p.z};};
    for(const auto& v:mesh.vertices){
        check(std::isfinite(dot(v.position,v.position)),"position");
        check(std::abs(dot(v.normal,v.normal)-1)<1.e-4f,"unit normal");
        check(v.color<=0xffffff && v.material>=Paint && v.material<=StationSign,"material");
    }
    for(size_t i=0;i<mesh.indices.size();i+=3) {
        const auto& a=mesh.vertices.at(mesh.indices[i]);
        const auto& b=mesh.vertices.at(mesh.indices[i+1]);
        const auto& c=mesh.vertices.at(mesh.indices[i+2]);
        Vec n=cross(b.position-a.position,c.position-a.position);
        if(!(dot(n,a.normal+b.normal+c.normal)>0)){
            auto p=a.position;
            std::cerr<<"triangle "<<i/3<<" near "<<p.x<<","<<p.y<<","<<p.z<<"\n";
            throw std::runtime_error("empty or inverted triangle");
        }
        check(a.material==b.material && a.material==c.material,"ambiguous triangle material");
        Triangle face{point(a.position),point(b.position),point(c.position)};
        std::sort(face.begin(),face.end());
        faces.push_back(face);
    }
    std::sort(faces.begin(),faces.end());
    check(std::adjacent_find(faces.begin(),faces.end())==faces.end(),"coincident triangles");
}

// Use segments, not an infinite ray. Geometry beyond the intended surface
// (for example the caisson behind the ruler) is expected and must not fail.
static bool clear(const Mesh& m, Vec eye, Vec target, bool explain=true) {
    Vec d=target-eye;
    auto v=[&](size_t i){return m.vertices[m.indices[i]].position;};
    for(size_t i=0;i<m.indices.size();i+=3){
        Vec a=v(i), ab=v(i+1)-a, ac=v(i+2)-a, p=cross(d,ac);
        float det=dot(ab,p);
        if(std::abs(det)<1.e-10f)continue;
        Vec source=eye-a;
        float u=dot(source,p)/det;
        if(u<0||u>1)continue;
        Vec q=cross(source,ab);
        float w=dot(d,q)/det;
        if(w<0||u+w>1)continue;
        float t=dot(ac,q)/det;
        if(t>.00001f&&t<.99999f){
            if(explain)std::cerr<<"blocked near "<<a.x<<","<<a.y<<","<<a.z<<" by triangle "<<i/3<<"\n";
            return false;
        }
    }
    return true;
}

static void checkDeck(const Station& s) {
    for(float x:{s.walkMin.x,-1.914f,s.walkMax.x}){
        for(float z:{s.walkMin.z,3.727f,5.873f,7.651f,10.034f,s.walkMax.z}){
            Vec p{x,4.35f,z};
            check(!clear(s.mesh,p+Y*.015f,p-Y*.015f,false),"unsupported walk camera");
            check(clear(s.mesh,p+Y*.075f,p+Y*1.99f),"obstruction in walk corridor");
        }
    }
}

static void checkSteps(const Mesh& mesh, Vec base, Vec delta, int n) {
    for(int i=0;i<n;++i){
        Vec p=base+delta*((i+.5f)/n)+Y*(delta.y/(2*n));
        for(float s:{-.565f,0.f,.565f}){
            Vec q=p+side(unit(delta))*s;
            check(clear(mesh,q+Y*.116f,q+Y*1.86f),"cliff blocks staircase");
        }
    }
}

static bool inFrame(Camera camera, Vec target) {
    Vec f=unit(camera.target-camera.eye),right=unit(cross(f,Y)),up=cross(right,f);
    Vec d=target-camera.eye;
    float halfHeight=dot(d,f)*std::tan(camera.fov*turn/720.f);
    return std::abs(dot(d,right))<halfHeight*(16.f/9.f)&&std::abs(dot(d,up))<halfHeight;
}

static void checkSightlines(const Station& s) {
    std::array<Vec,4> corners{};
    int seen=0;
    Vec center{};
    for(const auto& v:s.mesh.vertices)if(v.material==StationSign){
        auto color=v.color;
        int u=int(color>>16),vCoord=int(color&255u);
        check((u==0||u==255)&&(vCoord==0||vCoord==255)&&!(color&0xff00u),"UV encoding");
        int index=(u+vCoord*2)/255;
        check((seen&(1<<index))==0,"duplicated station plate corner");
        seen|=1<<index;
        corners[index]=v.position;
        center=center+v.position*.25f;
        check(dot(v.normal,s.walk.eye-v.position)>0,"backwards plate");
    }
    check(seen==15,"missing station plate");
    check(corners[0].y>corners[2].y,"inverted plate");
    for(Vec corner:corners){
        Vec p=corner+(center-corner)*.133f;
        check(inFrame(s.walk,p),"plate outside walk frame");
        check(clear(s.mesh,s.walk.eye,p),"obstructed plate");
    }
    for(float x:{-.119f,0.f,.119f}){
        for(float level:{0.f,1.067f,2.45f,3.532f}){
            Vec p{x,level+.019f,0};
            auto c=s.close;
            c.eye=c.eye+Y*(level-3.4f);
            c.target=c.target+Y*(level-3.4f);
            check(inFrame(c,p),"waterline outside detail frame");
            check(clear(s.mesh,c.eye,p),"obstructed waterline detail");
            check(clear(s.mesh,s.walk.eye,p),"obstructed ruler from deck");
            check(clear(s.afloat,c.eye-Y*level,p-Y*level),"boat obscures ruler");
        }
    }
}

int main() try {
    bool rejected=false;
    try { makeStation("unknown"); } catch(const std::invalid_argument&) {rejected=true;}
    check(rejected,"unknown station must not fall back to a different station");
    for(auto id:{"tai_o","qby","sp","tsim","tai_miu","tai_po","wag"}) {
        std::cout<<id<<" "<<std::flush;
        auto s=makeStation(id);
        check(!s.mesh.vertices.empty(),"empty station");
        checkMesh(s.mesh);
        checkMesh(s.afloat);
        check(s.mesh.indices.size()+s.afloat.indices.size()<360000,"excessive mesh weight");
        checkSightlines(s);
        checkDeck(s);
        if(id==std::string_view("wag")){
            check(s.afloat.vertices.empty(),"unreported waterline");
            checkSteps(s.mesh,{-11.758f,4.35f,18.044f},{0,3.481f,5.944f},20);
            checkSteps(s.mesh,{-12.787f,7.831f,25.004f},{-8.944f,5.411f,0},31);
            checkSteps(s.mesh,{-22.743f,13.242f,26.027f},{0,4.376f,7.255f},25);
        }
        for(auto camera:{s.walk,s.reverse,s.aerial,s.close}){
            Vec d=camera.target-camera.eye;
            check(dot(d,d)>.01f && camera.fov>0 && camera.fov<90,"bad camera");
        }
        auto p=s.walk.eye;
        check(p.x>=s.walkMin.x && p.x<=s.walkMax.x && p.z>=s.walkMin.z && p.z<=s.walkMax.z,"outside deck");
        std::cout<<s.mesh.indices.size()/3<<" fixed + "<<s.afloat.indices.size()/3<<" floating triangles\n";
    }
    return 0;
} catch(const std::exception& e) {
    std::cerr<<e.what()<<"\n";
    return 1;
}
