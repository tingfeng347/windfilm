---
name: windworld
description: 用 WindWorld 创作、修改和检查短片、静帧或交互网页。也用于角色定妆稿、定妆照、人物上色和常规角色制作。
---

# WindWorld 影片与人物制作

用用户的语言沟通。只制作并检查用户要求的内容。仅讨论、规划、审查或修改流程时，不启动制作。只要求验片时，检查现有文件。

## 选择任务

- **定妆稿、定妆照和定妆图一律出彩色图。** 基础定妆、动作定妆、连续分解和局部定妆都按下节处理。只要图片时，核对数量、角度和裁切后交图即止，跳过建模、构建和影片导出。
- **三维建模默认用 WindWorld 代码。** 用 C++ 编写几何、层级和动作，用 WGSL 定义材质与光照，在 WindWorld 中渲染复拍。可参考[飞船](../../../films/last-jump/scene/ship.hpp)和[维修员](../../../films/sunrise-mechanic/scene/caretaker.hpp)。只有用户明确要求用 Blender 建模时，才对指定模型使用 Blender。精度、风格、绑定或动作要求都不改变这一选择。
- **精细人物建模按角色启用。** 仅当用户明确要求给指定角色做精细建模、高精度建模或使用这套流程时，才调用[精细人物建模技能](../windworld-character/SKILL.md)。角色有名字、写实画风、近景、单独定妆、上色、绑定或动作都不触发精模。同场其他角色沿用常规流程。
- **360° 全景按输出要求启用。** 仅当用户明确要求制作或验证球面内容（如 3D 全景视频、全景静帧、离线环视预览）时，才调用[全景技能](../windworld-360/SKILL.md)。普通影片、宽景、绕人物一周的运镜和交互网页都跳过全景导出。全景与精细建模可分别指定，也可同时要求。
- **已有影片**先运行 `python3 render.py list`。《最后一次跃迁》对应 `last-jump`，《日出维修员》对应 `sunrise-mechanic`，《雨停之前》对应 `before-rain`，《回敲》对应 `knock-back`。从 `films/<id>/README.md` 查分镜，从 `film.cpp` 核对帧号范围。四部内置影片均为 720 帧，每秒 24 帧。
- **新片**先确定主体、运镜、光照变化和时间线。用小写英文和连字符新建未占用的 `films/<id>/`，复制[动画模板](assets/film.cpp)为 `film.cpp`，按要求修改片名、时长、几何、材质、镜头与声音。CMake 会自动发现新片，保留原片。
- **静帧或预览**做到指定输出就停。需要成片时，先用低成本静帧和预览检查问题，再渲染全片。

## 人物定妆与上色

用原图和已定稿造型保持人物身份，按用户最近的修改调整指定部位。提示词包含「彩色人物、自然肤色、中性灰棚景、柔和均匀的光线」。优先沿用定稿配色。参考图缺少颜色信息时，仍直接生成彩色图，在图外把推测的颜色标为「待确认」。逐格核对五官、左右特征、肤色、发色、衣裤、鞋、配饰和道具。按需补图，避免自动加做四视图。

给现有模型上色时，保留原件，在副本中修改渲染器实际读取的材质。用修改后的模型在相同机位和中性光下彩色复拍，对照定妆稿核实配色。分别标明参考图、模型复拍和成片，未验证的部分如实说明。需要记录表或排查灰色材质时，查阅[人物制作手册](../../../docs/character-modeling.md)。

## 构建与渲染环境

从含 `render.py`、`CMakeLists.txt`、`films/` 和 `renderer/` 的仓库根目录运行命令。在本仓库中，从本技能目录向上三级即到根目录。使用 Python 3.9 及以上版本、CMake 3.22 及以上版本和 C++20 编译器。Windows 可用 `py -3` 或本机 Python 3 替代 `python3`。渲染视频还需带 libx264 的 FFmpeg 和 ffprobe。首次原生构建优先使用本机 Dawn SDK，找不到时下载指定版本。离线构建和自定义路径见[构建说明](../../../docs/repository-layout.md)。

| 系统 | 编译器与图形后端 | 自动尝试的 HEVC 硬件编码器 |
| --- | --- | --- |
| macOS，Apple 芯片或 Intel | Apple Clang、Metal | VideoToolbox |
| Windows x64 | MSVC，安装「使用 C++ 的桌面开发」，使用 D3D12 | NVENC、Quick Sync、AMF |
| Linux x86-64 | GCC 或 Clang、Vulkan | NVENC、Quick Sync、VAAPI、AMF |

除非用户指定编码器，保留 `--encoder` 的自动选择。程序按影片的画幅、帧率和位深试用硬件编码，失败时回退到 libx265。查看渲染日志确认实际图形设备。llvmpipe 等软件设备适合快速验证，完整渲染可能较慢。使用软件编码仍需可用的 WebGPU 图形设备。

## 渲染与验片

按任务选用下列命令，替换影片目录名和能覆盖关键动作的帧号。检查连续动作和声音时播放预览。

```sh
python3 render.py still last-jump 35 320 700 --width 896 --samples 2
python3 render.py movie last-jump --preview --width 448 --samples 1
python3 render.py verify last-jump --preview
python3 render.py movie last-jump --resume
python3 render.py verify last-jump
```

- 查看静帧并播放或抽查预览，检查剪辑点、穿插、闪烁和结尾。每次导出视频后执行对应的 `verify` 命令。先核对进程退出状态，避免把上次留下的文件当成本次结果。
- 母版沿用各镜头的采样设置。`--samples` 会覆盖这些设置，`movie` 的 `--width` 仅适用于预览。中断后用相同参数加 `--resume` 续渲。仅从已有母版重建 1080p 兼容版时用 `movie <id> --compat`。
- 影片有专用 `verify.py` 时查看其 JSON 报告。通用检查只覆盖帧数和色彩标记。另用 `ffprobe -v error -show_streams -show_format -of json "<file>"` 查看各轨道，用 `ffmpeg -v error -xerror -i "<file>" -f null -` 解码全片，按需求核对时长、帧率、音轨和字幕。
- 交付 `out/<id>/` 中用户要求的文件链接。预览为 `preview.mp4`，HEVC 母版为 `<title>-4K.mp4`，H.264 兼容版为 `<title>.mp4`。说明实际尺寸、时长、音轨和检查结果。生成的媒体和缓存不随源码提交。

## 交互网页

播放器统一用半透明白色文字与图标、细白边和半透明深色背景。片名、操作提示、按钮文字的不透明度分别为 84%、74%、90%。只调整前景色，保留按钮背景和边框的独立透明度。播放、暂停及自定义动作沿用「视角复位」的按钮样式，悬停时也不使用绿色或实色填充。影片画面保留各自配色。加载封面按横竖屏首帧取景，先交接到同一机位，再开始播放。

用 `python3 render.py web` 导出合集，用 `python3 render.py web <id>` 导出独立页。需要同时输出视频和网页时，在 `movie` 后加 `--web`。主视角和反射视角都用 `gpu.camera(shot)` 绑定。前四个 `Vec4` 依次为 `eye`、`right`、`up`、`ahead`，`ahead.w` 为正的环绕半径。引擎负责网页、图形管线、网格打包、绘制循环、播放、暂停、环绕、平移、缩放、第一人称移动和清晰度切换。

按需用 `interaction.json` 为所有可见镜头命名，例如 `{"shots":[{"frame":0,"title":"街口","still":102}]}`。专属动作参考[交互脚本](assets/interaction.js)，地面高度限制和实时更新见[网页指南](../../../web/README.md)。在支持 WebGPU 的浏览器中验证播放、暂停、两种相机模式、镜头选择及各档实际纹理尺寸。暂停时拖动后松手，确认帧号不变且环绕机位保留景深。视频单独验片。

## 编写镜头

模板用 8 秒飞越一颗行星，共 192 帧，编号为 0–191。试跑前确认 `films/transit/` 尚不存在。配乐命令可选，会把 WAV 文件写入指定路径。

```sh
python3 -c "from pathlib import Path; import shutil; p=Path('films/transit'); p.mkdir(); shutil.copyfile('.agents/skills/windworld/assets/film.cpp',p/'film.cpp')"
python3 .agents/skills/windworld/assets/score.py films/transit/audio/mix.wav
python3 render.py still transit 0 96 191 --width 896 --samples 2
python3 render.py movie transit --preview --width 896 --samples 2
python3 render.py verify transit --preview
```

- 用 [FilmInfo](../../../renderer/film.hpp) 定义时间线。无需片尾黑帧时把 `cutBlack` 设为总帧数。分段点位于时间线内部，严格递增。按绝对帧号和相机采样计算动作，使静帧与续渲片段一致。
- 内嵌 WGSL 用 `r.gpu.load({}, {}, source)`，`shaders/` 下的文件用 `r.load(...)`。两者都会添加[公共绑定](../../../renderer/shaders/common.wgsl)和输出阶段。定义 `composite` 和 `toneMap`，对齐 C++ 与 WGSL 的参数布局。每次快门采样调用一次 `r.accumulate(shot, {})`，第一个参数传主相机绑定。标准输出只写原始像素。
- 几何和骨架可参考[飞船](../../../films/last-jump/scene/ship.hpp)和[维修员](../../../films/sunrise-mechanic/scene/gestures.hpp)，多遍渲染参考[雨景](../../../films/before-rain/film.cpp)。只有多部影片都需要时才改共用渲染器。
- 引擎自动读取与片长匹配的 `audio/mix.wav` 和采用 UTF-8 编码的 `zh.srt`。按新片时长调整模板配乐或使用指定混音。除非用户要求替换，保留用户提供的母带。
