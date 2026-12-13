#include "gpu.hpp"
#include <fstream>
#include <random>
#include <stdexcept>

namespace windfilm {
std::string loadText(const std::filesystem::path& path) {
    std::ifstream input(path);
    if (!input) throw std::runtime_error("Cannot read shader " + path.string());
    return std::string(std::istreambuf_iterator<char>(input), {}) + "\n";
}

void GPU::load(const std::filesystem::path& directory, std::initializer_list<std::string> files,
               std::string source) {
    for (const auto& file : files) source += loadText(directory / (file + ".wgsl"));
    source = std::string("const windfilmPanorama = ") + (cubeFace >= 0 ? "true" : "false") + ";\n" + source;
    loadSource(source + loadText("renderer/shaders/output.wgsl"));
}

Texture GPU::noise(uint32_t seed) {
    auto result = texture(512, 512, Format::RGBA8Unorm);
    std::mt19937 generator(seed);
    std::vector<uint32_t> values(512*512);
    for (auto& value : values) value = generator();
    upload(result, values.data(), values.size()*sizeof(uint32_t));
    return result;
}

Binding sampled(uint32_t slot, const Texture& texture) {
    Binding b{};
    b.binding = slot;
    b.textureView = texture.CreateView();
    return b;
}

Binding image(uint32_t index, const Texture& texture) { return sampled(8 + index, texture); }

Binding depthMap(uint32_t index, const Texture& texture) { return sampled(20 + index, texture); }

void GPU::mipmaps(const Texture& texture, const Texture& bloomSource) {
    // Separate views prevent sampling the level that is currently being written.
    for (uint32_t level = bloomSource ? 0 : 1; level < texture.GetMipLevelCount(); ++level) {
        Binding input{};
        input.binding = 8;
        input.textureView = level ? Target(texture, level - 1).view : bloomSource.CreateView();
        pass(Target(texture, level)).screen(bloomSource ? "downsample" : "mipmap", {clamp, input});
    }
}
}
