# WindWorld 创作指南

[← WindWorld](../README.md) · [English](guide.en.md)

[环境](#运行环境) · [资源](#克隆与资源下载) · [静帧](#先看一帧) · [网页](#用同一份场景生成视频和网页) · [整片](#输出整片) · [全景](#导出-360-全景视频) · [场景](#agent-如何编写新场景) · [人物](#人物定妆与精细建模) · [渲染](#引擎如何渲染一帧视频)

## 运行环境

导出 WebGPU 网页需要 Python 3.9+、CMake 3.22+ 和支持 C++20 的编译器。内置影片和模板自带 [WebGL 2 着色器](../web/README.md)，修改着色器后可用支持 GLSL 的 Tint 重新生成。渲染视频还需要带 libx264 的 FFmpeg 和 ffprobe。首次原生构建会查找本机的 [Dawn SDK](../renderer/dawn.cmake)，没有时自动下载指定版本并校验。

| 系统 | 编译器 | 优先使用的图形后端 | HEVC 硬件编码 |
| --- | --- | --- | --- |
| macOS，Apple 芯片或 Intel | Apple Clang | Metal | VideoToolbox |
| Windows x64 | [VS 2022 17.14 或更新版](./repository-layout.md#本地构建)，安装「使用 C++ 的桌面开发」、CMake 工具和 Windows 11 SDK | D3D12 | NVENC、Quick Sync、AMF |
| Linux x86-64 | GCC 或 Clang | Vulkan | NVENC、Quick Sync、VAAPI、AMF |

引擎支持 4K 10 位视频输出，自动导出会按影片的画幅、帧率和位深试编码。硬件编码不可用时，需使用带 libx265 的 FFmpeg。

## 克隆与资源下载

克隆仓库即可获得引擎、影片源码和创作模板。原始混音和三个交互演示可以按需下载。

```sh
git clone https://github.com/tingfeng347/windworld.git
cd windworld
```

只需要最新版时，可在克隆命令里加 `--depth 1`。导出网页、静帧无需下载音频。四部示例影片首次导出视频或验片时会自动获取原始无损混音。自己的 `films/<片名>/audio/mix.wav` 优先使用。新建影片可以不带声音。

```sh
python3 render.py assets last-jump   # 只缓存一部影片的混音
python3 render.py assets --demos     # 三份离线网页及备用混剪
python3 render.py assets --all       # 离线使用前备齐示例资源
python3 render.py assets --list      # 查看缓存大小和完整性
python3 render.py assets --clean     # 只清理校验通过的本版缓存
```

缓存目录为 `build/resources/assets-v1/`。程序按[版本和 SHA-256](../resources.json)核对文件，用 FFmpeg 还原母带。下载或校验失败时中止导出，避免原声丢失。自己的音频请保存在影片目录。

<details>
<summary>只看源码或导出交互网页？可以跳过演示成品、图片和音频</summary>

新克隆时也可以改用下面的命令。它会保留全部影片的场景和着色器，以及 Agent 模板。

```sh
git clone --depth 1 --filter=blob:none --sparse https://github.com/tingfeng347/windworld.git
cd windworld
git sparse-checkout set --no-cone '/*' '!/assets/' '!*.jpg' '!*.wav'
```

可直接运行 `python3 render.py web last-jump`。需要图片、对白原件时运行 `git sparse-checkout disable`。

</details>

## 先看一帧

```sh
python3 render.py list
python3 render.py still before-rain 227 --width 1024 --samples 2
```

打开 `out/before-rain/227.png` 查看结果。四部片每部 30 秒，24 帧/秒，帧号为 0–719。一次传入多个帧号就能对比不同镜头。

## 用同一份场景生成视频和网页

在仓库根目录执行下面的命令，Windows 可将 `python3` 换成 `py -3`。

```sh
python3 render.py movie last-jump --web
```

引擎读取同一份[场景和动画](../films/last-jump/film.cpp)与[着色器](../films/last-jump/shaders/)，在 `out/last-jump/` 中生成两种输出。

| 输出 | 文件 | 渲染方式 |
| --- | --- | --- |
| 视频 | `最后一次跃迁-4K.mp4`、`最后一次跃迁.mp4` | [原生渲染器](../renderer/main.cpp)累积多个快门样本，再[编码](../renderer/encode.py)为 4K HEVC 和 1080p H.264。 |
| 交互网页 | `web/index.html` | [网页后端](../web/export.cpp)记录绘制指令和资源，[网页运行时](../web/runtime.js)按当前视角实时绘制。单个 HTML 包含整部片的可见镜头。 |

在[《最后一次跃迁》演示](https://tingfeng347.github.io/windworld/last-jump.html)里，按 **空格** 暂停，选择「引力之门」，拖动鼠标绕到飞船另一侧。再按空格继续播放，仍然可以移动视角。

- **自由探索**　按 **F** 切换第一人称，拖动转头，**WASD** 移动，**Q / E** 升降。触屏支持单指环视、双指平移和缩放。
- **自由驾驶**　在视角菜单选择「自由驾驶」，用 **W / S** 推进或倒车，**A / D** 转向，按空格启动跃迁。这是该片的[自定义交互](../films/last-jump/interaction.js)。
- **画质与帧率**　默认以 2K、48 FPS 播放。左上角可独立切换节能、2K、4K 和「48 FPS / 不限」。节能档与 4K 档暂停并停止拖动后，画面以 4K 精绘。音轨和字幕保留在视频中。

只需网页时，`python3 render.py web last-jump` 导出单片，`python3 render.py web` 生成可切换全部影片的 `out/web/index.html`。详见[网页导出与交互接口](../web/README.md)。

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

## 导出 360° 全景视频

`movie`、`still` 和 `web` 默认都不会生成全景视频。需要时可以直接说「用 `$windworld-360` 把《最后一次跃迁》导出为 360° 全景视频，附离线环视预览」。[全景 Skill](../.agents/skills/windworld-360/SKILL.md) 只在明确要求全景输出或验片时使用。也可以按需运行下面的命令。

```sh
python3 render.py panorama last-jump --frame 156
python3 render.py panorama last-jump --samples 2 --viewer
python3 render.py verify last-jump --panorama
```

第一条命令生成全景静帧 `out/last-jump/156-360.png`。第二条命令从同一份场景渲染 `out/last-jump/最后一次跃迁-360.mp4`，保留原片帧率及已有的混音和字幕。可选的 `--viewer` 还会生成 `360-preview.html`，在浏览器中打开后就能拖动环视。预览视频最大宽度为 2048 像素。第三条检查球面投影、帧数、时长、音轨、字幕和编码，并解码整片。

[全景导出器](../renderer/panorama.py)在同一时刻拍摄六个方向，用 FFmpeg 的 `tile` 和 `v360` 滤镜拼成 2∶1 单目等距柱状投影，写入 H.264 MP4 和球面元数据。离线播放器模板和打包器位于 [web/](../web/)。默认 4096 × 2048，每面每帧采样一次。用 `--width 2048` 快速试拍，或用 `--samples` 提高采样数。

支持 360° 的播放器允许观众转头，机位沿原片动画移动。需要自主行走时请选择交互网页。新片用 `gpu.camera(shot)` 绑定相机，逐帧绘制必须可以在同一时间重复执行。请检查身后、头顶和脚下的布景，屏幕空间特效可用 WGSL 常量 `windfilmPanorama` 单独处理。全景模式会跳过通用的后期景深。

## Agent 如何编写新场景

Agent 用 C++20 定义场景、动画和镜头，用 WGSL 编写材质，用 JavaScript 添加作品特有的交互。引擎负责资源打包、离线渲染、浏览器实时绘制、播放控制和交互相机。

可以从 [Transit 演示](https://tingfeng347.github.io/windworld/transit.html)开始。暂停后点「提亮暗面」，观察同一帧里的行星背光面。

1. 把 [`film.cpp`](../.agents/skills/windworld/assets/film.cpp) 复制到 `films/<片名>/film.cpp`，修改场景、材质和镜头。用 `gpu.camera(shot)` 绑定相机，即可获得环绕和第一人称控制。
2. 需要专属动作时，添加 [`interaction.js`](../.agents/skills/windworld/assets/interaction.js)。需要自定义镜头名称和暂停选镜头的落点时，添加 [`interaction.json`](../films/last-jump/interaction.json)。两个文件均可省略。
3. 运行 `python3 render.py movie <片名> --web`。引擎会自动发现新片，具体接口见[目录说明](./repository-layout.md)和[网页指南](../web/README.md)。

## 人物定妆与精细建模

用[主技能](../.agents/skills/windworld/SKILL.md)制作定妆稿时，直接生成彩色图，沿用已定稿的配色，在图外标出待确认的颜色。只要定妆照时，交图后就停。

[精细人物建模技能](../.agents/skills/windworld-character/SKILL.md)只用于明确要求精细建模的指定角色。写实近景、单独上色、绑定或动作沿用常规流程。精细建模和全景导出可以分别指定。

> 用 `$windworld-character` 按定妆稿给女职员做高精度静态全身模型。保留低发髻、浅灰蓝斜襟上衣和深靛长裤。用同一站姿渲染彩色全身四视图，检查盘扣、衣摆和鞋底。

[人物制作手册](./character-modeling.md)提供角色卡、配色表、复拍记录和各类交付物的验收方法。

## 引擎如何渲染一帧视频

每部短片都从 `film.cpp` 开始。影片定义场景、动作和镜头，引擎负责[相机采样与曝光累积](../renderer/main.cpp)、[GPU 渲染管线](../renderer/gpu.cpp)和[视频编码](../renderer/encode.py)。同一套代码通过 Dawn 在 macOS、Windows 和 Linux 上分别优先使用 Metal、D3D12 和 Vulkan。

《最后一次跃迁》的[离线渲染程序](../films/last-jump/film.cpp)默认每帧采样 8 次。每次采样时，摄影机的曝光时刻和像素内的采样位置都会变化。引擎把这些样本累积成一帧，再做[辉光与色调映射](../films/last-jump/shaders/optics.wgsl)。

| 镜头 | 实现方式 |
| --- | --- |
| 《最后一次跃迁》的行星环 | [WGSL 着色器](../films/last-jump/shaders/planets.wgsl)计算视线与球面、环面的交点。环带和投在行星上的阴影共用同一套密度参数。 |
| 《雨停之前》的街道倒影 | [镜像摄影机](../films/before-rain/film.cpp)从水面下方绘制街景，[水面着色器](../films/before-rain/shaders/water.wgsl)再用雨滴激起的波纹扰动倒影。 |
