fn fogColor(rd: vec3f, s: Shot) -> vec3f {
    let teal = vec3f(0.013, 0.056, 0.089);
    let red = vec3f(0.068, 0.013, 0.019);
    return mix(teal, red, (0.6 + 0.4*sin(rd.z*6.0))*smoothstep(-0.25, 0.99, rd.x))*(0.72 + 0.41*rd.y);
}

fn nightFog(col: vec3f, p: vec3f, rd: vec3f, s: Shot) -> vec3f {
    let d = length(p - s.eye.xyz);
    let a = 0.026*min(60.0, d) + 0.008*max(0.0, d - 60.0);
    return mix(fogColor(rd, s), col, exp(-a/(1.0 + 0.006*abs(s.eye.y))));
}

@fragment
fn drawSky(@builtin(position) f: vec4f) -> @location(0) vec4f {
    let r = getRay(f.xy, shot);
    if (shot.stage.x == f32(RING)) {
        return vec4f(finalSky(r, shot, tex0), 1.0);
    }
    return vec4f(fogColor(r, shot), 1.0);
}

@fragment
fn material(v: Out) -> @location(0) vec4f {
    let m = i32(v.prop.x);
    let tone = v.prop.y;
    var N = normalize(v.nrm);
    let V = normalize(shot.eye.xyz - v.pos);
    if (dot(N, V) < 0.0) {
        N = -N;
    }
    if (shot.stage.x == f32(RING)) {
        return vec4f(finalShade(v, N, V, m, tone, shot, tex0), 1.0);
    }
    if (shot.stage.w > 0.5 && v.pos.y < 0.0) {
        discard;
    }
    var c: vec3f;
    if (m >= 100) {
        c = streetShade(v, N, V, m, tone, shot, tex0);
    } else if (m == ROAD) {
        let tc = v.clip.xy/shot.info.xy;
        c = wetStreet(v.pos, tc, V, shot, tex1, tex0);
        return vec4f(mix(c, fogColor(-V, shot), smoothstep(20.0, 135.0, length(v.pos - shot.eye.xyz))), 1.0);
    } else {
        c = metalProp(v, N, V, m, tone, shot, tex0);
    }
    return vec4f(nightFog(c, v.pos, -V, shot), 1.0);
}
