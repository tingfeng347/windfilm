fn exhaust(idx: i32) -> vec3f {
    if (!(idx != 0)) {
        return vec3f(62.0, 1.0, 0.0);
    }
    return vec3f(57.0, 1.0 + (select(-5.36, 5.36, idx <= 2)), select(-7.5, 7.5, (idx % 2 != 0)));
}

fn nozzleRadius(idx: i32) -> f32 {
    return select(3.43, 5.34, idx == 0);
}

fn port(p: vec3f, id: i32, t: f32, n: texture_2d<f32>) -> vec3f {
    let q = (p - exhaust(id)).yz/nozzleRadius(id);
    let r = length(q);
    let a = atan2(q.y, q.x);
    let edge = g((r - 0.82)*52.0) + 0.6*g((r - 0.925)*93.0);
    let vanes = pow(0.5 + 0.5*cos(a*32.0), 5.0);
    let tick = 0.85 + 0.11*val(n, q*7.0 + t*3.51);
    let core = 1.17*g(r*2.21) + 0.314*g(r*1.31);
    let blue = vec3f(0.056, 0.497, 1.69);
    return tick*(blue*(edge*(0.47 + 0.76*vanes) + core*2.18 + g((r - 0.51)*16.0)*0.44 + 0.108*vanes) + vec3f(0.73, 1.12, 1.67)*g(r*3.46)*5.11);
}

fn gardenSurface(v: Out, s: Shot, n: texture_2d<f32>, N: vec3f, V: vec3f) -> vec3f {
    let p = v.pos - s.working.xyz;
    let y = p.y/s.data.x;
    let m = i32(v.prop.x);
    let f = v.prop.y;
    let arclight = vec3f(-9.88, 6.931, -11.78);
    let u = arclight - p;
    let a = length(u);
    let rim = g(a*0.144);
    if (v.prop.z > 732.5) {
        let k = clouds(n, p.xy*vec2f(0.22, 0.869), 6);
        let sky = mix(vec3f(1.83, 0.529, 0.078), vec3f(0.12, 0.21, 0.37), smoothstep(0.09, 1.0, y));
        return sky*(0.663 + 0.36*k) + gold*rim*0.77;
    }
    if (v.prop.z > 731.5) {
        if (m == SOLAR) {
            return vec3f(14.0, 7.01, 1.64);
        }
        if (m == CORONA) {
            return vec3f(2.38, 0.96, 0.21);
        }
        return vec3f(0.063, 0.038, 0.029) + gold*0.156*saturate(N.y);
    }
    let light = saturate(dot(N, normalize(u)));
    var color = vec3f(0.017, 0.025, 0.047) + vec3f(0.416, 0.148, 0.035)*light;
    if (m == SNOW || m == MOUNTAIN || m == FAR) {
        return color*0.667 + vec3f(0.147, 0.061, 0.038)*(0.72 + rim + 0.38*val(n, p.xy*5.0));
    }
    let q = proj(p, N)*vec2f(21.0, 16.0);
    let w = abs(fract(q) - 0.5);
    if (m == WINDOWS || m == GLASS) {
        let lit = step(0.61, hash21(floor(q) + p.x*0.02))*(1.0 - smoothstep(0.164, 0.393, max(w.x, w.y)));
        color += gold*lit*1.8;
    }
    if (m == WARM || m == BRASS || m == RIVER) {
        color += gold*0.81;
    }
    return color*f + gold*rim*0.06;
}

fn steelHull(v: Out, s: Shot, n: texture_2d<f32>, N: vec3f, V: vec3f, shade: f32) -> vec3f {
    let p = v.pos;
    let t = s.time.x;
    let m = i32(v.prop.x);
    let tone = v.prop.y;
    if (v.prop.z > 730.5) {
        return gardenSurface(v, s, n, N, V);
    }
    if (m == WARM) {
        return vec3f(2.48, 1.387, 0.438)*tone;
    }
    if (m == COOL) {
        return vec3f(0.279, 1.08, 2.465)*tone;
    }
    if (m == BEACON) {
        return vec3f(7.81, 0.081, 0.042)*(0.1 + pow(0.5 + 0.5*cos(t*4.28 + p.y*0.071), 12.0));
    }
    if (m == THRUSTER) {
        return port(p, i32(tone) - 1, t, n);
    }
    let L = s.light.xyz;
    let R = reflect(-V, N);
    let ndl = saturate(dot(L, N));
    let rim = pow(saturate(1.0 - abs(dot(N, V))), 3.0);
    var albedo = select(select(select(select(select(select(select(select(vec3f(0.018, 0.024, 0.031), vec3f(0.027, 0.056, 0.159), m == ARRAY), vec3f(0.067, 0.088, 0.121), m == IRON), vec3f(0.512, 0.157, 0.074), m == COPPER), vec3f(0.573, 0.319, 0.096), m == BRASS), vec3f(0.392, 0.407, 0.422), m == STEEL), vec3f(0.672, 0.128, 0.031), m == HULLRED), vec3f(0.192, 0.216, 0.263), m == HULLGRAY), vec3f(0.739, 0.747, 0.753), m == HULL);
    let uv = proj(p, N);
    var tc = uv*vec2f(1.05, 1.67);
    tc.x += floor(tc.y)*0.423;
    let tile = abs(fract(tc) - 0.5);
    let id = hash23(floor(tc));
    let fp = length(fwidth(tc));
    let line = smoothstep(0.45, 0.491, max(tile.x, tile.y));
    let paint = val(n, uv*43.0) - 0.5;
    let blotch = clouds(n, uv*3.81, 4);
    let visible = 1.0 - smoothstep(0.08, 0.46, fp);
    var surface = 0.81 + 0.32*id.x + 0.34*paint + 0.38*blotch;
    surface *= 1.0 - 0.73*line + 0.16*g((max(tile.x, tile.y) - 0.446)*63.0);
    albedo *= tone*mix(0.947, surface, 0.2 + 0.8*visible);
    if (m == ARRAY) {
        albedo += 0.158*vec3f(1.0, 0.486, 0.247)*line;
    }
    let rough = clamp(0.23 + 0.113*blotch + 0.092*paint, 0.088, 0.465);
    let key = vec3f(2.74, 2.02, 1.245);
    let amb = mix(vec3f(0.013, 0.021, 0.048), vec3f(0.137, 0.236, 0.482), 0.5 + 0.5*N.y);
    let bounce = normalize(vec3f(0.956, 0.332, 0.67));
    let nd = saturate(dot(N, bounce));
    let moon = vec3f(0.241, 0.461, 0.914);
    var color = albedo*(amb + shade*key*ndl + moon*0.34*nd);
    color += shade*key*micro(N, L, V, rough);
    color += moon*(0.39*micro(N, bounce, V, rough) + 0.16*rim + 0.122*pow(saturate(dot(R, bounce)), 13.0));
    let fromGarden = s.working.xyz + vec3f(0.0, 7.27, 0.0) - p;
    let heat = 1.0/(1.0 + dot(fromGarden, fromGarden)*0.00175);
    color += gold*heat*(albedo*0.962*saturate(dot(N, normalize(fromGarden))) + 0.24*rim);
    color += gold*rim*0.14*saturate(N.y);
    if (p.x > 32.0) {
        for (var j: i32 = 0; j < 5; j++) {
            let a = exhaust(j) + vec3f(2.68, 0.0, 0.0) - p;
            color += vec3f(0.073, 0.471, 1.41)*max(0.06, dot(N, normalize(a)))*8.3/(3.0 + dot(a, a));
        }
    }
    return color;
}

fn glazing(initialColor: vec3f, dir: vec3f, D: f32, pos: vec2f, s: Shot) -> vec3f {
    var color = initialColor;
    let radii = vec3f(s.working.w, s.data.x, s.working.w);
    let at = (s.eye.xyz - s.working.xyz)/radii;
    let d = dir/radii;
    let k = dot(d, d);
    let b = dot(d, at);
    let det = b*b - k*(dot(at, at) - 1.0);
    if (det > 0.0) {
        let l = (-b - sqrt(det))/k;
        let z = D/dot(dir, s.ahead.xyz);
        let u = at + d*l;
        // The line also hits the dome when the ray points away from the ark.
        if (l > 0.0 && u.y > 0.0 && l < z) {
            let N = normalize(u/radii);
            let R = reflect(dir, N);
            let fresnel = pow(saturate(1.0 + dot(dir, N)), 2.75);
            let band = g((R.y - 0.464)*17.0);
            let glint = pow(saturate(dot(R, s.light.xyz)), 166.0);
            let sheen = cold*(fresnel*0.794 + 0.014 + 0.082*band);
            let fog = vec3f(0.69, 0.214, 0.048);
            let h = 1.0 - exp(-max(0.0, min(z - l, 43.0))*0.017);
            color = mix(color, fog, h*0.75)*(1.0 - 0.62*fresnel) + sheen + gold*glint*1.93;
            color += vec3f(0.277, 0.124, 0.036)*g((u.y - 0.26)*3.67);
        }
    }
    for (var j: i32 = 0; j < 5; j++) {
        let p = exhaust(j) - s.eye.xyz;
        let dist = length(p);
        let r = nozzleRadius(j)/dist;
        let center = projectV(p, s);
        let e = (pos - center)/r;
        let f = (projectV(p + vec3f(13.0, 0.0, 0.0), s) - center)/r;
        let v = saturate(dot(e, f)/dot(f, f));
        let jet = g(length(e - v*f)*1.46)*exp(-v*3.7);
        let dye = vec3f(0.051, 0.421, 1.419);
        color += dye*(jet*0.43 + 0.063*g(length(e)*0.579) + 0.049*g(e.y*21.0)*exp(-abs(e.x)*0.15));
    }
    return color;
}
