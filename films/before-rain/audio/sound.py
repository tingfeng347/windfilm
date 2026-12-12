# /// script
# requires-python = ">=3.12,<3.13"
# dependencies = ["numpy==2.5.5", "scipy==1.18.1", "soundfile==0.14.0"]
# ///
"""《雨停之前》 · 720-frame stereo sound design. No recordings or sample banks."""
from pathlib import Path
import numpy as np
from scipy import signal
import soundfile as sf

SR, DUR = 48_000, 30
TAU = 2 * np.pi
rng = np.random.default_rng(20891212)
rand = rng.uniform
out = np.zeros((DUR * SR, 2))
street = np.zeros_like(out)
sky = np.zeros_like(out)


def span(duration):
    return np.arange(round(SR * duration)) / SR


def unit(x):
    return x / np.sqrt(np.mean(x * x) + 1e-20)


def smooth(u):
    u = np.clip(u, 0., 1.)
    return u * u * (3 - 2 * u)


def envelope(t, attack=.005, release=.015):
    return smooth(t / attack) * smooth((t[-1] - t) / release)


def drift(t, rate=1.):
    # Interpolate independent samples with zero derivative at each join.
    q = t * rate
    j = q.astype(int)
    blend = smooth(q - j)
    v = rand(-1., 1., j[-1] + 2)
    return v[j] * (1 - blend) + v[j + 1] * blend


def band(x, lo, hi, order=2):
    sos = signal.butter(order, [lo, hi], fs=SR, btype='bandpass', output='sos')
    return signal.sosfilt(sos, x, axis=0)


def air(t, lo, hi):
    return unit(band(rng.normal(size=len(t)), lo, hi))


def phase(hz):
    return np.cumsum(hz) * (TAU / SR)


def put(at, wave, p=0., wet=.0, room=sky):
    """Stereo equal-power panning. Preserve alignment for events already in motion at frame 0."""
    offset = round(at * SR)
    a, b = max(0, -offset), min(len(wave), len(out) - offset)
    if b <= a:
        return
    segment = slice(offset + a, offset + b)
    p = np.asarray(p)
    if p.ndim:
        p = p[a:b]
    for ch, side in enumerate((-1, 1)):
        x = wave[a:b] * np.sqrt(1 + p * side)
        out[segment, ch] += x
        if wet:
            room[segment, ch] += x * wet


def space(bus, duration, initial, top):
    """Diffuse, spectrally damped reflection tails. Independent early wall taps per side."""
    t = span(duration)
    for ch in (0, 1):
        tail = (air(t, 60, top) * np.exp(-9 * t / duration)
                + air(t, 75, 1200) * .7 * np.exp(-6 * t / duration))
        tail *= smooth((t - initial) / .05) * envelope(t, .005, .06)
        tail /= np.sqrt(tail @ tail)
        for delay, gain in ((1., .36), (1.85, -.23), (2.66, .14), (3.73, .13)):
            tail[int((delay * initial + rand(.001, .008)) * SR)] += gain
        dry = .76 * bus[:, ch] + .35 * bus[:, 1 - ch]
        out[:, ch] += signal.oaconvolve(band(dry, 65, top), tail)[:len(out)]


def spray(at, duration, density, level, p, width=.27, reverse=False):
    """Sparse beads. Individual air bubbles chirp upwards with different radii and lifetimes."""
    for _ in range(density):
        u = rand()
        offset = duration * u * u
        f = np.exp(rand(np.log(710), np.log(4880)))
        decay = rand(.002, .009) * (1650 / f)**.55
        t = span(6 * decay)
        shape = np.exp(-t / decay) * smooth(t / .00036)
        body = np.sin(TAU * f * t * (1 + rand(.04, .21) * t / decay))
        click = rng.normal(size=len(t)) * .19 * np.exp(-t / .0014)
        bead = level * rand(.11, 1.) * shape * (body + click) * (1 - .83 * u)
        pan = np.clip(p + rand(-width, width), -.98, .98)
        if reverse:
            put(at - offset - t[-1], bead[::-1], pan, .43, sky)
        else:
            put(at + offset, bead, pan, .29, street)


def downpour():
    # Concentric acoustical layers from diffuse far-field rainfall to close umbrella impacts.
    t = span(8.2)
    for side in (-1, 1):
        rain = (.021 * air(t, 260, 1900) + .014 * air(t, 1000, 5100)
                + .009 * air(t, 4200, 10500) + .015 * air(t, 85, 370))
        gust = 1 + .14 * drift(t, .92) + .08 * drift(t, 5.9) + .044 * drift(t, 20)
        put(-.5, rain * gust, side * .88)
    for _ in range(91):
        t = span(rand(.09, .48))
        wash = air(t, rand(300, 1900), rand(2500, 9000))
        put(rand(-.5, 7.43), wash * envelope(t, .038, t[-1] * .86)
            * rand(.002, .013), rand(-1., 1.))
    # Raindrops slipping off the eaves.
    for _ in range(51):
        spray(rand(-.13, 7.43), rand(.07, .36), rng.integers(5, 34),
              rand(.009, .054), rand(-.97, .97))
    # Different impact positions excite different modes of the same wet membrane.
    # Generate a few families of impulse responses, then convolve independent trains.
    t = span(7.9)
    for family in range(18):
        x = span(.083)
        f = rand(190, 550)
        hit = (.40 * air(x, 520, 4300) * np.exp(-x / rand(.0008, .0036))
               + .23 * air(x, 4100, 10600) * np.exp(-x / rand(.0005, .0031)))
        for ratio, amplitude in ((1., .54), (1.59, .4), (2.2, .33), (2.94, .19), (4.18, .14)):
            tau = rand(.005, .018) / np.sqrt(ratio)
            hit += amplitude * rand(.26, 1.) * np.sin(TAU * f * x * ratio + rand(0, TAU)) * np.exp(-x / tau)
        hit *= smooth(x / .00021) * envelope(x, .00021, .003)
        train = np.zeros(len(t))
        n = rng.integers(102, 450)
        k = rng.integers(0, len(t), n)
        train[k] = .012 + .99 * rng.random(n)**5
        gate = (.95 + .22 * drift(t, 2.8) + .12 * drift(t, 11.))
        patter = signal.oaconvolve(train, hit)[:len(t)] * gate
        put(-.28, .023 * patter, rand(-.95, .95), .12, street)


def passing(closest, duration, speed, setback, level, direction, motor):
    """Moving point source. Compute pitch and envelope using retarded time at the listener."""
    t = span(duration)
    travel = (t - duration / 2) * speed
    r = np.hypot(travel, setback)
    tau = t - (r - setback) / 343.
    pan = direction * travel / r * .95
    swell = (setback / r)**1.13 * envelope(t, .39, .52)
    motor_phase = TAU * (motor * tau + 1.7 * tau**2)
    hum = (np.sin(motor_phase) + .47 * np.sin(motor_phase * 2.006)
           + .15 * np.sin(motor_phase * 5.006) + .056 * np.sin(motor_phase * 11.014))
    wheels = (.73 * air(t, 51, 180) + .53 * air(t, 205, 520)
              + .44 * air(t, 680, 1890) + .31 * air(t, 1800, 4800))
    put(closest - duration / 2, level * (.61 * hum + wheels) * swell, pan, .41, street)


def traffic():
    t = span(8.)
    put(-.32, (.042 * air(t, 24, 110) + .018 * air(t, 93, 240)) * (.88 + .16 * drift(t, .7)))
    passing(.84, 4.9, 14, 9, .038, 1, 84)
    passing(3.53, 5.55, 21, 12, .052, -1, 73)
    passing(5.4, 4.8, 17, 18, .024, 1, 126)
    passing(7.31, 4.7, 15, 13, .033, -1, 102)
    # A pair of distant horn blasts, behind a curtain of spray.
    for at, duration in ((1.87, .36), (2.35, .58)):
        t = span(duration)
        for tone in (328, 417):
            q = phase(tone * (1 - .009*t - .025*np.exp(-t / .031)))
            note = np.tanh(1.6 * np.sin(q) + .38 * np.sin(2*q))
            put(at, .0082 * note * envelope(t, .064, .102), -.52, .86, street)


def skid():
    """A gust pushes an open canopy along the gutter; three ribs strike uneven asphalt."""
    t = span(6.15)
    speed = np.interp(t, [0, .48, 1.25, 2.16, 2.67, 3.59, 4.35, 4.84, 5.51, 5.82],
                      [.61, .95, .68, .5, .91, .7, .84, .43, .31, 0.])
    pan = .24 - .48 * smooth(t / 5.8)
    gust = (.027 * air(t, 48, 164) + .016 * air(t, 200, 590)) * (1 + .3*drift(t, 3))
    put(0, gust * speed, pan, .16, street)

    # Wet film against a rough surface alternates between sliding and sticking.
    rough = (1 + .48 * drift(t, 18.) + .36 * drift(t, 57.) + .19 * drift(t, 160.))
    glide = .023*air(t, 310, 1100) + .021*air(t, 1410, 4240) + .011*air(t, 4300, 8300)
    flex = phase(136 + 125*speed + 21*drift(t, 5.) + 13*drift(t, 28.))
    body = .015 * (np.sin(flex) + .49 * np.sin(flex*2.94)) + .019*air(t, 218, 393)
    put(0, (glide + body) * rough * speed**1.25, pan, .24, street)

    # Puddles and runoff along the path, with no regular beat.
    for at, length, amp in ((.08, 1.48, .041), (1.95, .91, .022), (2.59, .83, .039),
                             (3.55, 1.31, .045), (5.06, .74, .017)):
        x = span(length)
        u = smooth(x / length)
        p = np.interp(at + x, t, pan)
        surge = air(x, 130, 620) + .73*air(x, 760, 2600) + .34*air(x, 2810, 6300)
        wash = surge*amp*envelope(x, length*.38, length*.66)*(1+.32*drift(x, 13))
        put(at, wash, p + .14*u, .18, street)
        for _ in range(8):
            dt = rand(0., length*.83)
            spray(at + dt, .14, rng.integers(8, 25), 1.3*amp, np.interp(dt, x, p))

    # Uneven catches on a grate. Metal contacts ring out longer than the plastic scrape.
    for at, gain in ((.771, .069), (.833, .038), (2.197, .041), (3.949, .084),
                     (3.995, .049), (4.119, .028), (5.504, .046), (5.633, .024)):
        x = span(.43)
        metal = .77 * air(x, 842, 5310) * np.exp(-x/.008)
        for f, amp in ((376, .5), (831, .64), (1837, .49), (3910, .31)):
            mode = np.sin(TAU*x*rand(.994, 1.006)*f)
            metal += amp * mode * np.exp(-x/rand(.03, .093))
        put(at, gain*metal*envelope(x, .00042), np.interp(at, t, pan), .39, street)


def arrest():
    # The close-up droplet has a longer, descending liquid resonance.
    t = span(.73)
    q = phase(472 + 1278*np.exp(-t / .074) + 79*np.exp(-t / .32))
    sound = (np.sin(q) + .2 * np.sin(1.59*q) + .13*np.sin(2.2*q)) * np.exp(-t / .135)
    put(6.85, .131 * sound * envelope(t, .009), -.06, .57, street)
    t = span(.6)
    swell = (.054*air(t, 49, 190) + .017*air(t, 200, 830))
    put(6.865, swell * smooth(t / .575) * envelope(t, .033, .007))
    # Damp high frequencies over the last half-second, without slowing the entire soundscape.
    space(street, 1.27, .033, 5700)
    s = slice(round(6.85*SR), round(7.45*SR))
    filtered = band(out[s], 22, 970, 3)
    out[s] += (filtered - out[s]) * (.90 * smooth(t/.57))[:, None]
    out[s] *= smooth((.6 - t)/.012)[:, None]
    out[s.stop:] = 0.


def rising_droplets():
    # Freeze the reflection of the original drop and spread its modes across the street.
    for i, ratio in enumerate((1., 1.59, 2.2, 2.94, 4.18)):
        for side in (-1, 1):
            t = span(7.75)
            p = phase(118 * ratio * (1 + side*.0017 + .004*drift(t, .49)
                                     + .17*smooth((t - 3.75) / 4.1)))
            glass = np.sin(p + .41 * np.sin(1.49 * t + i)) + .24*np.sin(2*p)
            glass *= envelope(t, 2.1 + i * .27, 2.66) * (.84 + .16 * drift(t, 1.2))
            put(11 + .12*i, .0085 * glass / ratio, side*.67, .49 if i == 0 else .78)
    t = span(6.75)
    center = np.sin(phase(89.1 + 2.1*smooth((t - 2.8)/3.1)))
    put(11, .022*center*envelope(t, 1.94, 2.86))
    for _ in range(43):
        at = rand(12.32, 17.46)
        duration = rand(.21, 1.47)
        t = span(duration)
        pan = rand(-.89, .89)
        fr = rng.choice([353., 469., 522., 748., 940., 1049., 1402.]) * rand(.994, 1.006)
        q = phase(fr * (1 + .006*drift(t, 2.8) - rand(.018, .136)*np.exp(-t/.16)))
        bead = np.sin(q) + .086*np.sin(q*2.2) + .16*air(t, fr*.8, fr*1.29)
        put(at, rand(.001, .008)*bead*envelope(t, .68*duration, .37*duration),
            pan * (1 - .23 * t / duration), .79)
    for _ in range(35):
        at = rand(13.24, 17.98)
        pan = rand(-.96, .96)
        spray(at, rand(.21, .67), rng.integers(8, 37), rand(.011, .039), pan, reverse=True)
        t = span(rand(.12, .49))
        plume = air(t, 180, 1800) + .51*air(t, 1100, 5500)
        put(at - t[-1], .0059 * plume * envelope(t, t[-1]*.85, .05), pan, .53)
    # The last film of water separates from the rim and the ribs spring free.
    t = span(.57)
    unstick = np.sin(phase(150 + 425*smooth(t/.34))) * np.exp(-t/.12)
    drip = np.sin(phase(827 + 311*smooth((t-.047)/.065))) * np.exp(-np.abs(t-.047)/.029)
    release = (.041*unstick + .039*drip)*envelope(t, .006)
    put(15.25, release, .12)
    put(15.31, release*.19, -.47)
    put(15.39, release*.11, .54)
    for at, level in ((15.302, .077), (15.378, .048)):
        t = span(.24)
        x = air(t, 540, 4200) * .48 * np.exp(-t / .0042)
        for f in (376, 831, 1837, 3910):
            x += .36 * np.sin(TAU*t*f)*np.exp(-t / rand(.014, .04))
        put(at, x*level*envelope(t, .00052), .22, .41)
    t = span(1.65)
    lift = air(t, 98, 360) + .51*air(t, 620, 3100)
    put(15.28, .023 * lift * (1 + .35*drift(t, 11.4)) * envelope(t, .51, 1.09), .21-.38*t, .4)


def strain(start, length, base, p, level, bend, flutter):
    """Excite modes of resonant plates with dry friction and very short, irregular stutters."""
    t = span(length)
    rub = drift(t, flutter)
    tension = (1 + .23*rub + .18 * drift(t, 16.)) * envelope(t, .13 * length, .63 * length)
    stress = 1 + bend * smooth(t / (.8*length)) + .016*rub + .007*drift(t, 31.)
    body = np.zeros_like(t)
    for ratio, amount in ((1, .7), (1.4, .61), (2.08, .44), (3.63, .26), (6.15, .15), (8.3, .09)):
        f = base * ratio
        mode = np.sin(phase(f * stress) + .4 * drift(t, 110.))
        excitation = .53 * air(t, f*.87, f*1.15)
        body += amount * (mode + excitation) * (.71 + .27 * drift(t, 8.5))
    put(start, level * np.tanh(1.46 * body) * tension, p * (1 - .5*t/length), .61)


def ascent():
    # Acceleration is continuous from the first lifted droplets to the cloud break.
    # The distortion carries audible overtones of the 16 Hz field onto small speakers.
    t = span(12.47)
    g = np.interp(t, [0, 2.8, 4.15, 8, 10.38, 10.71, 11.34, 12.47],
                  [0., .088, .36, .72, 1., .61, .46, .18])
    q = phase(14.1 + 2.42 * smooth(t/10.7) + .11 * drift(t, .73))
    field = .079*np.sin(q) + .109*np.sin(2*q) + .042*np.sin(3*q+.4)
    field += .024*np.sin(5*q + .33 * np.sin(.68*t)) + .017*np.sin(7*q)
    put(13.29, g * field * envelope(t, 1.7, 1.07))
    # Reflections of passing vehicles, drone rotors and sign joints.
    strain(17.87, 1.83, 215, -.79, .044, -.19, 8.)
    strain(19.46, 2.17, 97, .69, .062, .16, 13.2)
    strain(21.21, 1.76, 142, -.62, .044, -.36, 8.6)
    t = span(2.1)
    rot = phase(87 + 34*drift(t, 1.1) + 28 * np.exp(-((t-.91)/.67)**2))
    motor = .020*np.sin(2*rot) + .006*np.sin(6*rot) + .003*np.sin(11*rot)
    blades = .021*air(t, 180, 750) * (1 + .74*np.sin(rot))
    put(18.1, (motor + blades) * envelope(t, .92, 1.12), -.8 * np.tanh(3*(t-1.02)), .42)
    for side in (-1, 1):
        t = span(8.53)
        level = np.interp(t, [0., .69, 1.4, 3., 6.8, 7.6, 8.05, 8.53],
                          [0., .23, .54, .6, .78, 1., .21, .0])
        turbulence = (.053*air(t, 35, 197) + .037*air(t, 162, 610)
                      + .024*air(t, 590, 1910) + .014*air(t, 1620, 6800))
        gust = (1 + .21 * drift(t, 2.) + .11 * drift(t, 6.) + .08 * drift(t, 27.))
        put(16.32, turbulence * level * gust, side * .87, .17)
    # Pass objects in quick succession, but leave clean gaps between gusts.
    for i, (at, duration, amp) in enumerate(((16.58, 1.31, .041), (17.77, .75, .045),
            (18.95, .67, .037), (20.06, .61, .044), (20.99, .52, .036),
            (21.8, .44, .027), (22.3, .36, .021), (23.08, 1.47, .044))):
        t = span(duration)
        u = (t/duration - .57)*5
        swoop = (air(t, 122, 490) + .42 * air(t, 650, 3700)
                 + .41*np.sin(phase(235 - 78*np.tanh(u))))
        put(at, amp * swoop/(1 + u*u) * envelope(t, .17*duration, .16*duration),
            (-1)**i*.91*np.tanh(u), .31)


def ring():
    # A deep stream of water rotating overhead, with a narrowing wash at the cut to black.
    for side in (-1, 1):
        t = span(6.47)
        u = t + 23.53
        intensity = np.interp(u, [23.53, 24.2, 24.76, 26.51, 27.23, 28.15, 29.58, 30],
                              [0, .09, .54, .77, .42, .83, .66, 0])
        veil = (.033*air(t, 29, 139) + .021*air(t, 105, 430) + .014*air(t, 440, 1930)
                + .007*air(t, 2200, 6100))
        put(23.53, veil * (1 + .18*drift(t, 1.7)) * intensity,
            .78*side + .17*np.sin(2.09*t), .44)
    # Suspended pressure before the machine engages.
    t = span(3.47)
    bass = phase(32.7 - .67*t + .23*drift(t, .87))
    swell = .081 * np.sin(bass) + .039*np.sin(2*bass+.38) + .027*np.sin(3*bass+.71)
    put(24.02, swell * envelope(t, .42, .62))
    for side in (-1, 1):
        q = phase(48.96 + side*.2 + .61*drift(t, .91))
        chord = np.sin(q*2) + .47*np.sin(q*3.011) + .28*np.sin(q*4.034) + .19*np.sin(q*6.162)
        put(24.12, .023*envelope(t, .77, .61)*chord, .77*side, .78)
    strain(24.53, 2.72, 76, .26, .048, -.17, 5.1)
    # A breath inwards.
    t = span(.73)
    hush = .038*air(t, 97, 460) + .023*air(t, 680, 2770)
    put(26.43, hush * smooth(t/.65)*envelope(t, .22, .089), 0., .13)
    # Shock front, infrasonic piston, multiple detuned rings and entrained air.
    t = span(2.8)
    bite = np.exp(-t/.099)
    front = (.125*air(t, 72, 222) + .084*air(t, 225, 975) + .041*air(t, 1200, 6200))
    put(27.2, front * bite * envelope(t, .006), .0, .47)
    q = phase(28.1 + 54*np.exp(-t/.051) + 9.2*np.exp(-t/.99) + .27*drift(t, 1.82))
    env = np.interp(t, [0., .023, .27, .68, 1.27, 2.04, 2.38, 2.8],
                    [0., 1., .83, .92, .82, .61, .45, .18])
    piston = (.077*np.sin(q/2) + .22*np.sin(q) + .097*np.sin(2*q+.58) + .037*np.sin(4*q+1.13))
    put(27.2, piston * env * envelope(t, .023, .33))
    for side in (-1, 1):
        p = phase(39 - 4.2*t + 14*np.exp(-t/.24) + .83*drift(t, 3.37) + .55*side)
        wave = np.zeros_like(t)
        # Same inharmonic ratios as the rain on the umbrella, heard on an enormous scale.
        for ratio, amp in ((1, .53), (1.59, .73), (2.2, .68), (2.94, .56), (4.18, .33),
                           (5.76, .24), (8.87, .19), (12.03, .13), (21.4, .085)):
            wave += amp * np.sin(p*ratio + .41*drift(t, 19.)) * (1 + .22*drift(t, 6.))
        grind = np.tanh(1.4 * wave + .44 * air(t, 84, 871))
        grit = .037*air(t, 260, 1290) + .017*air(t, 1540, 3800)
        roar = .148*grind + (.76 + .56*np.sin(p/4.3)) * grit
        put(27.2, roar * env * envelope(t, .084, .56), side*.81, .49)
    strain(27.31, 2.36, 184, -.55, .068, -.39, 16.2)
    strain(27.51, 2.12, 119, .66, .062, -.47, 13.4)


def master():
    # Trim the room send and bass at the precise boundaries after rendering the reflections.
    space(sky, 4.3, .074, 4900)
    t = span(DUR)
    mix = band(out, 11.5, 18300, 3)
    mix *= envelope(t, .018, .33)[:, None]
    end = round(7.45*SR)
    mix[end-192:end] *= smooth(np.linspace(1., 0., 192))[:, None]
    mix[end:11*SR] = 0.
    # Headroom and soft peak control before AAC encoding.
    mix = .82 * np.tanh(1.31 * mix / .82)
    path = Path(__file__).with_name('mix.wav')
    sf.write(path, mix, SR, subtype='PCM_24')
    check, sr = sf.read(path)
    assert sr == SR and check.shape == (1440000, 2)
    assert not np.any(check[round(7.45*SR):11*SR])
    peak = 20*np.log10(np.max(np.abs(signal.resample_poly(check, 4, 1, axis=0))))
    print(f'{path.name}   {sr} Hz   {len(check)} frames   peak {peak:.2f} dBTP (4x)')
    for lo, hi in [(0, 6.85), (6.85, 7.45), (11, 13.2), (13.2, 17), (17, 24),
                   (24, 27.2), (27.2, 29.58), (29.58, 30)]:
        x = check[round(lo * SR):round(hi * SR)]
        rms = 10*np.log10(np.mean(x*x))
        crest = 20*np.log10(np.max(np.abs(x))) - rms
        corr = np.corrcoef(x.T)[0, 1]
        print(f'{lo:5.2f} – {hi:5.2f} s   {rms:6.1f} dBFS   crest {crest:4.1f} dB   L/R r={corr:.2f}')
    assert peak < -1.1


if __name__ == '__main__':
    downpour()
    traffic()
    skid()
    arrest()
    # Locked random take for the second cue. Re-editing the street must leave
    # the glass harmonics, flight, ship and their shared reverb unchanged.
    rng.bit_generator.state = {
        "bit_generator": "PCG64",
        "state": {"state": 27743590899140763697792196949648829851,
                  "inc": 86126265749922531973165295926420171281},
        "has_uint32": 1,
        "uinteger": 1248824192,
    }
    rising_droplets()
    ascent()
    ring()
    master()
