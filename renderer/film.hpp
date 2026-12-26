#pragma once

#include "gpu.hpp"
#include <functional>

namespace windfilm {
struct FilmInfo {
    std::string title;
    int width, height, samples;
    bool highDepth = false;
    int frames = 720;
    int fps = 24;
    int cutBlack = 720;
    void (*check)(GPU&) = nullptr;
    // Optional internal frame boundaries for resumable encoding.
    std::vector<int> cuts;
    bool losslessAudio = false;
    // Opt-in for films that evaluate motion continuously using Renderer::frameOffset.
    int webSubframes = 1;
    // Limit the glow pyramid to levels sampled by the grade. Zero keeps the full chain.
    uint32_t bloomLevels = 0;
};

struct Job {
    int width, height, samples;
    bool master = false;
    bool deep = false;
    std::vector<int> frames;
    bool interactive = false;
    bool web = false;
    bool cubemap = false;
    int explore = -1;
    bool playback = false;
    int cubeBorder = 0; // Overscan in pixels on each edge, included in width.
};

// A sample specifies a shutter offset, a subpixel shift and an aperture point.
struct Sample {
    float dt, x, y, lensX, lensY;
};
Sample cameraSample(int index, int count);

class Renderer {
public:
    Renderer(const FilmInfo&, const Job&);
    GPU gpu;
    const FilmInfo& info;
    const Job& job;
    const int width, height;
    float frameOffset = 0;
    Texture color, depth;
    Sample sample(int index, int count) const {
        auto point = cameraSample(index, count);
        // Each face must use the same pinhole. Keep shutter and pixel jitter.
        if (job.cubemap) point.lensX = point.lensY = 0;
        return point;
    }
    void load(std::initializer_list<std::string> shaders);
    void frames(const std::function<void(int)>& draw);
    void accumulate(const Binding& shot, Bindings extra);
    bool focus = false;
    bool interactive = false;
private:
    Texture layers[2], focused, bloom, output;
    Binding lastShot;
    int samples = 0;
    void finishFrame();
};

// A film supplies these two functions. The executable owns argument parsing and I/O.
FilmInfo describe();
void render(Renderer&);
} // namespace windfilm
