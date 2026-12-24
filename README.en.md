<p align="center">
  <a href="assets/windfilm.svg"><img src="assets/windfilm.gif" width="220" alt="WindFilm"></a>
</p>

<p align="center"><a href="README.md">中文</a> · English</p>

<p align="center"><strong>WindFilm · A 3D creation toolkit for AI agents</strong><br>
  Describe a shot. Your agent uses the project’s skills, templates and renderer to build and preview the scene.<br>
  Refine the shot in conversation, then export a <strong>4K video</strong> and an <strong>interactive 3D web page</strong> from the same scene.
</p>

<p align="center">
  <a href="https://github.com/tingfeng347/windfilm/actions/workflows/check.yml"><img src="https://github.com/tingfeng347/windfilm/actions/workflows/check.yml/badge.svg?branch=main" alt="Build and test"></a>
  <a href="https://github.com/tingfeng347/windfilm/stargazers"><img src="https://img.shields.io/github/stars/tingfeng347/windfilm?style=flat&amp;label=Stars&amp;color=007ec6" alt="GitHub Stars"></a>
  <a href="https://github.com/tingfeng347/windfilm/commits/main"><img src="https://img.shields.io/github/last-commit/tingfeng347/windfilm/main?style=flat&amp;color=2f9e69" alt="Last commit"></a>
  <a href="CMakeLists.txt"><img src="https://img.shields.io/badge/C%2B%2B-20-00599c?style=flat" alt="C++20"></a>
  <a href="renderer/dawn.cmake"><img src="https://img.shields.io/badge/WebGPU-Dawn-6277df?style=flat" alt="WebGPU · Dawn"></a>
  <a href=".agents/skills/windfilm/SKILL.md"><img src="https://img.shields.io/badge/Agent%20Skill-windfilm-8659c9?style=flat" alt="Agent Skill · WindFilm"></a>
</p>

<p align="center">
  <a href="#create-with-an-agent"><strong>Create with an agent</strong></a> ·
  <a href="#character-references-and-detailed-modeling">Character modeling</a> ·
  <a href="#export-a-360-video">360° video</a> ·
  <a href="#requirements">Requirements</a>
</p>

<p align="center">
  <a href="https://cdn.jsdelivr.net/gh/tingfeng347/windfilm@42442ae/assets/WindFilm.webm"><strong>▶ Watch the WindFilm reel</strong></a>
  · 16 seconds · <a href="https://raw.githubusercontent.com/tingfeng347/windfilm/42442ae90f3a0b2486d347892de134927449b69f/assets/WindFilm.webm">Download WebM (4.73 MB)</a>
</p>

<p align="center">
  <strong>Interactive 3D demos</strong> · <a href="https://tingfeng347.github.io/windfilm/last-jump.html">The Last Jump (2.14 MB)</a> · <a href="https://tingfeng347.github.io/windfilm/before-rain.html">Before the Rain Stops (26.5 MB)</a> · <a href="https://tingfeng347.github.io/windfilm/transit.html">Transit starter (109 KB)</a><br>
  All three demos support WebGPU and WebGL 2. Download the HTML files from <a href="assets/">assets</a> for offline use. To export the other two films locally, run the commands under their covers.
</p>

<table>
  <tr>
    <td width="50%" valign="top">
      <a href="films/last-jump/"><strong>The Last Jump</strong></a><br>
      <a href="https://tingfeng347.github.io/windfilm/last-jump.html"><img src="films/last-jump/cover.jpg" width="100%" alt="The Last Jump"></a><br>
      Someone is waiting beyond the wormhole.<br>
      <a href="https://tingfeng347.github.io/windfilm/last-jump.html"><strong>Launch 3D demo</strong> · 2.14 MB</a>
    </td>
    <td width="50%" valign="top">
      <a href="films/sunrise-mechanic/"><strong>The Sunrise Mechanic</strong></a><br>
      <a href="films/sunrise-mechanic/"><img src="films/sunrise-mechanic/cover.jpg" width="100%" alt="The Sunrise Mechanic"></a><br>
      The sun goes out. A mechanic reaches for his wrench.<br>
      <code>python3 render.py web sunrise-mechanic</code>
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <a href="films/before-rain/"><strong>Before the Rain Stops</strong></a><br>
      <a href="https://tingfeng347.github.io/windfilm/before-rain.html"><img src="assets/before-rain.jpg" width="100%" alt="Before the Rain Stops"></a><br>
      A drop freezes. Rain rises from the streets.<br>
      <a href="https://tingfeng347.github.io/windfilm/before-rain.html"><strong>Launch 3D demo</strong> · 26.5 MB</a>
    </td>
    <td width="50%" valign="top">
      <a href="films/knock-back/"><strong>Knock Back</strong></a><br>
      <a href="films/knock-back/"><img src="assets/knock-back.jpg" width="100%" alt="Knock Back"></a><br>
      Three knocks on the ice. An astronaut holds his breath.<br>
      <code>python3 render.py web knock-back</code>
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

For a smaller download, use a shallow clone to skip large demo files in older revisions.

```sh
git clone --depth 1 https://github.com/tingfeng347/windfilm.git
cd windfilm
```

<details>
<summary>Only need the source or a web export? Skip packaged demos, images and audio</summary>

For a fresh clone, you can use these commands instead. They keep all film scenes, shaders and agent templates.

```sh
git clone --depth 1 --filter=blob:none --sparse https://github.com/tingfeng347/windfilm.git
cd windfilm
git sparse-checkout set --no-cone '/*' '!/assets/' '!*.jpg' '!*.wav'
```

You can now run `python3 render.py web last-jump`. Before using the packaged demos or rendering a video with its original soundtrack, run `git sparse-checkout disable` while online to fetch the remaining files for this revision.

</details>

Open the project folder in an AI agent that can edit files and run commands. Ask the agent to check the [requirements](#requirements). If it doesn’t load project skills automatically, point it to [`.agents/skills/windfilm/SKILL.md`](.agents/skills/windfilm/SKILL.md).

Try the built-in [Transit template](.agents/skills/windfilm/assets/film.cpp) for your first shot.

> Use `$windfilm` to start an eight-second film from the Transit template. Skim over a planet’s rings as the sun emerges from behind the planet. Show me just three stills from the beginning, middle and end.

Once you’ve seen the stills, give feedback in the same conversation.

> Let the sun appear one second later. Keep the golden rim light on the rings. Add a stereo score to the video and export a 4K film and an interactive page. Let me drag to orbit and add a button to brighten the dark side. Check the picture, sound and controls.

The scene code lives in `films/<id>/` and the renders go to `out/<id>/`. To revisit the lighting or change a camera angle later, tell the agent which film and shot to edit.

| Project skill | When to use it |
| --- | --- |
| [`$windfilm`](.agents/skills/windfilm/SKILL.md) | Create or edit films, stills and interactive pages, make character references in color or add color to an existing model. |
| [`$windfilm-character`](.agents/skills/windfilm-character/SKILL.md) | Only when you explicitly request detailed modeling for a particular character. A static head model skips rigging and animation. |
| [`$windfilm-360`](.agents/skills/windfilm-360/SKILL.md) | Only when you explicitly request a 360° video, panoramic still or offline viewer, or ask the agent to check one. |

## Export video and an interactive page from one scene

Run this command from the repository root. On Windows, use `py -3` in place of `python3` if needed.

```sh
python3 render.py movie last-jump --web
```

WindFilm uses the same [scene and animation](films/last-jump/film.cpp) and [shaders](films/last-jump/shaders/) for both outputs in `out/last-jump/`.

| Output | Files | Rendering |
| --- | --- | --- |
| Video | `最后一次跃迁-4K.mp4` and `最后一次跃迁.mp4` | The [native renderer](renderer/main.cpp) accumulates shutter samples before [encoding](renderer/encode.py) the 4K HEVC master and 1080p H.264 copy. |
| Interactive page | `web/index.html` | The [web backend](web/export.cpp) captures draw commands and resources for all visible shots. The [browser runtime](web/runtime.js) draws the scene from your current viewpoint. |

In [The Last Jump](https://tingfeng347.github.io/windfilm/last-jump.html), press **Space** to pause, select the gate shot (引力之门), then drag to see the ship from the other side. Press Space again to resume. You can keep moving the camera during playback.

- **Explore** with **F** for first person. Drag to look around, use **WASD** to move and **Q / E** to descend or rise. On a touchscreen, drag with one finger and pan or pinch with two.
- **Pilot the ship** by selecting 自由驾驶 from the camera menu. Use **W / S** for thrust and reverse, **A / D** to steer and **Space** to jump. The film supplies this [custom interaction](films/last-jump/interaction.js).
- **Quality and frame rate** default to 2K at 24 FPS. Use the controls at the top left to select Eco, 2K or 4K and choose 24 or 48 FPS independently. Eco and 4K refine the paused image at 4K once the camera stops moving. Audio and subtitles are included in the video only.

For web output alone, use `python3 render.py web last-jump`. To build the collection with a film selector at `out/web/index.html`, run `python3 render.py web`. See the [web export guide](web/README.md).

## Export a 360° video

`movie`, `still` and `web` skip panorama export by default. For a 360° film, try “Use `$windfilm-360` to export The Last Jump as a 360° video with an offline viewer.” The [panorama skill](.agents/skills/windfilm-360/SKILL.md) applies only to explicit requests for spherical output or verification. You can also run the commands below independently.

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

For a close-up in *Knock Back*, the camera samples 16 moments while the shutter is open. Each sample also shifts the point on the lens and the position within the pixel. The engine accumulates the samples into one frame, then applies [depth of field, bloom and tone mapping](films/knock-back/shaders/optics.wgsl). As the camera moves, the glove blurs during the knock and distant ice ridges fall out of focus.

| Shot | Implementation |
| --- | --- |
| Planetary rings in *The Last Jump* | A [WGSL shader](films/last-jump/shaders/planets.wgsl) intersects rays with the planet and its ring plane. The rings and their shadows share a density function. |
| Hand animation in *The Sunrise Mechanic* | [C++ joint animation](films/sunrise-mechanic/scene/gestures.hpp) coordinates the mechanic’s grip with the position of his tools. |
| Street reflections in *Before the Rain Stops* | A [mirrored camera](films/before-rain/film.cpp) renders the street from below the water. A [water shader](films/before-rain/shaders/water.wgsl) distorts the reflection with rain ripples. |
| Knock timing in *Knock Back* | A [compute shader](films/knock-back/shaders/contacts.wgsl) measures the distance from the fingertip to the intended contact point in every frame. |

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

WindFilm supports 4K 10-bit video. Automatic export tests the available encoders at the film’s resolution, frame rate and bit depth. Install libx265 as a fallback if hardware encoding is unavailable.

## How an agent builds a scene

The agent uses C++20 for scenes, animation and camera moves, WGSL for materials and JavaScript for custom interactions. The engine handles asset packaging, offline rendering, real-time browser rendering, playback and camera controls.

Start with [Transit](https://tingfeng347.github.io/windfilm/transit.html). Pause and click 提亮暗面 to brighten the unlit side of the planet in the same frame.

1. Copy [`film.cpp`](.agents/skills/windfilm/assets/film.cpp) into `films/<id>/film.cpp` and adapt the scene, materials and camera moves. Bind the camera with `gpu.camera(shot)` to enable orbit and first-person controls.
2. Optionally add [`interaction.js`](.agents/skills/windfilm/assets/interaction.js) for custom actions or [`interaction.json`](films/last-jump/interaction.json) to name shots and select their representative frames when paused.
3. Run `python3 render.py movie <id> --web`. The engine discovers the new film automatically. See the [project layout](docs/repository-layout.md) and [web guide](web/README.md).

## Character references and detailed modeling

The [WindFilm skill](.agents/skills/windfilm/SKILL.md) produces character references in color. It reuses approved colors and notes any inferred colors separately. If you only need reference images, the workflow stops there.

The [character modeling skill](.agents/skills/windfilm-character/SKILL.md) runs only when you explicitly request high-detail modeling for a particular character. A realistic close-up, recoloring, rigging or animation alone uses the regular workflow. You can request detailed modeling and 360° output independently.

> Use `$windfilm-character` to build a detailed, static, full-body model of the clerk from the approved reference. Keep her low bun, pale blue-gray tunic and dark indigo trousers. Render four full-length views in color with the same pose to check the knotted fastenings, hem and shoe soles.

The [character guide in Chinese](docs/character-modeling.md) includes a character sheet, color and camera records, and checks for each deliverable.
