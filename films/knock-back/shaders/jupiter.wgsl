// A gnomonic plate of the cloud deck, evaluated once and filtered over the lens footprint.
const jCenter: vec3f = vec3f(-0.375, 0.084, -1.0);
const jRadius: f32 = 0.302;
fn nJ() -> vec3f {
    return normalize(jCenter);
}

fn rJ() -> vec3f {
    return normalize(cross(nJ(), vec3f(0.0, 1.0, 0.0)));
}

fn uJ() -> vec3f {
    return cross(rJ(), nJ());
}

fn eddy(p: vec2f, o: vec2f, r: vec2f, s: f32) -> vec2f {
    let d = (p - o)/r;
    return o + r*rot(d, s*exp(-dot(d, d)));
}

fn ammonia(n: texture_2d<f32>, a: vec3f) -> vec3f {
    let p = vec2f(atan2(a.x, max(0.0001, a.z)), asin(clamp(a.y, -1.0, 1.0)));
    var u = p;
    u.y += 0.005*sin(3.6*u.x + 22.0*u.y) + 0.005*sin(9.0*u.x - 7.0*u.y);
    let large = fBm(n, u*vec2f(5.0, 13.0), 6, 0.57);
    u += 0.023*large.xy;
    let whereVal = vec2f(0.549, -0.24);
    let eye = (u - whereVal)/vec2f(0.151, 0.081);
    let radius = length(eye);
    // Rotate broad zones around a standing anticyclone and its smaller satellites.
    u = eddy(u, whereVal, vec2f(0.23, 0.117), -4.22);
    u = eddy(u, vec2f(0.086, 0.194), vec2f(0.113, 0.056), 4.7);
    u = eddy(u, vec2f(0.764, 0.29), vec2f(0.135, 0.055), -5.3);
    u = eddy(u, vec2f(-0.24, -0.201), vec2f(0.185, 0.071), -4.8);
    u = eddy(u, vec2f(0.059, -0.36), vec2f(0.087, 0.045), 3.74);
    u = eddy(u, vec2f(0.991, -0.138), vec2f(0.115, 0.066), -3.6);
    u = eddy(u, vec2f(-0.392, 0.51), vec2f(0.174, 0.102), 3.9);
    for (var j: i32 = 0; j < 3; j++) {
        let d = 7.6*exp2(f32(j));
        let x = u*vec2f(d*0.75, d*1.74);
        let id = floor(x);
        let rr = tex(n, id + f32(17*j)).xy;
        let v = x - id - 0.5;
        u += (rot(v, (rr.x - 0.5)*9.8*exp(-dot(v, v)*12.0)*smoothstep(0.2, 0.8, rr.y)) - v)/vec2f(d*0.75, d*1.74);
    }
    let flow = fBm(n, u*vec2f(11.0, 27.0), 7, 0.57);
    let silk = fBm(n, u*vec2f(37.0, 134.0) + flow.xy*3.26 + large.xy*2.7, 6, 0.668);
    let lat = u.y + flow.x*0.028 + silk.x*0.0093;
    let stripe = fBm(n, vec2f(lat*86.0, u.x*0.34 + 41.0 + silk.y*0.077), 7, 0.708);
    let ag = abs(lat);
    var belts = smoothstep(0.085, 0.151, ag)*fall(0.249, 0.313, ag);
    belts += 0.52*g((ag - 0.409)*29.0) + 0.46*g((ag - 0.552)*31.0) + 0.216*g((ag - 0.682)*36.0);
    let ochre = saturate(0.04 + 0.68*belts + 0.45*stripe.x + 0.23*flow.z + 0.42*silk.x + 0.69*smoothstep(0.63, 1.52, ag));
    var col = mix(vec3f(1.0, 0.898, 0.736), vec3f(0.457, 0.236, 0.132), ochre);
    col = mix(col, vec3f(0.288, 0.327, 0.356), saturate(0.51*g((lat + 0.032)*39.0) + 0.84*smoothstep(0.72, 1.25, ag) + 0.24*stripe.y + 0.24*silk.z));
    let grs = radius + 0.045*silk.x + 0.037*flow.z;
    col = mix(col, vec3f(1.0, 0.84, 0.68), 0.62*g((grs - 1.085)*9.4));
    col = mix(col, vec3f(0.719, 0.291, 0.145)*(0.891 + 0.154*sin(17.0*grs + 3.0*flow.y) + 0.14*silk.z), 0.94*fall(0.79, 1.03, grs));
    var c = 1.0 + 0.27*stripe.y + 0.19*silk.z + 0.105*flow.y;
    c += 0.14*fBm(n, p*vec2f(196.0, 458.0) + silk.xy*2.54, 4, 0.72).z;
    return col*c;
}

@fragment
fn gasGiant(@builtin(position) pos: vec4f) -> @location(0) vec4f {
    let uv = (pos.xy/3072.0 - 0.5)*vec2f(2.0, -2.0);
    let view = normalize(nJ() + 0.42*(uv.x*rJ() + uv.y*uJ()));
    let d = view*dot(view, nJ()) - nJ();
    let r = length(d)/jRadius;
    if (r > 1.13) {
        return vec4f(0.0);
    }
    let radial = normalize(d);
    let nrm = normalize(d - view*(sqrt(saturate(1.0 - r*r))*jRadius));
    let relative = rot(vec2f(dot(nrm, rJ()), dot(nrm, uJ())), -0.183);
    let surf = ammonia(tex0, normalize(vec3f(relative, -dot(nrm, nJ()))));
    let mu = dot(nrm, shot.light.xyz);
    let v = saturate(-dot(nrm, view));
    let sun = max(0.0, mu)*smoothstep(-0.033, 0.21, mu);
    let phase = 0.59*pow(sun, 0.82) + 0.411*sun/max(0.06, v + sun);
    let rim = pow(1.0 - v, 2.82);
    let scatter = vec3f(0.235, 0.429, 0.615);
    var col = surf*phase*vec3f(0.594, 0.542, 0.48)*(0.46 + 0.54*pow(v, 0.45));
    col += vec3f(0.0016, 0.00235, 0.0047)*(0.41 + 0.59*surf);
    col += scatter*(rim*0.24 + 0.009)*smoothstep(-0.22, 0.61, mu);
    let edge = fall(0.9995, 1.0005, r);
    let side = saturate(dot(radial, shot.light.xyz));
    let haze = (0.21*exp(-abs(r - 1.0)*329.0) + 0.022*exp(-abs(r - 1.0)*81.0))*vec3f(0.58, 0.728, 1.0);
    return vec4f(col*edge + haze*(0.05 + side), edge);
}

fn planetField(rd: vec3f, atlas: texture_2d<f32>, lod: f32) -> vec3f {
    let uv = vec2f(dot(rd, rJ()), -dot(rd, uJ()))/(max(0.001, dot(rd, nJ()))*0.84) + 0.5;
    if (any(abs(uv - 0.5) > vec2f(0.5)) || dot(rd, nJ()) < 0.0) {
        return vec3f(0.0);
    }
    return textureSampleLevel(atlas, mipClamp, uv, lod).xyz;
}

fn sky(rd: vec3f, s: Shot, atlas: texture_2d<f32>, n: texture_2d<f32>) -> vec3f {
    let px = 2.0*s.eye.w/s.info.x;
    var col = vec3f(0.00031, 0.00057, 0.00114);
    if (rd.z < -0.2) {
        let a = rd.xy/max(0.1, -rd.z);
        for (var i: i32 = 0; i < 2; i++) {
            let b = a*f32((select(81, 222, (i != 0))));
            let j = tex(n, floor(b) + f32(173*i) + 57.0);
            let r = fract(b) - 0.17 - 0.66*j.xy;
            if (j.w > 0.979) {
                let size = 0.032/sqrt(max(0.04, 1.02 - j.z))*(select(0.34, 1.0, (i != 0)));
                let rad = sqrt(sq(size) + sq(px*f32((select(43, 122, (i != 0))))));
                let flux = exp(-dot(r, r)/sq(rad))*sq(size/rad);
                col += mix(vec3f(0.52, 0.73, 1.0), vec3f(1.0, 0.871, 0.71), j.y)*flux*(select(1.32, 0.46, (i != 0)));
            }
        }
    }
    let uv = vec2f(dot(rd, rJ()), -dot(rd, uJ()))/(max(0.001, dot(rd, nJ()))*0.84) + 0.5;
    if (all(abs(uv - 0.5) < vec2f(0.5)) && dot(rd, nJ()) > 0.0) {
        let j = textureSampleLevel(atlas, mipClamp, uv, max(0.0, log2(px*3340.0) - 0.36));
        col = col*(1.0 - j.w) + j.rgb;
    }
    let sun = length(rd - s.light.xyz);
    return col + vec3f(1.0, 0.958, 0.838)*(0.015*g(sun/0.19) + 1.6*g(sun/0.018) + 412.0*g(sun/0.0018));
}
