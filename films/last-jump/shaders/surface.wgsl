struct Point {
    p: vec4f,
    n: vec4f,
}

struct Out {
    @builtin(position) clip: vec4f,
    @location(0) pos: vec3f,
    @location(1) nrm: vec3f,
    @location(2) @interpolate(flat) matVal: vec2f,
}

fn lightSpace(p: vec3f, s: Shot) -> vec3f {
    return vec3f(dot(p, s.lx.xyz), dot(p, s.ly.xyz), -dot(p, s.light.xyz)*0.5)/56.0 + vec3f(0.0, 0.0, 0.5);
}

@vertex
fn shadow(@builtin(vertex_index) id: u32) -> @builtin(position) vec4f {
    return vec4f(lightSpace(vertices[id].p.xyz, shot), 1.0);
}

@vertex
fn model(@builtin(vertex_index) id: u32, @builtin(instance_index) instance: u32) -> Out {
    var a = vertices[id];
    var p = a.p.xyz;
    if (a.p.w >= 20.0) {
        let b = placements[instance];
        let yaw = 0.32*sign(b.x);
        {
            let pair = rot(p.xz, yaw);
            p.x = pair.x;
            p.z = pair.y;
        };
        {
            let pair = rot(a.n.xz, yaw);
            a.n.x = pair.x;
            a.n.z = pair.y;
        };
        p = b.xyz + p*b.w;
    }
    return projectShip(p,a.n.xyz,vec2f(a.p.w,a.n.w));
}

fn projectShip(p: vec3f, normal: vec3f, materialInfo: vec2f) -> Out {
    let delta = p - shot.eye.xyz;
    let z = dot(delta, shot.ahead.xyz);
    var pos = vec2f(dot(delta, shot.right.xyz), dot(delta, shot.up.xyz))/(shot.eye.w*vec2f(1.0, shot.right.w));
    pos -= shot.info.zw*vec2f(2.0, -2.0)*z/shot.info.xy;
    return Out(vec4f(pos, z - 0.3, z), p, normal, materialInfo);
}

// Each box uses four vec4 columns from windfilm::Instance.

fn boxPoint(local: vec3f, base: u32) -> vec3f {
    return placements[base].xyz + placements[base+1u].xyz*local.x +
        placements[base+2u].xyz*local.y + placements[base+3u].xyz*local.z;
}
@vertex fn boxShadow(@builtin(vertex_index) i:u32,@builtin(instance_index) j:u32) -> @builtin(position) vec4f {
    let p=vec3f(vec3u(i,i>>1u,i>>2u)&vec3u(1u))-.5;
    return vec4f(lightSpace(boxPoint(p,j*4u),shot),1.);
}
@group(0) @binding(28) var<storage, read> panelOffsets: array<vec4f>;

@vertex fn boxModel(@builtin(vertex_index) i:u32,@builtin(instance_index) j:u32) -> Out {
    let v=vertices[i];
    let offsets=panelOffsets[j/4u];
    let base=4u*(j+u32(offsets[j%4u]));
    let p=boxPoint(v.p.xyz,base);
    let n=normalize(placements[base+1u].xyz*v.n.x+placements[base+2u].xyz*v.n.y+placements[base+3u].xyz*v.n.z);
    return projectShip(p,n,vec2f(placements[base].w,placements[base+1u].w*v.n.w));
}

fn occlusion(p: vec3f, N: vec3f, s: Shot, map: texture_depth_2d) -> f32 {
    let v = lightSpace(p + N*0.027, s);
    let uv = v.xy*vec2f(0.5, -0.5) + 0.5;
    let d = v.z - 0.00013;
    var result: f32 = 0.0;
    for (var j: i32 = 0; j < 4; j++) {
        let offset = vec2f(f32((j & 1)), f32((j >> 1))) - 0.5;
        result += textureSampleCompareLevel(map, compareDepth, uv + offset*0.000233, d);
    }
    return result*0.25;
}

fn turbine(id: i32, p: vec3f, t: f32, n: texture_2d<f32>) -> vec3f {
    let dp = p.xy - engineXY(id - 10);
    let r = length(dp)/3.4;
    let a = atan2(dp.y, dp.x);
    let power = burn(t, id - 10);
    let flicker = 0.91 + 0.09*sin(t*82.0 + f32(id)*13.0);
    let grate = 0.29 + 0.71*smoothstep(0.3, 0.6, fract(a*18.0/pi));
    let core = g(r*2.93)*6.65;
    let rim = g((r - 0.83)*45.0)*6.0 + g((r - 0.7)*43.0)*1.8 + g((r - 0.95)*104.0)*2.0;
    let turbulence = val(n, dp*8.0 + t*2.0);
    let azimuth = atan2(dp.y, dp.x);
    let vanes = 0.5 + 0.5*cos(54.0*azimuth + r*6.0);
    let ribs = smoothstep(0.45, 0.52, r)*(0.1 + 0.9*sq(vanes));
    let scale = g((r - 0.44)*32.0) + g((r - 0.62)*45.0) + g((r - 0.915)*81.0);
    let pilot = g(r*6.0)*(0.37 + 0.055*sin(t*3.0));
    let fuel = vec3f(0.055, 0.34, 1.0)*(0.68 + grate*rim*0.71 + turbulence*0.24)*(0.5 + 0.5*g(r*1.4)) + vec3f(0.62, 0.83, 1.0)*core;
    var idle = vec3f(0.015, 0.084, 0.15)*(0.047 + grate*rim*0.45) + vec3f(0.013, 0.018, 0.023)*turbulence;
    idle += vec3f(0.022, 0.064, 0.129)*(scale*0.56 + ribs*0.42 + pilot);
    idle += vec3f(0.13, 0.105, 0.096)*pow(vanes, 4.0)*g((r - 0.59)*14.0);
    return mix(idle, fuel*power*flicker*1.33, smoothstep(0.025, 0.16, power));
}

fn microSpec(N: vec3f, L: vec3f, eye: vec3f, alpha: f32) -> f32 {
    let H = normalize(L + eye);
    let ndh = saturate(dot(N, H));
    let ndl = saturate(dot(N, L));
    let ndv = saturate(dot(N, eye));
    let a2 = alpha*alpha;
    let den = sq(ndh)*(a2 - 1.0) + 1.0;
    let f = 0.12 + 0.88*pow(1.0 - saturate(dot(H, eye)), 5.0);
    return min(3.0, a2*f/(4.0*sq(den)*(ndv + 0.19)))*smoothstep(0.0, 0.15, ndl);
}

@fragment
fn material(v: Out) -> @location(0) vec4f {
    let p = v.pos;
    let N = normalize(v.nrm);
    let m = i32(v.matVal.x);
    let tone = v.matVal.y;
    let t = shot.time.x;
    let V = normalize(shot.eye.xyz - p);
    let L = shot.light.xyz;
    let ndl = saturate(dot(N, L));
    let rim = pow(1.0 - abs(dot(N, V)), 3.0);
    let cold = vec3f(0.34, 0.60, 1.0);
    let gold = vec3f(1.0, 0.625, 0.297);
    let inside = t >= 15.0 && t < 23.0;
    if (m >= 20) {
        let dist = length(p - shot.eye.xyz);
        let haze = 1.0 - exp(-dist*0.00088);
        let armor = vec2f(atan2(p.z, p.x)*18.0, p.y*0.91);
        let filaments = sq(sin(armor.y*1.29 + armor.x));
        var color = (select(vec3f(0.146, 0.069, 0.022), vec3f(0.029, 0.045, 0.057), m == 20))*(0.19 + 1.8*ndl) + gold*rim*0.37;
        color *= 0.58 + 0.42*filaments;
        color += gold*0.72*microSpec(N, L, V, 0.20);
        if (m == 22) {
            let reaction = g((t - 27.6 + (p.z - 125.0)*0.00072)*3.4);
            color = vec3f(2.8, 1.15, 0.19)*tone*(0.66 + 0.94*reaction);
        }
        return vec4f(mix(color, vec3f(0.011, 0.022, 0.036), haze), 1.0);
    }
    if (m == 9 && abs(p.z - 42.35) < 0.02) {
        let q = abs(p.xy) - (select(vec2f(5.0, 4.89), vec2f(6.48, 3.85), p.y > 0.0));
        let r = length(q)/0.86;
        let grid = 0.52 + 0.48*cos(21.0*atan2(q.y, q.x));
        var e = vec3f(0.057, 0.42, 1.09)*(0.069 + g(r*2.89)*1.26 + g((r - 0.79)*23.0)*(0.27 + grid) + 0.086*grid);
        return vec4f(e, 1.0);
    }
    if (m >= 6 && m <= 9) {
        var e = select(select(select(vec3f(0.025, 0.58, 1.53), vec3f(7.0, 0.027, 0.012), m == 8), vec3f(3.05, 1.25, 0.24), m == 7), vec3f(1.37, 1.79, 2.13), m == 6);
        if (m == 8) {
            e *= 0.08 + 1.72*pow(saturate(cos(t*4.1 + p.z*0.072)), 24.0);
        }
        return vec4f(e*tone, 1.0);
    }
    if (m >= 10 && m <= 12) {
        return vec4f(turbine(m, p, t, tex0), 1.0);
    }
    var base = select(select(select(select(select(select(select(vec3f(0.63, 0.68, 0.76), vec3f(0.65, 0.108, 0.022), m == 13), vec3f(0.043, 0.064, 0.087), m == 5), vec3f(0.46, 0.249, 0.086), m == 4), vec3f(0.021, 0.028, 0.036), m == 3), vec3f(0.091, 0.11, 0.124), m == 2), vec3f(0.264, 0.286, 0.302), m == 1), vec3f(0.70, 0.732, 0.745), m == 0);
    // Triplanar plate tessellation, paint mottling and seam deposits.
    let na = abs(N);
    let uv = select(select(p.yz, p.xz, na.y > na.x), p.xy, na.z > max(na.x, na.y));
    var cells = uv*vec2f(1.25, 0.75);
    cells.y += floor(cells.x)*0.361;
    let f = abs(fract(cells) - 0.5);
    let seam = max(f.x, f.y);
    let fp = length(fwidth(uv));
    let visibility = 1.0 - smoothstep(0.025, 0.15, fp);
    let coarse = hash21(floor(cells));
    let details = val(tex0, uv*39.0);
    let wash = val(tex0, uv*3.4);
    let gap = smoothstep(0.477 - 0.16*fp, 0.499, seam);
    let reverse = smoothstep(0.46, 0.472, seam)*(1.0 - gap);
    let plate = (0.84 + 0.22*coarse + 0.21*(wash - 0.5) + 0.14*(details - 0.5))*(1.0 - 0.65*gap + 0.12*reverse);
    base *= tone*mix(0.94, plate, 0.16 + 0.84*visibility);
    let rough = (select(select(0.203, 0.28, m == 0), 0.126, m == 14 || m == 4)) + 0.096*(coarse - 0.5);
    var shade: f32 = 0.0;
    if (ndl > 0.0) { shade = occlusion(p, N, shot, depth2); }
    var ambient = mix(vec3f(0.009, 0.015, 0.026), vec3f(0.102, 0.146, 0.21), 0.5 + 0.5*N.y);
    var key = vec3f(1.85, 1.28, 0.74);
    if (t >= 23.0) {
        key = vec3f(2.03, 1.33, 0.57);
        ambient *= vec3f(0.81, 1.24, 1.16);
    }
    if (inside) {
        key = mix(vec3f(0.37, 1.28, 3.0), vec3f(2.21, 0.87, 0.36), 0.5 + 0.5*sin(t*2.5));
        ambient *= 1.24;
    }
    let bounce = normalize(vec3f(-0.74, 0.5, 0.6));
    let back = saturate(dot(N, bounce));
    let reflection = reflect(-V, N);
    let env = pow(saturate(dot(reflection, bounce)), 13.0);
    var ambientSum: f32 = 0.0;
    var total: f32 = 0.0;
    let offset = p + N*0.068;
    for (var j: i32 = 0; j < 12; j++) {
        let probe = axes[j*3].xyz;
        let weight = saturate(dot(probe, N));
        if (weight == 0.0) { continue; }
        let tc = 0.5 + vec2f(dot(offset, axes[j*3 + 1].xyz), -dot(offset, axes[j*3 + 2].xyz))/112.0;
        let brightness = textureSampleCompareLevel(ambientDepth, compareDepth, tc, j, 0.49968 - dot(probe, offset)/112.0);
        ambientSum += brightness*weight;
        total += weight;
    }
    let ambientVisibility = 0.065 + 0.935*pow(saturate(ambientSum/total), 1.51);
    var color = base*((ambient + cold*back*0.05)*ambientVisibility + ndl*key*shade);
    color += key*shade*microSpec(N, L, V, rough);
    color += cold*ambientVisibility*(rim*(0.029 + 0.093*saturate(N.y)) + 0.136*env)*(select(1.0, 0.28, m == 3));
    if (t < 5.0) {
        color += ambientVisibility*gold*pow(saturate(dot(reflection, normalize(vec3f(-0.86, 0.11, -1.0)))), 12.0)*0.38;
    }
    if (inside) {
        color += ambientVisibility*mix(cold, gold, 0.5 + 0.5*sin(11.0*reflection.y + t*3.7))*(0.054 + 0.23*rim)*(0.6 + 0.4*sin(reflection.x*8.0 + t*8.0));
    }
    if (p.z > 28.0) {
        for (var i: i32 = 0; i < 3; i++) {
            let q = vec3f(engineXY(i), 52.2) - p;
            let l = length(q);
            color += vec3f(0.081, 0.44, 1.4)*burn(t, i)*max(0.052, dot(q/l, N))*12.0/(l*l + 4.0);
        }
    }
    return vec4f(max(color, vec3f(0.0)), 1.0);
}
