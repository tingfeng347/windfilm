"""Cast and direct the final line locally. No reference audio or voice cloning."""
from pathlib import Path
import sys
import numpy as np
import soundfile as sf
import mlx.core as mx
from huggingface_hub import snapshot_download
from mlx_audio.tts.utils import load_model

here = Path(__file__).resolve().parent
tts = load_model(snapshot_download(
    "mlx-community/Qwen3-TTS-12Hz-1.7B-CustomVoice-4bit",
    revision="f35faf19b0cc2160865af64ecf0f22f83d335135",ignore_patterns=["*.md"]))
takes = [
    (617, "好了，又是新的一天。","老人用温暖、低沉略带沙哑的气声，带点疲倦地微笑着轻声自言自语。普通话。前两个字后停顿一下。"),
    (7077,"好了，又是新的一天。","用年迈男声，平静地用标准普通话轻轻说话，松了一口气，语气很温柔，像在哄小孙子起床。"),
    (1175,"好了，又是新的一天。","老人沉稳温和的普通话，发声位置靠后，嗓音低且厚实。放松自然地说，像和老朋友轻声闲聊，带着淡淡的笑意和感慨。"),
    (2231,"好了，又是新的一天。","老人沙哑、饱经风霜的声音。面前是整个城市。低声耳语，感慨中带着淡淡的忧伤。轻声说普通话。"),
    (9923,"好了，又是新的一天。","年老的修理工对着对讲机轻轻报告，像是刚修好一个机器，温柔平实，带着一点久违的笑意。低沉的男声，标准普通话。"),
    (1579,"唉……","年迈的老人疲倦地长长叹了一口气，轻轻呼气，气声。"),
    (4080,"唉。","年迈男声，非常轻，感慨地呼出一口气，微微沙哑。"),
    (823,"唉……","老人轻轻松了一口气，气声叹息，语气极轻。"),
]
def take(i):
    seed, line, direction = takes[i]
    mx.random.seed(seed)
    buffers = []
    for part in tts.generate(text=line,voice="Uncle_Fu",lang_code="Chinese",instruct=direction,
                             temperature=.65,top_p=.89,max_tokens=100,verbose=False):
        sr=part.sample_rate
        buffers.append(np.asarray(part.audio,dtype=np.float32).reshape(-1))
    x=np.concatenate(buffers)
    active=np.flatnonzero(abs(x)>np.max(abs(x))*.012)
    x=x[max(0,active[0]-int(.09*sr)):active[-1]+int(.16*sr)]
    folder=here.parents[2]/"build"/here.parent.name/"takes"
    folder.mkdir(exist_ok=True,parents=True)
    print(i, line, round(len(x)/sr,3),flush=True)
    sf.write(folder/f"{i}.wav",x,sr,subtype="PCM_24")
    mx.clear_cache()

for i in (map(int,sys.argv[1:]) if len(sys.argv)>1 else range(len(takes))):
    take(i)
