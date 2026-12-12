# gpt3d

四部用代码拍摄的科幻短片。每部 30 秒，24 帧/秒。C++ 生成几何、骨骼和镜头轨迹，WGSL 绘制画面，FFmpeg 把渲染结果与混音、字幕合成。点封面可以查看分镜、制作说明和本片的源码。

| [最后一次跃迁](films/last-jump/) | [日出维修员](films/sunrise-mechanic/) |
| :--- | :--- |
| [![长夜号驶向虫洞](films/last-jump/cover.jpg)](films/last-jump/) | [![维修员与清晨的城市](films/sunrise-mechanic/cover.jpg)](films/sunrise-mechanic/) |
| 引擎点火。穿过虫洞后，有人在等他们。 | 太阳闪了两下，灭了。老人拿起扳手。 |
| **[雨停之前](films/before-rain/)** | **[回敲](films/knock-back/)** |
| [![透明雨伞与倒悬的水龙卷](films/before-rain/cover.jpg)](films/before-rain/) | [![宇航员在木卫二的冰面上单膝跪下](films/knock-back/cover.jpg)](films/knock-back/) |
| 一颗水珠悬在伞沿，随后整座城市的雨开始向上落。 | 宇航员敲了三下冰面，屏住呼吸。 |

## 先看一帧

在仓库根目录执行。Windows 可将 `python3` 换成 `py -3`。

```sh
python3 render.py list
python3 render.py still before-rain 227 --width 1024 --samples 2
```

结果是 `out/before-rain/227.png`。也可以一次输入多个帧号，例如 `still last-jump 35 320 700`。四部片的帧号均为 0–719。第一次运行会构建指定影片，之后复用本地缓存。

### 环境

- Python 3.9+、CMake 3.22+、支持 C++20 的编译器。日常渲染只用 Python 标准库。
- 适用于系统和显卡驱动的原生 WebGPU 后端。无需浏览器，底层使用 [Dawn](https://github.com/google/dawn/blob/main/docs/support.md)。
- `ffmpeg` 和 `ffprobe` 在 PATH 中。预览和兼容版使用 `libx264`。4K 版需要 `libx265` 或 macOS 的 `hevc_videotoolbox`。混音母带随仓库提供，渲染时无需语音模型。

| 桌面系统 | 预编译 SDK 目标 | 图形后端 |
| --- | --- | --- |
| macOS | Apple 芯片、Intel x86-64，Apple Clang | Metal |
| Windows | x64，MSVC，安装 Visual Studio 的「使用 C++ 的桌面开发」 | D3D12 |
| Linux | x86-64，GCC 或 Clang | Vulkan |

[依赖配置](renderer/dawn.cmake)优先查找本地 SDK。没有时会下载对应平台的 [Dawn Release](https://github.com/google/dawn/releases/tag/v20261210.185708) 并校验 SHA-256。使用其他架构或离线构建时，可先把 `Dawn_DIR` 指向含 `DawnConfig.cmake` 的目录，详见[构建说明和已验证范围](docs/repository-layout.md)。

本地已在 macOS 的 Metal 和 Ubuntu 的 Vulkan 软件渲染器上构建并出图。Windows 已完成 x64 目标文件交叉编译，尚待 MSVC 链接和 D3D12 实机验收。

## 输出整片

以《回敲》为例，先用小画幅检查节奏和声音，再生成正式版。

```sh
python3 render.py movie knock-back --preview --width 448 --samples 1
python3 render.py verify knock-back --preview
python3 render.py movie knock-back --resume
python3 render.py verify knock-back
```

| `out/knock-back/` 中的文件 | 用途 |
| --- | --- |
| `preview.mp4`、`preview.json` | 低分辨率全片与检查记录 |
| `回敲-4K.mp4`、`回敲.mp4` | 原画幅 HEVC 母版与 1080p H.264 兼容版 |
| `checks.json`、`contacts.json` | 成片检查与两组敲击动作的距离测量 |

- `--resume` 会核对画面源码、参数、分段文件的校验值和帧数，复用仍然有效的片段。正式版按影片的镜头设置采样，显式指定 `--samples` 会让所有镜头使用相同采样数。
- `--encoder libx265` 可指定软件编码。macOS 自动模式优先使用可用的 VideoToolbox 编码器。
- `--compat` 只从已有的 4K 版重新导出兼容版。`verify` 会实际解码视频和音频，检查帧数、时长、黑场、静默区和字幕等片内约定。

## 改一部片

从 `films/<片名>/film.cpp` 开始。镜头、几何和动画在 `scene/`，材质和光学效果在 `shaders/`。四部片共用 [renderer/](renderer/) 和 [render.py](render.py)。[目录说明](docs/repository-layout.md)列出了最小影片示例、测试方法和原生 Metal 版本的复现入口。

当前版本的[跟踪文件合计约 39.6 MiB](docs/repository-layout.md#缓存和交付)，包含源码、精选封面、字幕和混音。构建缓存、视频、可选分轨和下载的 SDK 都不会进入 Git。原始的四个独立 macOS 工程保留在 `metal-original` 标签中。
