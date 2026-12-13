#include "film.hpp"
#include "model.hpp"
#include "scene/camera.hpp"
#include "scene/suit.hpp"
#include "scene/terrain.hpp"
#include "scene/ocean.hpp"
#include "scene/fracture.hpp"
#include "scene/contacts.hpp"

namespace windfilm {
namespace {
void load(GPU& gpu) {
    // Sound, poses, the contact probe and the final image share one clock in beats.h.
    std::string beats =
        "const HUMAN_CALL: i32 = "+std::to_string(HUMAN_CALL)+";\n"+
        "const OCEAN_CALL: i32 = "+std::to_string(OCEAN_CALL)+";\n"+
        "const GAP_ONE: i32 = "+std::to_string(GAP_ONE)+";\n"+
        "const GAP_TWO: i32 = "+std::to_string(GAP_TWO)+";\n";
    gpu.load(std::filesystem::path(FILM_FOLDER)/"shaders",
             {"common","surface","jupiter","materials","hand","ocean","ice","optics","contacts"},beats);
}

void check(GPU& gpu) {
    load(gpu);
    contacts::check(gpu);
}

constexpr int probes=12;
std::array<Q,3*probes> probeAxes() {
    std::array<Q,3*probes> axes{};
    int at=0;
    for (float i:{-1.f,1.f}) for (float j:{-1.f,1.f}) for (int w=0;w<3;w++) {
        V dir{};
        dir[(w+1)%3]=i;
        dir[(w+2)%3]=j*1.618034f;
        dir=turn(Y,.31f).vec(norm(dir));
        V u=norm(cross(dir,Y)),v=cross(u,dir);
        axes[at++]=q(dir);
        axes[at++]=q(u);
        axes[at++]=q(v);
    }
    return axes;
}
} // namespace

FilmInfo describe() { return {"回敲",4032,1728,16,true,NFRAMES,FPS,CUT_BLACK,check,{120,240,408,576,712},true}; }

void render(Renderer& r) {
    auto& gpu=r.gpu;
    load(gpu);
    auto noise=gpu.noise(467);
    auto cracks=gpu.texture(plates::D,plates::D,Format::RGBA8Unorm,true);
    {
        auto grid=plates::build();
        gpu.upload(cracks,grid.data(),grid.size()*sizeof(plates::Mark));
    }
    suit::build();
    auto eva=Model::bake(gpu,bones);
    terrain::build(r.job.cubemap);
    auto land=Model::bake(gpu,bones);
    Model life{};
    auto ocean=gpu.texture(r.width,r.height,hdr,true);
    int mw=r.width/2, mh=r.height/2;
    auto mirror=gpu.texture(mw,mh,hdr,true),mirrorZ=gpu.texture(mw,mh,depthFormat);
    auto planet=gpu.texture(3072,3072,hdr,true);
    auto shadow=gpu.texture(3072,3072,depthFormat);
    auto terrainZ=gpu.texture(5120,5120,depthFormat);
    auto ambient=gpu.texture(928,928,depthFormat,false,probes);
    auto axes=probeAxes();
    auto environment=gpu.uniform(axes,3);
    {
        Shot setup=camera(0,r.width,r.height,0,0,0,0);
        setup.take.w=2;
        Poses rest{};
        auto shot=gpu.uniform(setup);
        gpu.pass({},terrainZ).draw({"shadowVert","",Depth::Less},
                                    {shot,land.vertices,gpu.storage(2,&rest)},land.range());
        gpu.pass(planet).screen("gasGiant",{shot,gpu.repeat,image(0,noise)});
        gpu.mipmaps(planet);
        gpu.mipmaps(cracks);
        gpu.submit();
    }

    int last=-1;
    r.frames([&](int frame) {
        int take=int(camera(frame,r.width,r.height,0,0,0,0).take.x);
        if (take!=last) {
            life={};
            if (take>=BENEATH) {
                sea::build(take);
                life=Model::bake(gpu,bones);
            }
            last=take;
        }
        bool useAmbient=take==LISTEN || take==BENEATH || frame<462;
        int n=r.job.samples;
        for (int j=0; j<n; ++j) {
            auto a=cameraSample(j,n);
            // All six faces share the pinhole. Keep temporal and pixel sampling.
            if (r.job.cubemap) a.lensX=a.lensY=0;
            float ft=frame+.24f+a.dt*(take==ASCENT ? .323f : .458f);
            Shot s=camera(ft,r.width,r.height,a.x,a.y,a.lensX,a.lensY);
            s.time.z=j;
            s.time.w=n;
            r.focus=s.take.y>0;
            Poses pose{};
            suit::pose(s,pose);
            if (take>=BENEATH) sea::pose(s,pose);
            auto poses=gpu.storage(2,&pose);
            auto shot=gpu.camera(s);
            auto castShadow=[&](Target target,const Binding& view) {
                gpu.pass({},target).draw({"shadowVert","",Depth::Less},
                                          {view,eva.vertices,poses},eva.range());
            };
            auto geometry=[&](Pass& pass,const Binding& view) {
                auto draw=[&](const Model& m) {
                    pass.draw({"model","material",Depth::Greater},
                              {view,m.vertices,poses,environment,gpu.repeat,gpu.compare,gpu.mipClamp,
                               image(0,noise),image(1,planet),image(6,ocean),depthMap(2,shadow),
                               depthMap(3,terrainZ),sampled(25,ambient)},m.range());
                };
                draw(eva);
                if (take!=BENEATH || r.job.cubemap) draw(land);
            };
            if (!j && useAmbient) {
                Shot probe=s;
                probe.shadow.w=1.36f;
                for (int k=0; k<probes; ++k) {
                    probe.light=axes[3*k];
                    probe.lx=axes[3*k+1];
                    probe.ly=axes[3*k+2];
                    castShadow(Target(ambient,0,k),gpu.uniform(probe));
                }
            }
            if (!j || take==LISTEN || take==BENEATH) castShadow(shadow,r.job.web ? gpu.uniform(s) : shot);
            if (!j && take<=BENEATH) {
                Shot m=s;
                m.take.w=1;
                m.eye.y*=-1;
                m.right.y*=-1;
                m.up.y*=-1;
                m.ahead.y*=-1;
                m.info.x=mw;
                m.info.y=mh;
                m.info.z=m.info.w=0;
                {
                    auto pass=gpu.pass(mirror,mirrorZ);
                    geometry(pass,gpu.camera(m));
                }
                gpu.mipmaps(mirror);
            }
            if (take>=BENEATH && life.count) {
                gpu.pass(ocean).draw({"submerge","plankton",Depth::Off,true},
                                     {shot,life.vertices,poses,gpu.repeat,image(0,noise)},life.range());
                gpu.mipmaps(ocean);
            }
            {
                auto pass=gpu.pass(r.color,r.depth);
                pass.screen("world",{shot,gpu.repeat,gpu.compare,gpu.mipClamp,gpu.mipRepeat,
                                     image(0,noise),image(1,planet),image(4,cracks),image(5,mirror),
                                     image(6,ocean),depthMap(2,shadow),depthMap(3,terrainZ)},Depth::Write);
                geometry(pass,shot);
            }
            r.accumulate(shot,{});
        }
    });
}
} // namespace windfilm
