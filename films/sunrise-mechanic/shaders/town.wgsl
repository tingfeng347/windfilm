// Sunlight in the streets scatters across a cool layer of mist in the canal.
fn cityColour(v: Out, s: Shot, n: texture_2d<f32>, N: vec3f, V: vec3f, shade: f32) -> vec3f {
    let m = i32(v.prop.x);
    let t = s.time.x;
    let d = s.light.w;
    let f = v.prop.y;
    let L = s.light.xyz;
    let p = v.pos;
    let vault = i32(s.stage.x) == VAULT;
    let R = reflect(-V, N);
    let ndl = saturate(dot(N, L));
    let rim = pow(saturate(1.0 - abs(dot(N, V))), 3.0);
    let range = length(p - s.eye.xyz);
    let glint = g(length(R - L)*6.0);
    let key = vec3f(4.3, 1.85, 0.51)*d;
    let sky = vec3f(0.118, 0.284, 0.548)*(d + 0.078);
    var base = vec3f(0.54, 0.53, 0.488);
    var emission: vec3f = vec3f(0.0);
    let uv = proj(p, N);
    let dirt = val(n, uv*0.36);
    var amount: f32 = 0.075;
    var rough: f32 = 0.21;
    if (vault && (m == MOUNTAIN || m == SNOW || m == FAR)) {
        let uv = p.xy*vec2f(0.032, 0.048) + p.z*0.0093;
        let k = clouds(n, uv, 6);
        let snow = smoothstep(27.0, 107.0, p.y + 42.0*k + 27.0*N.y);
        let rock = mix(vec3f(0.014, 0.038, 0.085), vec3f(0.267, 0.33, 0.415), snow);
        let rim = saturate(dot(N, normalize(vec3f(-0.43, 0.76, -0.26))));
        var color = rock*((0.19 + 0.74*rim + 1.53*ndl)*vec3f(1.0, 0.732, 0.54)*d + 0.091*cold)*(1.0 + 0.53*k);
        var depth = select(select(0.51, 0.37, m == SNOW), 0.23, m == MOUNTAIN);
        depth += 0.142*(1.0 - smoothstep(-330.0, 0.0, p.y));
        return mix(color, haze(-V, s)*0.648, depth);
    }
    if (m == MOUNTAIN || m == SNOW || m == FAR) {
        let dir = p.xy*vec2f(0.071, 0.089);
        let k = clouds(n, dir, 5);
        let snow = smoothstep(0.151, 0.19, p.y/max(length(p.xz), 1.0) + 0.038*k + 0.024*N.y);
        var color = mix(vec3f(0.015, 0.036, 0.117), vec3f(0.35, 0.42, 0.53), snow);
        let side = saturate(dot(N, normalize(vec3f(-0.64, 0.45, -0.17))));
        color *= 0.06 + d*(0.27 + side*0.9 + 2.0*ndl)*vec3f(1.0, 0.79, 0.69);
        color *= 1.0 + 0.75*k;
        var depth = select(select(0.543, 0.443, m == SNOW), 0.181, m == MOUNTAIN);
        depth += 0.25*(1.0 - smoothstep(0.0, 0.114, p.y/max(1.0, length(p.xz))));
        if (vault) {
            depth *= 0.66;
        }
        var layer = haze(-V, s);
        let banks = clouds(n, vec2f(p.x, p.y)*vec2f(0.005, 0.027) + vec2f(t*0.044, p.z*0.001), 5);
        let sea = saturate(0.49 + banks*1.56)*g((p.y/max(1.0, length(p.xz)) - 0.067)*14.0);
        depth += 0.16*sea;
        layer *= vec3f(0.69, 0.75, 0.95) + sea*vec3f(0.24, 0.141, 0.145);
        layer += vec3f(0.207, 0.065, 0.024)*d*sea;
        return mix(color, layer, depth);
    }
    if (m == GRASS && vault) {
        let e = clouds(n, p.xz*0.017, 5);
        let al = mix(vec3f(0.011, 0.034, 0.051), vec3f(0.091, 0.149, 0.047), saturate(0.637 + e*3.0));
        return al*f*(0.197*cold + gold*d*(ndl + 0.67))*(0.762 + 0.487*val(n, p.xz*0.215));
    }
    if (m == BIRD) {
        return vec3f(0.0013, 0.002, 0.006) + d*(vec3f(0.006, 0.004, 0.007) + vec3f(0.032, 0.025, 0.018)*saturate(ndl + N.y*0.3));
    }
    if (m == RIVER && vault) {
        let wave = clouds(n, p.xz*vec2f(0.1, 0.33) + t*0.47, 4);
        return vec3f(0.009, 0.028, 0.062) + d*(vec3f(0.81, 0.375, 0.107) + gold*wave*0.719);
    }
    if (m == RIVER) {
        let water = p.xz*vec2f(0.32, 2.3) + t*0.48;
        let wave = clouds(n, water, 5);
        let seg = abs(p.x) + 1.6*wave;
        let a = -V.x + 0.163*wave - s.sun.x;
        let q = saturate(1.0 - abs(a)*6.0);
        let caustic = pow(saturate(wave + 0.48), 5.0);
        var reflection = mix(vec3f(0.028, 0.067, 0.123), vec3f(0.106, 0.143, 0.17), smoothstep(17.0, 5.0, seg));
        let soft = g((a - 0.08)*4.0);
        reflection += (vec3f(0.48, 0.153, 0.033)*soft + gold*(2.45*caustic + 0.056)*q + gold*pow(q, 8.0)*2.34)*mix(0.4, 1.0, shade);
        return reflection*d + vec3f(0.003, 0.008, 0.017)*(0.77 + wave*0.71)*(0.77 + wave*0.74) + vec3f(0.35, 0.153, 0.041)*caustic*max(0.1, 1.0 - d);
    }
    if (m == WINDOWS || m == GLASS) {
        let a = uv*vec2f(0.529, 0.312)*(select(1.0, 0.451, vault));
        let id = floor(a);
        let cell = abs(fract(a) - 0.5);
        let vis = 1.0 - smoothstep(0.16, 0.68, max(fwidth(a).x, fwidth(a).y));
        let keycell = hash23(id + 0.85*floor(p.z*0.214));
        var windows = select((1.0 - smoothstep(0.37, 0.419, cell.x))*(1.0 - smoothstep(0.24, 0.315, cell.y)), 1.0, (m == GLASS));
        windows = mix(0.44, windows, vis);
        let lit = step(0.846, keycell.x);
        let rail = 1.0 - 0.72*smoothstep(0.205, 0.316, cell.y)*vis;
        let screen = 1.0 - 0.58*(1.0 - smoothstep(0.02, 0.05, cell.x))*vis;
        windows *= rail*screen;
        let lamp = select(vec3f(0.59, 0.77, 1.0), vec3f(1.0, 0.51, 0.18), keycell.y > 0.15);
        emission = lamp*(0.11 + 0.38*keycell.z)*lit*windows*(0.21 + 0.79*(1.0 - d))*(0.47 + 0.53*vis);
        let feel = 0.54 + 0.51*keycell.y;
        let skyBand = smoothstep(-0.21, 0.32, R.y + 0.11*(keycell.z - 0.5));
        base = mix(vec3f(0.29, 0.318, 0.376), vec3f(0.036, 0.089, 0.138)*feel, windows);
        emission += windows*d*((vec3f(0.013, 0.034, 0.064) + vec3f(0.076, 0.094, 0.17)*skyBand)*(0.64 + 0.41*keycell.z) + gold*(0.04 + 2.3*glint)*skyBand*0.72);
        amount = 0.97;
        rough = 0.13;
    }
    if (m == WARM || m == HEADLAMP) {
        emission = vec3f(1.56, 0.725, 0.24)*f + (select(vec3f(0.0), gold*3.0, m == HEADLAMP));
    }
    if (m == RED) {
        return vec3f(4.0, 0.141, 0.066)*(0.17 + 1.4*pow(saturate(sin(3.0*t + p.y)), 7.0));
    }
    if (m == ASPHALT) {
        base = vec3f(0.068, 0.079, 0.091);
    }
    if (m == MINT) {
        base = vec3f(0.093, 0.247, 0.258);
        amount = 0.47;
    }
    if (m == OLDRED) {
        base = vec3f(0.675, 0.058, 0.012);
    }
    if (m == IRON || m == BARK || m == INK) {
        base = vec3f(0.041, 0.043, 0.055);
    }
    if (m == BRASS || m == COPPER || m == STEEL) {
        base = select(select(vec3f(0.37, 0.109, 0.036), vec3f(0.37, 0.403, 0.464), m == STEEL), vec3f(0.52, 0.236, 0.058), m == BRASS);
        amount = 0.79;
        rough = 0.138;
    }
    if (m == IVORY) {
        base = vec3f(0.76, 0.709, 0.583);
    }
    if (m == ROOF || m == GRASS) {
        base = vec3f(0.159, 0.214, 0.25);
    }
    let ao = (0.69 + 0.34*smoothstep(0.0, 50.0, p.y));
    var env = sky*(0.37 + 0.42*N.y + 0.126*rim);
    env += vec3f(0.027, 0.024, 0.02)*d*max(0.0, 0.27 + 0.77*N.x);
    var color = base*f*(env*ao + key*ndl*shade);
    color += shade*amount*key*micro(N, L, V, rough);
    color += amount*d*(cold*rim*0.112 + 0.029*gold*g(R.y*7.0));
    color *= 0.85 + 0.28*dirt + 0.18*(val(n, uv*5.0) - 0.5);
    if (m == TREE) {
        let leaves = (p.xy + vec2f(p.z*0.92, p.z*1.33))*6.7;
        let noise = clouds(n, leaves, 4);
        let tip = 1.0 - abs(dot(N, V));
        if (tip + noise*1.27 > 0.92) {
            discard;
        }
        let tint = saturate(f - 0.59 + 0.87*noise);
        let canopy = mix(vec3f(0.068, 0.194, 0.076), vec3f(0.467, 0.341, 0.073), tint);
        let edge = (0.47 + 0.54*N.y + ndl*0.77)*(0.43 + 0.67*shade);
        color = canopy*f*(sky*0.63 + shade*key*0.61*ndl + gold*0.71*edge*d + gold*(0.061 + 0.155*N.y)*d) + gold*rim*0.28*d;
        color *= max(0.1, 0.72 + 2.11*noise);
    }
    var fog = 1.0 - exp(-max(0.0, range - 24.0)*0.00156*(1.16 - 0.31*saturate(p.y/106.0)));
    if (vault) {
        fog = 1.0 - exp(-max(0.0, range - 45.0)*0.000187);
    }
    let sunspot = g(length(-V - s.sun.xyz)*5.0);
    var mist = haze(-V, s)*(0.19 + 0.49*fog);
    let bank = smoothstep(160.0, 590.0, range)*(1.0 - smoothstep(5.0, 83.0, p.y));
    mist += vec3f(0.258, 0.094, 0.035)*(select(1.0, 0.066, vault))*bank*(0.88 + 0.48*val(n, p.xz*0.012))*d;
    mist += vec3f(0.249, 0.058, 0.012)*sunspot*d;
    color = mix(color, mist, fog) + emission*(1.0 - 0.71*fog);
    if (m != WARM && m != RED && m != HEADLAMP) {
        let facing = dot(normalize(vec3f(-0.25, 0.44, -0.7)), N);
        color += d*gold*(0.139*pow(rim, 1.5) + 0.041)*saturate(facing)*(0.52 + 0.48*shade);
    }
    if (vault && m == WINDOWS) {
        let b = uv*vec2f(0.24, 0.16);
        let key = hash21(floor(b));
        let f = abs(fract(b) - 0.5);
        let lights = smoothstep(0.64, 0.83, key)*(1.0 - smoothstep(0.243, 0.334, max(f.x, f.y)));
        color += lights*vec3f(0.279, 0.126, 0.031);
        color *= 1.0 - 0.375*smoothstep(0.429, 0.478, f.y);
    }
    if (vault) {
        color += vec3f(0.037, 0.016, 0.008)*d*smoothstep(-335.0, -150.0, p.y) + vec3f(0.011, 0.027, 0.057)*d;
    }
    return color;
}
