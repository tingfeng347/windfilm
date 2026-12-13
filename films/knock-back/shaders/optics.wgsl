@fragment
fn composite(@builtin(position) f: vec4f) -> @location(0) vec4f {
    let tc = f.xy/shot.info.xy;
    let z = textureLoad(depth1, vec2u(f.xy), 0);
    let D = shot.up.w/max(0.00000051, z);
    var c = textureLoad(tex0, vec2u(f.xy), 0).xyz;
    let scale = 2.0*D*shot.eye.w;
    if (D < 84.0 && D > 0.0) {
        var occ: f32 = 0.0;
        var dir = rot(vec2f(1.0, 0.0), (hash21(f.xy) + 0.381966*shot.time.z)*tau);
        let size = clamp(0.182/scale, 0.0061, 0.037);
        for (var i: i32 = 0; i < 21; i++) {
            let u = (f32(i) + 0.44)/21.0;
            let uv = tc + dir*vec2f(1.0, 1.0/shot.right.w)*size*u;
            let d = shot.up.w/max(0.00000021, linearDepth(uv));
            let delta = (D - d)/(size*u*scale + 0.001);
            occ += smoothstep(0.16, 0.81, delta)*fall(1.82, 4.2, delta);
            dir = rot(dir, 2.39996323);
        }
        c *= exp(-1.44*occ/21.0);
    }
    if (shot.time.z > 0.5) {
        c = mix(textureLoad(tex2, vec2u(f.xy), 0).rgb, c, 1.0/(shot.time.z + 1.0));
    }
    let blur = shot.take.y*(1.0 - shot.ahead.w*z/shot.up.w)/(2.0*shot.eye.w*shot.ahead.w);
    return vec4f(max(c, vec3f(0.0)), clamp(blur, -0.035, 0.035));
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
    let uv = f.xy/shot.info.xy;
    let lens = uv - 0.5;
    let radial = select(dot(lens, lens), 0.0, windfilmPanorama);
    let ca = lens*(0.00169*radial);
    var c = textureSample(tex0, linearClamp, uv).rgb;
    c.r = textureSample(tex0, linearClamp, uv + ca).r;
    c.b = textureSample(tex0, linearClamp, uv - ca).b;
    var halo: vec3f = vec3f(0.0);
    for (var i: i32 = 0; i < 8; i++) {
        let spread = sampleGlow(i, uv).rgb;
        halo += spread*(0.014 + 0.0028*f32(i))*(0.41 + 0.78*smoothstep(0.16, 1.24, max(spread.b, spread.r)));
    }
    c += halo*vec3f(0.895, 0.91, 0.986);
    c *= 1.0 - 0.87*radial;
    c = film(max(vec3f(0.0), c - 0.00083)*0.964);
    c = (c - 0.019)*1.023;
    let grain = (hash21(f.xy + fract(shot.time.x)*317.0) + hash21(f.xy*1.35 + fract(shot.time.x)*91.0) - 1.0)*(0.012 + 0.017*c.g);
    return vec4f(saturate(c + grain*select(1.0, 0.35, windfilmPanorama)), 1.0);
}
