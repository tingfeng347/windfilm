#include "film.hpp"
#include "model.hpp"
#include "scene/camera.hpp"
#include "scene/town.hpp"
#include "scene/workshop.hpp"
#include "scene/machine.hpp"
#include "scene/vault.hpp"
#include "scene/ark.hpp"
#include <fstream>

namespace windfilm {
namespace {
// The stencil was rasterized once with the original lettering and instrument markings.
// (run length, gray value) pairs expand to a 2048 by 2048 R8 texture on every OS.
Texture labels(GPU& gpu) {
    constexpr size_t size=2048*2048;
    std::ifstream file(std::filesystem::path(FILM_FOLDER)/"scene/labels.rle",std::ios::binary);
    std::vector<uint8_t> pixels;
    pixels.reserve(size);
    while (pixels.size()<size) {
        int n=file.get(), value=file.get();
        if (n<=0 || value<0 || pixels.size()+n>size)
            throw std::runtime_error("Missing or corrupt scene/labels.rle");
        pixels.insert(pixels.end(),n,uint8_t(value));
    }
    auto atlas=gpu.texture(2048,2048,Format::R8Unorm,true);
    gpu.upload(atlas,pixels.data(),pixels.size());
    gpu.mipmaps(atlas);
    return atlas;
}

Model buildScene(GPU& gpu,int stage,bool panoramic) {
    seed=719;
    switch (stage) {
        case TOWN: town::build(panoramic); break;
        case DECK: workshop::build(); break;
        case MACHINE: machine::build(); break;
        case VAULT: vault::build(); break;
        case ARK: ark::build(); break;
    }
    if (inds.empty()) throw std::runtime_error("Empty set");
    return Model::bake(gpu,JOINTS);
}

void pose(Shot& s,Poses& bones) {
    switch (int(s.stage.x)) {
        case TOWN: town::pose(s,bones); break;
        case DECK: workshop::pose(s,bones); break;
        case MACHINE: machine::pose(s,bones); break;
        case VAULT: vault::pose(s,bones); break;
        case ARK: ark::pose(s,bones); break;
    }
}
} // namespace

FilmInfo describe() { return {"日出维修员",4096,2160,20,true,720,24,720,nullptr,
                              {120,240,279,312,341,384,444,471,510,582,648}}; }

void render(Renderer& r) {
    r.load({"common","sky","surface","town","hull","materials","optics"});
    auto& gpu=r.gpu;
    auto noise=gpu.noise(482);
    auto stamps=labels(gpu);
    int sm=r.width>2200 ? 4096 : r.width>=1600 ? 3072 : 2048;
    auto shadow=gpu.texture(sm,sm,depthFormat);
    int current=-1;
    Model model{};
    r.frames([&](int frame) {
        int stage=stageFor((frame+.25f)/24);
        if (stage!=current) {
            model=buildScene(gpu,stage,r.job.cubemap);
            current=stage;
        }
        int n=r.job.samples;
        if (r.job.master) {
            if (stage==DECK) n=std::min(96,n*3);
            if (stage==MACHINE || stage==VAULT) n*=2;
        }
        for (int j=0; j<n; ++j) {
            auto a=cameraSample(j,n);
            // All six faces share the pinhole. Keep temporal and pixel sampling.
            if (r.job.cubemap) a.lensX=a.lensY=0;
            float ft=frame+.26f+a.dt*.492f;
            Shot s=camera(ft/24,r.width,r.height,a.x,a.y,a.lensX,a.lensY);
            s.time.z=j;
            s.time.w=n;
            Poses p{};
            pose(s,p);
            auto shot=gpu.camera(s);
            auto poses=gpu.storage(2,&p);
            if (j==0 || (stage!=TOWN && stage!=ARK && j%3==0))
                gpu.pass({},shadow).draw({"shadow","",Depth::Less},
                                         {r.job.web ? gpu.uniform(s) : shot,model.vertices,poses},model.range());
            {
                auto pass=gpu.pass(r.color,r.depth);
                pass.screen("drawSky",{shot,gpu.repeat,image(0,noise)});
                pass.draw({"model","material",Depth::Greater},
                          {shot,model.vertices,poses,gpu.repeat,gpu.compare,gpu.mipRepeat,
                           image(0,noise),image(1,stamps),depthMap(2,shadow)},model.range());
            }
            r.accumulate(shot,{gpu.repeat,image(3,noise)});
        }
    });
}
} // namespace windfilm
