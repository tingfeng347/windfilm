# 潮尺 · Unity 七站档案

这是 WindWorld《潮尺》的离线原生 Unity 工程说明。包含可编辑场景、预制体、模型、材质、着色器、摄像机、C# 源码和香港天文台七个历史版本。工程以米为单位，站房与栈桥为示意，历史观测按档案切换。不进行仿真、预测或设备控制。

## 从仓库生成工程

在 WindWorld 根目录执行下列命令。准备好 Python 3.9+、CMake 3.22+、C++20 编译器和已激活的 Unity 编辑器。第一次可联网单独缓存地图，也可跳过第一行，在第二行追加 `--geo 本地地图.xz`。离线模式下构建器不下载数据。Unity 的授权需在本机预先完成。

```powershell
python render.py assets --chaochi
python render.py twin chaochi --offline --unity 'D:/Unity/Editors/2022.3.62f3c1/Editor/Unity.exe'
```

构建器生成 Web 版和 GLB，校验全域模型与档案，然后分两次启动编辑器，创建场景并重新打开验收。成功后才发布到 `out/Chaochi-Unity`。已有工程不会被替换。可用 `--unity-out 'D:/Projects/Chaochi 2'` 指定新目录。日志在 `build/chaochi/unity`。工程根目录的 `Verification/Views` 保存机位截图，`Chaochi.unitypackage` 可单独分发。

仓库中的 `twins/chaochi/unity/template` 存放编辑器、运行时、着色器、资源标识和内置模块清单。应打开生成的工程。模板本身没有生成的网格和场景。

## 直接打开

本机验证使用 Windows 11、Unity 2022.3.62f3c1、内置渲染管线和 Direct3D 11。不需要安装外部 glTF 插件。中文使用系统字体，Windows 首选微软雅黑。其他编辑器版本、操作系统、URP 和 HDRP 未验证。

- 完整工程解压到可写目录。在 Unity Hub 中选择“打开”，定位到同时含 `Assets`、`Packages`、`ProjectSettings` 的文件夹。首次打开会导入模型和着色器。
- 进入菜单 **Chaochi → 打开潮尺场景**，或在项目面板中双击 `Assets/Chaochi/Chaochi.unity`。点击播放，切到游戏视图。第一次从大澳测站上空开始，默认档案为 2025 年 9 月 24 日 10:40，全部时刻以香港时间 UTC+8 表示。
- 已有内置管线工程时，可在副本中打开“资源 → 导入资源包 → 自定义资源包”，选择 `Chaochi.unitypackage` 并完整导入。导入前检查目标工程有没有同名的 `Assets/Chaochi`。如果已有本地编辑，请保留副本以免覆盖。单独的资源包不带全域 GLB 和项目设置，运行不需要 GLB。
- 若只需模型，可以使用 `Generated/Meshes`、`Generated/Materials`、`Generated/Textures`。整套预制体 `Chaochi.prefab` 自带主相机和日光。放入已有场景时避免重复启用主相机和日光。保持根变换为单位变换，先在空场景中确认效果。

## 怎样看

| 操作 | 结果 |
| --- | --- |
| 点击或拖动底栏，或按 1 至 5 | 全域鸟瞰、测站上空、栈桥漫游、临水回望和水尺近景 |
| 左下点击站名，或按 ↑ ↓ | 切换测站。全域图也能直接点站名进入 |
| 右上点击档案，或按 ← → | 在七版记录之间切换。档案时间与站内观测时间分开显示 |
| 右上调节图标 | 玻璃不透明度、水面倒影、减弱控件动效 |
| H 或 Esc | H 隐藏或恢复控件，Esc 收起菜单 |

在层级窗口选中根节点 `Chaochi`，检查器内有测站、机位、档案的下拉选择和“定位原始表”。编辑状态下切换会修改场景中的相机和高度。仅预览时使用播放模式。点“定位镜头”可在场景视图中靠近当前机位。游戏视图按实际相机取景。

## 一分钟验收

1. 选大澳，按 5。在 10:40 档案中，水尺、读数牌和左下角均应指向 10:30 的 3.40 米。
2. 按一次 →。档案为 10:41，观测为 10:35，读数为 3.45 米。水位相对海图基准面抬高 0.05 米。按 ← 回看旧版，不能泄露新版值。
3. 按 ↓ 切至横澜岛。七版都显示缺测，缺测原因未知。此站没有观测水面、刻度尺或水位线。仍然可见的海面属于示意背景。
4. 按 1 核查各站的观测时间。只有同刻且有数的观测适合直接比较。回到近景，在检查器中定位表格，核对 CSV 文件和原始行。

## 原生内容与边界

全域有 29 个机位，包含一台全域参考相机和每站四台参考相机。运行时由唯一的 `Main Camera` 使用所选机位。参考相机默认停用。全域使用香港 1980 方格网，原点为东 832000 米、北 824000 米。Unity 采用 +X 向东、+Y 向上、+Z 向北。进入某站时整体平移原点，局部水尺刻度保持稳定。

- `ChaochiReplay.cs` 按站点 ID 和档案索引驱动状态。调用 `Select(5, 4, 3)` 会切至大澳、水尺近景、10:41 档案。三个索引均从零开始。可通过 `SelectionChanged` 同步其他显示界面，用 `Record` 读取档案、观测、状态、原始值与行号。先判断 `Missing` 再读取 `Height`。
- `Level_<id>` 的局部 Y 为测站读数，浮船、指示线、读数牌和近景机位随之移动。`Reading_<id>` 的贴图包含七行。贴图切换使用材质属性块。水面细波和倒影是光学表现，不修改观测量，也不代表真实天气。机位按预设切换。
- `Archive/observations.csv` 含 49 行绑定。原始表、校验值与来源见 工程内的 `Archive/data/README.md`、`Archive/geo/sources.json` 和 `Archive/data/archive.json`。潮位由香港特别行政区政府香港天文台经 DATA.GOV.HK 提供，站点位置来自 CSDI，地形与楼宇资料由地政总署提供。另含 Mapzen Terrain Tiles、美国地质调查局 SRTM / GMTED2010 和 NOAA ETOPO1。资料及副本的知识产权归各权利人所有，请保留归属并查阅原始条款。
- 在完整工程中，可通过 **Chaochi → 从全域 GLB 重建到新目录** 选择工程根目录下的 `Source/chaochi.glb`。导入器核对该版模型摘要、七份 CSV 和行键，在新的 Rebuilt 目录中生成场景、材质与预制体。它只处理本版配套资料。改用新档案需要重新生成读数图集、模型与绑定并复核，单独替换表格不会改变已保存的场景。
- 使用内置渲染管线的玻璃材质和水面效果已单独适配。Unity 版提供离线档案、快捷键、机位和显示设置。完整的联网接收、趋势对照、交接、网页连续飞行和全部面板仍由 WindWorld 版提供。没有后台联网或数据写回。

## 批处理复验

关闭该工程的编辑器实例。在完整工程根目录打开 PowerShell 7，按需替换编辑器路径。复验脚本会重新打开工程，检查网格、材质、贴图、29 个机位、七站的全部档案和原始行，并将无界面渲染图写入 `Verification`。

```powershell
$editor = 'D:/Unity/Editors/2022.3.62f3c1/Editor/Unity.exe'
$project = (Get-Location).Path
$log = Join-Path $project 'Chaochi-check.log'
$arguments = @('-batchmode', '-quit', '-projectPath', ('"' + $project + '"'), '-logFile', ('"' + $log + '"'), '-executeMethod', 'Chaochi.Editor.ChaochiVerification.Capture')
$process = Start-Process -FilePath $editor -ArgumentList $arguments -WindowStyle Hidden -Wait -PassThru
Select-String -LiteralPath $log -SimpleMatch 'CHAOCHI_'
$process.ExitCode
```

仅用于资料核对和教学。不能用于航行、工程或防灾决策。
