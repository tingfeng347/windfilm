# 《潮尺》三维交换包

先打开 `tai_o.blend`，选择相机 `Close_tai_o`，在第 3 帧和第 4 帧之间切换。大澳读数牌从 10:30 的 3.40 米切换到 10:35 的 3.45 米。这两个观测分别来自 2025 年 9 月 24 日的 10:40 和 10:41 档案。所有时刻均为香港时间（UTC+08:00）。选择 `wag.blend` 的水尺近景可核对缺测。

## 文件与范围

- `chaochi.glb` 含区域地形、建筑、七站、全景相机及各站的四个机位。单站 `<id>.glb` 使用本地原点，保留同一份地形与楼宇的附近图块。每块约 2 公里见方，按中心点距测站不超过 6.5 公里选取。图块内高程不变，不附带邻站的读数或水位。材质、中文站牌、观测时间和读数贴图嵌在文件内。
- 每个 GLB 固定在 10:40 版。Blender 工程使用随包原始档案，时间轴第 1 到 7 帧依次对应 10:34、10:35、10:40、10:41、10:44、10:49、10:55。帧号代表档案顺序，两帧之间保持前一版。切换不执行预测、物理仿真或站点间插值。
- 站号依次为鰂鱼涌 `qby`、石壁 `sp`、尖鼻咀 `tsim`、大庙湾 `tai_miu`、大埔滘 `tai_po`、大澳 `tai_o`、横澜岛 `wag`。这些短 ID 仅供本项目使用。横澜岛在七版中均缺测，原因未知。这里保留缺测牌，省略水尺、观测水面和水位线。
- 站点位置和原始潮位可追溯。站房、栈桥、船只、水面外观均为示意。背景海面没有潮位含义，区域高程不用于与水尺对照。Blender 中楼宇的窗带为装饰材质，不能用于判断实际层数。只用于资料核对和教学，不提供航行、工程或防灾决策依据。

## Blender 5.2

直接打开同名 `.blend`。时间轴用左右方向键逐帧选择。四个相机前缀 `Aerial`、`Walk`、`Reverse`、`Close` 分别对应测站上空、栈桥、临水回望、水尺近景。可在大纲视图选中相机并按 Ctrl + 小键盘 0 设为活动相机。区域全景另有 `Overview`。若无小键盘，在场景属性的相机字段中选择。打开时使用材质预览，按 F12 可用 Cycles 以 16 采样和降噪渲染当前机位。蓝天、阳光、薄雾与水面反光为美术表现，细波仅改变材质法线，不改变测站水位。文件无须运行驱动脚本或安装字体。

仅有 GLB 时，在 Blender 的“文件 → 导入 → glTF 2.0”中打开静态版。如需从交换包生成带七版回看的工程，在 PowerShell 7 中进入交换包目录，运行

```powershell
& 'C:/Program Files/Blender Foundation/Blender 5.2/blender.exe' -b --factory-startup -t 4 --python-exit-code 1 --python ./blender.py -- .
```

末尾追加 `tai_o wag` 可只生成这两站。该命令会更新同名工程，编辑前请另存副本。每个工程保存后会自动重开，对照 GLB 摘要、内嵌贴图和相机，在每版后半帧检查时间、水位与读数牌。仅做复核时，把末尾的 `-- .` 改成 `-- --check-only .`。原始读数、场景清单与说明亦可在 Blender 文本编辑器中查看。

## Unreal Engine

启用 Interchange Framework 和 Interchange Editor。在带有光照的空关卡中使用 **File → Import Into Level** 选择 GLB。采用默认场景导入管线，平移和旋转偏移为零，统一缩放为 1。启用静态网格、材质和贴图导入，**Vertex Color Import Option** 选 **Replace**。保留对象层级，若管线提供 **Combine Static Meshes**，将它关闭。不同版本可用的选项有差异，参见 Epic 的[场景导入说明](https://dev.epicgames.com/documentation/en-us/unreal-engine/importing-assets-using-interchange-in-unreal-engine)和[选项说明](https://dev.epicgames.com/documentation/unreal-engine/interchange-import-reference-in-unreal-engine)。

先用大澳单站验尺。水尺刻度每米在 UE 中对应 100 厘米，10:40 版的 `Level_tai_o` 在测站局部原点上方 340 厘米。若导入后材质呈白色，确认保留顶点色，并将材质的 Vertex Color RGB 与基色相乘。站名牌及读数牌使用内嵌贴图。UE 版本和项目设置会影响相机、自定义属性和材质的转换。本包提供场景交换文件，不含编译后的 UE 工程。

[UE DataTable](https://dev.epicgames.com/documentation/en-us/unreal-engine/data-driven-gameplay-elements-in-unreal-engine) 可选用 `observations.csv`。创建行结构，`SourceLine` 用整数，`StationId`、`ArchiveAt`、`ObservedAt`、`HeightText`、`Status`、`ArchiveCsv` 用字符串。首列 `Name` 为行键，例如 `tai_o_1040`。先判断 `Status`，只有 `observed` 才可转换 `HeightText`。缺测保留原始破折号。GLB 导入不会自动绑定数据表，使用蓝图切版时将 `Level_<id>` 相对高度设为读数米值乘 100，读数牌材质的 V 坐标增加（目标帧号 − 3）÷ 7，保持离散变化。对照两站前必须同时核对观测日期和时刻。

## 坐标、归属与核查

`manifest.json` 保存机位、站点变换及档案版本。glTF 使用米，+Y 向上，+X 朝东，−Z 朝北。区域原点为 EPSG:2326 东 832000 米、北 824000 米。局部站点先绕 +Y 旋转 yaw 弧度，再平移 (x, 0, z)。站点 Y=0 为海图基准面。局部近景相机 eye 与 target 的 Y 值均增加该版水位减 3.40 米，缺测使用固定机位。

潮位资料来自香港特别行政区政府香港天文台和 DATA.GOV.HK，站位来自香港特别行政区政府和 CSDI Portal 的 TIDE 图层，香港地形与楼宇资料由香港特别行政区政府地政总署提供。上述资料及其副本的知识产权归香港特别行政区政府及有关机构所有。北侧远景地形另参考 Mapzen Terrain Tiles（SRTM / GMTED2010，U.S. Geological Survey，ETOPO1，NOAA）。分发时请保留来源、归属和条款。详见 [data/README.md](data/README.md)、[geo/sources.json](geo/sources.json) 和 [history.json](history.json)。每条观测均记录原始站名、原始行号、采样时刻、读数字符串及可空的米值，每版另有档案版本时间、接收时间、源文件 URL 和 SHA-256。
