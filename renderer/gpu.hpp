#pragma once

#ifndef WINDFILM_WEB
#include <webgpu/webgpu_cpp.h>
#endif
#include <cstddef>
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
std::string loadText(const std::filesystem::path& path);

#ifdef WINDFILM_WEB
enum class Format { Undefined, RGBA16Float, Depth32Float, BGRA8Unorm, RGBA8Unorm, R8Unorm, RGBA16Uint };
using Buffer = uint32_t;
struct View { uint32_t id = 0; int mip = -1; uint32_t layer = 0; };
struct Texture {
    uint32_t id = 0, levels = 1;
    Format format = Format::Undefined;
    explicit operator bool() const { return id != 0; }
    View CreateView() const { return {id}; }
    uint32_t GetMipLevelCount() const { return levels; }
};
struct Binding { uint32_t binding = 0; View textureView; Buffer buffer = 0; };
#else
using Format = wgpu::TextureFormat;
using Buffer = wgpu::Buffer;
using View = wgpu::TextureView;
using Texture = wgpu::Texture;
using Binding = wgpu::BindGroupEntry;
#endif
using Bindings = std::initializer_list<Binding>;
constexpr auto hdr = Format::RGBA16Float;
constexpr auto depthFormat = Format::Depth32Float;

enum class Depth { Off, Less, Greater, Write, LessReadOnly };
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
    Buffer indices{};
};

// An attachment refers to a single mip or array layer. Sampled views can span many.
struct Target {
    View view;
    Format format = Format::Undefined;
    // Nonzero only for a depth-only pass whose result is independent of
    // user camera/input. Change this key whenever any shadow caster or light changes.
    uint32_t depthRevision = 0;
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
    ~Pass();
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
#ifndef WINDFILM_WEB
    wgpu::RenderPassEncoder pass;
#endif
};

class GPU {
    enum class Data { Uniform, Camera, Storage };
public:
    GPU();
    GPU(const GPU&) = delete;
    // Load one module per film. Global shader functions precede the film's files.
    void load(const std::filesystem::path& directory, std::initializer_list<std::string> files,
              std::string preamble = {});
    void loadSource(const std::string& filmSource);
    Texture texture(uint32_t width, uint32_t height, Format format = hdr,
                    bool mips = false, uint32_t layers = 1, uint32_t maxLevels = 0);
    Texture noise(uint32_t seed);
    void upload(const Texture& texture, const void* data, size_t bytes);
    void mipmaps(const Texture& texture, const Texture& bloomSource = {});
    Pass pass(Target color, Target depth = {}, bool keepDepth = false, float clearDepth = 0) {
        return Pass(*this, color, depth, keepDepth, clearDepth);
    }
    template<class T> Binding uniform(const T& value, uint32_t binding = 0) {
        static_assert(std::is_trivially_copyable_v<T>);
        return bindBuffer(binding, Data::Uniform, &value, sizeof(value));
    }
    int cubemapFace() const { return cubeFace; } // -1 for ordinary and web cameras
    // CPU culling needs the same frustum as the shader. Pass the original
    // shot to camera(), not this copy, to avoid rotating it twice.
    template<class T> T cameraView(T shot) const {
        checkCamera<T>();
#ifndef WINDFILM_WEB
        if (cubeFace >= 0) orientFace(&shot);
#endif
        return shot;
    }
    template<class T> Binding camera(const T& shot, uint32_t binding = 0) {
        checkCamera<T>();
        auto result = bindBuffer(binding, Data::Camera, &shot, sizeof(shot));
#ifdef WINDFILM_WEB
        if constexpr (requires { shot.info.z; shot.info.w; shot.time.z; shot.time.w; }) {
            if (shot.time.w > 1 && (shot.info.z || shot.info.w))
                lens(result.buffer, offsetof(T, info)/sizeof(float), int(shot.time.z), int(shot.time.w));
        }
#endif
        return result;
    }
    template<class T> Binding storage(uint32_t binding, const T* data, size_t count = 1) {
        static_assert(std::is_trivially_copyable_v<T>);
        return bindBuffer(binding, Data::Storage, data, sizeof(T)*count);
    }
    Buffer indices(std::span<const uint32_t> data);
    void compute(const std::string& kernel, Bindings inputs, uint32_t outputSlot,
                 std::span<float> output, uint32_t groupsX, uint32_t groupsY = 1);
    void submit();
    std::span<const uint8_t> read(const Texture& texture);
    // Binding numbers match renderer/shaders/common.wgsl.
    Binding clamp, repeat, compare, mipClamp, mipRepeat;

private:
    template<class T> static constexpr void checkCamera() {
        static_assert(std::is_standard_layout_v<T> && std::is_trivially_copyable_v<T>);
        static_assert(offsetof(T, eye) == 0 && offsetof(T, right) == 16 &&
                      offsetof(T, up) == 32 && offsetof(T, ahead) == 48 && sizeof(T::ahead) == 16,
                      "A camera starts with four vec4s: eye, right, up, ahead");
    }
    friend class Pass;
    friend class Renderer;
    int cubeFace = -1;
    float cubeTangent = 1.f;
    Binding bindBuffer(uint32_t, Data, const void*, size_t);
#ifdef WINDFILM_WEB
    uint32_t nextId = 1;
    void lens(Buffer, size_t offset, int index, int count);
#else
    void orientFace(void* data) const;
    std::vector<Buffer> faceCameras;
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
    Binding nativeBuffer(uint32_t, wgpu::BufferUsage, const void*, size_t);
    void wait(wgpu::Future);
    void map(const Buffer& source, size_t bytes, size_t stride, std::span<uint8_t> dest);
#endif
};
} // namespace windfilm
