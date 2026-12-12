#include "film.hpp"

namespace windfilm {
FilmInfo describe() { return {"test",256,128,1,false,3,24,2}; }

void render(Renderer& renderer) {
    // Exercise the same frame and tone-mapping paths as a production film.
    renderer.gpu.loadSource(R"(
        struct Shot { color: vec4f }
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
    renderer.frames([&](int frame) {
        renderer.gpu.pass(renderer.color,renderer.depth);
        struct Values { float r,g,b,a; };
        for (int i=0; i<renderer.job.samples; ++i)
            renderer.accumulate(renderer.gpu.uniform(Values{float(frame),0,1,1}),{});
    });
}
} // namespace windfilm
