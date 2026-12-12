# /// script
# requires-python = ">=3.12,<3.13"
# dependencies = ["numpy==2.5.5", "scipy==1.18.1", "soundfile==0.14.0"]
# ///
"""Pressure helmet, receiver and piezo pickup. There is no external sample bank."""
from pathlib import Path
import re
import json

import numpy as np
from scipy import signal as dsp
import soundfile as sf

ROOT=Path(__file__).resolve().parent
clock={k:int(v) for k,v in re.findall(r'^#define (\w+) (\d+)$',(ROOT.parent/'beats.h').read_text(),re.M)}
SR=48000
TAU=2*np.pi
SPF=SR//clock['FPS']
SIZE=clock['NFRAMES']*SPF
rng=np.random.default_rng(291243)
uniform=rng.uniform
def time(seconds):
    return np.arange(round(SR*seconds))/SR

def smooth(x):
    x=np.clip(x,0,1)
    return x*x*(3-2*x)

def unit(x):
    return x/np.sqrt(np.mean(x**2)+1e-23)

def rms(x):
    return float(10*np.log10(np.mean(x**2)+1e-20))

def db(x):
    return 10**(x/20)

def band(x,lo,hi,order=3):
    return dsp.sosfilt(dsp.butter(order,[lo,hi],btype='bandpass',fs=SR,output='sos'),x)

def pink(t,lo,hi):
    return unit(band(rng.standard_normal(len(t)),lo,hi))

def resonator(x,f,q):
    return unit(dsp.lfilter(*dsp.iirpeak(f,q,fs=SR),x))

def delay(x,samples):
    return np.pad(x,(samples,0))[:len(x)]

def slow(t,hz):
    knots=np.arange(0,t[-1]+2/hz,1/hz)
    return np.interp(t,knots,rng.standard_normal(len(knots)))

def track():
    return np.zeros((SIZE,2),dtype=np.float64)

def place(stem,start,a,b=None):
    i=round(start*SR)
    if b is None:b=a
    assert i>=0 and i+len(a)<=SIZE
    stem[i:i+len(a),0]+=a
    stem[i:i+len(b),1]+=b

# Cavity response inside the helmet. The frontal microphone is almost mono.
# Delays on the right and left remain below 23 ms, with most energy inside 4 ms.
def shell(x,amount):
    r=[]
    for side in [0,1]:
        y=x.copy()
        for m,(n,k) in enumerate([(16,.28),(31,-.206),(51,.159),(84,.123),(157,-.093),(238,.077),(471,.044),(933,-.025)]):
            y+=delay(x,n+side*((m+2)%4+1))*amount*k
        y+=delay(x,3+side)*.112
        r.append(y)
    return r

# Air passes through mouth and nasal resonances in opposite directions. The
# high-frequency band is independent of the chest resonance and arrives first.
def aspiration(t,pull,stress):
    # Irregular glottal flutter, masked by turbulent air. Only a small fraction
    # of the breath excites this low airway resonance.
    f=t/t[-1]
    base=(uniform(106,121) if pull else uniform(83,97))*(1+.21*stress)
    jitter=slow(t,120)
    pitch=base*(.95+.145*np.sin(f*3.46)+.044*slow(t,17)+.101*jitter-.12*f)
    cycle=np.mod(np.cumsum(pitch/SR),1)
    value=((cycle<.325)*np.sin(np.pi*cycle/.325)**2-
           (cycle>.324)*(cycle<.71)*.85*np.sin(np.pi*(cycle-.325)/.385)**2)
    value*=np.clip(.71+.55*slow(t,150),0,1.35)
    throat=unit(band(value,77,517))
    if pull:
        env=.48*np.exp(-((f-.78)/.19)**2)+.23*np.exp(-((f-.21)/.14)**2)
    else:
        env=.27+.88*np.exp(-((f-.17)/.159)**2)+.28*np.exp(-((f-.48)/.11)**2)
    return throat*env

def breath(start,length,pull,level,stress):
    t=time(length)
    f=t/length
    intensity=smooth(f/.164)*smooth((1-f)/.253)
    flutter=slow(t,14+11*stress)
    wind=slow(t,4.7)
    hiss=slow(t,37)
    x=rng.standard_normal(len(t))
    y=rng.standard_normal(len(t))
    noise=unit(band(x,175,4850))
    shift=uniform(.838,1.131)
    if pull:
        throat=(.72*resonator(x,637*shift,3.7)+.44*resonator(x,1086*shift,5.8)
                +.21*resonator(x,1820*shift,4.9)+.13*resonator(y,2612,5.7))
        throat+=.322*resonator(y,293,2.6)
        teeth=unit(band(y,2850,6570,2))
        shape=np.interp(f,[0,.035,.107,.255,.63,.78,.89,.96,1],[0,.51,.63,.72,1,.77,.49,.13,0])
        valve=smooth(f/.045)*smooth((1-f)/.12)*.213
        upper=(.153+stress*.127)*smooth(f/.38)*smooth((1-f)/.28)
        low=.34+.38*smooth(f/.69)
        startOfAir=np.exp(-((f-.08)/.057)**2)
    else:
        throat=(.82*resonator(x,403*shift,3.49)+.42*resonator(x,831*shift,4.49)
                +.17*resonator(x,1311*shift,4.49)+.411*resonator(y,207*shift,2.11))
        teeth=unit(band(y,1450,4050,3))
        shape=np.interp(f,[0,.027,.082,.149,.248,.43,.67,.85,.965,1],[0,.48,.83,1,.857,.631,.454,.25,.067,0])
        valve=.10*smooth(f/.09)*smooth((1-f)/.43)
        upper=.083+.132*np.exp(-f*7)
        low=.57+.18*stress
        startOfAir=np.exp(-((f-.079)/.051)**2)
    # Small changes in mouth aperture move the spectral centre over each breath.
    sweep=(resonator(x,1556*shift,3.4)*(1-f)+resonator(x,1920*shift,2.9)*f)
    body=pink(t,75,364)*low*.88
    aperture=smooth(f/.39)*smooth((1-f)/.32)
    open_vowel=resonator(x,uniform(451,617),5)*.75+resonator(x,uniform(960,1361),4.61)*.44
    jet=throat*(1-.57*aperture)+body*.95+teeth*upper+.115*noise+.218*sweep*intensity
    jet+=open_vowel*(.64 if pull else .81)*aperture
    jet+=aspiration(t,pull,stress)*(.49+.83*stress)*uniform(.7,1.21)
    puff=unit(band(x,64,192))*np.exp(-((f-uniform(.08,.25))/.142)**2)
    jet+=.56*puff
    if stress>.34:
        jet*=1-uniform(.14,.51)*np.exp(-((f-uniform(.34,.77))/.096)**2)
    jet+=.19*pink(t,408,801)*startOfAir
    jet*=np.maximum(.29,1+.067*flutter+.081*wind+.036*hiss)
    mask=valve*(.48*pink(t,1010,3147)+.64*pink(t,368,911))
    valveClose=pink(t,140,490)*np.exp(-((f-.926)/.025)**2)*(.099 if pull else .048)
    jet=unit(jet*shape+mask+valveClose)
    jet=band(jet,84,5380,2)*smooth(t/.015)*smooth((length-t)/.028)
    a,b=shell(jet,.91)
    gain=db(level)
    place(air,start,a*gain,b*gain*.98)

def receiver(stem,seconds):
    t=time(seconds)
    shared=.73*pink(t,347,3530)+.42*pink(t,1840,5600)+.17*pink(t,161,511)
    amp=(.933+.076*slow(t,8)+.026*slow(t,49))
    for i in range(86):
        onset=uniform(0,seconds-.12)
        start=int(onset*SR)
        h=time(.113)
        shape=np.exp(-h*uniform(56,590))*smooth(h/.0004)
        static=pink(h,581,3590)*uniform(.61,2.42)*shape
        shared[start:start+len(h)]+=static
    fade=smooth(t/.023)*smooth((seconds-t)/.382)
    for j in range(2):
        stem[:,j]=db(-43.2)*fade*amp*(shared+.279*pink(t,640,4681))

# Piezo transducer. Each impact excites the same set of damped elastic modes.
# Wavefronts from below have a longer path through ice and greater dispersion.
def strike(frame,heavy,reply,variation):
    start=frame*SPF
    duration=min((SIZE-start)/SR,.87) if reply else min((10*SR-start)/SR,.49)
    t=time(duration)
    fundamental=83 if not reply else 46
    if heavy:fundamental*=.81
    fundamental*=variation
    crack=pink(t,433,1790) if not reply else pink(t,216,1208)
    touch=(.46*crack+.381*pink(t,143,732)+.165*pink(t,1250,3150))
    touch*=np.exp(-t*(113 if not reply else 72))*smooth(t/.0012)
    pressure=(.447*pink(t,43,166)+.286*pink(t,176,324))
    pressure*=np.exp(-t*(24 if not reply else 13))*smooth(t/.004)
    sound=touch+pressure
    sound+=delay(touch,round(.007*SR))*.31+delay(touch,round(.023*SR))*.221
    # Broadband grit from small inclusions couples into the pickup. Delays
    # and low-pass filtering suppress the air-conducted click.
    tail=pink(t,329,927)*(1+.46*slow(t,72))*np.exp(-t*(18 if not reply else 11))
    sound+=tail*smooth(t/.009)*(.124 if reply else .079)
    palette=[(1,.77,.081), (1.46,.47,.047),(2.24,.41,.058),(3.69,.27,.03),
             (5.17,.167,.031),(7.31,.086,.017),(9.97,.085,.016),(13.14,.034,.012)]
    for i,(ratio,amount,fall) in enumerate(palette):
        f=fundamental*ratio*uniform(.992,1.008)
        period=fall*(1.7 if reply else 1)*(1.23 if heavy else 1)
        drift=f*(t+.0062*(1-np.exp(-44*t)))
        phase=.0 if i==0 else uniform(-.59,.49)
        sound+=amount*np.sin(TAU*drift+phase)*np.exp(-t/period)*smooth(t/.0027)
    # Low-frequency vibration reaches the earpieces through suit and skeleton.
    thump=unit(band(rng.standard_normal(len(t)),29,109))
    thump*=np.exp(-t*(9.6 if reply else 21))*smooth(t/.024)
    sound+=thump*(.251 if reply else .104)
    if reply:
        for i in range(10):
            lag=uniform(.016,.113)
            u=np.maximum(0,t-lag)
            sound+=.039*pink(t,55,491)*smooth(u/.004)*np.exp(-u*14)
        sound+=.185*pink(t,63,185)*np.exp(-t*8)*smooth(t/.016)
    sound=band(sound,24,2070 if not reply else 1410,2)
    a,b=shell(sound,.678 if not reply else .34)
    for j,part in enumerate([a,b]):
        length=14+j*5
        part+=delay(part,length)*.14
        if reply:
            part+=.17*delay(sound,428+j*111)
            part+=.061*pink(t,108,362)*np.exp(-t*9)*smooth(t/.018)
    wave=np.column_stack([a,b])
    fade=smooth((duration-t)/(.083 if heavy else .051))
    wave*=fade[:,None]
    reference=np.max(np.abs(wave))
    level=(-.48 if heavy else -6.48) if reply else (-3.28 if heavy else -9.64)
    vibration[start:start+len(t)]+=wave*(db(level)/reference)

air=track()
radio=track()
vibration=track()
receiver(radio,30)
# Every action is heard from inside the helmet. Abrupt breath-hold across cut 3.
cycles=[
    (.064,1.215,1,-28.7,.08),(1.488,1.822,0,-29.4,.05),
    (3.744,1.189,1,-28.2,.08),(5.116,1.428,0,-29.6,.18),
    (6.774,.913,1,-27.8,.24),(7.917,1.75,0,-32.3,.17),
    (13.24,.991,1,-30.8,.19),(14.40,1.14,0,-30.3,.21),
    (15.791,.739,1,-27.6,.31),(16.61,1.056,0,-28.7,.36),
    (17.909,.592,1,-25.8,.57),(18.602,.866,0,-27.6,.45),
    (19.697,.764,1,-26.7,.48),(20.578,.674,0,-26.9,.51),
    (21.408,.517,1,-24.6,.75),(22.004,.617,0,-25.9,.7),
    (22.734,.36,1,-25.1,.84),(23.153,.552,0,-26.7,.78),
    (23.91,.572,1,-23.7,.92),(24.779,.757,0,-25.8,.83),
    (25.607,.436,1,-23.5,.94),(26.116,.506,0,-25.4,.99),
    (26.73,.464,1,-23.8,1)]
for row in cycles:breath(*row)
beats={}
for key in ['HUMAN_CALL','OCEAN_CALL']:
    frame=clock[key]
    beats[key]=[frame,frame+clock['GAP_ONE'],frame+clock['GAP_ONE']+clock['GAP_TWO']]
    for i,fr in enumerate(beats[key]):
        strike(fr,i==2,key=='OCEAN_CALL',[1,.963,1][i])

t=time(30)
end=clock['QUIET_END']*SPF
gate=1-smooth((t-9.988)/.012)+smooth((t-end/SR)/.328)
gate*=1-smooth((t-26.98)/.52)
radio*=gate[:,None]
bed=(air+radio)
bed[10*SR:end]=0
bed[int(27.5*SR):]=0
mix=bed+vibration
mix=.91*np.tanh(mix*1.24)
assert not mix[10*SR:end].any()
assert not mix[int(27.5*SR):clock['OCEAN_CALL']*SPF].any()
assert len(mix)==1440000 and np.max(abs(mix))<.94
sf.write(ROOT/'mix.wav',mix,SR,subtype='PCM_24')
stats={'rate':SR,'samples':len(mix),'cue_frames':beats,'digital_silence_samples':[10*SR,end],
       'peak_dbfs':round(float(20*np.log10(np.max(abs(mix)))),3),
       'stereo_correlation':round(float(np.corrcoef(mix.T)[0,1]),4),
       'rms_dbfs':[round(rms(mix[lo*SR:hi*SR]),2) for lo,hi in [(0,5),(5,10),(10,13),(13,17),(17,24),(24,30)]]}
print(json.dumps(stats,indent=2))
(ROOT/'mix.json').write_text(json.dumps(stats,indent=2)+'\n')
