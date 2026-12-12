// At a flat air/ice boundary, solve for the surface crossing of a ray from
// a submerged point by Newton iteration on Snell's law. Every vertex sees
// the actual pupil position. Smaller-scale surface roughness is applied later.
fn crossing(p: vec3f, s: Shot) -> vec3f {
    let d = p.xz - s.eye.xz;
    let len = max(0.00001, length(d));
    let a = s.eye.y;
    let h = max(0.001, -p.y);
    var q = len*a/(a + 0.756*h);
    for (var k: i32 = 0; k < 5; k++) {
        let u = inverseSqrt(a*a + q*q);
        let v = inverseSqrt(h*h + sq(len - q));
        let f = 0.762*q*u - (len - q)*v;
        q = clamp(q - f/max(0.000001, 0.762*sq(a*u)*u + sq(h*v)*v), 0.0, len);
    }
    let at = s.eye.xz + d*(q/len);
    return vec3f(at.x, 0.0, at.y);
}

fn flex(initialP: vec3f, t: f32) -> vec3f {
    var p = initialP;
    let moveVal = smoothstep(16.0, 24.5, t);
    let a = abs(p.z);
    let arm = smoothstep(4.0, 95.0, a);
    let u = (t - 17.0)*1.21 - 0.033*p.x - 0.043*a;
    let drift = smoothstep(33.0, 191.0, p.x);
    p.y += arm*(8.4*sin(u) + 2.16*sin(1.72*u)) + 0.72*sin(u*1.3 + 2.0);
    p.z += sign(p.z)*arm*(3.04*cos(u) - 2.0) + drift*11.4*sin(u*1.41);
    p.y += drift*8.0*sin(u*0.93) + 0.061*p.x;
    p.x += 6.7*(0.53 - moveVal) + arm*4.51*sin(u*0.74) + drift*3.0*sin(u);
    {
        let pair = rot(p.xz, -0.074 + 0.095*moveVal);
        p.x = pair.x;
        p.z = pair.y;
    };
    return p;
}

@vertex
fn submerge(@builtin(vertex_index) i: u32) -> Out {
    let a = vertices[i];
    let b = poses[i32(a.a.z)];
    var p = apply(b, a.p.xyz) + b.o;
    let N = apply(b, a.n.xyz);
    let t = shot.time.x;
    if (a.a.z == 22.0) {
        let w = smoothstep(-0.027, 0.22, -a.p.y);
        var c = p - b.o;
        {
            let pair = c.xz * (vec2f(1.0 + 0.061*sin(6.4*t + 31.0*c.y)));
            c.x = pair.x;
            c.z = pair.y;
        };
        c.y *= 1.0 + 0.09*cos(6.4*t);
        c.x += 0.036*w*sin(21.0*c.y + t*2.0);
        p = b.o + c;
    } else if (a.p.w < f32(PALM)) {
        let f = smoothstep(1.0, 12.0, length(p));
        p = mix(p, flex(p, t), f);
    } else {
        p = reach(p, shot);
    }
    let tilePt = crossing(p, shot);
    return Out(projectPos(tilePt - shot.eye.xyz, shot), p, N, a.p.xyz, a.a.xy, vec3f(a.p.w, a.n.w, select(a.a.w, 29.0, a.a.z == 22.0)));
}

const deepSea: vec3f = vec3f(0.0064, 0.067, 0.47);
const arcBlue: vec3f = vec3f(0.009, 0.364, 1.283);
const pool: vec3f = vec3f(0.021, 0.796, 1.346);
const polar: vec3f = vec3f(0.358, 1.217, 1.45);
fn bar(a: f32, sigma: f32) -> f32 {
    return g((fract(a) - 0.5)*sigma);
}

fn tipLight(uv: vec2f, t: f32) -> f32 {
    return 0.24 + 0.91*sq(sin(uv.y*5.167 - 1.94*t));
}

@fragment
fn plankton(f: Out) -> @location(0) vec4f {
    let t = shot.time.x;
    let p = f.pos;
    let local = f.local;
    let N = normalize(f.nrm);
    let V = normalize(shot.eye.xyz - p);
    let nv = abs(dot(N, V));
    let edge = pow(1.0 - saturate(nv), 2.18);
    let tone = f.prop.y;
    let uv = f.uv;
    let m = i32(f.prop.x);
    var color: vec3f = vec3f(0.0);
    if (f.prop.z == 29.0) {
        let rad = length(local);
        let q = sin(3.74*t - 61.0*rad);
        let flicker = 0.62 + 0.41*q*q;
        if (m == IRIS) {
            let meridian = bar(8.0*uv.x + 0.054*sin(uv.y*9.0 + t*1.38), 14.0);
            let spiral = bar(uv.x*32.0 + 1.2*uv.y + 0.28*sin(uv.y*6.0 - t*2.0), 20.0);
            color = deepSea*(0.124 + 0.41*meridian) + arcBlue*(0.41*edge + 0.082*spiral)*flicker;
        } else if (m == INNER) {
            let tissue = vfBm(tex0, local*41.0 + t*0.41, 4);
            color = arcBlue*(0.204 + tissue.y*0.21) + pool*pow(saturate(0.66 + tissue.z), 4.0)*0.72;
        } else if (m == EMBER) {
            color = mix(pool, polar, flicker)*(0.16 + 0.92*sq(q))*2.12;
        } else {
            color = pool*(0.097 + 0.56*sq(0.5 + 0.5*q));
        }
        color *= tone*smoothstep(12.92, 14.96, t)*(0.61 + 0.28*shot.lure.w);
    } else if (m >= PALM) {
        return handSurface(f, shot, tex0);
    } else {
        let a = abs(local.z);
        let pulse = t*1.58 - 0.062*local.x - 0.048*a;
        let wave = 0.103 + 0.897*pow(0.5 + 0.5*sin(pulse), 3.0);
        let cell = vfBm(tex0, local*0.146, 4);
        let scale = local.xz;
        let vein = fBm(tex0, scale*0.085 + 0.29*cell.xy, 5, 0.57);
        let caustic = g(vein.z*31.0) + 0.4*g(vein.x*21.0);
        let dots = pow(saturate(0.46 + cell.x*1.4), 5.0);
        if (m == FIN) {
            let x = uv.x;
            let y = uv.y;
            let v = y + 0.052*sin(x*2.7 + y*2.51) + 0.011*vein.x;
            let pleat = bar(v*39.4 + 0.21*sin(x*7.4 + y*21.0), 12.0);
            let soft = 0.5 + 0.5*sin(v*246.0 + 0.83*sin(x*11.0));
            let down = sin(x*17.2 + v*4.0 - t*1.7);
            let breath = 0.56 + 0.51*sq(0.5 + 0.5*down);
            let stain = saturate(0.183 + 0.2*cell.x + 0.098*soft + 0.41*edge);
            let line = bar(3.4*x + 0.084*sin(v*33.0 + 1.41*x) + vein.y*0.063, 19.0);
            let rim = g((1.0 - x)*113.0) + 0.6*g(x*70.0) + 0.7*g((y - 0.998)*41.0);
            color = deepSea*(stain + 0.071*caustic + 0.16*soft)*breath;
            color += arcBlue*(0.034*wave + 0.071*caustic*wave + 0.134*dots + 0.07*edge + 0.12*line*wave);
            color += vec3f(0.008, 0.46, 0.39)*wave*pow(saturate(0.35 + cell.x + 0.214*soft), 2.7);
            color += pool*(0.09*pleat*breath + 0.14*rim)*(0.47 + 0.53*wave);
            color *= 0.81 + 0.42*vein.y;
        } else if (m == MANTLE) {
            let phase = uv.x*15.8 + 0.57*uv.y + 0.84*vein.y + 0.49*cell.y;
            let bands = bar(phase, 9.4);
            let nerve = bar(2.91*phase + 0.215*cell.z, 9.78);
            color = deepSea*(0.22 + 0.17*cell.x + 0.18*dots) + arcBlue*(0.18*edge + 0.065*caustic);
            color += pool*(0.071*bands + 0.03*nerve)*(0.1 + 0.89*wave);
        } else if (m == INNER) {
            let r = length(local.xz - vec2f(-45.0, 0.0));
            color = arcBlue*(0.08 + dots*0.19 + 0.13*caustic)*wave + deepSea*0.19;
            color += pool*(0.17 + 0.43*vein.x)*g(r*0.032)*(0.18 + wave);
        } else if (m == KITE || m == GILL) {
            let edgeBand = bar(uv.x*9.0 + uv.y*1.87, 13.0);
            color = (deepSea*(0.24 + 0.27*edge) + arcBlue*(0.163*edge + 0.064*edgeBand + 0.068*caustic))*(0.52 + 0.61*wave);
        } else {
            let signal = 0.5 + 0.5*sin(pulse*2.0 + 0.34*vein.x);
            let pulseTrain = pow(signal, 6.1);
            let hue = mix(arcBlue, polar, 0.11 + 0.61*pulseTrain);
            let flow = 0.158 + 0.51*wave + 1.33*pulseTrain;
            if (m == EMBER) {
                color = mix(pool, polar, wave)*(0.246 + 2.03*pulseTrain + 0.91*wave);
            }
            if (m == CHORD) {
                color = hue*(0.26 + 0.268*flow);
            }
            if (m == CAPILLARY) {
                color = hue*(0.17 + 0.28*flow);
            }
            if (m == FILAMENT) {
                color = hue*(0.152 + 0.43*flow);
            }
            if (m == FIBER) {
                color = pool*(0.14 + 0.57*wave);
            }
        }
        let signal = smoothstep(17.16, 20.8, t - 0.013*length(local.xz) - 0.19*cell.x);
        color *= tone*signal*exp(0.016*p.y)*0.891;
        if (shot.take.x == f32(ANSWER)) {
            color *= 0.097*fall(23.84, 26.84, t) + 0.0034;
        }
    }
    return vec4f(max(vec3f(0.0), color), 0.0);
}

// A thin layer of suspended ice grains inside the refractive volume.
fn mote(p: vec2f, size: f32, density: f32, n: texture_2d<f32>) -> f32 {
    let h = tex(n, floor(p));
    let x = fract(p) - 0.3 - 0.4*h.xy;
    let d = length(x);
    let rad = size*(0.27 + 0.86*sq(h.z));
    return g(d/max(0.001, rad))*smoothstep(1.0 - density, 1.0, h.w);
}

fn below(p: vec2f, rd: vec3f, transmit: vec3f, uv: vec2f, s: Shot, n: texture_2d<f32>, ocean: texture_2d<f32>, blur: f32, facets: f32) -> vec3f {
    let take = i32(s.take.x);
    let t = s.time.x;
    let start = vec3f(p.x, 0.0, p.y);
    let q = s.lure.xyz - start;
    let depth = dot(q, transmit);
    let offset = length(q - depth*transmit);
    var c: vec3f = vec3f(0.0);
    let resolutionLog = log2(s.info.x/1120.0);
    let lod = max(0.0, 0.16 + resolutionLog*0.74 + blur*2.47);
    var gel = textureSampleLevel(ocean, mipClamp, uv, lod).rgb;
    let spread = textureSampleLevel(ocean, mipClamp, uv, lod + 2.62).rgb;
    let mist = textureSampleLevel(ocean, mipClamp, uv, lod + 4.94).rgb;
    let halo = textureSampleLevel(ocean, mipClamp, uv, lod + 6.25).rgb;
    let iceGain = 0.816 + min(1.1, facets)*0.58;
    if (take == BENEATH) {
        let strength = smoothstep(12.86, 15.25, t);
        let transmission = exp(-0.32*abs(s.lure.y));
        let halo = exp(-offset*4.6);
        var field = arcBlue*(0.084*halo + 0.16*g(offset*6.0));
        field += pool*0.253*g(offset*18.0);
        // Integrate small-angle scattering on the refracted path in a narrow
        // cone. The denser strands move past each other as the source rises.
        var shafts: vec3f = vec3f(0.0);
        let dither = fract(hash21(uv*s.info.xy) + 0.618*s.time.z);
        let delta = max(depth, 0.01)*transmit;
        let lift = smoothstep(12.0, 16.6, t);
        for (var j: i32 = 0; j < 16; j++) {
            let along = (f32(j) + dither)/16.0;
            let to = start + delta*along - s.lure.xyz;
            let r = length(to);
            let caustic = to.xz/(0.063 + abs(to.y));
            let x = vol(n, vec3f(caustic*2.9 + vec2f(0.048*t, 0.17*t), t*0.24));
            let gate = saturate(0.35 + 0.82*x.x + 0.168*x.z);
            shafts += (0.019/sq(0.076 + r))*gate*exp(-1.82*r)*arcBlue;
        }
        c += (field + shafts*0.091)*strength*transmission*(0.94 + 0.26*cos(4.81*t));
        let outFocus = 1.0 - smoothstep(13.42, 16.22, t);
        gel = mix(gel, textureSampleLevel(ocean, mipClamp, uv, lod + 2.98*outFocus).xyz, 0.93);
        c += (gel*0.61 + spread*0.38 + mist*0.32)*iceGain*transmission;
        for (var i: i32 = 0; i < 9; i++) {
            let fi = f32(i);
            let h = 0.009 + 0.016*fi*fi;
            let drift = select(vec2f(0.0057*sin(t + fi), t*0.0041), vec2f(0.0), i < 3);
            let x = p + transmit.xz*(h/max(0.12, -transmit.y)) + drift;
            let speck = mote(x*(select(37.0, 119.0, i < 3)) + fi*17.1, 0.11, 0.117, n);
            c += speck*mix(vec3f(0.112, 0.158, 0.187), pool*0.91, halo*lift)*(0.13 + 0.44*halo*lift);
        }
    } else if (take == ASCENT) {
        let near = smoothstep(17.6, 20.0, t);
        let before = 1.0 - near;
        let reveal = smoothstep(18.4, 22.48, t);
        let veils = (gel*0.89 + spread*0.28 + mist*0.24 + halo*0.19)*iceGain;
        c += veils*mix(0.136, 0.698, reveal);
        let d = length(p - s.contact.xz);
        c *= 1.0 - 0.82*smoothstep(18.2, 20.0, t)*g(d/(0.73 + 0.0094*s.eye.y));
        c += before*(arcBlue*0.26*g(offset*1.24) + pool*0.48*g(offset*4.62));
    } else if (take == ANSWER) {
        c += handLight(p, uv, s, n, gel, spread, mist, halo, facets);
    }
    return c;
}
