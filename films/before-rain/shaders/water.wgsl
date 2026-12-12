// Stopped meteorological time. Integral of a smooth decrease in fall speed.
fn rainClock(t: f32) -> f32 {
    let u = saturate((t - 6.13)/1.32);
    return min(6.13, t) + 1.32*(u - u*u*u + 0.5*u*u*u*u);
}

@fragment
fn copyBase(@builtin(position) f: vec4f) -> @location(0) vec4f {
    return textureLoad(tex0, vec2u(f.xy), 0);
}

fn dropOptics(xy: vec2f, tc: vec2f, scale: f32, src: texture_2d<f32>) -> vec3f {
    let rr = dot(xy, xy);
    let z = sqrt(saturate(1.0 - rr));
    let n = vec3f(xy, z);
    let refVal = reflect(vec3f(0.0, 0.0, -1.0), n);
    let h = metalSky(refVal);
    let bend = xy*vec2f(-0.5625, 1.0)*scale*(1.0 + 0.56*rr);
    var body = textureSample(src, linearClamp, tc + bend).rgb*vec3f(0.7, 0.91, 1.1);
    body.r = textureSample(src, linearClamp, tc + bend*1.015).r*0.74;
    let film = pow(1.0 - z, 2.0);
    var m = mix(body*0.78, h, 0.069 + 0.84*film);
    m += g((rr - 0.871)*17.0)*(0.29 + 0.71*abs(xy.x))*mix(ice, rayRed, smoothstep(-0.16, 0.23, xy.x))*0.6;
    m += ice*(1.72*g((xy.y - 0.69 + 0.34*sq(xy.x))*23.0)*g((xy.x + 0.29)*3.9) + 2.49*g((xy.x + 0.521)*14.0)*g((xy.y - 0.43)*7.4));
    m += sodium*4.65*g((xy.y - 0.57)*24.0)*g((xy.x + 0.39)*17.0);
    m += rayRed*2.65*g((xy.x - 0.72)*26.0)*g((xy.y + 0.26)*4.7);
    m += vec3f(0.53, 0.89, 1.33)*(0.38 + film)*g((xy.y + 0.713 - 0.58*sq(xy.x))*17.0)*g(xy.x*2.3);
    return m;
}

// Beading and radially travelling shock fronts on the tensioned plastic.
fn ripples(uv: vec2f, t: f32) -> vec4f {
    let cell = floor(uv);
    var p = fract(uv) - 0.5;
    let h = hash21(cell);
    let k = fract(h*97.37 + t*(0.88 + 1.37*h));
    p -= 0.31*(vec2f(fract(h*253.0), fract(h*13.71)) - 0.5);
    let r = length(p);
    let d = (r - 0.41*k);
    let wave = g(d*39.0)*sq(1.0 - k);
    let amp = 0.022 + 0.086*h*h;
    let bead = 1.0 - smoothstep(0.71, 1.0, r/amp);
    return vec4f(p/max(0.0001, r)*(bead*r/amp + wave*0.29), wave, bead);
}

@fragment
fn clearCoat(v: Out) -> @location(0) vec4f {
    var N = normalize(v.nrm);
    let V = normalize(shot.eye.xyz - v.pos);
    let tc = v.clip.xy/shot.info.xy;
    if (v.prop.x == f32(DRIP)) {
        let q = vec2f(dot(N, shot.right.xyz), dot(N, shot.up.xyz));
        var c = dropOptics(q, vec2f(0.5, 0.465), 0.378, tex2);
        c += sodium*(0.32*g((q.y - 0.89)*5.0) + 0.52*g((q.y + 0.57 - 0.38*sq(q.x))*19.0)*g((q.x - 0.25)*4.5));
        return vec4f(c, 1.0);
    }
    if (dot(N, V) < 0.0) {
        N = -N;
    }
    let t = rainClock(shot.time.x);
    let wet = 1.0 - smoothstep(13.8, 17.6, shot.time.x);
    let p = v.local.xz;
    let fine = textureSample(tex1, linearRepeat, p*0.46).xy - 0.5;
    let ripple = ripples(p*20.1, t) + ripples(p*43.9 + 16.19, t*0.87)*0.67;
    let dir = normalize(p + 1e-7);
    let flow = dir*vec2f(-1.0, 1.0)*0.002*sin(71.0*length(p) - t*3.0);
    let wrinkle = 0.038*sin(18.85*v.uv.x)*smoothstep(0.42, 1.0, v.uv.y);
    let dv = wet*(0.56*ripple.xy + fine*0.014) + flow + wrinkle*vec2f(-dir.y, dir.x);
    N = normalize(N + shot.lx.xyz*dv.x + shot.ly.xyz*dv.y);
    let r = reflect(-V, N);
    let f = 0.075 + 0.69*pow(1.0 - saturate(abs(dot(N, V))), 3.0);
    let shift = vec2f(dot(N, shot.right.xyz), -dot(N, shot.up.xyz));
    let u = tc + shift*vec2f(0.004, 0.0071) + 0.028*dv;
    var b = textureSample(tex0, linearClamp, u).xyz;
    var jitter = rot(vec2f(1.0, 0.0), tau*hash21(v.clip.xy + 9.0*shot.time.z));
    for (var j: i32 = 0; j < 7; j++) {
        let tap = jitter*sqrt((f32(j) + 0.5)/7.0)*vec2f(0.0034, 0.006)*(select(1.0, 4.0, shot.stage.x == f32(CLOSE)));
        b += textureSample(tex0, linearClamp, u + tap).rgb;
        jitter = rot(jitter, 2.39996323);
    }
    b *= 0.125;
    let a = metalSky(r);
    var c = mix(b*vec3f(0.71, 0.85, 0.89), a, f);
    c += vec3f(0.005, 0.015, 0.027) + wet*(0.36*ripple.z + 0.59*ripple.w)*(0.072*ice + 0.57*a);
    c += ice*(0.026 + 0.12*g((v.uv.y - 0.942)*22.0))*(0.45 + 0.55*cos(v.uv.x*tau));
    c += sodium*g((v.uv.y - 1.0)*23.0)*g(min(v.uv.x, 1.0 - v.uv.x)*31.0)*0.61;
    return vec4f(c, 1.0);
}

struct Rain {
    @builtin(position) clip: vec4f,
    @location(0) uv: vec2f,
    @location(1) @interpolate(flat) k: vec4f,
    @location(2) @interpolate(flat) tc: vec2f,
}

fn random4(i: u32) -> vec4f {
    var v = vec4u(i, i + 16345, i + 67976, i + 463628);
    v = ((v ^ ((v >> vec4u(16)))))*2246822519u;
    v = ((v ^ ((v >> vec4u(13)))))*3266489917u;
    return vec4f((v ^ ((v >> vec4u(16)))))*2.3283064365e-10;
}

@vertex
fn precip(@builtin(vertex_index) id: u32, @builtin(instance_index) i: u32) -> Rain {
    let h = random4(i);
    let j = random4(i + 466553);
    let t = shot.time.x;
    let clock = rainClock(t);
    let damp = 1.0 - smoothstep(6.13, 7.45, t);
    let v = random4(i + 91426);
    let a = max(0.0, t - 13.2);
    let rise = 0.163*a*a + 0.017*a*a*a + shot.field.w*(0.67 + 0.74*j.y);
    var rad = 0.00081 + 0.00266*sq(h.w);
    var P: vec3f;
    var stretch: f32 = 0.0;
    var alpha: f32 = 1.0;
    let shade = 0.26 + 1.41*j.w;
    var velocity = vec3f(0.0, 1.0, 0.0);
    var sphere = false;
    if (i < 54000) {
        // Fixed world cells are recycled only above the field of view.
        let speed = 6.8 + 3.89*h.w;
        let span = select(25.0, 9.0, i < 25000);
        var ctr = vec3f(0.0, 0.0, -3.0);
        let fly = smoothstep(16.62, 17.48, t);
        ctr = mix(ctr, vec3f(shot.umbrella.x, shot.umbrella.y - 4.0, shot.umbrella.z), fly);
        let drift = clock*0.121;
        {
            let pair = ctr.xz + (fract(h.xz + vec2f(0.32, -0.72)*drift/span) - 0.5)*span;
            P.x = pair.x;
            P.z = pair.y;
        };
        let y = fract(h.y + (rise - speed*clock)/9.0)*9.0;
        P.y = ctr.y + y;
        {
            let pair = P.xz + (vec2f(-0.046, 0.137)*y);
            P.x = pair.x;
            P.z = pair.y;
        };
        P.y += (1.0 - fly)*0.36*rise;
        let diff = P - shot.umbrella.xyz;
        let A = dot(diff, shot.light.xyz);
        let r2 = dot(diff, diff) - A*A;
        if ((r2 < 0.395) && (A < -0.795*r2) && (A > -0.95) && t < 15.5) {
            alpha = 0.0;
        }
        let dist = length(P - shot.eye.xyz);
        if (shot.stage.x == f32(CLOSE)) {
            alpha *= smoothstep(0.75, 1.35, dist);
        } else {
            alpha *= smoothstep(0.27, 0.63, dist);
        }
        alpha *= mix(1.0, smoothstep(0.1, 0.9, y)*(1.0 - smoothstep(8.0, 8.8, y)), fly);
        alpha *= 1.0 - smoothstep(6.0, 14.0, dist);
        stretch = 0.071*damp + min(0.15, 0.005*rise);
        velocity = vec3f(-0.046, 1.0, 0.137);
        rad *= 1.03 + 0.56*(1.0 - damp);
        if (fly > 0.0) {
            if (i % 5 != 0) {
                alpha *= 1.0 - fly;
            }
            stretch *= 1.0 - 0.38*fly;
            rad *= 1.0 - 0.12*fly;
            alpha *= (1.0 - 0.12*fly)*(1.0 - smoothstep(21.75, 23.73, t));
        }
    } else if (shot.stage.x == f32(CLOSE)) {
        if (i >= 54251) {
            alpha = 0.0;
        }
        let r = fract(h.y - clock*1.18);
        P = shot.origin.xyz + vec3f((h.x - 0.5)*0.74, -0.28 + r*0.45, j.z*0.72 + 0.046);
        P.x -= r*0.056;
        rad = 0.0009 + 0.00285*h.w*h.w;
        stretch = damp*0.007;
    } else if (i < 58400) {
        // Crown splashes and ballistic arcs leaving the film.
        let roof = i < 55700;
        let ph = fract(h.x + clock*(2.51 + j.x*3.48));
        let ang = h.z*tau;
        let offset = vec2f(sin(ang), cos(ang));
        if (roof) {
            let r = 0.62*sqrt(h.y);
            P = shot.umbrella.xyz + (shot.lx.xyz*offset.x + shot.ly.xyz*offset.y)*r - shot.light.xyz*(0.79*r*r);
            P += vec3f(v.x - 0.5, 0.0, v.z - 0.5)*(0.166*ph);
            P.y += ph*(1.0 - ph)*(0.093 + j.y*0.36);
        } else {
            P = vec3f((h.y - 0.5)*7.0, ph*(1.0 - ph)*(0.044 + j.y*0.26), (h.z - 0.5)*7.0 + shot.umbrella.z);
        }
        P.y += rise;
        stretch = 0.004*abs(1.0 - 2.0*ph)*damp;
        alpha = (1.0 - smoothstep(0.65, 1.0, ph))*(1.0 - smoothstep(13.28, 15.2, t));
        rad *= 0.78;
    } else {
        // Puddles first gather into beads; liquid stretches vertically before release.
        let r = 0.69 + pow(h.x, 1.31)*5.2;
        let theta = tau*h.z;
        let k = max(0.0, t - 13.17 - h.y*2.78);
        P = vec3f(sin(theta)*r, 0.0, cos(theta)*r);
        rad = 0.005 + 0.078*pow(v.x, 4.0);
        P.y = -rad + (0.137 + 0.147*j.w)*k*k + 0.028*k*k*k;
        {
            let pair = P.xz + (0.077*vec2f(sin(j.y*13.0 + k), cos(j.z*45.0 + k))*k);
            P.x = pair.x;
            P.z = pair.y;
        };
        P.y += shot.field.w*(0.76 + 0.69*v.y)*smoothstep(0.0, 0.9, k);
        stretch = rad*0.49*g((P.y - rad)/(0.52*rad));
        alpha = smoothstep(0.0, 0.46, k)*smoothstep(0.37, 0.71, length(P - shot.eye.xyz));
        sphere = true;
        alpha *= 1.0 - smoothstep(17.03, 18.91, t);
    }
    var pos = projectPos(P - shot.eye.xyz, shot);
    if (!sphere && pos.w < (select(0.59, 0.195, shot.stage.x == f32(CLOSE)))) {
        alpha = 0.0;
    }
    let tc = 0.5 + pos.xy/pos.w*vec2f(0.5, -0.5);
    let corner = vec2f(f32(select(-1, 1, (((id & 1)) != 0))), f32(select(-1, 1, (((id & 2)) != 0))));
    var along = vec2f(dot(shot.right.xyz, velocity), dot(shot.up.xyz, velocity));
    let size = length(along);
    along /= max(1e-5, size);
    let side = vec2f(along.y, -along.x);
    let len = rad + stretch*size;
    {
        let pair = pos.xy + ((side*corner.x*rad + along*corner.y*len)/(shot.eye.w*vec2f(1.0, shot.right.w)));
        pos.x = pair.x;
        pos.y = pair.y;
    };
    if (alpha < 0.001 || pos.w < 0.069 || P.y < -0.01) {
        pos = vec4f(2.0, 2.0, 0.0, 1.0);
    }
    return Rain(pos, corner, vec4f(alpha, select(rad, -rad, sphere), len/rad, shade), tc);
}

@fragment
fn rainPixel(v: Rain) -> @location(0) vec4f {
    let q = v.uv;
    var bg = textureLoad(tex0, vec2u(v.clip.xy), 0).rgb;
    if (shot.stage.x == f32(CLOSE) && v.k.z > 2.2) {
        bg = mix(bg, vec3f(0.043, 0.122, 0.148), 0.5);
    }
    if (v.k.y < 0.0) {
        if (dot(q, q) > 1.0) {
            discard;
        }
        let k = sin(34.0*v.tc.y + v.tc.x*47.0);
        var c = dropOptics(rot(q, k*0.33), v.tc, 0.168, tex0)*(0.91 + 0.18*k);
        return vec4f(mix(bg, c, v.k.x), 1.0);
    }
    let l = v.k.z;
    var ball = q;
    ball.y = sign(q.y)*max(0.0, 1.0 - l*(1.0 - abs(q.y)));
    if (dot(ball, ball) > 1.0) {
        discard;
    }
    let glow = v.k.w;
    let rgb = mix(vec3f(0.52, 0.89, 1.3), vec3f(1.6, 0.12, 0.081), smoothstep(1.14, 1.6, glow)*0.93);
    var c = bg;
    if (l < 1.81) {
        c = dropOptics(q, v.tc, 0.043, tex0);
        c += rgb*(0.2 + 0.87*pow(glow*0.6, 6.0))*(0.13 + 0.75*g((q.y - 0.38)*4.0));
    } else {
        let beam = 0.61*pow(1.0 - abs(q.x), 0.66)*(0.59 + 0.41*g(q.y*2.0));
        c = bg*0.91 + rgb*beam*glow*0.53;
    }
    return vec4f(mix(bg, c, v.k.x), 1.0);
}
