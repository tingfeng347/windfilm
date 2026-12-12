"""All effects are generated at film speed, including the birds and the radio relays."""
import numpy as np
from sound import TAU, SR, Track, cache, env, fade, filt, hz, norm, peak, phase, ramp, rms, space, time


def bump(t, center, width):
    return np.exp(-((t-center)/width)**2)


def metal(bus, at, note, gain, pan=0., decay=.16, bright=.52, wet=.34):
    """A contact transient plus six damped, inharmonic vibrational modes."""
    rng = bus.rng
    t = time(max(.15,decay*4.7))
    s = np.zeros_like(t)
    for ratio, amp in [(1,.89),(1.739,.74),(2.751,.53),(4.817,.37),(7.14,.29),(11.41,.19)]:
        f = note*ratio*rng.uniform(.983,1.017)
        if f>15500:
            continue
        alpha = (ratio**.43)/decay * rng.uniform(.84,1.24)
        s += amp*np.sin(TAU*f*t + rng.uniform(-.74,1.13))*np.exp(-alpha*t)
    s = (.47+.42*bright)*s
    s += bright*bus.air(t, 530, 10200)*np.exp(-t*149)
    s += (1.24-.62*bright)*bus.air(t, 112, 1950)*np.exp(-t*52)
    s += .39*bus.air(t, 230, 7800)*np.exp(-t*388)
    bus.add(at, gain * s * fade(t,.00042,.036),pan,wet)


def stroke(bus, start, dur, level, pan, bottom, top, rough=0.):
    t=time(dur)
    z = bus.air(t,bottom,top)
    if rough:
        ripple = np.clip(.73+rough*bus.air(t,11,43),.09,1.97)
        z *= ripple
    bus.add(start, level * z * fade(t,dur*.46,dur*.48),pan,.183)


def bass(bus, start, pitch, gain, length, pan=0):
    t=time(length)
    a = phase(pitch*(1+1.69*np.exp(-t*24)+.052*np.exp(-t*5)))
    y = np.sin(a)+.41*np.sin(1.996*a)+.29*np.sin(a*3.03)
    y += .265*bus.air(t,56,286)
    bus.add(start, y*gain*np.exp(-t*4.5/length)*fade(t,.002,.055), pan,.17)


def birds(bus):
    """Paired ascending and descending calls with tiny gaps between phrases."""
    rng=bus.rng
    for at,dur,f0,pan,gain in [(.318,.384,2090,-.63,.006),(.824,.27,2470,-.55,.0051),
         (1.682,.38,1952,.51,.0069),(2.173,.25,2412,.39,.0047),
         (2.617,.51,1660,-.49,.0043),(3.441,.303,2285,-.24,.0055),
         (3.782,.47,1948,-.04,.0061),(4.641,.37,1742,.228,.0054),
         (5.126,.3,2069,.63,.0041),(5.471,.26,2380,.74,.0035),
         (6.672,.221,1960,.8,.0035),(8.559,.34,1540,.81,.0029)]:
        t=time(dur)
        u=t/dur
        tone=f0*env(u,(0,.87),(.19,1.27),(.37,.845),(.61,1.105),(.75,1.14),(1,.78))
        tone*= 1+.034*np.sin(TAU*rng.uniform(21,38)*t)+.016*bus.air(t,2,60)
        a=phase(tone)
        call=np.sin(a)+.215*np.sin(2.005*a)+.054*np.sin(2.987*a)
        bird = (.82*bump(u,.131,.095)+bump(u,.545,.097)+.63*bump(u,.754,.138))
        bus.add(at, gain*call*bird*fade(t,.013,.038),pan,.58)
    for j in range(11):
        start = 2.736+.249*j+rng.uniform(-.05,.069)
        t=time(.236)
        flutter=bus.air(t,390,1760)*bump(t,.093,.038)+.74*bus.air(t,667,4190)*bump(t,.168,.034)
        bus.add(start,.0036*flutter*fade(t),-.74+.14*j,.28)


def city(bus):
    for pan in (-.73,.73):
        t=time(10.033)
        room = .0037*bus.air(t,84,311)+.0018*bus.air(t,310,1430)+.0006*bus.air(t,2100,7200)
        room *= 1+.14*np.sin(t*1.4+pan)+.076*bus.air(t,.28,1.4)
        level=env(t,(0,0),(.429,1),(6,1),(6.22,.47),(6.56,.91),(7.19,.42),
                  (7.72,.88),(8.25,.68),(8.541,.29),(9.863,.17),(10.033,0))
        bus.add(0,room*level,pan)
        # The tram passes from left to right on the first arch.
        t=time(7.57)
        us=t/7.57
        doppler=1-.053*np.tanh((t-3.73)*1.117)
        rotor=phase(doppler*73.563)
        rail=bus.air(t,112,548)+.38*bus.air(t,788,1740)
        rail+=.149*np.sin(11*rotor)+.37*np.sin(3*rotor)+.31*np.sin(2.002*rotor)
        rail+=.937*bus.air(t,40,124)
        train=rail*(.0023+.0043*bump(t,3.813,1.58))*fade(t,1.59,2.684)
        bus.add(0, train, -.829+1.65*us+pan*.14, .11)
    for i in range(10):
        at=1.083+i*.518
        v=.0047*bump(at,3.67,2.184)
        for j,amp in [(0,1),(.104,.651)]:
            metal(bus,at+j,140,v*amp,-.62+i*.137,.088,.24,.12)
    birds(bus)
    # Corona noise from a sputtering filament. The city itself never sees the source.
    def arc(at, seconds, gain, pan):
        t=time(seconds)
        f=100+1.7*np.sin(173*t)+2.3*bus.air(t,28,71)
        q=phase(f)
        carriers=.46*np.sin(q)+.29*np.sin(2*q)+.53*np.sin(5*q)+.31*np.sin(13*q)
        instability=np.clip(.54+.56*bus.air(t,29,179),0,1.1)
        breaks=instability*(.138+.862*np.maximum(0,np.sin(q)+.19)**3)
        corona=bus.air(t,1140,9130,3)*breaks+bus.air(t,337,3400)*.37
        shiver=corona+.77*carriers*(.36+.64*instability)
        bus.add(at, gain*shiver*fade(t,.006,.039),pan,.19)
    # The world first stumbles twice. Only the last collapse loses the filament.
    for k,(off,on) in enumerate([(6.084,6.439),(7.078,7.574),(8.229,None)]):
        arc(off-.072, (.159,.214,.36)[k],(.025,.028,.023)[k], .073-.097*k)
        t=time(.53 if on else 1.382)
        freq=(137 if on else 164)*np.exp(-t*(4.813 if on else 2.29))+27
        phase0=phase(freq)
        hum=np.sin(phase0)+.34*np.sin(2.01*phase0)+.16*np.sin(4.071*phase0)
        buzz=bus.air(t,982,5350)*(.25+.75*np.maximum(0,np.cos(phase0)))**4
        x=(.026+.009*k)*hum*np.exp(-t*(12.67 if on else 3.812))
        x+=.022*buzz*np.exp(-t*(29.1 if on else 10.7))
        bus.add(off, x*fade(t,.002,.061), -.08+.08*k,.28)
        for j in range(5):
            metal(bus,off+bus.rng.uniform(-.017,.065),bus.rng.uniform(677,1541),.0118,
                  bus.rng.uniform(-.53,.53),.0099,.904,.22)
        bass(bus,off+.011,48,.045,.52 if on else 1.57)
        if on:
            arc(on-.042,.127+.034*k,.022,-.04)
            t=time(.517)
            a=phase(112+174*ramp(t/.113))
            s=(np.sin(a)+.47*np.sin(a*2)+.214*np.sin(a*5.027))*.014
            s+=.022*bus.air(t,460,4880)*np.exp(-t*24)
            bus.add(on-.044,s*np.exp(-t*8.64)*fade(t,.023,.061),.05,.27)
            metal(bus,on+.009,476,.0129,.11,.069,.68,.37)
        else:
            stroke(bus,off-.077,.697,.012,-.131,72,962,.19)
            metal(bus,off+.03,261,.019,-.14,.14,.38)
    # Only air and a distant unanswered bird remain in the valley.
    stroke(bus,8.458,1.537,.0028,-.23,147,654)


def platform(bus):
    t=time(12.831)
    for pan in [-.694,.691]:
        air=bus.air(t,77,349)+.48*bus.air(t,277,1310)+.18*bus.air(t,951,4300)
        pressure=1+.227*np.sin(1.38*t+pan)+.126*bus.air(t,.151,.739)
        air*=pressure*env(t,(0,.0061),(1.4,.0055),(2,.0028),(6,.0047),(9,.003),
                          (11,.006),(12.8,.002))
        bus.add(9.924,air*fade(t,.156,.98),pan)
    t=time(9.58)
    harmonic=2*np.pi*49.071*t+.24*np.sin(t*1.05)
    hum=.0029*np.sin(harmonic*2)+.00174*np.sin(harmonic*3)+.00081*np.sin(harmonic*11)
    hum+=.0012*bus.air(t,526,1381)
    bus.add(9.994,hum*fade(t,.149,.283),-.33,.3)
    for start, length, amp in [(10.576,.6,.0052),(11.326,.29,.004),(11.791,.591,.0038),
          (12.461,.57,.0056),(13.132,.354,.008),(13.687,.519,.0098),
          (14.438,.466,.0082),(15.156,.529,.011),(15.747,.411,.0098),
          (16.069,.339,.007),(16.616,.512,.008),(17.033,.429,.011),
          (17.803,.42,.008),(18.24,.408,.0094),(18.569,.391,.0127),
          (19.008,.427,.0137),(21.391,.369,.004)]:
        stroke(bus,start,length,amp,-.28,290,2600,.27)
        stroke(bus,start+.028,length*.94,amp*.48,-.09,161,678,.46)
    for start in [10.447,10.71,12.961]:
        metal(bus,start,124,.0086,-.25,.172,.17,.31)
        bass(bus,start-.006,66,.016,.46,-.24)


def creak(bus, at, seconds, start, end, level, pan, grit=.52):
    """Slow metal-on-metal stick and slip through a resonant hinge."""
    t=time(seconds)
    u=t/seconds
    f=env(u,(0,start*.77),(.27,start),(.47,start*.84),(.77,end),(1,end*.93))
    f*=1+.021*bus.air(t,18,34)+.018*np.sin(t*58)
    phase0=phase(f)
    rhythm=np.clip(.67+.23*bus.air(t,13,33)+.14*bus.air(t,37,65),0,1.7)
    voice=norm(filt(np.tanh(np.sin(phase0)*1.51)+.351*np.sin(2*phase0+.4)+
                    .251*np.sin(5.013*phase0),2350))
    voice+=grit*bus.air(t,367,3420)+.211*bus.air(t,831,7230)
    y=level*voice*rhythm*fade(t,.116*seconds,.217*seconds)
    bus.add(at,y,pan,.39)


def repair(bus):
    # Pawl leaves the tray. The little sockets rattle in sympathy.
    metal(bus,13.324,284,.021,-.17,.092,.38)
    metal(bus,13.474,625,.032,-.1,.153,.84)
    for i,(t,f) in enumerate([(13.48,1173),(13.519,1513),(13.531,1287),(13.561,1940),
            (13.613,1209),(13.732,706)]):
        metal(bus,t,f,.018*.867**i,-.17+.095*i,.103,.86)
    stroke(bus,13.552,.581,.0113,-.082,124,1025)
    # The wrench lands on the nut. A quarter-turn, separate from the heavy door stop.
    metal(bus,14.386,276,.044,-.219,.105,.81)
    metal(bus,14.421,536,.027,-.13,.071,.74)
    bass(bus,14.397,78,.041,.274,-.141)
    for i,t in enumerate([14.496,14.572,14.616,14.656,14.692,14.721,14.75,14.784,14.823,14.873]):
        metal(bus,t,963+bus.rng.uniform(-119,125),.0175+.006*np.sin(i*.53),-.18,.021,.94,.144)
        stroke(bus,t+.007,.028,.007,-.16,782,7292,.46)
    metal(bus,14.918,142,.059,-.17,.123,.57)
    metal(bus,14.951,427,.034,-.152,.19,.48)
    bass(bus,14.946,63,.044,.51,-.17)
    creak(bus,15.049,.719,364,148,.014,.347,.69)
    creak(bus,15.321,.467,535,328,.006,.32,.366)
    stroke(bus,15.092,.79,.018,.15,65,646,.66)
    for t in [15.077,15.171,15.472,15.684]:
        metal(bus,t,179,.012,.29,.139,.24)
    metal(bus,15.801,113,.048,.428,.158,.37)
    metal(bus,15.832,291,.023,.423,.223,.38)
    bass(bus,15.805,60,.037,.463,.331)
    # Counterclockwise release and air escaping the socket.
    for t,f,amp in [(16.103,473,.017),(16.227,721,.016),(16.288,770,.016),
                    (16.332,873,.02),(16.411,654,.026),(16.456,207,.049)]:
        metal(bus,t,f,amp,-.066,.079,.68)
    t=time(.663)
    hiss=bus.air(t,1953,7930)+.63*bus.air(t,488,2297)
    a=phase(69+267*np.exp(-t*8.24))
    s=(.022*hiss+.027*np.sin(a)) * np.exp(-t*5.361)*fade(t,.016,.17)
    bus.add(16.433,s,-.211,.4)
    creak(bus,16.48,.31,178,129,.013,-.22, .9)
    metal(bus,16.668,292,.023,-.29,.094,.762)
    bass(bus,16.677,82,.025,.371,-.255)
    metal(bus,16.99,143,.019,-.47,.134,.46)
    # The light in the replacement cell: a harmonic glass tone above its rotating cylinder.
    t=time(3.034)
    power=env(t,(0,0),(.31,.5),(.71,.74),(1.13,.55),(1.403,1.),(1.829,.39),(2.793,.33),(3.,0))
    for pan in [-.49,.49]:
        a=phase(hz(59)*(1.004+.003*pan+.0026*np.sin(3.351*t))*(1+.498*ramp((t-1.211)/.183)))
        y=np.sin(a)*.57 + .31*np.sin(a*2.001)+.19*np.sin(a*3.008)+.082*np.sin(a*6.018)
        y+=.049*bus.air(t,1695,3582)
        bus.add(16.832,power*y*.0134,pan,.49)
    stroke(bus,17.492,.54,.0134,.082,322,2960,.37)
    creak(bus,17.652,.297,391,258,.0082,.18,.91)
    metal(bus,17.965,197,.052,.113,.124,.376)
    metal(bus,17.993,537,.027,.066,.093,.81)
    bass(bus,17.974,72,.054,.561)
    for i in range(5):
        metal(bus,18.031+.0394*i,677+89*i,.0126,-.15+.079*i,.023,.793,.192)
    metal(bus,18.221,238,.039,.027,.142,.618)
    metal(bus,18.254,816,.016,.125,.128,.391)
    for i,pitch in enumerate([78,85]):
        t=time(.594)
        f=hz(pitch)
        bell=(np.sin(TAU*f*t)+.17*np.sin(TAU*f*2.012*t))*.0138
        bus.add(18.244+.098*i,bell*fade(t,.008,.19)*np.exp(-t*6.11),.187,.454)
    # Hand grips the lacquered bar, the linkage resists, then bottoms out.
    metal(bus,18.803,186,.032,.22,.097,.22)
    stroke(bus,18.796,.217,.013,.221,248,1943,.53)
    creak(bus,18.907,.41,143,77,.017,.284, .697)
    for t in (19.063,19.166,19.228):
        metal(bus,t,263,.014,.304,.061,.42)
    stroke(bus,19.117,.279,.029,.223,63,690,.417)
    for t,f,a,d in [(19.33,359,.029,.065),(19.362,123,.077,.161),
                     (19.375,238,.049,.262),(19.41,497,.023,.226),(19.463,137,.041,.159)]:
        metal(bus,t,f,a,.192,d,.622,.413)
    bass(bus,19.369,49,.131,1.116,.102)
    for j in range(13):
        start=19.335+.196*bus.rng.uniform()**1.68
        y=time(.074)
        z=bus.air(y,1600,11820)*np.exp(-y*bus.rng.uniform(95,467))
        bus.add(start, .036*z*fade(y,.00025,.018), bus.rng.uniform(.014,.61),.149)


def generator(bus):
    t=time(2.249)
    u=1-np.exp(-t/.367)
    speed=29+58*u
    rotor=phase(speed)
    steel=.047*np.sin(rotor)+.024*np.sin(2.02*rotor)+.012*np.sin(rotor*4)+.013*np.sin(rotor*9.19)
    teeth=(.09+.91*(.5+.5*np.sin(.753*rotor))**4)
    gears=.018*bus.air(t,82,441)+.028*teeth*bus.air(t,414,2530)
    grit=.006*bus.air(t,1615,4286)
    level=env(t,(0,0),(.156,.67),(.45,1),(.966,.71),(1.66,.39),(2.228,0))
    bus.add(19.452,(steel+gears+grit)*level,-.16-.44*u,.422)
    # Tooth intervals track the angular acceleration of the filmed brass wheels.
    for i in range(18):
        at=19.543+.296*(np.sqrt(i+1)-1)+.0436*i
        amp=.0296*(1-.038*i)
        metal(bus,at,116+16*(i%3),amp,-.24-.019*i,.065,.48,.22)
        metal(bus,at+.009,357-7*(i%4),amp*.61,-.26,.045,.77,.2)
    for s in (-1,1):
        t=time(1.816)
        u=ramp(t/1.597)
        rise=phase(126*(1.97**(2.48*u)))
        wave=(.69*np.sin(rise)+.176*np.sin(2.007*rise)+.11*np.sin(4.02*rise))
        y=.018*wave+.013*bus.air(t,58,271)+.012*bus.air(t,280,3661)
        bus.add(19.643+s*.027, y*fade(t,.64,.316),s*(.802-.68*u),.46)
    # Every third terminal has a relay. The final group fires into the collector.
    for i in range(16):
        at=19.836+i*.078
        t=time(.182)
        freq=303*2**(i/12)
        a=phase(freq*(1+.239*np.exp(-45*t)))
        x=.011*bus.air(t,916,6220)+.013*np.sin(a)+.007*np.sin(a*2.11)
        bus.add(at,x*np.exp(-t*25.69)*fade(t,.0037,.066),((-1)**i)*(.69-i*.038),.192)
        if i%3==0:
            metal(bus,at,460+12*i,.0125,-.21+i*.022,.054,.62)
    bass(bus,21.135,50,.091,1.486,-.076)
    for i in range(3):
        metal(bus,21.091+.038*i,276+79*i,.019,.017,.118,.379)
    # A brief intake followed by ignition. The very low wake follows the pullback.
    for s in (-1,1):
        t=time(2.469)
        wind=bus.air(t,123,762)*.014+bus.air(t,572,2100)*.007+bus.air(t,1510,6821)*.003
        v=env(t,(0,0),(.18,.31),(.63,.471),(.919,1.),(2.47,0))
        bus.add(21.073,wind*v,s*.68,.63)
        t=time(5.723)
        a=phase(hz(38)*(.998+.003*float(s)+.0216*np.exp(-t*2.346)))
        lamp=(.013*np.sin(a)+.0073*np.sin(2.0031*a)+.0034*np.sin(a*3.007))
        lamp+=.0047*bus.air(t,66,384)+.0021*bus.air(t,790,2730)
        bus.add(21.288, lamp*fade(t,.79,.322),s*.581,.499)
    bass(bus,21.806,37,.074,2.53,-.067)
    for i, pitch in enumerate([74,81,90,93]):
        t=time(2.966)
        a = TAU*hz(pitch)*t
        y=(np.sin(a)+.31*np.sin(a*2.003)+.169*np.sin(a*3.008))
        bus.add(21.742+.047*i,.0081*y*np.exp(-t*1.817)*fade(t,.138,.302),-.28+.164*i,.938)
    for pan in [-.79,.79]:
        stroke(bus,22.384,3.711,.0057,pan,141,1169)
        stroke(bus,24.267,2.454,.009,pan,48,251)
        stroke(bus,25.741,1.373,.0047,pan,138,1733)


def record():
    air=Track(8277)
    city(air)
    platform(air)
    cache('atmosphere',air.dry+space(air.send,17,1.94,.03,.85,6750))
    action=Track(11471)
    repair(action)
    cache('tools', action.dry+space(action.send,314,1.42,.014,.916,6010))
    dynamo=Track(5879)
    generator(dynamo)
    cache('generator',dynamo.dry+space(dynamo.send,439,2.77,.036,.769,5200))


if __name__=='__main__':
    record()
