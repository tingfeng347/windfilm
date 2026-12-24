# 《最后一次跃迁》声音工程

在仓库根目录执行 `python3 render.py assets last-jump` 可以获取原始混音，程序会打印还原后的 WAV 路径。这里的 `mix.wav` 指本地另行制作的混音，会优先用于导出。

`mix.wav` 是成片混音，48 kHz、24 位、双声道，共 1,440,000 个采样帧。音乐和音效完全由 [score.py](score.py) 合成。开篇的三个音在进入虫洞时扩展成弦乐旋律，低音铜管、管风琴和八分音符的反复音型随航程逐渐叠加。三次点火分别对齐 10.35、10.95 和 11.55 秒。

在第 23 秒同时截断配乐、音效和混响。23.000 到 27.300 秒为数字静音，之后仅保留近讲对白和微弱的驾驶舱底噪。29.750 秒再次静音。

## 重建混音

在本目录运行以下命令。脚本内列出了 Python 及依赖版本。已有干声足够重建整条音轨。

```sh
uv run --no-project score.py
```

## 对白来源

[dialogue.wav](dialogue.wav) 保留 24 kHz 单声道干声，台词为“它们知道我们会来。”。[voice.py](voice.py) 使用 [Kokoro-82M](https://huggingface.co/hexgrad/Kokoro-82M) 的 [ONNX v1.0 权重和音色文件](https://github.com/thewh1teagle/kokoro-onnx/releases/tag/model-files-v1.0)，在本地混合 `zm_yunjian`、`zm_yunyang` 和 `zm_yunxi` 三个音色。音素序列由 [Misaki](https://github.com/hexgrad/misaki) 中文前端生成，保存在脚本中。混音另做降调、气声、停顿和空间反射处理。

仅在需要重生成干声时运行下面两条命令。首次会下载模型和音色文件至 `.model/` 并校验 SHA-256。

```sh
uv run --no-project voice.py
uv run --no-project score.py
```

## 检查

混音脚本检查声道峰值和两段静音。可另用 FFmpeg 复测响度，交付版测得综合响度 −15.4 LUFS，真峰值 −1.8 dBTP。

```sh
ffmpeg -i mix.wav -af ebur128=peak=true -f null -
```
