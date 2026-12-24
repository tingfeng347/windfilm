# 日出维修员

清晨，第一班列车开上了桥。太阳闪了两下，灭了。云层上方，一个老人叹了口气，去拿他的扳手。

## 放映

两版共用 30 秒、24 帧/秒的时间线，共 720 帧，画幅约 1.90∶1。均带 48 kHz 立体声和一条默认关闭的[简体中文字幕](zh.srt)。第 6 至第 9 秒有两次明显的全画面明暗变化和一次熄灯，第 19 秒附近有短促的电弧闪光。

| 文件 | 画面 | 用途 |
| --- | --- | --- |
| `日出维修员.mp4` | 2048 × 1080，H.264 | 日常播放和分享 |
| `日出维修员-4K.mp4` | 4096 × 2160，HEVC Main 10，BT.709 | 大屏放映 |
| [音频母带](https://github.com/tingfeng347/windworld/releases/download/assets-v1/sunrise-mechanic.flac) | 48 kHz，24 位 PCM | 重新剪辑时保留无损声轨 |

## 制作

本片的老人、城市、机械、飞船、动作和镜头都由本工程的代码生成，没有使用 Blender、外部三维模型或预先生成的视频片段。人物采用风格化的三维造型。

- [渲染器](film.cpp)用 C++ 构建几何与关节姿态，通过 WebGPU 计算逐样本曝光、景深、阴影、环境遮蔽、[金属和织物表面](shaders/materials.wgsl)、[体积云、晕光和颗粒](shaders/optics.wgsl)。正式版按场景使用每帧 20、40 或 60 个时空样本。
- [摄影机](scene/camera.hpp)和[剪辑点](scene/scene.hpp)以秒为单位。城市的天空、山脉、建筑和河面跟随同一条光照曲线。[工具](scene/tools.hpp)和[手部动画](scene/gestures.hpp)共用扳手、锁孔、核心与拉杆的局部坐标。
- [配乐和声音工程](audio/README.md)包含原创钢琴与低弦配乐《交班》、程序化拟音、合成男声和分轨制作说明。老人叹气和对白采用本地 Qwen3-TTS 预设音色，台词为“好了，又是新的一天。”

<details>
<summary>分镜与结尾的实现，含剧透</summary>

| 时间 | 画面与声音 |
| --- | --- |
| 0–6 秒 | 镜头越过屋顶。第一班列车过桥，鸟群飞过河谷，阳光沿运河向前铺开。见[城市几何](scene/town.hpp)与[晨光](shaders/sky.wgsl)。 |
| 6–10 秒 | 两次闪烁都经历变暗和复亮。第三次失去光照后，日轮消失，只剩夜空、窗灯和远处的鸟鸣。 |
| 10–16 秒 | [高空平台](scene/catwalk.hpp)上只亮着一盏工作灯。[老人](scene/caretaker.hpp)合眼叹气，弯腰从工具箱拿起棘轮扳手，打开 M–07 控制箱。 |
| 16–22 秒 | 抽出失效的核心，插入新核心，旋紧，扳下开关。电流分段点亮[齿轮后方的管路](scene/machine.hpp)，再点亮山外的太阳。 |
| 22–27 秒 | 镜头继续从老人身后拉远。[日轮支架与穹顶](scene/habitat.hpp)在第 22 秒后随强光退去而显露。模型在此前由[材质程序](shaders/materials.wgsl)隐藏。[钢架](scene/gantry.hpp)、城市、山脉和云层位于同一个三维空间内。 |
| 27–30 秒 | 切至[飞船外部](scene/ark.hpp)。透过[玻璃舱](shaders/hull.wgsl)可看到按比例缩小、重新渲染的城市与人造光源。机械声停下，老人从无线电里轻声报平安。 |

开场街区和高空远景分别按镜头尺度生成，复用了地标造型与运河布局。拉远镜头和舰外镜头使用同一套生态舱几何生成函数，远景降低了细分程度。

</details>

## 重建

在[仓库根目录](../../README.md)执行，结果写入 `out/sunrise-mechanic/`。首次导出视频时自动获取[混音母带](https://github.com/tingfeng347/windworld/releases/download/assets-v1/sunrise-mechanic.flac)。

运行 `python3 render.py web sunrise-mechanic` 生成交互版，用浏览器打开 `out/sunrise-mechanic/web/index.html`。

```sh
python3 render.py still sunrise-mechanic 35 227 437 700 --width 1024 --samples 2
python3 render.py movie sunrise-mechanic --preview
python3 render.py movie sunrise-mechanic
python3 render.py verify sunrise-mechanic
```

[仪表和文字图集](scene/labels.rle)保留了原版的标记和字形。它由 `metal-original` 标签下的 `sunrise-mechanic/artwork.hpp` 生成，按「重复次数、灰度值」两个字节一组存储。渲染时无需系统字体。

[检查程序](verify.py)逐帧解码两版视频，核对显示时间戳、明暗变化次数、连续拉远、片尾淡出、声画时长、字幕内容和默认开关。音频检查包含响度、真峰值及与无损母带的零延时相关性。文件哈希仅对应这次交付的编码，重建后可以重新生成检查记录。
