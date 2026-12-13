// The cloud banks occupy a layer below the catwalk. Integration stops at roofs and ridges.
fn noise3(n: texture_2d<f32>, p: vec3f) -> f32 {
    let z = floor(p.y);
    let f = fract(p.y);
    let cell = p.xz + vec2f(53.0, 97.0)*z;
    return mix(val(n, cell), val(n, cell + vec2f(53.0, 97.0)), f*f*(3.0 - 2.0*f));
}

fn vapour(n: texture_2d<f32>, p: vec3f, time: f32) -> f32 {
    var x = p*vec3f(0.0055, 0.013, 0.007) + vec3f(time*0.052, 7.2, 0.6);
    var f = noise3(n, x)*0.57;
    x = x.zxy*2.01 + 41.7;
    f += noise3(n, x)*0.258;
    x = x.zxy*2.18 + 47.33;
    f += noise3(n, x)*0.131;
    x = x.zxy*1.92 + 11.037;
    f += noise3(n, x)*0.078;
    let r = length((p.xz - vec2f(0.0, -365.0))*vec2f(1.26, 0.806));
    let path = g((p.y + 154.0 + sin(p.x*0.0061)*31.0)*0.014);
    let coverage = 0.237*smoothstep(241.0, 1030.0, r);
    return f + path*0.21 + coverage - 0.893;
}

fn cloudPass(color: vec3f, dir: vec3f, D: f32, pix: vec2f, s: Shot, n: texture_2d<f32>) -> vec3f {
    if (dir.y > -0.018 || D < 55.0) {
        return color;
    }
    let t = s.time.x;
    let eye = s.eye.xyz;
    let fromVal = (eye.y + 24.0)/(-dir.y);
    let to = min((eye.y + 291.0)/(-dir.y), min(D/dot(dir, s.ahead.xyz), eye.z + 2230.0));
    if (fromVal >= to) {
        return color;
    }
    let step = (to - fromVal)/23.0;
    var transmission: f32 = 1.0;
    var col: vec3f = vec3f(0.0);
    let jitter = fract(hash21(pix) + s.time.z*0.61803);
    let L = s.sun.xyz;
    for (var i: i32 = 0; i < 23; i++) {
        let p = eye + dir*(fromVal + (f32(i) + jitter)*step);
        let r = length(p.xz - vec2f(0.0, -356.0));
        if (r > 1570.0) {
            continue;
        }
        let den = vapour(n, p, t);
        if (den > 0.001) {
            let lim = smoothstep(-282.0, -218.0, p.y)*(1.0 - smoothstep(-78.0, -31.0, p.y));
            let coverage = lim*smoothstep(0.0, 0.203, den)*(1.0 - smoothstep(1182.0, 1570.0, r));
            let lit = saturate(0.61 + 3.14*(den - vapour(n, p + L*39.0 + vec3f(0.0, 12.0, 0.0), t)) - 0.951*den + 0.0013*(p.y + 148.0));
            var dye = mix(vec3f(0.091, 0.142, 0.242), vec3f(0.947, 0.536, 0.243), pow(lit, 1.4));
            dye += vec3f(0.28, 0.094, 0.038)*g(den*11.0);
            dye = mix(vec3f(0.005, 0.012, 0.029), dye, saturate(s.light.w));
            let absorb = exp(-coverage*0.0126*min(step, 49.0));
            col += dye*transmission*(1.0 - absorb);
            transmission *= absorb;
            if (transmission < 0.009) {
                break;
            }
        }
    }
    return color*transmission + col;
}

// Sample local contact occlusion before accumulation. Reversed Z preserves distant ridges.
@fragment
fn composite(@builtin(position) f: vec4f) -> @location(0) vec4f {
    let uv = f.xy/shot.info.xy;
    let z = textureLoad(depth1, vec2u(f.xy), 0);
    let D = shot.up.w/max(1.0e-8, z);
    var color = textureLoad(tex0, vec2u(f.xy), 0).xyz;
    let stage = i32(shot.stage.x);
    let t = shot.time.x;
    if (z > 0.0) {
        var occ: f32 = 0.0;
        var dir = rot(vec2f(1.0, 0.0), hash21(f.xy + 17.0*shot.time.z)*tau);
        let r = select(select(select(select(0.21 + D*0.014, 0.37, stage == MACHINE), 2.0, stage == ARK), 0.061, stage == DECK), 5.0, stage == TOWN);
        let scale = clamp(r/(D*shot.eye.w)*0.52, 0.004, 0.033);
        for (var i: i32 = 1; i <= 14; i++) {
            let k = f32(i)/14.0;
            let tc = uv + dir*vec2f(1.0, 1.0/shot.right.w)*scale*k*k;
            let dist = shot.up.w/max(1.0e-8, linearDepth(tc));
            let sep = (D - dist)/(0.51*r + 0.006*D);
            occ += smoothstep(0.025, 0.52*k + 0.058, sep)*(1.0 - smoothstep(1.13, 3.4, sep));
            dir = rot(dir, 2.39996323);
        }
        color *= pow(1.0 - 0.87*occ/14.0, 2.87);
    }
    if (stage == TOWN && shot.light.w > 0.0001) {
        let sunUv = 0.5 + projectV(shot.sun.xyz, shot)*vec2f(0.5, -0.5/shot.right.w)/shot.eye.w;
        let span = sunUv - uv;
        let falloff = g(length(span*vec2f(1.0, shot.right.w))*3.12);
        var scattered: f32 = 0.0;
        let jitter = hash21(f.xy*0.741 + 5.17*shot.time.z);
        for (var j: i32 = 0; j < 19; j++) {
            let q = uv + span*((f32(j) + jitter)*(0.961/19));
            let z2 = linearDepth(q);
            scattered += 1.0 - smoothstep(0.0, 0.000721, z2);
        }
        let fog = vec3f(0.255, 0.076, 0.014)*scattered/19.0;
        color += fog*falloff*shot.light.w;
    }
    if (stage == ARK) {
        let lens = screenPlane(uv, shot);
        color = glazing(color, ray(lens, shot), D, lens, shot);
    }
    if (stage == VAULT) {
        var dir = ray(screenPlane((f.xy + shot.info.zw)/shot.info.xy, shot), shot);
        let d = length(dir - shot.sun.xyz)/shot.sun.w;
        let angle = saturate(dot(dir, shot.sun.xyz));
        let light = shot.light.w;
        let halo = g((t - 21.99)*3.96);
        var flare = gold*((0.13 + 0.37*halo)*g(d*0.41) + 0.19*g(d*0.247)*halo);
        flare += gold*(0.011 + 0.06*halo)*pow(angle, 22.0);
        color += flare*light + vec3f(0.081, 0.046, 0.015)*halo;
        color = cloudPass(color, dir, D, f.xy, shot, tex3);
    }
    if (stage == DECK && i32(shot.stage.y) == 2) {
        // Thin convex lenses catch the sliding reflection of the lamp and the cold rail.
        var dir = ray(screenPlane((f.xy + shot.info.zw)/shot.info.xy, shot), shot);
        let x = shot.spectacles[1].xyz;
        let z = shot.spectacles[2].xyz;
        for (var j: i32 = 0; j < 2; j++) {
            let k = select(-1.0, 1.0, j > 0);
            let normal = 0.9523336*z + k*0.3050586*x;
            let delta = shot.spectacles[0].xyz + 0.048*k*x - shot.eye.xyz;
            let facing = -dot(dir, normal);
            let l = -dot(delta, normal)/max(0.001, facing);
            let q = dir*l - delta;
            let r2 = dot(q, q)/0.001072;
            if (facing > 0.04 && r2 < 1.0 && l > 0.0 && l*dot(dir, shot.ahead.xyz) < D) {
                let R = reflect(dir, normalize(normal + q*5.7));
                let band = g((R.y + 0.24*R.z - 0.146)*17.0);
                let highlight = pow(saturate(dot(R, normalize(vec3f(0.88, 0.225, -0.428)))), 325.0);
                let fresnel = 0.009 + 0.084*pow(1.0 - saturate(facing), 3.0);
                color = color*vec3f(0.962, 0.976, 0.992) + cold*(fresnel + 0.026*band) + gold*highlight*0.084;
            }
        }
    }
    if (stage == DECK && i32(shot.stage.y) == 1) {
        let d = screenPlane((f.xy + shot.info.zw)/shot.info.xy, shot) - projectV(shot.working.xyz - shot.eye.xyz, shot);
        let r = length(d)*distance(shot.eye.xyz, shot.working.xyz);
        let top = saturate(1.01 - d.y*7.0);
        let shaft = g(d.x/(0.021 + max(0.0, -d.y)*0.428))*exp(-abs(d.y)*6.8)*top;
        color += vec3f(1.0, 0.437, 0.092)*(0.157*shaft + top*(0.29*g(r*2.59) + 0.05*g(r*0.92)) + 0.02*g(d.y*553.0)*g(d.x*5.0));
    }
    if (stage == DECK && i32(shot.stage.y) == 5) {
        let d = screenPlane(uv, shot) - projectV(shot.emitter.xyz - shot.eye.xyz, shot);
        color += vec3f(1.0, 0.381, 0.05)*shot.emitter.w*0.043*(g(d.y*134.0)*g(d.x*3.1) + g(length(d)*8.36));
    }
    if (shot.time.z > 0.5) {
        color = mix(textureLoad(tex2, vec2u(f.xy), 0).rgb, color, 1.0/(shot.time.z + 1.0));
    }
    return vec4f(max(color, vec3f(0.0)), 1.0);
}

fn toneMap(f: vec4f) -> vec4f {
    let t = shot.time.x;
    let uv = f.xy/shot.info.xy;
    let lens = uv - 0.5;
    let radial = select(dot(lens, lens), 0.0, windfilmPanorama);
    let ca = lens*(0.00191*radial);
    var c = textureSample(tex0, linearClamp, uv).rgb;
    c.r = textureSample(tex0, linearClamp, uv + ca).r;
    c.b = textureSample(tex0, linearClamp, uv - ca).b;
    var halo: vec3f = vec3f(0.0);
    for (var i: i32 = 0; i < 8; i++) {
        let spread = sampleGlow(i, uv).rgb;
        halo += spread*(0.022 + 0.004*f32(i));
    }
    c += halo*vec3f(0.69, 0.534, 0.42);
    c *= 1.0 - 0.91*radial;
    c = film(c*0.99);
    c = (c - 0.021)*1.023;
    let grain = (hash21(f.xy + fract(t)*317.0) + hash21(f.xy*1.35 + fract(t)*91.0) - 1.0)*(0.018 + 0.018*c.g);
    return vec4f(saturate(c + grain*select(1.0, 0.35, windfilmPanorama))*(1.0 - smoothstep(29.648, 29.968, t)), 1.0);
}
