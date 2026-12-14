#include "film.hpp"
#include <cstdlib>

namespace windfilm {
FilmInfo describe() { return {"test",256,128,1,false,3,24,2}; }

void render(Renderer& renderer) {
    // Exercise the same frame and tone-mapping paths as a production film.
    renderer.gpu.loadSource(R"(
        struct Shot { eye: vec4f, right: vec4f, up: vec4f, ahead: vec4f, color: vec4f }
        @group(0) @binding(0) var<uniform> shot: Shot;

        @fragment fn composite(@builtin(position) p: vec4f) -> @location(0) vec4f {
            let xy = vec2u(p.xy);
            let previous = textureLoad(tex2,xy,0);
            let source = textureLoad(tex0,xy,0);
            let z = textureLoad(depth1,xy,0);
            return shot.color + (previous + source) * z;
        }
        @fragment fn grade(@builtin(position) p: vec4f) -> @location(0) vec4f {
            let uv = p.xy / vec2f(textureDimensions(tex0));
            return mix(textureSample(tex0,linearClamp,uv),sampleGlow(0,uv),shot.color.a);
        }
    )");
    struct Shot {
        float eye[4], right[4], up[4], ahead[4], color[4];
    };
    const bool badSample = std::getenv("WINDFILM_TEST_BAD_CAMERA") != nullptr;
    renderer.frames([&](int frame) {
        renderer.gpu.pass(renderer.color,renderer.depth);
        Shot shot{{0,0,0,1},{1,0,0,1},{0,1,0,0},{0,0,-1,1},{float(frame),0,1,1}};
        for (int i=0; i<renderer.job.samples; ++i) {
            if (badSample && i == 1) {
                // A valid reflection must not authorize a plain uniform for the main view.
                auto mirror = shot;
                mirror.up[1] = -1;
                renderer.gpu.camera(mirror);
                renderer.accumulate(renderer.gpu.uniform(shot),{});
            } else {
                renderer.accumulate(renderer.gpu.camera(shot),{});
            }
        }
    });
}
} // namespace windfilm
