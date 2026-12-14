// Storm deck and water intake. All distances in this set are kilometres.
const F_blue: vec3f = vec3f(0.265, 0.71, 1.0);
const F_aqua: vec3f = vec3f(0.25, 0.86, 1.0);
const F_red: vec3f = vec3f(1.0, 0.031, 0.012);
const F_coral: vec3f = vec3f(1.0, 0.363, 0.117);
fn F_noise(n: texture_2d<f32>, p: vec2f) -> f32 {
    return textureSampleLevel(n, linearRepeat, (p + 0.5)/512.0, 0.0).r - 0.5;
}

fn F_wisps(n: texture_2d<f32>, initialP: vec2f, levels: i32) -> f32 {
    var p = initialP;
    var sum: f32 = 0.0;
    var w: f32 = 0.62;
    for (var k: i32 = 0; k < levels; k++) {
        sum += F_noise(n, p)*w;
        p = vec2f(1.659*p.x + 1.29*p.y, 1.659*p.y - 1.29*p.x) + 14.19;
        w *= 0.573;
    }
    return sum;
}

fn F_stormLight(t: f32) -> f32 {
    return g((t - 26.89)*19.0)*0.21 + 0.84*g((t - 27.115)*9.2) + 0.29*g((t - 27.33)*5.2);
}

fn F_pulse(t: f32) -> f32 {
    return 0.32 + 0.68*smoothstep(26.63, 27.24, t)*exp(-0.62*max(0.0, t - 27.22));
}

fn F_horizon(x: f32, t: f32) -> vec3f {
    let p = 0.5 + 0.28*sin(9.0*x + 1.73) + 0.22*sin(17.0*x);
    return mix(vec3f(0.012, 0.044, 0.071), vec3f(0.106, 0.028, 0.036), sq(p)*0.63) + F_blue*(0.109*g(x*3.6) + F_stormLight(t)*0.045);
}

fn stormAt(xy: vec2f, s: Shot, n: texture_2d<f32>) -> vec3f {
    let t = s.time.x - 24.0;
    let h = xy.y;
    let base = F_horizon(xy.x, s.time.x);
    if (h < -0.011) {
        return base;
    }
    // Distant thunderhead, backlit by the storm's two electrical discharges.
    let uv = xy*vec2f(5.2, 9.7) + vec2f(-0.018*t, 2.35);
    let a = F_wisps(n, uv, 5);
    let b = F_wisps(n, uv*1.4 + vec2f(0.52*a, 1.13*a) + 19.0, 7);
    let c = F_wisps(n, uv*vec2f(2.4, 3.7) + 2.9*b - 35.0, 6);
    let dim = 0.58*a + 0.63*b + 0.27*c + 0.42*h;
    let f = exp(-sq((h - 0.28)*3.04));
    let glow = g(length((xy - vec2f(0.24, 0.32))*vec2f(2.9, 3.8)));
    let blow = F_stormLight(s.time.x);
    let open = F_blue*(0.081 + 0.17*f + 0.44*glow + blow*(0.19 + 1.76*glow));
    let bright = vec3f(0.65, 0.93, 1.0)*(0.38*glow + 0.08*f + blow*(0.38 + 1.83*glow));
    let shade = vec3f(0.002, 0.006, 0.013) + F_blue*(0.044 + 0.032*f + blow*0.134)*exp(-7.0*max(0.0, dim));
    var over = mix(shade, open, (1.0 - smoothstep(-0.199, 0.22, dim)));
    over += bright*g((dim + 0.077)*7.0)*(0.55 + 1.45*max(b - a, 0.0));
    over *= 0.67 + 0.33*f;
    // Weather fronts low over the delta.
    let deck = uv*vec2f(0.91, 2.21) + vec2f(31.53, 0.18*b);
    let w = F_wisps(n, deck, 6);
    let shelf = h - 0.045 + 0.21*w + 0.12*a;
    over = mix(vec3f(0.004, 0.013, 0.024) + F_blue*(0.026 + 0.19*saturate(-w)), over, smoothstep(-0.051, 0.112, shelf));
    let dusk = smoothstep(0.16, 0.71, xy.x);
    over *= mix(vec3f(0.91, 0.98, 1.0), vec3f(1.72, 0.82, 0.51), dusk*0.58);
    over += vec3f(0.41, 0.157, 0.056)*blow*g(length((xy - vec2f(0.51, 0.25))*4.0));
    return mix(base, over, smoothstep(-0.032, 0.099, h));
}

// Crossfade the two ends of the non-periodic storm field across the rear meridian.
fn finalSky(d: vec3f, s: Shot, n: texture_2d<f32>) -> vec3f {
    let xy = vec2f(atan2(d.x, -d.z), asin(d.y));
    let color = stormAt(xy, s, n);
    if (windfilmPanorama && abs(xy.x) > 2.7) {
        let other = stormAt(xy - vec2f(sign(xy.x)*tau, 0.0), s, n);
        return mix(color, other, 0.5*smoothstep(2.7, 0.5*tau, abs(xy.x)));
    }
    return color;
}

// GGX lobes over striated armor, lit by the intake and reflected city glow.
fn F_spec(normal: vec3f, light: vec3f, view: vec3f, rough: f32) -> f32 {
    let h = normalize(light + view);
    let c = saturate(dot(h, normal));
    let d = saturate(dot(normal, view));
    let f = 0.114 + 0.886*pow(1.0 - saturate(dot(h, view)), 5.0);
    let a = rough*rough;
    let v = a*f/(4.0*sq(c*c*(a - 1.0) + 1.0)*(d + 0.16));
    return min(3.0, v)*smoothstep(0.0, 0.16, dot(light, normal));
}

fn F_hull(v: Out, N: vec3f, V: vec3f, m: i32, tone: f32, s: Shot, n: texture_2d<f32>) -> vec3f {
    let p = v.pos;
    let r = length(p.xz);
    let angle = atan2(p.x, p.z);
    let t = s.time.x;
    let pulse = F_pulse(t);
    let flash = F_stormLight(t);
    if (m == F_ECLIPSE) {
        return tone*F_red*(1.78 + 4.39*pulse);
    }
    if (m == F_LUMEN) {
        return tone*vec3f(0.64, 0.93, 1.07);
    }
    if (m == F_CORE) {
        return tone*F_aqua*(1.12 + 3.16*pulse);
    }
    var panel = vec2f(angle*(297.0/tau), select(p.y*6.4, r*4.21, abs(N.y) > 0.48));
    panel.y += floor(panel.x)*0.374;
    let item = hash21(floor(panel));
    let line = hash21(floor(panel*vec2f(0.25, 2.0)));
    let chip = hash21(floor(panel*vec2f(7.0, 4.0)));
    let uv = abs(fract(panel) - 0.5);
    let rim = pow(1.0 - saturate(dot(N, V)), 3.0);
    var tex = (0.47 + item*0.79 + 0.41*line)*(0.48 + 0.52*chip);
    let edge = max(uv.x, uv.y);
    tex *= 1.0 - 0.75*smoothstep(0.434, 0.491, edge) + 0.47*g((edge - 0.417)*47.0);
    let matte = normalize(vec3f(0.86, -0.37, -0.33));
    let localLamp = normalize(vec3f(-p.x, -2.0, -p.z));
    let coldFill = normalize(vec3f(-0.68, 0.047, -0.67));
    let roughness = 0.218 + 0.136*(item - 0.5);
    let R = reflect(-V, N);
    let fres = 0.67 + 0.26*rim + 0.51*pow(saturate(R.y), 2.0);
    let side = saturate(dot(N, normalize(vec3f(0.8, 0.38, -0.25)))) + 0.19;
    let inward = saturate((12.0 - r)*0.34);
    let metal = (select(1.2, 0.77, m == F_HULL))*tone*fres*tex;
    var color = vec3f(0.005, 0.011, 0.016)*(0.54 + side + inward + rim*1.39);
    color += F_blue*(0.023 + 0.237*flash)*sq(side)*(0.41 + rim);
    color += vec3f(0.007, 0.015, 0.019)*smoothstep(9.41, 9.81, p.y);
    color += vec3f(0.24, 0.8, 1.0)*(0.16 + pulse*0.53)*exp(-max(0.0, r - 8.78)*3.1)*(0.17 + 0.42*rim);
    color += F_red*(0.1 + 0.21*pulse)*(0.63*g((r - 11.32)*4.0) + g((r - 14.94)*4.0)*g((p.y - 9.27)*5.6));
    color += F_coral*0.026*g((r - 13.7)*1.78)*saturate(-N.y);
    let ambient = 0.25 + 0.75*sq(saturate((8.82 - p.y)*1.7)) + 0.42*saturate(r - 13.2);
    let warm = vec3f(1.0, 0.52, 0.29);
    let cold = vec3f(0.34, 0.64, 0.96);
    color *= metal;
    color += ambient*(0.34 + 0.56*tex)*(warm*(0.21 + 0.54*flash)*F_spec(N, matte, V, roughness) + cold*0.166*F_spec(N, coldFill, V, 0.27) + F_aqua*(0.103 + 0.136*pulse)*F_spec(N, localLamp, V, roughness + 0.025));
    color += warm*(0.031 + 0.034*flash)*metal*saturate(dot(matte, N))*smoothstep(8.9, 14.6, r);
    color += cold*metal*(0.017 + 0.021*pulse)*saturate(dot(localLamp, N));
    color += F_red*(0.034 + 0.086*pulse)*g((r - 11.32)*5.0)*(0.5 + 0.7*chip);
    color += F_aqua*0.18*step(0.971, item)*step(0.83, chip);
    color += F_coral*0.46*step(0.993, line)*step(0.69, chip);
    return color;
}

fn F_shore(z: f32) -> f32 {
    return 1.45*sin(z*0.83 + 0.57) + 0.84*cos(z*1.18) + 0.31*sin(z*2.28) + 0.107*z;
}

fn F_delta(p: vec3f, t: f32, n: texture_2d<f32>) -> vec3f {
    let q = p.xz;
    let river = abs(q.x - F_shore(q.y)) - 0.43;
    let lamps = rot(q, 0.314);
    let base = vec3f(0.004, 0.008, 0.012);
    // River reflections: interrupted vertical strokes of each bank's moving lights.
    if (river < 0.0) {
        let ripple = F_noise(n, q*vec2f(23.0, 193.0) + 0.19*t) + 0.37*F_noise(n, q*117.0 + 0.21*t);
        let id = F_noise(n, vec2f(21.0*q.x + ripple, q.y*1.7));
        let water = F_blue*(0.034 + 0.16*g(q.x*1.63))*(0.71 + 0.38*ripple);
        return water + mix(F_coral, F_aqua, step(0.0, id))*0.39*pow(saturate(2.29*abs(id)), 4.0);
    }
    if (river < 0.021) {
        return F_coral*1.24;
    }
    let roads = abs(fract(q/0.165) - 0.5);
    let primary = max(roads.x, roads.y);
    let r = F_noise(n, lamps*12.0) + 0.5;
    let street = mix(vec3f(1.0, 0.44, 0.18), F_blue, F_noise(n, q*0.77) + 0.5);
    var col = base + street*(0.076 + 0.31*r)*smoothstep(0.438, 0.502, primary);
    col += street*(0.11 + 1.73*r)*step(0.88, r);
    let road = abs(q.x - 1.05*sin(q.y*0.91) - 0.147*q.y + 2.3);
    if (road < 0.046) {
        col = F_coral*(0.47 + 1.12*r);
    }
    return col;
}

fn finalShade(v: Out, N: vec3f, V: vec3f, m: i32, tone: f32, s: Shot, n: texture_2d<f32>) -> vec3f {
    let p = v.pos;
    let t = s.time.x;
    let d = length(p - s.eye.xyz);
    if (m < F_NAV) {
        let hull = F_hull(v, N, V, m, tone, s, n);
        let haze = smoothstep(8.0, 48.0, d);
        return hull*(1.0 - 0.31*haze) + F_blue*(0.002 + 0.024*haze + 0.045*F_stormLight(t)*haze);
    }
    var col: vec3f;
    if (m == F_DELTA) {
        col = F_delta(p, t, n);
    } else if (m == F_LANTERN) {
        col = F_red*(0.066 + 0.86*pow(1.0 - saturate(dot(N, V)), 2.2) + 0.24*step(0.72, fract(p.y*112.0)));
    } else if (m == F_JADE) {
        col = vec3f(0.43, 0.82, 1.0)*(0.18 + 0.85*tone)*tone;
    } else if (m == F_NAV) {
        col = mix(F_coral, F_red, smoothstep(0.45, 1.03, tone))*(0.086 + 0.59*tone)*tone;
    } else if (m == F_PEGO) {
        col = F_coral*2.4;
    } else {
        let uv = vec2f(select(p.x, p.z, abs(N.x) > 0.71), p.y)*vec2f(143.0, 114.0);
        let f = hash21(floor(uv));
        let band = hash21(vec2f(tone*1.371, floor(uv.y)));
        let tint = mix(vec3f(1.0, 0.47, 0.19), vec3f(0.43, 0.74, 0.97), smoothstep(0.33, 0.66, tone));
        var glass = vec3f(0.004, 0.009, 0.017)*(0.57 + tone)*(0.43 + 0.74*abs(N.z));
        var lamp = step(0.74, f*0.66 + 0.34*band)*(0.048 + 0.24*sq(tone) + 0.29*sq(band));
        lamp *= step(0.13, fract(uv.y))*step(0.12, fract(uv.x))*(1.0 - abs(N.y));
        glass += F_blue*(0.13*F_stormLight(t) + 0.02)*saturate(dot(N, normalize(vec3f(0.7, 0.43, 0.14))));
        glass += F_coral*(0.014 + 0.032*F_stormLight(t))*smoothstep(-0.32, 0.98, N.x)*smoothstep(0.1, 1.22, p.y);
        col = glass + tint*lamp;
    }
    let haze = F_horizon(atan2(-V.x, V.z), t);
    let transmission = exp(-0.089*max(0.0, d - 6.4));
    let clusters = F_noise(n, p.xz*0.58) + 0.46*F_noise(n, p.xz*1.34);
    if (m != F_LANTERN) {
        col *= 0.83 + clusters*0.69;
    }
    let air = mix(vec3f(0.011, 0.032, 0.05), haze, smoothstep(11.0, 42.0, d));
    col = mix(air, col, transmission);
    let glimmer = clamp(1.7*clusters + 0.32, 0.0, 1.0);
    let vapor = mix(F_coral, F_blue, smoothstep(-0.17, 0.16, F_noise(n, p.xz*0.17)));
    col += vapor*transmission*0.119*sq(glimmer)*exp(-3.6*p.y);
    col += F_blue*(0.17*exp(-length(p.xz)*0.43));
    return col;
}

fn F_intake(col: vec3f, ro: vec3f, rd: vec3f, depth: f32, t: f32, jitter: f32, n: texture_2d<f32>) -> vec3f {
    let proj = -dot(ro.xz, rd.xz)/dot(rd.xz, rd.xz);
    let foot = ro + rd*proj;
    let rho = length(foot.xz);
    if (foot.y > 13.6 || foot.y < -0.73 || rho > 9.9) {
        return col;
    }
    let h = saturate(foot.y*0.118);
    let extent = min(10.0, 2.55 + 7.92*sq(h*h) + 2.6*g(foot.y*0.92));
    if (rho > extent) {
        return col;
    }
    // A backward-facing ray can cross the funnel entirely behind the lens.
    let nearT = select(proj - extent, max(0.0, proj - extent), windfilmPanorama);
    let farT = min(depth, proj + extent);
    if (farT < nearT) {
        return col;
    }
    let stepLen = (farT - nearT)/52.0;
    var u = nearT + jitter*stepLen;
    var sc: vec3f = vec3f(0.0);
    var tr: f32 = 1.0;
    let attack = F_pulse(t + 24.0);
    {
        var k: i32 = 0;
        loop {
            if (!(k < 52)) { break; }
            let p = ro + rd*u;
            if (p.y < -0.05 || p.y > 9.73) {
                continue;
            }
            let y = p.y;
            let top = saturate(y*0.11);
            let radius = 0.39 + 0.37*top + 4.18*sq(sq(top)) + 0.77*g(y*1.62);
            let q = p.xz + vec2f(0.17*sin(y*0.78 + t*0.43), 0.21*cos(y*0.87 - t*0.56)) + 0.076*sin(y*2.21 - t*1.57);
            let r = length(q);
            let layer = r/radius;
            if (layer > 3.1) {
                continue;
            }
            // Helical material coordinates follow both the spin and the upward advection.
            let alpha = atan2(q.x, q.y);
            let flow = y - 0.52*t;
            var st = vec2f(alpha/tau*12.0 + flow*2.34 - t*1.04, y*1.29 - t*1.31);
            st.y += 0.26*sin(3.1*alpha + flow*3.68);
            let chaos = F_noise(n, st + layer*0.71) + 0.43*F_noise(n, st*2.24 + layer*1.24);
            let curl = F_noise(n, st*vec2f(3.8, 2.4) + chaos*1.49);
            let fleck = F_noise(n, st*vec2f(12.4, 6.21) + curl + 0.93*chaos);
            let threadNoise = F_noise(n, st*vec2f(24.0, 13.0) + chaos*1.77 + curl);
            let w = layer + 0.48*chaos + 0.26*curl + 0.134*fleck;
            let body = (1.0 - smoothstep(0.76, 1.19, w))*(0.71 + 0.47*curl + 0.28*fleck);
            let sleeve = g((w - 1.24)*5.0)*smoothstep(-0.24, 0.32, curl);
            let spray = g((layer - 1.36)*1.08)*smoothstep(0.21, 0.54, chaos + 0.39*curl);
            let ribbon = g((w - 1.47)*6.0)*smoothstep(0.15, 0.34, fleck + 0.22*threadNoise);
            var opacity = 2.23*body + 1.26*sleeve + 0.71*spray + 1.35*ribbon;
            let side = 0.29 + 0.71*saturate(q.x/max(0.001, r));
            opacity *= 1.0 - smoothstep(9.06, 9.73, y);
            let trans = exp(-stepLen*opacity*1.93/radius);
            let rim = g((w - 0.936)*3.1);
            let light = (0.48 + 1.3*rim + 1.67*sleeve + 1.25*spray)*side;
            let sheen = pow(saturate(0.34 + 0.77*curl + 0.32*fleck + 0.38*threadNoise), 6.0);
            let strand = pow(saturate(0.42 + 0.36*fleck + 0.77*threadNoise), 5.0);
            var albedo = vec3f(0.009, 0.033, 0.047) + vec3f(0.49, 0.79, 0.91)*(light*(0.172 + 0.16*fleck) + 1.27*sheen + 0.36*strand + 1.33*ribbon) + F_aqua*(0.34*top*top*attack + 0.014);
            albedo += vec3f(0.42, 0.18, 0.07)*(0.27 + F_stormLight(t + 24.0))*light*side;
            sc += tr*(1.0 - trans)*albedo;
            tr *= trans;
            if (tr < 0.018) {
                break;
            }
            continuing {
                k++;
                u += stepLen;
            }
        }
    }
    return sc + tr*col;
}

// The converging system pulls up swathes of rain from across the floodplain.
fn F_rainCurtains(p: vec3f, t: f32, attack: f32, n: texture_2d<f32>) -> vec3f {
    let h = saturate(p.y*0.118);
    let radius = abs(p.x);
    let x = p.x/(1.4 - 0.41*h);
    let u = p.y - 1.26*t;
    let f = F_noise(n, vec2f(x*1.18, u*0.069));
    let b = F_noise(n, vec2f(x*4.39, u*0.18 + 0.18*f));
    let streak = F_noise(n, vec2f((x + 0.009*f)*18.0, u*0.77));
    let width = smoothstep(0.7, 2.76, radius)*(1.0 - smoothstep(7.1, 12.4, radius));
    let mask = width*smoothstep(-0.41, 0.37, p.y)*(1.0 - smoothstep(6.59, 8.88, p.y));
    let curtain = saturate(0.27 + 1.14*f + 0.64*b + 0.33*streak);
    return F_blue*mask*(0.017 + 0.213*sq(curtain))*(0.16 + 0.51*h)*(0.71 + 0.29*attack);
}

fn F_lightScatter(rd: vec3f, ro: vec3f, depth: f32, t: f32) -> vec3f {
    var scatter: vec3f = vec3f(0.0);
    let pulse = F_pulse(t);
    for (var i: i32 = -1; i <= 1; i += 2) {
        let edge = vec3f(f32(i)*7.3, 9.21, -4.72) - ro;
        if (depth < length(edge) - 0.97) {
            continue;
        }
        if (windfilmPanorama && dot(edge, rd) <= 0.0) { continue; }
        let delta = normalize(edge) - rd;
        let lens = exp(-abs(delta.x)*38.0)*g(delta.y*680.0);
        let spot = g(length(delta)*340.0) + 0.23*g(length(delta)*62.0);
        scatter += vec3f(0.31, 0.76, 1.18)*(0.42 + 0.73*pulse)*(spot + 0.14*lens);
    }
    return scatter;
}

fn finalAir(initialCol: vec3f, rd: vec3f, depth: f32, s: Shot, n: texture_2d<f32>) -> vec3f {
    var col = initialCol;
    let t = s.time.x - 24.0;
    let ro = s.eye.xyz;
    let px = vec2f(dot(rd, s.right.xyz), -dot(rd, s.up.xyz))*s.info.x/(2.0*s.eye.w*dot(rd, s.ahead.xyz));
    let pix = floor(px + 0.5*s.info.xy - s.info.zw);
    let z = fract(hash21(pix) + s.time.z*0.618033989);
    let coneDist = -ro.z/rd.z;
    if (depth > coneDist && (!windfilmPanorama || coneDist > 0.0)) {
        col += F_rainCurtains(ro + rd*coneDist, t, F_pulse(t + 24.0), n);
    }
    col += F_lightScatter(rd, ro, depth, t + 24.0);
    col = F_intake(col, ro, rd, depth, t, z, n);
    // Low scud across the estuary, in two depth bands.
    for (var k: i32 = 0; k < 2; k++) {
        let dz = select(13.3, 4.74, k == 0);
        let dist = (dz - ro.z)/rd.z;
        if (dist > depth || dist <= 0.0) {
            continue;
        }
        let p = ro + rd*dist;
        let uv = p.xy*vec2f(0.39, 0.78) + vec2f(f32(k)*29.1 + 0.027*t, 3.8);
        let a = F_wisps(n, uv, 5);
        let b = F_wisps(n, uv*2.71 + a, 5);
        let kpos = p.y - 1.6 - 0.74*sin(p.x*0.63);
        let bank = (a*0.68 + b*0.43 + 0.078) - 0.24*abs(kpos);
        let mask = smoothstep(-0.124, 0.24, bank)*smoothstep(0.53, 7.0, abs(p.x));
        let tint = mix(F_blue, F_coral, 0.79*g((p.x + 4.7)*0.36));
        col = mix(col, tint*(0.037 + 0.072*sq(saturate(0.42 - kpos*0.61)) + 0.19*b*b), mask*0.66);
    }
    if (t < 1.55) {
        let uv = vec2f(rd.x, rd.y)*4.46 + vec2f(0.086, 0.72)*t;
        let f = F_wisps(n, uv, 5);
        let q = F_wisps(n, uv*1.81 + f + t*0.63, 7);
        let d = 0.59 - t + 0.64*f + 0.56*q + 0.31*abs(rd.x) - 0.29*rd.y;
        let cloud = F_blue*(0.061 + 0.12*sq(saturate(0.54 + 0.97*q - 0.26*d)) + 0.088*g(d*4.0));
        col = mix(col, cloud, smoothstep(-0.28, 0.23, d));
    }
    return col;
}
