#include "film.hpp"
#include "model.hpp"
#include "scene/camera.hpp"
#include "scene/parasol.hpp"
#include "scene/street.hpp"

namespace windfilm {
namespace {
struct Set {
    Model model;
    uint32_t streetCount, opaque, glassStart;

    void build(GPU& gpu, int stage) {
        seed=719;
        if (stage==RING) {
            finale::build();
            opaque=glassStart=streetCount=uint32_t(inds.size());
        } else {
            street::build(stage);
            streetCount=uint32_t(inds.size());
            local={};
            joint=0;
            channel=0;
            seed=735;
            prop::build(stage);
            opaque=uint32_t(inds.size());
            panel(O,X*2300,Z*2300,ROAD);
            glassStart=uint32_t(inds.size());
            prop::glass(stage);
        }
        model=Model::bake(gpu,JOINTS);
    }
};

Shot reflected(Shot s,int width,int height) {
    s.stage.w=1;
    s.eye.y*=-1;
    s.right.y*=-1;
    s.up.y*=-1;
    s.ahead.y*=-1;
    s.info.x=width;
    s.info.y=height;
    if (int(s.stage.x)==CLOSE) {
        // In the macro shot each droplet shows the same inverted street.
        s.eye=q(V{0,.31f,-1.45f},.655f);
        s.right=q(-X,1.f);
        s.ahead=q(norm(Z+.31f*Y));
        s.up=q(norm(Y-.31f*Z),.03f);
        s.info.z=s.info.w=0;
    }
    return s;
}
} // namespace

FilmInfo describe() { return {"雨停之前",3840,2160,8,false,720,24,710,nullptr,{144,264,408,576}}; }

void render(Renderer& r) {
    r.load({"common","surface","street","finale","chrome","atmosphere","env","water","optics"});
    auto& gpu=r.gpu;
    auto noise=gpu.noise(482);
    auto wet=gpu.texture(r.width,r.height);
    int mw=r.width*2/3, mh=r.height*2/3;
    auto mirror=gpu.texture(mw,mh), mirrorZ=gpu.texture(mw,mh,depthFormat);
    Set set{};
    int current=-1;
    r.frames([&](int frame) {
        int stage=stageFor((frame+.25f)/24);
        if (stage!=current) {
            set.build(gpu,stage);
            current=stage;
        }
        auto& model=set.model;
        int n=r.job.master && stage==RING ? 10 : r.job.samples;
        r.focus=stage!=RING;
        for (int j=0; j<n; ++j) {
            auto a=cameraSample(j,n);
            // All six faces share the pinhole. Keep temporal and pixel sampling.
            if (r.job.cubemap) a.lensX=a.lensY=0;
            float ft=frame+.26f+a.dt*.492f;
            Shot s=camera(ft/24,r.width,r.height,a.x,a.y,a.lensX,a.lensY);
            s.time.z=j;
            s.time.w=n;
            Poses bones{};
            if (stage==RING) finale::pose(s,bones);
            else {
                street::pose(s,bones);
                prop::pose(s,bones);
            }
            auto poses=gpu.storage(2,&bones);
            auto opaque=[&](Pass& pass,const Binding& view,const Texture& reflection,uint32_t count) {
                pass.screen("drawSky",{view,gpu.repeat,image(0,noise)});
                pass.draw({"model","material",Depth::Greater},
                          {view,model.vertices,poses,gpu.clamp,gpu.repeat,image(0,noise),
                           image(1,reflection)},model.range(0,count));
            };
            if (stage!=RING && s.eye.y<240 && j==0) {
                auto view=gpu.camera(reflected(s,mw,mh));
                auto pass=gpu.pass(mirror,mirrorZ);
                opaque(pass,view,noise,stage==CLOSE ? set.streetCount : set.opaque);
            }
            auto shot=gpu.camera(s);
            {
                auto pass=gpu.pass(r.color,r.depth);
                opaque(pass,shot,mirror,set.glassStart);
            }
            if (stage!=RING) {
                auto pass=gpu.pass(wet,r.depth,true);
                pass.screen("copyBase",{image(0,r.color)});
                pass.draw({"model","clearCoat",Depth::Greater},
                          {shot,model.vertices,poses,gpu.clamp,gpu.repeat,image(0,r.color),
                           image(1,noise),image(2,mirror)},model.range(set.glassStart,model.count));
            }
            if (stage!=RING) {
                auto pass=gpu.pass(r.color,r.depth,true);
                pass.screen("copyBase",{image(0,wet)});
                pass.draw({"precip","rainPixel",Depth::Greater,false,true},
                          {shot,gpu.clamp,image(0,wet)},{4,0,s.time.x>19 ? 54000u : 59000u});
            }
            r.accumulate(shot,{gpu.repeat,image(3,noise)});
        }
    });
}
} // namespace windfilm
