@group(0) @binding(0) var<uniform> shot: Shot;
@group(0) @binding(1) var<storage, read> vertices: array<Point>;
@group(0) @binding(2) var<storage, read> placements: array<vec4f>;
@group(0) @binding(3) var<uniform> axes: array<vec4f, 36>;

struct Shot {
    eye: vec4f,
    right: vec4f,
    up: vec4f,
    ahead: vec4f,
    light: vec4f,
    lx: vec4f,
    ly: vec4f,
    info: vec4f,
    time: vec4f,
}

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

fn burn(t: f32, m: i32) -> f32 {
    let on = t - 10.35 - f32(m)*0.60;
    return (0.025 + smoothstep(-0.085, 0.085, on)*(1.0 + 0.7*g((on - 0.08)*8.0)))*(1.0 - 0.92*smoothstep(23.0, 25.0, t));
}

fn engineXY(m: i32) -> vec2f {
    return vec2f(f32((m - 1)*10), f32(select(-1, 2, m == 1)));
}
