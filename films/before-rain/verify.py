"""Check two complete decodes, including exact frame cuts and silence."""
from array import array
from fractions import Fraction
import json
import os
from pathlib import Path
import subprocess as sp
import sys
from math import sqrt, log10

root = Path(__file__).resolve().parent
out = root.parents[1] / 'out' / root.name


def probe(path):
    return json.loads(sp.check_output([
        'ffprobe', '-v', 'error', '-show_format', '-show_streams',
        '-of', 'json', path]))


def decode(path, *args):
    video='0:v:0' in args
    cmd=['ffmpeg', '-nostdin', '-xerror', '-v', 'error']
    if video and sys.platform == 'darwin':
        try:
            return sp.check_output([*cmd,'-hwaccel','videotoolbox','-i',path,*args,'-'])
        except sp.CalledProcessError:
            pass
    return sp.check_output([*cmd, '-i', path, *args, '-'])


def check_audio(path, pcm=False):
    data = array('f', decode(path, '-map', '0:a:0', '-f', 'f32le'))

    def section(start, end):
        return data[round(start*96000):round(end*96000)]

    assert 30*96000 <= len(data) < 30*96000 + 4096, len(data)
    a, b = (7.45, 11) if pcm else (7.49, 10.96)
    if pcm:
        assert len(data) == 30*96000
        assert not any(section(a, b))
    assert max(map(abs,section(a,b))) < 1e-5

    def level(start, end):
        vals = section(start, end)
        return round(20*log10(max(1.e-9, sqrt(sum(x*x for x in vals)/len(vals)))), 2)

    parts = [(0,6), (6,7.4), (a,b), (11,17), (17,24), (24,27.2), (27.2,29.58), (29.58,30)]
    rms = [level(*part) for part in parts]
    assert min(rms[:2]+rms[3:]) > -60, rms
    return {'rms_dbfs':{f'{a}-{b}':v for (a,b),v in zip(parts,rms)},
            'silent_section':[a,b]}


def check_video(name, width, height, codec):
    path = out / name
    metadata = probe(path)
    assert len(metadata['streams']) == 2
    streams = {v['codec_type']:v for v in metadata['streams']}
    video, audio = streams['video'], streams['audio']
    assert float(metadata['format']['duration']) == 30
    assert (video['width'], video['height'], video['codec_name']) == (width,height,codec)
    assert Fraction(video['avg_frame_rate'])==Fraction(video['r_frame_rate'])==24
    assert int(video['nb_frames'])==720
    assert float(video['duration']) == float(audio['duration']) == 30
    assert audio['sample_rate']=='48000' and audio['channels']==2
    assert video['color_space']=='bt709'
    # Decode all frames without adapting the frame rate or dropping duplicates.
    data = decode(path,'-map','0:v:0','-vf','scale=256:144:flags=area,format=gray',
                  '-fps_mode','passthrough','-f','rawvideo')
    size=256*144
    assert len(data)==720*size
    f=[data[i:i+size] for i in range(0,len(data),size)]
    assert min(map(max,f[:710]))>32, 'unexpected dark frame'
    assert max(map(max,f[710:]))<=4, 'expected a clean black tail'
    assert all(f[i]!=f[i-1] for i in range(1,710)), 'duplicate frame'
    return {'file':name, 'bytes':path.stat().st_size, 'video':codec, 'resolution':[width,height],
            'frames':720, 'fps':24, 'seconds':30, 'aspect':'16:9', 'color':'BT.709',
            'black_frames':[710,719], 'audio':'AAC 48 kHz stereo', 'subtitle':None,
            **check_audio(path)}


if __name__=='__main__':
    preview = '--preview' in sys.argv
    target = 'preview.json' if preview else 'checks.json'
    if preview:
        v=probe(out/'preview.mp4')['streams'][0]
        assert abs(v['height']-v['width']*9/16)<=1
        jobs=[('preview.mp4',v['width'],v['height'],'h264')]
    else:
        jobs=[('雨停之前.mp4',1920,1080,'h264'),('雨停之前-4K.mp4',3840,2160,'hevc')]
    report={'uncompressed_mix':check_audio(Path(os.environ.get('WINDFILM_MIX', root/'audio/mix.wav')), True),
            'files':[check_video(*job) for job in jobs]}
    text=json.dumps(report,indent=2,ensure_ascii=False)
    (out/target).write_text(text+'\n', encoding='utf-8')
    print(text)
