"""Check the rendered deliverables using only the Python standard library and FFmpeg."""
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
        'ffprobe', '-loglevel', 'error', '-show_format', '-show_streams',
        '-of', 'json', path]))


def decode(path, *args):
    return sp.check_output(['ffmpeg', '-nostdin', '-xerror', '-v', 'error',
                            '-i', path, *args, '-'])


def check_audio(path, pcm=False):
    data = array('f', decode(path, '-map', '0:a:0', '-f', 'f32le'))
    def section(start, end):
        return data[round(start*96000):round(end*96000)]
    assert 30*96000 <= len(data) < 30*96000 + 4096, len(data)
    if pcm:
        assert len(data) == 30*96000
        assert not any(section(23,27.3)) and not any(section(29.75,30))
    else:
        # Allow the short overlap window of the AAC filterbank.
        assert max(map(abs,section(23.035,27.26))) < 1e-5
        assert max(map(abs,section(29.80,30))) < 1e-5
    def level(a,b):
        vals = section(a,b)
        return round(20*log10(max(1.e-9,sqrt(sum(x*x for x in vals)/len(vals)))),2)
    rms = [level(a,b) for a,b in [(0,5),(5,10),(10,15),(15,23),(23.04,27.25),(27.4,29.5)]]
    assert all(v>-45 for v in rms[:4]) and -45<rms[-1]<-8
    return rms


def check_video(name,width,height,codec):
    path = out / name
    metadata = probe(path)
    assert len(metadata['streams'])==3
    streams = {v['codec_type']:v for v in metadata['streams']}
    video, audio, captions = [streams[k] for k in ('video','audio','subtitle')]
    assert float(metadata['format']['duration']) == 30
    assert (video['width'],video['height'],video['codec_name'])==(width,height,codec)
    assert Fraction(video['avg_frame_rate'])==24 and int(video['nb_frames'])==720
    assert float(video['duration']) == float(audio['duration']) == 30
    assert audio['sample_rate']=='48000' and audio['channels']==2
    assert captions['codec_name']=='mov_text' and not captions['disposition']['default']
    assert captions['tags']['language']=='zho' and not captions['disposition']['forced']
    text = decode(path,'-map','0:s:0','-f','srt').decode('utf-8').strip().replace('\r\n','\n')
    assert text == (root/'zh.srt').read_text(encoding='utf-8').strip()
    # Fully decode, without dropping/repeating frames. Check for a stray
    # blackout, duplicated frames and a clean 6-frame black tail.
    data = decode(path, '-map','0:v:0','-vf','scale=256:135:flags=area,format=gray',
                  '-fps_mode','passthrough','-f','rawvideo')
    size=256*135
    assert len(data)==720*size
    frames=[data[i:i+size] for i in range(0,len(data),size)]
    assert min(map(max,frames[:714]))>64
    assert max(map(max,frames[714:]))<=4
    assert all(frames[i]!=frames[i-1] for i in range(1,714))
    return {'file':name,'bytes':path.stat().st_size,'video':codec,'resolution':[width,height],
            'frames':720,'fps':24,'seconds':30,'last_six_frames':'black',
            'audio':'AAC 48 kHz stereo','subtitle':'zho / off','rms_dbfs':check_audio(path)}


if __name__=='__main__':
    preview = '--preview' in sys.argv
    target = 'preview.json' if preview else 'checks.json'
    if preview:
        v=probe(out/'preview.mp4')['streams'][0]
        assert abs(v['height']-v['width']*135/256)<=1
        jobs=[('preview.mp4',v['width'],v['height'],'h264')]
    else:
        jobs=[('最后一次跃迁.mp4',2048,1080,'h264'),('最后一次跃迁-4K.mp4',4096,2160,'hevc')]
    report={'mix_rms_dbfs':check_audio(Path(os.environ.get('WINDFILM_MIX', root/'audio/mix.wav')), True),
            'files':[check_video(*job) for job in jobs]}
    text=json.dumps(report,indent=2,ensure_ascii=False)
    (out/target).write_text(text+'\n', encoding='utf-8')
    print(text)
