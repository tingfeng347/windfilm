#include "film.hpp"
#include <algorithm>
#include <bit>
#include <cstdlib>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <stdexcept>

namespace windfilm {
namespace {
std::ofstream output(const char* name) {
    std::ofstream stream;
    stream.exceptions(std::ios::badbit | std::ios::failbit);
    auto directory = std::getenv("WINDFILM_CAPTURE");
    if (!directory) throw std::runtime_error("Missing WINDFILM_CAPTURE directory");
    stream.open(std::filesystem::path(directory) / name, std::ios::binary);
    return stream;
}

void payload(const void* data, size_t bytes) {
    static auto stream = output("assets.bin");
    static size_t offset = 0;
    std::cout << ',' << offset << ',' << bytes << "]\n";
    stream.write(static_cast<const char*>(data), bytes);
    offset += bytes;
}

std::ostream& operator<<(std::ostream& stream, View view) {
    return stream << '[' << view.id << ',' << view.mip << ',' << view.layer << ']';
}
}

GPU::GPU() : clamp{4}, repeat{5}, compare{6}, mipClamp{7}, mipRepeat{17} {}
void GPU::submit() {}

void GPU::loadSource(const std::string& source) {
    auto shader = output("scene.wgsl");
    shader << loadText("renderer/shaders/common.wgsl") << source;
    shader.close();
}

Texture GPU::texture(uint32_t width, uint32_t height, Format format, bool mips, uint32_t layers, uint32_t maxLevels) {
    Texture result{nextId++, mips ? uint32_t(std::bit_width(std::max(width,height))) : 1u, format};
    if (maxLevels) result.levels = std::min(result.levels,maxLevels);
    std::cout << "[\"texture\"," << result.id << ',' << width << ',' << height << ',' << layers
              << ',' << result.levels << ',' << int(format) << "]\n";
    return result;
}

Texture GPU::noise(uint32_t seed) {
    auto result = texture(512,512,Format::RGBA8Unorm);
    std::cout << "[\"noise\"," << result.id << ',' << seed << "]\n";
    return result;
}

void GPU::upload(const Texture& texture, const void* data, size_t bytes) {
    std::cout << "[\"upload\"," << texture.id;
    payload(data,bytes);
}

Target::Target(const Texture& texture, uint32_t mip, uint32_t layer)
    : view{texture.id,int(mip),layer}, format(texture.format) {}

Binding GPU::bindBuffer(uint32_t slot, Data kind, const void* data, size_t bytes) {
    auto id = nextId++;
    const char* usage = kind == Data::Storage ? "STORAGE" : kind == Data::Camera ? "CAMERA" : "UNIFORM";
    std::cout << "[\"buffer\"," << id << ",\"" << usage << "\"," << slot;
    payload(data,bytes);
    return {slot,{},id};
}

void GPU::lens(Buffer id, size_t offset, int index, int count) {
    const auto sample = cameraSample(index, count);
    std::cout << "[\"lens\"," << id << ',' << offset << ',' << std::setprecision(9)
              << sample.x << ',' << sample.y << "]\n";
}

Buffer GPU::indices(std::span<const uint32_t> data) {
    auto id = nextId++;
    std::cout << "[\"buffer\"," << id << ",\"INDEX\",-1";
    payload(data.data(),data.size_bytes());
    return id;
}

Pass::Pass(GPU& owner, Target color, Target depth, bool keep, float clear)
    : gpu(owner), format(color.format), hasDepth(depth.view.id != 0) {
    std::cout << "[\"pass\"," << color.view << ',' << depth.view << ',' << int(keep)
              << ',' << (color.view.id ? clear : 1.f);
    if (!color.view.id && !keep && depth.depthRevision)
        std::cout << ",null," << depth.depthRevision;
    std::cout << "]\n";
}

Pass::~Pass() { std::cout << "[\"end\"]\n"; }

void Pass::drawBound(const Pipeline& spec, std::span<const Binding> inputs, const Range& range) {
    if (!range.count) return;
    std::cout << "[\"draw\"," << std::quoted(spec.vertex) << ',' << std::quoted(spec.fragment)
              << ',' << int(spec.depth) << ',' << int(spec.additive) << ',' << int(spec.strip)
              << ',' << range.count << ',' << range.instances << ',' << range.first << ',' << range.indices;
    for (const auto& input : inputs)
        std::cout << ",[" << input.binding << ',' << input.buffer << ',' << input.textureView << ']';
    std::cout << "]\n";
}

std::span<const uint8_t> GPU::read(const Texture& texture) {
    std::cout << "[\"present\"," << texture.id << "]\n";
    return {};
}

void GPU::compute(const std::string&, Bindings, uint32_t, std::span<float>, uint32_t, uint32_t) {
    throw std::runtime_error("Web export does not support CPU readback from compute passes");
}
}
