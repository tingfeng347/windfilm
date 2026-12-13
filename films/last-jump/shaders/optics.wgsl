// Sample contact shadow in the view plane. Depth is stored as 1 - near/Z.
@fragment
fn composite(@builtin(position) f: vec4f) -> @location(0) vec4f {
    let tc = f.xy/shot.info.xy;
    let p = screenPlane(tc, shot);
    let z = textureLoad(depth1, vec2u(f.xy), 0);
    let D = 0.3/max(0.000001, 1.0 - z);
    var color = textureLoad(tex0, vec2u(f.xy), 0).xyz;
    let t = shot.time.x;
    if (D < 470.0) {
        var occ: f32 = 0.0;
        var dir = rot(vec2f(1.0, 0.0), hash21(f.xy)*tau);
        let scale = clamp(0.89/(D*shot.eye.w), 0.0025, 0.023);
        for (var i: i32 = 1; i <= 16; i++) {
            let uv = tc + dir*vec2f(1.0, 1.0/shot.right.w)*scale*(f32(i)/16.0);
            let dist = 0.3/max(1.0e-6, 1.0 - linearDepth(uv));
            let sep = (D - dist)/(0.20 + 0.017*D);
            occ += smoothstep(0.02, 0.52, sep)*(1.0 - smoothstep(1.15, 3.5, sep));
            dir = rot(dir, 2.39996323);
        }
        color *= pow(1.0 - 0.81*occ/16.0, 1.8);
    }
    if (t >= 10.0) {
        for (var i: i32 = 0; i < 3; i++) {
            let port = vec3f(engineXY(i), 50.1);
            let d = length(port - shot.eye.xyz);
            let nozzle = projectV(port - shot.eye.xyz, shot);
            let r = 3.4/d;
            let offset = (p - nozzle)/r;
            let intensity = burn(t, i)*smoothstep(-0.15, 0.25, (shot.eye.z-port.z)/d);
            var jet = projectV(port + vec3f(0.0, 0.0, min(20.0, d*0.42)) - shot.eye.xyz, shot) - nozzle;
            jet /= r;
            let travel = dot(offset, jet)/max(0.0001, dot(jet, jet));
            let along = clamp(travel, 0.0, 1.0);
            let w = length(offset - along*jet);
            let blue = vec3f(0.094, 0.42, 1.28);
            let plume = exp(-w*w*1.24)*exp(-along*3.5);
            let flame = blue*(plume*0.65 + 0.066*g(length(offset)*0.58));
            let streak = exp(-abs(offset.x)*0.28)*(0.11*g(offset.y*22.0) + 0.018*g(offset.y*4.8));
            color += intensity*(flame + blue*streak);
        }
    }
    if (shot.time.z > 0.5) {
        color = mix(textureLoad(tex2, vec2u(f.xy), 0).rgb, color, 1.0/(shot.time.z + 1.0));
    }
    return vec4f(color, 1.0);
}

fn toneMap(f: vec4f) -> vec4f {
    let t = shot.time.x;
    let uv = f.xy/shot.info.xy;
    let lens = uv - 0.5;
    let radial = select(dot(lens, lens), 0.0, windfilmPanorama);
    let ca = lens*(0.00182*radial);
    var c = textureSample(tex0, linearClamp, uv).rgb;
    c.r = textureSample(tex0, linearClamp, uv + ca).r;
    c.b = textureSample(tex0, linearClamp, uv - ca).b;
    var halo: vec3f = vec3f(0.0);
    for (var i: i32 = 0; i < 7; i++) {
        let spread = sampleGlow(i, uv).rgb;
        halo += spread*(0.049 + 0.011*f32(i));
    }
    c += halo*0.39;
    c *= 1.0 - 0.76*radial;
    // Expose the exit and match the arrival in a single lens flash.
    let flare = g((t - 22.984)*8.0)*3.7 + g((t - 14.983)*9.8)*1.42;
    c += flare*vec3f(0.79, 0.888, 1.0);
    c = film(c*0.97);
    c = (c - 0.028)*1.029;
    let grain = (hash21(f.xy + fract(t)*371.0) - 0.5)*(0.017 + 0.012*c.g);
    return vec4f(saturate(c + grain*select(1.0, 0.35, windfilmPanorama)), 1.0);
}
