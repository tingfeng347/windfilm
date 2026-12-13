---
name: windfilm
description: Create, edit, render or verify a WindFilm C++/WGSL scene as video, stills or an interactive WebGPU page. Use for 生成视频、制作短片、3D 网页、交互场景、渲染或验片.
---

# WindFilm

Work from the checkout containing `render.py`, `CMakeLists.txt`, `films/` and `renderer/`. For this repository-local skill the root is three directories above this file's folder. Use the user's language. Render the requested result and check it before reporting success.

## Choose the work

- **Existing film.** Run `python3 render.py list`. Match 最后一次跃迁 to `last-jump`, 日出维修员 to `sunrise-mechanic`, 雨停之前 to `before-rain`, 回敲 to `knock-back`. Read its `films/<id>/README.md` for shot timing and `film.cpp` for the actual frame range. The four bundled films are 720 frames at 24 fps.
- **New film.** Turn the brief into a subject, camera move, lighting change and timeline. Create an unused lowercase, hyphenated `films/<id>/`. Copy [the animated starter](assets/film.cpp) there as `film.cpp` and adapt the title, duration, geometry, materials, camera and sound to the brief. CMake discovers this entry point automatically. Keep the original films intact.
- **Still or preview only.** Stop at the requested output. For a finished film, use low-cost stills and a preview to catch errors before full rendering.

## Select the local path

Run from the repository root. On Windows use `py -3` or the installed Python 3 interpreter in place of `python3`. Use Python 3.9+, CMake 3.22+, a C++20 compiler, FFmpeg with libx264, and ffprobe. First build uses a local Dawn SDK or fetches a pinned binary. See [build instructions](../../../docs/repository-layout.md) for offline or custom SDKs.

| Desktop | Build and render | Automatic HEVC candidates |
| --- | --- | --- |
| Apple silicon / Intel macOS | Apple Clang, Metal | VideoToolbox |
| Windows x64 | MSVC with Desktop development with C++, D3D12 | NVENC, Quick Sync, AMF |
| Linux x86-64 | GCC or Clang, Vulkan | NVENC, Quick Sync, VAAPI, AMF |

Leave `--encoder` on automatic unless the user requests a device or software encoding. The renderer logs the actual adapter. Automatic export tests hardware at the film's dimensions, frame rate and bit depth before falling back to libx265. A software Vulkan adapter such as llvmpipe is useful for smoke tests but can be slow for final frames. A CPU encoder does not provide a WebGPU adapter.

## Render and verify

For an existing film, substitute its ID and choose frames covering the action. A single still does not reveal motion or audio problems.

```sh
python3 render.py still last-jump 35 320 700 --width 896 --samples 2
python3 render.py movie last-jump --preview --width 448 --samples 1
python3 render.py verify last-jump --preview
python3 render.py movie last-jump --resume
python3 render.py verify last-jump
```

- Inspect the PNGs and play or sample the preview. Check time cuts, clipping, flicker and the intended end state. Run the matching verify command after each movie export. A failure may leave an earlier file on disk. Check the process exit status before using it.
- Keep the film's default sampling for the master. `--samples` overrides per-shot choices. `--width` on a movie is preview-only. Resume an interruption with the same options and `--resume`. To rebuild only the 1080p copy from an existing master use `movie <id> --compat`.
- Deliver links to the requested files in `out/<id>/`. The preview is `preview.mp4`, the HEVC master is `<title>-4K.mp4`, and the H.264 copy is `<title>.mp4`. Report actual dimensions, duration, audio and checks. Keep generated media and caches out of source commits.

## 360° video

Use `python3 render.py panorama <id> --frame <n>` to check a full 2:1 view. Render with `python3 render.py panorama <id> --samples 2` and verify with `python3 render.py verify <id> --panorama`. Deliver `out/<id>/<title>-360.mp4`. Add `--viewer` to the panorama command for an offline `360-preview.html` with a drag-to-look video player. The viewer can look around along the camera path. For free translation use the WebGPU page.

Bind the camera with `gpu.camera(shot)` for every view, including reflections. The engine repeats the same frame for six directions. Evaluate animation from frame time and check the rear hemisphere and poles. Use `windfilmPanorama` in WGSL loaded via `gpu.load` to suppress per-face vignettes or replace screen-space effects with direction-based ones.

## Interactive WebGPU output

Use `python3 render.py web` for the collection, `web <id>` for a standalone page, or add `--web` to `movie` for both outputs. Use the starter's `gpu.camera(shot)` for main and reflected views. The first four vec4s are eye, right, up and ahead. Set ahead.w to a positive orbit distance. The engine provides full animation playback, pause, orbit, pan, zoom, first-person movement and manual 2K/4K switching. Leave HTML, GPU pipelines, mesh packaging and the render loop to the engine.

Use optional `interaction.json` to name shots, for example `{"shots":[{"frame":0,"title":"街口","still":102}]}`. Include every visible scene. Use [interaction.js](assets/interaction.js) for custom actions. Read [the contract](../../../web/README.md) for optional ground limits and live updates. Verify playback, pause, both camera modes, GPU texture sizes and shot selection in a WebGPU browser. Check that releasing a drag while paused leaves the frame unchanged and preserves the orbit camera's depth of field. Verify video separately.

## Author a shot

The starter renders an eight-second orbital flyby, 192 frames numbered 0–191. To try it unchanged, run these commands with an unused `transit` folder. The score is optional and writes the WAV at the supplied path.

```sh
python3 -c "from pathlib import Path; import shutil; p=Path('films/transit'); p.mkdir(); shutil.copyfile('.agents/skills/windfilm/assets/film.cpp',p/'film.cpp')"
python3 .agents/skills/windfilm/assets/score.py films/transit/audio/mix.wav
python3 render.py still transit 0 96 191 --width 896 --samples 2
python3 render.py movie transit --preview --width 896 --samples 2
python3 render.py verify transit --preview
```

- [FilmInfo](../../../renderer/film.hpp) defines the timeline. Set `cutBlack` to the frame count for no black tail. Set cuts strictly inside the timeline in ascending order. Derive movement from the absolute frame and camera sample so stills and resumed segments agree.
- Use `r.gpu.load({}, {}, source)` for inline WGSL or `r.load(...)` for files in `shaders/`. Both add [common bindings](../../../renderer/shaders/common.wgsl) and the output stage. Define `composite` and `toneMap`, keep C++ uniform layout aligned with WGSL, and call `accumulate` once per shutter sample. Reserve stdout for raw pixels.
- For geometry and rigs see [the ship](../../../films/last-jump/scene/ship.hpp) and [the mechanic](../../../films/sunrise-mechanic/scene/gestures.hpp). Use [the rain film](../../../films/before-rain/film.cpp) for multipass rendering. Change shared renderer code only for a shared need.
- A matching-length `audio/mix.wav` and UTF-8 `zh.srt` are picked up automatically. Adapt the bundled score to the new duration or supply the requested mix. Do not run a remix over a supplied master unless the user wants it replaced.
- With a film-specific `verify.py`, inspect its JSON report. Without one, the generic check covers frame count and color tags. Also inspect streams with `ffprobe -v error -show_streams -show_format -of json "<file>"` and decode with `ffmpeg -v error -xerror -i "<file>" -f null -`. Check duration, frame cadence, audio and subtitles against the brief.
