<p align="center">
  <a href="assets/windfilm.svg"><img src="assets/windfilm.gif" width="220" alt="WindWorld"></a>
</p>

<p align="center"><a href="README.md">中文</a> · English</p>

<p align="center"><strong>WindWorld · A 3D creation framework for AI agents</strong><br>
  Describe characters, environments and movement. Your agent builds models and animation in C++ and writes materials and lighting in WGSL.<br>
  Export <strong>interactive 3D pages</strong>, <strong>4K video</strong> and <strong>360° panoramas</strong> from the same scene. Digital twins and physics simulation are future directions.
</p>

<p align="center">
  <a href="https://github.com/tingfeng347/windworld/actions/workflows/check.yml"><img src="https://github.com/tingfeng347/windworld/actions/workflows/check.yml/badge.svg?branch=main" alt="Build and test"></a>
  <a href="https://github.com/tingfeng347/windworld/stargazers"><img src="https://img.shields.io/github/stars/tingfeng347/windworld?style=flat&amp;label=Stars&amp;color=007ec6" alt="GitHub Stars"></a>
  <a href="https://github.com/tingfeng347/windworld/commits/main"><img src="https://img.shields.io/github/last-commit/tingfeng347/windworld/main?style=flat&amp;color=2f9e69" alt="Last commit"></a>
  <a href="CMakeLists.txt"><img src="https://img.shields.io/badge/C%2B%2B-20-00599c?style=flat" alt="C++20"></a>
  <a href="renderer/dawn.cmake"><img src="https://img.shields.io/badge/WebGPU-Dawn-6277df?style=flat" alt="WebGPU · Dawn"></a>
  <a href=".agents/skills/windworld/SKILL.md"><img src="https://img.shields.io/badge/Agent%20Skill-windworld-8659c9?style=flat" alt="Agent Skill · $windworld"></a>
</p>

<p align="center">
  <a href="#create-with-an-agent"><strong>Create with an agent</strong></a> ·
  <a href="#character-references-and-detailed-modeling">Character modeling</a> ·
  <a href="#export-a-360-video">360° video</a> ·
  <a href="#requirements">Requirements</a>
</p>

<p align="center">
  <a href="https://tingfeng347.github.io/windworld/WindFilm.webm"><strong>▶ Watch the WindFilm reel</strong></a>
  · 16 seconds · <a href="https://github.com/tingfeng347/windworld/releases/download/assets-v1/WindFilm.webm">Download WebM (4.73 MB)</a>
</p>

<p align="center">
  <strong>Interactive 3D demos</strong> · <a href="https://tingfeng347.github.io/windworld/last-jump.html">The Last Jump (2.14 MB)</a> · <a href="https://tingfeng347.github.io/windworld/before-rain.html">Before the Rain Stops (17.23 MB)</a> · <a href="https://tingfeng347.github.io/windworld/transit.html">Transit starter (109 KB)</a><br>
  All three demos support WebGPU and WebGL 2. Download the HTML files from <a href="https://github.com/tingfeng347/windworld/releases/tag/assets-v1">GitHub Releases</a> for offline use.
</p>

<table>
  <tr>
    <td width="50%" valign="top">
      <a href="films/last-jump/"><strong>The Last Jump</strong></a><br>
      <a href="https://tingfeng347.github.io/windworld/last-jump.html"><img src="films/last-jump/cover.jpg" width="100%" alt="The Last Jump"></a><br>
      Someone is waiting beyond the wormhole.<br>
      <a href="https://tingfeng347.github.io/windworld/last-jump.html"><strong>Launch 3D demo</strong> · 2.14 MB</a>
    </td>
    <td width="50%" valign="top">
      <a href="films/before-rain/"><strong>Before the Rain Stops</strong></a><br>
      <a href="https://tingfeng347.github.io/windworld/before-rain.html"><img src="assets/before-rain.jpg" width="100%" alt="Before the Rain Stops"></a><br>
      A drop freezes. Rain rises from the streets.<br>
      <a href="https://tingfeng347.github.io/windworld/before-rain.html"><strong>Launch 3D demo</strong> · 17.23 MB</a>
    </td>
  </tr>
</table>

<p align="center">
  <strong>3D character showcase · The clerk</strong><br>
  <a href="assets/clerk-turnaround.jpg"><img src="assets/clerk-turnaround.jpg" width="100%" alt="Four full-length views of a female clerk in a pale blue-gray tunic with an asymmetric front, dark indigo trousers and black cloth shoes"></a><br>
  Blender renders of the same 3D model in color, shown from the front, at 45°, in profile and from the back.<br>
  <a href="assets/clerk-turnaround.jpg">View full size</a> · <a href="#character-references-and-detailed-modeling">Explore the character workflow</a>
</p>

## Create with an agent

WindWorld was previously called WindFilm. In existing prompts, replace the `$windfilm` skill prefix with `$windworld`.

Clone the engine, film sources and templates. Download the original mixes and three interactive demos as needed.

```sh
git clone https://github.com/tingfeng347/windworld.git
cd windworld
```

For a smaller first download, add `--depth 1` to the clone command. The web exporter and still renders need no audio. Video export and verification of the four bundled films fetch their original lossless mixes on first use. Your own `films/<id>/audio/mix.wav` always takes priority. New films can be silent.

```sh
python3 render.py assets last-jump   # cache one original mix
python3 render.py assets --demos     # three offline pages and their fallback reel
python3 render.py assets --all       # prepare all sample resources for offline use
python3 render.py assets --list      # inspect cache size and integrity
python3 render.py assets --clean     # remove only verified cache entries
```

Downloads are pinned by [version and SHA-256](resources.json). The cache lives in `build/resources/assets-v1/`. Audio needs FFmpeg. Missing or damaged downloads stop the export. Keep your own audio in the film directory.

<details>
<summary>Only need the source or a web export? Skip packaged demos, images and audio</summary>

For a fresh clone, you can use these commands instead. They keep all film scenes, shaders and agent templates.

```sh
git clone --depth 1 --filter=blob:none --sparse https://github.com/tingfeng347/windworld.git
cd windworld
git sparse-checkout set --no-cone '/*' '!/assets/' '!*.jpg' '!*.wav'
```

You can now run `python3 render.py web last-jump`. Run `git sparse-checkout disable` to restore images and source dialogue.

</details>

Open the project folder in an AI agent that can edit files and run commands. Ask the agent to check the [requirements](#requirements). If it doesn’t load project skills automatically, point it to [`.agents/skills/windworld/SKILL.md`](.agents/skills/windworld/SKILL.md).

Try the built-in [Transit template](.agents/skills/windworld/assets/film.cpp) for your first shot.

> Use `$windworld` to start an eight-second film from the Transit template. Skim over a planet’s rings as the sun emerges from behind the planet. Show me just three stills from the beginning, middle and end.

Once you’ve seen the stills, give feedback in the same conversation.

> Let the sun appear one second later. Keep the golden rim light on the rings. Add a stereo score to the video and export a 4K film and an interactive page. Let me drag to orbit and add a button to brighten the dark side. Check the picture, sound and controls.

The scene code lives in `films/<id>/` and the renders go to `out/<id>/`. To revisit the lighting or change a camera angle later, tell the agent which film and shot to edit.

| Project skill | When to use it |
| --- | --- |
| [`$windworld`](.agents/skills/windworld/SKILL.md) | Create or edit films, stills and interactive pages, make character references in color or add color to an existing model. |
| [`$windworld-character`](.agents/skills/windworld-character/SKILL.md) | Only when you explicitly request detailed modeling for a particular character. A static head model skips rigging and animation. |
| [`$windworld-360`](.agents/skills/windworld-360/SKILL.md) | Only when you explicitly request a 360° video, panoramic still or offline viewer, or ask the agent to check one. |

## Export video and an interactive page from one scene

Run this command from the repository root. On Windows, use `py -3` in place of `python3` if needed.

```sh
python3 render.py movie last-jump --web
```

WindWorld uses the same [scene and animation](films/last-jump/film.cpp) and [shaders](films/last-jump/shaders/) for both outputs in `out/last-jump/`.

| Output | Files | Rendering |
| --- | --- | --- |
| Video | `最后一次跃迁-4K.mp4` and `最后一次跃迁.mp4` | The [native renderer](renderer/main.cpp) accumulates shutter samples before [encoding](renderer/encode.py) the 4K HEVC master and 1080p H.264 copy. |
| Interactive page | `web/index.html` | The [web backend](web/export.cpp) captures draw commands and resources for all visible shots. The [browser runtime](web/runtime.js) draws the scene from your current viewpoint. |

In [The Last Jump](https://tingfeng347.github.io/windworld/last-jump.html), press **Space** to pause, select the gate shot (引力之门), then drag to see the ship from the other side. Press Space again to resume. You can keep moving the camera during playback.

- **Explore** with **F** for first person. Drag to look around, use **WASD** to move and **Q / E** to descend or rise. On a touchscreen, drag with one finger and pan or pinch with two.
- **Pilot the ship** by selecting 自由驾驶 from the camera menu. Use **W / S** for thrust and reverse, **A / D** to steer and **Space** to jump. The film supplies this [custom interaction](films/last-jump/interaction.js).
- **Quality and frame rate** default to 2K at 24 FPS. Use the controls at the top left to select Eco, 2K or 4K and choose 24 or 48 FPS independently. Eco and 4K refine the paused image at 4K once the camera stops moving. Audio and subtitles are included in the video only.

For web output alone, use `python3 render.py web last-jump`. To build the collection with a film selector at `out/web/index.html`, run `python3 render.py web`. See the [web export guide](web/README.md).

## Export a 360° video

`movie`, `still` and `web` skip panorama export by default. For a 360° film, try “Use `$windworld-360` to export The Last Jump as a 360° video with an offline viewer.” The [panorama skill](.agents/skills/windworld-360/SKILL.md) applies only to explicit requests for spherical output or verification. You can also run the commands below independently.

```sh
python3 render.py panorama last-jump --frame 156
python3 render.py panorama last-jump --samples 2 --viewer
python3 render.py verify last-jump --panorama
```

The first command renders a spherical still, `out/last-jump/156-360.png`. The second produces `out/last-jump/最后一次跃迁-360.mp4` with the original frame rate and any mix and subtitles. The optional `--viewer` also creates `360-preview.html` for offline viewing in a WebGL 2 browser, with the embedded video capped at 2048 pixels wide. The last command checks the projection, frame count, duration, audio, subtitles and codec, then decodes the film.

The [exporter](renderer/panorama.py) renders six synchronized views. FFmpeg’s `tile` and `v360` filters combine them into a monoscopic 2:1 equirectangular H.264 MP4 with spherical metadata. The offline viewer template and packager are in [web/](web/). The default is 4096 × 2048 at one sample per face per frame. Try `--width 2048` for a preview or raise `--samples` for higher quality.

In a 360° player, viewers can look around as the camera follows the film. Use the interactive page for free movement. Bind the camera with `gpu.camera(shot)`, make drawing repeatable at the same frame time, and check the scenery behind, above and below the viewer. Use the WGSL constant `windfilmPanorama` for screen-space effects. Panorama export skips the shared depth-of-field pass.

## How the engine renders a video frame

Each film starts in `film.cpp`, which defines the scene, action and camera moves. The engine handles [camera sampling and exposure accumulation](renderer/main.cpp), [GPU render passes](renderer/gpu.cpp) and [video encoding](renderer/encode.py). Through Dawn, the same code prefers Metal on macOS, D3D12 on Windows and Vulkan on Linux.

The [offline renderer for *The Last Jump*](films/last-jump/film.cpp) takes eight samples per frame by default. Each sample uses a different time within the shutter interval and a different position within the pixel. The engine combines the samples into one frame before applying [bloom and tone mapping](films/last-jump/shaders/optics.wgsl).

| Shot | Implementation |
| --- | --- |
| Planetary rings in *The Last Jump* | A [WGSL shader](films/last-jump/shaders/planets.wgsl) intersects rays with the planet and its ring plane. The rings and their shadows share a density function. |
| Street reflections in *Before the Rain Stops* | A [mirrored camera](films/before-rain/film.cpp) renders the street from below the water. A [water shader](films/before-rain/shaders/water.wgsl) distorts the reflection with rain ripples. |

## Render a frame

```sh
python3 render.py list
python3 render.py still before-rain 227 --width 1024 --samples 2
```

Open `out/before-rain/227.png`. Each short runs for 30 seconds at 24 fps, with frames numbered 0–719. Pass several frame numbers to compare shots.

## Render a film

```sh
python3 render.py movie last-jump --preview --width 448 --samples 1 --web
python3 render.py verify last-jump --preview
python3 render.py movie last-jump --resume
python3 render.py verify last-jump
```

The first command creates a full-length preview and a standalone web page. Only the preview video uses `--width 448`. The second command checks the preview. The last two export and check the final film. Find all three videos in `out/last-jump/`.

- `--resume` reuses verified segments. Omit `--samples` to keep each shot’s sampling settings.
- `--compat` rebuilds the 1080p copy from the existing master.
- `--encoder libx265` selects software HEVC encoding.

## Requirements

WebGPU export requires Python 3.9+, CMake 3.22+ and a C++20 compiler. Include [Dawn Tint](web/README.md) to add WebGL 2 support. Video rendering also needs FFmpeg with libx264 and ffprobe. The first native build uses a local [Dawn SDK](renderer/dawn.cmake) or downloads a pinned binary and verifies its checksum.

| Desktop | Compiler | Preferred graphics backend | HEVC candidates |
| --- | --- | --- | --- |
| macOS, Apple silicon or Intel | Apple Clang | Metal | VideoToolbox |
| Windows x64 | [VS 2022 17.14 or newer](docs/repository-layout.md#本地构建) with Desktop development with C++, CMake tools and the Windows 11 SDK | D3D12 | NVENC, Quick Sync, AMF |
| Linux x86-64 | GCC or Clang | Vulkan | NVENC, Quick Sync, VAAPI, AMF |

WindWorld supports 4K 10-bit video. Automatic export tests the available encoders at the film’s resolution, frame rate and bit depth. Install libx265 as a fallback if hardware encoding is unavailable.

## How an agent builds a scene

The agent uses C++20 for scenes, animation and camera moves, WGSL for materials and JavaScript for custom interactions. The engine handles asset packaging, offline rendering, real-time browser rendering, playback and camera controls.

Start with [Transit](https://tingfeng347.github.io/windworld/transit.html). Pause and click 提亮暗面 to brighten the unlit side of the planet in the same frame.

1. Copy [`film.cpp`](.agents/skills/windworld/assets/film.cpp) into `films/<id>/film.cpp` and adapt the scene, materials and camera moves. Bind the camera with `gpu.camera(shot)` to enable orbit and first-person controls.
2. Optionally add [`interaction.js`](.agents/skills/windworld/assets/interaction.js) for custom actions or [`interaction.json`](films/last-jump/interaction.json) to name shots and select their representative frames when paused.
3. Run `python3 render.py movie <id> --web`. The engine discovers the new film automatically. See the [project layout](docs/repository-layout.md) and [web guide](web/README.md).

## Character references and detailed modeling

The [`$windworld` skill](.agents/skills/windworld/SKILL.md) produces character references in color. It reuses approved colors and notes any inferred colors separately. If you only need reference images, the workflow stops there.

The [character modeling skill](.agents/skills/windworld-character/SKILL.md) runs only when you explicitly request high-detail modeling for a particular character. A realistic close-up, recoloring, rigging or animation alone uses the regular workflow. You can request detailed modeling and 360° output independently.

> Use `$windworld-character` to build a detailed, static, full-body model of the clerk from the approved reference. Keep her low bun, pale blue-gray tunic and dark indigo trousers. Render four full-length views in color with the same pose to check the knotted fastenings, hem and shoe soles.

The [character guide in Chinese](docs/character-modeling.md) includes a character sheet, color and camera records, and checks for each deliverable.
