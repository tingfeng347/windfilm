"""End-to-end checks of the actual exports. Needs Python 3, ffprobe and FFmpeg."""
from array import array
from fractions import Fraction
import hashlib
import json
import math
from pathlib import Path
import re
import subprocess as sp
import sys

ROOT = Path(__file__).resolve().parent
OUT = ROOT.parents[1] / 'out' / ROOT.name
WORDS = '好了，又是新的一天。'
TITLE = '日出维修员'
FRAMES = 720
FPS = 24
SR = 48000


def digest(path):
    h=hashlib.sha256()
    with path.open('rb') as stream:
        for block in iter(lambda: stream.read(1<<20), b''):
            h.update(block)
    return h.hexdigest()


def probe(path, *extra):
    return json.loads(sp.check_output(['ffprobe','-v','error','-of','json',*extra,path]))


def decode(path,*options):
    return sp.check_output(['ffmpeg','-nostdin','-xerror','-v','error','-threads','4','-i',path,*options,'-'])


def pcm(path):
    return array('f',decode(path,'-map','0:a:0','-f','f32le'))


def level(x):
    return round(10*math.log10(max(1.e-18,sum(v*v for v in x)/len(x))),2)


def window(x,a,b):
    return x[round(a*SR*2):round(b*SR*2)]


def meter(path):
    raw=sp.run(['ffmpeg','-hide_banner','-nostdin','-nostats','-i',path,'-map','0:a:0',
                '-af','ebur128=peak=true:framelog=verbose','-f','null','-'],capture_output=True,text=True,check=True)
    text=raw.stderr
    integrated=float(re.findall(r'\bI:\s+(-?[.\d]+) LUFS', text)[-1])
    true_peak=float(re.findall(r'Peak:\s+(-?[.\d]+) dBFS', text)[-1])
    spread=float(re.findall(r'LRA:\s+(-?[.\d]+) LU', text)[-1])
    assert -20 < integrated < -13 and true_peak<=-1, (integrated,true_peak)
    return {'integrated_LUFS':integrated,'true_peak_dBTP':true_peak,'LRA_LU':spread}


def check_mix(path, master=None):
    x=pcm(path)
    if master is None:
        assert len(x)==30*2*SR
        assert not any(window(x,29.995,30))
    else:
        assert len(master)<=len(x)<len(master)+4096, len(x)
    sections=[(0,6),(6,10),(10,16),(16,22),(22,27),(27,30)]
    values={f'{a}-{b}':level(window(x,a,b)) for a,b in sections}
    assert all(-42<v<-9 for v in values.values()),values
    for a,b in [(11.86,12.27),(27.17,27.94),(28.21,29.62)]:
        assert level(window(x,a,b))>-35
    report={**meter(path),'section_RMS_dBFS':values}
    if master is not None:
        # Compare at zero lag. The exact sample count excludes trailing encoder padding.
        dot=sum(a*b for a,b in zip(x,master))
        r=dot/math.sqrt(sum(v*v for v in x)*sum(v*v for v in master))
        assert r>.977, r
        report['zero_lag_correlation_with_mix']=round(r,6)
    return report


def check_stems(master):
    stems=ROOT/'audio'/'stems'
    if not stems.exists():
        return None
    layers=[pcm(stems/(name+'.wav')) for name in ('music','effects','voice')]
    assert all(len(x)==len(master) for x in layers)
    error=max(abs(v-m-e-s) for v,m,e,s in zip(master,*layers))
    assert error<=3/2**23
    assert not any(window(layers[-1],0,11.69))
    assert not any(window(layers[-1],16,27))
    return {'max_abs_sum_error':error,'tracks':['music','effects','voice']}


def check_pts(path, time_base):
    data=probe(path,'-select_streams','v:0','-show_packets','-show_entries','packet=pts,duration')
    stamps=sorted(int(p['pts']) for p in data['packets'])
    assert len(stamps)==FRAMES
    for i,pts in enumerate(stamps):
        assert pts*time_base==Fraction(i,FPS),(i,pts,str(time_base))


def light_trace(path):
    # Decode every frame, in presentation order. Downscale only after decoding.
    w,h=256,135
    pixels=decode(path,'-map','0:v:0','-filter_threads','3','-vf',
                  f'scale={w}:{h}:flags=area,format=gray','-fps_mode','passthrough','-f','rawvideo')
    size=w*h
    assert len(pixels)==size*FRAMES
    frames=[pixels[i:i+size] for i in range(0,len(pixels),size)]
    assert min(map(max,frames[:716]))>52
    assert max(frames[-1])<=4
    gray=[round(sum(f)/size,3) for f in frames]
    assert all(gray[i-1]>gray[i] for i in range(713,718))
    assert all(a!=b for a,b in zip(frames[:718],frames[1:719]))
    # Count the two interrupted exposures and the sustained blackout independently
    # of the renderer. Use hysteresis to ignore grain at the transition boundaries.
    drops=[]
    dark=False
    for i in range(144,240):
        if not dark and gray[i]<42:
            drops.append({'dim_frame':i})
            dark=True
        if dark and gray[i]>86:
            drops[-1]['bright_again_frame']=i
            dark=False
    assert len(drops)==3 and dark
    assert all('bright_again_frame' in d for d in drops[:2])
    assert all(abs(d['dim_frame']-i)<3 for d,i in zip(drops,[147,171,200]))
    assert min(gray[0:143])>37
    assert max(gray[202:240])<15
    assert gray[510]<32 and gray[527]>133
    # A large single-frame change here would suggest a discontinuity in the dolly.
    changes=[sum(abs(a-b) for a,b in zip(frames[i-1],frames[i]))/size for i in range(529,648)]
    assert max(changes)<38, max(changes)
    return {'decoded_frames':len(frames),'flash_recoveries':2,'light_events':drops,
            'mean_luma_gray8_by_frame':{str(n):gray[n] for n in
              [0,122,144,150,162,175,188,208,239,510,527,528,636,647,648,709,719]},
            'largest_dolly_frame_change_gray8':round(max(changes),3),
            'unintended_black_or_duplicate_frames':0}


def movie(filename,width,height,codec,master):
    path=OUT/filename
    print('Checking',filename,flush=True)
    meta=probe(path,'-show_format','-show_streams')
    streams={s['codec_type']:s for s in meta['streams']}
    assert len(meta['streams'])==3
    v,a,c=[streams[k] for k in ('video','audio','subtitle')]
    assert meta['format']['tags']['title']==TITLE
    assert float(meta['format']['duration'])==30
    assert float(v['duration'])==float(a['duration'])==30
    assert float(v['start_time'])==float(a['start_time'])==0
    assert int(v['nb_frames'])==FRAMES and Fraction(v['r_frame_rate'])==Fraction(v['avg_frame_rate'])==FPS
    assert (v['width'],v['height'],v['codec_name'])==(width,height,codec)
    assert all(v[k]=='bt709' for k in ['color_transfer','color_primaries','color_space'])
    assert v['color_range']=='tv'
    if codec=='hevc':
        assert (v['codec_tag_string'],v['profile'],v['pix_fmt'])==('hvc1','Main 10','yuv420p10le')
    else:
        assert v['pix_fmt']=='yuv420p'
    assert a['codec_name']=='aac' and a['channels']==2 and int(a['sample_rate'])==SR
    assert c['codec_name']=='mov_text' and c['tags']['language']=='zho'
    assert not c['disposition']['default'] and not c['disposition']['forced']
    captions=decode(path,'-map','0:s:0','-f','srt').decode('utf-8').strip().replace('\r\n','\n')
    assert captions==(ROOT/'zh.srt').read_text(encoding='utf-8').strip() and captions.endswith(WORDS),captions
    check_pts(path,Fraction(v['time_base']))
    return {'file':filename,'sha256':digest(path),'bytes':path.stat().st_size,
            'codec':codec,'profile':v['profile'],'colors':'BT.709','pixel_format':v['pix_fmt'],
            'width':width,'height':height,'fps':FPS,'seconds':30,'video_pts':'exactly n/24',
            'picture':light_trace(path),'audio':'AAC 48 kHz stereo','sound':check_mix(path,master),
            'subtitles':{'language':'zho','default':False,'text':WORDS,'start':27.12,'end':29.77}}


if __name__=='__main__':
    mix=ROOT/'audio'/'mix.wav'
    ref=pcm(mix)
    info=probe(mix,'-show_streams')['streams'][0]
    assert info['codec_name']=='pcm_s24le' and info['channels']==2 and int(info['sample_rate'])==SR
    preview = '--preview' in sys.argv
    if preview:
        v=probe(OUT/'preview.mp4','-show_streams')['streams'][0]
        assert abs(v['height']-v['width']*135/256)<=1
        jobs=[('preview.mp4',v['width'],v['height'],'h264')]
    else:
        jobs=[(TITLE+'.mp4',2048,1080,'h264'),(TITLE+'-4K.mp4',4096,2160,'hevc')]
    result={'title':TITLE,'mix':{'format':'PCM 24-bit stereo','samples_per_channel':len(ref)//2,
              'sample_rate':SR,**check_mix(mix)},'stems':check_stems(ref),'files':[movie(*job,ref) for job in jobs]}
    cover=probe(ROOT/'cover.jpg','-show_streams')['streams'][0]
    assert (cover['width'],cover['height'])==(4096,2160)
    result['cover']={'file':'cover.jpg','width':4096,'height':2160}
    text=json.dumps(result,ensure_ascii=False,indent=2)
    target = 'preview.json' if preview else 'checks.json'
    (OUT/target).write_text(text+'\n', encoding='utf-8')
    for video in result['files']:
        print(video['file'],video['picture']['decoded_frames'],'frames',video['sound']['integrated_LUFS'],'LUFS')
