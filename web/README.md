# 浏览器交互场景

[首页](../README.md)提供三个在线演示。[《最后一次跃迁》](https://tingfeng347.github.io/windworld/last-jump.html)提供七个镜头和自由驾驶。[《雨停之前》](https://tingfeng347.github.io/windworld/before-rain.html)可以从五个镜头中选择机位。[Transit](https://tingfeng347.github.io/windworld/transit.html) 由 [Agent 模板](../.agents/skills/windworld/assets/film.cpp)生成，演示如何用[一段交互脚本](../.agents/skills/windworld/assets/interaction.js)改变曝光。

三个演示优先使用 [WebGPU](webgpu.js)。浏览器没有提供可用设备，或播放时设备断开，页面会尝试用 [WebGL 2](webgl.js) 继续绘制，保留镜头、视角和交互。WebGL 2 需要支持浮点颜色附件。两种方式都不可用时，在线演示才会加载 16 秒的 [WindFilm 混剪](https://github.com/tingfeng347/windworld/releases/download/assets-v1/WindFilm.webm)，并提供重试按钮。

在仓库根目录运行以下命令。

```sh
python3 render.py web
python3 render.py web last-jump
python3 render.py movie before-rain --preview --width 448 --web
```

- `web` 为全部影片生成带切换菜单的首页。从 `out/web/index.html` 进入，部署时一起复制同目录下的 `scene-*.html`。
- `web <id>` 只导出一部片，交付单文件 `out/<id>/web/index.html` 即可。影片的所有可见帧、模型、材质和脚本都在文件内。
- `movie <id> --web` 同时生成视频和独立网页。视频预览的宽度和快门采样数不会传给网页。用 `web <id> --width 1920` 可单独指定固定宽度，此时没有第二档画质。

导出 WebGPU 网页只需 Python 3.9+、CMake 3.22+ 和 C++20 编译器。浏览器需要支持 gzip 解压。若浏览器限制本地文件，可运行 `python3 -m http.server 8000 --bind 127.0.0.1 --directory out/web`，再打开 [localhost:8000](http://localhost:8000/)。线上部署使用 HTTPS。

### Windows 和 WebGL 2

四部内置影片和创作模板随仓库提供[预编译着色器](shaders/)。在 Windows 上安装 Python 和 Visual Studio 2022 的「使用 C++ 的桌面开发」工作负载（含 CMake 工具），在仓库根目录执行以下命令即可导出双后端网页。无需先编译原生影片、下载 Dawn 或安装 WSL。

```powershell
python render.py web last-jump
Start-Process .\out\last-jump\web\index.html
```

[打包器](glsl.py)检查 `WINDFILM_TINT` 指定的程序或原生构建目录中的 Tint。若其 `--format` 包含 `glsl`，就实时编译 WGSL。缺少 Tint 或 SDK 未启用 GLSL 时，打包器按 WGSL 源码、绘制入口、存储绑定和转换版本计算 SHA-256，只使用完全匹配的着色器包。浏览器优先使用 WebGPU，无法使用时尝试 WebGL 2。

新建影片或修改 WGSL 后，如果没有匹配包，请将 `WINDFILM_TINT` 指向支持 GLSL 的 Tint。普通导出无法转换时会提示原因并保留 WebGPU 单文件。发布演示要求 WebGL 2 成功。WebGL 2 会将按 16 字节对齐的 `vec3f`、`vec4f` 和由它们组成的只读存储数组映射为浮点纹理。对自然对齐的 `vec4f, vec2f, u32, u32` 顶点格式，每条记录使用两个 `RGBA32UI` 纹素，用位转换读回位置和 UV，保留法线与材质的整数位。

### 更新随项目分发的着色器

维护者可以在 Linux x86-64 使用[项目锁定的 Dawn SDK](../renderer/dawn.cmake)生成。先运行 `python3 render.py build`，再在空的 `build/shaders/` 输出目录下生成所需包（命令均在仓库根目录执行）。

```sh
WINDFILM_WRITE_GLSL=1 python3 render.py web
WINDFILM_WRITE_GLSL=1 python3 -m web.demos
```

第一条覆盖全部影片，也可指定单部影片。第二条覆盖创作模板并更新本地演示 HTML。检查日志确认没有降级，再将 `build/shaders/*.json.gz` 中的新包复制到 `web/shaders/`，随对应源码一起提交。更改转换规则或绑定约定时递增 `bundle_name` 中的版本并重新生成。每个包是按入口名索引的 gzip 压缩 JSON，只含 GLSL ES 3.0 源码及绑定信息。

## 浏览和探索

进入后自动播放全部可见镜头，跳过片尾纯黑帧并循环。系统启用“减弱动态效果”时从暂停开始。播放和暂停时都能控制视角，不显示时间轴。

| 操作 | 鼠标或键盘 | 触屏 |
| --- | --- | --- |
| 播放或暂停 | 空格或播放按钮 | 播放按钮 |
| 选择镜头 | 下方镜头菜单 | 相同 |
| 环绕 | 左键拖动 | 单指拖动 |
| 平移 | 右键拖动或 Shift + 左键 | 双指同向移动 |
| 拉近或后退 | 滚轮、触控板捏合、+ / − | 双指捏合 |
| 第一人称 | 按 F 或在「自由环绕」菜单选择「第一人称」 | 视角菜单 |
| 第一人称移动 | 拖动转头，WASD 移动，Q 降低，E 升高，Shift 加速 | 拖动转头，按住方向键移动 |
| 返回影片机位 | Esc 退出第一人称，R 复位 | 视角菜单或右上角复位按钮 |
| 逐帧查看 | 逗号后退一帧，句号前进一帧，Home 从头播放 | — |
| 隐藏和恢复界面 | H 或双击画面 | 双击画面 |
| 切换清晰度 | 左上角清晰度按钮 | 相同 |

播放时选镜头会跳到该段开头。暂停时选镜头会显示该段的代表帧，可继续拖动和逐帧查看。第一人称从眼前的机位出发，场景动画可继续播放，摄影机由用户控制。切换镜头时以新镜头的位置、方向和尺度为起点。相机可设置最低高度，未做任意模型的碰撞检测。

播放器右上角的全屏按钮会让画面和操作栏一起进入浏览器原生全屏。再次点击或按 Esc 退出。不支持原生全屏的浏览器会隐藏此按钮。

[开场封面](openings/)分别使用横屏和竖屏第 0 帧。导出时只嵌入对应影片的两张 WebP 和动效样式。更换开场镜头后，暂停在第 0 帧并隐藏控件，按原始画幅和 450 × 975 竖屏重新截取画面。新场景默认使用纯色片名页。

四部示例和 Transit 模板默认以 2K、48 FPS 播放。左上角可以独立切换 「48 FPS / 不限」和 2K / 4K / 节能。48 FPS 使用 C++ 按半帧间隔计算的镜头与动画，片长不变，逐帧键也按半帧移动。「不限」按浏览器刷新节奏在同一镜头内插值相机、光照和时间，几何与绘制指令仍沿用 48 FPS 采样。实际帧率取决于设备和刷新率。《最后一次跃迁》自由驾驶时隐藏帧率按钮。

节能档以 1600 像素宽播放，暂停且视角稳定后恢复 4096 像素宽。4K 和节能档暂停时在同一时刻采样三次，合成后只做一次辉光和输出。飞船上的重复箱形部件共用单位网格，变换和材质随实例传入。船体与光照没有变化时可复用阴影贴图。其他影片默认沿用自己的帧率与清晰度选项。

《最后一次跃迁》的视角菜单另有「自由驾驶」。W/S 推进与倒车，A/D 转向，上下方向键俯仰，X 停船，空格或按钮启动跃迁及返回土星。离开驾驶模式时回到之前的影片位置。

## 为新影片接入交互

1. 把[示例](../.agents/skills/windworld/assets/film.cpp)复制到 `films/<id>/film.cpp`。在 `describe()` 和 `render()` 中定义同一份 C++ 场景、动画和 WGSL。网页、视频共用几何、着色和后期处理。
2. 用 `gpu.camera(shot)` 绑定主视角和镜像视角。固定光源和阴影探针使用 `gpu.uniform`。相机默认占用槽位 0。网页的播放、第一人称和环绕控制由引擎提供。
3. 按需添加 `interaction.json` 定义镜头名称与边界，或添加 `interaction.js` 实现场景特有的交互。影片目录无需 HTML、浏览器绘制循环或 WebGPU 管线。

### 相机布局

C++ 的相机参数以四个连续的 `Vec4` 开头，WGSL 对应四个 `vec4f`。后续字段由影片定义。

| 字段 | xyz | w |
| --- | --- | --- |
| `eye` | 相机位置 | 水平半视场角的正切 |
| `right` | 单位右向量 | 画面高 / 宽 |
| `up` | 单位上向量 | 影片自用，例如近裁面 |
| `ahead` | 单位前向量 | 正的对焦距离，也是环绕半径 |

环绕中心为 `eye.xyz + ahead.xyz * ahead.w`。光线方向和顶点投影均应使用该相机。环绕保留影片的景深和对焦点，第一人称跳过共用的 `aperture` 虚化，以免后退后失焦。参见[相机控制](camera.js)和[雨景的反射机位](../films/before-rain/film.cpp)。

### 镜头配置

默认采用 `FilmInfo.cuts` 的可见分段。若剪辑点和编码分段不同，可以在影片目录添加如下 `interaction.json`。

```json
{
  "shots": [
    {"frame": 0, "title": "街角", "floor": 0.06, "still": 102},
    {"frame": 144, "title": "水珠", "floor": 0.04}
  ]
}
```

`frame` 从 0 开始严格递增。可选的 `still` 是本段内的代表帧，默认取中点。可选的 `floor` 是相机最低 Y 坐标，也能在顶层设置默认值。参见[雨中街道](../films/before-rain/interaction.json)。

### 可选的第一人称避障

当同一场景的手动漫游需要限制穿墙时，在影片目录里放一个 `collision.js`，定义 `createCollision()`。例如下面两段薄墙中间留出宽 2 个单位的门洞，门后有一根立柱。

```js
function createCollision() {
  return cameraSlide(({block, post}) => {
    block(-3, 0, 2, .08, 0, 3);
    block( 3, 0, 2, .08, 0, 3);
    post(1.5, -2, .3, 0, 4);
  }, .12);
}
```

[相机避障](collision.js)在导出时随该文件一起打包。所有尺寸都使用场景坐标，Y 轴向上。`cameraSlide` 的第二个参数为视点与各平面的间距，默认 0.145。可用以下三种方法声明障碍物。

| 方法 | 形状 |
| --- | --- |
| `block(x,z,hx,hz,y0,y1)` | 中心在 (x,z)，半宽 hx，半深 hz，高度从 y0 到 y1 的长方体 |
| `post(x,z,r,y0,y1)` | 外切于半径 r 圆的十二边形立柱 |
| `solid(x0,x1,z0,z1,y0,y1,planes)` | 长方体与一组半空间相交，每个平面用 `[a,b,c,d]` 表示，保留 ax + by + cz ≤ d 的部分，适用于坡道和斜屋面 |

移动时先检查整段路径，遇到障碍后沿接触面滑动。落在实体内部的旧机位可以先移出。只有第一人称手动位移使用它，影片镜头、环绕模式和反射视图不会另做碰撞。它只约束眼位，不自动读取三角网格，也不模拟重力或运动物体。各镜头使用不同布景时要分别检查世界坐标是否适用。用 `node tests/check-collision.cjs` 复核薄墙、转角、坡面、反射和旋转机位。

### 自定义交互

脚本定义 `createInteraction({keys, width, height, status})`。宽高为导出的最高像素尺寸，`keys` 是当前按下的小写键名集合，`status({zone,hud,label,disabled})` 更新区域、读数和动作按钮。返回对象各字段均可选。参见[切换曝光](../.agents/skills/windworld/assets/interaction.js)。

| 接口 | 职责 |
| --- | --- |
| `reset()` | 重新初始化交互状态 |
| `update({dt,time,frame,playing})` | 更新逻辑，时间以秒计。需要继续重绘时返回 `true`，静止时返回 `false`。使用 `frame` 同步影片动作 |
| `uniform(slot,values)` | 修改帧内 uniform 的 Float32Array 副本。同槽位的多个缓冲都会触发，独立参数宜使用自己的槽位 |
| `action()`、`help`、`touch` | 定义动作按钮、操作提示和触屏按键映射 |
| `drag(dx,dy)`、`zoom(deltaY)` | 自定义环绕模式的拖动、滚轮操作 |

有交互脚本时，导出可用 `r.interactive` 选择专用绘制分支。另设 `"explore": {"frame": 156, "title": "自由驾驶"}` 时，只有这个附加模式启用该分支和脚本，普通播放、暂停与第一人称仍使用整部影片。参见[飞船配置](../films/last-jump/interaction.json)与[驾驶逻辑](../films/last-jump/interaction.js)。

## 画质与性能

[记录后端](export.cpp)运行影片 C++，将绘制指令和资源交给[打包器](export.py)。[浏览器](runtime.js)按需解压当前和下一批帧，用同一组绘制指令重绘几何、反射、材质和调色。各档之间复用相同模型和纹理。打包器对大型索引和顶点缓冲尝试按字节位置分组，再用 gzip 压缩。节省超过 5% 时才采用分组布局，浏览器在上传 GPU 前还原原始字节。

- 宽于 2560 像素的影片默认以 2560 像素宽播放，保持影片画幅。可手动切换到母版像素尺寸。除节能档外，播放、拖动、松手都不会自动切换分辨率。
- 网页播放时每帧使用快门中心的一个样本。暂停后，同样的帧与视角始终对应同一时刻，不叠加相邻时刻的动作。离线成片仍使用原来的多样本快门和编码流程。
- 画布输出不包含音轨和字幕。实际帧率受 GPU 和场景复杂度影响。播放时钟可跳过来不及显示的帧，暂停后可用逗号、句号单独查看。
- 浏览器可以更新相机和着色参数，无法在运行中执行 C++ 重建网格。各帧需要能独立绘制，不依赖上一帧的画面。固定资源可在 `r.frames` 前初始化。暂不支持在绘制中读回计算着色器结果。

网格按字节平面压缩。索引可以存为无符号差值，连续镜头的相同几何前缀可引用同一份基础数据。解码器恢复原始字节和绘制顺序，直接切镜时只需加载对应基础块。

## 发布资源

[清单](../resources.json)把每份资源固定到一个版本，并记录文件大小、SHA-256 和音频还原后的 WAV 校验值。发布新版本时保留旧 Release，更新清单中的版本与校验值。音频为双声道 48 kHz、24 位 FLAC。发布前三份网页和混剪要在同一目录通过下方回退测试。Pages 部署会重新下载并校验这四份文件，沿用现有网址。

## 验证

要更新中英文 README 链接的三个演示，在仓库根目录运行 `python3 -m web.demos`。[生成脚本](demos.py)要求实时编译成功或命中预编译包才会替换 `assets/` 下的 HTML。部署时把 `WindFilm.webm` 放在这些页面旁边。其余影片用 `python3 render.py web <id>` 导出到 `out/`，无需将生成的 HTML 提交到仓库。

`ctest --test-dir build/native -C Release --output-on-failure` 包括无 GPU 的网页打包测试。浏览器端回归另需可用的 Chrome WebGPU、Node、Playwright 和 FFmpeg。在仓库根目录运行以下命令。

```sh
python3 render.py build
python3 render.py web
python3 render.py web last-jump
node tests/check-web.cjs last-jump
node tests/check-web.cjs --cycle
python3 render.py assets --demos
node tests/check-fallback.cjs --compare
```

不指定片名的交互检查要求四部片的独立页都已生成。检查会比较同一帧的浏览器截图与原生单样本 RGB、松手前后的截图，以及实际 GPU 纹理尺寸。循环测试使用合集页面逐片检查所有镜头。

在已设置支持 GLSL 的 `WINDFILM_TINT` 且能加载 `playwright-core` 的环境中，运行 `node tests/check-packed.cjs` 可在本机 Chrome 中核对压缩顶点与浮点数组共用的着色器，覆盖纹理末行和整数位保留。旧影片可继续沿用浮点布局。压缩布局须由影片自己提供，打包器不会自动量化顶点。

`node tests/check-fallback.cjs` 用 Chrome 和 Playwright 检查三个演示的 WebGL 2 交互及无图形设备时的混剪播放。加 `--compare` 会对照《最后一次跃迁》和《雨停之前》各个镜头的原生单样本画面，需要已构建的原生程序和 FFmpeg。可设置 `WINDFILM_SITE=https://tingfeng347.github.io/windworld/` 检查线上版本。
