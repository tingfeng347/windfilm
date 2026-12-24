// All sky lighting is evaluated in scene-linear HDR. This panorama stays fixed
// in world space. Lensing samples it through the full range of longitudes.
fn stellarField(pos: vec2f, pitch: f32, threshold: f32, gain: f32) -> vec3f {
    let p = pos/pitch;
    let key = hash23(floor(p));
    let d = (fract(p) - 0.15 - 0.7*key.xy)*pitch;
    let l = dot(d, d);
    let b = saturate((key.z - threshold)/(1.0 - threshold));
    let r = 0.60 + b*b*0.59;
    let c = mix(vec3f(0.37, 0.58, 1.0), vec3f(1.0, 0.73, 0.42), key.x);
    return c*gain*(0.12 + 0.88*b*b*b)*step(threshold, key.z)*(exp(-l/(r*r)) + 0.03*exp(-l/(r*r*6.0)));
}

@fragment
fn atlas(@builtin(position) frag: vec4f) -> @location(0) vec4f {
    let xy = frag.xy;
    let uv = (xy/vec2f(8192.0, 4096.0) - 0.5)*vec2f(tau, pi);
    let p = rot(uv, -0.3);
    let dust = clouds(tex0, p*5.0 + 18.0, 8);
    let h = p.y + 0.09*sin(2.5*p.x) - 0.065 + dust*0.18;
    let body = g(h*5.5);
    let filament = g(h*18.0);
    let cirrus = clouds(tex0, p*vec2f(9.0, 21.0) + dust*0.75, 8);
    let holes = clouds(tex0, p*vec2f(32.0, 63.0) + 47.0 + cirrus*1.4, 6);
    let speck = val(tex0, xy);
    let gas = mix(vec3f(0.14, 0.33, 0.66), vec3f(1.0, 0.65, 0.36), smoothstep(-0.13, 0.18, cirrus + dust));
    // The original atlas only shows its central longitudes. Feather its
    // nonperiodic dust band before the wrap behind a panoramic camera.
    let seam = select(1.0, 1.0 - smoothstep(2.58, pi, abs(uv.x)), windfilmPanorama);
    let nebula = seam*exp(5.0*dust + 4.0*cirrus + 3.0*holes)*(0.0055*body + 0.013*filament);
    var bg = vec3f(0.00085, 0.0014, 0.0029) + gas*nebula*(0.75 + 0.55*speck);
    bg += stellarField(xy, 9.0, 0.86, 0.073)*(0.45 + seam*body*1.7)*(0.48 + speck);
    bg += stellarField(xy + 17.0, 14.0, 0.82, 0.39)*(0.55 + seam*body*1.4);
    bg += stellarField(xy + 423.0, 34.0, 0.78, 1.15);
    bg += stellarField(xy + 2.0, 72.0, 0.88, 4.15);
    return vec4f(bg, 1.0);
}

fn cosmos(sky: texture_2d<f32>, initialD: vec3f) -> vec3f {
    var d = initialD;
    d = normalize(d);
    let uv = 0.5 + vec2f(atan2(d.x, -d.z)/tau, asin(d.y)/pi);
    return textureSampleLevel(sky, linearRepeat, uv, 0.0).xyz;
}

fn star(d: vec3f, center: vec3f, radius: f32, hue: vec3f, energy: f32) -> vec3f {
    if (windfilmPanorama && d.z >= 0.0) { return vec3f(0.0); }
    let p = d.xy/max(0.1, -d.z) - center.xy;
    let r = length(p)/radius;
    let halo = 1.1/(0.65 + r*r) + 0.085*exp(-0.11*r) + 0.011*exp(-0.033*r);
    let flare = 0.038*exp(-abs(p.x)*7.0 - abs(p.y)*260.0) + 0.22*exp(-abs(p.x)*17.0 - abs(p.y)*1050.0);
    return energy*(hue*(halo + flare) + mix(hue, vec3f(1.0), 0.28)*18.0*(1.0 - smoothstep(0.88, 1.01, r)));
}

// A spiral galaxy, including a foreground lane of absorbing dust.
fn island(xy: vec2f, n: texture_2d<f32>, t: f32) -> vec3f {
    let p = rot(xy, -0.42)*vec2f(1.12, 2.4);
    let r = length(p);
    let a = atan2(p.y, p.x) + log(r + 0.09)*3.55 + t*0.057;
    let w = rot(p, log(r + 0.1)*3.55 + t*0.057);
    let cl = clouds(n, w*19.0 + 15.0, 7);
    let arms = pow(0.5 + 0.5*sin(a*2.0 + cl*4.4), 3.0);
    let knots = exp(6.8*cl)*(arms + 0.3)*(0.5 + val(n, p*470.0));
    let gas = mix(vec3f(0.15, 0.43, 1.1), vec3f(1.7, 1.37, 1.0), exp(-5.0*r));
    return gas*(0.54*knots*exp(-r*4.4) + 0.14*g(r*2.5)) + vec3f(1.0, 0.86, 0.51)*(6.0*g(r*17.0) + 0.7*g(r*6.0));
}

// Integrate sparse star trails in log-polar coordinates. Each layer has an
// independent optical depth. Their transverse width remains subpixel at infinity.
fn trails(p: vec2f, scroll: f32, elongation: f32, density: f32) -> vec3f {
    let r = length(p) + 0.0001;
    let a = atan2(p.y, p.x)/tau + 0.5;
    var result: vec3f = vec3f(0.0);
    for (var i: i32 = 0; i < 3; i++) {
        let count = f32(180 + 123*i);
        let tc = vec2f(a*count, log(r)*2.8 - scroll*(1.0 + 0.23*f32(i)));
        let key = hash23(floor(tc) + f32(31*i));
        var v = fract(tc) - 0.5;
        v.x += (key.x - 0.5)*0.8;
        v.y += (key.y - 0.5)*0.12;
        let size = clamp(0.00035*count/(r*tau), 0.025, 0.18);
        let flash = g(v.x/size)*g(v.y/(0.011 + elongation*(0.19 + 0.07*key.z)));
        result += flash*smoothstep(1.0 - 0.37*density, 1.0, key.z)*mix(vec3f(0.31, 0.63, 1.0), vec3f(1.0, 0.78, 0.54), key.y);
    }
    return result*smoothstep(0.04, 0.25, r);
}

fn portal(rd: vec3f, t: f32, sky: texture_2d<f32>, n: texture_2d<f32>) -> vec3f {
    let w = smoothstep(5.0, 9.55, t);
    let rush = smoothstep(11.5, 15.3, t);
    let p = rd.xy/(-rd.z) - vec2f(0.0, 0.017);
    let r = max(0.0001, length(p));
    let radius = 0.003 + 0.212*w + 0.031*smoothstep(8.0, 13.0, t) + 0.044*pow(max(0.0, t - 12.1), 2.82);
    let unitP = p/r;
    let b = r/radius;
    let blend = smoothstep(0.991, 1.003, b);
    var outer = vec3f(0.0);
    var other = vec3f(0.0);
    if (blend > 0.0) {
        let warped = p*(1.0 - 1.0/(b*b)) - 0.011*rush;
        outer = cosmos(sky, vec3f(warped, -1.0))*vec3f(0.86, 0.94, 1.1);
    }
    if (blend < 1.0) {
        let refraction = unitP*(asin(min(1.0, b)) + 0.026*log(0.01 + abs(b - 1.0)));
        other = cosmos(sky, vec3f(rot(refraction, t*0.014) + 1.11, -0.52))*1.15;
        other += island(rot(refraction, 0.15) - vec2f(0.12, 0.075), n, t);
        other *= vec3f(0.74, 0.97, 1.26);
    }
    var color = mix(other, outer, blend);
    // The lensed source is strongest on the sunward limb.
    let u = b - 1.0;
    let a = atan2(p.y, p.x);
    let striae = clouds(n, vec2f(16.0*a, 31.0*u - 0.3*t), 6);
    let side = 0.55 + 0.41*cos(a - 0.55) + 0.26*cos(3.0*a + 1.4);
    let bright = pow(max(0.06, side + 0.52*striae), 2.0);
    let line = g(u*170.0)*5.0 + g((u - 0.026)*320.0)*1.2 + g((u + 0.052)*180.0)*0.36;
    let k = clouds(n, unitP*4.3 + t*0.07, 5);
    var ring = (line + 0.48*g(u*33.0) + 0.15*g(u*11.0) + 0.042*g(u*3.8))*exp(k*2.3);
    ring += 0.47*g((u - 0.042 - 0.012*striae)*45.0)*exp(6.7*striae);
    let glow = mix(vec3f(0.35, 0.56, 1.0), vec3f(1.0, 0.53, 0.19), smoothstep(-0.032, 0.018, u));
    color += glow*(0.15 + bright*1.95)*ring;
    color += vec3f(0.5, 0.73, 1.0)*g((u + 0.104 + 0.017*striae)*80.0)*(0.18 + 0.14*cos(a*5.0));
    color += star(vec3f(p, -1.0), vec3f(0.91, 0.42, 0.0)*radius, 0.004 + 0.003*w, vec3f(1.0, 0.55, 0.21), w*2.0);
    color += trails(p, (t - 11.5)*(t - 11.5)*0.37, rush, 0.57)*rush*0.84;
    return mix(cosmos(sky, rd), color, smoothstep(5.03, 5.9, t));
}

// A sequence of warped annular space-time sheets in perspective. Changing
// depth, radius, roll and curvature give independent parallax at each crossing.
fn throat(uv: vec2f, t: f32, sky: texture_2d<f32>, n: texture_2d<f32>) -> vec3f {
    let h = t - 15.0;
    let progress = 0.83*h + 0.072*h*h;
    let center = vec2f(0.089*sin(h*1.25), 0.067*cos(h*1.77));
    let p = uv - center;
    let r = max(0.001, length(p));
    let a = atan2(p.y, p.x);
    let inv = 1.0/(r + 0.075);
    var color = cosmos(sky, vec3f(rot(p, h*0.6 + inv*0.32), -0.18))*vec3f(0.68, 0.88, 1.34);
    let z = inv + progress*2.5;
    let around = p/r;
    let flow = rot(around, -h*0.34 + 0.18*inv + 0.23*sin(z*0.75));
    let cl = clouds(n, flow*3.7 + vec2f(z*0.21, 0.0), 6);
    let plasma = clouds(n, flow*13.0 + cl*0.9 + z*0.36, 6);
    let ice = vec3f(0.12, 0.52, 1.3);
    let ember = vec3f(1.3, 0.49, 0.16);
    let heat = 0.5 + 0.45*sin(a*3.0 - h*0.95 + inv*0.8) + 0.25*sin(a + h*2.0);
    let tint = mix(ice, ember, smoothstep(0.36, 0.92, heat + cl));
    color += tint*(0.012 + 0.19*g((plasma - 0.27)*24.0))*exp(6.0*cl + 2.3*plasma)*(0.25 + 0.75*smoothstep(0.0, 0.28, r));
    // The same galaxy is reflected at different inclinations as the throat folds.
    for (var side: i32 = -1; side <= 1; side += 2) {
        let fold = rot(p, -0.75*h - f32(side)*0.68);
        var local = (fold - vec2f(f32(side)*0.397, 0.062*sin(h*2.0)))*1.96;
        local.y += f32(side)*0.74*local.x*local.x;
        let reflection = 0.11 + 0.25*sq(sin(1.46*h + f32(side)));
        color += island(rot(local, 1.62), n, t)*reflection*vec3f(0.46, 0.73, 1.0);
    }
    let field = rot(around, 0.2*inv - h*0.05);
    let wisps = val(n, field*195.0 + z*0.13);
    color += tint*pow(wisps, 13.0)*0.23*(0.48 + cl);
    for (var j: i32 = 7; j >= 0; j--) {
        let idx = floor(progress) + f32(j);
        let depth = (idx - progress + 0.78);
        let ang = idx*2.39996;
        let offset = 0.105*vec2f(sin(idx*0.85), cos(idx*0.64));
        var q = rot(uv - mix(offset, center, smoothstep(1.0, 7.0, depth)), ang + 0.24*h);
        q.y *= 1.34 + 0.3*sin(ang + h);
        let radius = length(q);
        let ang2 = atan2(q.y, q.x);
        var k = radius*depth*(1.0 + 0.155*sin(3.0*ang2 + ang + h*0.61) + 0.19*sin(ang2 + idx*3.0)) - 0.56;
        let axis = q/max(radius, 0.0001);
        let wav = val(n, axis*4.0 + ang + vec2f(k*2.0, h*0.24)) - 0.5;
        k += 0.023*wav;
        let weight = smoothstep(0.1, 0.67, depth)*(1.0 - smoothstep(5.8, 7.65, depth));
        // The widest lobe, exp(-(10*k)^2), underflows for k > 1.08.
        if (weight == 0.0 || k > 1.08) { continue; }
        let ribbons = mix(ice, ember, 0.5 + 0.5*cos(ang2 + ang));
        let bright = sq(0.52 + 0.44*sin(ang2*2.0 + ang + h*0.37) + 0.46*wav);
        let refVal = cosmos(sky, vec3f(axis*(1.0 + 0.6*sin(22.0*k)), 2.3*sin(k*8.0 + ang)));
        var ridge = g(k*146.0)*1.49 + g(k*37.0)*0.44 + 0.096*g(k*10.0);
        ridge += g((k - 0.021 - 0.014*wav)*192.0)*0.51 + g((k + 0.046)*120.0)*0.11;
        color = mix(color, refVal*3.0 + ribbons*0.019, weight*g(k*10.0)*0.69);
        color += ribbons*(bright + 0.028)*ridge*weight;
    }
    color += trails(p, progress*2.75, 0.88, 0.58)*0.80;
    color += trails(rot(p, 0.82), progress*2.23, 0.55, 0.49)*tint*0.39;
    color += vec3f(0.45, 0.74, 1.0)*(0.074*g(r*9.0) + 0.36*g(r*37.0));
    let exitGlow = smoothstep(20.9, 22.99, t);
    color += vec3f(0.76, 0.86, 1.0)*exitGlow*exitGlow*(0.045 + 10.0*g(r/(0.02 + 0.21*pow(exitGlow, 6.0))));
    return color;
}

@fragment
fn drawSky(@builtin(position) f: vec4f) -> @location(0) vec4f {
    let uv = screenPlane((f.xy + shot.info.zw)/shot.info.xy, shot);
    let rd = ray(uv, shot);
    let t = shot.time.x;
    var bg = vec3f(0.0);
    if (t < 5.0 || (windfilmPanorama && t < 23.0)) {
        bg = cosmos(tex1, rd);
    }
    if (t < 5.0) {
        let sat = normalize(vec3f(-1.31, 0.003, -1.0));
        let sun = normalize(vec3f(0.71, 0.30, -0.64));
        bg += star(rd, vec3f(0.094, 0.054, -1.0), 0.009, vec3f(1.0, 0.57, 0.19), 1.52);
        bg = planet(bg, rd, sat*3.89, normalize(vec3f(-0.19, 1.0, 0.57)), sun, false, t, tex0);
    } else if (t < 15.0) {
        if (!windfilmPanorama) {
            bg = portal(rd, t, tex1, tex0);
        } else if (rd.z < -0.01) {
            bg = mix(bg, portal(rd, t, tex1, tex0), smoothstep(0.01, 0.3, -rd.z));
        }
        if (t < 10.0) {
            bg = planet(bg, rd, normalize(vec3f(-1.31, 0.003, -1.0))*3.89, normalize(vec3f(-0.19, 1.0, 0.57)), normalize(vec3f(0.71, 0.30, -0.64)), false, t, tex0);
        }
    } else if (t < 23.0) {
        if (windfilmPanorama) {
            // Project the entire tunnel once, fading to stars near the rear pole.
            if (rd.z < 0.96) {
                let plane = 2.0*rd.xy/(1.0-rd.z);
                bg = mix(throat(plane, t, tex1, tex0), bg, smoothstep(0.52, 0.96, rd.z));
            }
        } else {
            bg = throat(uv, t, tex1, tex0);
        }
    } else {
        var d2 = vec3f(rot(rd.xy, -0.75), rd.z);
        {
            let pair = rot(d2.xz, -1.13);
            d2.x = pair.x;
            d2.z = pair.y;
        };
        bg = cosmos(tex1, d2);
        bg += star(rd, vec3f(-0.298, 0.116, -1.0), 0.022, vec3f(1.0, 0.52, 0.145), 1.25);
        bg += star(rd, vec3f(-0.166, 0.167, -1.0), 0.0102, vec3f(0.56, 0.77, 1.0), 0.95);
        bg += star(rd, vec3f(-0.093, 0.087, -1.0), 0.0078, vec3f(1.0, 0.32, 0.105), 0.86);
        bg = planet(bg, rd, vec3f(1.39, 0.46, -3.9), normalize(vec3f(-0.28, 0.96, 0.24)), normalize(vec3f(-0.79, 0.115, -0.30)), true, t, tex0);
    }
    return vec4f(bg, 1.0);
}
