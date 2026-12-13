@fragment
fn composite(@builtin(position) f: vec4f) -> @location(0) vec4f {
    let z = textureLoad(depth1, vec2u(f.xy), 0);
    var color = textureLoad(tex0, vec2u(f.xy), 0).xyz;
    if (shot.stage.x == f32(RING)) {
        let rd = getRay(f.xy, shot);
        color = finalAir(color, rd, select(shot.up.w/(z*dot(shot.ahead.xyz, rd)), 1e7, z == 0.0), shot, tex3);
    } else {
        let rd = getRay(f.xy, shot);
        let j = fract(hash21(f.xy) + shot.time.z*0.61803399);
        color = airLight(color, rd, select(shot.up.w/(z*dot(shot.ahead.xyz, rd)), 1e7, z == 0.0), shot, tex3, j);
    }
    if (shot.time.z > 0.5) {
        color = mix(textureLoad(tex2, vec2u(f.xy), 0).rgb, color, 1.0/(shot.time.z + 1.0));
    }
    let blur = shot.stage.y*(1.0 - shot.ahead.w*z/shot.up.w)/(2.0*shot.eye.w*shot.ahead.w);
    return vec4f(max(color, vec3f(0.0)), clamp(blur, -0.044, 0.044));
}

@fragment
fn aperture(@builtin(position) f: vec4f) -> @location(0) vec4f {
    let uv = f.xy/shot.info.xy;
    let center = textureLoad(tex0, vec2u(f.xy), 0);
    let radius = abs(center.a);
    if (radius*shot.info.x < 0.71) {
        return center;
    }
    var dir = rot(vec2f(1.0, 0.0), hash21(f.xy*0.38)*tau);
    var mass: f32 = 1.0;
    var color = center.rgb;
    let n = select(select(24, 47, radius > 0.007), 103, radius > 0.015);
    for (var j: i32 = 0; j < n; j++) {
        let q = sqrt((f32(j) + 0.71)/f32(n));
        let tc = uv + dir*vec2f(1.0, 1.0/shot.right.w)*radius*q;
        let v = textureSample(tex0, linearClamp, tc);
        var w = smoothstep(0.62, 1.0, (abs(v.a) + 0.00034)/(radius*q + 0.00001));
        w *= 1.0 + min(1.9, max(v.g, v.r))*0.53;
        if (center.a < 0.0 && v.a > 0.0) {
            w = 1.0;
        }
        mass += w;
        color += w*v.rgb;
        dir = vec2f(-0.7373689*dir.x - 0.6754903*dir.y, 0.6754903*dir.x - 0.7373689*dir.y);
    }
    return vec4f(color/mass, 1.0);
}

fn toneMap(f: vec4f) -> vec4f {
    let t = shot.time.x;
    var uv = f.xy/shot.info.xy;
    let lens = uv - 0.5;
    let radial = select(dot(lens, lens), 0.0, windfilmPanorama);
    if (!windfilmPanorama && shot.stage.x != f32(RING) && shot.stage.x != f32(CLOSE)) {
        // Water on the optical flat. Separate slow gravity paths from rain in the scene.
        let t0 = hardRain(t);
        let cover = select(smoothstep(17.0, 18.34, t)*(1.0 - smoothstep(20.6, 22.7, t)), 1.0 - smoothstep(12.68, 16.22, t), t < 17.0);
        for (var i: i32 = 0; i < 2; i++) {
            let grid = select(12.9, 5.4, i == 0);
            let coord = uv*vec2f(1.0, 0.5625)*grid + f32(15*i);
            var p = fract(coord) - 0.5;
            let seed = hash21(floor(coord) + 0.12);
            let age = fract(7.1*seed + (select(t - 17.0, t0, t < 17.0))*(0.15 + seed*0.14));
            p -= 0.48*(vec2f(fract(seed*31.0), seed) - 0.5);
            p.y -= 0.22*age*age;
            let r = (0.018 + 0.094*sq(fract(seed*45.7)))*smoothstep(0.21, 0.37, length(lens));
            p.y *= 0.74;
            let d = length(p)/max(0.0001, r);
            let mask = (1.0 - smoothstep(0.42, 1.32, d))*cover*smoothstep(0.0, 0.16, age)*(1.0 - smoothstep(0.69, 1.0, age));
            uv += mask*p*vec2f(0.74, 1.32)/grid;
        }
    }
    let ca = lens*(0.00191*radial);
    var c = textureSample(tex0, linearClamp, uv).rgb;
    c.r = textureSample(tex0, linearClamp, uv + ca).r;
    c.b = textureSample(tex0, linearClamp, uv - ca).b;
    var halo: vec3f = vec3f(0.0);
    for (var i: i32 = 0; i < 8; i++) {
        let spread = sampleGlow(i, uv).rgb;
        halo += spread*(0.022 + 0.004*f32(i));
    }
    c += halo*vec3f(0.78, 0.74, 0.8);
    c *= 1.0 - 0.91*radial;
    if (shot.stage.x != f32(RING)) {
        c = max(vec3f(0.0), c - vec3f(0.003, 0.0064, 0.009));
        c *= vec3f(0.96, 0.936, 0.917);
        if (shot.stage.x == f32(CLOSE) &&
            (!windfilmPanorama || dot(shot.data.xyz - shot.eye.xyz, shot.ahead.xyz) > 0.0)) {
            let q = projectPos(shot.data.xyz - shot.eye.xyz, shot).xy/dot(shot.data.xyz - shot.eye.xyz, shot.ahead.xyz);
            let delta = uv - 0.5 - q*vec2f(0.5, -0.5);
            c += ice*0.039*g((delta.y + 0.05)*177.0)*g(delta.x*4.0);
        }
    }
    c = film(c*0.986);
    c = (c - 0.021)*1.023;
    let grain = (hash21(f.xy + fract(t)*317.0) + hash21(f.xy*1.35 + fract(t)*91.0) - 1.0)*(0.018 + 0.018*c.g);
    return vec4f(saturate(c + grain*select(1.0, 0.35, windfilmPanorama))*(1.0 - step(29.58, t)), 1.0);
}
