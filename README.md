<p align="center">
  <a href="assets/windfilm.svg"><img src="assets/windfilm.gif" width="220" alt="WindFilm"></a>
</p>

<p align="center">中文 · <a href="README.en.md">English</a></p>

<p align="center"><strong>WindFilm · 面向 AI Agent 的 3D 创作工具集</strong><br>
  你描述想拍的画面，Agent 用仓库里的技能和模板搭建场景、编排镜头，再调用渲染器试拍。<br>
  看过预览后，用自然语言告诉 Agent 怎么改，再从同一份场景导出 <strong>4K 视频</strong>和<strong>可交互的 3D 网页</strong>。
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
  <a href="#用-agent-创作"><strong>用 Agent 创作</strong></a> ·
  <a href="#人物定妆与精细建模">人物定妆与建模</a> ·
  <a href="#导出-360-全景视频">360° 全景</a> ·
  <a href="#运行环境">运行环境</a>
</p>

<p align="center">
  <a href="https://cdn.jsdelivr.net/gh/tingfeng347/windfilm@42442ae/assets/WindFilm.webm"><strong>▶ 播放 WindFilm 混剪</strong></a>
  · 16 秒 · <a href="https://raw.githubusercontent.com/tingfeng347/windfilm/42442ae90f3a0b2486d347892de134927449b69f/assets/WindFilm.webm">下载 WebM (4.73 MB)</a>
</p>

<p align="center">
  <strong>在线体验 3D</strong> · <a href="https://tingfeng347.github.io/windfilm/last-jump.html">最后一次跃迁（2.14 MB）</a> · <a href="https://tingfeng347.github.io/windfilm/before-rain.html">雨停之前（26.5 MB）</a> · <a href="https://tingfeng347.github.io/windfilm/transit.html">Transit 入门示例（109 KB）</a><br>
  三个演示支持 WebGPU 和 WebGL 2，可从 <a href="assets/">assets</a> 下载 HTML 离线体验。其他两部影片可按封面下方的命令在本地导出。
</p>

<table>
  <tr>
    <td width="50%" valign="top">
      <a href="films/last-jump/"><strong>最后一次跃迁</strong></a><br>
      <a href="https://tingfeng347.github.io/windfilm/last-jump.html"><img src="films/last-jump/cover.jpg" width="100%" alt="最后一次跃迁"></a><br>
      穿过虫洞后，有人在等他们。<br>
      <a href="https://tingfeng347.github.io/windfilm/last-jump.html"><strong>在线体验 3D</strong> · 2.14 MB</a>
    </td>
    <td width="50%" valign="top">
      <a href="films/sunrise-mechanic/"><strong>日出维修员</strong></a><br>
      <a href="films/sunrise-mechanic/"><img src="films/sunrise-mechanic/cover.jpg" width="100%" alt="日出维修员"></a><br>
      太阳闪了两下，灭了。老人拿起扳手。<br>
      <code>python3 render.py web sunrise-mechanic</code>
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <a href="films/before-rain/"><strong>雨停之前</strong></a><br>
      <a href="https://tingfeng347.github.io/windfilm/before-rain.html"><img src="assets/before-rain.jpg" width="100%" alt="雨停之前"></a><br>
      水珠悬在伞沿，整座城市的雨开始向上落。<br>
      <a href="https://tingfeng347.github.io/windfilm/before-rain.html"><strong>在线体验 3D</strong> · 26.5 MB</a>
    </td>
    <td width="50%" valign="top">
      <a href="films/knock-back/"><strong>回敲</strong></a><br>
      <a href="films/knock-back/"><img src="assets/knock-back.jpg" width="100%" alt="回敲"></a><br>
      宇航员敲了三下冰面，屏住呼吸。<br>
      <code>python3 render.py web knock-back</code>
    </td>
  </tr>
</table>

<p align="center">
  <strong>3D 人物建模演示 · 女职员</strong><br>
  <a href="assets/clerk-turnaround.jpg"><img src="assets/clerk-turnaround.jpg" width="100%" alt="女职员彩色 3D 模型全身四视图，身穿浅灰蓝斜襟上衣、深靛长裤和黑布鞋"></a><br>
  同一个彩色模型在 Blender 中渲染，从左到右为正面、45° 斜侧面、正侧面和背面。<br>
  <a href="assets/clerk-turnaround.jpg">查看大图</a> · <a href="#人物定妆与精细建模">了解人物建模流程</a>
</p>

## 用 Agent 创作

只想试用或创作时，用浅克隆跳过历史版本中的大型演示文件。

```sh
git clone --depth 1 https://github.com/tingfeng347/windfilm.git
cd windfilm
```

<details>
<summary>只看源码或导出交互网页？可以跳过演示成品、图片和音频</summary>

新克隆时也可以改用下面的命令。它会保留全部影片的场景和着色器，以及 Agent 模板。

```sh
git clone --depth 1 --filter=blob:none --sparse https://github.com/tingfeng347/windfilm.git
cd windfilm
git sparse-checkout set --no-cone '/*' '!/assets/' '!*.jpg' '!*.wav'
```

此时可以运行 `python3 render.py web last-jump`。需要演示文件或导出带原声的视频时，先联网运行 `git sparse-checkout disable`，补齐当前版本的资源。

</details>

用能读写文件、运行命令的 AI Agent 打开项目根目录。请 Agent 检查[运行环境](#运行环境)。如果它没有自动加载项目技能，可以直接让它读取 [`.agents/skills/windfilm/SKILL.md`](.agents/skills/windfilm/SKILL.md)。

第一次可以用内置的 [Transit 模板](.agents/skills/windfilm/assets/film.cpp)试拍。

> 用 `$windfilm` 从 Transit 模板新建一部 8 秒短片。相机掠过行星环，太阳从行星背后露出来。先给我开头、中间和结尾的三张静帧。

看过静帧后，直接在同一段对话里提修改意见。

> 让太阳晚一秒露出来，保留星环的金色轮廓。给视频配上立体声音乐，导出 4K 成片和可拖动视角的网页。网页里加一个「提亮暗面」按钮。检查画面、声音和网页交互。

场景代码保存在 `films/<片名>/`，渲染结果在 `out/<片名>/`。下次想改光线或换机位，告诉 Agent 片名和要改的镜头，它就能接着修改同一份场景。

| 项目技能 | 什么时候用 |
| --- | --- |
| [`$windfilm`](.agents/skills/windfilm/SKILL.md) | 创作或修改短片、静帧和交互网页，制作彩色定妆稿，给已有模型上色。 |
| [`$windfilm-character`](.agents/skills/windfilm-character/SKILL.md) | 明确要求为某个角色做精细建模时启用。只要静态头模时，跳过绑定和动作。 |
| [`$windfilm-360`](.agents/skills/windfilm-360/SKILL.md) | 明确要求制作或检查 360° 全景视频、全景静帧或离线环视预览时启用。 |

## 用同一份场景生成视频和网页

在仓库根目录执行下面的命令，Windows 可将 `python3` 换成 `py -3`。

```sh
python3 render.py movie last-jump --web
```

引擎读取同一份[场景和动画](films/last-jump/film.cpp)与[着色器](films/last-jump/shaders/)，在 `out/last-jump/` 中生成两种输出。

| 输出 | 文件 | 渲染方式 |
| --- | --- | --- |
| 视频 | `最后一次跃迁-4K.mp4`、`最后一次跃迁.mp4` | [原生渲染器](renderer/main.cpp)累积多个快门样本，再[编码](renderer/encode.py)为 4K HEVC 和 1080p H.264。 |
| 交互网页 | `web/index.html` | [网页后端](web/export.cpp)记录绘制指令和资源，[网页运行时](web/runtime.js)按当前视角实时绘制。单个 HTML 包含整部片的可见镜头。 |

在[《最后一次跃迁》演示](https://tingfeng347.github.io/windfilm/last-jump.html)里，按 **空格** 暂停，选择「引力之门」，拖动鼠标绕到飞船另一侧。再按空格继续播放，仍然可以移动视角。

- **自由探索**　按 **F** 切换第一人称，拖动转头，**WASD** 移动，**Q / E** 升降。触屏支持单指环视、双指平移和缩放。
- **自由驾驶**　在视角菜单选择「自由驾驶」，用 **W / S** 推进或倒车，**A / D** 转向，按空格启动跃迁。这是该片的[自定义交互](films/last-jump/interaction.js)。
- **画质与帧率**　默认以 2K、24 FPS 播放。左上角可独立切换节能、2K、4K 和 24、48 FPS。节能档与 4K 档暂停并停止拖动后，画面以 4K 精绘。音轨和字幕保留在视频中。

只需网页时，`python3 render.py web last-jump` 导出单片，`python3 render.py web` 生成可切换全部影片的 `out/web/index.html`。详见[网页导出与交互接口](web/README.md)。

## 导出 360° 全景视频

`movie`、`still` 和 `web` 默认都不会生成全景视频。需要时可以直接说「用 `$windfilm-360` 把《最后一次跃迁》导出为 360° 全景视频，附离线环视预览」。[全景 Skill](.agents/skills/windfilm-360/SKILL.md) 只在明确要求全景输出或验片时使用。也可以按需运行下面的命令。

```sh
python3 render.py panorama last-jump --frame 156
python3 render.py panorama last-jump --samples 2 --viewer
python3 render.py verify last-jump --panorama
```

第一条命令生成全景静帧 `out/last-jump/156-360.png`。第二条命令从同一份场景渲染 `out/last-jump/最后一次跃迁-360.mp4`，保留原片帧率及已有的混音和字幕。可选的 `--viewer` 还会生成 `360-preview.html`，在浏览器中打开后就能拖动环视。预览视频最大宽度为 2048 像素。第三条检查球面投影、帧数、时长、音轨、字幕和编码，并解码整片。

[全景导出器](renderer/panorama.py)在同一时刻拍摄六个方向，用 FFmpeg 的 `tile` 和 `v360` 滤镜拼成 2∶1 单目等距柱状投影，写入 H.264 MP4 和球面元数据。离线播放器模板和打包器位于 [web/](web/)。默认 4096 × 2048，每面每帧采样一次。用 `--width 2048` 快速试拍，或用 `--samples` 提高采样数。

支持 360° 的播放器允许观众转头，机位沿原片动画移动。需要自主行走时请选择交互网页。新片用 `gpu.camera(shot)` 绑定相机，逐帧绘制必须可以在同一时间重复执行。请检查身后、头顶和脚下的布景，屏幕空间特效可用 WGSL 常量 `windfilmPanorama` 单独处理。全景模式会跳过通用的后期景深。

## 引擎如何渲染一帧视频

每部短片都从 `film.cpp` 开始。影片定义场景、动作和镜头，引擎负责[相机采样与曝光累积](renderer/main.cpp)、[GPU 渲染管线](renderer/gpu.cpp)和[视频编码](renderer/encode.py)。同一套代码通过 Dawn 在 macOS、Windows 和 Linux 上分别优先使用 Metal、D3D12 和 Vulkan。

在《回敲》的近景中，摄影机在快门开启期间选取 16 个时刻，每次都改变光圈上的采样点和像素内的采样位置。引擎将这些样本累积成一帧，再处理[景深、辉光和色调映射](films/knock-back/shaders/optics.wgsl)。手套敲下时的运动模糊和远处冰脊的虚焦都随镜头变化。

| 镜头 | 实现方式 |
| --- | --- |
| 《最后一次跃迁》的行星环 | [WGSL 着色器](films/last-jump/shaders/planets.wgsl)计算视线与球面、环面的交点。环带和投在行星上的阴影共用同一套密度参数。 |
| 《日出维修员》的手部动作 | [C++ 关节动画](films/sunrise-mechanic/scene/gestures.hpp)控制手指姿态，让抓握动作与工具位置配合。 |
| 《雨停之前》的街道倒影 | [镜像摄影机](films/before-rain/film.cpp)从水面下方绘制街景，[水面着色器](films/before-rain/shaders/water.wgsl)再用雨滴激起的波纹扰动倒影。 |
| 《回敲》的敲击动作 | [计算着色器](films/knock-back/shaders/contacts.wgsl)逐帧测量指尖与目标接触点的距离，检查敲击时机。 |

## 先看一帧

```sh
python3 render.py list
python3 render.py still before-rain 227 --width 1024 --samples 2
```

打开 `out/before-rain/227.png` 查看结果。四部片每部 30 秒，24 帧/秒，帧号为 0–719。一次传入多个帧号就能对比不同镜头。

## 输出整片

```sh
python3 render.py movie last-jump --preview --width 448 --samples 1 --web
python3 render.py verify last-jump --preview
python3 render.py movie last-jump --resume
python3 render.py verify last-jump
```

第一条命令同时生成全片预览和交互网页，`--width 448` 只影响预览视频。第二条检查预览视频，后两条导出并检查正式成片。三个视频都在 `out/last-jump/`。

- `--resume` 复用校验通过的片段。省略 `--samples` 可保留各镜头的采样设置。
- `--compat` 从已有母版重新生成 1080p 兼容版。
- `--encoder libx265` 指定用软件编码 HEVC。

## 运行环境

导出 WebGPU 网页需要 Python 3.9+、CMake 3.22+ 和支持 C++20 的编译器。要同时支持 WebGL 2，还需 [Dawn Tint](web/README.md)。渲染视频还需要带 libx264 的 FFmpeg 和 ffprobe。首次原生构建会查找本机的 [Dawn SDK](renderer/dawn.cmake)，没有时自动下载指定版本并校验。

| 系统 | 编译器 | 优先使用的图形后端 | HEVC 硬件编码 |
| --- | --- | --- | --- |
| macOS，Apple 芯片或 Intel | Apple Clang | Metal | VideoToolbox |
| Windows x64 | [VS 2022 17.14 或更新版](docs/repository-layout.md#本地构建)，安装「使用 C++ 的桌面开发」、CMake 工具和 Windows 11 SDK | D3D12 | NVENC、Quick Sync、AMF |
| Linux x86-64 | GCC 或 Clang | Vulkan | NVENC、Quick Sync、VAAPI、AMF |

引擎支持 4K 10 位视频输出，自动导出会按影片的画幅、帧率和位深试编码。硬件编码不可用时，需使用带 libx265 的 FFmpeg。

## Agent 如何编写新场景

Agent 用 C++20 定义场景、动画和镜头，用 WGSL 编写材质，用 JavaScript 添加作品特有的交互。引擎负责资源打包、离线渲染、浏览器实时绘制、播放控制和交互相机。

可以从 [Transit 演示](https://tingfeng347.github.io/windfilm/transit.html)开始。暂停后点「提亮暗面」，观察同一帧里的行星背光面。

1. 把 [`film.cpp`](.agents/skills/windfilm/assets/film.cpp) 复制到 `films/<片名>/film.cpp`，修改场景、材质和镜头。用 `gpu.camera(shot)` 绑定相机，即可获得环绕和第一人称控制。
2. 需要专属动作时，添加 [`interaction.js`](.agents/skills/windfilm/assets/interaction.js)。需要自定义镜头名称和暂停选镜头的落点时，添加 [`interaction.json`](films/last-jump/interaction.json)。两个文件均可省略。
3. 运行 `python3 render.py movie <片名> --web`。引擎会自动发现新片，具体接口见[目录说明](docs/repository-layout.md)和[网页指南](web/README.md)。

## 人物定妆与精细建模

用[主技能](.agents/skills/windfilm/SKILL.md)制作定妆稿时，直接生成彩色图，沿用已定稿的配色，在图外标出待确认的颜色。只要定妆照时，交图后就停。

[精细人物建模技能](.agents/skills/windfilm-character/SKILL.md)只用于明确要求精细建模的指定角色。写实近景、单独上色、绑定或动作沿用常规流程。精细建模和全景导出可以分别指定。

> 用 `$windfilm-character` 按定妆稿给女职员做高精度静态全身模型。保留低发髻、浅灰蓝斜襟上衣和深靛长裤。用同一站姿渲染彩色全身四视图，检查盘扣、衣摆和鞋底。

[人物制作手册](docs/character-modeling.md)提供角色卡、配色表、复拍记录和各类交付物的验收方法。
