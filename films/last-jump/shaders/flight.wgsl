struct Flight { position: vec4f, angles: vec4f }
@group(0) @binding(27) var<uniform> flight: Flight;

@fragment fn horizon(@builtin(position) f: vec4f) -> @location(0) vec4f {
    let plane = screenPlane((f.xy + shot.info.zw) / shot.info.xy, shot);
    let local = ray(plane, shot);
    let yz = rot(local.yz, flight.angles.y);
    let xz = rot(vec2f(local.x, yz.y), flight.angles.x);
    let d = vec3f(xz.x, yz.x, xz.y);
    let t = flight.position.w;
    if t >= 15. && t < 23. { return vec4f(throat(plane,t,tex1,tex0),1); }
    let offset = flight.position.xyz;
    var bg = cosmos(tex1,d,0.);
    if t >= 23. {
        bg += star(d,vec3f(-.298,.116,-1),.022,vec3f(1,.52,.145),1.25);
        bg += star(d,vec3f(-.166,.167,-1),.0102,vec3f(.56,.77,1),.95);
        bg += star(d,vec3f(-.093,.087,-1),.0078,vec3f(1,.32,.105),.86);
        bg = planet(bg,d,vec3f(1.39,.46,-3.9)-offset,normalize(vec3f(-.28,.96,.24)),normalize(vec3f(-.79,.115,-.30)),true,t,tex0);
    } else {
        let gate = vec3f(0,-.18,-3.0)-offset;
        let axis = normalize(gate);
        let right = normalize(cross(axis,vec3f(0,1,0)));
        let rel = vec3f(dot(d,right),dot(d,cross(right,axis)),-dot(axis,d));
        if rel.z < -.1 {
            let lens = vec3f(rel.xy*clamp(length(gate)/2.7,.22,3.),rel.z);
            let mask = smoothstep(.1,.6,-rel.z);
            bg = mix(bg,portal(lens,t,tex1,tex0),mask);
        }
        if t<13.5 {
            bg = planet(bg,d,vec3f(-3.1,-.18,-2.65)-offset,normalize(vec3f(-.19,1,.57)),normalize(vec3f(.71,.30,-.64)),false,t,tex0);
        }
    }
    return vec4f(bg,1);
}
