# 雨停之前

![风暴中的伞与环形巨舰](frames.jpg)

2089 年，上海。风把一把透明伞推过空荡的长街。伞沿的水珠落到一半停住了。几秒后，路面开始向天空下雨。

## 五段镜头

| 时段 | 画面与声音 |
| --- | --- |
| 0–6 秒 | 低机位贴近积水，跟随红柄透明伞。雨点敲打伞膜，远处传来轮胎的水声。两条全息锦鲤游过街口。 |
| 6–11 秒 | 焦点移向伞沿。一颗水珠脱落后悬在半空，折射出整条街。7.45 秒切掉城市声，静默直到 11 秒。 |
| 11–17 秒 | 镜头绕伞转过 180°。雨滴先向上飘，积水聚成水球，伞在 15.25 秒离地。 |
| 17–24 秒 | 跟随伞快速升高，中途俯拍脱离街面的路牌、汽车和无人机，随后仰拍伞尖没入云层。 |
| 24–30 秒 | 镜头穿云拉远，露出倒悬的水龙卷与黑色环形巨舰。27.2 秒响起机械轰鸣，第 710 帧切黑，留下十帧余响。 |

全片 30 秒，16:9，24 fps，720 帧，无人物、对白、字幕、片头或水印。两个文件使用相同的 48 kHz 双声道声场。4K 版为 3840 × 2160 HEVC，兼容版为 1920 × 1080 H.264。

## 画面和声音如何生成

- [渲染程序](film.cpp)通过 WebGPU 离屏绘制。从同工作区《最后一次跃迁》参考分层机械结构、冷暖轮廓光和暗部处理，沿用本地工程的基础网格、渲染循环和泛光代码。街区、伞、飞船、雨水和声场为本片单独编写，未使用 Blender、实拍素材或外部模型。
- [摄影机](scene/camera.hpp)与[伞的几何](scene/parasol.hpp)使用同一坐标系。12 片透明伞面、双撑杆、金属伞骨、弯柄和伞尖在四段近景中共用。微距时额外渲染一次街景，作为水滴内部的倒像。
- [上海街区](scene/street.hpp)与[街景材质](shaders/street.wgsl)包含玻璃幕墙、悬浮广告、东方明珠、沿街商铺和无人交通工具。街面反射由镜像相机提供。[大气和积水](shaders/atmosphere.wgsl)叠加了近地雾、雨滴扩散的波纹和高空云层。
- [雨水](shaders/water.wgsl)使用程序粒子、局部折射、弹道飞溅和屏幕空间光学近似。降雨速度平滑降为零，上升时由同一条增强曲线驱动，车辆和路牌各有脱离阈值。镜头附近按可见范围循环采样，单帧最多发出 59,000 个水粒子实例。远处的雨幕和龙卷由体积场表现。没有对数百万个水滴逐一求解流体方程。
- [飞船和城市全景](scene/finale.hpp)按千米建模，环形舰外径约 30 千米，中心高度约 9.25 千米。上海地标和楼群为艺术化布局。[体积着色](shaders/finale.wgsl)以螺旋流场和沿视线的密度采样生成倒挂水龙卷。
- [后期](shaders/optics.wgsl)合成快门时间内的多次采样、焦外散景、镜头水滴、多尺度辉光和胶片颗粒。每帧默认 8 个时空样本，云上镜头使用 10 个。
- [声音说明](audio/README.md)和[合成脚本](audio/sound.py)记录雨声、伞骨、城市交通、反向水声和超低频机械轰鸣的制作。可下载[无损母带](https://github.com/tingfeng347/windworld/releases/download/assets-v1/before-rain.flac)。

## 重建

在[仓库根目录](../../README.md)执行，结果写入 `out/before-rain/`。首次导出视频时自动获取[混音母带](https://github.com/tingfeng347/windworld/releases/download/assets-v1/before-rain.flac)。

[在线体验《雨停之前》](https://tingfeng347.github.io/windworld/before-rain.html)。运行 `python3 render.py web before-rain` 可生成本地交互版 `out/before-rain/web/index.html`。

```sh
python3 render.py still before-rain 35 227 437 700 --width 1024 --samples 2
python3 render.py movie before-rain --preview
python3 render.py movie before-rain
python3 render.py verify before-rain
```

[验证脚本](verify.py)完整解码两版视频，核对尺寸、帧率、帧数、音画时长、黑场和静默区间，并检查是否存在额外轨道或意外重复帧。AAC 的静音检查在两端各避开 40 毫秒的编码窗口。
