# /// script
# requires-python = ">=3.12,<3.13"
# dependencies = ["numpy==2.5.5", "soundfile==0.14.0", "kokoro-onnx==0.6.1", "onnxruntime==1.32.0"]
# ///
"""Optional reconstruction of the Mandarin dry take. The mix uses the bundled dialogue.wav."""
from hashlib import sha256
from pathlib import Path
from urllib.request import urlretrieve

import onnxruntime
import soundfile
from kokoro_onnx import Kokoro

ROOT = Path(__file__).resolve().parent
URL = "https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0/"


def weights(name, digest):
    cache = ROOT / ".model"
    cache.mkdir(exist_ok=True)
    path = cache / name
    if not path.is_file():
        urlretrieve(URL + name, path)
    with path.open("rb") as stream:
        checksum = sha256()
        for block in iter(lambda: stream.read(1048576), b""):
            checksum.update(block)
    if checksum.hexdigest() != digest:
        raise ValueError("Unexpected checksum for " + name)
    return str(path)


model = weights("kokoro-v1.0.onnx", "7d5df8ecf7d4b1878015a32686053fd0eebe2bc377234608764cc0ef3636a6c5")
voices = weights("voices-v1.0.bin", "bca610b8308e8d99f32e6fe4197e7ec01679264efed0cac9140fe9c29f1fbf7d")
options = onnxruntime.SessionOptions()
options.intra_op_num_threads = 3
session = onnxruntime.InferenceSession(model, sess_options=options, providers=["CPUExecutionProvider"])
synth = Kokoro.from_session(session, voices)
# Misaki 0.9.4 ZHG2P()('它们知道，我们会来。')[0] with a breath at the comma.
text = 'tʰa→mən ꭧɨ→tau↘, wo↓mən xwei↘ lai↗.'
assert synth.tokenizer.known(text) == text
style = sum(w * synth.voices[v] for v, w in [
    ("zm_yunjian", .62), ("zm_yunyang", .25), ("zm_yunxi", .13)
])
clip, sr = synth.create(text, voice=style, speed=.91, is_phonemes=True)
soundfile.write(ROOT / "dialogue.wav", clip, sr, subtype="PCM_24")
