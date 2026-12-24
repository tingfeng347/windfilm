// Per-face vignettes make cube boundaries visible in the stitched image.
fn lensRadiusSquared(lens: vec2f) -> f32 {
    return select(dot(lens, lens), 0.0, windfilmPanorama);
}

fn filmGrain(grain: f32) -> f32 {
    return grain * select(1.0, 0.35, windfilmPanorama);
}

@fragment
fn grade(@builtin(position) f: vec4f) -> @location(0) vec4f {
    return toneMap(f);
}

@fragment
fn gradeDeep(@builtin(position) f: vec4f) -> @location(0) vec4u {
    return vec4u(round(saturate(toneMap(f)) * 65535.0));
}
