const ice: vec3f = vec3f(0.143, 0.711, 1.17);
const rayRed: vec3f = vec3f(1.23, 0.042, 0.021);
const sodium: vec3f = vec3f(1.51, 0.762, 0.25);
fn metalSky(r: vec3f) -> vec3f {
    var line = ice*(0.64*g(9.0*r.x + 5.0)*smoothstep(-0.25, 0.18, r.y) + 1.41*g(28.0*r.z - 4.0));
    line += rayRed*(1.14*g(14.0*r.x - 8.0) + 0.14*g(r.z*4.0 + 1.0));
    line += sodium*(1.31*g(27.0*r.y - 1.0)*g(r.x*2.0 + 1.62) + 0.19*g(10.0*r.x - 1.0)*g(3.0*r.y - 2.0));
    line += vec3f(0.56, 0.79, 1.0)*(0.081 + 0.31*smoothstep(0.52, 1.0, r.y) + 3.1*g(42.0*r.x + 8.0)*g(9.0*r.y - 6.0));
    return line;
}

fn metalProp(v: Out, N: vec3f, V: vec3f, m: i32, tone: f32, s: Shot, noise: texture_2d<f32>) -> vec3f {
    if (m == GUIDE) {
        return vec3f(0.19, 0.91, 1.52)*tone;
    }
    if (m == BEACON) {
        return sodium*vec3f(4.92, 2.9, 1.69);
    }
    let r = reflect(-V, N);
    let emit = metalSky(r);
    let f = pow(saturate(1.0 - dot(N, V)), 3.0);
    var c = emit*(0.64 + 0.76*f);
    if (m == AMBER) {
        c = (c + 0.034)*vec3f(1.31, 0.67, 0.25);
    }
    if (m == CARBON || m == CABLE) {
        c = c*0.1 + vec3f(0.002, 0.004, 0.008);
    }
    if (m == ENAMEL) {
        c = c*(0.13 + 0.48*f) + vec3f(0.048, 0.006, 0.004);
    }
    if (m == LACQUER) {
        c = c*(0.18 + 0.48*f) + rayRed*0.273;
    }
    return tone*c;
}
