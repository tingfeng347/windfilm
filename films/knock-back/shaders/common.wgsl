@group(0) @binding(0) var<uniform> shot: Shot;
@group(0) @binding(1) var<storage, read> vertices: array<Point>;
@group(0) @binding(2) var<storage, read> poses: array<Bone>;
@group(0) @binding(3) var<uniform> axes: array<vec4f, 36>;
const HORIZON: i32 = 0;
const LISTEN: i32 = 1;
const BENEATH: i32 = 2;
const ASCENT: i32 = 3;
const ANSWER: i32 = 4;
const SHELL: i32 = 1;
const SHELL_EDGE: i32 = 2;
const CREAM: i32 = 3;
const SUIT: i32 = 4;
const PIPING: i32 = 5;
const WEAVE: i32 = 6;
const REFLECTOR: i32 = 7;
const KNEEPAD: i32 = 8;
const RUBBER: i32 = 9;
const SEAL: i32 = 10;
const PLASTIC: i32 = 11;
const METAL: i32 = 12;
const ALLOY: i32 = 13;
const BRASS: i32 = 14;
const BRONZE: i32 = 15;
const VISOR: i32 = 16;
const WINDOW: i32 = 17;
const CABLE: i32 = 18;
const LIGHT: i32 = 19;
const SIGNAL: i32 = 20;
const CARMINE: i32 = 21;
const WEBBING: i32 = 22;
const THREAD: i32 = 23;
const PANEL: i32 = 24;
const FOIL: i32 = 25;
const TREAD: i32 = 26;
const CERAMIC: i32 = 27;
const ICE_EDGE: i32 = 50;
const SERAC: i32 = 51;
const FLOE: i32 = 52;
const FROST: i32 = 53;
const ICE_WALL: i32 = 54;
const MANTLE: i32 = 100;
const FIN: i32 = 101;
const FILAMENT: i32 = 102;
const CHORD: i32 = 103;
const FIBER: i32 = 104;
const CAPILLARY: i32 = 105;
const EMBER: i32 = 106;
const IRIS: i32 = 107;
const INNER: i32 = 108;
const KITE: i32 = 109;
const GILL: i32 = 110;
const PALM: i32 = 150;
const DIGIT: i32 = 151;
const VESSEL: i32 = 152;
const TENDON: i32 = 153;
const PAD: i32 = 154;
const WEB: i32 = 155;
const PORE: i32 = 156;
const WRIST: i32 = 157;
const PAPILLA: i32 = 158;
// Points and distances are in metres. The datum is the top of the ice.
struct Shot {
    eye: vec4f,
    right: vec4f,
    up: vec4f,
    ahead: vec4f,
    light: vec4f,
    lx: vec4f,
    ly: vec4f,
    shadow: vec4f,
    info: vec4f,
    time: vec4f,
    take: vec4f,
    knock: vec4f,
    person: vec4f,
    contact: vec4f,
    lure: vec4f,
    pulse: vec4f,
    wake: vec4f,
}

fn sq(x: f32) -> f32 {
    return x*x;
}

fn g(x: f32) -> f32 {
    return exp(-x*x);
}

fn fall(lo: f32, hi: f32, x: f32) -> f32 {
    return 1.0 - smoothstep(lo, hi, x);
}

fn hash22(p: vec2f) -> vec2f {
    var p3 = fract(p.xyx*vec3f(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.xx + p3.yz)*p3.zy);
}

fn hash21(p: vec2f) -> f32 {
    return hash22(p).x;
}

fn tex(n: texture_2d<f32>, p: vec2f) -> vec4f {
    return textureSampleLevel(n, linearRepeat, (p + 0.5)/512.0, 0.0);
}

fn noise(n: texture_2d<f32>, p: vec2f) -> vec4f {
    let f = fract(p);
    return tex(n, floor(p) + f*f*(3.0 - 2.0*f)) - 0.5;
}

fn vol(n: texture_2d<f32>, p: vec3f) -> vec3f {
    var f = fract(p);
    f = f*f*(3.0 - 2.0*f);
    let o = vec2f(89.0, 17.0);
    let uv = floor(p.xy) + f.xy + floor(p.z)*o;
    return mix(tex(n, uv).xyz, tex(n, uv + o).xyz, f.z) - 0.5;
}

fn fBm(n: texture_2d<f32>, initialP: vec2f, k: i32, r: f32) -> vec3f {
    var p = initialP;
    var sum: vec3f = vec3f(0.0);
    var w: f32 = 0.63;
    for (var i: i32 = 0; i < k; i++) {
        sum += w*noise(n, p).xyz;
        p = vec2f(1.706*p.x - 1.22*p.y, 1.22*p.x + 1.706*p.y) + 27.11;
        w *= r;
    }
    return sum;
}

fn vfBm(n: texture_2d<f32>, initialP: vec3f, k: i32) -> vec3f {
    var p = initialP;
    var sum: vec3f = vec3f(0.0);
    var w: f32 = 0.658;
    for (var i: i32 = 0; i < k; i++) {
        sum += w*vol(n, p);
        p = vec3f(1.5*p.y - 1.37*p.z, 1.37*p.y + 1.5*p.z, 2.04*p.x) + 18.13;
        w *= 0.579;
    }
    return sum;
}
