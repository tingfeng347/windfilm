@fragment
fn grade(@builtin(position) f: vec4f) -> @location(0) vec4f {
    return toneMap(f);
}

@fragment
fn gradeDeep(@builtin(position) f: vec4f) -> @location(0) vec4u {
    return vec4u(round(saturate(toneMap(f)) * 65535.0));
}
