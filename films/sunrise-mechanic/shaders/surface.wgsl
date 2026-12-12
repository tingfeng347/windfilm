struct Point {
    p: vec4f,
    n: vec4f,
    a: vec4f,
}

struct BoneFrame {
    x: vec3f,
    y: vec3f,
    z: vec3f,
    o: vec3f,
}

fn apply(b: BoneFrame, p: vec3f) -> vec3f {
    return b.x*p.x + b.y*p.y + b.z*p.z;
}

struct Out {
    @builtin(position) clip: vec4f,
    @location(0) pos: vec3f,
    @location(1) nrm: vec3f,
    @location(2) local: vec3f,
    @location(3) uv: vec2f,
    @location(4) @interpolate(flat) prop: vec3f,
}

fn lightSpace(initialP: vec3f, s: Shot) -> vec3f {
    var p = initialP;
    p -= s.origin.xyz;
    return vec3f(dot(p, s.lx.xyz)/s.lx.w, dot(p, s.ly.xyz)/s.lx.w, 0.5 - dot(p, s.light.xyz)/s.ly.w);
}

fn positionVal(v: Point, b: BoneFrame, s: Shot) -> vec3f {
    var p = v.p.xyz;
    if ((v.p.w == f32(BUTTON) || v.p.w == f32(EYE) || v.p.w == f32(PUPIL) || v.p.w == f32(SCLERA)) && v.a.z == 4.0) {
        p.z -= s.stage.z*0.012;
    }
    if (s.stage.x == f32(DECK) && v.a.z == 26.0) {
        // The lash pivots down. Both canthi and the crease stay attached to the cheek.
        let arc = max(0.0, cos((abs(p.x) - 0.0375)*71.3998));
        let lower = s.stage.z*arc*(select(1.0, 1.0 - v.a.y, v.p.w == f32(SKIN)));
        p.y -= 0.01433*lower;
        p.z += 0.00168*lower;
    }
    if (v.p.w == f32(BIRD) && abs(v.a.w) > 0.1) {
        let t = s.time.x;
        let idx = v.a.z - 150.0;
        let u = v.a.x;
        let phase = t*(10.4 + sin(idx*3.68)*1.81) + idx*8.775;
        let h = (0.28 + 0.72*smoothstep(-0.4, 0.3, sin(idx*5.08 + 3.0*t)))*sin(phase - 1.44*u);
        p.y += u*h*0.81;
        p.z *= 1.0 - 0.188*sq(h);
    }
    return apply(b, p) + b.o;
}

@vertex
fn shadow(@builtin(vertex_index) i: u32) -> @builtin(position) vec4f {
    let a = vertices[i];
    if ((shot.stage.x == f32(ARK) && a.a.w > 730.0) || (shot.stage.x == f32(VAULT) && a.a.w > 700.0) || a.p.w == f32(DUST) || a.p.w == f32(LOGO) || a.p.w == f32(STEAM) || a.p.w == f32(SPARK) || a.p.w == f32(PLUME)) {
        return vec4f(2.0, 2.0, 0.0, 1.0);
    }
    let p = positionVal(a, poses[i32(a.a.z)], shot);
    return vec4f(lightSpace(p, shot), 1.0);
}

@vertex
fn model(@builtin(vertex_index) i: u32) -> Out {
    let a = vertices[i];
    let b = poses[i32(a.a.z)];
    let p = positionVal(a, b, shot);
    let dir = p - shot.eye.xyz;
    let z = dot(dir, shot.ahead.xyz);
    var xy = vec2f(dot(dir, shot.right.xyz), dot(dir, shot.up.xyz))/(shot.eye.w*vec2f(1.0, shot.right.w));
    xy -= shot.info.zw*vec2f(2.0, -2.0)*z/shot.info.xy;
    return Out(vec4f(xy, shot.up.w, z), p, apply(b, a.n.xyz), a.p.xyz, a.a.xy, vec3f(a.p.w, a.n.w, a.a.w));
}

fn visibility(p: vec3f, N: vec3f, s: Shot, map: texture_depth_2d) -> f32 {
    let tex = s.lx.w/f32(textureDimensions(map).x);
    let v = lightSpace(p + N*tex*1.74 + s.light.xyz*tex*0.56, s);
    let uv = v.xy*vec2f(0.5, -0.5) + 0.5;
    let d = v.z - 0.000017;
    let inner = max(abs(v.x), abs(v.y));
    if (inner > 1.0 || abs(v.z - 0.5) > 0.5) {
        return 1.0;
    }
    var result: f32 = 0.0;
    for (var j: i32 = 0; j < 4; j++) {
        let offset = vec2f(f32((j & 1)), f32((j >> 1))) - 0.5;
        result += textureSampleCompareLevel(map, compareDepth, uv + offset*(1.34/f32(textureDimensions(map).x)), d);
    }
    return mix(result*0.25, 1.0, smoothstep(0.89, 1.0, inner));
}

fn micro(N: vec3f, L: vec3f, V: vec3f, a: f32) -> f32 {
    let H = normalize(L + V);
    let h = saturate(dot(N, H));
    let l = saturate(dot(N, L));
    let v = saturate(dot(N, V));
    let f = 0.13 + 0.87*pow(1.0 - saturate(dot(H, V)), 5.0);
    return min(6.0, a*a*f/(4.0*sq(h*h*(a*a - 1.0) + 1.0)*(v + 0.17)))*smoothstep(0.0, 0.18, l);
}

fn proj(p: vec3f, N: vec3f) -> vec2f {
    let a = abs(N);
    return select(select(p.yz, p.xz, a.y > a.x), p.xy, a.z > max(a.x, a.y));
}
