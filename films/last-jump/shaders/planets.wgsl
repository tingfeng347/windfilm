// Ray units are equatorial radii. A common optical-depth profile determines
// both the light returned by the ice and the shadow projected on the clouds.
fn plNoise(noiseTex: texture_2d<f32>, p: vec3f) -> vec3f {
    let i = floor(p);
    var f = fract(p);
    f *= f*(3.0 - 2.0*f);
    let stepZ = vec2f(19.0, 73.0);
    let uv = (i.xy + f.xy + i.z*stepZ + 0.5)/512.0;
    return mix(textureSampleLevel(noiseTex, linearRepeat, uv, 0.0).xyz, textureSampleLevel(noiseTex, linearRepeat, uv + stepZ/512.0, 0.0).xyz, f.z) - 0.5;
}

fn plFractal(noiseTex: texture_2d<f32>, initialP: vec3f, initialFootprint: f32) -> vec3f {
    var p = initialP;
    var footprint = initialFootprint;
    var a: vec3f = vec3f(0.0);
    var weight: f32 = 0.57;
    for (var j: i32 = 0; j < 8; j++) {
        if (footprint < 1.7) {
            a += weight*(1.0 - smoothstep(0.48, 1.7, footprint))*plNoise(noiseTex, p);
        }
        p = vec3f(0.8*p.y + 0.6*p.z, 0.8*p.z - 0.6*p.y, p.x)*2.13 + 17.0;
        weight *= 0.58;
        footprint *= 2.13;
    }
    return a;
}

// Smoothly filtered 1-D noise for striae in both cloud and particle bands.
fn plStrata(noiseTex: texture_2d<f32>, r: f32, fp: f32, seed: f32) -> vec3f {
    var a: vec3f = vec3f(0.0);
    var freq: f32 = 14.0;
    var weight: f32 = 0.68;
    for (var k: i32 = 0; k < 7; k++) {
        let uv = vec2f(r*freq, (seed + f32(k)*53.0) + 0.5)/512.0;
        a += weight*(1.0 - smoothstep(0.4, 1.45, fp*freq))*(textureSampleLevel(noiseTex, linearRepeat, uv, 0.0).xyz - 0.5);
        freq *= 2.21;
        weight *= 0.79;
    }
    return a;
}

fn plBand(r: f32, lo: f32, hi: f32, fp: f32) -> f32 {
    return smoothstep(lo - fp, lo + fp, r) - smoothstep(hi - fp, hi + fp, r);
}

// Returns normal optical depth, radial albedo variations and ice fraction.
fn plIce(noiseTex: texture_2d<f32>, r: f32, initialFp: f32, jade: bool) -> vec3f {
    var fp = initialFp;
    fp = max(0.00016, fp);
    var n = plStrata(noiseTex, r, fp, select(19.0, 4.0, jade));
    // Filter fine compositional seams at a different scale to the broad bands.
    let veins = plStrata(noiseTex, r*5.0, fp*5.0, select(107.0, 62.0, jade));
    n += veins*vec3f(0.74, 0.57, 0.67);
    let c = plBand(r, 1.187, 1.527, fp);
    let b = plBand(r, 1.527, 1.951, fp);
    let a = plBand(r, 2.027, 2.276, fp);
    let f = plBand(r, 2.326, 2.333, fp) + 0.21*plBand(r, 2.312, 2.321, fp);
    let lanes = 0.48*plBand(r, 1.366, 1.39, fp) + 0.68*plBand(r, 1.443, 1.449, fp) + 0.42*plBand(r, 1.482, 1.496, fp) + 0.78*plBand(r, 1.907, 1.914, fp) + 0.48*plBand(r, 1.987, 2.007, fp) + 0.38*plBand(r, 2.251, 2.259, fp);
    let gaps = 0.8*plBand(r, 1.29, 1.302, fp) + 0.41*plBand(r, 1.548, 1.555, fp) + 0.58*plBand(r, 1.636, 1.639, fp) + 0.46*plBand(r, 1.799, 1.81, fp) + 0.96*plBand(r, 2.208, 2.219, fp) + 0.67*plBand(r, 2.264, 2.267, fp);
    let base = (0.015*plBand(r, 1.164, 2.288, fp) + 0.057*c + 0.67*b + 0.29*a + 0.077*f + 0.14*lanes);
    var tau = base*exp2(n.x*2.7)*(1.0 - gaps);
    let pale = 0.42 + 0.4*b + 0.23*a + 0.54*f + 0.45*lanes + 0.63*n.y;
    var shade = (0.68 + 0.15*b + 0.15*smoothstep(1.61, 1.95, r) + 0.5*f + 0.43*lanes)*exp2(0.88*n.x + 0.64*n.z)*(1.0 - 0.74*gaps);
    if (jade) {
        // A second system with a luminous shepherded outer filament.
        let halo = plBand(r, 2.381, 2.47, fp);
        let filament = plBand(r, 2.47, 2.479, fp) + 0.43*plBand(r, 2.505, 2.509, fp);
        let opening = plBand(r, 1.692, 1.736, fp);
        tau = tau*(1.0 - 0.98*opening) + 0.017*halo + 0.16*filament;
        shade += 0.85*filament;
    }
    return vec3f(tau, shade, saturate(pale));
}

fn plSurface(noiseTex: texture_2d<f32>, n: vec3f, axis: vec3f, sun: vec3f, rd: vec3f, fp: f32, t: f32, jade: bool) -> vec3f {
    let mu = dot(n, sun);
    let eye = saturate(-dot(n, rd));
    let lat = dot(n, axis);
    let p = n + t*0.000033*cross(axis, n);
    var albedo: vec3f;
    var spec: f32 = 0.0;
    let haze = select(vec3f(0.44, 0.295, 0.156), vec3f(0.042, 0.35, 0.52), jade);
    if (!jade) {
        // Latitude-aligned striations and slow eddies at the jet boundaries.
        let eddy = plFractal(noiseTex, p*12.0 + lat*axis*102.0, fp*16.0);
        let l = abs(lat + 0.009*eddy.y);
        let bands = plStrata(noiseTex, l, fp, 214.0);
        var ivory = saturate(0.66 + 0.61*bands.x + 0.085*sin(l*36.0) + 0.10*eddy.y);
        ivory *= 1.0 - 0.47*smoothstep(0.58, 0.93, l);
        albedo = mix(vec3f(0.51, 0.325, 0.178), vec3f(1.0, 0.886, 0.725), ivory);
        albedo = mix(albedo, vec3f(0.38, 0.43, 0.465), 0.71*smoothstep(0.62, 0.965, l + 0.13*bands.y));
        albedo *= (1.0 + 0.18*bands.z + 0.125*eddy.x);
    } else {
        // Curl the cloud layer separately from the lower emerald ocean.
        let warp = plFractal(noiseTex, p*3.1, fp*3.1);
        let ground = plFractal(noiseTex, p*8.0 + warp*1.41, fp*8.0);
        let shore = smoothstep(-0.12, 0.2, ground.x + warp.y*0.57);
        albedo = mix(vec3f(0.008, 0.078, 0.102), vec3f(0.046, 0.535, 0.264), shore);
        albedo *= exp2(ground.z*1.65);
        let skyP = p*14.0 + warp*3.2 + ground*1.24 + cross(axis, n)*(0.63*sin(lat*17.0 + warp.x) + 0.002*t);
        let cloud = plFractal(noiseTex, skyP, fp*19.0);
        let wisps = (cloud.x + 0.18*warp.x + 0.35*ground.y + 0.095*sin(22.0*lat + 3.0*warp.z) + 0.13*abs(lat));
        let amount = smoothstep(0.072, 0.41, wisps);
        let coverage = amount*0.79 + 0.17*smoothstep(-0.078, 0.4, wisps);
        albedo = mix(albedo, vec3f(0.83, 0.97, 0.905)*(0.9 + 0.31*cloud.y), coverage);
        let glint = saturate(dot(reflect(rd, n), sun));
        spec = (1.0 - coverage)*(0.3*pow(glint, 34.0) + 1.43*pow(glint, 310.0)*(0.82 + 0.85*ground.y));
    }
    // Project the rings onto the globe from the same light direction.
    let solarElevation = dot(axis, sun);
    let toPlane = -lat/(solarElevation + select(1e-6, -1e-6, solarElevation < 0.0));
    var shadow: f32 = 1.0;
    if (toPlane > 0.0 && (toPlane < 3.8) && (mu > -0.05)) {
        let r = length(n + sun*toPlane);
        let edge = (fp*0.65 + 0.0025*toPlane)/max(0.07, abs(solarElevation));
        let tau = plIce(noiseTex, r, edge, jade).x;
        shadow = 0.05 + 0.95*exp(-tau/max(0.044, abs(solarElevation)));
    }
    let direct = pow(max(mu, 0.0), 0.84);
    let day = smoothstep(-0.16, 0.22, mu);
    let incident = select(vec3f(1.0, 0.903, 0.77), vec3f(1.0, 0.993, 0.923), jade);
    let fill = select(vec3f(0.007, 0.008, 0.012), vec3f(0.0013, 0.007, 0.010), jade);
    var lit = shadow*incident*direct*(albedo + spec)*(select(0.68, 0.90, jade)) + fill*(0.46 + 0.36*albedo);
    let optical = pow(1.0 - eye, 3.3);
    lit += haze*(0.026 + 0.224*optical)*day*(0.22 + shadow*0.78);
    return lit;
}

fn planet(bg: vec3f, rd: vec3f, center: vec3f, axis: vec3f, sun: vec3f, jade: bool, t: f32, noiseTex: texture_2d<f32>) -> vec3f {
    let dist = dot(center, rd);
    let limb = rd*dist - center;
    let impact = length(limb);
    let pixel = max(length(dpdx(rd)), length(dpdy(rd)));
    let fp = max(0.00002, pixel*dist);
    let eyeElevation = dot(center, axis);
    let incidence = dot(rd, axis);
    let plane = eyeElevation/(incidence + select(1e-7, -1e-7, incidence < 0.0));
    let pos = rd*plane - center;
    let r = length(pos);
    let width = 0.57*fwidth(r);
    if (dist <= 0.0 || impact > 2.56) {
        return bg;
    }
    var col = bg;
    let z = sqrt(max(0.0, 1.0 - impact*impact));
    let tNear = dist - z;
    let cover = 1.0 - smoothstep(1.0 - fp*0.53, 1.0 + fp*0.53, impact);
    if (cover > 0.0) {
        let n = normalize(limb - z*rd);
        let surface = plSurface(noiseTex, n, axis, sun, rd, fp, t, jade);
        col = mix(col, surface, cover);
    }
    // Analytic tangent-path scattering. Use a finite footprint for thin rims.
    if (impact > 0.74 && impact < 1.18) {
        let mu = dot(limb, sun)/impact;
        let day = smoothstep(-0.19, 0.19, mu);
        let facing = pow(saturate(mu), 3.0);
        let forward = pow(saturate(dot(sun, rd)), 6.0);
        let d = impact - 1.0;
        let h = (select(0.0066, 0.0046, jade)) + fp*0.36;
        let halo = exp(-abs(d)/h);
        let glow = exp(-abs(d)/(h*4.2));
        let atmosphere = select(vec3f(1.0, 0.592, 0.295), vec3f(0.126, 0.83, 0.821), jade);
        let hot = select(vec3f(1.0, 0.888, 0.652), vec3f(0.91, 1.0, 0.972), jade);
        let scatter = mix(atmosphere, hot, 0.6*facing);
        col += scatter*(halo*0.57 + glow*0.057)*(0.021 + day*(0.27 + 1.78*facing + 3.2*forward));
    }
    if (plane <= 0.0 || r < 1.11 || r > 2.55 || (plane > tNear && cover > 0.9999)) {
        return col;
    }
    let ice = plIce(noiseTex, r, min(width, 0.1), jade);
    let oblique = max(0.009, abs(incidence));
    let optical = 1.0 - exp(-ice.x/oblique);
    let sunCos = dot(sun, axis);
    let base = select(mix(vec3f(0.303, 0.212, 0.145), vec3f(0.95, 0.81, 0.636), ice.z), mix(vec3f(0.32, 0.199, 0.097), vec3f(1.0, 0.832, 0.635), ice.z), jade);
    let along = dot(sun, pos);
    let edge = length(pos - sun*along);
    let penumbra = 0.01 + 0.005*abs(along) + fp;
    let shadow = select(1.0, smoothstep(1.0 - penumbra, 1.0 + penumbra, edge), along < 0.0);
    let sameSide = step(0.0, eyeElevation*sunCos);
    var luminance = (0.24 + 0.78*sqrt(abs(sunCos)))*mix(0.46 + 0.36*exp(-ice.x*3.0), 1.0, sameSide);
    let forward = pow(saturate(dot(rd, sun)), 18.0);
    luminance += forward*(0.36 + 0.89*exp(-ice.x*4.0));
    let scattered = base*ice.y*(luminance*shadow*(select(0.49, 0.61, jade)) + 0.003) + vec3f(0.002, 0.0023, 0.0033);
    return mix(col, scattered, optical*(select(1.0, 1.0 - cover, plane > tNear)));
}
