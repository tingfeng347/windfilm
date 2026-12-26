#include "gpu.hpp"
#include <algorithm>
#include <array>
#include <bit>
#include <cstdlib>
#include <cstring>
#include <iostream>
#include <random>
#include <stdexcept>
#include <string_view>

namespace windfilm {
Pass::~Pass() { pass.End(); }

void GPU::orientFace(void* data) const {
    // FFmpeg c3x2, rludfb. Signed indices refer to right, up and ahead.
    // Rotate each view in its own basis so reflected cameras follow the main view.
    static constexpr int axes[6][3] = {
        {-3, 2, 1}, {3, 2,-1}, {1,-3, 2}, {1, 3,-2}, {1, 2, 3}, {-1, 2,-3}
    };
    std::array<float,16> original;
    std::memcpy(original.data(), data, sizeof(original));
    auto view = original;
    view[3] = cubeTangent; // 90 degrees plus optional overscan on both edges
    view[7] = 1.f;
    for (int column = 0; column < 3; ++column) {
        const int axis = axes[cubeFace][column];
        for (int i = 0; i < 3; ++i)
            view[4*(column+1)+i] = original[4*std::abs(axis)+i] * (axis < 0 ? -1.f : 1.f);
    }
    std::memcpy(data, view.data(), sizeof(view));
}

Binding GPU::bindBuffer(uint32_t slot, Data kind, const void* data, size_t bytes) {
    auto usage = kind == Data::Storage ? wgpu::BufferUsage::Storage : wgpu::BufferUsage::Uniform;
    if (kind != Data::Camera || cubeFace < 0) return nativeBuffer(slot, usage, data, bytes);
    std::vector<uint8_t> copy(bytes);
    std::memcpy(copy.data(), data, bytes);
    orientFace(copy.data());
    auto camera = nativeBuffer(slot, usage, copy.data(), bytes);
    faceCameras.push_back(camera.buffer);
    return camera;
}

namespace {
constexpr auto mode = wgpu::CallbackMode::WaitAnyOnly;

constexpr wgpu::BackendType preferredBackend() {
#if defined(__APPLE__)
    return wgpu::BackendType::Metal;
#elif defined(_WIN32)
    return wgpu::BackendType::D3D12;
#elif defined(__linux__)
    return wgpu::BackendType::Vulkan;
#else
    return wgpu::BackendType::Undefined;
#endif
}

uint32_t pixelSize(Format fmt) {
    switch (fmt) {
        case Format::RGBA16Float:
        case Format::RGBA16Uint: return 8;
        case Format::BGRA8Unorm:
        case Format::RGBA8Unorm: return 4;
        case Format::R8Unorm: return 1;
        default: throw std::invalid_argument("No transfer layout for this texture format");
    }
}
} // namespace

void GPU::wait(wgpu::Future task) {
    if (instance.WaitAny(task, UINT64_MAX) != wgpu::WaitStatus::Success)
        throw std::runtime_error("WebGPU wait failed");
}

GPU::GPU() {
    constexpr auto feature = wgpu::InstanceFeatureName::TimedWaitAny;
    wgpu::InstanceDescriptor settings{};
    settings.requiredFeatureCount = 1;
    settings.requiredFeatures = &feature;
    instance = wgpu::CreateInstance(&settings);
    if (!instance) throw std::runtime_error("Could not initialize WebGPU");
    // An offline render can use a discrete GPU even when the display uses the integrated one.
    auto request = [&](wgpu::BackendType backend) {
        wgpu::RequestAdapterOptions options{};
        options.backendType = backend;
        options.powerPreference = wgpu::PowerPreference::HighPerformance;
        wgpu::Adapter result;
        wait(instance.RequestAdapter(&options, mode, [&](wgpu::RequestAdapterStatus status,
                    wgpu::Adapter a, wgpu::StringView message) {
            if (status == wgpu::RequestAdapterStatus::Success) result = a;
            else std::cerr << std::string_view(message) << '\n';
        }));
        return result;
    };
    auto adapter = request(preferredBackend());
    if (!adapter && preferredBackend() != wgpu::BackendType::Undefined) {
        std::cerr << "Native backend unavailable, trying other WebGPU adapters\n";
        adapter = request(wgpu::BackendType::Undefined);
    }
    if (!adapter) throw std::runtime_error("No compatible WebGPU adapter");
    wgpu::AdapterInfo info{};
    adapter.GetInfo(&info);
    std::cerr << "WebGPU adapter: " << std::string_view(info.device) << " via ";
    switch (info.backendType) {
        case wgpu::BackendType::D3D12: std::cerr << "D3D12"; break;
        case wgpu::BackendType::Vulkan: std::cerr << "Vulkan"; break;
        case wgpu::BackendType::Metal: std::cerr << "Metal"; break;
        default: std::cerr << "backend " << static_cast<int>(info.backendType);
    }
    std::cerr << '\n';
    wgpu::DeviceDescriptor desc{};
    desc.SetUncapturedErrorCallback([](const wgpu::Device&, wgpu::ErrorType, wgpu::StringView msg) {
        std::cerr << "WebGPU error: " << std::string_view(msg) << '\n';
        std::exit(EXIT_FAILURE);
    });
    wait(adapter.RequestDevice(&desc, mode, [&](wgpu::RequestDeviceStatus status,
               wgpu::Device d, wgpu::StringView message) {
        if (status == wgpu::RequestDeviceStatus::Success) device = d;
        else std::cerr << std::string_view(message) << '\n';
    }));
    if (!device) throw std::runtime_error("Could not create GPU device");
    auto sampler = [&](uint32_t slot, bool wrap, bool trilinear = false, bool shadow = false) {
        wgpu::SamplerDescriptor filtering{};
        filtering.magFilter = filtering.minFilter = wgpu::FilterMode::Linear;
        if (wrap) filtering.addressModeU = filtering.addressModeV = wgpu::AddressMode::Repeat;
        if (trilinear) filtering.mipmapFilter = wgpu::MipmapFilterMode::Linear;
        if (shadow) filtering.compare = wgpu::CompareFunction::LessEqual;
        Binding entry{};
        entry.binding = slot;
        entry.sampler = device.CreateSampler(&filtering);
        return entry;
    };
    clamp = sampler(4, false);
    repeat = sampler(5, true);
    compare = sampler(6, false, false, true);
    mipClamp = sampler(7, false, true);
    mipRepeat = sampler(17, true, true);
    commands = device.CreateCommandEncoder();
}

void GPU::loadSource(const std::string& filmSource) {
    const auto text = loadText("renderer/shaders/common.wgsl") + filmSource;
    wgpu::ShaderSourceWGSL code{};
    code.code = text.c_str();
    wgpu::ShaderModuleDescriptor desc{};
    desc.nextInChain = &code;
    pipelines.clear();
    module = device.CreateShaderModule(&desc);
}

Texture GPU::texture(uint32_t width, uint32_t height, Format format, bool mips, uint32_t layers, uint32_t maxLevels) {
    wgpu::TextureDescriptor d{};
    d.size = {width, height, layers};
    d.mipLevelCount = mips ? std::bit_width(std::max(width, height)) : 1;
    if (maxLevels) d.mipLevelCount = std::min(d.mipLevelCount,maxLevels);
    d.format = format;
    d.usage = wgpu::TextureUsage::TextureBinding | wgpu::TextureUsage::RenderAttachment;
    if (format != depthFormat) d.usage |= wgpu::TextureUsage::CopySrc | wgpu::TextureUsage::CopyDst;
    return device.CreateTexture(&d);
}

Texture GPU::noise(uint32_t seed) {
    auto result = texture(512, 512, Format::RGBA8Unorm);
    std::mt19937 generator(seed);
    std::vector<uint32_t> values(512*512);
    for (auto& value : values) value = generator();
    upload(result, values.data(), values.size()*sizeof(uint32_t));
    return result;
}

void GPU::upload(const Texture& t, const void* data, size_t bytes) {
    wgpu::TexelCopyTextureInfo to{};
    to.texture = t;
    wgpu::TexelCopyBufferLayout layout{};
    layout.bytesPerRow = t.GetWidth() * pixelSize(t.GetFormat());
    wgpu::Extent3D size{t.GetWidth(), t.GetHeight(), 1};
    if (bytes != size_t(layout.bytesPerRow) * size.height)
        throw std::runtime_error("Texture upload size mismatch");
    device.GetQueue().WriteTexture(&to, data, bytes, &layout, &size);
}

Target::Target(const Texture& texture, uint32_t mip, uint32_t layer) : format(texture.GetFormat()) {
    wgpu::TextureViewDescriptor d{};
    d.dimension = wgpu::TextureViewDimension::e2D;
    d.baseMipLevel = mip;
    d.mipLevelCount = 1;
    d.baseArrayLayer = layer;
    d.arrayLayerCount = 1;
    view = texture.CreateView(&d);
}

Buffer GPU::buffer(wgpu::BufferUsage usage, const void* data, size_t size) {
    wgpu::BufferDescriptor d{};
    d.size = size;
    d.usage = usage;
    d.mappedAtCreation = data != nullptr;
    auto result = device.CreateBuffer(&d);
    if (data) {
        auto address = result.GetMappedRange();
        if (!address) throw std::runtime_error("Failed to map a new buffer");
        std::memcpy(address, data, size);
        result.Unmap();
    }
    return result;
}

Binding GPU::nativeBuffer(uint32_t slot, wgpu::BufferUsage usage, const void* data, size_t size) {
    Binding b{};
    b.binding = slot;
    b.buffer = buffer(usage, data, size);
    return b;
}

Buffer GPU::indices(std::span<const uint32_t> data) {
    return buffer(wgpu::BufferUsage::Index, data.data(), data.size_bytes());
}

wgpu::BindGroup GPU::group(const wgpu::BindGroupLayout& layout, std::span<const Binding> inputs) {
    wgpu::BindGroupDescriptor d{};
    d.layout = layout;
    d.entries = inputs.data();
    d.entryCount = inputs.size();
    return device.CreateBindGroup(&d);
}

wgpu::RenderPipeline GPU::pipeline(const Pipeline& p, Format format, bool hasDepth) {
    const Key key{p.vertex, p.fragment, p.depth, p.additive, p.strip, format, hasDepth};
    if (auto it = pipelines.find(key); it != pipelines.end()) return it->second;
    wgpu::RenderPipelineDescriptor d{};
    d.vertex.module = module;
    d.vertex.entryPoint = p.vertex.c_str();
    if (p.strip) d.primitive.topology = wgpu::PrimitiveTopology::TriangleStrip;
    wgpu::DepthStencilState depth{};
    if (hasDepth) {
        depth.format = depthFormat;
        depth.depthWriteEnabled = p.depth != Depth::Off && p.depth != Depth::LessReadOnly;
        depth.depthCompare = p.depth == Depth::Less || p.depth == Depth::LessReadOnly ? wgpu::CompareFunction::Less :
                             p.depth == Depth::Greater ? wgpu::CompareFunction::Greater :
                             wgpu::CompareFunction::Always;
        d.depthStencil = &depth;
    }
    wgpu::ColorTargetState color{};
    wgpu::BlendState blend{};
    wgpu::FragmentState fragment{};
    if (!p.fragment.empty()) {
        color.format = format;
        if (p.additive) {
            blend.color.srcFactor = blend.alpha.srcFactor = wgpu::BlendFactor::One;
            blend.color.dstFactor = blend.alpha.dstFactor = wgpu::BlendFactor::One;
            color.blend = &blend;
        }
        fragment.module = module;
        fragment.entryPoint = p.fragment.c_str();
        fragment.targetCount = 1;
        fragment.targets = &color;
        d.fragment = &fragment;
    }
    auto pipeline = device.CreateRenderPipeline(&d);
    pipelines.emplace(key, pipeline);
    return pipeline;
}

Pass::Pass(GPU& gpu, Target color, Target depth, bool keepDepth, float clearDepth)
    : gpu(gpu), format(color.format), hasDepth(bool(depth.view)) {
    wgpu::RenderPassDescriptor d{};
    wgpu::RenderPassColorAttachment rgb{};
    if (color.view) {
        rgb.view = color.view;
        rgb.loadOp = wgpu::LoadOp::Clear;
        rgb.storeOp = wgpu::StoreOp::Store;
        d.colorAttachments = &rgb;
        d.colorAttachmentCount = 1;
    }
    wgpu::RenderPassDepthStencilAttachment z{};
    if (hasDepth) {
        z.view = depth.view;
        z.depthClearValue = color.view ? clearDepth : 1.0f;
        z.depthLoadOp = keepDepth ? wgpu::LoadOp::Load : wgpu::LoadOp::Clear;
        z.depthStoreOp = wgpu::StoreOp::Store;
        d.depthStencilAttachment = &z;
    }
    pass = gpu.commands.BeginRenderPass(&d);
}

void Pass::drawBound(const Pipeline& spec, std::span<const Binding> inputs, const Range& range) {
    if (!range.count) return;
    auto p = gpu.pipeline(spec, format, hasDepth);
    pass.SetPipeline(p);
    if (inputs.size()) pass.SetBindGroup(0, gpu.group(p.GetBindGroupLayout(0), inputs));
    if (range.indices) {
        pass.SetIndexBuffer(range.indices, wgpu::IndexFormat::Uint32);
        pass.DrawIndexed(range.count, range.instances, range.first);
    } else {
        pass.Draw(range.count, range.instances, range.first);
    }
}

void GPU::compute(const std::string& kernel, Bindings inputs, uint32_t outputSlot,
                  std::span<float> output, uint32_t groupsX, uint32_t groupsY) {
    if (!groupsX || !groupsY || output.empty()) throw std::invalid_argument("Empty compute pass");
    wgpu::ComputePipelineDescriptor desc{};
    desc.compute.module = module;
    desc.compute.entryPoint = kernel.c_str();
    auto pipeline = device.CreateComputePipeline(&desc);
    auto bytes = output.size_bytes();
    auto result = nativeBuffer(outputSlot,wgpu::BufferUsage::Storage | wgpu::BufferUsage::CopySrc,
                             nullptr,bytes);
    std::vector<Binding> bindings(inputs);
    bindings.push_back(result);
    auto pass = commands.BeginComputePass();
    pass.SetPipeline(pipeline);
    pass.SetBindGroup(0,group(pipeline.GetBindGroupLayout(0),bindings));
    pass.DispatchWorkgroups(groupsX,groupsY);
    pass.End();
    auto copy = buffer(wgpu::BufferUsage::MapRead | wgpu::BufferUsage::CopyDst,nullptr,bytes);
    commands.CopyBufferToBuffer(result.buffer,0,copy,0,bytes);
    submit();
    map(copy,bytes,bytes,{reinterpret_cast<uint8_t*>(output.data()),bytes});
}

void GPU::submit() {
    auto batch = commands.Finish();
    device.GetQueue().Submit(1, &batch);
    commands = device.CreateCommandEncoder();
}

void GPU::map(const Buffer& source, size_t bytes, size_t stride, std::span<uint8_t> dest) {
    bool mapped = false;
    wait(source.MapAsync(wgpu::MapMode::Read, 0, bytes, mode,
        [&](wgpu::MapAsyncStatus s, wgpu::StringView msg) {
            mapped = s == wgpu::MapAsyncStatus::Success;
            if (!mapped) std::cerr << std::string_view(msg) << '\n';
        }));
    if (!mapped) throw std::runtime_error("Failed to read the GPU result");
    auto ptr = static_cast<const uint8_t*>(source.GetConstMappedRange(0, bytes));
    if (!ptr) throw std::runtime_error("GPU returned an empty buffer");
    const auto rows = bytes/stride;
    const auto rowBytes = dest.size()/rows;
    for (size_t y = 0; y < rows; ++y)
        std::memcpy(dest.data() + y*rowBytes, ptr + y*stride, rowBytes);
    source.Unmap();
}

std::span<const uint8_t> GPU::read(const Texture& texture) {
    wgpu::Extent3D size{texture.GetWidth(), texture.GetHeight(), 1};
    auto rowBytes = size.width * pixelSize(texture.GetFormat());
    auto stride = (rowBytes + 255u) & ~255u;
    size_t bytes = size_t(stride) * size.height;
    if (!staging || staging.GetSize() < bytes)
        staging = buffer(wgpu::BufferUsage::CopyDst | wgpu::BufferUsage::MapRead, nullptr, bytes);
    wgpu::TexelCopyTextureInfo from{};
    from.texture = texture;
    wgpu::TexelCopyBufferInfo to{};
    to.buffer = staging;
    to.layout.bytesPerRow = stride;
    commands.CopyTextureToBuffer(&from, &to, &size);
    submit();
    pixels.resize(size_t(rowBytes) * size.height);
    map(staging, bytes, stride, pixels);
    return pixels;
}
} // namespace windfilm
