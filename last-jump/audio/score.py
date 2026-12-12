# /// script
# requires-python = ">=3.12,<3.13"
# dependencies = ["numpy==2.5.5", "scipy==1.18.1", "soundfile==0.14.0"]
# ///
"""最后一次跃迁 · Original cue, effects and final mix. No sample library required."""
from pathlib import Path
import numpy as np
from scipy import signal as dsp
import soundfile as sf

ROOT = Path(__file__).resolve().parent
SR = 48000
TAU = 2 * np.pi
rng = np.random.default_rng(8319)
uniform = rng.uniform
music = np.zeros((23 * SR, 2))
fx = np.zeros_like(music)
hall = np.zeros_like(music)
film = np.zeros((30 * SR, 2))


def clock(seconds):
    return np.arange(round(seconds * SR)) / SR


def smooth(value):
    u = np.clip(value, 0, 1)
    return u * u * (3 - 2 * u)


def edges(t, attack=.003, release=.07):
    return smooth(t / attack) * smooth((t[-1] - t) / release)


def rms(x):
    return np.sqrt(np.mean(x ** 2) + 1e-24)


def unit(x):
    return x / rms(x)


def filt(x, freq, mode="low", order=3):
    return dsp.sosfilt(dsp.butter(order, freq, mode, fs=SR, output="sos"), x, axis=0)


def noise(t, lo, hi):
    return unit(filt(rng.standard_normal(t.size), [lo, hi], "bandpass", 2))


def hz(note):
    return 440 * 2 ** ((note - 69) / 12)


def phase(hertz):
    return np.cumsum(hertz) * (TAU / SR)


def place(start, source, pan=0, send=0, bus=music):
    """Equal-power pan, sample-accurate trim and independent hall sends."""
    offset = round(start * SR)
    a = max(0, -offset)
    b = min(len(source), len(bus) - offset)
    if a >= b:
        return
    segment = slice(offset + a, offset + b)
    p = np.broadcast_to(pan, source.shape)[a:b]
    for side, sign in enumerate([-1, 1]):
        value = source[a:b] * np.sqrt(1 + sign * p)
        bus[segment, side] += value
        if send:
            hall[segment, side] += value * send


def res(x, center, q):
    return dsp.lfilter(*dsp.iirpeak(center, q, fs=SR), x)


def bow(start, dur, note, level, seat, lead=False, attack=.58, release=.56):
    """Bowed section with loosely synchronised entrances and changing bow pressure."""
    t = clock(dur)
    base = hz(note)
    for side in (-1, 1):
        ensemble = np.zeros(len(t))
        for _ in range(4):
            wander = np.sin(TAU * uniform(.28, .71) * t + uniform(0, TAU))
            vib = np.sin(TAU * uniform(4.8, 5.9) * t + .21 * wander + uniform(0, TAU))
            delay = uniform(.009, .034)
            tuning = (uniform(-.0037, .0037) + .0022 * wander
                      + (.0058 if lead else .0037) * vib * smooth(t / .25)
                      - uniform(.004, .018) * np.exp(-t / .09))
            step = base * (1 + tuning) / SR
            cycle = np.cumsum(step) + uniform()
            fraction = cycle - np.floor(cycle)
            # Anti-aliased saw: smooth the wrap within one sample on either side.
            instrument = 2 * fraction - 1
            instrument += np.maximum(0, 1 - fraction / step) ** 2
            instrument -= np.maximum(0, 1 - (1-fraction) / step) ** 2
            ensemble += instrument * (1 + .20 * wander) * smooth((t - delay) / attack)
        bright = filt(ensemble, min(3850, 1150 + base * 2.6))
        body = bright + .74 * res(bright, 575, 1.6) + .38 * res(bright, 1530, 2.4)
        body += .013 * noise(t, 2300, 5700) * smooth(t / attack)
        swell = np.interp(t / dur, [0, .33, .54, .84, 1], [.61, .84, .74, 1, .9])
        env = smooth((dur - t) / release) * swell * edges(t, .021, .016)
        x = level * (.89 if lead else 1) * unit(body) * env
        place(start + uniform(-.013, .013), x, seat + side * .29, .47)


def organ(start, dur, note, level, pan):
    """Slow resonant pipe, with a slightly unstable upper octave."""
    t = clock(dur)
    p = TAU * hz(note) * t
    source = np.sin(p) + .54 * np.sin(2*p + .42 + .25 * np.sin(6*t))
    source += .25 * np.sin(3.002*p) + .10 * np.sin(5.0007*p)
    env = (.73 + .27 * smooth(t / dur)) * edges(t, .35, .39)
    place(start, unit(source) * env * level, pan, .26)


def horn(start, dur, note, level, pan, attack=.55):
    """Bank of low brass with a lip crescendo and softly saturating bell."""
    t = clock(dur)
    f = hz(note)
    swell = edges(t, attack, .56) * (.69 + .31 * smooth(t / (dur * .68)))
    acc = np.zeros_like(t)
    for _ in range(5):
        drift = .0017 * np.sin(t * uniform(2.1, 4.3) + uniform(0, TAU))
        slope = 1 + uniform(-.004, .004) + drift - .026 * np.exp(-t / .094)
        p = phase(f * slope) + uniform(-.54, .54)
        acc += np.tanh((1.35 + .94 * swell) * np.sin(p) + .36 * np.cos(2*p + .67))
    body = acc + 1.3 * res(acc, 410, 1.3) + .8 * res(acc, 890, 1.85)
    x = unit(filt(body, 1200)) * swell
    place(start, x * level, pan, .33)


def bell(start, note, level, pan, length=3.8, muted=False):
    """A struck glass / piano hybrid with progressively damped partials."""
    t = clock(length)
    p = TAU * hz(note) * t
    y = np.zeros_like(t)
    partials = [(1, 1), (2.003, .41), (3.004, .18), (4.011, .116),
                (5.036, .086), (6.041, .042), (8.09, .032)]
    for ratio, gain in partials:
        decay = length / (3.7 * np.sqrt(ratio))
        y += gain * np.sin(p * ratio + uniform(0, TAU)) * np.exp(-t / decay)
    y += .11 * noise(t, 900, 4500) * np.exp(-t / .024)
    x = filt(y, 1450) if muted else y
    place(start, x * level * edges(t, .012 if muted else .006, .065), pan,
          .36 if muted else .82)


def drum(start, level, pan=0, f=52):
    t = clock(2.1)
    p = phase(f * (1 + .87 * np.exp(-t / .062) + .24 * np.exp(-t / .25)))
    drumhead = (.77 * np.sin(p) + .32 * np.sin(1.546 * p) * np.exp(-t/.17)
                + .17 * np.sin(2.38 * p) * np.exp(-t/.042))
    air = .13 * noise(t, 63, 380) * np.exp(-t/.34)
    hit = .11 * noise(t, 450, 3500) * np.exp(-t/.035)
    sound = drumhead * np.exp(-t / .38) + air + hit
    place(start, sound * level * edges(t, .004, .21), pan, .28, fx)


def flyby(peak, span, level, direction=1):
    """Falling resonances, approaching turbine and swept stereo image."""
    t = clock(2 * span)
    dt = t - span
    distance = np.sqrt((dt / (span * .18)) ** 2 + 1)
    movement = np.tanh(2.7 * dt / span)
    p = phase((1 - .35 * movement) * uniform(140, 170))
    shape = edges(t, .32 * span, .37 * span) / (distance ** 1.38)
    wind = .7 * noise(t, 55, 321) + .21 * noise(t, 480, 2800) / distance
    wind += .063 * noise(t, 2500, 9700) / distance
    hum = .34 * np.sin(p) + .17 * np.cos(2.991*p) + .076 * np.sin(7.013*p)
    place(peak - span, level * shape * (wind + hum), .83 * movement * direction, .26, fx)


def ignition(start, pan, strength):
    t = clock(3.2)
    p = phase(41 + 29 * np.exp(-t / .18))
    grit = noise(t, 34, 172) + .28 * noise(t, 257, 1140)
    spit = noise(t, 1350, 8200) * np.exp(-t/.104)
    thrust = .14 * np.tanh(1.37 * np.sin(p)) + .072 * grit + .055 * spit
    place(start, strength * thrust * edges(t, .025, .55) * np.exp(-t / 1.17), pan, .34, fx)
    drum(start, strength * .34, pan * .29, 42)
    t = clock(1.15)
    launch = np.sin(phase(64 + 280 * (t / 1.15) ** 2))
    launch = .12 * launch + noise(t, 190, 1240) * .27 + noise(t, 3000, 7200) * .12
    place(start - .84, strength * .048 * launch * edges(t, .78, .30), pan, .35, fx)


def space(start, dur, level, climb):
    t = clock(dur)
    for s in (-1, 1):
        rumble = noise(t, 24, 113) + .46 * noise(t, 130, 500)
        wind = noise(t, 460, 2200) * .14 + .047 * noise(t, 1450, 12600)
        drift = (1 + .13 * np.sin(4.6 * t + s) + .08 * np.cos(t * 8.2))
        x = (rumble + wind * (1 + .35 * climb)) * drift
        env = (1 + climb * smooth(t / dur)) * edges(t, dur * .52, min(.78, dur*.3))
        place(start, level * x * env, .81 * s, .13, fx)


def fold(start, dur, level):
    """Rising octave streams, surrounded by sliding bands of filtered air."""
    t = clock(dur)
    path = t / dur
    for k in range(-4, 5):
        hz_curve = hz(50) * 2 ** (k + 3.4 * path ** 1.6)
        center = np.log2(hz_curve / 440)
        weight = np.exp(-.55 * center ** 2)
        drift = np.sin(6.15 * t + k * 2.86)
        phase_warp = phase(hz_curve * (1 + drift * .0034))
        wave = np.sin(phase_warp + 1.7 * np.sin(phase_warp * .25))
        wave += .68 * noise(t, 270, 2900)
        place(start, wave * weight * edges(t, 1.8, .5) * level, .67 * drift, .5, fx)


# Prologue. A long D pedal under the close hull pass and a suspended ninth.
space(-1.5, 7.8, .012, -.35)
organ(-.24, 5.8, 26, .062, 0)
horn(-.16, 4.95, 38, .044, -.22, 1.72)
for note, level, pan in [(45,.021,.12),(57,.019,.25),(64,.011,-.21),(65,.007,-.47)]:
    bow(.28, 5.34, note, level, pan, attack=1.8, release=1.32)
for peak, span, level in [(.69,1.06,.037),(1.55,.83,.024),(2.74,1.43,.047),
                         (3.53,.67,.023),(4.53,1.42,.064)]:
    flyby(peak, span, level)
for at, key, vol, pos in [(1.11,69,.053,-.27),(2.91,76,.033,.32),(4.11,77,.025,.05)]:
    bell(at, key, vol, pos, 4.68)

# The lens opens. A quiet variation of the three notes from the opening.
drum(5.025,.225,f=37)
space(4.3, 6.66, .007, 1.1)
fold(5.02, 5.38, .0092)
organ(4.84, 5.55, 22, .062, 0)
organ(5.31, 4.95, 34, .038, .05)
for key, seat, weight in [(41,.19,1.23),(50,-.24,1.03),(57,.34,1),(62,-.43,.63),(69,-.26,.48)]:
    bow(4.83, 5.77, key, .021 * weight, seat, attack=1.15, release=1.16)
for i, pitch in enumerate([65,72,74,69]):
    bell(5.55 + i * 1.2, pitch, .064, (-1)**i * .25)
for i in range(18):
    bell(5.5 + i * .263 + uniform(-.065,.065), rng.choice([77,81,84,89,93]),
         uniform(.002,.009), uniform(-.85,.85), 2.05)

# Burn sequence. Three separate nozzles emerge out of the chord.
for onset, pan, level in [(10.35,-.47,.84),(10.95,.47,.91),(11.55,0,1.1)]:
    ignition(onset, pan, level)
space(11.08, 4.41, .012, 1.34)
fold(11.12, 4.35, .013)
flyby(14.94, 1.62, .067, -1)
space(14.58, 9.46, .012, 1.39)
fold(15.78, 7.94, .016)
for i in range(9):
    flyby(15.35 + i*.851 + uniform(-.15, .15), uniform(.5,1.1), .019, (-1)**i)

# 100 BPM. Strings, pedal, soft ostinato, low brass in octaves, then the theme.
# (bar, root, middle strings, eighth-note voicing, overall dynamics)
bars = [
    (10.35,24,[43,48,52,55,62,67], [48,55,60,64,55,62,60,55],.65),
    (12.75,26,[45,50,53,57,64,69], [50,57,62,65,57,64,62,57],.79),
    (15.15,22,[41,46,50,53,57,65], [46,53,58,62,53,65,62,58],.97),
    (17.55,29,[41,48,53,57,60,65], [48,53,57,60,53,65,60,57],1.05),
    (19.95,24,[43,48,52,55,62,67], [48,55,60,64,55,67,64,60],1.11),
    (22.35,26,[45,50,53,57,64,69], [50,57,62,65,57,64,62,57],1.27),
]
for i, (at, root, chord, pattern, strength) in enumerate(bars):
    organ(at-.15,2.75,root,.088*strength,0)
    horn(at-.26,2.98,root+12,.059*strength,.12,.44)
    horn(at-.21,2.86,chord[0],.038*strength,-.23,.61)
    for j, key in enumerate(chord):
        level = [.028,.026,.024,.02,.014,.012][j]
        bow(at-.35,3.11,key,strength*level,[.26,.13,-.21,.44,-.46,-.32][j])
    for j, key in enumerate(pattern):
        hit = at + j*.3
        if hit > 22.88:
            break
        velocity = strength * (1 if j in (0,3,6) else .67) * uniform(.85,1.05)
        bell(hit + uniform(-.006, .006),key,.098*velocity,.28*(-1)**j,.71,True)
        if i >= 2:
            bell(hit + .15,key+12,.033*velocity,.32*(-1)**(j+1),.53,True)
    if i:
        drum(at,.37*strength,f=hz(root))
        drum(at+.903,.18*strength,.17,f=73)
        drum(at+1.503,.16*strength,-.14,f=61)
        if i >= 2:
            drum(at+2.1,.19*strength,.12,f=81)
            drum(at+2.265,.11*strength,-.24,f=93)

for beat, span, pitch, level in [
    (11.55,1.2,69,.027),(12.75,1.8,76,.03),(14.55,.6,77,.026),
    (15.15,1.8,74,.044),(16.95,.6,72,.037),(17.55,1.2,69,.042),
    (18.75,1.2,72,.048),(19.95,1.8,79,.048),(21.75,.6,76,.043),
    (22.35,1.8,81,.05),
]:
    bow(beat-.16, span+.45, pitch, level, -.075, True, .24, .35)
    bell(beat,pitch,.061,.14,2.7)
    if beat >= 15:
        horn(beat-.18,span+.57,pitch-12,level*.72,.13,.23)

# One last swell, cut its reverberation at 23.000 s with the rest of the score.
space(19.7,4.5,.013,2.1)
drum(22.788,.38,f=51)
for side in (-1,1):
    t = clock(1.48)
    spray = .35 * noise(t,170,1500) + .22 * noise(t,1560,7600)
    place(21.87,.091 * spray * edges(t,1.17,.2),.85*side,.2,fx)


def reverb(bus, duration, cutoff, low, predelay, wet):
    # Damped stereo convolution. Opposite wall leakage and distinct early reflections.
    t = clock(duration)
    out = np.zeros_like(bus)
    source = filt(bus, low, "high", 2)
    for side in range(2):
        ir = rng.standard_normal(len(t)) * np.exp(-6.9*t / duration)
        ir *= smooth((t-predelay) / (duration * .024))
        ir = filt(ir, cutoff)
        ir /= np.linalg.norm(ir)
        for m in (1.21,1.73,2.51,3.42,4.22):
            ir[int(SR*predelay*m*uniform(.93,1.07))] += uniform(.06,.17)
        feed = .77 * source[:,side] + .23 * source[:,1-side]
        out[:,side] = dsp.fftconvolve(feed,ir)[:len(bus)]
    return wet * out


t = clock(23)
track = music + fx + reverb(hall,4.82,4900,175,.041,.59)
track = filt(track,22,"high",2)
# Low end stays near the screen centre, including on headphones.
side = track-track.mean(axis=1,keepdims=True)
bass = dsp.sosfiltfilt(dsp.butter(2,125,fs=SR,output="sos"),side,axis=0)
track += .23 * side - .93 * bass
track *= (np.interp(t,[0,5,10.1,11.8,15,16,20,22.7],[1.02,1.02,1,.92,.87,.84,.90,.99])
          * edges(t,.065,.006))[:,None]
film[:len(t)] = 1.07 * np.tanh(track * 1.12)

# Close cockpit microphone. Slower playback, conversational caesura and short reflections.
dry, rate = sf.read(ROOT / "dialogue.wav")
assert rate == 24000 and dry.ndim == 1
split = round(.824 * rate)
dry = np.r_[dry[:split] * edges(np.arange(split)/rate,.003,.005),
            np.zeros(round(.085*rate)), dry[split:] * edges(np.arange(len(dry)-split)/rate,.005,.008)]
voice = dsp.resample_poly(dry, 16, 7)
voice = filt(filt(voice,76,"high",2),8600)
voice += .18 * res(voice,162,1.1) + .15 * res(voice,2550,1.32)
t = np.arange(len(voice))/SR
# Mild, slow compression and matching aspirated texture in the quiet syllables.
env = np.sqrt(abs(dsp.sosfiltfilt(dsp.butter(2,9,fs=SR,output="sos"),voice**2)))
voice *= np.clip((.06 / (.009+env))**.46,.52,1.74)
voice += .037 * env * noise(t,1650,6400)
voice = .073 * unit(voice) * edges(t,.012,.045)
voice = .41 * np.tanh(voice/.41)
assert 27.35+len(t)/SR < 29.70
cabin = np.zeros((round(SR*2.45),2))
cabin[round(.05*SR):round(.05*SR)+len(t)] = voice[:,None]
cabin += reverb(cabin,.365,5400,225,.010,.097)
t = clock(2.45)
for side in range(2):
    cabin[:,side] += edges(t,.11,.31) * (.00083 * noise(t,103,340) + .00024*noise(t,600,2800))
film[round(27.3*SR):round(29.75*SR)] = cabin * edges(t,.015,.087)[:,None]

assert not np.any(film[23*SR:round(27.3*SR)]) and not np.any(film[round(29.75*SR):])
print("dBFS peak",round(20*np.log10(np.max(abs(film))),2))
print("rms dB by second",np.round([20*np.log10(rms(b)) for b in np.split(film,30)],1))
assert np.max(abs(film)) < .93
sf.write(ROOT / "mix.wav",film,SR,subtype="PCM_24")
