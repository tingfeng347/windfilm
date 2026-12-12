@group(0) @binding(0) var<uniform> shot: Shot;
@group(0) @binding(1) var<storage, read> vertices: array<Point>;
@group(0) @binding(2) var<storage, read> poses: array<BoneFrame>;
const TOWN: i32 = 0;
const DECK: i32 = 1;
const MACHINE: i32 = 2;
const VAULT: i32 = 3;
const ARK: i32 = 4;
const STEEL: i32 = 0;
const INK: i32 = 1;
const IRON: i32 = 2;
const NICKEL: i32 = 3;
const BRASS: i32 = 4;
const COPPER: i32 = 5;
const IVORY: i32 = 6;
const OLDRED: i32 = 7;
const WARNING: i32 = 8;
const RUBBER: i32 = 9;
const PAINT: i32 = 10;
const WARM: i32 = 11;
const COOL: i32 = 12;
const RED: i32 = 13;
const LAMP: i32 = 14;
const STRIPE: i32 = 15;
const SLOTS: i32 = 16;
const PANEL: i32 = 17;
const MESH: i32 = 18;
const LOGO: i32 = 19;
const RUST: i32 = 20;
const WOOD: i32 = 21;
const WHITE: i32 = 22;
const STONE: i32 = 23;
const WALL: i32 = 24;
const MINT: i32 = 25;
const WINDOWS: i32 = 26;
const GLASS: i32 = 27;
const SUNGLASS: i32 = 28;
const ROOF: i32 = 29;
const TILE: i32 = 30;
const RIVER: i32 = 31;
const ASPHALT: i32 = 32;
const TRACK: i32 = 33;
const TREE: i32 = 34;
const BARK: i32 = 35;
const LEAF: i32 = 36;
const BIRD: i32 = 37;
const MOUNTAIN: i32 = 38;
const SNOW: i32 = 39;
const FAR: i32 = 40;
const GRASS: i32 = 41;
const HEADLAMP: i32 = 42;
const SUIT: i32 = 43;
const LEMON: i32 = 44;
const REFLECT: i32 = 45;
const BOOT: i32 = 46;
const SEAM: i32 = 47;
const WOOL: i32 = 48;
const DENIM: i32 = 49;
const GLOVE: i32 = 50;
const KNIT: i32 = 51;
const LEATHER: i32 = 52;
const SKIN: i32 = 53;
const LIP: i32 = 54;
const REDSKIN: i32 = 55;
const FURROW: i32 = 56;
const HAIR: i32 = 57;
const HAIRDARK: i32 = 58;
const EYE: i32 = 59;
const PUPIL: i32 = 60;
const SCLERA: i32 = 61;
const SPECS: i32 = 62;
const BUTTON: i32 = 63;
const EAR: i32 = 64;
const ENAMEL: i32 = 65;
const CHIP: i32 = 66;
const BRICK: i32 = 67;
const DIAL: i32 = 68;
const LABEL: i32 = 69;
const STAMP: i32 = 70;
const WIRE: i32 = 71;
const GOLD: i32 = 72;
const BULB: i32 = 73;
const FLUX: i32 = 74;
const THROAT: i32 = 75;
const CURRENT: i32 = 76;
const DEADCELL: i32 = 77;
const PLASMA: i32 = 78;
const JADE: i32 = 79;
const OFF: i32 = 80;
const GUIDE: i32 = 81;
const RUBY: i32 = 82;
const PORT: i32 = 83;
const SPARK: i32 = 84;
const DUST: i32 = 85;
const STEAM: i32 = 86;
const OIL: i32 = 87;
const ROSETTE: i32 = 88;
const CORONA: i32 = 89;
const SOLAR: i32 = 90;
const CEILING: i32 = 91;
const SKYLIGHT: i32 = 92;
const RIMLIGHT: i32 = 93;
const HULL: i32 = 94;
const HULLGRAY: i32 = 95;
const HULLRED: i32 = 96;
const CERAMIC: i32 = 97;
const THRUSTER: i32 = 98;
const PLUME: i32 = 99;
const PANE: i32 = 100;
const HABITAT: i32 = 101;
const ARRAY: i32 = 102;
const BEACON: i32 = 103;
const CABLE: i32 = 104;
const VENT: i32 = 105;
const RAD: i32 = 106;

// Shared material IDs and uniform buffer layout.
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
    emitter: vec4f,
    working: vec4f,
    data: vec4f,
    spectacles: array<vec4f, 3>,
}
