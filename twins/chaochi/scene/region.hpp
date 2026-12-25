#pragma once
#include "station_mesh.hpp"
#include <array>
#include <fstream>
#include <string>
#include <stdexcept>
#include <vector>

namespace chaochi::map {
using namespace site;
struct Pier {
    std::string id;
    float x,z,yaw;
    // Inverse of the station frame. Heights near the shoreline are blended
    // to meet the modelled pier. Do not use this mesh to measure elevations.
    float join(float east,float south,float h) const {
        float u=east-x, v=south-z, d=std::hypot(u,v);
        if(d>=240) return h;
        float px=std::cos(yaw)*u-std::sin(yaw)*v;
        float pz=std::sin(yaw)*u+std::cos(yaw)*v;
        float shore=pz-18, altitude=4.21f, inner=76.f;
        if(id=="tai_o"){
            shore=std::max({pz-26,-pz-143,std::abs(px-.052f*std::max(-pz,0.f))-32});
            altitude=4.f;
            inner=153.f;
        } else if(id=="qby"){
            shore=pz-16;
            inner=169.f;
        } else if(id=="tai_po"){
            shore=pz-22;
        } else if(id=="tsim"){
            shore=pz-16;
        } else if(id=="sp"||id=="tai_miu"){
            shore=pz-34+std::sin(px*.08f)*2;
        }
        float surface=std::lerp(-5.f,altitude,std::clamp(.52f+shore*.24f,0.f,1.f));
        float a=std::clamp((d-inner)/(240.f-inner),0.f,1.f);
        return std::lerp(surface,h,a*a*(3-2*a));
    }
};

struct Block {
    std::int16_t x,z;
    unsigned char angle,w,d,h;
};
static_assert(sizeof(Block)==8);

inline float meters(int n) {return n*n*(1.f/64.f);}
inline float mix4(float a,float b,float c,float d,float u,float v) {
    return std::lerp(std::lerp(a,b,u),std::lerp(c,d,u),v);
}
struct Grid {
    int nx,nz,cell;
    std::vector<unsigned char> heights;
    std::vector<float> streets;
    std::vector<Pier> piers;
    int pos(int i,int j) const {
        return std::clamp(j,0,nz-1)*nx+std::clamp(i,0,nx-1);
    }
    float x(int i) const {return float(i*cell-32000);}
    float z(int j) const {return float(j*cell-24000);}
    float elevation(int i,int j) const {
        int raw=heights[pos(i,j)];
        return raw?std::max(meters(raw),3.9f):-9.f;
    }
    float height(float east,float south) const {
        float a=std::max(0.f,(east+32000)/cell), b=std::max(0.f,(south+24000)/cell);
        int i=int(a),j=int(b);
        return mix4(elevation(i,j),elevation(i+1,j),elevation(i,j+1),elevation(i+1,j+1),a-i,b-j);
    }
    Coat ground(int i, int j, float y, Vec n) const {
        float cavity=0;
        for(int s:{1,4,11}) {
            float av=(elevation(i-s,j)+elevation(i+s,j)+elevation(i,j-s)+elevation(i,j+s))*.25f;
            cavity+=std::clamp((y-av)/(s*cell),-.35f,.27f);
        }
        float k=std::clamp(.93f+.4f*cavity,.70f,1.12f);
        int sod=n.y<.81f?0x817c65:y>550?0x737545:y>130?0x56673a:0x4a6640;
        float street=streets[pos(i,j)];
        if(street>.08f)sod=street>.44f?0x998e7f:0x7f8061;
        if(y<1)sod=0xc2ae8e;
        return tone({std::uint32_t(sod),12},k);
    }
    Vec normal(int i,int j) const {
        return unit({elevation(i-1,j)-elevation(i+1,j),2.f*cell,elevation(i,j-1)-elevation(i,j+1)});
    }
    void patch(Builder g,int i,int j,const Pier& p) const {
        constexpr int steps=16;
        float stride=float(cell)/steps;
        auto at=[&](float u, float v){return p.join(u,v,height(u,v));};
        for(int r=0;r<=steps;++r)for(int c=0;c<=steps;++c){
            float u=x(i)+c*stride,v=z(j)+r*stride, h=at(u,v);
            Vec n=unit({at(u-stride,v)-at(u+stride,v),stride*2,at(u,v-stride)-at(u,v+stride)});
            auto t=g.vertex({u,h,v},n,ground(i,j,h,n));
            if(c&&r)g.quad(t-steps-2,t-1,t,t-steps-1);
        }
    }
    void terrain(Builder g,int i0,int j0,int span) const {
        std::vector<std::uint32_t> vertices((span+1)*(span+1),UINT32_MAX);
        auto point=[&](int i,int j) {
            auto& id=vertices[(j-j0)*(span+1)+i-i0];
            if(id==UINT32_MAX) {
                float y=elevation(i,j);
                Vec n=normal(i,j);
                id=g.vertex({x(i),y,z(j)},n,ground(i,j,y,n));
            }
            return id;
        };
        for(int j=j0;j<std::min(nz-1,j0+span);++j)for(int i=i0;i<std::min(nx-1,i0+span);++i) {
            const Pier* pier=nullptr;
            for(auto& s:piers) if(std::abs(x(i)+.5f*cell-s.x)<240+.5f*cell &&
                                   std::abs(z(j)+.5f*cell-s.z)<240+.5f*cell){pier=&s; break;}
            if(pier){
                patch(g,i,j,*pier);
                continue;
            }
            float a=elevation(i,j),b=elevation(i+1,j),c=elevation(i,j+1),d=elevation(i+1,j+1);
            if(std::max({a,b,c,d})<0)continue;
            // Split along a contour instead of introducing a fixed diagonal seam.
            if(std::abs(a-d)<std::abs(b-c)){
                auto p=point(i,j), q=point(i,j+1), r=point(i+1,j+1), s=point(i+1,j);
                g.quad(p,q,r,s);
            }else{
                auto p=point(i+1,j), q=point(i,j), r=point(i,j+1), s=point(i+1,j+1);
                g.quad(p,q,r,s);
            }
        }
    }
    void city(Builder scene,const Block& b) const {
        float u=float(b.x),v=float(b.z), w=meters(b.w),d=meters(b.d),h=meters(b.h);
        float base=std::max(height(u,v),4.f);
        float top=base+h;
        Builder g=scene.placed({u,0,v},b.angle*turn/512);
        Vec dx=X*w, dz=Z*d, roof=Y*top;
        // Sink the base into the coarser terrain so it never floats above a slope.
        Vec wall=Y*(h+std::min(base+3.f,12+.52f*std::max(w,d)));
        unsigned int i=(std::uint32_t(b.x)*3343U)^(std::uint32_t(b.z)*65537U);
        constexpr std::uint32_t paint[]={0xc6beb0,0xc6c6b8,0xb6af9e,0xddd4c0,0xbbc0bb,0xcecec6,0xa89986,0xb2b9b4};
        Coat facades{h>169&&(i&1)?0x86a2a6:paint[i%8],13};
        g.panel(roof,dx,-dz,{0xc5bfb0,13});
        for(float s:{-1.f,1.f}){
            g.panel(roof-wall*.5f+dz*(s*.5f),dx*s,wall,facades);
            g.panel(roof-wall*.5f+dx*(s*.5f),dz*(-s),wall,facades);
        }
        if(h>135) g.box(roof+Y*2.6f,{w*.61f,5.2f,d*.68f},tone(facades,1.04f));
    }
};

template<class T>
inline void read(std::istream& s,T& v) {
    s.read(reinterpret_cast<char*>(&v),sizeof(v));
}

inline Mesh makeRegion() {
    std::ifstream data;
    data.exceptions(std::ios::failbit|std::ios::badbit);
    data.open("map.bin",std::ios::binary);
    char header[4];
    Grid grid;
    int count;
    read(data,header); read(data,grid.nx); read(data,grid.nz); read(data,grid.cell); read(data,count);
    if(std::string_view(header,4)!="CC01"||grid.nx<2||grid.nz<2||grid.nx>2000||grid.nz>2000||
       grid.cell<35||grid.cell>125||count<0||count>100000)
        throw std::runtime_error("invalid map");
    grid.heights.resize(grid.nx*grid.nz);
    grid.streets.resize(grid.heights.size());
    data.read(reinterpret_cast<char*>(grid.heights.data()),grid.heights.size());
    std::ifstream piers("anchors.txt");
    Pier p;
    while(piers>>p.id>>p.x>>p.z>>p.yaw)grid.piers.push_back(p);
    if(grid.piers.size()!=7)throw std::runtime_error("incomplete station map");
    const int span=2000/grid.cell;
    const int nx=(grid.nx-1+span-1)/span,nz=(grid.nz-1+span-1)/span;
    std::vector<std::vector<Block>> bins(nx*nz);
    for(int j=0;j<count;++j) {
        Block b;
        read(data,b);
        int u=b.x+32000, v=b.z+24000;
        if(u<0||v<0||u>=(grid.nx-1)*grid.cell||v>=(grid.nz-1)*grid.cell)continue;
        bins[(v/grid.cell/span)*nx+u/grid.cell/span].push_back(b);
        int a=u/grid.cell,bj=v/grid.cell;
        for(int y=-1;y<=2;++y)for(int x=-1;x<=2;++x)
            grid.streets[grid.pos(a+x,bj+y)]+=.20f/(1.f+x*x+y*y);
    }
    Mesh m;
    Builder g{m};
    std::ofstream tiles("tiles.json");
    tiles.exceptions(std::ios::badbit|std::ios::failbit);
    tiles<<'[';
    for(int j=0;j<nz;++j)for(int i=0;i<nx;++i){
        auto first=m.indices.size();
        grid.terrain(g,i*span,j*span,span);
        for(auto& b:bins[j*nx+i])grid.city(g,b);
        if(m.indices.size()==first)continue;
        if(first)tiles<<',';
        tiles<<'['<<grid.x(i*span)+span*grid.cell/2<<','<<grid.z(j*span)+span*grid.cell/2
             <<','<<first<<','<<m.indices.size()-first<<']';
    }
    tiles<<"]\n";
    return m;
}
} // namespace chaochi::map
