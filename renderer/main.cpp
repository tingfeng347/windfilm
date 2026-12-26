#include "film.hpp"
#include <algorithm>
#include <charconv>
#include <chrono>
#include <cmath>
#include <cstdio>
#include <iomanip>
#include <iostream>
#include <numbers>
#include <stdexcept>
#include <string_view>
#ifdef _WIN32
#include <fcntl.h>
#include <io.h>
#endif

namespace windfilm {
namespace {
Job arguments(int argc, char** argv, const FilmInfo& info) {
    Job job{info.width, info.height, info.samples};
    int first = 0;
    bool range = false;
    int count = 0;
    for (int i=1; i<argc; ++i) {
        std::string_view option = argv[i];
#ifndef WINDFILM_WEB
        if (option == "--cubemap") { job.cubemap = true; continue; }
#else
        if (option == "--playback") { job.playback = true; continue; }
#endif
        if (option == "--master") { job.master = true; continue; }
        if (option == "--deep") { job.deep = true; continue; }
        if (option == "--interactive") { job.interactive = true; continue; }
        auto number = [&] {
            if (++i == argc) throw std::invalid_argument("Missing option value for " + std::string(option));
            std::string_view value = argv[i];
            int n = 0;
            auto end = value.data()+value.size();
            auto result = std::from_chars(value.data(), end, n);
            if (result.ec != std::errc{} || result.ptr != end || n < 0)
                throw std::invalid_argument("Expected a nonnegative integer for " + std::string(option));
            return n;
        };
        if (option == "--width") job.width = number();
        else if (option == "--height") job.height = number();
#ifndef WINDFILM_WEB
        else if (option == "--cube-border") job.cubeBorder = number();
#endif
        else if (option == "--samples") job.samples = number();
        else if (option == "--frame") job.frames.push_back(number());
        else if (option == "--start") { first = number(); range = true; }
        else if (option == "--count") { count = number(); range = true; }
#ifdef WINDFILM_WEB
        else if (option == "--explore") job.explore = number();
#endif
        else throw std::invalid_argument("Unknown option: " + std::string(option));
    }
    if (job.width<256 || job.width>8192 || job.height<120 || job.height>8192 ||
        job.samples<1 || job.samples>128)
        throw std::invalid_argument("Invalid render size or sample count");
    if (job.playback && job.samples != 1)
        throw std::invalid_argument("Playback profiles require a single sample");
    if (job.cubemap && job.width != job.height)
        throw std::invalid_argument("Cubemap faces must be square");
    if (job.cubeBorder && (!job.cubemap || job.cubeBorder > job.width/4))
        throw std::invalid_argument("--cube-border needs a cubemap and cannot exceed one quarter of a face");
    if (job.frames.empty()) {
        if (count<1 || count>info.frames || first>info.frames-count)
            throw std::invalid_argument("Provide --frame N or --start N --count N within the timeline");
        for (int i=0; i<count; ++i) job.frames.push_back(first+i);
    } else {
        if (range) throw std::invalid_argument("Choose a range or an explicit frame list");
        for (int frame : job.frames)
            if (frame >= info.frames) throw std::invalid_argument("Frame exceeds the timeline");
    }
    if (job.explore >= 0) {
        if (job.explore >= std::min(info.cutBlack,info.frames))
            throw std::invalid_argument("Invalid exploration frame");
        job.frames.push_back(job.explore);
    }
    return job;
}

void writePixels(std::span<const uint8_t> pixels) {
    if (pixels.empty()) return;
    if (std::fwrite(pixels.data(),1,pixels.size(),stdout) != pixels.size())
        throw std::runtime_error("Frame output failed");
}

void printInfo(const FilmInfo& f) {
    std::cout << std::boolalpha
              << "{\"title\":" << std::quoted(f.title)
              << ",\"width\":" << f.width << ",\"height\":" << f.height
              << ",\"fps\":" << f.fps << ",\"frames\":" << f.frames
#ifdef WINDFILM_WEB
              << ",\"subframes\":" << f.webSubframes
#endif
              << ",\"cutBlack\":" << f.cutBlack
              << ",\"samples\":" << f.samples << ",\"deep\":" << f.highDepth
              << ",\"check\":" << (f.check != nullptr)
              << ",\"lossless_audio\":" << f.losslessAudio << ",\"cuts\":[";
    for (size_t i=0; i<f.cuts.size(); ++i) std::cout << (i ? "," : "") << f.cuts[i];
    std::cout << "]}\n";
}
} // namespace

Sample cameraSample(int index, int count) {
    constexpr float pi = std::numbers::pi_v<float>;
    constexpr float tau = 2*pi;
    float dt=(index+.5f)/count-.5f;
    float offset=index-(count-1)*.5f;
    float x=offset*.754877666f, y=offset*.569840296f;
    x-=std::round(x);
    y-=std::round(y);
    if (count==2) { x=dt; y=-dt; }
    float angle=tau*.381966011f*index;
    float blade=std::cos(pi/9)/std::cos(std::remainder(angle,tau/9));
    float radius=count==1 ? 0 : blade*std::sqrt(std::fmod((index+.5f)*.438579f+.0881f,1.0f));
    return {dt,x,y,radius*std::cos(angle),radius*std::sin(angle)};
}

Renderer::Renderer(const FilmInfo& info, const Job& job)
    : info(info), job(job), width(job.width), height(job.height),
      color(gpu.texture(width,height)), depth(gpu.texture(width,height,depthFormat)),
      // The motion profiles never replay the accumulation pass for still samples.
      // Bind a placeholder for the unused previous sample, preserving texture IDs.
      layers{gpu.texture(width,height),job.playback ? gpu.texture(1,1) : gpu.texture(width,height)},
      bloom(gpu.texture(width/2,height/2,hdr,true,1,info.bloomLevels)),
      output(gpu.texture(width,height,job.deep ? Format::RGBA16Uint : Format::BGRA8Unorm)) {
    if (job.cubemap) {
        gpu.cubeFace = 0;
        gpu.cubeTangent = float(width)/(width-2*job.cubeBorder);
    }
}

void Renderer::load(std::initializer_list<std::string> shaders) {
    gpu.load(std::filesystem::path(FILM_FOLDER) / "shaders", shaders);
}

void Renderer::accumulate(const Binding& shot, Bindings extra) {
#ifndef WINDFILM_WEB
    // A reflection may have its own camera. Check the actual composite binding.
    if (job.cubemap && std::none_of(gpu.faceCameras.begin(), gpu.faceCameras.end(),
            [&](const Buffer& camera) { return camera.Get() == shot.buffer.Get(); }))
        throw std::runtime_error("Panorama requires gpu.camera(shot) for each accumulated sample on the current face");
#endif
    // Each new shutter sample reads the previous running average.
    std::vector<Binding> inputs{shot, image(0,color), depthMap(1,depth), image(2,layers[1-samples%2])};
    inputs.insert(inputs.end(),extra);
    gpu.pass(layers[samples%2]).drawBound({"screen","composite"},inputs);
    lastShot = shot;
    if (++samples % 6 == 0) gpu.submit();
}

void Renderer::finishFrame() {
    if (samples == 0) throw std::runtime_error("Film did not render any samples");
    auto source=layers[(samples-1)%2];
    if (focus && !job.cubemap) {
        if (!focused) focused=gpu.texture(width,height);
        gpu.pass(focused).screen("aperture",{lastShot,gpu.clamp,image(0,source)});
        source=focused;
    }
    gpu.mipmaps(bloom,source);
    gpu.pass(output).screen(job.deep ? "gradeDeep" : "grade",
                            {lastShot,gpu.clamp,image(0,source),sampled(18,bloom)});
    writePixels(gpu.read(output));
}

void Renderer::frames(const std::function<void(int)>& draw) {
    const auto start=std::chrono::steady_clock::now();
    std::vector<uint8_t> black;
    size_t done=0;
    for (int frame : job.frames) {
        interactive = job.interactive || (job.explore >= 0 && done+1 == job.frames.size());
#ifdef WINDFILM_WEB
        // Only the extra free-flight snapshot has no timeline.
        int steps=(job.explore >= 0 && done+1 == job.frames.size()) ? 1 : info.webSubframes;
        for (int step=0;step<steps;++step) {
            frameOffset=float(step)/steps;
            std::cout << "[\"frame\"," << frame << "]\n";
            samples=0;
            focus=false;
            draw(frame);
            finishFrame();
        }
#else
        for (int face = 0; face < (job.cubemap ? 6 : 1); ++face) {
            samples=0;
            focus=false;
            gpu.cubeFace = job.cubemap ? face : -1;
            gpu.faceCameras.clear();
            if (frame >= info.cutBlack) {
                if (black.empty()) black.resize(size_t(width)*height*(job.deep ? 8 : 4));
                writePixels(black);
            } else {
                draw(frame);
                finishFrame();
            }
        }
#endif
        ++done;
        if (done==1 || done%24==0 || done==job.frames.size()) {
            std::chrono::duration<double> elapsed=std::chrono::steady_clock::now()-start;
            std::fprintf(stderr,"%zu/%zu | frame %d | %d samples | %.2fs\n",
                         done,job.frames.size(),frame,samples,elapsed.count());
        }
    }
}
} // namespace windfilm

int main(int argc, char** argv) try {
    auto info=windfilm::describe();
    if (argc==2 && std::string_view(argv[1])=="--info") {
        windfilm::printInfo(info);
        return 0;
    }
    if (argc==2 && std::string_view(argv[1])=="--check" && info.check) {
        windfilm::GPU gpu;
        info.check(gpu);
        return 0;
    }
    auto job=windfilm::arguments(argc,argv,info);
#ifdef WINDFILM_WEB
    job.web = true;
#endif
#ifdef _WIN32
    if (_setmode(_fileno(stdout),_O_BINARY)==-1) throw std::runtime_error("Cannot set binary output");
#endif
    windfilm::Renderer renderer(info,job);
    windfilm::render(renderer);
    return std::fflush(stdout)==0 ? 0 : 1;
} catch (const std::exception& error) {
    std::cerr << error.what() << '\n';
    return 1;
}
