#include "model.hpp"
#include <array>
#include <cstring>
#include <iostream>
#include <stdexcept>

using namespace windfilm;

static void checkModelBuild(GPU& gpu) {
    panel(O, X, Y, 1);
    auto inner = Model::build(gpu, 1, [] { box(O,{1,1,1},2); });
    if (inner.count!=36 || verts.size()!=4 || inds.size()!=6)
        throw std::runtime_error("Nested upload consumed the outer mesh");
    bool rejected = false;
    try {
        Model::build(gpu, 1, [] { tri(0,1,2); });
    } catch (const std::runtime_error&) {
        rejected = true;
    }
    if (!rejected || Model::bake(gpu, 1).count!=6 || !verts.empty() || !inds.empty())
        throw std::runtime_error("Failed build did not restore the outer mesh");
}

// Uniform linear light should pass through the nine-tap filter unchanged.
// Deliberately exercise odd dimensions and padding in GPU -> CPU transfers.
int main() try {
    GPU gpu;
    checkModelBuild(gpu);
    gpu.loadSource(R"(
        @group(0) @binding(26) var<storage, read> numbers: array<f32>;
        @group(0) @binding(27) var<storage, read_write> squares: array<f32>;
        @compute @workgroup_size(4)
        fn square(@builtin(global_invocation_id) i: vec3u) {
            squares[i.x] = numbers[i.x]*numbers[i.x];
        }
    )");
    std::array<float,4> input{0.0f,1.0f,-3.0f,0.5f}, squares{};
    gpu.compute("square",{gpu.storage(26,input.data(),input.size())},27,squares,1);
    if (squares != std::array<float,4>{0,1,9,0.25f})
        throw std::runtime_error("GPU storage readback differs from input squares");
    for (auto [w, h] : {std::pair{448u, 252u}, {257u, 135u}, {66u, 42u}, {8u, 4u}}) {
        constexpr std::array<uint16_t, 4> pixel{0x3400, 0x3800, 0x4000, 0x3c00};
        std::vector source(w*h, pixel);
        auto in = gpu.texture(w,h);
        gpu.upload(in, source.data(), source.size()*sizeof(pixel));
        auto out = gpu.texture(w/2,h/2,hdr,true);
        gpu.mipmaps(out,in);
        auto pixels = gpu.read(out);
        auto expected = (w/2)*(h/2)*sizeof(pixel);
        if (pixels.size() != expected || std::memcmp(pixels.data(),source.data(),expected))
            throw std::runtime_error("Downsample changed a constant HDR field");
    }
    return 0;
} catch (const std::exception& e) {
    std::cerr << e.what() << '\n';
    return 1;
}
