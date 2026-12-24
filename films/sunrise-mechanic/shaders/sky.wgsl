fn screenPlane(uv: vec2f, s: Shot) -> vec2f {
    return (uv - 0.5)*vec2f(2.0, -2.0*s.right.w)*s.eye.w;
}

fn projectV(dir: vec3f, s: Shot) -> vec2f {
    return vec2f(dot(dir, s.right.xyz), dot(dir, s.up.xyz))/max(0.001, dot(dir, s.ahead.xyz));
}

fn ray(p: vec2f, s: Shot) -> vec3f {
    return normalize(s.ahead.xyz + s.right.xyz*p.x + s.up.xyz*p.y);
}

fn sq(v: f32) -> f32 {
    return v*v;
}

fn g(x: f32) -> f32 {
    return exp(-x*x);
}

fn hash23(p: vec2f) -> vec3f {
    var p3 = fract(p.xyx*vec3f(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.xxy + p3.yzz)*p3.zyx);
}

fn hash21(p: vec2f) -> f32 {
    return hash23(p).x;
}

fn val(n: texture_2d<f32>, p: vec2f) -> f32 {
    return textureSampleLevel(n, linearRepeat, (p + 0.5)/512.0, 0.0).x;
}

fn clouds(n: texture_2d<f32>, initialP: vec2f, count: i32) -> f32 {
    var p = initialP;
    var f: f32 = 0.0;
    var w: f32 = 0.55;
    for (var i: i32 = 0; i < count; i++) {
        f += (val(n, p) - 0.5)*w;
        p = vec2f(p.x*1.59 - p.y*1.28, p.y*1.59 + p.x*1.28) + 7.421;
        w *= 0.555;
    }
    return f;
}

const cold: vec3f = vec3f(0.275, 0.58, 1.0);
const gold: vec3f = vec3f(1.0, 0.425, 0.103);
const amber: vec3f = vec3f(1.0, 0.249, 0.038);
fn aperture(rayDir: vec3f, s: Shot) -> vec3f {
    let r = length(rayDir - s.sun.xyz)/s.sun.w;
    let disk = vec3f(10.0, 5.32, 1.76)*(1.0 - smoothstep(0.99, 1.01, r))*(1.0 - 0.4*sq(saturate(r)));
    let halo = gold*0.65/(0.5 + r*r) + amber*(0.135*exp(-r*0.55) + 0.1*exp(-r*0.17));
    return (disk + halo)*s.light.w;
}

fn haze(rd: vec3f, s: Shot) -> vec3f {
    let r = length(rd - s.sun.xyz);
    return vec3f(0.0085, 0.018, 0.041) + s.light.w*(mix(vec3f(0.12, 0.165, 0.231), vec3f(0.392, 0.205, 0.13), g(r*1.99)) + vec3f(0.62, 0.199, 0.039)*g(r*5.0));
}

// A warm back-lit bank and a higher wispy layer, each with a different prevailing wind.
fn dawnAt(rd: vec3f, theta: f32, s: Shot, n: texture_2d<f32>) -> vec3f {
    let t = s.time.x;
    let d = s.light.w;
    let h = rd.y;
    let dx = length(rd - s.sun.xyz);
    var col = mix(vec3f(0.012, 0.023, 0.053), vec3f(0.0013, 0.0046, 0.016), smoothstep(0.01, 0.36, h));
    let v = smoothstep(0.031, 0.32, h);
    let up = mix(vec3f(0.022, 0.105, 0.217), vec3f(0.036, 0.094, 0.192), smoothstep(0.235, 0.56, h));
    let base = mix(vec3f(0.97, 0.26, 0.05), vec3f(0.341, 0.097, 0.046), smoothstep(0.015, 0.21, h));
    var day = mix(base, up, v);
    day += vec3f(0.54, 0.129, 0.029)*g(dx*4.8) + vec3f(0.05, 0.013, 0.003)*g(dx*1.7);
    col += d*day;
    let p = vec2f(theta, log(1.22 + max(-0.45, h*3.0))*1.13);
    let a = p*vec2f(4.9, 13.4) + vec2f(78.3 - 0.028*t, 34.8);
    let coarse = clouds(n, a, 5);
    let shelf = clouds(n, a*vec2f(1.97, 1.25) + 0.69*coarse, 7);
    var density = 0.87*coarse + shelf*0.75 + 0.066*cos(33.0*h + 2.0*theta) - 0.078;
    density -= 0.205*g(dx*5.75);
    let high = smoothstep(0.12, 0.48, h);
    let f = clouds(n, a*vec2f(0.73, 5.3) + 28.0 + t*0.012, 6);
    let streaks = smoothstep(0.008, 0.275, f + 0.42*coarse - 0.03)*smoothstep(0.03, 0.11, h);
    let mask = smoothstep(-0.095, 0.11, density)*smoothstep(-0.003, 0.07, h);
    let halo = exp(-5.0*dx);
    let sun = aperture(rd, s);
    col += sun*(1.0 - streaks*0.18);
    col += streaks*(d*mix(vec3f(0.58, 0.224, 0.069), vec3f(0.116, 0.072, 0.063), high) + vec3f(0.0017, 0.003, 0.006));
    let shade = clouds(n, a + vec2f((s.sun.x - rd.x)*0.095, -0.32), 4);
    let relief = saturate(0.50 - 2.1*shade - 1.71*density);
    let edges = mix(vec3f(0.33, 0.111, 0.077), vec3f(1.13, 0.489, 0.171), relief + halo*0.5);
    var cloud = mix(vec3f(0.009, 0.016, 0.036), vec3f(0.0021, 0.005, 0.016), high);
    cloud += d*mix(edges, vec3f(0.066, 0.063, 0.109), saturate(0.12 + 0.67*high + density*1.6));
    cloud += d*gold*(0.28 + halo)*g(density*10.0)*(0.64 - 0.39*high);
    return mix(col, cloud, mask*0.94);
}

// Blend across the longitude wrap. The two coordinates sample the same direction.
fn dawn(rd: vec3f, s: Shot, n: texture_2d<f32>) -> vec3f {
    let theta = atan2(rd.x, -rd.z);
    let color = dawnAt(rd, theta, s, n);
    if (windfilmPanorama && abs(theta) > 2.7) {
        let other = dawnAt(rd, theta - sign(theta)*tau, s, n);
        return mix(color, other, 0.5*smoothstep(2.7, 0.5*tau, abs(theta)));
    }
    return color;
}

// Star catalogue in angular coordinates. The small variation of intensity simulates scintillation.
fn starmap(pos: vec2f, period: f32, cut: f32, gain: f32, t: f32) -> vec3f {
    let p = pos/period;
    let key = hash23(floor(p));
    let dist = (fract(p) - 0.17 - 0.66*key.xy)*period;
    let b = saturate((key.z - cut)/(1.0 - cut));
    let r = 0.06 + 0.16*sq(b);
    let rad = dot(dist, dist);
    let br = (0.029 + 0.97*b*b*b)*(0.82 + 0.18*sin(151.0*key.y + t*(2.9 + key.x*3.48)))*step(cut, key.z);
    let col = mix(vec3f(0.41, 0.67, 1.0), vec3f(1.0, 0.72, 0.47), key.x);
    return col*gain*br*(exp(-rad/r) + 0.03*exp(-rad/(r*10.0)) + 0.0016*exp(-rad/(r*160.0)));
}

fn space(rd: vec3f, s: Shot, n: texture_2d<f32>) -> vec3f {
    let p = vec2f(atan2(rd.x, -rd.z), asin(rd.y));
    let a = rot(p + vec2f(0.66, 0.27), -0.46);
    let base = clouds(n, a*5.0 + 34.0, 7);
    let h = a.y - 0.01 + 0.12*sin(a.x*3.0) + 0.135*base;
    let emiss = clouds(n, a*vec2f(12.0, 21.0) + base*0.88, 8);
    let dust = clouds(n, a*vec2f(37.0, 53.0) + emiss + 193.0, 6);
    let vapor = mix(vec3f(0.13, 0.37, 0.79), vec3f(1.0, 0.56, 0.32), smoothstep(-0.12, 0.305, emiss + base + 0.5*dust));
    let light = (0.012*g(h*6.0) + 0.016*g(h*15.0))*exp(4.0*base + 4.1*emiss - 3.7*abs(dust));
    var c = vec3f(0.00093, 0.00172, 0.004) + vapor*light;
    let xy = p*2180.0;
    let t = s.time.x;
    c += starmap(xy, 6.0, 0.829, 0.114, t)*(0.59 + g(h*9.0)*1.43);
    c += starmap(xy + 170.0, 17.0, 0.77, 0.47, t)*(0.7 + g(h*6.0)*1.65);
    c += starmap(xy + 570.0, 35.0, 0.749, 2.51, t);
    c += starmap(xy + 313.0, 101.0, 0.734, 19.46, t);
    return c;
}

fn below(rd: vec3f, s: Shot, n: texture_2d<f32>) -> vec3f {
    var color = mix(vec3f(0.002, 0.006, 0.018), vec3f(0.021, 0.05, 0.103), g((rd.y + 0.06)*4.0));
    let p = rd.xz/(0.4 + abs(rd.y));
    let cloud = clouds(n, p*3.12 + 21.0 + vec2f(0.026, 0.0)*s.time.x, 8);
    let edge = smoothstep(-0.22, 0.13, cloud);
    color *= 0.34 + edge*0.66;
    let city = rd.xz/max(0.02, -rd.y)*313.0;
    let world = floor(city);
    let block = smoothstep(0.0, 0.12, clouds(n, city*0.015, 4));
    let dots = hash23(world);
    var lamps = step(0.66, dots.x)*g(length(fract(city) - 0.12 - dots.yz*0.76)*7.0)*block;
    lamps *= smoothstep(0.09, 0.3, -rd.y)*(1.0 - edge);
    var tile = rd.xz/max(0.03, -rd.y)*14.0;
    tile = rot(tile, 0.46 + 0.068*floor(tile.y*0.148));
    let grid = abs(fract(tile) - 0.5);
    let section = abs(fract(tile/7.0) - 0.5);
    let artery = g(grid.x*44.0) + g(grid.y*37.0);
    let central = g(section.x*147.0) + g(section.y*159.0);
    var district = smoothstep(-0.16, 0.169, clouds(n, tile*0.126 + 215.0, 5));
    district *= smoothstep(0.093, 0.456, -rd.y)*(1.0 - 0.946*edge);
    var points = (gold*(0.03*artery + 0.16*central) + vec3f(0.056, 0.078, 0.167)*(0.13 + val(n, tile*3.2)))*district;
    points += district*(select(cold*0.428, gold*0.59, val(n, tile*9.5) > 0.65))*lamps*4.1;
    points += district*pow(val(n, tile*8.1), 12.0)*vec3f(2.24, 1.24, 0.364);
    return color + points;
}

@fragment
fn drawSky(@builtin(position) pix: vec4f) -> @location(0) vec4f {
    let uv = (pix.xy + shot.info.zw)/shot.info.xy;
    let rd = ray(screenPlane(uv, shot), shot);
    let stage = i32(shot.stage.x);
    var color: vec3f;
    if (stage == TOWN || stage == VAULT) {
        color = dawn(rd, shot, tex0);
    } else if (stage == ARK) {
        color = space(rd, shot, tex0);
    } else {
        color = below(rd, shot, tex0);
    }
    if (stage == VAULT) {
        color = mix(color, vec3f(0.0011, 0.0024, 0.0051), smoothstep(23.52, 25.337, shot.time.x));
    }
    return vec4f(color, 1.0);
}
