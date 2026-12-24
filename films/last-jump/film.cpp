#include "film.hpp"
#include "instances.hpp"
#include <algorithm>
#include <array>
#include <bit>
#include <cmath>
#include <cstdint>
#include <map>
#include <numeric>
#include <vector>

namespace {
using V = windfilm::Vec3;
struct Vertex { windfilm::Vec4 p, n; };
static_assert(sizeof(Vertex) == 32);
std::vector<Vertex> mesh;
std::vector<windfilm::Instance> boxes;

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
    return {"最后一次跃迁",4096,2160,8,false,720,24,714,nullptr,{78,240,360,552,648},false,2,7};
}

void render(Renderer& r) {
    r.load({"common","planets","cosmos","surface","optics","flight"});
    auto& gpu = r.gpu;
    buildShip();
    BoxBatch panels(gpu,boxes,1,2);
    // Four instance offsets per texel. Zero keeps the original order, including
    // on native renders. Shadows always use the full unfiltered instance list.
    std::vector<Q> panelOffsets((boxes.size()+3)/4);
    auto visiblePanels=gpu.storage(28,panelOffsets.data(),panelOffsets.size());
    boxes.clear();
    boxes.shrink_to_fit();
    auto shipCount = uint32_t(mesh.size());
    buildFleet();
    auto alienCount = uint32_t(mesh.size()) - shipCount;
    auto fleets = fleetPositions();
    Range fleet{alienCount,shipCount,uint32_t(fleets.size())};
    if (r.job.web) {
        // Each corner is shared by thousands of instances. Match all eight
        // float fields by bits to retain hard edges, seams and material splits.
        using Key = std::array<uint32_t,8>;
        std::map<Key,uint32_t> unique;
        std::vector<uint32_t> indices;
        indices.reserve(alienCount);
        for (uint32_t i=shipCount;i<mesh.size();++i) {
            auto key=std::bit_cast<Key>(mesh[i]);
            auto [it,inserted]=unique.try_emplace(key,shipCount+uint32_t(unique.size()));
            if (inserted) mesh[it->second]=mesh[i];
            indices.push_back(it->second);
        }
        mesh.resize(shipCount+unique.size());
        fleet.first=0;
        fleet.indices=gpu.indices(indices);
        // Keep ships near the edges of the final shot at the end. A new
        // viewpoint can then trim an invisible suffix without a GPU upload.
        // Sort indices so MSVC's stable_sort needs no over-aligned Vec4 storage.
        std::vector<uint32_t> order(fleets.size());
        std::iota(order.begin(),order.end(),0u);
        std::stable_sort(order.begin(),order.end(),[&fleets](uint32_t i,uint32_t j) {
            const auto& a=fleets[i];
            const auto& b=fleets[j];
            return std::abs(a.x)*(236-b.z) < std::abs(b.x)*(236-a.z);
        });
        std::vector<Q> sorted;
        sorted.reserve(fleets.size());
        for (auto index : order) sorted.push_back(fleets[index]);
        fleets.swap(sorted);
    }
    auto vertices = gpu.storage(1,mesh.data(),mesh.size());
    auto instances = gpu.storage(2,fleets.data(),fleets.size());
    mesh.clear();
    mesh.shrink_to_fit();

    auto noise = gpu.noise(83);
    auto sphere = gpu.texture(8192,4096,hdr);
    gpu.pass(sphere).screen("atlas",{gpu.repeat,image(0,noise)});

    auto drawDepth=[&](Target target, const Binding& camera) {
        auto pass=gpu.pass({},target);
        pass.draw({"shadow","",Depth::Less},{camera,vertices},{shipCount});
        pass.draw({"boxShadow","",Depth::Less},{camera,panels.transforms},panels.depth);
    };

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
        drawDepth(Target(ambient,0,index),gpu.uniform(setup));
        ++index;
    }
    auto environment = gpu.uniform(axes,3);
    gpu.submit();

    auto shadow = gpu.texture(4096,4096,depthFormat);
    Q previousLight{};
    Target sunDepth(shadow);
    r.frames([&](int frame) {
        for (int j=0; j<r.job.samples; ++j) {
            auto sample=r.sample(j,r.job.samples);
            float ft=frame+r.frameOffset+.24f+sample.dt*(frame<78?.34f:.46f);
            auto s=camera(ft/24,r.width,r.height,sample.x,sample.y);
            s.time.z=j;
            s.time.w=r.job.samples;
            if (r.interactive) {
                const V eye{49,31,122}, target{0,7,0};
                V forward=unit(target-eye), right=unit(crossV(forward,V{0,1,0}));
                s.eye=pack(eye,.72f);
                s.right=pack(right,float(r.height)/r.width);
                s.up=pack(crossV(right,forward),11.9f);
                s.ahead=pack(forward,length(target-eye));
                s.time.x=11.9f;
                s.time.y=s.time.x*24;
            } else if (r.job.web) {
                const V eye{s.eye.x,s.eye.y,s.eye.z};
                s.ahead.w=frame<78 ? 16.f : length(eye-V{0,7,0});
            }
            auto shot=gpu.camera(s);
            // The camera moves independently of the ship and its directional light.
            // Record a pass for every seekable frame, with a stable key for playback.
            bool relight=inner(s.light-previousLight,s.light-previousLight)>0;
            if (relight) {
                ++sunDepth.depthRevision;
                previousLight=s.light;
            }
            if (relight || (r.job.web && j==0)) drawDepth(sunDepth,shot);
            {
                auto pass=gpu.pass(r.color,r.depth,false,1);
                auto draw=[&](Range range) {
                    pass.draw({"model","material",Depth::Less},
                              {shot,vertices,instances,environment,gpu.repeat,gpu.compare,
                               image(0,noise),depthMap(2,shadow),sampled(25,ambient)},range);
                };
                draw({shipCount});
                pass.draw({"boxModel","material",Depth::Less},
                          {shot,panels.vertices,panels.transforms,environment,gpu.repeat,gpu.compare,
                           image(0,noise),depthMap(2,shadow),sampled(25,ambient),visiblePanels},panels.surface);
                if (frame>=648) draw(fleet);
                // Shade the sky only where opaque geometry left the far plane
                // clear. Preserve depth for contact shadows in composite.
                if (r.interactive) {
                    auto flight=gpu.uniform(std::array<Q,2>{Q{0,0,0,9.6f},Q{}},27);
                    pass.screen("horizon",{shot,gpu.repeat,image(0,noise),image(1,sphere),flight},Depth::LessReadOnly);
                } else {
                    pass.screen("drawSky",{shot,gpu.repeat,image(0,noise),image(1,sphere)},Depth::LessReadOnly);
                }
            }
            r.accumulate(shot,{});
        }
    });
}
} // namespace windfilm
