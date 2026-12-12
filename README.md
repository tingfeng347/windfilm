<p align="center">
  <a href="assets/windfilm.svg"><img src="assets/windfilm.gif" width="220" alt="WindFilm"></a>
</p>

<p align="center">中文 · <a href="README.en.md">English</a></p>

<p align="center"><strong>WindFilm</strong><br>
  用代码拍电影。</p>

<p align="center">
  <a href="https://github.com/tingfeng347/windfilm/actions/workflows/check.yml"><img src="https://github.com/tingfeng347/windfilm/actions/workflows/check.yml/badge.svg?branch=main" alt="Build and test"></a>
  <a href="https://github.com/tingfeng347/windfilm/stargazers"><img src="https://img.shields.io/github/stars/tingfeng347/windfilm?style=flat&amp;label=Stars&amp;color=007ec6" alt="GitHub Stars"></a>
  <a href="https://github.com/tingfeng347/windfilm/commits/main"><img src="https://img.shields.io/github/last-commit/tingfeng347/windfilm/main?style=flat&amp;color=2f9e69" alt="Last commit"></a>
  <a href="CMakeLists.txt"><img src="https://img.shields.io/badge/C%2B%2B-20-00599c?style=flat" alt="C++20"></a>
  <a href="renderer/dawn.cmake"><img src="https://img.shields.io/badge/WebGPU-Dawn-6277df?style=flat" alt="WebGPU · Dawn"></a>
  <a href=".agents/skills/windfilm/SKILL.md"><img src="https://img.shields.io/badge/Agent%20Skill-windfilm-8659c9?style=flat" alt="Agent Skill · WindFilm"></a>
</p>

<table>
  <tr>
    <td width="50%" valign="top">
      <a href="films/last-jump/"><strong>最后一次跃迁</strong></a><br>
      <a href="films/last-jump/"><img src="films/last-jump/cover.jpg" width="100%" alt="最后一次跃迁"></a><br>
      穿过虫洞后，有人在等他们。
    </td>
    <td width="50%" valign="top">
      <a href="films/sunrise-mechanic/"><strong>日出维修员</strong></a><br>
      <a href="films/sunrise-mechanic/"><img src="films/sunrise-mechanic/cover.jpg" width="100%" alt="日出维修员"></a><br>
      太阳闪了两下，灭了。老人拿起扳手。
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <a href="films/before-rain/"><strong>雨停之前</strong></a><br>
      <a href="films/before-rain/"><img src="films/before-rain/cover.jpg" width="100%" alt="雨停之前"></a><br>
      水珠悬在伞沿，整座城市的雨开始向上落。
    </td>
    <td width="50%" valign="top">
      <a href="films/knock-back/"><strong>回敲</strong></a><br>
      <a href="films/knock-back/"><img src="films/knock-back/cover.jpg" width="100%" alt="回敲"></a><br>
      宇航员敲了三下冰面，屏住呼吸。
    </td>
  </tr>
</table>

## 先看一帧

在仓库根目录执行。Windows 可将 `python3` 换成 `py -3`。

```sh
python3 render.py list
python3 render.py still before-rain 227 --width 1024 --samples 2
```

打开 `out/before-rain/227.png` 查看结果。四部片每部 30 秒，24 帧/秒，帧号为 0–719。一次传入多个帧号就能对比不同镜头。

## 输出整片

```sh
python3 render.py movie last-jump --preview --width 448 --samples 1
python3 render.py verify last-jump --preview
python3 render.py movie last-jump --resume
python3 render.py verify last-jump
```

前两条命令生成并检查全片预览，后两条导出并检查 4K HEVC 母版和 1080p H.264 兼容版。三个视频都在 `out/last-jump/`。

- `--resume` 复用校验通过的片段。省略 `--samples` 可保留各镜头的采样设置。
- `--compat` 从已有母版重新生成 1080p 兼容版。
- `--encoder libx265` 指定用软件编码 HEVC。

## 运行环境

准备 Python 3.9+、CMake 3.22+、支持 C++20 的编译器、带 libx264 的 FFmpeg 和 ffprobe。首次构建会查找本机的 [Dawn SDK](renderer/dawn.cmake)，没有时自动下载指定版本并校验。

| 系统 | 编译器 | 优先使用的图形后端 | HEVC 硬件编码 |
| --- | --- | --- | --- |
| macOS，Apple 芯片或 Intel | Apple Clang | Metal | VideoToolbox |
| Windows x64 | MSVC，安装「使用 C++ 的桌面开发」 | D3D12 | NVENC、Quick Sync、AMF |
| Linux x86-64 | GCC 或 Clang | Vulkan | NVENC、Quick Sync、VAAPI、AMF |

自动导出会按影片的画幅、帧率和位深试编码。硬件编码不可用时，需使用带 libx265 的 FFmpeg。

## 拍一部新片

将[动画示例](.agents/skills/windfilm/assets/film.cpp)复制到 `films/<片名>/film.cpp`，构建时会自动发现。镜头、场景和着色器的写法见[目录说明](docs/repository-layout.md)。

在支持[项目技能](.agents/skills/windfilm/SKILL.md)的 Agent 中打开仓库，可以这样说。

> 用 $windfilm 拍一段 8 秒的行星飞越镜头，配上立体声音乐。先检查预览，再导出并验证 4K 母版和 1080p 兼容版。
