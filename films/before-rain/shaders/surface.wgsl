fn sq(x: f32) -> f32 {
    return x*x;
}

fn g(x: f32) -> f32 {
    return exp(-x*x);
}

fn hash21(p: vec2f) -> f32 {
    var p3 = fract(p.xyx*vec3f(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y)*p3.z);
}

fn noise2(p: vec2f) -> f32 {
    let i = floor(p);
    var a = fract(p);
    a = a*a*(3.0 - 2.0*a);
    return mix(mix(hash21(i), hash21(i + vec2f(1.0, 0.0)), a.x), mix(hash21(i + vec2f(0.0, 1.0)), hash21(i + 1.0), a.x), a.y);
}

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

fn getRay(px: vec2f, s: Shot) -> vec3f {
    let q = (px + s.info.zw - 0.5*s.info.xy)*vec2f(2.0, -2.0)*s.eye.w/s.info.x;
    return normalize(s.ahead.xyz + s.right.xyz*q.x + s.up.xyz*q.y);
}

fn projectPos(dir: vec3f, s: Shot) -> vec4f {
    let z = dot(dir, s.ahead.xyz);
    var xy = vec2f(dot(dir, s.right.xyz), dot(dir, s.up.xyz))/(s.eye.w*vec2f(1.0, s.right.w));
    xy -= s.info.zw*vec2f(2.0, -2.0)*z/s.info.xy;
    return vec4f(xy, s.up.w, z);
}

@vertex
fn model(@builtin(vertex_index) i: u32) -> Out {
    let a = vertices[i];
    let b = poses[i32(a.a.z)];
    var p = apply(b, a.p.xyz) + b.o;
    if (a.p.w >= f32(ST_KOI) && a.p.w <= f32(ST_JEWEL)) {
        let u = saturate((shot.time.x - 6.43)/1.06);
        let t = min(shot.time.x, 6.43) + 1.06*(u - u*u*u + 0.5*u*u*u*u);
        let waveWeight = smoothstep(-1.0, 2.7, a.p.x);
        let wave = 4.36*t - 1.63*a.p.x + a.a.w;
        p += waveWeight*waveWeight*(b.z*(0.524*sin(wave)) + b.y*(0.118*cos(wave*0.82)));
    }
    if (a.p.w == f32(ST_ROTOR)) {
        let center = sign(a.p.xz)*vec2f(0.339, 0.308);
        let u = saturate((shot.time.x - 6.43)/1.06);
        let sec = min(shot.time.x, 6.43) + 1.06*(u - u*u*u + 0.5*u*u*u*u);
        let q = rot(a.p.xz - center, sec*sign(center.x*center.y)*72.0);
        p += b.x*(q.x + center.x - a.p.x) + b.z*(q.y + center.y - a.p.z);
    }
    return Out(projectPos(p - shot.eye.xyz, shot), p, apply(b, a.n.xyz), a.p.xyz, a.a.xy, vec3f(a.p.w, a.n.w, a.a.w));
}
