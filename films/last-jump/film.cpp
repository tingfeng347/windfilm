#include "film.hpp"
#include "vec.hpp"
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <vector>

namespace {
using V = windfilm::Vec3;
struct Vertex { windfilm::Vec4 p, n; };
static_assert(sizeof(Vertex) == 32);
std::vector<Vertex> mesh;

void tri(V a,V b,V c,V na,V nb,V nc,int mat,float tone=1) {
    auto point=[=](V p,V n) {
        mesh.push_back({{p.x,p.y,p.z,float(mat)}, {n.x,n.y,n.z,tone}});
    };
    point(a,na);
    point(b,nb);
    point(c,nc);
}
} // namespace

#include "scene/camera.hpp"
#include "scene/ship.hpp"
#include "scene/fleet.hpp"

namespace windfilm {
FilmInfo describe() {
    return {"最后一次跃迁",4096,2160,8,false,720,24,714,nullptr,{78,240,360,552,648}};
}

void render(Renderer& r) {
    r.load({"common","planets","cosmos","surface","optics"});
    auto& gpu = r.gpu;
    buildShip();
    auto shipCount = uint32_t(mesh.size());
    buildFleet();
    auto alienCount = uint32_t(mesh.size()) - shipCount;
    auto fleets = fleetPositions();
    auto vertices = gpu.storage(1,mesh.data(),mesh.size());
    auto instances = gpu.storage(2,fleets.data(),fleets.size());
    mesh.clear();
    mesh.shrink_to_fit();

    auto noise = gpu.noise(83);
    auto sphere = gpu.texture(8192,4096,hdr,true);
    gpu.pass(sphere).screen("atlas",{gpu.repeat,image(0,noise)});
    gpu.mipmaps(sphere);

    // Static depth maps measure how much of the sky is visible to the hull.
    auto ambient = gpu.texture(1536,1536,depthFormat,false,12);
    std::array<Q,36> axes{};
    const float gr=(1.f+std::sqrt(5.f))*.5f;
    int index=0;
    for (int a : {-1,1}) for (int b : {-1,1}) for (int c=0;c<3;++c) {
        V light{};
        light[(c+1)%3]=float(a);
        light[(c+2)%3]=gr*b;
        light=unit(light);
        V lx=unit(crossV(light,V{0,1,0})), ly=crossV(lx,light);
        Shot setup{};
        axes[index*3]=setup.light=pack(light,0);
        axes[index*3+1]=setup.lx=pack(lx,0);
        axes[index*3+2]=setup.ly=pack(ly,0);
        gpu.pass({},Target(ambient,0,index)).draw({"shadow","",Depth::Less},
                                                 {gpu.uniform(setup),vertices},{shipCount});
        ++index;
    }
    auto environment = gpu.uniform(axes,3);
    gpu.submit();

    auto shadow = gpu.texture(4096,4096,depthFormat);
    Q previousLight{};
    r.frames([&](int frame) {
        for (int j=0; j<r.job.samples; ++j) {
            auto sample=cameraSample(j,r.job.samples);
            float ft=frame+.24f+sample.dt*(frame<78?.34f:.46f);
            auto s=camera(ft/24,r.width,r.height,sample.x,sample.y);
            s.time.z=j;
            s.time.w=r.job.samples;
            auto shot=gpu.uniform(s);
            if (inner(s.light-previousLight,s.light-previousLight)>0) {
                gpu.pass({},shadow).draw({"shadow","",Depth::Less},{shot,vertices},{shipCount});
                previousLight=s.light;
            }
            {
                auto pass=gpu.pass(r.color,r.depth,false,1);
                pass.screen("drawSky",{shot,gpu.repeat,gpu.mipRepeat,image(0,noise),image(1,sphere)});
                auto draw=[&](Range range) {
                    pass.draw({"model","material",Depth::Less},
                              {shot,vertices,instances,environment,gpu.repeat,gpu.compare,
                               image(0,noise),depthMap(2,shadow),sampled(25,ambient)},range);
                };
                draw({shipCount});
                if (frame>=648) draw({alienCount,shipCount,uint32_t(fleets.size())});
            }
            r.accumulate(shot,{});
        }
    });
}
} // namespace windfilm
