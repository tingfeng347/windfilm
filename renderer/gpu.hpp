#pragma once

#include <webgpu/webgpu_cpp.h>
#include <cstdint>
#include <filesystem>
#include <initializer_list>
#include <map>
#include <span>
#include <string>
#include <tuple>
#include <type_traits>
#include <vector>

namespace windfilm {

using Format = wgpu::TextureFormat;
using Buffer = wgpu::Buffer;
using View = wgpu::TextureView;
using Texture = wgpu::Texture;
using Binding = wgpu::BindGroupEntry;
using Bindings = std::initializer_list<Binding>;
constexpr auto hdr = Format::RGBA16Float;
constexpr auto depthFormat = Format::Depth32Float;

enum class Depth { Off, Less, Greater, Write };
struct Pipeline {
    std::string vertex;
    std::string fragment;
    Depth depth = Depth::Off;
    bool additive = false;
    bool strip = false;
};

struct Range {
    uint32_t count = 3;
    uint32_t first = 0;
    uint32_t instances = 1;
    Buffer indices;
};

// An attachment refers to a single mip or array layer. Sampled views can span many.
struct Target {
    View view;
    Format format = Format::Undefined;
    Target() = default;
    Target(const Texture& texture, uint32_t mip = 0, uint32_t layer = 0);
};

Binding sampled(uint32_t slot, const Texture& texture);
Binding image(uint32_t index, const Texture& texture);
Binding depthMap(uint32_t index, const Texture& texture);

class GPU;
class Pass {
public:
    Pass(const Pass&) = delete;
    ~Pass() { pass.End(); }
    void draw(const Pipeline& pipeline, Bindings inputs, const Range& range = {}) {
        drawBound(pipeline, inputs, range);
    }
    void drawBound(const Pipeline& pipeline, std::span<const Binding> inputs, const Range& range = {});
    void screen(const std::string& fragment, Bindings inputs, Depth test = Depth::Off) {
        draw({"screen", fragment, test}, inputs);
    }
private:
    friend class GPU;
    Pass(GPU& gpu, Target color, Target depth, bool keepDepth, float clearDepth);
    GPU& gpu;
    Format format;
    bool hasDepth;
    wgpu::RenderPassEncoder pass;
};

class GPU {
public:
    GPU();
    GPU(const GPU&) = delete;
    // Load one module per film. Global shader functions precede the film's files.
    void load(const std::filesystem::path& directory, std::initializer_list<std::string> files,
              std::string preamble = {});
    void loadSource(const std::string& filmSource);
    Texture texture(uint32_t width, uint32_t height, Format format = hdr,
                    bool mips = false, uint32_t layers = 1);
    Texture noise(uint32_t seed);
    void upload(const Texture& texture, const void* data, size_t bytes);
    void mipmaps(const Texture& texture, const Texture& bloomSource = {});
    Pass pass(Target color, Target depth = {}, bool keepDepth = false, float clearDepth = 0) {
        return Pass(*this, color, depth, keepDepth, clearDepth);
    }
    template<class T> Binding uniform(const T& value, uint32_t binding = 0) {
        static_assert(std::is_trivially_copyable_v<T>);
        return bindBuffer(binding, wgpu::BufferUsage::Uniform, &value, sizeof(value));
    }
    template<class T> Binding storage(uint32_t binding, const T* data, size_t count = 1) {
        static_assert(std::is_trivially_copyable_v<T>);
        return bindBuffer(binding, wgpu::BufferUsage::Storage, data, sizeof(T)*count);
    }
    Buffer indices(std::span<const uint32_t> data);
    void compute(const std::string& kernel, Bindings inputs, uint32_t outputSlot,
                 std::span<float> output, uint32_t groupsX, uint32_t groupsY = 1);
    void submit();
    std::span<const uint8_t> read(const Texture& texture);
    // Binding numbers match renderer/shaders/common.wgsl.
    Binding clamp, repeat, compare, mipClamp, mipRepeat;

private:
    friend class Pass;
    wgpu::Instance instance;
    wgpu::Device device;
    wgpu::ShaderModule module;
    wgpu::CommandEncoder commands;
    using Key = std::tuple<std::string, std::string, Depth, bool, bool, Format, bool>;
    std::map<Key, wgpu::RenderPipeline> pipelines;
    Buffer staging;
    std::vector<uint8_t> pixels;
    wgpu::RenderPipeline pipeline(const Pipeline&, Format, bool hasDepth);
    wgpu::BindGroup group(const wgpu::BindGroupLayout&, std::span<const Binding>);
    Buffer buffer(wgpu::BufferUsage, const void*, size_t);
    Binding bindBuffer(uint32_t, wgpu::BufferUsage, const void*, size_t);
    void wait(wgpu::Future);
    void map(const Buffer& source, size_t bytes, size_t stride, std::span<uint8_t> dest);
};
} // namespace windfilm
