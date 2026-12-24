<p align="center">
  <a href="assets/windfilm.svg"><img src="assets/windfilm.gif" width="220" alt="WindWorld"></a>
</p>

<p align="center">中文 · <a href="README.en.md">English</a></p>

<p align="center"><strong>WindWorld · 面向 AI Agent 的三维创作框架</strong><br>
  描述人物、场景和动作，用同一份场景生成交互式 3D 网页、4K 视频和 360° 全景。
</p>

<p align="center">
  <a href="https://github.com/tingfeng347/windworld/actions/workflows/check.yml"><img src="https://github.com/tingfeng347/windworld/actions/workflows/check.yml/badge.svg?branch=main" alt="Build and test"></a>
  <a href="CMakeLists.txt"><img src="https://img.shields.io/badge/C%2B%2B-20-00599c?style=flat" alt="C++20"></a>
  <a href="renderer/dawn.cmake"><img src="https://img.shields.io/badge/WebGPU-Dawn-6277df?style=flat" alt="WebGPU · Dawn"></a>
</p>

<p align="center"><a href="https://tingfeng347.github.io/windworld/WindFilm.webm">观看混剪 · 16 秒</a> · <a href="https://tingfeng347.github.io/windworld/transit.html">体验 Transit · 245 KB</a> · <a href="https://github.com/tingfeng347/windworld/releases/tag/assets-v1">离线下载 · v4</a></p>

<table>
  <tr>
    <td width="50%" valign="top">
      <a href="films/last-jump/"><strong>最后一次跃迁</strong></a><br>
      <a href="https://tingfeng347.github.io/windworld/last-jump.html"><img src="films/last-jump/cover.jpg" width="100%" alt="最后一次跃迁"></a><br>
      <a href="https://tingfeng347.github.io/windworld/last-jump.html"><strong>在线体验 3D</strong> · 2.26 MB</a>
    </td>
    <td width="50%" valign="top">
      <a href="films/before-rain/"><strong>雨停之前</strong></a><br>
      <a href="https://tingfeng347.github.io/windworld/before-rain.html"><img src="assets/before-rain.jpg" width="100%" alt="雨停之前"></a><br>
      <a href="https://tingfeng347.github.io/windworld/before-rain.html"><strong>在线体验 3D</strong> · 23.53 MB</a>
    </td>
  </tr>
</table>

<p align="center">
  <strong>3D 人物建模演示 · 女职员</strong><br>
  <a href="assets/clerk-turnaround.jpg"><img src="assets/clerk-turnaround.jpg" width="100%" alt="女职员彩色 3D 模型全身四视图，身穿浅灰蓝斜襟上衣、深靛长裤和黑布鞋"></a><br>
  同一个彩色模型在 Blender 中渲染，从左到右为正面、45° 斜侧面、正侧面和背面。
</p>

## 快速开始

准备 Python 3.9+、CMake 3.22+ 和 C++20 编译器。

```sh
git clone https://github.com/tingfeng347/windworld.git
cd windworld
python3 render.py web last-jump
```

打开 `out/last-jump/web/index.html` 即可体验。视频导出还需要 FFmpeg 和 ffprobe。

## 用 Agent 创作

用支持项目技能的 Agent 打开仓库，试试这条提示词。

> 用 `$windworld` 从 Transit 模板新建一部 8 秒短片。相机掠过行星环，太阳从行星背后露出来。先给我开头、中间和结尾的三张静帧。

| 项目技能 | 什么时候用 |
| --- | --- |
| [`$windworld`](.agents/skills/windworld/SKILL.md) | 场景、动画、彩色定妆与交互网页 |
| [`$windworld-character`](.agents/skills/windworld-character/SKILL.md) | 按明确要求精细建模指定角色 |
| [`$windworld-360`](.agents/skills/windworld-360/SKILL.md) | 全景静帧、视频与离线环视预览 |

## 文档

[创作指南](docs/guide.md) · [人物建模](docs/character-modeling.md) · [网页交互](web/README.md) · [项目结构](docs/repository-layout.md)
