# 《日出维修员》声音工程

在仓库根目录执行 `python3 render.py assets sunrise-mechanic` 可以获取原始混音，程序会打印还原后的 WAV 路径。这里的 `mix.wav` 指本地另行制作的混音，会优先用于导出。

[完整混音](https://github.com/tingfeng347/windworld/releases/download/assets-v1/sunrise-mechanic.flac) 是一条 30 秒、48 kHz、24 位立体声 WAV。剪辑时把下面三条轨道从第 0 帧起对齐，保留各自原始音量并相加，就能还原混音。仓库保留干声，母带随资源包发布。要生成这三条分轨，可按下方命令重建混音。

| 分轨 | 内容 |
| --- | --- |
| 音乐 `stems/music.wav` | 原创配乐《交班》，钢琴和低弦 |
| 音效 `stems/effects.wav` | 城市、鸟鸣、列车、风、电流、棘轮、箱门、核心、开关和传动机构 |
| 人声 `stems/voice.wav` | 老人的叹息、无线电开合声和最后一句话 |

## 配乐

[乐谱和合成器](score.py)把每个音的时间、音高、力度与延音分别写进程序。四音动机 A–E–F♯–D 在开头出现，熄灯后把高音让给维修声，重新点亮时再回到钢琴。低弦通过不同弓压、音准漂移与独立揉弦合成。钢琴将多根琴弦和琴槌的物理近似与[离线钢琴声部](keys.mm)混合。后者调用 macOS 自带的 General MIDI 钢琴，音色库没有打包进工程。

[音效](foley.py)用噪声滤波、非整数比共振和随时间变化的振荡器制作。两次闪烁各有断电声和重新接通的电流声。最后一次熄灯留下风声和远处的一声鸟鸣。片尾切到舱外时，机械声在 27 秒前收净。[声场](sound.py)和[混音自动化](mix.py)包含声像、早期反射、混响和联动限幅。

## 人声与字幕

[叹气干声](sigh.wav)和[对白干声](dialogue.wav)在本机用 [Qwen3-TTS CustomVoice 的 MLX 4-bit 版本](https://huggingface.co/mlx-community/Qwen3-TTS-12Hz-1.7B-CustomVoice-4bit)生成，采用模型自带的 `Uncle_Fu` 音色。未提供真人录音进行克隆。[配音脚本](voice.py)保存了模型修订号、台词、表演提示和随机种子。对白取第 0 条，叹气取第 6 条，编号从 0 开始。

[对白剪辑](radio.py)缩短逗号处的停顿，略微加快语速，混合近讲声和带宽受限的接收机声，再加首尾开关声。全片只有一句对白，见[简体中文字幕](../zh.srt)。如换成新录音，按新音节位置调整 `shorten()` 中的切点和字幕时间。

## 重建

正常渲染自动获取[无损混音](https://github.com/tingfeng347/windworld/releases/download/assets-v1/sunrise-mechanic.flac)。以下命令从仓库根目录执行，仅用于重新制作声音，**会替换工作区的混音母带**。需要 uv 和 FFmpeg，Python 依赖版本写在 [mix.py](mix.py) 开头。

```sh
uv run --no-project --script films/sunrise-mechanic/audio/mix.py --stems
```

Windows 和 Linux 直接使用程序合成的钢琴声部。macOS 默认还会加入系统 General MIDI 钢琴，需要 Apple 命令行开发工具和系统音色库。在 macOS 上加 `--synth-piano` 可以试听其他系统采用的合成方式。两种重混的钢琴音色会有差异，仓库自带的母带在所有系统上相同。

如果 `build/sunrise-mechanic/sound/` 中已有预混文件，可以只调整平衡和限幅。下列第二条命令会复用与当前源码和参数匹配的画面片段，重新加入音轨和字幕。

```sh
uv run --no-project --script films/sunrise-mechanic/audio/mix.py --cached --stems
python3 render.py movie sunrise-mechanic --resume
```

## 可选的重新配音

原始叹气和对白都已随仓库提供。以下命令仅供使用 MLX 的 Apple 芯片 Mac 重新选角，会下载模型。请在当前音频目录 `films/sunrise-mechanic/audio/` 执行。新录音位于仓库的 `build/sunrise-mechanic/takes/`，原始录音保持不变。

```sh
uv venv --python 3.12 .venv
uv pip install --python .venv/bin/python -r requirements-voice.txt
.venv/bin/python -B voice.py 0 6
```
