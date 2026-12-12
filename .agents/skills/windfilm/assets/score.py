"""Optional eight-second stereo cue for Transit. Pass the destination WAV path."""
from array import array
from math import cos, exp, pi, sin, sqrt, tau
from pathlib import Path
import sys
import wave

rate = 48000
duration = 8
samples = array('f', [0]) * (2 * rate * duration)


def voice(start, pitch, gain, attack, decay, pan):
    omega = tau * 440 * 2 ** ((pitch - 69) / 12)
    left, right = sqrt(1 - pan), sqrt(pan)
    first = round(rate * start)
    for i in range(first, rate * duration):
        t = (i - first) / rate
        release = min(1, (duration - i / rate) / 1.85)
        env = gain * (1 - exp(-t / attack)) * exp(-t / decay) * (.5 - .5 * cos(pi * release))
        phase = omega * t
        tone = sin(phase + .08 * sin(tau * .32 * t)) + .32 * sin(phase * 2.002)
        tone += .24 * exp(-2 * t) * sin(phase * 4.012)
        samples[2*i] += left * tone * env
        samples[2*i+1] += right * tone * env


if __name__ == '__main__':
    dest = Path(sys.argv[1])
    # A low open fifth broadens as the sun clears the horizon.
    for pitch, pan in [(38, .50), (45, .52), (50, .28), (57, .76), (64, .34)]:
        voice(0, pitch, .16, 1.05, 10, pan)
        voice(.13, pitch + .046, .078, 1.65, 8, 1 - pan)
    for start, pitch, pan in [(1.1, 74, .29), (2.3, 81, .68), (3.5, 78, .42), (5.3, 76, .60)]:
        voice(start, pitch, .135, .012, 1.5, pan)
        voice(start + .34, pitch, .035, .068, 1.7, 1 - pan)
    scale = 15000 / max(map(abs, samples))
    pcm = array('h', (round(x * scale) for x in samples))
    if sys.byteorder == 'big':
        pcm.byteswap()
    dest.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(dest), 'wb') as audio:
        audio.setparams((2, 2, rate, 0, 'NONE', 'not compressed'))
        audio.writeframes(pcm.tobytes())
