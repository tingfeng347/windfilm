"""Stereo track, sound synthesis primitives and two-channel acoustic spaces."""
from __future__ import annotations
import math
from pathlib import Path
import numpy as np
import soundfile as sf
from scipy import signal as dsp

ROOT = Path(__file__).resolve().parent
WORK = ROOT.parents[2] / "build" / ROOT.parent.name / "sound"
SR = 48000
DURATION = 30
N = SR * DURATION
TAU = 2 * np.pi
WAVE = np.sin


def time(seconds):
    return np.arange(round(seconds * SR)) / SR


def ramp(t):
    u = np.clip(t, 0., 1.)
    return u * u * (3 - 2*u)


def fade(t, attack=.005, release=.055):
    return ramp(t/attack) * ramp((t[-1]-t)/release)


def env(t, *pairs):
    """Smooth automation between (second, value) pairs."""
    sec, val = np.array(pairs).T
    index = np.clip(np.searchsorted(sec, t)-1, 0, len(pairs)-2)
    u = ramp((t-sec[index])/(sec[index+1]-sec[index]))
    return val[index] + (val[index+1]-val[index])*u


def phase(f):
    return np.cumsum(f) * (TAU/SR)


def hz(note):
    return 440 * 2 ** ((note-69)/12.)


def rms(x):
    return np.sqrt(np.mean(np.square(x, dtype=np.float64)) + 1.e-24)


def db(a):
    return round(20*math.log10(max(1.e-9, a)), 2)


def norm(x):
    return x / rms(x)


def filt(x, freq, mode='low', order=3):
    return dsp.sosfilt(dsp.butter(order, freq, mode, fs=SR, output='sos'), x, axis=0)


def peak(x, f, q):
    return dsp.lfilter(*dsp.iirpeak(f, q, fs=SR), x, axis=0)


def noise(rng, t, low, high, order=2):
    return norm(filt(rng.standard_normal(len(t)), [low, high], 'bandpass', order))


def space(send, seed, seconds, predelay=.021, volume=1., cutoff=7500):
    """Early wall reflections give way to a stereo field with a longer low end."""
    rng = np.random.default_rng(seed)
    t = time(seconds*1.24)
    result = np.zeros_like(send)
    mid = np.mean(send, axis=1)
    for side in range(2):
        u = np.maximum(t - predelay - .002*side, 0)
        tail = rng.standard_normal(len(t))
        damp = np.exp(-u*(6.91 / seconds))
        ir = .46 * filt(tail, 1210, order=2) * damp**.79
        ir += .81 * filt(tail, cutoff, order=2) * damp**1.42
        ir += .17 * tail * damp**2.5
        ir *= ramp(u/.034)*ramp((t[-1]-t)/.11)
        ir /= np.linalg.norm(ir)
        for d, a in [(1., .29), (1.31, -.21), (1.72, .23), (2.34, .185), (3.3, -.146), (4.02, .122)]:
            ir[round(SR*predelay*(d+rng.uniform(-.057, .111)))] += a
        ir = filt(filt(ir, cutoff, order=2), 92, 'high', 2)
        source = .58*mid + .42*send[:,side]
        result[:,side] = dsp.oaconvolve(source, ir)[:N]
    return result * volume


class Track:
    def __init__(self, seed):
        self.rng = np.random.default_rng(seed)
        self.dry = np.zeros((N, 2))
        self.send = np.zeros((N, 2))

    def add(self, start, source, pan=0., wet=0.):
        i = round(start * SR)
        a, b = max(0, -i), min(len(source), N-i)
        if a >= b:
            return
        r = slice(a+i, b+i)
        p = np.broadcast_to(pan, (len(source),))[a:b]
        for ch, sign in enumerate((-1, 1)):
            s = source[a:b,ch] if source.ndim==2 else source[a:b]
            x = s * np.sqrt(np.clip(1 + sign*p, 0, 2))
            self.dry[r,ch] += x
            if wet:
                self.send[r,ch] += x*wet

    def air(self, t, low, high, order=2):
        return noise(self.rng, t, low, high, order)


def cache(name, audio):
    assert audio.shape == (N,2) and np.isfinite(audio).all()
    WORK.mkdir(exist_ok=True, parents=True)
    sf.write(WORK/(name+'.wav'), audio, SR, subtype='FLOAT')
    print(name, 'dBFS rms', db(rms(audio)), 'peak', db(np.max(np.abs(audio))), flush=True)


def read(name):
    x, sr = sf.read(WORK/(name+'.wav'))
    assert sr == SR and x.shape == (N, 2)
    return x
