// Measure the animated fingertip against the glove's contact point in every frame.
@group(0) @binding(26) var<storage, read> timeline: array<Shot>;
@group(0) @binding(27) var<storage, read> pads: array<vec3f>;
@group(0) @binding(28) var<storage, read_write> distances: array<f32>;

@compute @workgroup_size(64)
fn probe(@builtin(global_invocation_id) i: vec3u) {
    let count = arrayLength(&pads);
    if (i.x >= count) { return; }
    let frame = timeline[i.y];
    distances[i.y*count+i.x] = distance(reach(pads[i.x], frame), frame.contact.xyz);
}
