// WindWorld / 潮尺. Distances are metres. The camera and the moving origin
// use the active pier's frame to retain mm precision on the staff.
struct Frame {
    eye: vec4f,       // xyz, vertical half-angle tangent
    right: vec4f,     // xyz, aspect
    up: vec4f,        // xyz, reverse-Z near plane
    aim: vec4f,       // xyz, seconds of decorative motion
    origin: vec4f,    // XZ, cos(yaw), sin(yaw)
    sun: vec4f,       // direction, height of local water
    state: vec4f,     // reading present, relief, aerial blend, mirror
    object: vec4f,    // group, local shadow enabled, sun extent, reflection enabled
}
struct Point { pos: vec4f, normal: vec4f }
@group(0) @binding(0) var<uniform> u: Frame;
@group(0) @binding(1) var<storage, read> points: array<Point>;
@group(0) @binding(2) var grain: texture_2d<f32>;
@group(0) @binding(3) var wallSign: texture_2d<f32>;
@group(0) @binding(4) var linearEdge: sampler;
@group(0) @binding(5) var repeatXY: sampler;
@group(0) @binding(6) var compareDepth: sampler_comparison;
@group(0) @binding(8) var shadows: texture_depth_2d;
@group(0) @binding(9) var mirrorImage: texture_2d<f32>;

fn sat(x: f32) -> f32 {return clamp(x,0.,1.);}
fn square(x: f32) -> f32 {return x*x;}
fn noise(p:vec2f) -> vec4f {return textureSampleLevel(grain, repeatXY, p/256., 0.);}
fn swirl(p:vec2f) -> vec2f {return vec2f(.8*p.x-.6*p.y,.6*p.x+.8*p.y);}
fn octaves(p:vec2f) -> f32 {
    let q=swirl(p)*2.13;
    return dot(vec4f(noise(p).x,noise(q).y,noise(swirl(q)*2.08).z,noise(q*4.11).w),vec4f(.51,.26,.15,.08));
}
fn globalXZ(p:vec2f) -> vec2f {
    return u.origin.xy+p*u.origin.z+vec2f(p.y,-p.x)*u.origin.w;
}
fn localXZ(p:vec2f) -> vec2f {
    return p*u.origin.z+vec2f(-p.y,p.x)*u.origin.w;
}
fn ray(uv:vec2f) -> vec3f {
    let xy=(uv-.5)*vec2f(2.*u.right.w,-2.)*u.eye.w;
    return u.aim.xyz+xy.x*u.right.xyz+xy.y*u.up.xyz;
}
fn project(pos:vec3f) -> vec4f {
    let d=pos-u.eye.xyz;
    let xy=vec2f(dot(u.right.xyz,d)/u.right.w, dot(u.up.xyz,d))/u.eye.w;
    return vec4f(xy,u.up.w,dot(u.aim.xyz,d));
}
fn lightSpace(p:vec3f) -> vec3f {
    let sun=u.sun.xyz;
    let x=normalize(cross(vec3f(0,1,0),sun));
    let z=p-vec3f(0,4,-4);
    return vec3f(dot(z,x),dot(z,cross(sun,x)),0.)/u.object.z+
        vec3f(0,0,.5-dot(z,sun)/300.);
}
fn occlusion(p:vec3f,n:vec3f) -> f32 {
    if(u.object.y<.5){return 1.;}
    let ls=lightSpace(p+n*(.0016+.008*(1.-abs(dot(n,u.sun.xyz)))));
    let uv=ls.xy*vec2f(.5,-.5)+.5;
    let edge=max(abs(ls.x),abs(ls.y));
    if(edge>=1. || ls.z>=1. || ls.z<=0.){return 1.;}
    let z=ls.z-.000057-.000291*(1.-sat(dot(n,u.sun.xyz)));
    let d=vec2f(.64,.22)/2048.;
    let b=vec2f(-d.y,d.x);
    let shadow=.25*(textureSampleCompareLevel(shadows,compareDepth,uv+d,z)
                   +textureSampleCompareLevel(shadows,compareDepth,uv-d,z)
                   +textureSampleCompareLevel(shadows,compareDepth,uv+b,z)
                   +textureSampleCompareLevel(shadows,compareDepth,uv-b,z));
    return mix(shadow,1.,smoothstep(.81,1.,edge));
}

struct Quad {
    @builtin(position) position: vec4f,
    @location(0) uv: vec2f,
}
@vertex fn quadVS(@builtin(vertex_index) i:u32) -> Quad {
    let uv=vec2f(f32((i<<1u)&2u),f32(i&2u));
    return Quad(vec4f(uv*vec2f(2,-2)+vec2f(-1,1),0.,1.),uv);
}

// Distance falloff in clear daylight. This is a landscape illustration,
// independent of the dates, weather, currents and the observation clock.
fn hazeColor(dir:vec3f) -> vec3f {
    let angle=sat(dot(dir,u.sun.xyz));
    return vec3f(.786,.865,.91)+vec3f(.282,.197,.117)*pow(angle,5.);
}
// Both sea and terrain share the same optical depth. At surveying height
// use distance across the field, not height above it (including portrait).
fn haze(color:vec3f,dir:vec3f,range:f32) -> vec3f {
    let high=u.state.z;
    let field=globalXZ(u.eye.xz+dir.xz*range);
    let center=globalXZ(u.eye.xz)+vec2f(4900.,-3550.);
    let depth=range-length(vec3f(center,u.eye.y));
    let farEdge=max(smoothstep(37900.,61500.,abs(field.x)),smoothstep(34100.,61500.,-field.y));
    let heightLoss=1.-sat((u.eye.y+dir.y*range)/4150.);
    let soft=.042+.475*smoothstep(-11600.,33700.,depth)+.027*heightLoss;
    let near=1.-exp2(-max(0.,range-29.)/3530.);
    let distance=mix(near,mix(soft,1.,farEdge),high);
    let layers=mix(vec3f(.252,.481,.659),hazeColor(dir),smoothstep(.24,1.,distance));
    return mix(color,layers,sat(distance));
}
fn skyLift() -> f32 {
    let mobile=.247*(1.-smoothstep(.48,1.51,u.right.w));
    return (.151+mobile*smoothstep(34000.,57000.,u.eye.y))*u.state.z*smoothstep(6700.,16100.,u.eye.y);
}
fn sky(d:vec3f) -> vec3f {
    let lift=skyLift();
    let y=max(0.,d.y+lift);
    let cosSun=sat(dot(u.sun.xyz,d));
    let blue=mix(hazeColor(d),vec3f(.22,.511,.792),1.-exp2(-y*mix(4.1,6.7,u.state.z)));
    let uv=swirl(d.xz)/(y+.164)*3.73+vec2f(.011,.0017)*u.aim.w;
    let large=octaves(uv*.65);
    let curl=uv+noise(uv*1.13).xy*.27;
    let body=octaves(curl*2.);
    let wisps=octaves(curl*6.4);
    let fluff=.54*large+.32*body+.14*wisps;
    let cover=smoothstep(.52,.636,fluff)*smoothstep(.003,.081,y);
    let warmth=vec3f(1.15,1.115,1.066);
    let cloud=mix(vec3f(.722,.793,.861),warmth,sat((body-large)*1.85+.57+.23*cosSun));
    let halo=vec3f(1.,.867,.692)*(.31*pow(cosSun,16.)+2.3*pow(cosSun,612.));
    return mix(blue,cloud,cover*.91)+halo;
}
