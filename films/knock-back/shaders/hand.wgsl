// A slow extension of the wrist, then an isolated flexion of digit II.
// The skin, papillae, vessels and embedded light organs use this same field.
fn indexWeight(p: vec3f) -> f32 {
    let z = p.z - (0.123*p.x + 0.09);
    return smoothstep(-4.51, -3.17, z)*fall(2.96, 5.11, z)*fall(14.0, 21.0, p.x);
}

fn loadIndex(s: Shot) -> f32 {
    let load = s.knock.z*smoothstep(26.83, 27.92, s.time.x);
    let strength = 0.836 + 0.244*smoothstep(f32(OCEAN_CALL + GAP_ONE), f32(OCEAN_CALL + GAP_ONE + 6), s.time.y);
    return load*strength;
}

fn reach(p: vec3f, s: Shot) -> vec3f {
    let t = s.time.x;
    let arrive = s.pulse.x;
    let w = indexWeight(p);
    let curl = loadIndex(s);
    let knuckle = fall(3.51, 21.67, p.x);
    let d = 1.0 - arrive;
    var q = p;
    let extension = smoothstep(24.61, 27.74, t + 0.02*p.z);
    let lower = 1.0 - extension;
    q.z *= 1.0 - 0.21*lower*knuckle;
    q.x += knuckle*lower*(2.4 + 0.21*abs(p.z));
    q.y -= knuckle*lower*(7.3 + 0.19*abs(p.z));
    // The fingertip makes a shallow arc, preserving arc length to first order.
    let arc = 0.514*curl*w;
    let hit = rot(vec2f(q.x - 13.8, q.y + 2.3), arc);
    {
        let pair = hit + vec2f(13.8, -2.3);
        q.x = pair.x;
        q.y = pair.y;
    };
    q.x += 0.91*curl*w*knuckle;
    q.z += 0.66*curl*w*knuckle;
    q.y -= 17.0*d*d + 4.7*d + 1.1*lower + 0.059*max(0.0, p.x - 34.0);
    q.x += 8.61*d;
    q.z += 2.73*d;
    q.y += d*1.47*sin(0.087*p.x + 1.18*t + 0.072*p.z);
    q.y += 0.061*(1.0 - w)*sin(0.123*p.x + 0.873*t - 0.194*p.z);
    q.y = -0.227 - 0.12*log(1.0 + exp(min(80.0, -(q.y + 0.227)/0.12))) + min(0.0, q.y + 9.827);
    return q;
}

fn handSurface(f: Out, s: Shot, n: texture_2d<f32>) -> vec4f {
    let p = f.pos;
    let l = f.local;
    let V = normalize(s.eye.xyz - p);
    let N = normalize(f.nrm);
    let t = s.time.x;
    let w = indexWeight(l);
    let nv = abs(dot(V, N));
    let tissue = vfBm(n, l*0.849, 5);
    let tissue2 = vfBm(n, l*2.477 + tissue*0.49, 3);
    let striations = vfBm(n, l*vec3f(0.231, 0.426, 1.739) + tissue*0.276, 4);
    let fine = sq(saturate(0.56 + 1.2*tissue2.z));
    let caustic = g(tissue.y*32.0) + 0.46*g((striations.z + tissue.x*0.091)*53.0);
    let phase = 0.53*l.x + 2.1*t + 0.349*l.z + 0.63*tissue.z + 0.171*l.y;
    let pulsation = 0.18 + 0.82*pow(0.5 + 0.5*cos(phase), 3.11);
    let aqua = vec3f(0.016, 0.379, 1.247);
    let cyan = vec3f(0.042, 0.932, 1.693);
    let quartz = vec3f(0.59, 1.27, 1.39);
    let indigo = vec3f(0.018, 0.061, 0.412);
    var color: vec3f = vec3f(0.0);
    var amplitude = f.prop.y;
    let falloff = exp(0.109*p.y);
    let m = i32(f.prop.x);
    if (m == PALM) {
        let rim = pow(1.0 - saturate(nv + 0.086*striations.z), 3.19);
        let striae = g(32.0*striations.y);
        let net = g((fract(1.2*l.z + 0.283*l.y + 0.066*l.x + striations.x*0.614 + sin(l.x*0.33)*0.32) - 0.5)*14.33);
        let caustic2 = g((tissue.y + 0.11*tissue2.z)*26.0);
        let clear = 1.0 - 0.51*smoothstep(0.23, 0.92, -N.y);
        let dots = pow(saturate(tissue2.x*2.0 + 0.27), 7.1);
        let silk = 0.091*striae + 0.079*net + 0.091*caustic2 + 0.04*fine;
        color = indigo*(0.193 + 0.116*striations.y + 0.142*fine) + aqua*(0.071 + 0.071*tissue.x + silk);
        color += cyan*(rim*0.513 + 0.106*caustic*rim + 0.14*dots + 0.053*caustic*pulsation);
        color += quartz*(0.31*pow(rim, 2.0) + 0.15*rim*net)*pulsation;
        color *= clear*(0.73 + 0.39*pulsation);
    } else if (m == VESSEL) {
        let u = saturate(0.5 + 0.5*cos(phase*1.117 + 0.271*l.y + 0.5*f.uv.y));
        color = mix(aqua, quartz, sq(u)*0.71)*(0.174 + 1.04*pow(u, 4.7))*(0.61 + 0.74*fine);
    } else if (m == PORE) {
        color = mix(cyan, quartz, pulsation)*(0.127 + 0.82*pulsation);
    } else if (m == PAPILLA) {
        color = mix(aqua, cyan, pulsation)*(0.173 + 0.293*pulsation);
    } else if (m == PAD) {
        color = aqua*(0.117 + 0.214*tissue.z + 0.14*caustic) + cyan*0.092*pulsation;
    }
    let arrival = smoothstep(23.71, 26.57, t);
    let below = smoothstep(24.6, 27.7, t);
    let stroke = s.knock.w*w;
    amplitude *= arrival*falloff*(0.73 + 0.28*below);
    let luminous = fall(0.34, 2.79, -p.y);
    color += cyan*((0.16 + 0.033*caustic)*luminous + 0.25*stroke*fall(2.0, 7.0, l.x));
    color *= 1.0 + w*(0.084 + 0.77*stroke);
    return vec4f(max(vec3f(0.0), color*amplitude), 0.0);
}

fn handLight(p: vec2f, uv: vec2f, s: Shot, n: texture_2d<f32>, gel: vec3f, spread: vec3f, mist: vec3f, halo: vec3f, facets: f32) -> vec3f {
    let t = s.time.x;
    let ft = s.time.y;
    let blue = vec3f(0.018, 0.611, 1.648);
    let frost = vec3f(0.477, 1.165, 1.51);
    let tissue = fBm(n, p*0.53, 4, 0.57);
    let dist = s.pulse.x;
    var c = mix(mist, gel, 0.09 + 0.84*dist) + 0.294*spread + 0.229*mist + 0.177*halo;
    c *= 0.642 + 0.169*facets + 0.138*tissue.y;
    let r = length(p - s.contact.xz);
    let water = smoothstep(26.57, 27.72, t)*(0.54 + 0.42*loadIndex(s));
    var energy: f32 = 0.0;
    for (var i: i32 = 0; i < 2; i++) {
        let age = ft - f32(OCEAN_CALL + (select(0, GAP_ONE, (i != 0))));
        if (age >= 0.0) {
            let k = age*0.741;
            let d = r + 0.18*tissue.x;
            let wave = exp(-0.128*age);
            let ripple = g((d - k)*2.81) + 0.48*g((d - k + 0.98)*3.62);
            c += wave*(blue*(0.38*facets + 0.216)*ripple + frost*0.075*g((d - k)*1.28));
            energy += exp(-age*0.29);
        }
    }
    c += frost*energy*(0.728 + 0.61*facets)*g(r*0.598);
    c += blue*energy*(0.224 + 0.34*facets)*g(r*0.184);
    c += blue*(0.11 + 0.193*facets)*water*g(r*0.49)*sq(1.0 - loadIndex(s));
    return c;
}
