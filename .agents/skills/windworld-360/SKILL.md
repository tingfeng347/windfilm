---
name: windworld-360
description: Render or verify WindWorld 360° video, panoramic stills or offline spherical previews only on explicit request (3D 全景视频、360° 环视影片、全景静帧、全景验片). Ordinary films, wide shots, camera orbits and interactive 3D pages use windworld.
---

# WindWorld 360°

Use the user's language. Only render when the user requests panoramic output. For verification alone, check the existing file. For questions and workflow edits, leave the renderer idle. A 3D scene produces a **monoscopic** 360° video with a fixed camera path. If the request requires separate left and right eyes, explain that this exporter has no stereo mode.

## Select the output

Work from the repository root. Run `python3 render.py list` and read the selected `films/<id>/film.cpp` for frame bounds and shot changes. Use [WindWorld](../windworld/SKILL.md) for scene authoring and [build instructions](../../../docs/repository-layout.md) for setup. FFmpeg needs `tile`, `v360` and `libx264`. Use the following examples independently, substituting the requested film and frame.

- **Still** — `python3 render.py panorama last-jump --frame 156 --width 2048` produces `out/last-jump/156-360.png`. Stop here for a still-only request.
- **Movie** — `python3 render.py panorama last-jump` writes `out/last-jump/最后一次跃迁-360.mp4` at 4096 × 2048, one sample per face. `--samples 2` increases sampling. All movie widths share the same filename, so use a still for a quick check before the final export.
- **Offline video player** — Add `--viewer` to the panorama movie command only when requested. It also writes `360-preview.html` with an embedded video up to 2048 pixels wide. The MP4 carries the original optional subtitles. Use the interactive web export for free movement.
- **Verify** — `python3 render.py verify last-jump --panorama` checks the 2:1 H.264 file, projection, frame timing and expected audio and subtitle tracks, then decodes it. Check the exit status before linking the requested files. Report actual dimensions, duration and checks. Keep generated media outside source commits.

## Inspect the sphere

Check seams, rear views and poles at representative shot changes. For the optional player, test playback, drag, zoom and reset offline. With Chrome and Playwright installed, run `node tests/check-panorama.cjs last-jump` for the chosen film.

For new scenes, compute animation from the frame and shutter time so all six faces agree. Use `r.sample(index, count)` to keep the same pinhole across faces. Bind main and reflected views with `gpu.camera(shot)` and pass the main binding to `accumulate()` for every sample. Reject intersections behind the eye and use `windfilmPanorama` for effects that would otherwise repeat at each face edge.
