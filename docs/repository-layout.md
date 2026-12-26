# WindWorld 的目录和构建方式

改一部片从 [films/](../films/) 开始。各片共用的渲染接口和视频后端在 [renderer/](../renderer/)，网页导出、播放和交互相机在 [web/](../web/)。单目 360° 全景是按需输出。Windows、macOS 和 Linux 使用同一份工程。

```text
windworld/
├── CMakeLists.txt             # 自动发现影片，每部片单独构建
├── render.py                  # list、build、still、movie、panorama、web、verify
├── web/                       # C++ 指令记录、分批加载、WebGPU 和 WebGL 2 播放、交互相机与全景播放器
│   └── panorama.py / .html    # 离线全景预览的打包与播放器
├── renderer/
│   ├── film.hpp               # 影片信息、相机采样与逐帧绘制接口
│   ├── main.cpp               # 帧号、曝光累积、景深、辉光和输出
│   ├── gpu.hpp / gpu.cpp      # WebGPU 设备、管线、纹理和读回
│   ├── gpu_common.cpp         # 双端共用的着色器加载、噪声、纹理绑定和 mip 链
│   ├── vec.hpp / mesh.hpp     # 向量、坐标变换、几何生成
│   ├── model.hpp              # 检查网格、上传索引和顶点
│   ├── models.py / .cmake     # 解析共享模型依赖，生成原生与网页共用的几何和材质声明
│   ├── shaders/               # 通用 WGSL 与最终像素格式转换
│   ├── panorama.py            # 全景拍摄、分段缓存、球面元数据和逐帧验片
│   ├── stitch.cpp             # 可选的 16 位六面投影与接缝混合
│   ├── encode.py              # FFmpeg 编码、音轨、字幕与分段缓存
│   └── dawn.cmake             # 本地 SDK 或带校验值的下载
├── models/                    # 跨影片复用的程序化模型，按影片清单加载
├── films/
│   ├── before-rain/
│   │   ├── film.cpp           # 片名、画幅、镜头切点、绘制顺序
│   │   ├── interaction.json   # 可选的网页镜头名称、代表帧和机位高度
│   │   ├── scene/             # 摄影机、伞、街道和城市模型
│   │   ├── shaders/           # 雨幕、折射、街景、色调映射
│   │   ├── audio/             # 本地混音、原始对白及声音制作脚本
│   │   ├── verify.py          # 根据本片的剪辑、光照、声音检查成片
│   │   ├── cover.jpg
│   │   └── README.md
│   ├── knock-back/
│   ├── last-jump/
│   └── sunrise-mechanic/
├── .agents/skills/windworld/   # WindWorld Agent 技能、动画和配乐示例
├── .agents/skills/windworld-360/ # 用户明确要求时生成全景视频的可选技能
├── .agents/skills/windworld-character/ # 按明确要求为指定角色做精细建模
├── resources.json             # 发布版资源的体积和 SHA-256
├── assets/                    # 首页图标、剧照和人物渲染图
├── tests/                     # 合成场景、接口测试和 Metal 对照
├── docs/
│   └── character-modeling.md  # 人物定妆、材质与复拍记录表
└── .github/workflows/         # 三平台构建
```

[主技能](../.agents/skills/windworld/SKILL.md)负责常规定妆与上色。[精细人物建模](../.agents/skills/windworld-character/SKILL.md)与 [360° 全景](../.agents/skills/windworld-360/SKILL.md)分别按需启用。人物造型、配色和复拍的记录方法见[人物制作手册](character-modeling.md)。

首页两张影片封面的画幅统一为 256∶135。《雨停之前》的首页剧照用第 701 帧单独渲染，分辨率为 1536 × 810，每帧 12 次采样。影片页保留各自的原始画幅。

[女职员全身四视图](../assets/clerk-turnaround.jpg)由同一个彩色 3D 模型在 Blender 中以 0°、45°、90° 和 180° 四个机位渲染而成。中英文首页共用这张 3072 × 1536 的展示图。

## 加入一部片

最小的影片只需 `films/<片名>/film.cpp`。目录名建议用小写英文和连字符，可直接作为命令行参数。把 [tests/film.cpp](../tests/film.cpp) 复制为 `films/one-file/film.cpp` 就能试运行。这个小样有三帧，依次是蓝色、品红色和黑色。

```sh
python3 render.py list
python3 render.py still one-file 0 1 2 --width 512
```

[根 CMake](../CMakeLists.txt) 为每个匹配的 `film.cpp` 建立独立目标，共用 [film.hpp](../renderer/film.hpp) 定义的两个函数。

- `describe()` 返回中文标题、画幅、采样数、帧数和帧率。需要时填写切黑帧、分段帧号、10 位母版、无损音频和动作检查入口。
- `render(Renderer&)` 装载场景，在 `frames()` 回调中按当前镜头绘制。每个快门样本完成后调用一次 `accumulate()`，公共循环负责最后的后期处理和像素读回。

影片可以各自定义 `Shot` 和骨架。画面复杂以后再拆分 `scene/` 和 `shaders/`。可选的 `audio/mix.wav` 和 `zh.srt` 会被自动加入成片，字幕默认关闭。示例片缺少本地母带时自动从版本化资源缓存获取。片内可提供 `verify.py` 并接受 `--preview`，省略时只执行通用视频检查。

| 要调整的内容 | 对应文件 |
| --- | --- |
| 雨伞运动、街道倒影、伞面和雨滴的绘制顺序 | [camera.hpp](../films/before-rain/scene/camera.hpp)、[film.cpp](../films/before-rain/film.cpp)、[water.wgsl](../films/before-rain/shaders/water.wgsl) |
| 舰阵数量与星球表面 | [fleet.hpp](../films/last-jump/scene/fleet.hpp)、[planets.wgsl](../films/last-jump/shaders/planets.wgsl) |
| 维修员握取动作与文字图集 | [gestures.hpp](../films/sunrise-mechanic/scene/gestures.hpp)、[图集加载](../films/sunrise-mechanic/film.cpp) |
| 冰面的敲击节奏与接触测量 | [beats.h](../films/knock-back/beats.h)、[contacts.hpp](../films/knock-back/scene/contacts.hpp)、[contacts.wgsl](../films/knock-back/shaders/contacts.wgsl) |
| 所有影片的辉光降采样、深度插值和颜色输出 | [common.wgsl](../renderer/shaders/common.wgsl)、[output.wgsl](../renderer/shaders/output.wgsl) |

## 共享模型

多个影片共用一份几何或材质时，在影片目录添加可选的 `models.json`。参见[共享目录和用法](../models/README.md)。原生构建、网页录制和分段续渲读取同一份依赖清单。未声明共享模型的影片可以继续只使用片内资源。

## 本地构建

常规入口是 [render.py](../render.py)，它会把子进程的工作目录设成仓库根目录。直接运行原生程序时也请在根目录执行，以便读取 WGSL 和图集。原生程序的 `--info` 输出 JSON，渲染时标准输出为二进制原始帧，进度和设备信息走标准错误。

```sh
python3 render.py build
ctest --test-dir build/native -C Release --output-on-failure
```

Windows x64 上可用 `py -3` 代替 `python3`。在 Visual Studio Installer 中安装「使用 C++ 的桌面开发」，勾选 MSVC x64、适用于 Windows 的 C++ CMake 工具和 Windows 11 SDK（实测 10.0.26100.0）。脚本优先使用 PATH 中的 CMake，找不到时通过 `vswhere.exe` 查找 VS 自带版本。手动运行 `ctest` 可使用 VS 开发者命令提示符。

- MSVC 19.44（VS 2022 17.14）到 19.51 使用 Dawn `v20260423.175430`，19.52 起使用 `v20261210.185708`。两个官方包都校验 SHA-256。旧版工具集也可指定自行编译的 Dawn。
- 原生构建会从 Windows SDK 选取同一版本的 x64 `dxcompiler.dll` 和 `dxil.dll`，复制到 `build/native/bin`。Windows 10 SDK 19041 的 DXC 无法创建设备。若另有新版 DXC，可先运行 `cmake -S . -B build/native "-DWINDFILM_DXC_DIR=C:/path/to/dxc/bin/x64"`。移动程序时请带上两份 DLL。

机器没有可用的图形设备时加 `-LE gpu`。这会跳过纹理、计算和帧输出测试。[GitHub Actions](../.github/workflows/check.yml) 在 Windows 上只用 VS 2022 编译、链接源码量最小的《最后一次跃迁》，关闭优化和测试。Windows D3D12 渲染与硬件编码在本机验证。macOS 和 Ubuntu 构建全部影片并运行无需 GPU 的测试。Ubuntu 还用 Mesa Vulkan 逐片抽帧、检查动作、导出并解码带配乐的 Transit 预览，最后用三帧样片检查 HEVC 和 H.264 导出。

离线使用本地安装的 Dawn 时，先把下面的示例路径换成 SDK 中包含 `DawnConfig.cmake` 的目录。Linux 的预编译包通常放在 `lib64/cmake/Dawn`。之后脚本会复用这份 CMake 缓存。

```sh
cmake -S . -B build/native -DCMAKE_BUILD_TYPE=Release -DWINDFILM_FETCH_DAWN=OFF -DDawn_DIR=/path/to/lib/cmake/Dawn
python3 render.py build before-rain
```

默认的 SDK 版本和各系统的压缩包校验值在 [dawn.cmake](../renderer/dawn.cmake)。支持的图形后端见 [Dawn 平台说明](https://github.com/google/dawn/blob/main/docs/support.md)，集成方式见 [CMake 示例](https://dawn.googlesource.com/dawn/+/refs/heads/main/docs/quickstart-cmake.md)。

## 选择编码器

[导出模块](../renderer/encode.py)按平台选择候选项。自动模式逐个用影片的画幅、帧率和位深试编码三帧，检查 HEVC、BT.709 和像素格式，选用第一个通过的编码器。支持的命令行名称见 `python3 render.py movie --help`。手动指定时，试编码失败会直接报错。

- macOS 优先使用 `hevc_videotoolbox`。
- Windows 依次尝试 `hevc_nvenc`、`hevc_qsv`、`hevc_amf`。
- Linux 依次尝试 `hevc_nvenc`、`hevc_qsv`、`hevc_vaapi`、`hevc_amf`。VAAPI 会逐个尝试 `/dev/dri/renderD*`，通过 [hwupload](https://ffmpeg.org/ffmpeg-codecs.html#VAAPI-encoders) 上传帧。
- 自动模式下硬件试编码均未通过时，使用 `libx265`。预览和兼容版使用 `libx264`。

## 单目 360° 全景

全景只在执行 `panorama` 时导出。默认仍用 FFmpeg 的 `tile` 和 `v360`。需要更细的檐口、栏杆和远处纹理时，可以先用同一帧检查精细模式。两种模式共用输出文件名，若要保留对照，请先另存。

```sh
python3 render.py panorama last-jump --frame 156 --width 2048 --quality high
python3 render.py panorama last-jump --width 2048 --quality high --samples 2 --resume
python3 render.py verify last-jump --panorama
```

- **精细模式**　[拼接器](../renderer/stitch.cpp)按 16 位 RGB 通道处理六面，在两面和三面相接处按方向混合。2K 输出时每面 1280 × 1280，四边各留 80 像素，先投影到 4096 × 2048 再缩小。为控制内存，每面最多 4096 像素，中间图最宽 8192。静帧为 16 位 RGB PNG，视频仍为 H.264、8 位 4:2:0。这个选项不增加每面快门采样次数。自定义着色器需要支持 `gradeDeep`，原有 `r.load` 会附加[公共输出阶段](../renderer/shaders/output.wgsl)。
- **可见性**　场景做 CPU 裁剪时用 `auto view = gpu.cameraView(shot)` 取得当前面的实际相机。绑定时传原始 `gpu.camera(shot)`，避免转两次。反射相机同理。`gpu.cubemapFace()` 依次返回右、左、上、下、前、后对应的 0 到 5，普通影片与网页返回 −1。可见的背面和遮挡仍需由作品本身建模。
- **中断续渲**　首次拍摄和重试都加 `--resume`，两种质量均支持。按 `FilmInfo::cuts` 划分独立片段，缓存到 `build/reels/<片名>/panorama/<质量>-<宽度>/`。没有切点时按一整段处理。切点应能独立重建光照、粒子等状态。源码、依赖、渲染程序、分辨率或采样改变会使相关缓存失效。混音和字幕在最终封装时重新读取。静帧禁用续渲。
- **交付**　[全景导出器](../renderer/panorama.py)逐帧核对显示时间戳与持续时间，核对画幅、球面标记和音轨字幕后替换成片。精细模式或续渲在找到 `qt-faststart` 时前移索引并比对码流。没有该工具时索引保留在末尾。用 `verify <片名> --panorama` 进一步完整解码音视频。导出时可带 `--viewer` 生成离线环视页，本机有 Chrome 和 Playwright 时运行 `node tests/check-panorama.cjs <片名>` 验证交互。

## 缓存和交付

- [仓库体积检查](../tests/check-size.py)按当前提交中所有受 Git 跟踪的文件计算，合计上限为 30 MB（30,000,000 字节），单文件上限为 1 MB（1,000,000 字节）。大型交付物使用 Release 单独分发。历史提交和未跟踪的本地构建产物不计入总量。
- `build/native/` 存放原生程序和构建依赖，`build/reels/<片名>/` 存放正式版的 HEVC 片段和校验信息。`--resume` 会校验片段内容、帧数和来源，新混音与字幕会在合成时重新读取。
- `out/<片名>/` 存放 PNG、预览、4K 版、兼容版与 JSON 验片报告。画面的原始像素通过管道送入 FFmpeg，无需把整部片的原始帧序列落盘。
- 原版位于 Git 标签 `metal-original`，也可以用提交 `86dde29` 取得。用 `git archive -o metal-original.zip metal-original` 即可导出旧工程及封面制作程序，不影响当前工作区。

## 画面对照

在支持 Metal 的 Mac 上，运行以下命令会从本地标签临时提取原版并编译，对两套渲染器输入相同的帧号、画幅和采样数。结果写入 `out/metal-comparison-1.json` 和 `out/metal-comparison-4.json`。

```sh
python3 tests/compare.py
python3 tests/compare.py --samples 4
```

[对照脚本](../tests/compare.py)每部选取 13 个帧号。先对每张图的所有 RGB 通道取绝对差的平均值，再统计每部片内的最大值。下表是 Apple M5 上的实测结果，通道值范围 0–255，忽略透明度。

| 影片 | 测试画幅 | 1 次采样的最大单帧均差 | 4 次采样的最大单帧均差 |
| --- | --- | ---: | ---: |
| 雨停之前 | 448 × 252 | 0.0349 | 0.0508 |
| 回敲 | 448 × 192 | 0.0308 | 0.0208 |
| 最后一次跃迁 | 448 × 236 | 0.2503 | 0.2036 |
| 日出维修员 | 448 × 236 | 0.0353 | 0.0270 |

这里的 104 组数据是同一台 Mac 上的抽帧对照。不同显卡、浮点运算和驱动可能影响结果。验片还需运行 [创作指南中的完整流程](guide.md#输出整片)，检查编码后的帧序、音画时长、切黑与声音。


## 验证范围

| 测试环境 | 已验证的内容 |
| --- | --- |
| Apple M5，Apple Clang，Dawn / Metal | 全新下载 SDK、四部影片构建、全部 10 项 CTest、原生 Metal 对照、带中文和空格的仓库路径、软件及硬件编码 |
| Ubuntu 24.04 x86-64 容器，GCC 13，Mesa llvmpipe / Vulkan | 固定版本 SDK 的解包目录与离线安装目录、四部影片编译和链接、全部 10 项 CTest、真实画面与动作测量。容器运行在 Apple 芯片 Mac 上，以软件方式执行 Vulkan |
| Windows 11 x64，MSVC 19.44，SDK 10.0.26100.0，RTX 3050 Ti Laptop GPU | 四部影片编译、链接与 D3D12 抽帧，全部 12 项 CTest。《最后一次跃迁》预览、默认采样的 4096 × 2160 HEVC（NVENC）和 1080p H.264 均通过验片。其他三部各取三帧，以原画幅和位深通过 NVENC 编码及解码 |

使用相同的 13 个帧号，在两个实际运行的 WebGPU 环境之间逐片对照。宽度 448、每帧 1 次采样时，最大单帧 RGB 平均绝对误差分别为《雨停之前》1.0118、《回敲》0.7782、《最后一次跃迁》0.4311、《日出维修员》0.2656。此处比较的是两个平台的 WebGPU 结果，和上表的原版对照采用相同的误差定义。
