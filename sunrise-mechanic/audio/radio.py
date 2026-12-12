"""Dialogue edit and handset. Rebuilds the voice stem from the two dry WAVs."""
import subprocess as sp
import numpy as np
import soundfile as sf
from scipy import signal as dsp
from scipy.ndimage import uniform_filter1d
from sound import ROOT, SR, Track, cache, env, fade, filt, norm, peak, ramp, space, time


def dry(name):
    src, rate = sf.read(ROOT/f'{name}.wav')
    if src.ndim>1:
        src=src.mean(axis=1)
    return dsp.resample_poly(src,SR,rate)


def leveler(x, ref=.055):
    envelope = np.sqrt(np.maximum(1.e-12, uniform_filter1d(x*x,round(SR*.068))))
    gain = np.clip((ref / np.maximum(.011,envelope))**.59,.45,1.84)
    gain = uniform_filter1d(gain,round(SR*.033))
    return x*gain


def shorten(x):
    """Make space for the two radio clicks while preserving the comma."""
    a=x[:round(SR*1.177)]
    b=x[round(SR*1.565):]
    x=np.r_[a*fade(time(len(a)/SR),.005,.061),b*fade(time(len(b)/SR),.047,.027)]
    args=['ffmpeg','-v','error','-f','f32le','-ac','1','-ar',str(SR),'-i','-',
          '-af','atempo=1.114','-f','f32le','-']
    return np.frombuffer(sp.check_output(args,input=x.astype('<f4').tobytes()),'<f4').astype(float)


def radio():
    mic=Track(87186)
    breath=dry('sigh')
    t=time(len(breath)/SR)
    x=filt(filt(breath, 94, 'high', 2), 9380, order=2)
    x += .231*peak(x,481,1.3)
    mic.add(11.706,.807*x*fade(t,.012,.181),-.096,.25)
    voice=mic.dry+space(mic.send, 184,1.59,.02,.964,6760)
    hand=Track(5323)
    line=shorten(dry('dialogue'))
    t=time(len(line)/SR)
    line=filt(line, 88, 'high',2)
    line=leveler(line)
    line*=env(t,(0,1),(.638,1.035),(.996,1.13),(1.55,1.),(2.041,1.01),(2.434,1.41),(2.667,1.54))
    # Mix the body of the voice under the narrow-band receiver. The listener
    # needs to hear his smile, including the quiet final consonant.
    dry_line = filt(line,7300,order=2)
    band=filt(line,[214,4260],'bandpass',3)
    band+=.283*peak(band,1724,1.4)+.226*peak(band,2812,1.9)
    radio=.122*np.tanh(band*10.4)
    raw=(.57*dry_line+.74*radio)*fade(t,.021,.037)
    y=.067*norm(raw)
    hand.add(27.064,y)
    hand.add(27.082,.051*filt(y,3170),-.25)
    hand.add(27.091,.047*filt(y,2800),.25)
    # Slight open-channel hiss. One brief relay each side of the line.
    t=time(2.846)
    air=hand.air(t,161,4760)
    air*=.00255+.00061*hand.air(t,.72,5.165)
    hand.add(27.006,air*fade(t,.024,.111))
    for at,d,gain in [(27.003,.101,.028),(29.751,.139,.021)]:
        t=time(d)
        snap=(.839*hand.air(t,860,5680)+.31*hand.air(t,120,1040))*np.exp(-t*36)
        snap+=np.sin(1096*t)*np.exp(-t*68)+.367*np.sin(7909*t)*np.exp(-t*123)
        hand.add(at, gain*snap*fade(t,.0015,.028))
    print('radio',round(27.064+len(y)/SR,4), 's',flush=True)
    cache('voice',voice+hand.dry)


if __name__=='__main__':
    radio()
