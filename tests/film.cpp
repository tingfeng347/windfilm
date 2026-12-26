#include "film.hpp"
#include <cstdlib>
#include <stdexcept>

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
        @fragment fn gradeDeep(@builtin(position) p: vec4f) -> @location(0) vec4u {
            // The CPU wrote the culling direction and tangent into color.
            // A mismatch with the GPU uniform turns this face black.
            let uv = p.xy / vec2f(textureDimensions(tex0));
            let seen = textureSample(tex0,linearClamp,uv) + sampleGlow(0,uv);
            if any(shot.color != vec4f(shot.ahead.xyz, shot.eye.w)) || seen.a < 0. {
                return vec4u(0);
            }
            let xy = (uv * 2. - 1.) * shot.eye.w;
            let ray = normalize(shot.ahead.xyz + xy.x * shot.right.xyz - xy.y * shot.up.xyz);
            return vec4u(vec3u(round((ray + 1.) * 32767.5)), 65535u);
        }
    )");
    struct Shot {
        float eye[4], right[4], up[4], ahead[4], color[4];
    };
    const bool badSample = std::getenv("WINDFILM_TEST_BAD_CAMERA") != nullptr;
    renderer.frames([&](int frame) {
        renderer.gpu.pass(renderer.color,renderer.depth);
        Shot shot{{0,0,0,1},{1,0,0,1},{0,1,0,0},{0,0,-1,1},{float(frame),0,1,1}};
        const auto view = renderer.gpu.cameraView(shot);
        const int face = renderer.gpu.cubemapFace();
        if ((face >= 0) != renderer.job.cubemap || face > 5 ||
            view.eye[3] != float(renderer.width)/(renderer.width-2*renderer.job.cubeBorder) ||
            view.right[3] != 1 || view.ahead[3] != 1 || view.color[0] != frame)
            throw std::runtime_error("Unexpected CPU camera");
        if (renderer.job.deep) {
            for (int i=0; i<3; ++i) shot.color[i] = view.ahead[i];
            shot.color[3] = view.eye[3];
        }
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
