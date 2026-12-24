"""Decode the movie. Check clock, cut, actual video content and contact sound."""
from array import array
from fractions import Fraction
from hashlib import sha256
import json
import os
from math import log10
from pathlib import Path
import re
import statistics
import subprocess as sp
import sys

root=Path(__file__).resolve().parent
out = root.parents[1] / 'out' / root.name
clock={k:int(v) for k,v in re.findall(r'^#define (\w+) (\d+)$',(root/'beats.h').read_text(),re.M)}
fps=clock['FPS']
count=clock['NFRAMES']
rate=48000
spf=rate//fps
cuts=[0,5*fps,10*fps,17*fps,24*fps]
beats=[[clock[key]+k for k in (0,clock['GAP_ONE'],clock['GAP_ONE']+clock['GAP_TWO'])]
       for key in ('HUMAN_CALL','OCEAN_CALL')]
last=beats[1][-1]
assert (fps,count,last)==(24,720,712)
ff=['ffmpeg','-nostdin','-xerror','-v','error','-threads','3','-filter_threads','2']

def run(*args):
    return sp.check_output(args)

def checksum(path):
    h=sha256()
    with path.open('rb') as stream:
        for block in iter(lambda:stream.read(1<<20),b''):
            h.update(block)
    return h.hexdigest()

def probe(path,*args):
    return json.loads(run('ffprobe','-v','error',*args,'-of','json',path))

def audio(path):
    return run(*ff,'-i',path,'-map','0:a:0','-f','s24le','-')

def analyze_sound(path,lossless):
    source=Path(os.environ.get('WINDFILM_MIX', root/'audio/mix.wav'))
    samples=array('f',run(*ff,'-i',path,'-map','0:a:0','-f','f32le','-'))
    n=len(samples)//2
    # AAC emits whole blocks. Any final padding is outside the 30 s MP4 edit.
    assert count*spf<=n<count*spf+1024,(n,str(path))
    if lossless:
        assert n==count*spf
        assert audio(path)==audio(source),'ALAC differs from the authored 24-bit mix'
    def section(a,b):
        return samples[2*round(a*rate):2*round(b*rate)]
    def rms_db(a,b):
        chunk=section(a,b)
        return round(10*log10(max(1e-18,sum(v*v for v in chunk)/len(chunk))),2)
    margin=0 if lossless else .036
    quiet=max(map(abs,section(10+margin,clock['QUIET_END']/fps-margin)))
    assert quiet==0 if lossless else quiet<1e-5,quiet
    assert not any(section(27.56,28.21))
    # Find transients in the decoded signal before comparing to the animation.
    # Group the excursions above 1/4 full scale within 0.1 s into one event.
    energies=[]
    for (start,stop),series in zip(((8,10),(28,30)),beats):
        first=[]
        last_loud=-rate
        for i in range(start*rate,stop*rate):
            if max(abs(samples[2*i]),abs(samples[2*i+1]))>=.25:
                if i-last_loud>rate//10:
                    first.append(i)
                last_loud=i
        assert [i//spf for i in first]==series,(first,series)
        hits=[]
        for f,peak in zip(series,first):
            t=f/fps
            onset=(peak-f*spf)*1000/rate
            assert 0<=onset<7,(f,onset)
            hits.append({'frame':f,'sample':f*spf,'measured_frame':peak//spf,
                         'quarter_scale_after_ms':round(onset,3),'first_42ms_dbfs':rms_db(t,t+1/fps),
                         'attack_200ms_dbfs':rms_db(t,t+.20),'lead_30ms_dbfs':rms_db(t-.031,t-.001)})
            assert hits[-1]['first_42ms_dbfs']>hits[-1]['lead_30ms_dbfs']+6,hits
        assert hits[2]['attack_200ms_dbfs']>max(h['attack_200ms_dbfs'] for h in hits[:2])+2.9,hits
        energies.append(hits)
    assert rms_db(last/fps,30)>-28
    assert rms_db(0,5)>-40 and rms_db(20,26)>rms_db(13.2,17)
    summary=sp.run(['ffmpeg','-nostdin','-hide_banner','-nostats','-i',str(path),
                    '-map','0:a','-af','ebur128=peak=true','-f','null','-'],stderr=sp.PIPE,check=True).stderr.decode()
    measure=summary.rsplit('Summary:',1)[-1]
    peak=float(re.search(r'Peak:\s*([-\d.]+) dBFS',measure).group(1))
    loud=float(re.search(r'I:\s*([-\d.]+) LUFS',measure).group(1))
    assert peak<-.5
    return {'decoded_samples_in_program':count*spf,'padding_after_program':n-count*spf,
            'bit_exact_24bit':lossless,'peak_dbtp':peak,'integrated_lufs':loud,
            'silence_checked_s':[10+margin,round(clock['QUIET_END']/fps-margin,6)],
            'silence_max_abs':quiet,'impacts':energies,'impact_gaps_frames':[clock['GAP_ONE'],clock['GAP_TWO']],
            'detected_gap_frames':[[b['measured_frame']-a['measured_frame'] for a,b in zip(se,se[1:])] for se in energies]}

def video(path,stream,mode):
    pts=probe(path,'-select_streams','v','-show_packets','-show_entries','packet=pts,duration')['packets']
    # Check every timestamp independently (the packets can contain B-frames).
    ticks=Fraction(stream['time_base'])
    assert len(pts)==count
    assert sorted(int(p['pts'])*ticks for p in pts)==[Fraction(i,fps) for i in range(count)]
    assert all(int(p['duration'])*ticks==Fraction(1,fps) for p in pts)
    w,h=252,108
    y=run(*ff,'-i',path,'-map','0:v','-vf',f'scale={w}:{h}:flags=area,format=gray',
          '-fps_mode','passthrough','-f','rawvideo','-')
    size=w*h
    assert len(y)==count*size,len(y)
    frames=[y[i*size:(i+1)*size] for i in range(count)]
    dark=[i for i,b in enumerate(frames) if max(b)<4]
    assert dark==list(range(last,count)),dark
    assert len(set(frames[:last]))==last,'unplanned freeze or duplicate'
    # Check native Y, Cb and Cr extremes on every black frame at full precision.
    tail=run(*ff,'-ss',f'{last/fps-.00001:.6f}','-i',path,'-map','0:v',
             '-vf','signalstats,metadata=mode=print:file=-','-f','null','-').decode()
    black=[64,512,512] if mode=='master' else [16,128,128]
    for component,expected in zip('YUV',black):
        for level in ('MIN','MAX'):
            seen=re.findall(rf'lavfi\.signalstats\.{component}{level}=(\d+)',tail)
            assert list(map(int,seen))==[expected]*(count-last),(component,level,seen)
    diff=[0.]+[sum(abs(i-j) for i,j in zip(a[::4],b[::4]))/(size//4) for a,b in zip(frames,frames[1:])]
    changes=[]
    for a,b in zip(cuts,cuts[1:]+[last]):
        peak=max(range(a+1,b),key=diff.__getitem__)
        changes.append({'range':[a,b-1],'cut_mad':round(diff[a],3),'in_shot_median_mad':round(statistics.median(diff[a+1:b]),4),
                        'highest_mad':[peak,round(diff[peak],3)]})
        if a:assert diff[a]>8,(a,diff[a])
    assert diff[last]>12
    return {'decoded_frames':count,'consecutive_pts':True,'unique_nonblack_frames':last,
            'all_black_frames':dark,'black_native_yuv_min_and_max':black,'shots':changes}

def check(path,mode):
    info=probe(path,'-show_format','-show_streams')
    assert len(info['streams'])==2
    v,a=info['streams']
    assert [v['codec_type'],a['codec_type']]==['video','audio']
    assert [float(u['duration']) for u in (v,a,info['format'])]==[30.,30.,30.]
    assert [float(u['start_time']) for u in (v,a)]==[0.,0.]
    assert Fraction(v['avg_frame_rate'])==Fraction(v['r_frame_rate'])==fps
    assert int(v['nb_frames'])==count
    assert abs(v['height']-v['width']*3/7)<=1
    assert int(a['sample_rate'])==rate and a['channels']==2
    if mode!='preview':
        assert v['sample_aspect_ratio']=='1:1' and v['display_aspect_ratio']=='7:3'
        assert all(v[k]=='bt709' for k in ['color_primaries','color_space','color_transfer']),v
        kind=(v['width'],v['height'],v['codec_name'],v['pix_fmt'],a['codec_name'])
        if mode=='master':
            assert kind==(4032,1728,'hevc','yuv420p10le','alac'),kind
            assert a['bits_per_raw_sample']=='24'
        else:
            assert kind==(2520,1080,'h264','yuv420p','aac'),kind
    return {'file':path.name,'sha256':checksum(path),'bytes':path.stat().st_size,'duration_s':float(v['duration']),
            'audio_duration_s':float(a['duration']),'aspect_ratio':'21:9','stream_count':len(info['streams']),
            'width':v['width'],'height':v['height'],'fps':fps,'video':v['codec_name'],'pixel_format':v['pix_fmt'],
            'color':v.get('color_space'),'audio':a['codec_name'],'subtitle_streams':0,'sample_rate':rate,
            'clock_and_picture':video(path,v,mode),'sound':analyze_sound(path,mode=='master')}

if __name__=='__main__':
    preview='--preview' in sys.argv
    jobs=[(out/'preview.mp4','preview')] if preview else [(out/'回敲-4K.mp4','master'),(out/'回敲.mp4','compatibility')]
    results=[]
    for p,name in jobs:
        results.append(check(p,name))
        print(json.dumps(results[-1],ensure_ascii=False,indent=2),flush=True)
    target=out/'preview.json' if preview else out/'checks.json'
    target.write_text(json.dumps(results,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
