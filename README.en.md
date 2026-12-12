<p align="center">
  <a href="assets/windfilm.svg"><img src="assets/windfilm.gif" width="220" alt="WindFilm"></a>
</p>

<p align="center"><a href="README.md">中文</a> · English</p>

<p align="center"><strong>WindFilm</strong><br>
  A lightweight 3D rendering engine for procedural animated shorts.<br>
  Build scenes, animate characters and choreograph camera moves in C++20. Render each frame with native WebGPU and WGSL, then export 4K 10-bit video.</p>

<p align="center">
  <a href="https://github.com/tingfeng347/windfilm/actions/workflows/check.yml"><img src="https://github.com/tingfeng347/windfilm/actions/workflows/check.yml/badge.svg?branch=main" alt="Build and test"></a>
  <a href="https://github.com/tingfeng347/windfilm/stargazers"><img src="https://img.shields.io/github/stars/tingfeng347/windfilm?style=flat&amp;label=Stars&amp;color=007ec6" alt="GitHub Stars"></a>
  <a href="https://github.com/tingfeng347/windfilm/commits/main"><img src="https://img.shields.io/github/last-commit/tingfeng347/windfilm/main?style=flat&amp;color=2f9e69" alt="Last commit"></a>
  <a href="CMakeLists.txt"><img src="https://img.shields.io/badge/C%2B%2B-20-00599c?style=flat" alt="C++20"></a>
  <a href="renderer/dawn.cmake"><img src="https://img.shields.io/badge/WebGPU-Dawn-6277df?style=flat" alt="WebGPU · Dawn"></a>
  <a href=".agents/skills/windfilm/SKILL.md"><img src="https://img.shields.io/badge/Agent%20Skill-windfilm-8659c9?style=flat" alt="Agent Skill · WindFilm"></a>
</p>

<p align="center">
  <a href="https://cdn.jsdelivr.net/gh/tingfeng347/windfilm@42442ae/assets/WindFilm.webm"><strong>▶ Watch the WindFilm reel</strong></a>
  · 16 seconds · <a href="https://raw.githubusercontent.com/tingfeng347/windfilm/42442ae90f3a0b2486d347892de134927449b69f/assets/WindFilm.webm">Download WebM (4.73 MB)</a>
</p>

<table>
  <tr>
    <td width="50%" valign="top">
      <a href="films/last-jump/"><strong>The Last Jump</strong></a><br>
      <a href="films/last-jump/"><img src="films/last-jump/cover.jpg" width="100%" alt="The Last Jump"></a><br>
      Someone is waiting beyond the wormhole.
    </td>
    <td width="50%" valign="top">
      <a href="films/sunrise-mechanic/"><strong>The Sunrise Mechanic</strong></a><br>
      <a href="films/sunrise-mechanic/"><img src="films/sunrise-mechanic/cover.jpg" width="100%" alt="The Sunrise Mechanic"></a><br>
      The sun goes out. A mechanic reaches for his wrench.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <a href="films/before-rain/"><strong>Before the Rain Stops</strong></a><br>
      <a href="films/before-rain/"><img src="assets/before-rain.jpg" width="100%" alt="Before the Rain Stops"></a><br>
      A drop freezes. Rain rises from the streets.
    </td>
    <td width="50%" valign="top">
      <a href="films/knock-back/"><strong>Knock Back</strong></a><br>
      <a href="films/knock-back/"><img src="assets/knock-back.jpg" width="100%" alt="Knock Back"></a><br>
      Three knocks on the ice. An astronaut holds his breath.
    </td>
  </tr>
</table>

## How the engine renders a frame

Each film starts in `film.cpp`, which defines the scene, action and camera moves. The engine handles [camera sampling and exposure accumulation](renderer/main.cpp), [GPU render passes](renderer/gpu.cpp) and [video encoding](renderer/encode.py). Through Dawn, the same code prefers Metal on macOS, D3D12 on Windows and Vulkan on Linux.

For a close-up in *Knock Back*, the camera samples 16 moments while the shutter is open. Each sample also shifts the point on the lens and the position within the pixel. The engine accumulates the samples into one frame, then applies [depth of field, bloom and tone mapping](films/knock-back/shaders/optics.wgsl). As the camera moves, the glove blurs during the knock and distant ice ridges fall out of focus.

| Shot | Implementation |
| --- | --- |
| Planetary rings in *The Last Jump* | A [WGSL shader](films/last-jump/shaders/planets.wgsl) intersects rays with the planet and its ring plane. The rings and their shadows share a density function. |
| Hand animation in *The Sunrise Mechanic* | [C++ joint animation](films/sunrise-mechanic/scene/gestures.hpp) coordinates the mechanic’s grip with the position of his tools. |
| Street reflections in *Before the Rain Stops* | A [mirrored camera](films/before-rain/film.cpp) renders the street from below the water. A [water shader](films/before-rain/shaders/water.wgsl) distorts the reflection with rain ripples. |
| Knock timing in *Knock Back* | A [compute shader](films/knock-back/shaders/contacts.wgsl) measures the distance from the fingertip to the intended contact point in every frame. |

## Render a frame

Run these commands from the repository root. On Windows, use `py -3` in place of `python3` if needed.

```sh
python3 render.py list
python3 render.py still before-rain 227 --width 1024 --samples 2
```

Open `out/before-rain/227.png`. Each short runs for 30 seconds at 24 fps, with frames numbered 0–719. Pass several frame numbers to compare shots.

## Render a film

```sh
python3 render.py movie last-jump --preview --width 448 --samples 1
python3 render.py verify last-jump --preview
python3 render.py movie last-jump --resume
python3 render.py verify last-jump
```

The first pair renders and checks a full-length preview. The second pair exports and checks the HEVC master and H.264 copy. Find all three in `out/last-jump/`.

- `--resume` reuses verified segments. Omit `--samples` to keep each shot’s sampling settings.
- `--compat` rebuilds the 1080p copy from the existing master.
- `--encoder libx265` selects software HEVC encoding.

## Requirements

Use Python 3.9+, CMake 3.22+, a C++20 compiler, FFmpeg with libx264, and ffprobe. The first build uses a local [Dawn SDK](renderer/dawn.cmake) or downloads a pinned binary and verifies its checksum.

| Desktop | Compiler | Preferred graphics backend | HEVC candidates |
| --- | --- | --- | --- |
| macOS, Apple silicon or Intel | Apple Clang | Metal | VideoToolbox |
| Windows x64 | MSVC with Desktop development with C++ | D3D12 | NVENC, Quick Sync, AMF |
| Linux x86-64 | GCC or Clang | Vulkan | NVENC, Quick Sync, VAAPI, AMF |

Automatic export tests the available encoders at the film’s resolution, frame rate and bit depth. Install libx265 as a fallback if hardware encoding is unavailable.

## Make a new film

Start with [the animated example](.agents/skills/windfilm/assets/film.cpp) in `films/<id>/film.cpp`. The build discovers it automatically. See the [project layout](docs/repository-layout.md) for the scene and shader interfaces.

To use the [WindFilm agent skill](.agents/skills/windfilm/SKILL.md), open the checkout in a compatible agent and try this prompt.

> Use $windfilm to make an eight-second orbital flyby with a stereo score. Check a preview, then export and verify the 4K master and 1080p copy.
