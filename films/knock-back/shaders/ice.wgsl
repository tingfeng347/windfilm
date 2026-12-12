// The plate is a dielectric interface. Sunlight is reflected by the surface,
// scattered by faults at several depths and transmitted to the water below.
// Split plates form at different scales. A sloping air gap beneath the
// broken rim gives a second glint that shifts with viewing angle.
fn pressureCrack(p: vec2f, axis: vec2f, w: f32, foot: f32, way: vec2f, n: texture_2d<f32>, key: f32) -> vec3f {
    let y = dot(p, axis);
    let x = dot(p, vec2f(axis.y, -axis.x));
    var a: f32 = 0.0;
    var b: f32 = 0.0;
    var f: f32 = 0.161;
    for (var i: i32 = 0; i < 7; i++) {
        let xy = vec2f(y*f, key + f32(i)*26.3);
        let h = tex(n, xy).xyz - 0.5;
        a += h.x*(0.638/f);
        b += h.y/(1.0 + f32(i));
        f *= 2.18;
    }
    let width = w*clamp(0.91 + 1.44*b, 0.081, 2.23);
    let d = x - a;
    let t = abs(d) - width;
    let s = width + foot*0.55 + 0.001;
    let core = fall(-0.014*s - foot*0.58, 0.19*s + foot*0.56, t);
    let lip = g(t/(0.154*s + 0.006 + foot*0.68))*(0.45 + 0.79*step(d, 0.0));
    let layer = dot(way, vec2f(axis.y, -axis.x));
    let glass = g((d + layer*(width*0.61 + 0.026) + width*0.913)/(0.316*s + 0.029));
    let edge = g(t/(s*1.72 + 0.021));
    var fracture: f32 = 0.0;
    for (var i: i32 = 0; i < 3; i++) {
        let ft = f32(i);
        let depth = width*(1.87 + 2.16*ft);
        let path = d + layer*depth;
        let shatter = abs(path + (ft - 0.83)*width*3.71 + a*0.53);
        fracture += g(shatter/(width*0.11 + 0.018 + foot))*(0.63 - 0.163*ft);
    }
    return vec3f(core, lip + 0.51*fracture, 0.51*glass + 0.16*edge)*min(1.0, width/max(0.01, 0.31*foot));
}

struct Pixel {
    @location(0) color: vec4f,
    @builtin(frag_depth) z: f32,
}

fn snowPrint(x: vec2f, walked: f32) -> vec2f {
    var d: f32 = 100.0;
    var mask: f32 = 0.0;
    for (var i: i32 = 0; i < 2; i++) {
        let sign = select(-1.0, 1.0, i == 0);
        let gap: f32 = 1.31;
        let off = select(-0.848, -0.193, i == 0);
        let dx = round((x.x - off)/gap)*gap + off;
        let rel = rot(x - vec2f(dx, 0.146*sign), 0.11*sign);
        let fade = fall(walked - 0.59, walked - 0.094, dx)*smoothstep(-21.0, -11.0, dx);
        let a = length(vec2f(max(0.0, abs(rel.x) - 0.097), max(0.0, abs(rel.y) - 0.033))) - 0.049;
        d = min(d, a + 1.0 - fade);
        let rib = smoothstep(-0.2, 0.64, cos((rel.x - abs(rel.y)*0.39)*185.0));
        mask += fade*fall(-0.008, 0.004, a)*(0.22 + 0.67*rib);
    }
    return vec2f(saturate(mask), g(d*114.0));
}

fn sparkles(p: vec2f, width: f32, n: texture_2d<f32>) -> f32 {
    let h = tex(n, floor(p));
    let d = fract(p) - 0.23 - h.yz*0.54;
    let r = 0.04 + 0.12*h.x*h.x;
    let c = sq(r) + sq(width);
    return exp(-dot(d, d)/c)*(sq(r)/c)*smoothstep(0.68, 1.0, h.w);
}

fn faultLayer(p: vec2f, resolution: f32, footprint: f32, atlas: texture_2d<f32>) -> vec4f {
    let lod = max(0.0, log2(4096.0*footprint/resolution) - 0.48);
    return textureSampleLevel(atlas, mipRepeat, p/resolution, lod);
}

// Lenticular inclusions are fixed at several depths, not on the lens.
fn bubbles(p: vec2f, lod: f32, n: texture_2d<f32>) -> vec2f {
    let r = tex(n, floor(p));
    let off = fract(p) - (0.275 + 0.45*r.xy);
    var xy = rot(off, r.z*1.28 - 0.4);
    xy.y *= 1.12 + 0.46*r.x;
    let size = 0.046 + 0.139*r.z*r.z;
    let a = length(xy)/size;
    let falloff = smoothstep(0.831, 0.956, r.w)*fall(0.07, 0.26, lod);
    var glint = 0.049*g((a - 0.811)*4.1) + 0.69*g(length((xy/size) - vec2f(-0.51, 0.415))*5.4);
    glint += 0.233*g(length((xy/size) - vec2f(0.6, -0.38))*3.8);
    return vec2f(glint, fall(0.71, 0.92, a))*falloff;
}

fn frostColor(f: f32) -> vec3f {
    return mix(vec3f(0.013, 0.055, 0.11), vec3f(0.406, 0.678, 0.873), saturate(f));
}

@fragment
fn world(@builtin(position) pos: vec4f) -> Pixel {
    let rd = getRay(pos.xy, shot);
    if (rd.y >= -0.00041) {
        return Pixel(vec4f(sky(rd, shot, tex1, tex0), 1.0), 0.0);
    }
    let t = shot.time.x;
    let ft = shot.time.y;
    let take = i32(shot.take.x);
    let D = -shot.eye.y/rd.y;
    let at = shot.eye.xyz + rd*D;
    let p = at.xz;
    let px = pos.xy/shot.info.xy;
    let q = p - shot.contact.xz;
    let reach = length(q);
    let iceClear = fall(0.29, 1.04, length((q - vec2f(0.108, -0.05))*vec2f(0.95, 1.67)));
    let scale = 2.0*D*shot.eye.w/shot.info.x;
    let foot = scale*min(7.0, inverseSqrt(-rd.y));
    let bend = fBm(tex0, p*0.064, 5, 0.57);
    let field = fBm(tex0, p*0.718 + bend.xy*1.11, 6, 0.57);
    let drift = fBm(tex0, p*6.73 + field.xz*0.72, 5, 0.57);
    let dust = fBm(tex0, p*45.7 + drift.xy*1.03, 4, 0.57);
    let speck = tex(tex0, p*971.0).xyz - 0.5;
    let hair = fall(0.00034, 0.0031, foot);
    let small = fall(0.002, 0.049, foot);
    let mid = fall(0.035, 0.28, foot);
    let warped = p + 0.11*bend.xy + 0.021*field.xy + 0.0023*drift.xy;
    let major = faultLayer(rot(warped, 0.18) + vec2f(15.32, -0.86), 47.34, foot, tex4);
    let seam = faultLayer(rot(p + field.xy*0.011 + drift.xy*0.0023, 0.83) + vec2f(-0.921, 1.28), 8.56, foot, tex4);
    let stria = faultLayer(rot(p, -0.17) + vec2f(1.3, 0.16), 1.86, foot, tex4);
    let deep = faultLayer(rot(p + bend.xy*0.73, -0.31) + vec2f(-32.0, 81.0), 309.0, foot, tex4);
    let cuts = major*0.85 + seam*0.86 + stria*(0.67*small) + deep*0.67;
    var normal2 = bend.zy*0.037 + field.zx*0.075 + mid*drift.xy*0.092 + small*dust.yz*0.098 + hair*speck.xy*0.091;
    normal2 *= 0.51 + 0.91*saturate(0.66 + field.y + drift.x*0.45) - 0.36*iceClear;
    normal2 += cuts.b*drift.zy*0.46;
    let N = normalize(vec3f(normal2.x, 1.0, normal2.y));
    let transmit = refract(rd, N, 0.762);
    let way = transmit.xz/max(0.14, -transmit.y);
    var rift: vec3f = vec3f(0.0);
    if (take == HORIZON || take >= ASCENT) {
        let x = warped + 0.041*drift.xy + 0.012*dust.xy;
        rift = pressureCrack(x - vec2f(-2.1, 1.13), normalize(vec2f(-0.529, 1.0)), 0.128, foot, way, tex0, 29.0) + pressureCrack(x - vec2f(-11.1, 20.7), normalize(vec2f(0.78, 1.0)), 0.05, foot, way, tex0, 93.0) + pressureCrack(x - vec2f(-4.7, 21.76), normalize(vec2f(1.0, -0.044)), 0.065, foot, way, tex0, 113.2);
        rift *= smoothstep(3.14, 9.7, p.y);
        if (take >= ASCENT) {
            rift *= fall(18.0, 47.0, reach);
            rift += 0.316*smoothstep(35.0, 74.0, reach)*(pressureCrack(p + 1.8*bend.xy + vec2f(37.0, -47.0), normalize(vec2f(-0.76, 1.0)), 0.19, foot, way, tex0, 23.71) + pressureCrack(p + 1.6*bend.xy - vec2f(29.0, 21.0), normalize(vec2f(1.0, -0.451)), 0.15, foot, way, tex0, 291.0));
        }
    }
    let reflection = reflect(rd, N);
    let mu = saturate(-dot(N, rd));
    let fresnel = 0.018 + 0.982*pow(1.0 - mu, 5.0);
    let light = visAt(at, N, shot, depth2, depth3);
    let diffuse = mix(0.132, 0.85*max(0.018, dot(N, shot.light.xyz)) + 0.23, light);
    let density = smoothstep(-0.24, 0.39, bend.z*0.92 + field.x + 0.58*drift.y*mid + dust.y*0.23*small + speck.x*0.091*hair);
    let streak = smoothstep(0.014, 0.42, field.x + field.z*0.35 + drift.y*0.24 + 0.23*noise(tex0, p*vec2f(0.85, 12.0)).x);
    var snow = saturate(0.14 + 0.46*density + 0.46*streak + 0.15*field.y + 0.04*drift.y);
    if (take >= BENEATH) {
        snow *= 0.8;
    }
    snow *= (1.0 - 0.93*iceClear);
    var base = frostColor(snow)*diffuse;
    base *= 0.41 + 1.03*density + 0.39*(1.0 - saturate(cuts.y)) + 0.22*field.y;
    base += vec3f(0.006, 0.018, 0.045)*(0.72 + 0.56*bend.y + 0.5*field.y);
    var parallax: vec4f = vec4f(0.0);
    if (foot < 0.085) {
        for (var i: i32 = 0; i < 4; i++) {
            var a = f32(i);
            let depth = 0.018 + 0.019*a*a;
            let sub = p + way*depth + drift.xy*0.0019;
            var v = faultLayer(rot(sub, 0.83) + vec2f(-0.921, 1.28), 8.56, foot + 0.0013*a, tex4);
            v += faultLayer(rot(sub, -0.17) + vec2f(1.3, 0.16), 1.86, foot + 0.00046*a, tex4)*0.56;
            parallax += v*(0.49 - 0.092*a);
        }
    }
    let facets = 0.64*cuts.x + 0.29*cuts.z + 0.42*cuts.w;
    let deepBlue = vec3f(0.113, 0.431, 0.723);
    base *= 1.0 - 0.89*saturate(cuts.y + 0.52*cuts.w);
    base += deepBlue*parallax.x*(1.0 - snow)*0.67 + vec3f(0.29, 0.58, 0.87)*(0.16*parallax.z + 0.24*parallax.w);
    base += vec3f(0.64, 0.81, 1.0)*facets*(0.71 + drift.z*0.86 + small*dust.x*0.4)*diffuse;
    let print = snowPrint(p, shot.person.x);
    base = base*(1.0 - 0.57*print.x) + vec3f(0.3, 0.51, 0.72)*(0.28*print.y + 0.104*print.x);
    let rough = 0.205 + 0.42*snow;
    let spec = specular(N, -rd, shot.light.xyz, rough);
    let sparkle = sparkles(p*242.0, scale*122.0, tex0) + sparkles(p*37.2, scale*18.0, tex0)*0.42;
    var refl = planetField(reflection, tex1, clamp(3.0 + snow*5.0 + log2(1.0 + scale*36.0), 2.0, 10.0));
    refl += vec3f(0.023, 0.065, 0.109) + vec3f(0.18, 0.28, 0.36)*g(reflection.y*14.0);
    if (take <= BENEATH) {
        let mirrorUV = px + normal2*vec2f(0.097, 0.182);
        let live = textureSampleLevel(tex5, mipClamp, mirrorUV, 1.03 + 3.62*snow);
        refl = refl*(1.0 - live.w) + live.xyz*(1.21 + iceClear);
    }
    var outer = light*vec3f(0.87, 0.951, 1.0)*(0.048*spec + sparkle*(1.24 + 3.7*density));
    outer += refl*(0.64 + 0.39*(1.0 - snow))*(0.12 + 0.78*fresnel);
    let cavity = saturate(rift.x);
    base *= 1.0 - 0.921*cavity;
    outer *= 1.0 - 0.83*cavity;
    base += vec3f(0.311, 0.591, 0.921)*(0.659*rift.y + 0.292*rift.z)*(0.446 + 0.41*drift.z + 0.413*light);
    base += vec3f(0.003, 0.057, 0.152)*rift.z;
    var water: vec3f = vec3f(0.0);
    let clearfall = fall(0.2, 0.83, length(q - vec2f(0.23, 0.06)));
    if (take == LISTEN) {
        base *= 1.0 - 0.51*clearfall;
    }
    let blue = vec3f(0.043, 0.634, 1.628);
    if (take == LISTEN || take == BENEATH) {
        let radius = length(vec2f(1.0, 1.27)*(q - vec2f(0.207, 0.049) + way*0.14));
        water += blue*(0.61*g(radius*4.6) + 0.164*g(radius*2.65))*(0.89 + 0.23*drift.y + 0.29*cos(4.36*t) + facets*2.1)*shot.person.w;
        var a = ft - f32(HUMAN_CALL);
        if (a > f32(GAP_ONE)) {
            a -= f32(GAP_ONE);
        }
        if (a > f32(GAP_TWO)) {
            a -= f32(GAP_TWO);
        }
        water += vec3f(0.187, 0.791, 1.51)*(0.33*shot.knock.y*g((reach - 0.064*a)*24.0) + 0.49*shot.knock.y*g(reach*9.0));
    }
    if (take >= BENEATH) {
        let shift = normal2*vec2f(0.024, 0.044)*(0.4 + 0.6*iceClear);
        let blur = saturate(0.27*snow + cuts.z*0.22 + cuts.x*0.18 + 0.15*drift.z);
        water += below(p, rd, transmit, px + shift, shot, tex0, tex6, blur, facets);
        if (take == BENEATH) {
            let clear = iceClear*0.93;
            base *= 1.0 - clear*0.974;
            outer *= 1.0 - 0.83*clear;
            base += deepBlue*facets*0.046;
        } else {
            let reveal = select(smoothstep(17.0, 20.9, t), 1.0, (take == ANSWER));
            base *= mix(0.84, 0.101, reveal);
            outer *= mix(0.64, 0.129, reveal);
            base += vec3f(0.06, 0.15, 0.24)*facets*0.123;
        }
    }
    var color = base*(1.0 - fresnel*0.57) + outer + water*(1.0 - fresnel)*(1.0 - 0.61*snow);
    if (take == BENEATH || take == LISTEN) {
        var air: vec2f = vec2f(0.0);
        for (var j: i32 = 0; j < 5; j++) {
            let h = 0.008 + 0.014*f32(j)*f32(j);
            let under = p + way*h;
            let inv = 21.0 + 15.9*f32(j);
            var a = bubbles(under*inv + 54.0*f32(j), foot*inv, tex0);
            let plume = smoothstep(-0.071, 0.274, field.x + drift.z*0.59 + noise(tex0, under*14.7).y*0.54);
            air += a*(0.12 + 0.88*plume)*exp(-8.0*h);
        }
        color = color*(1.0 - saturate(0.56*air.y)) + vec3f(0.42, 0.632, 0.861)*air.x*(0.39 + 0.71*light + 0.34*water.b);
    }
    if (take >= ASCENT) {
        let energy = dot(water, vec3f(0.24, 0.44, 0.32));
        let fraction = saturate(0.75*cuts.x + cuts.y*0.89 + 1.17*rift.x);
        let milky = saturate(0.67*facets + 0.95*rift.y + 0.193*parallax.x);
        let tabular = smoothstep(0.013, 0.381, energy);
        color *= 1.0 - 0.485*tabular*fraction;
        color += vec3f(0.326, 0.69, 0.913)*milky*(0.12 + 0.34*sqrt(energy))*(0.56 + 0.45*drift.y);
    }
    return Pixel(vec4f(color, 1.0), shot.up.w/(D*dot(rd, shot.ahead.xyz)));
}
