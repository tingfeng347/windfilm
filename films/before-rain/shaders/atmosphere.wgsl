fn hardRain(t: f32) -> f32 {
    let u = saturate((t - 6.13)/1.32);
    return min(t, 6.13) + 1.32*(u - u*u*u + 0.5*u*u*u*u);
}

// Resolve short-lived capillary rings separately from standing ripples in the roadway.
fn wake(uv: vec2f, t: f32) -> vec2f {
    var p = fract(uv) - 0.5;
    let seed = hash21(floor(uv));
    let u = fract(2.92*t + 0.47*seed*t + seed*27.0);
    p -= (vec2f(fract(seed*12.7), fract(seed*7.1)) - 0.5)*0.42;
    let r = length(p);
    let x = r - 0.489*u;
    return p/max(0.0001, r)*sin(88.0*x)*g(x*16.0)*(1.0 - u);
}

fn wetStreet(p: vec3f, uv: vec2f, V: vec3f, s: Shot, mirror: texture_2d<f32>, noise: texture_2d<f32>) -> vec3f {
    let t = hardRain(s.time.x);
    let d = length(p - s.eye.xyz);
    let wet = 1.0 - smoothstep(13.23, 17.1, s.time.x);
    let a = p.xz;
    let grit = textureSample(noise, linearRepeat, a*0.158).xy - 0.5;
    let mortar = abs(fract(a.y*0.687) - 0.5);
    let road = noise2(a*1.67) + noise2(a*0.42)*0.64 + 0.31*grit.y;
    let puddle = wet*smoothstep(0.4, 1.0, road);
    let w0 = wake(a*3.77, t) + wake(a*6.3, t)*0.61;
    let w1 = textureSample(noise, linearRepeat, a*vec2f(0.013, 0.06) + t*0.012).xy - 0.5;
    let rip = 0.008*w1 + (0.035 - 0.028*puddle)*grit + 0.031*w0*wet;
    let q = uv + rip*vec2f(0.31, 0.86);
    let metal = textureSample(mirror, linearClamp, q).xyz;
    let blur = 0.5*metal + 0.25*(textureSample(mirror, linearClamp, q + vec2f(0.0, 0.029)).rgb + textureSample(mirror, linearClamp, q - vec2f(0.0, 0.031)).rgb);
    let crossing = smoothstep(0.043, 0.031, abs(abs(a.x) - 2.8))*step(0.3, fract(a.y*0.36));
    let paint = vec3f(0.17, 0.24, 0.29)*crossing*(0.5 + grit.x);
    var dark = vec3f(0.001, 0.003, 0.006)*(0.78 + grit.y);
    dark += paint + 0.006*(1.0 + grit.x)*vec3f(0.48, 0.66, 0.81);
    var c = mix(blur, metal, 0.34 + 0.63*puddle)*(0.13 + 0.47*puddle + 0.34*wet*pow(1.0 - saturate(V.y), 4.0));
    c += dark;
    c *= 0.88 + grit.x*0.25 + 0.45*length(w0);
    c *= 0.42 + 0.58*smoothstep(0.0, 0.004, mortar);
    c *= 1.0 - 0.63*g(length(p - (s.umbrella.xyz - s.light.xyz*0.633))*2.0);
    c += 0.045*wet*ice*pow(saturate(length(w0)), 4.0);
    return c;
}

// March a short bank of moving fog, followed by high-altitude scud over the city.
fn airLight(initialC: vec3f, rd: vec3f, depth: f32, s: Shot, noise: texture_2d<f32>, jitter: f32) -> vec3f {
    var c = initialC;
    let t = s.time.x;
    if (t > 21.18) {
        let u = t - 24.0;
        let uv = rd.xz*3.26 + vec2f(0.52, 0.29)*u;
        let a = F_wisps(noise, uv, 5);
        let b = F_wisps(noise, uv*2.83 + a + vec2f(0.34, -1.45)*u, 6);
        let density = saturate(0.54 + 1.38*a + b);
        let sky = F_blue*(0.029 + 0.19*sq(density) + 0.65*g((t - 22.448)*11.0)*(0.42 + 0.58*density));
        if (depth > 16.0) {
            c = mix(c, sky, smoothstep(21.18, 22.13, t)*smoothstep(16.0, 60.0, depth));
        }
        let cover = smoothstep(22.45, 23.84, t + 0.68*a + 0.26*b);
        let f = F_blue*(0.064 + 0.11*sq(saturate(0.38 + 1.48*b + a)));
        c = mix(c, f, max(cover, smoothstep(23.5, 23.975, t)));
    } else if (t < 17.0 && s.stage.x != f32(CLOSE) && depth > 1.6) {
        let d = min(24.0, depth);
        var h: f32 = 0.0;
        var fog: vec3f = vec3f(0.0);
        for (var i: i32 = 0; i < 6; i++) {
            let p = s.eye.xyz + rd*((f32(i) + jitter)*d/6.0);
            let k = textureSampleLevel(noise, linearRepeat, (p.xz*0.67 + p.y*vec2f(0.66, 1.6) - hardRain(t)*0.23)/512.0, 0.0).x;
            let y = max(0.0, p.y);
            let f = (0.06 + sq(k))*g(y*1.1)*(0.68 + 0.32*cos(p.z*1.43));
            fog += mix(ice, rayRed, smoothstep(-2.0, 3.0, p.x))*f;
            h += f;
        }
        c = c*exp(-h*d*0.0039) + fog*d*0.00139;
    }
    return c;
}
