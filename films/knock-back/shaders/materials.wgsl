@fragment
fn material(f: Out) -> @location(0) vec4f {
    let p = f.pos;
    var N = normalize(f.nrm);
    let V = normalize(shot.eye.xyz - p);
    let L = shot.light.xyz;
    let D = length(shot.eye.xyz - p);
    let m = i32(f.prop.x);
    var albedo = 0.81*vec3f(1.0, 0.192, 0.036);
    if (m >= ICE_EDGE) {
        if (m == SERAC && p.y < 0.092 && shot.take.x >= f32(ASCENT)) {
            discard;
        }
        let scale = select(select(8.63, 1.51, m == SERAC), 0.43, m == ICE_WALL);
        if (dot(V, N) < 0.0) {
            N = -N;
        }
        let a = vfBm(tex0, p*scale, 4);
        let b = vfBm(tex0, p*scale*17.0 + a*1.73, 4);
        N = normalize(N + 0.39*a + 0.37*b);
        let occ = select(occlusion(p, N, shot, depth3, true), 1.0, m == ICE_WALL);
        var rough = 0.29 + 0.14*b.x;
        let glint = 0.079*specular(N, V, L, rough);
        let lum = max(dot(N, L), 0.0);
        let cloud = saturate(0.61 + 0.35*N.y + 0.37*a.x + 0.24*b.z);
        let ice = mix(vec3f(0.027, 0.124, 0.231), vec3f(0.624, 0.856, 1.0), cloud);
        let shad = occ*(0.26 + 0.82*lum) + 0.091;
        var col = ice*shad*(0.8 + a.z*0.51 + b.x*0.24) + occ*glint;
        col += vec3f(0.037, 0.119, 0.241)*(0.62 + 0.29*a.x)*(0.9 - 0.6*lum);
        col *= 0.52 + 0.48*smoothstep(-0.004, 0.32, p.y);
        if (m == ICE_WALL) {
            col = mix(col, vec3f(0.112, 0.227, 0.354), 0.47*smoothstep(155.0, 1560.0, D));
        }
        if (m == ICE_WALL) {
            col *= vec3f(0.25, 0.373, 0.512);
        }
        if (m == FLOE || m == SERAC) {
            col *= 0.68;
        }
        if (shot.take.x >= f32(ASCENT)) {
            let visible = smoothstep(17.0, 21.21, shot.time.x);
            let uv = f.clip.xy/shot.info.xy;
            let mip = log2(shot.info.x/1120.0);
            let water = textureSampleLevel(tex6, mipClamp, uv, mip + 1.42).xyz*0.49 + textureSampleLevel(tex6, mipClamp, uv, mip + 3.31).xyz*0.57 + textureSampleLevel(tex6, mipClamp, uv, mip + 5.18).xyz*0.47;
            col *= mix(0.72, 0.093, visible);
            let clearing = clamp(0.79 - 0.43*min(p.y, 1.0) + a.y*0.31, 0.3, 0.93);
            col += water*clearing*(select(0.73, mix(0.15, 0.66, smoothstep(19.0, 22.6, shot.time.x)), shot.take.x == f32(ASCENT)));
            if (shot.take.x == f32(ANSWER)) {
                let radius = length(p.xz - shot.contact.xz);
                col += vec3f(0.063, 0.319, 0.81)*shot.knock.w*(0.67 + 0.117*a.x)*g(radius*0.216);
            }
        }
        return vec4f(col, 1.0);
    }
    let sun = visAt(p, N, shot, depth2, depth3);
    var ao: f32 = 1.0;
    if (shot.time.y < 462.0) {
        var found: f32 = 0.0;
        var total: f32 = 0.0;
        let coord = (p - shot.shadow.xyz + N*0.0036)/1.36;
        for (var j: i32 = 0; j < 12; j++) {
            let ray = axes[3*j].xyz;
            let nl = dot(N, ray);
            if (nl < 0.016) {
                continue;
            }
            let uv = 0.5 + vec2f(0.5, -0.5)*vec2f(dot(coord, axes[3*j + 1].xyz), dot(coord, axes[3*j + 2].xyz));
            let depth = 0.5 - 0.198*dot(coord, ray);
            let open = textureSampleCompareLevel(ambientDepth, compareDepth, uv, j, depth - 0.00041);
            let w = nl*(1.0 - 0.45*ray.y);
            found += open*w;
            total += w;
        }
        ao = mix(0.19 + 0.81*saturate(found/max(total, 0.01)), 1.0, smoothstep(16.0, 32.0, D));
    }
    let tone = f.prop.y;
    let lp = f.local;
    let noise0 = vfBm(tex0, lp*34.0, 4);
    let micro = vol(tex0, lp*643.0);
    let fine = vol(tex0, lp*2051.0);
    let close = fall(1.86, 5.3, D);
    let distanceWear = smoothstep(0.08, 0.26, noise0.y + 0.25*micro.x);
    var rough: f32 = 0.47;
    var grain: f32 = 0.021;
    var k: vec3f = vec3f(0.052);
    var emission: vec3f = vec3f(0.0);
    if (m == SHELL) {
        albedo = vec3f(0.82, 0.779, 0.676);
        rough = 0.304;
        grain = 0.014;
    }
    if (m == SHELL_EDGE) {
        albedo = vec3f(0.327, 0.343, 0.344);
        rough = 0.36;
    }
    if (m == CREAM) {
        albedo = vec3f(0.474, 0.482, 0.439);
        rough = 0.368;
    }
    if (m == SUIT || m == WEAVE || m == PIPING || m == THREAD || m == REFLECTOR || m == CARMINE || m == WEBBING) {
        albedo = vec3f(0.943, 0.142, 0.014);
        rough = 0.697;
        grain = 0.185;
        if (m == WEAVE) {
            albedo = vec3f(0.13, 0.119, 0.109);
        }
        if (m == PIPING) {
            albedo = vec3f(0.481, 0.093, 0.018);
        }
        if (m == WEBBING) {
            albedo = vec3f(0.035, 0.029, 0.024);
        }
        if (m == REFLECTOR || m == THREAD) {
            albedo = vec3f(0.712, 0.762, 0.761);
            rough = 0.486;
        }
        if (m == CARMINE) {
            albedo = vec3f(0.452, 0.016, 0.0031);
        }
        let a = sin(lp.z*1524.0);
        let b = sin(1314.0*(lp.y + lp.x));
        let weave = (0.73*a*b + 0.27*b)*close;
        albedo *= 0.952 + 0.117*weave + 0.189*noise0.y + 0.133*close*micro.x;
        grain *= 0.72 + 0.28*weave;
    }
    if (m == RUBBER || m == CABLE || m == PANEL) {
        albedo = vec3f(0.012, 0.016, 0.021);
        rough = select(select(0.58, 0.127, m == PANEL), 0.339, m == CABLE);
    }
    if (m == SEAL || m == PLASTIC || m == KNEEPAD || m == TREAD || m == CERAMIC) {
        albedo = vec3f(0.039, 0.041, 0.044);
        rough = 0.337;
        if (m == KNEEPAD) {
            albedo = vec3f(0.092, 0.098, 0.101);
            rough = 0.42;
        }
        if (m == TREAD) {
            albedo *= 0.47;
        }
        if (m == CERAMIC) {
            albedo = vec3f(0.289, 0.285, 0.256);
        }
        grain = 0.049;
    }
    if (m == ALLOY || m == METAL || m == BRASS || m == BRONZE) {
        albedo = select(select(vec3f(0.29, 0.322, 0.357), vec3f(0.205, 0.078, 0.021), m == BRONZE), vec3f(0.44, 0.234, 0.053), m == BRASS);
        k = albedo*1.8;
        rough = 0.214;
        grain = 0.061;
        if (m == METAL) {
            rough = 0.343;
            albedo *= 0.39;
            k *= 0.55;
        }
    }
    if (m == SIGNAL || m == LIGHT) {
        emission = tone*(select(vec3f(1.41, 2.42, 3.08), vec3f(3.0, 0.176, 0.011), m == SIGNAL));
        albedo = vec3f(0.14);
    }
    if (m == VISOR || m == WINDOW) {
        // A smoked gold coating over a dark pressure bubble. Keep the same
        // planet, terminator and sun vector as the wide view.
        let R = reflect(-V, N);
        let haze = 1.0 - saturate(dot(N, V));
        let dir = R.xz/max(0.0001, length(R.xz));
        let view = atan2(dir.x, dir.y);
        let horizon = fBm(tex0, vec2f(view*12.0, 32.53), 6, 0.57);
        let level = 0.029 + 0.081*horizon.x;
        var field = planetField(R, tex1, 2.52)*0.42;
        let ice = fBm(tex0, R.xz/max(0.056, -R.y)*4.82, 5, 0.57);
        var reflected = vec3f(0.61, 0.82, 1.0)*(0.233 + ice.x*0.23 + ice.z*0.074);
        reflected += vec3f(0.16, 0.316, 0.529)*g((R.y - level + 0.022)*34.0);
        reflected *= 0.23 + 0.44*fall(0.013, 0.04, R.y);
        reflected += vec3f(0.04, 0.481, 1.31)*shot.person.w*pow(saturate(dot(R, normalize(shot.contact.xyz - p))), 17.0);
        field = mix(field, reflected, fall(level - 0.005, level + 0.003, R.y));
        let rim = pow(haze, 2.7);
        let gold = mix(vec3f(0.791, 0.431, 0.153), vec3f(0.341, 0.421, 0.478), rim);
        let spec = g(length(R - L)*19.0)*4.0 + g(length(R - L)*63.0)*13.0;
        let patina = vol(tex0, lp*1664.0);
        var c = vec3f(0.005, 0.0037, 0.0034) + field*gold*(0.617 + 1.057*rim);
        c += vec3f(0.148, 0.169, 0.211)*rim + 0.049*sq(rim);
        c += sun*(spec*vec3f(1.0, 0.831, 0.53) + vec3f(0.24, 0.151, 0.065)*g(length(R - L)*5.0));
        c += vec3f(0.014, 0.028, 0.041)*g(69.0*abs(R.y - level - 0.004));
        c += 0.037*smoothstep(0.22, 0.49, patina.x + noise0.x*0.54);
        return vec4f(c, 1.0);
    }
    let wear = 0.63*distanceWear + 0.37*smoothstep(0.034, 0.29, micro.y + fine.x*0.49);
    let dirty = saturate(0.12 + 0.48*fall(0.0, 0.33, p.y) + 0.27*distanceWear);
    albedo *= tone*(1.0 - 0.54*dirty*wear);
    N = normalize(N + grain*(noise0*0.54 + micro + fine*0.54*close));
    let nv = saturate(dot(N, V));
    let nl = max(0.0, dot(N, L));
    var bounce = mix(vec3f(0.159, 0.228, 0.374), vec3f(0.056, 0.11, 0.181), N.y*0.5 + 0.5);
    bounce += 0.024*vec3f(1.0, 0.54, 0.21)*saturate(-N.x - N.z);
    let spec = min(64.0, specular(N, V, L, rough + wear*0.048));
    let skyTint = vec3f(0.431, 0.68, 0.96);
    let reflectance = k + (1.0 - k)*pow(1.0 - saturate(dot(V, normalize(V + L))), 5.0);
    let brim = pow(1.0 - nv, 3.0);
    var c = albedo*(bounce*ao + sun*nl*vec3f(1.46, 1.32, 1.207));
    c += sun*spec*reflectance*1.62;
    c += ao*skyTint*(brim*0.119 + 0.243*k)*saturate(0.61 - 0.51*N.y);
    c += ao*vec3f(0.74, 0.236, 0.043)*(0.21*brim + 0.044)*f32(m == SUIT);
    let hot = shot.contact.xyz + vec3f(0.125, 0.016, 0.0);
    let speck = length(p - hot);
    var glow = shot.person.w*0.211 + shot.knock.y*0.19 + shot.lure.w*0.53;
    glow *= 1.0 - smoothstep(17.0, 20.0, shot.time.x);
    let blue = vec3f(0.008, 0.27, 1.13);
    c += blue*glow*(albedo + 0.217)*saturate(dot(N, normalize(hot - p)) + 0.22)/(0.17 + sq(speck)*4.0);
    if (shot.time.x >= 17.0) {
        let reveal = smoothstep(17.0, 20.0, shot.time.x);
        c += reveal*blue*(albedo + 0.047)*(0.246 + 0.326*max(0.0, -N.y));
        c += shot.knock.w*vec3f(0.138, 0.509, 1.35)*(0.09 + 0.67*albedo)*saturate(0.39 + 0.61*dot(N, normalize(hot - p)));
        if (m == SUIT) {
            c += vec3f(0.97, 0.113, 0.004)*reveal*0.741;
        }
    }
    if (m == SUIT || m == WEAVE || m == SEAL || m == KNEEPAD || m == TREAD || m == CREAM || m == CERAMIC) {
        // Abrasion along ridges and ice crystals packed into the lower fabric.
        let erosion = smoothstep(0.24, 0.61, micro.x*0.52 + fine.y*0.56 + 0.59*noise0.x);
        let caught = fall(0.018, 0.33, p.y)*(0.16 + 0.51*saturate(N.y + 0.12));
        let frost = saturate(erosion*(0.116 + 0.99*caught) + 0.136*caught*wear);
        c = mix(c, (0.18*ao + nl*sun)*vec3f(0.488, 0.71, 0.86), frost);
    }
    c *= 0.51 + 0.49*smoothstep(0.0, 0.042, p.y);
    return vec4f(c + emission, 1.0);
}
