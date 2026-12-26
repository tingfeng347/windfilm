# 潮尺 · 香港七站潮位观测网

点开大澳，能否直接拿眼前的 3.40 米和鰂鱼涌的 3.40 米比较？《潮尺》将两条测量放回各自的时间和位置。浏览者可以从全域图飞到测站，走上栈桥看水尺，再切到同刻双尺，核对原始行并保存交接摘要。

[在线体验大澳栈桥](https://tingfeng347.github.io/windworld/chaochi.html?site=tai_o&view=walk&archive=1055) · [上手操作](../twins/chaochi/使用说明.md) · [联网行为](../twins/chaochi/NETWORK.md) · [原始记录](../twins/chaochi/data/README.md) · [Blender 与 UE](../twins/chaochi/exchange/README.md) · [Unity 工程](../twins/chaochi/unity/README.md) · [最初评审](digital-twin-review.md)

## 运行和交付

上方在线体验和[单页下载](https://github.com/tingfeng347/windworld/releases/download/assets-v1/chaochi-v1-2fb691e8fb83.html)都内含地形、七站模型和七版历史记录。在线体验直接进入 10:55 版的大澳栈桥，可点击底栏返回全域鸟瞰。单页保存到本地后可断网打开。接收新观测需要单独启动本机服务。

已解压的网页包里，双击 `index.html` 看七版历史，双击 `联网观测.cmd` 打开本机只读服务。网页本身无需安装依赖。服务使用 Python 3.9+ 标准库，只监听 127.0.0.1。关闭终端后仍能离线回看。

从源码重新构建时，准备 Python 3.9+、CMake 3.22+ 和 C++20 工具链。首次构建会按 [resources.json](../resources.json) 下载并校验 252,764 字节的地图，之后复用缓存。无需下载影片或安装第三方 Python 包。在仓库根目录任选一条执行。

```powershell
python render.py twin chaochi
python render.py twin chaochi --serve --port 8765 --no-open
python render.py twin chaochi --exchange
```

生成到 `out/chaochi`。桌面浏览器建议使用开启硬件加速的新版 Chrome 或 Edge。默认优先 WebGPU，失败时试 WebGL 2，再降级到表格和站位图。渲染参数只对当前浏览器有效。服务运行时可打开[大澳栈桥](http://127.0.0.1:8765/?site=tai_o&view=walk&archive=1040)和[下一版水尺](http://127.0.0.1:8765/?site=tai_o&view=gauge&archive=1041)。省略 `archive` 即可跟踪最新观测。机位使用 `overview`、`aerial`、`walk`、`reverse`、`gauge`，站点短名见[站点目录](../twins/chaochi/data/stations.json)。

## 带到离线环境

地图在 [assets-v1](https://github.com/tingfeng347/windworld/releases/download/assets-v1/chaochi-hongkong-cc03-9b21067e7a1e.xz) 单独管理，SHA-256 为 `9b21067e7a1ef58788d61ba3c3f1263d89e40e7eda12cc6f900f1101d57d5a7b`。源码保留坐标、归属、处理程序和七份原始观测表。

- **整包带走**　在有网的 Git 仓库依次运行下面两行。第二行仅归档当前 Git 提交和已校验的地图，未提交的修改不会进入压缩包。把 `out/chaochi-source-offline.zip` 解压到目标机器，进入 `windworld`，执行 `python render.py twin chaochi --offline`。离线机器需预装上述工具链，构建无需 Git。
- **已有源码**　只需带上地图文件。在源码根目录执行 `python render.py twin chaochi --offline --geo chaochi-hongkong-cc03-9b21067e7a1e.xz`。通过长度和摘要检查后将地图写入 `build/resources/assets-v1/chaochi-hongkong.xz`，下次可以省略 `--geo`。

```powershell
python render.py assets --chaochi
python -m twins.chaochi.package --offline-source
```

`--offline` 遇到缺失或损坏的地图会直接报错，不会尝试下载。该参数与联网服务 `--serve` 互斥。清理缓存前请保留地图或离线源码包。需要重制地图时，根据 [地理来源](../twins/chaochi/geo/sources.json) 准备版本匹配的原始数据，使用 NumPy、pyproj 执行 `python -m twins.chaochi.geo.compact`，在 `build/chaochi/hongkong.xz` 核对输出摘要。日常构建不需要这些原始数据。

## Unity、Blender 与 GLB

在离线源码目录指定已激活的内置管线 Unity 编辑器，可生成可编辑场景、预制体、资源包和 29 个机位的截图。下列命令会自动导出 GLB，并在编辑器中重新打开场景核对七站档案。已有工程请加 `--unity-out` 指定新目录。详见 [Unity 源码与操作](../twins/chaochi/unity/README.md)。

```powershell
python render.py twin chaochi --offline --unity 'D:/Unity/Editors/2022.3.62f3c1/Editor/Unity.exe'
```

`--exchange` 生成一份全域和七份本地坐标 GLB，以及原始档案、CSV、历史序列和可独立运行的导入脚本。GLB 固定在 10:40 版。若要生成可逐帧回看的原生工程，在根目录执行以下命令。第一条会替换生成目录下同名工程，手工编辑过的工程应先另存。

```powershell
$dir = (Resolve-Path out/chaochi/exchange).Path
blender -b --factory-startup --python-exit-code 1 --python "$dir/blender.py" -- $dir
blender -b --factory-startup --python-exit-code 1 --python "$dir/blender.py" -- --check-only $dir
python -m twins.chaochi.package --blend
```

`out/chaochi-viewer.zip` 和 `out/chaochi-3d.zip` 可分开发放。包内有逐文件清单，包外 `out/chaochi-sha256.txt` 可与 `Get-FileHash` 结果核对。仅需 GLB 时将打包命令的 `--blend` 换成 `--exchange`，省略 Blender 步骤。不带参数只打包网页。

## 观测规则

| 选择的版本或操作 | 鰂鱼涌 | 大澳 | 可交接结论 |
| --- | --- | --- | --- |
| 10:40 | 10:35，3.40 米 | 10:30，3.40 米 | 异时，暂停比较 |
| 在 10:40 中回看共同 10:30 | 10:30，3.38 米 | 10:30，3.40 米 | 大澳高 2 厘米 |
| 10:41 | 10:35，3.40 米 | 10:35，3.45 米 | 大澳高 5 厘米，迟到的观测补齐了同刻记录 |

时间均为香港时间。档案相隔一分钟无法说明水位在一分钟内上涨了五厘米。横澜岛在七版中均缺测，原因未知。已过期、未收录、缺测和数值零分别处理。观测时刻、公布版本和本机接收时间独立记录。同站同刻的修订保留原始行，差值以整数厘米计算。回看时裁去当时尚未发布的记录。

[香港天文台潮位](https://data.gov.hk/en-data/dataset/hk-hko-rss-latest-tidal-info/resource/6cd6b151-ccb2-4de3-8b1b-1c1ba2053b6b)采用海图基准面以上米数。香港 1980 方格网坐标用于定位，地形和楼宇经抽样及概化。网页远景为突出地势，垂直放大最高 3.25 倍。近景按米建模，站房、船只、栈桥和水面外观为示意。过期阈值 15 分钟是本项目的显示规则。波纹和云影不改变数据。没有仿真、预测、设备控制或航行、防灾判断功能。发布时保留[数据来源和使用条款](../twins/chaochi/data/sources.json)及[地理资料归属](../twins/chaochi/geo/sources.json)。

## 复验

先运行构建命令。浏览器检查使用 Node.js、`playwright-core` 和本机 Chrome，GLB 检查另需 `gltf-validator`。这些工具仅供测试。CMake 须在命令搜索路径内。

```powershell
python -m unittest discover -s tests -p 'test_*.py'
node --test tests/check-chaochi-observations.cjs tests/check-chaochi-sync.cjs
cmake --build build/chaochi/native --config Release --target check_chaochi_stations
./build/chaochi/native/bin/check_chaochi_stations.exe
node tests/check-chaochi-paths.cjs
node tests/check-chaochi-charts.cjs
node tests/check-chaochi-web.cjs --views
node tests/check-chaochi-gltf.cjs
```

以下两项访问资料发布方。第二项开两个页面等待不同的真实观测时刻，通常需五至十分钟。原文和页面状态写到 `build/chaochi/live`，截图写到同目录。网络故障用浏览器离线状态检查。

```powershell
python twins/chaochi/data/verify.py
node tests/check-chaochi-live.cjs
```

Windows 实测覆盖 49 条历史行、31 个不同有效观测、588 种双尺组合、两个图形后端各 29 个机位及无三维核对。切换页签和玻璃样式时，还检查了提交给 GPU 的水滴位置、形变和最终停靠点。

2026 年 12 月 26 日 09:20:04 和 09:25:05 分别收到 09:15 和 09:20 的观测。七站两次共 14 行与原文一致。大澳由 0.75 米变为 0.70 米，列表和水尺自动更新，另一页停在 10:40 档案。保持七站面板打开时断网，提示仍可见，读数保留。恢复连接后可回看并返回最新观测。

8 份 GLB 通过 Khronos 校验，8 份 Blender 5.2.1 工程解压重开后检查了内嵌贴图、相机和七版阶跃时间轴。Windows 上的 Unity 2022.3.62f3c1 内置管线复核了 27 个网格、30 个材质、14 张纹理、29 个机位、42 条有效记录和 7 条缺测记录。未在 UE 编辑器内实测导入。
