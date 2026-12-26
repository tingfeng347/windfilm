#include "station.hpp"
#include "staff.hpp"
#include "region.hpp"
#include <bit>
#include <filesystem>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <string>

namespace fs=std::filesystem;
using namespace chaochi;

namespace {
void save(const fs::path& name,const Mesh& m) {
    static_assert(std::endian::native==std::endian::little);
    static_assert(sizeof(float)==4 && sizeof(Vec)==12 && sizeof(std::uint32_t)==4);
    std::ofstream out;
    out.exceptions(std::ios::badbit|std::ios::failbit);
    out.open(name,std::ios::binary);
    auto dump=[&](auto* p, std::size_t n){if(n)out.write(reinterpret_cast<const char*>(p),n);};
    if(m.vertices.size()>UINT32_MAX || m.indices.size()>UINT32_MAX || m.indices.size()%3)
        throw std::length_error("invalid mesh size");
    const std::uint32_t counts[]={std::uint32_t(m.vertices.size()),std::uint32_t(m.indices.size())};
    dump(counts,sizeof(counts));
    for(auto& v:m.vertices){
        auto p=v.position, n=v.normal;
        const float packed[]={p.x,p.y,p.z,float(v.color),n.x,n.y,n.z,float(v.material)};
        if(!std::isfinite(p.x+p.y+p.z) || !(std::abs(site::dot(n,n)-1)<.003f) ||
           v.color>0xffffff || v.material<0 || v.material>14) throw std::runtime_error("invalid vertex: "+name.string());
        dump(packed,sizeof(packed));
    }
    for(auto i:m.indices) if(i>=counts[0])throw std::runtime_error("index outside vertex buffer");
    dump(m.indices.data(),m.indices.size()*4);
    out.close();
    std::cout<<name.filename()<<": "<<counts[0]<<" vertices, "<<counts[1]/3<<" triangles\n";
}
std::ostream& operator<<(std::ostream& out, Vec v) {
    return out<<'['<<v.x<<','<<v.y<<','<<v.z<<']';
}
std::ostream& operator<<(std::ostream& out, Camera c) {
    return out<<R"({"eye":)"<<c.eye<<R"(,"target":)"<<c.target<<R"(,"fov":)"<<c.fov<<'}';
}
}

int main(int argc,char** argv) try {
    if(argc<2)throw std::invalid_argument("expected station IDs");
    std::ofstream views;
    views.exceptions(std::ios::badbit|std::ios::failbit);
    views.open("cameras.json");
    views<<std::setprecision(8)<<'{';
    for(int i=1;i<argc;++i) {
        std::string id=argv[i];
        auto s=makeStation(id);
        save(id+".mesh",s.mesh);
        save(id+"-afloat.mesh",s.afloat);
        if(i>1) views<<',';
        views<<std::quoted(id)<<R"(:{"views":[)"<<s.aerial<<','<<s.walk<<','<<s.reverse<<','<<s.close
             <<R"(],"walkMin":)"<<s.walkMin<<R"(,"walkMax":)"<<s.walkMax<<'}';
    }
    views<<"}\n";
    views.close();
    save("staff.mesh",makeStaff());
    Mesh blank;
    site::signboard(site::Builder{blank},{0,3.58f,.012f},.302f);
    save("blank.mesh",blank);
    save("region.mesh",map::makeRegion());
    return 0;
} catch(const std::exception& e){
    std::cerr<<"chaochi: "<<e.what()<<'\n';
    return 1;
}
