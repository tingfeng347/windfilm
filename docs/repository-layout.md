# gpt3d 的目录和构建方式

日常开发主要进入两个目录。改一部片从 [films/](../films/) 开始，改所有片共用的渲染过程从 [renderer/](../renderer/) 开始。Windows、macOS 和 Linux 使用同一份工程。

```text
gpt3d/
├── CMakeLists.txt             # 自动发现影片，每部片单独构建
├── render.py                  # list、build、still、movie、verify
├── renderer/
│   ├── film.hpp               # 影片信息、相机采样与逐帧绘制接口
│   ├── main.cpp               # 帧号、曝光累积、景深、辉光和输出
│   ├── gpu.hpp / gpu.cpp      # WebGPU 设备、管线、纹理和读回
│   ├── vec.hpp / mesh.hpp     # 向量、坐标变换、几何生成
│   ├── model.hpp              # 检查网格、上传索引和顶点
│   ├── shaders/               # 通用 WGSL 与最终像素格式转换
│   ├── encode.py              # FFmpeg 编码、音轨、字幕与分段缓存
│   └── dawn.cmake             # 本地 SDK 或带校验值的下载
├── films/
│   ├── before-rain/
│   │   ├── film.cpp           # 片名、画幅、镜头切点、绘制顺序
│   │   ├── scene/             # 摄影机、伞、街道和城市模型
│   │   ├── shaders/           # 雨幕、折射、街景、色调映射
│   │   ├── audio/             # 混音母带和可选的声音制作脚本
│   │   ├── verify.py          # 根据本片的剪辑、光照、声音检查成片
│   │   ├── cover.jpg
│   │   └── README.md
│   ├── knock-back/
│   ├── last-jump/
│   └── sunrise-mechanic/
├── tests/                     # 合成场景、接口测试和 Metal 对照
├── docs/
└── .github/workflows/         # 三平台构建
```

## 加入一部片

最小的影片只需 `films/<片名>/film.cpp`。目录名建议用小写英文和连字符，可直接作为命令行参数。把 [tests/film.cpp](../tests/film.cpp) 复制为 `films/one-file/film.cpp` 就能试运行。这个小样有三帧，依次是蓝色、品红色和黑色。

```sh
python3 render.py list
python3 render.py still one-file 0 1 2 --width 512
```

[根 CMake](../CMakeLists.txt) 为每个匹配的 `film.cpp` 建立独立目标，共用 [film.hpp](../renderer/film.hpp) 定义的两个函数。

- `describe()` 返回中文标题、画幅、采样数、帧数和帧率。需要时填写切黑帧、分段帧号、10 位母版、无损音频和动作检查入口。
- `render(Renderer&)` 装载场景，在 `frames()` 回调中按当前镜头绘制。每个快门样本完成后调用一次 `accumulate()`，公共循环负责最后的后期处理和像素读回。

影片可以各自定义 `Shot` 和骨架。画面复杂以后再拆分 `scene/` 和 `shaders/`。可选的 `audio/mix.wav` 和 `zh.srt` 会被自动加入成片，字幕默认关闭。片内可提供 `verify.py` 并接受 `--preview`，省略时只执行通用视频检查。

| 要调整的内容 | 对应文件 |
| --- | --- |
| 雨伞运动、街道倒影、伞面和雨滴的绘制顺序 | [camera.hpp](../films/before-rain/scene/camera.hpp)、[film.cpp](../films/before-rain/film.cpp)、[water.wgsl](../films/before-rain/shaders/water.wgsl) |
| 舰阵数量与星球表面 | [fleet.hpp](../films/last-jump/scene/fleet.hpp)、[planets.wgsl](../films/last-jump/shaders/planets.wgsl) |
| 维修员握取动作与文字图集 | [gestures.hpp](../films/sunrise-mechanic/scene/gestures.hpp)、[图集加载](../films/sunrise-mechanic/film.cpp) |
| 冰面的敲击节奏与接触测量 | [beats.h](../films/knock-back/beats.h)、[contacts.hpp](../films/knock-back/scene/contacts.hpp)、[contacts.wgsl](../films/knock-back/shaders/contacts.wgsl) |
| 所有影片的辉光降采样、深度插值和颜色输出 | [common.wgsl](../renderer/shaders/common.wgsl)、[output.wgsl](../renderer/shaders/output.wgsl) |

## 本地构建

常规入口是 [render.py](../render.py)，它会把子进程的工作目录设成仓库根目录。直接运行原生程序时也请在根目录执行，以便读取 WGSL 和图集。原生程序的 `--info` 输出 JSON，渲染时标准输出为二进制原始帧，进度和设备信息走标准错误。

```sh
python3 render.py build
ctest --test-dir build/native -C Release --output-on-failure
```

机器没有可用的图形设备时加 `-LE gpu`。这会跳过真实设备上的纹理、计算和帧输出测试。[GitHub Actions](../.github/workflows/check.yml) 在三种系统上编译所有影片并运行无需 GPU 的测试。Ubuntu 任务还安装 Mesa，逐片实际渲染一帧，并执行可用的动作检查。

离线使用本地安装的 Dawn 时，先把下面的示例路径换成 SDK 中包含 `DawnConfig.cmake` 的目录。Linux 的预编译包通常放在 `lib64/cmake/Dawn`。之后脚本会复用这份 CMake 缓存。

```sh
cmake -S . -B build/native -DCMAKE_BUILD_TYPE=Release -DGPT3D_FETCH_DAWN=OFF -DDawn_DIR=/path/to/lib/cmake/Dawn
python3 render.py build before-rain
```

默认的 SDK 版本和各系统的压缩包校验值在 [dawn.cmake](../renderer/dawn.cmake)。支持的图形后端见 [Dawn 平台说明](https://github.com/google/dawn/blob/main/docs/support.md)，集成方式见 [CMake 示例](https://dawn.googlesource.com/dawn/+/refs/heads/main/docs/quickstart-cmake.md)。

## 缓存和交付

以 `git ls-tree -lr HEAD` 中的文件字节数求和，当前快照约 39.6 MiB，其中 WAV 约 33.4 MiB、JPEG 约 5.3 MiB。这个数值不含 Git 历史和下面的本地生成文件。Apple M5 上的单片 Release 可执行文件实测约 9.3–9.6 MiB，含静态链接的 Dawn。不同编译器和平台的产物大小会不同。

- `build/native/` 存放原生程序和构建依赖，`build/reels/<片名>/` 存放正式版的 HEVC 片段和校验信息。`--resume` 会校验片段内容、帧数和来源，新混音与字幕会在合成时重新读取。
- `out/<片名>/` 存放 PNG、预览、4K 版、兼容版与 JSON 验片报告。画面的原始像素通过管道送入 FFmpeg，无需把整部片的原始帧序列落盘。
- [忽略规则](../.gitignore)排除上述产物和可选分轨。需要对外发布时，可将 MP4、检查报告和分轨作为 Release 附件，首页只引用仓库中已有的封面。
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

这里的 104 组数据是同一台 Mac 上的抽帧对照。不同显卡、浮点运算和驱动可能影响结果。验片还需运行 [README 中的完整流程](../README.md#输出整片)，检查编码后的帧序、音画时长、切黑与声音。


## 验证范围

| 测试环境 | 已验证的内容 |
| --- | --- |
| Apple M5，Apple Clang，Dawn / Metal | 全新下载 SDK、四部影片构建、全部 10 项 CTest、原生 Metal 对照、带中文和空格的仓库路径、软件及硬件编码 |
| Ubuntu 24.04 x86-64 容器，GCC 13，Mesa llvmpipe / Vulkan | 固定版本 SDK 的解包目录与离线安装目录、四部影片编译和链接、全部 10 项 CTest、真实画面与动作测量。容器运行在 Apple 芯片 Mac 上，以软件方式执行 Vulkan |
| Windows x86-64 目标，Zig Clang 和 Windows Dawn 头文件 | 编译四部影片、公共渲染器与 C++ 测试的 COFF 目标文件。MSVC 链接、D3D12 设备和 Windows 编码流程未实测 |

使用相同的 13 个帧号，在两个实际运行的 WebGPU 环境之间逐片对照。宽度 448、每帧 1 次采样时，最大单帧 RGB 平均绝对误差分别为《雨停之前》1.0118、《回敲》0.7782、《最后一次跃迁》0.4311、《日出维修员》0.2656。此处比较的是两个平台的 WebGPU 结果，和上表的原版对照采用相同的误差定义。
