struct Point {
    p: vec4f,
    n: vec4f,
    a: vec4f,
}

struct Bone {
    x: vec3f,
    y: vec3f,
    z: vec3f,
    o: vec3f,
}

fn apply(b: Bone, p: vec3f) -> vec3f {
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

fn projectUV(a: vec3f, s: Shot) -> vec2f {
    let p = projectPos(a - s.eye.xyz, s);
    return p.xy*vec2f(0.5, -0.5)/p.w + 0.5;
}

@vertex
fn model(@builtin(vertex_index) i: u32) -> Out {
    let a = vertices[i];
    let b = poses[i32(a.a.z)];
    let p = apply(b, a.p.xyz) + b.o;
    let n = normalize(b.x*a.n.x + b.y*a.n.y + b.z*(a.n.z/dot(b.z, b.z)));
    return Out(projectPos(p - shot.eye.xyz, shot), p, n, a.p.xyz, a.a.xy, vec3f(a.p.w, a.n.w, a.a.w));
}

fn lightSpace(initialP: vec3f, s: Shot, far: bool) -> vec3f {
    var p = initialP;
    p -= select(s.shadow.xyz, vec3f(0.0), far);
    let range = select(s.shadow.w, 95.0, far);
    return vec3f(dot(p, s.lx.xyz), dot(p, s.ly.xyz), -dot(p, s.light.xyz))/range;
}

@vertex
fn shadowVert(@builtin(vertex_index) i: u32) -> @builtin(position) vec4f {
    let a = vertices[i];
    let b = poses[i32(a.a.z)];
    let p = lightSpace(apply(b, a.p.xyz) + b.o, shot, shot.take.w > 1.5);
    return vec4f(p.xy, 0.5 + 0.198*p.z, 1.0);
}

fn occlusion(p: vec3f, normal: vec3f, s: Shot, map: texture_depth_2d, far: bool) -> f32 {
    let bias = 1.0/f32(textureDimensions(map).x);
    let coord = lightSpace(p + normal*(select(0.00172, 0.041, far)), s, far);
    if (any(abs(coord.xy) > vec2f(0.997)) || abs(coord.z) > 2.44) {
        return 1.0;
    }
    let uv = coord.xy*vec2f(0.5, -0.5) + 0.5;
    let z = 0.5 + 0.198*coord.z - bias*0.87;
    var vis: f32 = 0.0;
    var delta = vec2f(0.71, 0.48)*bias;
    for (var i: i32 = 0; i < 4; i++) {
        vis += textureSampleCompareLevel(map, compareDepth, uv + delta, z);
        delta = vec2f(-delta.y, delta.x);
    }
    return vis*0.25;
}

fn visAt(p: vec3f, normal: vec3f, s: Shot, map: texture_depth_2d, ground: texture_depth_2d) -> f32 {
    return occlusion(p, normal, s, map, false)*occlusion(p, normal, s, ground, true);
}

fn specular(n: vec3f, v: vec3f, l: vec3f, rough: f32) -> f32 {
    let h = normalize(v + l);
    let nv = max(dot(n, v), 0.001);
    let nl = saturate(dot(n, l));
    let nh = saturate(dot(n, h));
    let a2 = sq(sq(rough));
    let den = sq(1.0 + sq(nh)*(a2 - 1.0));
    let k = 0.5*sq(rough);
    return (0.25*a2*nl)/(max(1.0e-10, den)*mix(nv, 1.0, k)*mix(nl, 1.0, k));
}
