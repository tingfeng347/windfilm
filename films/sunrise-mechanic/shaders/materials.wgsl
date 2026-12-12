@fragment
fn material(v: Out) -> @location(0) vec4f {
    let m = i32(v.prop.x);
    let stage = i32(shot.stage.x);
    let t = shot.time.x;
    let d = shot.light.w;
    var tone = v.prop.y;
    let tag = v.prop.z;
    let p = v.pos;
    var N = normalize(v.nrm);
    let V = normalize(shot.eye.xyz - p);
    let L = shot.light.xyz;
    let shade = visibility(p, N, shot, depth2);
    let ndl = saturate(dot(N, L));
    let rim = pow(1.0 - abs(clamp(dot(N, V), -1.0, 1.0)), 3.0);
    if (stage == ARK) {
        return vec4f(steelHull(v, shot, tex0, N, V, shade), 1.0);
    }
    if (stage == VAULT && tag > 701.5 && shot.time.x < 22.04) {
        discard;
    }
    if (stage == VAULT && tag > 700.5 && tag < 701.5) {
        return vec4f(cityColour(v, shot, tex0, N, V, 1.0), 1.0);
    }
    if (stage == VAULT && m == SOLAR) {
        let r = length(p.xy - vec2f(-246.0, 205.0))/135.0;
        let seg = pow(0.5 + 0.5*cos(119.0*r), 16.0);
        let glow = 1.0 - 0.43*sq(saturate(r)) + 0.12*seg*shot.stage.z;
        return vec4f(vec3f(10.0, 5.32, 1.76)*glow*d, 1.0);
    }
    if (stage == VAULT && m == CEILING) {
        let tc = v.uv*vec2f(60.0, 24.0);
        let uv = abs(fract(tc) - 0.5);
        let tile = hash23(floor(tc));
        let k = max(uv.x, uv.y);
        let plate = (0.47 + 0.44*tile.x + 0.18*val(tex0, tc*9.0))*(1.0 - 0.78*smoothstep(0.461, 0.49, k));
        var surface = plate*(vec3f(0.016, 0.031, 0.064) + vec3f(0.03, 0.054, 0.113)*saturate(N.x));
        surface += vec3f(0.43, 0.263, 0.15)*g((k - 0.477)*230.0)*0.32;
        let sky = dawn(-V, shot, tex0);
        let fade = smoothstep(155.0, 746.0, p.y) + 0.11;
        return vec4f(mix(sky, surface, saturate(fade*shot.stage.w*0.987)), 1.0);
    }
    if (stage == TOWN) {
        return vec4f(cityColour(v, shot, tex0, N, V, shade), 1.0);
    }
    var albedo = vec3f(0.21, 0.257, 0.296);
    var gloss: f32 = 0.65;
    var rough: f32 = 0.225;
    let uv = proj(v.local, N);
    let nickel = vec3f(0.70, 0.73, 0.755);
    let beige = vec3f(0.78, 0.723, 0.595);
    var emit: vec3f = vec3f(0.0);
    let face = m == SKIN || m == REDSKIN || m == LIP || m == FURROW;
    let fabric = m == SUIT || m == LEMON || m == DENIM || m == SEAM || m == WOOL || m == GLOVE || m == KNIT || m == LEATHER || m == REFLECT;
    let wetPaint = m == RUST || m == ENAMEL || m == CHIP || m == OLDRED || m == WARNING || m == BRICK;
    let brushed = m == BRASS || m == STEEL || m == IRON || m == NICKEL || m == COPPER || m == INK || m == GOLD;
    let ignite = shot.stage.w;
    let warmup = smoothstep(17.86, 18.178, t);
    switch m {
        case DEADCELL: {
            let t0 = clouds(tex0, uv*64.0, 4);
            let coating = vec3f(0.012, 0.018, 0.024)*(0.8 + 0.4*t0);
            return vec4f(coating + cold*(0.047*rim + 0.018*ndl) + vec3f(0.203, 0.052, 0.009)*g((t - 16.16)*22.0), 1.0);
        }
        case PLASMA: {
            let a = atan2(v.local.y, v.local.x);
            let r = length(v.local.xy)/0.068;
            let wind = clouds(tex0, v.local.xy*80.0 + t*0.92, 6);
            let coil = g((r - 0.69 + 0.086*wind)*29.0);
            let ray = pow(0.5 + 0.5*sin(a*17.0 + r*14.0 + t*4.1 + wind*3.0), 5.0)*g((r - 0.41)*3.0);
            let corona = 0.28 + 3.3*g(r*2.31) + 1.54*coil + 1.12*ray + 0.36*wind + 0.304*rim;
            let heat = 0.84 + 0.13*sin(17.0*t) + 3.7*warmup + 1.2*ignite;
            let dye = mix(vec3f(1.0, 0.286, 0.009), vec3f(1.0, 0.712, 0.197), saturate(0.73*corona - 0.19));
            return vec4f(dye*(0.54*heat*corona + 0.17), 1.0);
        }
        case BULB: {
            return vec4f(vec3f(2.0, 1.024, 0.198)*(1.0 + 3.0*warmup), 1.0);
        }
        case THROAT: {
            return vec4f(vec3f(0.049, 0.029, 0.018) + vec3f(4.0, 1.84, 0.299)*smoothstep(17.918, 18.075, t - 0.236*tone), 1.0);
        }
        case GUIDE: {
            return vec4f(0.037 + gold*3.4*smoothstep(18.0, 18.12, t - 0.61*tone), 1.0);
        }
        case JADE: {
            return vec4f(vec3f(0.013, 0.056, 0.06) + vec3f(0.035, 1.88, 0.68)*warmup, 1.0);
        }
        case RUBY: {
            return vec4f(vec3f(0.04, 0.008, 0.012) + vec3f(5.0, 0.088, 0.019)*(1.0 - warmup)*(0.59 + 0.41*cos(8.17*t)), 1.0);
        }
        case OFF: {
            albedo = vec3f(0.064, 0.081, 0.112);
        }
        case MESH, PANEL: {
            let a = p.xz*vec2f(27.0, 13.0);
            let u = abs(fract(a) - 0.5);
            let deck = vec3f(0.082, 0.118, 0.145);
            let grid = select(smoothstep(0.684, 0.77, abs(sin((a.x + a.y)*2.0)*cos((a.x - a.y)*2.0))), (1.0 - smoothstep(0.32, 0.415, max(u.x, u.y))), m == MESH);
            let amount = 1.0 - smoothstep(0.42, 1.75, length(fwidth(a)));
            albedo = deck*mix(1.0, 1.0 + grid*(select(0.4, -0.91, m == MESH)), amount);
            albedo *= 0.62 + 0.27*val(tex0, p.xz*12.0) + 0.29*val(tex0, p.xz*150.0);
            gloss = 0.23*(1.0 - 0.73*grid);
            rough = 0.26;
        }
        case SPARK: {
            return vec4f(vec3f(18.0, 7.06, 1.42)*tone, 1.0);
        }
        case INK: {
            albedo = vec3f(0.018, 0.023, 0.031);
            gloss = 0.26;
        }
        case IRON: {
            albedo = vec3f(0.057, 0.07, 0.089);
        }
        case STEEL: {
            albedo = vec3f(0.258, 0.287, 0.321);
        }
        case BRASS: {
            albedo = vec3f(0.55, 0.28, 0.064);
            rough = 0.177;
            gloss = 0.91;
        }
        case COPPER: {
            albedo = vec3f(0.565, 0.179, 0.071);
            rough = 0.195;
            gloss = 0.83;
        }
        case GOLD: {
            albedo = vec3f(0.851, 0.52, 0.09);
            rough = 0.139;
            gloss = 1.12;
        }
        case NICKEL: {
            albedo = nickel;
            rough = 0.14;
            gloss = 1.13;
        }
        case OLDRED: {
            albedo = vec3f(0.455, 0.036, 0.012);
        }
        case RUST: {
            albedo = vec3f(0.237, 0.078, 0.025);
        }
        case CHIP: {
            albedo = vec3f(0.18, 0.238, 0.215);
        }
        case ENAMEL: {
            albedo = vec3f(0.11, 0.265, 0.271);
        }
        case BRICK: {
            albedo = vec3f(0.341, 0.088, 0.025);
        }
        case WARNING: {
            albedo = vec3f(0.92, 0.432, 0.016);
        }
        case STRIPE: {
            albedo = select(vec3f(0.018, 0.022, 0.021), vec3f(0.93, 0.5, 0.025), fract((v.local.x + v.local.y + v.local.z)*9.8) > 0.55);
        }
        case RUBBER, WIRE: {
            albedo = vec3f(0.013, 0.015, 0.021);
            gloss = 0.091;
        }
        case IVORY: {
            albedo = beige;
            gloss = 0.334;
        }
        case WHITE: {
            albedo = vec3f(0.921, 0.89, 0.833);
            gloss = 0.235;
        }
        case SKIN: {
            albedo = vec3f(0.556, 0.236, 0.142);
        }
        case REDSKIN: {
            albedo = vec3f(0.526, 0.161, 0.089);
        }
        case LIP: {
            albedo = vec3f(0.233, 0.051, 0.031);
        }
        case FURROW: {
            albedo = vec3f(0.232, 0.073, 0.043);
        }
        case HAIR: {
            albedo = vec3f(0.762, 0.727, 0.659);
            gloss = 0.163;
            rough = 0.396;
        }
        case HAIRDARK: {
            albedo = vec3f(0.073, 0.064, 0.052);
            gloss = 0.075;
        }
        case EYE: {
            albedo = vec3f(0.062, 0.032, 0.011);
            gloss = 0.115;
            rough = 0.21;
        }
        case SCLERA: {
            albedo = vec3f(0.563, 0.535, 0.469);
            gloss = 0.11;
        }
        case PUPIL: {
            albedo = vec3f(0.003, 0.002, 0.002);
            gloss = 0.07;
        }
        case BUTTON: {
            return vec4f(beige*tone, 1.0);
        }
        case SPECS: {
            return vec4f(vec3f(1.0, 0.61, 0.23)*tone, 1.0);
        }
        case SUIT: {
            albedo = vec3f(0.946, 0.465, 0.013);
        }
        case LEMON: {
            albedo = vec3f(1.0, 0.641, 0.052);
        }
        case KNIT: {
            albedo = vec3f(0.067, 0.055, 0.041);
        }
        case GLOVE: {
            albedo = vec3f(0.173, 0.068, 0.029);
        }
        case LEATHER, BOOT: {
            albedo = vec3f(0.064, 0.029, 0.015);
        }
        case SEAM: {
            albedo = vec3f(0.34, 0.128, 0.012);
        }
        case REFLECT: {
            albedo = beige;
        }
        case WOOL: {
            albedo = vec3f(0.058, 0.067, 0.084);
        }
        case DENIM: {
            albedo = vec3f(0.036, 0.058, 0.082);
        }
        case RIMLIGHT: {
            emit = vec3f(0.78, 0.465, 0.194)*tone;
        }
        case CORONA: {
            emit = vec3f(3.95, 1.51, 0.243)*tone;
        }
        case WARM: {
            if (stage == VAULT && tag > 701.5) {
                emit = vec3f(2.72, 1.28, 0.27)*tone;
                break;
            }
            return vec4f(vec3f(2.74, 1.26, 0.29)*tone, 1.0);
        }
        case LAMP: {
            return vec4f(vec3f(9.0, 5.0, 2.26)*tone, 1.0);
        }
        case COOL: {
            return vec4f(vec3f(0.31, 1.32, 2.4)*tone, 1.0);
        }
        case RED: {
            return vec4f(vec3f(4.04, 0.058, 0.009)*tone*(0.6 + 0.36*sin(5.0*t)), 1.0);
        }
        case LOGO: {
            let tc = (vec2f((tag % 4.0), floor(tag/4.0)) + 0.007 + 0.986*vec2f(v.uv.x, 1.0 - v.uv.y))*0.25;
            if (textureSample(tex1, mipRepeat, tc).r < 0.48) {
                discard;
            }
            albedo = select(beige, vec3f(0.008, 0.011, 0.013), tone < 0.0);
            tone = abs(tone);
            gloss = 0.103;
        }
        default: {}
    }
    if (face) {
        let x = v.local.xy;
        let age = clouds(tex0, uv*243.0, 4);
        let cheek = g((abs(x.x) - 0.061)*51.0)*g((x.y + 0.009)*49.0);
        let socket = g((abs(x.x) - 0.038)*39.0)*g((x.y - 0.021)*52.0);
        let nose = g(x.x*54.0)*g((x.y + 0.018)*47.0);
        albedo *= 1.0 - 0.39*socket;
        albedo *= mix(vec3f(1.0), vec3f(0.99, 0.58, 0.55), cheek*0.64 + nose*0.56);
        albedo *= 1.0 + 0.224*age + 0.068*(val(tex0, uv*1880.0) - 0.5);
        gloss = 0.121 + 0.127*nose;
        rough = 0.313;
    }
    if (fabric) {
        let worn = clouds(tex0, uv*27.0, 5);
        let yarn = uv*945.0;
        let fabrics = 0.5*(sin(yarn.y*6.28) + 0.52*cos((yarn.x - yarn.y*0.4)*6.28));
        let weave = fabrics*(1.0 - smoothstep(0.13, 1.0, length(fwidth(yarn))));
        let detail = val(tex0, uv*930.0) - 0.5;
        albedo *= 0.87 + 0.247*worn + 0.149*weave + 0.16*detail;
        gloss = select(0.051, 0.22, m == LEATHER);
        rough = select(0.466, 0.34, m == GLOVE);
    }
    if (m == FLUX || m == CURRENT) {
        let start = tone;
        let k = t - start;
        let fire = smoothstep(-0.013, 0.037, k);
        let wave = g((k - 0.025)*15.0);
        let coil = pow(0.5 + 0.5*sin(12.0*p.z + 8.0*atan2(N.y, N.x) + t*34.0), 8.0);
        albedo = vec3f(0.019, 0.046, 0.057);
        tone = 1.0;
        let charge = mix(vec3f(0.947, 0.211, 0.018), vec3f(1.0, 0.746, 0.278), wave);
        let fleck = val(tex0, vec2f(p.z + t*12.0, N.x + N.y)*17.0);
        let glow = select(0.24 + 1.711*coil + 0.21*fleck, 3.75, m == FLUX);
        emit = charge*glow*(fire + 2.36*wave);
    }
    var tint: vec3f = vec3f(1.0);
    if (brushed || wetPaint || m == STRIPE) {
        let scale = select(select(select(1.0, 0.024, stage == ARK), 0.002, stage == VAULT && length(p) > 50.0), 0.267, stage == MACHINE);
        let z = uv*scale;
        let broad = clouds(tex0, z*8.4, 5);
        let patina = clouds(tex0, z*77.3, 4);
        let grain = val(tex0, z*1161.0) - 0.5;
        let brush = val(tex0, z*vec2f(56.0, 860.0)) - 0.5;
        let scratches = val(tex0, rot(z, 0.32)*vec2f(19.0, 1250.0));
        let chip = smoothstep(0.81, 0.97, scratches)*smoothstep(0.0, 0.21, broad);
        let detail = 1.0 - smoothstep(0.00042, 0.0027, length(fwidth(z)));
        let aged = 1.0 + 0.38*broad + 0.321*patina + detail*(0.25*grain + 0.218*brush);
        albedo *= aged;
        rough = clamp(rough + 0.19*broad + 0.12*patina + detail*0.095*brush, 0.092, 0.61);
        if (wetPaint) {
            let rust = smoothstep(0.107, 0.238, broad*0.78 + 0.68*patina + 0.093*grain + (select(0.0, 0.185, m == RUST)) + 0.32*chip);
            let stain = mix(vec3f(0.057, 0.021, 0.011), vec3f(0.424, 0.102, 0.021), saturate(0.57 + 1.4*patina + grain));
            albedo = mix(albedo, stain, rust);
            albedo = mix(albedo, nickel*0.61, chip*0.8);
            gloss = 0.44 - 0.33*rust;
            rough += 0.2*rust;
        }
        if (brushed) {
            tint = mix(vec3f(1.0), albedo*1.85, 0.67);
        }
        N = normalize(N + vec3f(brush, grain, patina)*(0.013 + 0.085*detail));
    }
    let R = reflect(-V, N);
    let ndv = saturate(dot(N, V));
    let al = albedo*tone;
    var amb = vec3f(0.046, 0.083, 0.161)*(0.81 + 0.56*N.y) + vec3f(0.031, 0.027, 0.022)*(0.54 - 0.54*N.y);
    var area = normalize(vec3f(-0.63, 0.66, -0.73));
    let portrait = stage == DECK && i32(shot.stage.y) == 2;
    if (portrait) {
        area = normalize(vec3f(-0.25, 0.67, 0.63));
    }
    var sunColor = vec3f(1.89, 1.17, 0.586);
    var back = vec3f(0.37, 0.782, 1.596);
    if (portrait) {
        sunColor = vec3f(2.69, 1.246, 0.431);
        back = vec3f(0.229, 0.448, 1.171);
        amb *= 0.82;
    }
    var nr = saturate(dot(N, area));
    var key = shade*ndl;
    if (face || m == HAIR) {
        key = (0.39 + 0.61*shade)*saturate((dot(N, L) + 0.29)/1.29);
        nr = saturate(dot(N, area)*0.7 + 0.3);
    }
    var color = al*(amb + sunColor*key + back*nr*0.65);
    color += gloss*tint*(sunColor*shade*micro(N, L, V, rough) + back*0.77*micro(N, area, V, rough));
    let strip = normalize(vec3f(-0.693, 0.22, 0.521));
    let band = g((R.x - 0.86)*8.0)*g((R.y - 0.2)*1.96);
    var env = cold*pow(saturate(dot(strip, R)), 7.0)*0.52 + gold*band*0.51;
    env += vec3f(0.105, 0.168, 0.222)*smoothstep(0.21, 0.845, R.y) + cold*g((R.y - 0.61)*27.0)*0.187;
    color += tint*gloss*(env + rim*vec3f(0.161, 0.286, 0.441));
    if (portrait) {
        color += al*vec3f(0.17, 0.06, 0.021)*saturate(0.66 - N.y);
    }
    if (m == HAIR) {
        color += rim*(0.33*cold + 0.42*gold)*tone;
    }
    if (face) {
        color += vec3f(0.123, 0.035, 0.011)*rim*max(0.32, ndl);
    }
    if (fabric) {
        color += rim*mix(al, cold, 0.43)*0.226;
    }
    if (m == REFLECT) {
        color += vec3f(0.41, 0.431, 0.486)*(0.36 + 0.5*ndl);
    }
    if (stage == VAULT) {
        if (tag > 701.5) {
            let toBulb = vec3f(-246.0, 205.0, -1551.0) - p;
            let dist = length(toBulb);
            let fromVal = normalize(toBulb);
            color = al*(vec3f(0.053, 0.093, 0.154) + cold*0.14*saturate(dot(N, area))) + 0.068*env;
            let hot = 1.12/(0.35 + sq(dist/347.0));
            color += vec3f(1.0, 0.448, 0.128)*hot*(al*(saturate(dot(N, fromVal)) + 0.23) + gloss*tint*micro(N, fromVal, V, rough) + 0.16*rim);
            color += gloss*tint*rim*0.144;
            let sky = dawn(-V, shot, tex0);
            let appear = mix(shot.stage.z, shot.stage.w, 0.66*smoothstep(223.0, 821.0, dist));
            let veil = 0.026 + 0.061*exp(-0.0027*dist);
            let glass = color + emit + sky*veil;
            return vec4f(mix(sky, glass, appear), 1.0);
        }
        var key = vec3f(3.18, 1.36, 0.319)*d;
        let wash = 1.0 - exp(-length(shot.eye.xyz - p)*0.000106);
        color = al*(amb*(0.62 + 0.51*d) + 0.128*nr*cold + key*shade*ndl);
        color += key*gloss*tint*shade*micro(N, L, V, rough);
        color += gloss*tint*(env*0.53 + rim*0.26*cold);
        color += gold*rim*d*(select(0.163, 0.41, fabric));
        color += al*vec3f(0.424, 0.219, 0.087)*d*max(0.14, N.y);
        if (m == HAIR) {
            color += d*gold*rim*0.63;
        }
        let lamp = shot.working.xyz - p;
        color += al*vec3f(0.76, 0.363, 0.074)*saturate(dot(N, normalize(lamp)))*0.47/(0.44 + dot(lamp, lamp));
        color = mix(color, vec3f(0.079, 0.089, 0.115), wash);
    }
    if (stage == MACHINE) {
        color *= vec3f(0.42, 0.514, 0.689);
        let dt = t - 19.813 + (p.z + 1.321)*0.033;
        let surge = smoothstep(-0.09, 0.057, dt);
        let hot = g((dt - 0.089)*5.94);
        let source = vec3f(2.6, 0.45, p.z - 0.821) - p;
        let fill = normalize(source);
        color += vec3f(1.0, 0.356, 0.056)*(surge*0.39 + hot*1.82)*(al*(0.23 + 0.82*saturate(dot(fill, N))) + tint*gloss*(micro(N, fill, V, 0.226) + 0.19*rim));
        color += cold*(0.16*gloss*rim + pow(saturate(dot(R, normalize(vec3f(-0.5, 0.29, -0.267)))), 13.0)*0.42)*tint;
        let fog = 1.0 - exp(-0.031*max(0.0, length(p - shot.eye.xyz) - 2.0));
        color = mix(color, vec3f(0.013, 0.041, 0.081) + hot*vec3f(0.29, 0.084, 0.008), fog);
        emit *= 1.0 - 0.61*fog;
    }
    if (stage == DECK) {
        let detail = shot.stage.y >= 3.0;
        if (detail) {
            color *= 0.648;
        }
        if (i32(shot.stage.y) == 1) {
            let delta = shot.working.xyz - p;
            let lp = normalize(delta);
            let pool = pow(saturate(lp.y), 3.0);
            let weight = pool*4.7/(0.65 + dot(delta, delta));
            color = al*(amb*0.493 + cold*0.315*nr) + gloss*tint*(0.38*env + cold*0.516*micro(N, area, V, rough));
            color += weight*vec3f(1.22, 0.58, 0.152)*(al*(0.147 + 0.853*shade)*saturate(dot(N, lp)) + gloss*tint*0.89*micro(N, lp, V, rough));
            color += cold*(0.07*gloss*rim + 0.064*al);
            color += al*vec3f(0.73, 0.356, 0.061)*pow(saturate(dot(N, vec3f(0.84, 0.15, 0.33))), 2.0)*g(length(p - vec3f(-0.41, 1.36, 0.27))*0.92);
        }
        let delta = shot.emitter.xyz - p;
        let r = length(delta);
        let pointVal = delta/max(0.001, r);
        let amount = shot.emitter.w*0.024/(r*r + 0.005);
        color += vec3f(1.0, 0.384, 0.084)*amount*(al*(0.13 + 0.87*saturate(dot(N, pointVal))) + gloss*tint*micro(N, pointVal, V, rough));
        let led = vec3f(0.168, 1.667, -0.119) - p;
        color += vec3f(0.126, 0.01, 0.002)*(0.84 + 0.33*cos(t*8.17))*(1.0 - warmup)*0.017/(0.005 + dot(led, led));
        if (m == IVORY && p.z < 0.0) {
            color += vec3f(0.208, 0.128, 0.081);
        }
        if (detail) {
            color += vec3f(0.009, 0.022, 0.044)*gloss;
        }
        if (portrait && p.y < 1.2 && p.z < -0.7) {
            color *= 0.21;
        }
        if (portrait && p.x < -1.65) {
            color *= 0.33;
        }
        if (stage == DECK && i32(shot.stage.y) == 6) {
            let surge = g((t - 19.365)*27.0);
            color += vec3f(0.54, 0.78, 1.0)*surge*0.069/(0.028 + sq(distance(vec3f(0.316, 1.1, 0.046), p)));
        }
    }
    return vec4f(max(color + emit, vec3f(0.0)), 1.0);
}
