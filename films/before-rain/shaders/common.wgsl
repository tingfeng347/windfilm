@group(0) @binding(0) var<uniform> shot: Shot;
@group(0) @binding(1) var<storage, read> vertices: array<Point>;
@group(0) @binding(2) var<storage, read> poses: array<BoneFrame>;
const STREET: i32 = 0;
const CLOSE: i32 = 1;
const ORBIT: i32 = 2;
const CLIMB: i32 = 3;
const RING: i32 = 4;
const SHAFT: i32 = 1;
const STAY: i32 = 2;
const CABLE: i32 = 3;
const CARBON: i32 = 4;
const LACQUER: i32 = 5;
const ENAMEL: i32 = 6;
const BEACON: i32 = 7;
const GUIDE: i32 = 8;
const AMBER: i32 = 9;
const DRIP: i32 = 10;
const FILM: i32 = 11;
const ROAD: i32 = 12;
const ST_GRAPHITE: i32 = 100;
const ST_WET: i32 = 101;
const ST_ALLOY: i32 = 102;
const ST_TIRE: i32 = 103;
const ST_TAXI: i32 = 104;
const ST_GLASS: i32 = 105;
const ST_BLOCK: i32 = 106;
const ST_CROWN: i32 = 107;
const ST_PEARL: i32 = 108;
const ST_STORE: i32 = 109;
const ST_FINS: i32 = 110;
const ST_PANEL: i32 = 111;
const ST_PORCELAIN: i32 = 112;
const ST_COLD: i32 = 113;
const ST_BLOOD: i32 = 114;
const ST_TUBE: i32 = 115;
const ST_FIRE: i32 = 116;
const ST_AVIATION: i32 = 117;
const ST_INDIGO: i32 = 118;
const ST_SIGN: i32 = 119;
const ST_SEAL: i32 = 120;
const ST_ARROW: i32 = 121;
const ST_AD: i32 = 122;
const ST_KOI: i32 = 123;
const ST_TAIL: i32 = 124;
const ST_JEWEL: i32 = 125;
const ST_SHUTTER: i32 = 126;
const ST_SUITE: i32 = 127;
const ST_CASING: i32 = 128;
const ST_BIN: i32 = 129;
const ST_ROTOR: i32 = 130;
const F_HULL: i32 = 300;
const F_BLADES: i32 = 301;
const F_CORE: i32 = 302;
const F_ECLIPSE: i32 = 303;
const F_LUMEN: i32 = 304;
const F_NAV: i32 = 305;
const F_DELTA: i32 = 306;
const F_CITY: i32 = 307;
const F_LANTERN: i32 = 308;
const F_JADE: i32 = 309;
const F_PEGO: i32 = 310;

struct Shot {
    eye: vec4f,
    right: vec4f,
    up: vec4f,
    ahead: vec4f,
    light: vec4f,
    lx: vec4f,
    ly: vec4f,
    origin: vec4f,
    info: vec4f,
    time: vec4f,
    sun: vec4f,
    stage: vec4f,
    field: vec4f,
    umbrella: vec4f,
    data: vec4f,
}
