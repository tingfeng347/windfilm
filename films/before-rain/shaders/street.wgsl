// Rain-lit glass, anodised panels and projected lights, all in linear colour.
const stAqua: vec3f = vec3f(0.025, 0.732, 1.0);
const stLight: vec3f = vec3f(0.591, 0.879, 1.12);
const stCrimson: vec3f = vec3f(1.02, 0.011, 0.034);
const stHoney: vec3f = vec3f(1.0, 0.397, 0.117);
fn stBand(x: f32, width: f32, aa: f32) -> f32 {
    return 1.0 - smoothstep(width - aa, width + aa, abs(x));
}

fn stTower(p: vec3f, N: vec3f, R: vec3f, plane: vec2f, tint: f32, id: f32) -> vec3f {
    let floorH = 3.31 + 0.7*fract(id);
    if (abs(N.y) > 0.82) {
        let a = fract(p.xz*0.23);
        return vec3f(0.013, 0.029, 0.052)*tint*(0.38 + 0.51*step(0.03, min(a.x, a.y)));
    }
    let w = plane/vec2f(1.676 + 0.35*fract(id*0.58), floorH) + vec2f(id*0.65, 0.0);
    let cell = floor(w);
    let coord = fract(w);
    let d = abs(coord - 0.5);
    let filt = max(vec2f(0.012), fwidth(w));
    let blur = smoothstep(0.16, 0.84, max(filt.x, filt.y));
    let lit = hash21(floor(cell/vec2f(3.0, 1.0)) + id);
    let slot = hash21(cell + id);
    let room = step(0.562, lit + 0.36*(slot - 0.48));
    let window = stBand(d.x, 0.454, min(0.36, filt.x))*stBand(d.y, 0.32, min(0.36, filt.y));
    let frame = stBand(d.x, 0.043, filt.x);
    let shelf = stBand(coord.y - 0.795, 0.025, filt.y) + 0.3*stBand(coord.y - 0.37, 0.019, filt.y);
    var lamp = (0.041 + 0.79*slot*slot)*(0.21 + 0.34*coord.y + 2.43*shelf)*(1.0 - 0.65*frame);
    lamp = mix(lamp*window, 0.038, blur);
    let tube = select(select(stAqua, stLight, slot > 0.318), stHoney, lit > 0.911);
    let shell = vec3f(0.005, 0.013, 0.027)*(0.56 + 0.54*N.y + 0.47*abs(N.z));
    let sheen = vec3f(0.011, 0.026, 0.039)*smoothstep(-0.71, 0.9, R.y)*window;
    let bank = hash21(floor(cell/vec2f(5.0, 8.0)) + id);
    let beacon = stBand(fract(w.y*0.125) - 0.792, 0.003, 0.001);
    let color = mix(tube, stAqua, 0.78*step(0.71, bank));
    return tint*(shell + sheen + color*room*lamp) + (select(stAqua, stCrimson, bank > 0.9))*beacon*0.297;
}

fn stSign(uv: vec2f, base: vec3f, phase: f32, t: f32) -> vec3f {
    // Three overlapping light gates and a pulsed LED perimeter, no typography.
    let p = (uv - 0.5)*vec2f(1.0, 3.8);
    let aa = max(0.007, length(fwidth(p))*0.44);
    let line = stBand(abs(p.x) - 0.459, 0.017, aa) + stBand(abs(p.y) - 1.86, 0.017, aa);
    let ring = length(vec2f(p.x, fract(p.y + 0.5) - 0.5));
    let fade = (1.0 - smoothstep(1.36, 1.84, abs(p.y)));
    let glow = stBand(ring - 0.341, 0.021, aa) + 0.51*stBand(ring - 0.257, 0.033, aa);
    let tick = 0.86 + 0.12*sin(p.y*6.4 + t*2.29 + phase);
    let typeVal = fract(phase*0.877);
    let radiance = 0.2 + typeVal*0.89;
    if (typeVal < 0.34) {
        let q = rot(p, 0.77);
        let slit = stBand(fract(6.163*q.x) - 0.5, 0.117, 0.058);
        let bars = stBand(p.x, 0.31, aa)*slit*0.824;
        return base*(0.02 + 0.54*line + fade*bars)*(0.4 + 0.6*tick) + stLight*stBand(p.x - 0.353, 0.017, aa)*0.7;
    }
    if (typeVal < 0.6) {
        let cell = floor(uv.y*33.0);
        let mark = hash21(vec2f(cell, phase));
        let bars = stBand(p.x, mark*0.38, aa)*stBand(fract(33.0*uv.y) - 0.5, 0.173, 0.041);
        let beam = stBand(abs(p.x) - 0.222, 0.013, aa);
        return (base*0.64 + stLight*0.095)*(0.05 + 1.42*bars + beam + line*0.28);
    }
    if (typeVal > 0.876) {
        let ring = length(p);
        return base*(0.056 + line*0.515) + stLight*(0.76*stBand(ring - 0.301, 0.018, aa) + 0.25*stBand(p.x, 0.018, aa));
    }
    return radiance*base*(0.036 + line*0.42 + fade*glow*0.78*tick) + stLight*fade*0.25*stBand(ring - 0.162, 0.017, aa);
}

fn streetShade(v: Out, N: vec3f, V: vec3f, m: i32, tone: f32, s: Shot, noise: texture_2d<f32>) -> vec3f {
    let p = v.pos;
    let L = v.local;
    let t = s.time.x;
    let id = v.prop.z;
    let uv = v.uv;
    let plane = select(p.xy, p.zy, abs(N.x) > abs(N.z));
    let R = reflect(-V, N);
    let rim = pow(saturate(1.0 - abs(dot(N, V))), 3.2);
    if (m == ST_BLOCK) {
        return stTower(p, N, R, plane, tone, id);
    }
    if (m == ST_COLD) {
        return stAqua*tone*2.12;
    }
    if (m == ST_BLOOD) {
        return stCrimson*tone*2.64;
    }
    if (m == ST_TUBE) {
        return stLight*tone*2.02;
    }
    if (m == ST_FIRE) {
        return stHoney*tone*1.63;
    }
    if (m == ST_INDIGO) {
        return vec3f(0.12, 0.26, 1.27)*tone;
    }
    if (m == ST_AVIATION) {
        return stCrimson*(0.16 + 4.0*pow(saturate(cos(t*5.6 + id)), 7.0));
    }
    if (m == ST_PEARL) {
        let bulb = fract(uv*vec2f(22.0, 21.0)) - 0.5;
        let r = length(bulb);
        return (0.74 + 0.43*N.y + 0.65*g(5.0*r))*stCrimson + rim*stLight;
    }
    let hue = select(stAqua, stCrimson, p.x > 0.0);
    if (m == ST_SHUTTER) {
        let rib = pow(saturate(0.47 + 0.53*cos(p.y*79.0)), 3.0);
        var spec = stBand(fract(1.97*plane.x) - 0.6, 0.038, 0.007);
        return hue*(0.008 + rib*0.024) + stLight*(0.006 + spec*0.009);
    }
    if (m == ST_SUITE) {
        // A vertical light installation: rose window set into a directional scan.
        let q = uv*2.0 - 1.0;
        let pt = q*vec2f(1.0, 3.1);
        let r = length(pt);
        let angle = atan2(pt.y, pt.x);
        let f = abs(fract(16.0*uv.y) - 0.5);
        let crescent = stBand(r - 0.518 - 0.141*sin(3.0*angle + t*0.254), 0.057, 0.021);
        let rails = stBand(abs(q.x) - 0.81, 0.042, 0.018)*stBand(f, 0.39, 0.007);
        let chips = stBand(abs(q.y) - 0.671, 0.122, 0.009)*stBand(abs(q.x), 0.508, 0.018);
        let dotty = stBand(fract(uv.x*17.0) - 0.5, 0.139, 0.016);
        let lit = select(stAqua, stCrimson, tone > 0.0);
        return lit*(0.042 + 0.88*crescent + 0.5*rails + 0.518*dotty*chips) + stLight*0.39*stBand(r - 0.33, 0.025, 0.011);
    }
    if (m == ST_BIN) {
        let q = uv*vec2f(7.0, 5.0);
        let shift = fract(q) - 0.5;
        let chip = stBand(shift.x, 0.329, 0.061)*stBand(shift.y, 0.342, 0.042);
        let k = hash21(floor(q) + id);
        let glass = select(select(hue, stHoney, k > 0.29), stLight, k > 0.59);
        return glass*(0.08 + chip*(0.4 + 0.29*k + 0.23*shift.x));
    }
    if (m == ST_SIGN) {
        if (abs(N.z) < 0.51) {
            return hue*0.085;
        }
        return stSign(uv, select(stCrimson, stAqua, tone > 0.0), id, t);
    }
    if (m == ST_SEAL) {
        let a = 2.0*uv - 1.0;
        if (dot(a, a) > 0.95) {
            discard;
        }
        let r = length(a);
        let aa = max(0.01, length(fwidth(a))*0.51);
        let disc = stBand(r - 0.803, 0.031, aa) + stBand(r - 0.68, 0.01, aa);
        var motif: f32 = 0.0;
        for (var j: i32 = 0; j < 5; j++) {
            let q = rot(a, (tau*f32(j))/5.0 + 0.24*t);
            motif += stBand(length((q - vec2f(0.0, 0.32))*vec2f(1.72, 1.0)) - 0.33, 0.027, aa);
        }
        return hue*(0.016 + disc + motif*0.83) + stLight*stBand(r - 0.576, 0.018, aa)*0.37;
    }
    if (m == ST_ARROW) {
        let u = uv - 0.5;
        let rimMark = stBand(max(abs(u.x), abs(u.y)) - 0.471, 0.016, 0.008);
        let arrow = stBand(fract((u.x*tone + abs(u.y)*0.55)*f32((select(4, 3, id == 9.0)))) - 0.5, 0.176, 0.037)*(1.0 - smoothstep(0.30, 0.32, abs(u.y)));
        return vec3f(0.006, 0.016, 0.027) + hue*(0.089 + 1.44*arrow) + stLight*(0.39*rimMark + 0.116*arrow);
    }
    if (m == ST_KOI || m == ST_TAIL || m == ST_JEWEL) {
        let primary = select(stAqua, vec3f(1.38, 0.062, 0.025), id < 0.5);
        if (m == ST_JEWEL) {
            return primary*0.44 + stLight*0.22;
        }
        let lit = 0.36 + 0.35*rim + 0.29*N.y;
        let pattern = textureSample(noise, linearRepeat, (L.xy*17.3 + L.z*3.88)*0.001953125).g;
        let spots = smoothstep(0.53, 0.68, pattern + 0.213*sin(8.4*L.x + 5.0*L.y));
        var fish = uv*vec2f(19.0, 27.0);
        fish.y += 0.5*step(0.5, fract(0.5*floor(fish.x)));
        let scale = stBand(length(fract(fish) - 0.5) - 0.425, 0.087, 0.051);
        let scan = smoothstep(-0.5, 0.28, sin(p.y*126.0 - t*3.95));
        let stripe = fract(p.y*22.7 - t*0.18);
        if (stripe < 0.17 || (m == ST_TAIL && stripe < 0.39)) {
            discard;
        }
        let sheen = mix(primary, stLight, spots*0.36);
        let bands = 0.66 + 0.31*scan;
        if (m == ST_TAIL) {
            let gill = sin(uv.x*89.0);
            return (0.123 + 0.64*sq(gill))*(1.31 - uv.y)*bands*primary + 0.043*stLight*rim;
        }
        return bands*(sheen*(lit + 0.11*scale) + 0.17*rim*stLight);
    }
    if (m == ST_AD) {
        let line = stBand(abs(uv.y - 0.5) - 0.446, 0.019, 0.006);
        let arc = sin(25.0*uv.x + 0.83*t + id)*0.19;
        var wave = stBand(uv.y - 0.5 + arc, 0.028, 0.018);
        var beat = 0.5 + 0.5*sin(17.0*uv.x + 1.43*t);
        let symbol = fract(id*0.51);
        let theme = mix(hue, stLight, select(0.045, 0.58, symbol > 0.75));
        if (symbol < 0.3) {
            wave = stBand(fract(uv.x*23.0) - 0.5, 0.117, 0.064);
            wave *= stBand(uv.y - 0.5, 0.326*beat, 0.018);
        } else if (symbol < 0.72) {
            wave = stBand(abs(uv.y - 0.5) - 0.14, 0.041, 0.013)*stBand(fract(uv.x*5.98) - 0.5, 0.437, 0.036);
            beat = 0.592;
        }
        return theme*(line*0.68 + 0.062 + 0.69*wave*beat) + stLight*0.162*wave;
    }
    if (m == ST_STORE) {
        let cell = plane*vec2f(8.26, 2.48);
        let products = hash21(floor(cell) + id);
        let mullion = stBand(fract(cell.y) - 0.061, 0.054, 0.027);
        let lit = step(0.141, products);
        let lamp = select(stLight, stHoney, fract(id) > 0.6);
        let glow = stBand(fract(plane.x*0.657) - 0.14, 0.019, 0.013);
        let gap = fract(cell) - 0.5;
        let shape = stBand(gap.x, 0.365, 0.087)*stBand(gap.y, 0.36, 0.081);
        let tube = stBand(gap.y - 0.384, 0.046, 0.032);
        return lamp*((0.011 + shape*lit*0.159*products)*(1.0 - 0.73*mullion) + 0.25*glow + tube*0.106) + hue*(0.011 + 0.032*shape);
    }
    var base = vec3f(0.052, 0.069, 0.093);
    var gloss: f32 = 0.43;
    if (m == ST_GLASS) {
        base = vec3f(0.008, 0.013, 0.036);
        gloss = 0.55;
    }
    if (m == ST_ALLOY) {
        base = vec3f(0.173, 0.21, 0.26);
        gloss = 0.92;
    }
    if (m == ST_PORCELAIN) {
        base = vec3f(0.32, 0.37, 0.42);
        gloss = 0.8;
    }
    if (m == ST_TIRE || m == ST_GRAPHITE) {
        base = vec3f(0.017, 0.021, 0.033);
        gloss = 0.107;
    }
    if (m == ST_WET) {
        base = select(vec3f(0.017, 0.028, 0.038), vec3f(0.26, 0.012, 0.012), fract(id*0.257) > 0.71);
        gloss = 0.921;
    }
    if (m == ST_CASING) {
        base = vec3f(0.077, 0.126, 0.142);
        gloss = 0.501;
    }
    if (m == ST_TAXI) {
        base = vec3f(0.471, 0.153, 0.027);
        gloss = 1.12;
    }
    if (m == ST_PANEL || m == ST_FINS || m == ST_CROWN) {
        var seam = step(0.043, min(fract(plane.x*0.311), fract(plane.y*0.657)));
        if (m == ST_FINS) {
            seam *= 0.26 + 0.74*smoothstep(-0.5, 0.6, cos(plane.y*80.0));
        }
        base *= 0.52 + seam*0.67;
        gloss = 0.288;
    }
    let q = L.xy + L.z*vec2f(0.314, -0.676);
    let grime = textureSample(noise, linearRepeat, q*0.078125).g;
    let patina = textureSample(noise, linearRepeat, q*0.371429).x;
    let lightA = normalize(vec3f(-0.91, 0.617, 0.12));
    let lightB = normalize(vec3f(0.84, 0.48, -0.327));
    let ambient = vec3f(0.088, 0.136, 0.18)*(0.64 + 0.49*N.y);
    let cool = stAqua*(0.38 + 0.24*cos(p.z*0.76));
    let ruby = stCrimson*(0.42 + 0.263*sin(p.z*1.43));
    let bounce = cool*saturate(dot(N, lightA)) + ruby*saturate(dot(N, lightB));
    let diff = base*tone*(ambient + bounce)*(0.65 + 0.35*grime + 0.12*patina);
    let edge = mix(stAqua, stCrimson, smoothstep(-0.12, 0.53, R.x));
    let l = smoothstep(-0.04, 0.57, R.y);
    let strip = g((R.z + 0.22)*13.0) + 0.45*g((R.z - 0.74)*22.0) + 0.51*g((R.z - 0.28)*5.84);
    let trim = g((R.y - 0.196)*39.43) + 0.21*g((R.y - 0.632)*16.0);
    var spec = edge*(0.17*strip + 0.12*trim)*(0.12 + 0.84*l) + 0.014*stLight*l;
    if (m == ST_WET || m == ST_GLASS || m == ST_TAXI) {
        let stripLight = g((R.y - 0.734)*34.0)*stBand(R.z, 0.45, 0.21);
        let w = R.z/max(0.108, abs(R.x));
        let panel = 0.032*g((w - 0.316)*3.2) + 0.232*g((w + 0.59)*14.1);
        spec += stLight*0.272*stripLight + edge*panel;
    }
    spec += rim*(edge*0.307 + stLight*0.055);
    spec *= 0.62 + 0.45*grime + 0.18*patina;
    return diff + spec*gloss;
}
