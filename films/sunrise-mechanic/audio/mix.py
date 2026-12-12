# /// script
# requires-python = ">=3.12,<3.13"
# dependencies = ["numpy==2.5.5", "scipy==1.18.1", "soundfile==0.14.0"]
# ///
"""《日出维修员》 · mix, mastering and optional split tracks at 48 kHz."""
import argparse
import subprocess as sp
import re
import numpy as np
import soundfile as sf
from scipy import ndimage
from sound import ROOT, SR, WORK, N, db, env, fade, filt, read, rms, time


def meter(x):
    command=['ffmpeg','-hide_banner','-nostats','-f','f32le','-ar',str(SR),'-ac','2','-i','-',
             '-af','ebur128=peak=true:framelog=verbose','-f','null','-']
    text=sp.run(command,input=x.astype('<f4').tobytes(),capture_output=True,check=True).stderr.decode()
    lu=float(re.findall(r'\bI:\s+(-?[.\d]+) LUFS', text)[-1])
    peak=float(re.findall(r'Peak:\s+(-?[.\d]+) dBFS', text)[-1])
    return lu,peak


def bus_control(mix):
    # Linked stereo gain. A little headroom is reserved for AAC reconstruction.
    pk=np.max(abs(mix),axis=1)
    knee=ndimage.maximum_filter1d(pk, size=round(SR*.104), origin=round(SR*.039))
    gain=1 / np.maximum(1, (1+(knee/.807)**7)**(1/7))
    gain=ndimage.uniform_filter1d(gain, size=round(.011*SR))
    return gain[:,None]


def master(stems=False):
    t=time(30)
    def shape(*points):
        return env(t,*points)[:,None]
    # Let the city briefly inhale twice. Only the final failure pulls the music away.
    music = read('piano')*shape((0,.859),(1,.914),(5.81,.872),(6.27,.437),(6.68,.623),
                    (7.29,.408),(8.207,.402),(8.526,.12),(9.525,.174),(9.77,.846),
                    (10.778,.892),(11.68,.581),(12.488,.534),(13.161,.732),(15.966,.656),
                    (16.917,.888),(18.475,.703),(19.424,.582),(21.062,.812),(21.763,1.012),
                    (25.08,.957),(26.617,.798),(27.251,.477),(28.561,.517),(29.187,.714))
    music+=read('strings')*shape((0,.734),(4.761,.856),(5.99,.794),(6.2,.38),(6.491,.651),(7.121,.371),
                    (7.622,.582),(8.039,.411),(8.354,.08),(9.47,.23),(10.278,.663),(11.63,.522),
                    (12.574,.451),(14.055,.72),(16.369,.576),(17.765,.681),(19.273,.482),
                    (20.897,.86),(21.54,.929),(23.547,.919),(26.73,.813),(27.179,.276),(28.614,.241))
    world=read('atmosphere')*shape((0,1.216),(5.843,1.189),(6.086,.793),(8.491,.841),(9.66,1.17),
                    (10.981,1.224),(11.72,.82),(12.399,.872),(13.844,1.235),(18.689,1.04),(20.894,.976))
    world+=read('tools')*.852+read('generator')*.796
    world*=shape((26.892,1),(26.997,0))
    voice=read('voice')*shape((11.7,1.392),(12.873,1.573),(17,1.11),(27.021,1.08),(29.786,1.097))
    end=fade(t,.037,.359)[:,None]
    end *= shape((29.942,1),(29.994,0))
    tracks=[filt(x,29,'high',2)*end for x in [music,world,voice]]
    mix=sum(tracks)
    lu, pk=meter(mix)
    gain=10**((-16.9-lu)/20)
    final_gain=bus_control(mix*gain)*gain
    out=mix*final_gain
    lu,pk=meter(out)
    if pk> -1.34:
        final_gain*=10**((-1.35-pk)/20)
        out=mix*final_gain
        lu,pk=meter(out)
    assert np.isfinite(out).all() and len(out)==30*SR and np.max(abs(out))<.94
    print('Loudness',lu,'LUFS, true peak',pk,'dBTP, gain',db(gain),'dB',flush=True)
    print('sec | piano & strings | world | voice | full mix (RMS dBFS)')
    for a,b in [(0,6),(6,8.53),(8.66,9.66),(10,11.6),(11.74,12.57),(13,16),(16,18.5),
                (18.5,19.6),(19.65,21.25),(21.4,22.55),(22.55,27),(27.1,29.73)]:
        part=slice(round(a*SR),round(b*SR))
        print(a,*(db(rms(v[part]*final_gain[part])) for v in tracks+[mix]))
    if stems:
        target=ROOT/'stems'
        target.mkdir(exist_ok=True)
        for name,track in zip(['music','effects','voice'],tracks):
            y=track*final_gain
            assert np.max(abs(y))<1
            sf.write(target/(name+'.wav'),y,SR,subtype='PCM_24')
    sf.write(ROOT/'mix.wav',out,SR,subtype='PCM_24')


if __name__=='__main__':
    options=argparse.ArgumentParser(description=__doc__)
    source=options.add_mutually_exclusive_group()
    source.add_argument('--cached',action='store_true',help='reuse cached premixes')
    source.add_argument('--synth-piano',action='store_true',help='use the physical piano model alone')
    options.add_argument('--stems',action='store_true',help='export music, effects and voice separately')
    args=options.parse_args()
    if not args.cached:
        from score import compose
        from foley import record
        from radio import radio
        compose(synth_piano=args.synth_piano)
        record()
        radio()
    master(args.stems)
