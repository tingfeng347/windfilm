# 最后一次跃迁

![土星环前，长夜号正对刚刚形成的虫洞](cover.jpg)

全片 30 秒，24 帧/秒，画幅约 1.90∶1。4K 版为 4096 × 2160 HEVC，兼容版为 2048 × 1080 H.264。两版均使用 48 kHz 立体声，带可关闭的简体中文字幕。片名仅出现在封面和文件信息中。

## 进入飞船

用支持 WebGPU 或 WebGL 2 浮点渲染的浏览器[在线体验《最后一次跃迁》](https://tingfeng347.github.io/windworld/last-jump.html)。按空格暂停，拖动环绕飞船，或按 F 进入第一人称。播放和暂停时都能切换[七个镜头](interaction.json)。

从「自由环绕」菜单选择「自由驾驶」，用 W / S 推进或倒车，A / D 转向，方向键 ↑ / ↓ 控制俯仰，X 停船，空格启动跃迁。切回「自由环绕」后继续原来的镜头。[驾驶逻辑](interaction.js)只处理飞行和跃迁，[网页渲染与相机](../../web/README.md)由引擎提供。

## 分镜

| 时间 | 摄影与声音 |
| --- | --- |
| 0–5 秒 | 摄影机掠过长夜号的装甲、桁架、散热翼和引擎，3.25 秒切到土星环前的全舰远景。 |
| 5–10 秒 | 镜头移向舰尾。恒星光环逐渐闭合，另一侧的旋涡星系显现。 |
| 10–15 秒 | 三台主引擎在 10.35、10.95、11.55 秒依次点火。镜头沿舰体中轴追入虫洞。 |
| 15–23 秒 | 光带、星系倒影和多层折叠曲面越过飞船，配乐推向高潮。 |
| 23–27 秒 | 声音骤停。三颗恒星照亮陌生的绿色行星和光环。 |
| 27–30 秒 | 切到高位远景，镜头缓慢拉远，显露两翼舰阵。驾驶舱传来“它们知道我们会来。”29.75 秒切黑。 |

## 工程

- [摄影机和时间线](scene/camera.hpp) 以飞船为参考系。每个单位代表 40 米，长夜号全长约 4 公里。所有镜头复用[同一套船体几何](scene/ship.hpp)与[材质](shaders/surface.wgsl)。[舰阵](scene/fleet.hpp) 由两翼、每翼 42 排、每排 38 艘组成，共 3,192 艘，画面内可见数量随视角而变。
- [渲染程序](film.cpp) 通过 WebGPU 离屏绘制。阴影由一张直射光深度图与十二个固定方向的环境遮挡采样组成。每帧默认积累 8 个时空样本，再做[辉光与色调映射](shaders/optics.wgsl)。
- [星球和光环](shaders/planets.wgsl) 根据射线与球面、环面的交点绘制，环影与环带共用同一套密度参数。[星空与虫洞](shaders/cosmos.wgsl) 采用程序化星图、径向透镜映射和多层曲面。引力透镜和空间折叠采用艺术化近似。
- [声音工程](audio/README.md) 附合成配乐、音效、Kokoro 中文合成男声、对白干声及重建方法。[字幕文件](zh.srt) 保留原句。片中的星空、行星与舰体均由本工程生成。

## 重建

在[仓库根目录](../../README.md)执行，结果写入 `out/last-jump/`。首次导出视频时自动获取[混音母带](https://github.com/tingfeng347/windworld/releases/download/assets-v1/last-jump.flac)。

```sh
python3 render.py still last-jump 35 227 437 700 --width 1024 --samples 2
python3 render.py movie last-jump --preview
python3 render.py movie last-jump --web
python3 render.py verify last-jump
```

加上 `--web` 会同时生成独立网页 `out/last-jump/web/index.html`。只重建网页可运行 `python3 render.py web last-jump`。

[检查脚本](verify.py) 解码两版全部视频帧，检查画幅、帧数、帧率、音画长度、字幕、黑场和静音。检查记录中六段 RMS 依次取自 0–5、5–10、10–15、15–23、23.04–27.25、27.4–29.5 秒。静音读数下限设为 −180 dBFS。原始混音从 23.000 到 27.300 秒逐样本为零，AAC 检查在两端留出编码窗口。
