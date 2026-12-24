#include "film.hpp"
#include "vec.hpp"

// Copy to films/<new-id>/film.cpp. The camera flies past a backlit planet in 8 seconds.
namespace windfilm {
FilmInfo describe() {
    return {"Transit", 3840, 2160, 4, true, 192, 24, 192, nullptr, {96}, false, 2};
}

void render(Renderer& r) {
    r.gpu.load({}, {}, R"WGSL(
struct Shot {
    eye: vec4f, right: vec4f, up: vec4f, ahead: vec4f,
    time: f32, sampleIndex: f32, jitter: vec2f, size: vec2f, light: f32
}
@group(0) @binding(0) var<uniform> shot: Shot;

fn hash(v: vec2f) -> f32 {
    var p = fract(v.xyx * vec3f(.1031,.1030,.0973));
    p += dot(p, p.yzx + 33.33);
    return fract((p.x + p.y)*p.z);
}

fn noise(p: vec2f) -> f32 {
    let cell = floor(p);
    let t = smoothstep(vec2f(0),vec2f(1),fract(p));
    return mix(mix(hash(cell),hash(cell+vec2f(1,0)),t.x),
               mix(hash(cell+vec2f(0,1)),hash(cell+1.),t.x),t.y);
}

fn ray(pixel: vec2f) -> vec3f {
    let plane = (pixel + shot.jitter - .5*shot.size) * (2.*shot.eye.w/shot.size.x);
    return normalize(shot.ahead.xyz + plane.x*shot.right.xyz - plane.y*shot.up.xyz);
}

const sun = normalize(vec3f(.315,.081,-.946));
const gold = vec3f(1.,.53,.22);
const polar = normalize(vec3f(-.322,.929,.181));

fn ringDensity(radius: f32) -> f32 {
    let lane = noise(vec2f(radius*115.,0.))+.5*noise(vec2f(radius*410.,1.));
    let gap = smoothstep(.018,.03,abs(radius-1.83));
    let edges = smoothstep(1.19,1.35,radius)*(1.-smoothstep(2.06,2.18,radius));
    return edges*gap*(.18+.52*lane);
}

struct Surface {
    @location(0) color: vec4f,
    @builtin(frag_depth) inverseDistance: f32
}

@fragment fn world(@builtin(position) f: vec4f) -> Surface {
    let o = shot.eye.xyz;
    let d = ray(f.xy);
    let b = dot(o,d);
    let disc = b*b-dot(o,o)+1.;
    if disc > 0. {
        let t = -b-sqrt(disc);
        let n = normalize(o+t*d);
        let latitude = dot(n,polar);
        let swirl = noise(n.xz*9.+shot.time*.4)+.3*noise(n.xz*25.);
        let h = latitude+.021*swirl;
        let bands = noise(vec2f(5.*n.x,35.*h))+.25*noise(vec2f(9.*n.z,290.*h));
        let crossing = -latitude/dot(sun,polar);
        let shadow = select(0.,ringDensity(length(n+sun*crossing)),crossing>0.);
        let day = max(0.,dot(n,sun))*(1.-shadow);
        let rim = pow(1.-saturate(-dot(n,d)),3.);
        let albedo = mix(vec3f(.22,.098,.064),vec3f(.95,.73,.48),bands);
        let diffuse = albedo*(vec3f(.005,.009,.024)+1.7*gold*sqrt(day));
        let atmosphere = rim*(vec3f(.02,.11,.34)+gold*3.*day);
        return Surface(vec4f(diffuse+atmosphere,1),1./t);
    }
    let uv = d.xy/max(.01,-d.z);
    let cell = uv*138.;
    let seed = hash(floor(cell));
    let offset = fract(cell)-.25-.5*vec2f(hash(floor(cell)+2.),hash(floor(cell)-5.));
    let star = 2.*pow(seed,36.)*exp(-96.*dot(offset,offset));
    let dust = noise(uv*4.)*.52+noise(uv*19.)*.26+noise(uv*64.)*.14+noise(uv*192.)*.08;
    let sky = vec3f(.001,.002,.006)+vec3f(.025,.067,.16)*pow(dust,4.)+star;
    let angle = length(d-sun);
    let light = 24.*(1.-smoothstep(.012,.014,angle))+.0017/(.0006+angle*angle);
    return Surface(vec4f(sky+gold*light,1),0.);
}

@fragment fn composite(@builtin(position) f: vec4f) -> @location(0) vec4f {
    let xy = vec2u(f.xy);
    var c = textureLoad(tex0,xy,0).rgb;
    // Intersect the equatorial plane. The depth from world hides the far side.
    let o = shot.eye.xyz;
    let d = ray(f.xy);
    let t = -dot(o,polar)/min(-.00001,dot(d,polar));
    let p = o+t*d;
    let radius = length(p);
    if t*textureLoad(depth1,xy,0)<1. && radius>1.19 && radius<2.18 {
        let shadow = p+sun*max(0.,-dot(p,sun));
        let lit = smoothstep(.97,1.04,length(shadow));
        let ice = mix(vec3f(.015,.04,.095),vec3f(.93,.57,.31),lit);
        c = mix(c,ice,ringDensity(radius));
    }
    if shot.sampleIndex>0. {
        c = mix(textureLoad(tex2,xy,0).rgb,c,1./(shot.sampleIndex+1.));
    }
    return vec4f(c,1);
}

fn toneMap(f: vec4f) -> vec4f {
    let uv = f.xy/shot.size;
    let color = textureSample(tex0,linearClamp,uv).rgb;
    let glow = .055*sampleGlow(2,uv).rgb+.12*sampleGlow(5,uv).rgb;
    return vec4f(film((color+glow)*select(1.-.95*dot(uv-.5,uv-.5),1.,windfilmPanorama)*shot.light),1);
}
)WGSL");
    struct Shot {
        Vec4 eye, right, up, ahead;
        float time, index, jitterX, jitterY, width, height, light, padding;
    };
    r.frames([&](int frame) {
        for (int i = 0; i < r.job.samples; ++i) {
            auto s = r.sample(i, r.job.samples);
            float t = (frame + r.frameOffset + .5f + .5f*s.dt) / r.info.frames;
            auto origin = Vec3{-1.24f,.42f,4.55f} + Vec3{2.56f,.32f,-1.2f}*t;
            auto target = Vec3{.40f,0,0} - origin;
            auto forward = normalized(target);
            auto right = normalized(crossProduct(forward, Vec3{0,1,0}));
            auto pack = [](Vec3 vector, float value) { return Vec4{vector.x,vector.y,vector.z,value}; };
            float aspect = float(r.height)/r.width;
            auto shot = r.gpu.camera(Shot{
                pack(origin,.5f/(1.33f*aspect)), pack(right,aspect),
                pack(crossProduct(right,forward),0), pack(forward,length(target)),
                t, float(i), s.x, s.y, float(r.width), float(r.height), 1, 0});
            r.gpu.pass(r.color, r.depth).screen("world", {shot}, Depth::Write);
            r.accumulate(shot, {});
        }
    });
}
} // namespace windfilm
