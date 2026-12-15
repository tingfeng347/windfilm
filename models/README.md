# 跨影片复用程序化模型

只有一部影片使用的几何和着色器可以留在该片的 `scene/` 和 `shaders/`。多部影片共用一个模型时，在这里放一份定义。没有 `models.json` 的影片沿用原来的构建方式。

## 最小用法

以一盏灯为例。在要使用它的 `films/<片名>/models.json` 中写入 `["props/lamp"]`。在 `models/props/lamp/model.json` 中声明单位、方向、几何入口和挂点。

```json
{
  "id": "lamp",
  "version": 1,
  "unit": "meter",
  "up": "+Y",
  "forward": "-Z",
  "source": "lamp.hpp",
  "anchors": {"Grip": [0, 0.2, 0]},
  "slots": ["Shade"],
  "materials": ["shade.json"]
}
```

同一目录下的 `shade.json` 可以只包含颜色常量和材质槽。

```json
{"slots": ["Shade"], "colors": {"Gold": [1, 0.65, 0.15]}}
```

在 `lamp.hpp` 里用 [mesh.hpp](../renderer/mesh.hpp) 的几何函数添加零件。生成的头文件会先声明挂点和材质槽，再包含这个入口。

```cpp
#pragma once
#include "mesh.hpp"
namespace windfilm::assets::lamp {
inline void draw() {
    box(Grip, {0.16f, 0.12f, 0.16f}, Shade);
}
}
```

在影片的 `film.cpp` 中引入 `#include "model.hpp"` 和 `#include "windfilm_assets.hpp"`。以下片段放在 `windfilm::render(Renderer& r)` 内，着色器列表换成本片使用的文件名。

```cpp
assets::lamp::draw();
auto lamp = Model::bake(r.gpu, 1);
r.gpu.load(std::filesystem::path(FILM_FOLDER) / "shaders",
           {"common", "surface"}, assets::shader());
```

由影片负责绘制上传后的 `lamp`。材质槽按模型内的声明顺序从 0 编号。着色器可使用 `lamp_Shade`、`lamp_Gold` 和 `lamp_Grip`。同一网格混用多个模型时，由影片映射各自的材质编号。

## 依赖和续渲

- 目录键使用 `类别/模型名`。两段都以小写字母开头，可包含小写字母、数字和分隔单词的连字符。`id` 与末级目录同名，在一部影片引用的所有模型中唯一。生成 C++ 命名空间和 WGSL 前缀时，连字符转为下划线。避免使用 C++ 关键字和 `shader`。
- `version` 是正整数。锚点和颜色都是三维向量。材质槽、锚点、配色名称以英文字母开头，只用英文字母和数字，在模型内互不重名。各材质的槽合起来须恰好覆盖模型的 `slots`。
- 用 `"dependencies": ["props/base"]` 引用其他模型。依赖按声明顺序先于使用方加载，同一模型只展开一次。循环、缺失资源和越界路径会中止构建。
- 在模型定义的 `files` 数组列出辅助头文件和其他数据。在材质定义中可用 `shader` 指向一个 WGSL 文件，用 `textures` 数组列出贴图。资源路径相对于模型目录。贴图的读取、上传和绑定由影片代码负责。
- 原生程序和网页录制器分别在构建目录生成 `windfilm_assets.hpp`。`--resume` 将模型清单及其直接和间接依赖计入该片画面的缓存校验。代码动态读取的资源需要显式列出。改动任何一项会使该片原有的画面分段失效。未引用的模型、混音和字幕不影响画面缓存。

[测试](../tests/test_models.py) 在临时目录中构建模型和网页录制器，可以用 `python3 -m unittest discover -s tests -p test_models.py` 单独运行。
