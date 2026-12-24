"""《日出维修员》 · 交班。A felt piano, four cellos, two violas and double bass.

All times are in seconds at picture speed. Key numbers use the MIDI convention.
The first four melody notes return as the camera moves away from the technician.
"""
import numpy as np
import sys
import subprocess as sp
from sound import ROOT, WORK, N
from sound import SR, TAU, Track, cache, env, fade, filt, hz, norm, peak, ramp, rms, space, time


def key(track, start, note, strength, pedal=4.8, colour=.5):
    """Stiff duplex strings with split decays, a soft hammer and a damper."""
    rng = track.rng
    f = hz(note) * 2**(((note-60)/26)**3*.0036)
    t = time(min(pedal+.44, 30.3-start))
    nwire = 1 if note < 35 else 2 if note < 52 else 3
    B = .0001025 * (1+((note-48)/22)**2) * rng.uniform(.87, 1.14)
    struck = rng.uniform(.120, .134)
    hard = .46+.26*colour+.19*min(strength/.05, 1.1)
    # Two or three nearly unison strings beat against one another. The small
    # inharmonicity makes a stretched upper octave less like an electronic bell.
    s = np.zeros_like(t)
    wires = [.0000, rng.uniform(.00044,.00126), -rng.uniform(.00046,.00113)]
    phases = rng.uniform(-1.64,1.64,26)
    high = ramp((note-45)/28)
    for j in range(nwire):
        for i in range(1,min(23,int(12800/f))+1):
            freq = i*f*np.sqrt((1+B*i*i)/(1+B))*(1+wires[j])
            if freq>14000:
                continue
            decay = (1.04+.71*(f/360)**.57)/(1.01+.49*hard)
            alpha = .67*decay*(1+.09*(i-1)**1.43) * rng.uniform(.861,1.12)
            a = np.sin(i*np.pi*struck)/(i**1.31)
            a *= np.exp(-.000119*freq/hard - .017*(i-1)**1.6) * rng.uniform(.8,1.11)
            a *= (1 if i!=1 else min(1,.36+f/411))
            a /= (1+.47*(i-1)*high+.06*(i-1))
            if i==1: a *= 1.13 + .2*high
            alpha *= (.874+.13*high)*(1 + (.31+.26*high)*(i-1))
            a *= (1+.22*np.exp(-((freq-904)/231)**2)+.21*np.exp(-((freq-210)/111)**2))
            if abs(a)<.00006:
                continue
            # The bridge first accepts the vertical vibration. The horizontal
            # component leaks away more slowly into the sounding board.
            n = min(len(t),round(SR*8.4/alpha))
            u=t[:n]
            decay = .24*np.exp(-u*(21.+i*2.1))+.39*np.exp(-u*alpha*2.62)+.37*np.exp(-u*alpha*.88)
            w = TAU * freq * u + phases[i] + j*.025 + .073*i*(1-np.exp(-u*39.))
            s[:n] += a * np.sin(w) * decay
    struck = .0029+.00173*min(1,246/f)
    s /= rms(s[:round(.145*SR)])
    s *= ramp(t/struck) * np.exp(-np.maximum(0,t-pedal)*13.)
    impact = track.air(t, 130, 2260) * np.exp(-t*65) + .46*track.air(t, 440, 5630)*np.exp(-t*145)
    # Felt compresses against the strings. The short wooden knock excites a row
    # of resonances in the bridge before the pitched part of the note blooms.
    thunk = np.zeros_like(s)
    for mode in [88,118,183,229,334,388,427,552,662,975,1290,2468,3901]:
        freq = mode*rng.uniform(.965,1.035)
        thunk += np.sin(TAU*freq*t+rng.uniform(-2,2))*np.exp(-t*(20+.011*freq))/(1+.0014*freq)
    s += .154*impact + (.095+.045*high)*thunk
    s += .095 * track.air(t,145,618)*np.exp(-t*23) + .021*track.air(t,1800,4720)*np.exp(-t*42)
    s += .011*track.air(t,120,1580)*np.exp(-np.abs(t-pedal)*65.)
    s = strength * filt(s, 4310+2300*hard) * fade(t,.0011,.063)
    pan = np.clip((note-59)*.013, -.46, .46)
    track.add(start, s, pan, .46)
    # A quiet cross-feed through the piano case and the raised pedal.
    box = .18*peak(s,214,3.)+.16*peak(s,475,2.8)+.11*peak(s,1191,4.2)
    track.add(start+.0083, box, -.67*pan, .75)


def bow(track, start, dur, note, strength, chair, attack=.66, release=.61, motion=0.):
    """Small bowed desk. The players have independent pressure, tuning and vibrato."""
    base = hz(note)
    rng = track.rng
    t = time(dur)
    for side in (-1,1):
        group = np.zeros_like(t)
        for player in range(2 if note>37 else 1):
            slow = np.sin(TAU*rng.uniform(.22,.57)*t+rng.uniform(0,TAU))
            v = np.sin(TAU*rng.uniform(4.73,5.59)*t + .34*slow + rng.uniform(0,TAU))
            depth = (.0034+.0016*motion) * ramp(t/.45)
            pitch = (1+rng.uniform(-.0036,.0036)+.00192*slow + depth*v
                     - rng.uniform(.005,.017)*np.exp(-t/.104))
            step = pitch*base/SR
            cycle = np.cumsum(step)+rng.uniform()
            u=cycle-np.floor(cycle)
            # Band-limit the slip between two stretches of sticking bow hair.
            raw = 2*u-1
            raw += np.maximum(0,1-u/step)**2 - np.maximum(0,1-(1-u)/step)**2
            raw -= .19 * np.sin(TAU*u + .58*slow)
            group += raw * (.94+.15*slow) * ramp((t-rng.uniform(.006,.053))/attack)
        weight = ramp(t/(attack+.2)) * ramp((dur-t)/release)
        string = filt(group, min(3340,985+3.14*base+279*motion))
        string += .28*filt(group, 4290, order=2)*weight
        body = (.78*string + .48*peak(string, 286, 2.) + .66*peak(string, 511, 2.3)
                + .256*peak(string, 1324, 2.8) + .162*peak(string, 2486, 3.))
        body += (.013+.009*motion)*track.air(t,1150,5810)*ramp(t/attack)
        level = env(t/dur,(0,.67),(.32,.91),(.51,.82),(.81,1), (1,.76))
        level *= fade(t,.041,release)
        track.add(start+rng.uniform(-.022,.022), strength*.676*norm(body)*level, chair+side*.224, .49)


def acoustic(notes):
    """Reinforce the hammer attack with the local GM piano, rendered offline."""
    exe = WORK/'concert'
    WORK.mkdir(exist_ok=True, parents=True)
    sp.run(['clang++','-O2','-std=c++17','-fobjc-arc','-framework','Foundation',
            '-framework','AVFoundation', ROOT/'keys.mm','-o',exe], check=True)
    events = []
    for t, note, amp, sustain in notes:
        events.append((round(SR*t),note,round(31+(amp-10)*.84)))
        events.append((round(SR*(t+sustain)),note,0))
    data = ''.join('%d %d %d\n'%row for row in sorted(events)).encode()
    x = sp.check_output([exe], input=data, timeout=90)
    return np.frombuffer(x,dtype='<f4').reshape(N,2).astype(float)


def bed(piano, played):
    mixed = piano
    if played is not None:
        gm = filt(played, 4190, order=2)
        gm = .67*gm+.33*filt(gm, 1730, order=2)
        mixed = .376*norm(piano) + .787*norm(gm)
    mixed = norm(mixed)*.0284
    return mixed + space(mixed, 617, 3.72, .026, .401, 6550)


def compose(synth_piano=False):
    piano, strings = Track(10729), Track(4122)
    # Morning. The upper voice is A – E – F♯ – D. Deliberately leave the final
    # question hanging in the air when the light misses the downbeat.
    notes = [
        (.075,50,24,4.34),(.129,57,17,4.05),(.289,69,49,4.24),
        (1.327,76,32,3.15),(2.087,78,40,2.55),(2.262,64,15,2.46),
        (3.146,74,36,3.47),(3.968,43,25,3.88),(4.032,54,18,3.68),
        (4.138,59,18,3.55),(4.497,71,35,2.79),(5.387,69,25,2.36),
        (5.917,64,16,1.44),
        # The shift. Slower and lower, leaving air around the sigh and the ratchet.
        (9.735,47,16,4.23),(9.824,54,12,3.97),(10.105,66,26,3.84),
        (11.291,62,17,2.42),(12.989,57,17,2.6),(13.703,64,24,2.55),
        (14.946,50,22,3.85),(15.109,57,15,3.4),(15.437,66,23,3.15),
        (16.905,59,23,2.6),(17.013,71,33,2.61),(17.637,74,30,2.11),
        (18.358,76,23,1.98),(19.042,64,12,1.99),(19.828,45,21,2.32),
        (19.881,52,18,2.2),(20.337,59,19,1.91),(20.876,62,18,1.94),
        # The first phrase returns above Gmaj9. The last notes are left on the pedal.
        (21.569,43,33,2.99),(21.635,50,30,3.1),(21.759,59,23,2.91),
        (21.927,69,48,3.21),(22.941,76,35,3.27),(23.694,78,43,3.69),
        (24.518,50,23,4.97),(24.592,57,19,4.96),(24.702,74,42,4.93),
        (25.211,66,21,4.23),(25.978,71,33,3.55),(26.891,69,33,3.15),
        (28.922,74,19,1.26)]
    for start, note, amp, pedal in notes:
        key(piano, start, note, amp*.001, pedal)
    # The authored WAV already includes the macOS GM layer. Other systems
    # can remix the same notes using the physical string model on its own.
    use_gm = sys.platform == 'darwin' and not synth_piano
    if not use_gm:
        print('Piano: synthesized strings only, without the Apple GM layer')
    cache('piano', bed(piano.dry, acoustic(notes) if use_gm else None))

    if 'piano' in sys.argv: return
    # Slots are onset, held duration, pitch, nominal level, seat, attack, release, bow pressure.
    parts = [
        (-.272,4.94,38,17,-.17,1.31,1.2),(.324,4.96,45,16,.18,1.48,1.07),
        (1.812,2.91,54,11,.01,.91,.74),(3.578,4.54,31,18,-.19,.97,1.42),
        (3.868,4.29,47,17,.14,.97,1.29),(4.562,3.91,54,12,-.14,.91,1.04),
        (5.078,3.16,57,10,.26,.95,1.37),
        (9.58,4.31,35,12,-.23,.75,1.19),(10.253,3.86,47,11,.12,1.11,1.22),
        (12.701,3.44,45,10,-.19,1.16,.94),(13.171,3.82,52,10,.07,1.06,.93),
        (14.73,2.94,38,14,-.23,.72,.85),(15.04,2.49,54,10,.19,.94,.73),
        (16.43,3.79,40,15,-.21,1.11,.66),(16.79,3.46,47,13,.17,.64,.79),
        (16.911,2.47,55,14,-.07,.61,.88),(17.731,2.32,59,11,.21,.63,.62),
        (18.89,3.19,33,19,-.21,1.23,.67),(19.678,2.49,45,18,.16,1,.57,1),
        (19.807,2.72,52,15,-.13,1.1,.65,1),(20.323,2.15,59,14,.25,.89,.58,1),
        (20.643,1.56,61,14,.01,.77,.42,1),
        (21.319,3.96,31,26,-.16,.79,1.29,.4),(21.479,3.53,43,22,.18,.67,1.12,.65),
        (21.647,3.22,50,18,-.19,.68,.78,.5),(21.623,3.42,59,19,.14,.75,.91,.76),
        (21.682,3.69,62,14,-.33,.83,1.03,.48),(22.504,2.21,66,11,.22,.78,.76,.64),
        (24.075,4.91,38,23,-.26,.88,1.46),(24.181,4.71,45,18,.19,.79,1.17),
        (24.311,3.74,54,16,-.11,.84,.92),(24.422,3.82,57,14,.13,.93,1.22),
        (25.245,3.51,64,13,.32,.9,1.41),(25.881,3.58,62,12,-.24,.93,1.17)]
    for start, dur, note, amp, seat, *articulation in parts:
        bow(strings,start,dur,note,amp*.001,seat,*articulation)
    cache('strings', strings.dry + space(strings.send, 651, 3.23, .031, 1., 6130))


if __name__=='__main__':
    compose()
