diagnostic(off, derivative_uniformity);

// Frame textures can be reused at different slots in different stages.
@group(0) @binding(4) var linearClamp: sampler;
@group(0) @binding(5) var linearRepeat: sampler;
@group(0) @binding(6) var compareDepth: sampler_comparison;
@group(0) @binding(7) var mipClamp: sampler;
@group(0) @binding(8) var tex0: texture_2d<f32>;
@group(0) @binding(9) var tex1: texture_2d<f32>;
@group(0) @binding(10) var tex2: texture_2d<f32>;
@group(0) @binding(11) var tex3: texture_2d<f32>;
@group(0) @binding(12) var tex4: texture_2d<f32>;
@group(0) @binding(13) var tex5: texture_2d<f32>;
@group(0) @binding(14) var tex6: texture_2d<f32>;
@group(0) @binding(17) var mipRepeat: sampler;
@group(0) @binding(18) var glowPyramid: texture_2d<f32>;
@group(0) @binding(21) var depth1: texture_depth_2d;
@group(0) @binding(22) var depth2: texture_depth_2d;
@group(0) @binding(23) var depth3: texture_depth_2d;
@group(0) @binding(25) var ambientDepth: texture_depth_2d_array;

const pi: f32 = 3.14159265359;
const tau: f32 = 6.28318530718;

@vertex
fn screen(@builtin(vertex_index) i: u32) -> @builtin(position) vec4f {
    let corners = array(vec2f(-1, -1), vec2f(3, -1), vec2f(-1, 3));
    return vec4f(corners[i], 0.9999999, 1.0);
}

fn rot(p: vec2f, angle: f32) -> vec2f {
    let c = cos(angle);
    let s = sin(angle);
    return vec2f(c*p.x - s*p.y, s*p.x + c*p.y);
}

@fragment
fn mipmap(@builtin(position) pos: vec4f) -> @location(0) vec4f {
    let uv = pos.xy / max(vec2f(1), floor(vec2f(textureDimensions(tex0)) * 0.5));
    return textureSampleLevel(tex0, linearClamp, uv, 0.0);
}

// Nine taps per level, using the previous render target as input.
@fragment
fn downsample(@builtin(position) pos: vec4f) -> @location(0) vec4f {
    let dimensions = vec2f(textureDimensions(tex0));
    let delta = 1.0 / dimensions;
    let p = pos.xy / max(vec2f(1), floor(dimensions * 0.5));
    var color = textureSample(tex0, linearClamp, p).rgb * 0.25;
    for (var i = 0u; i < 4u; i++) {
        let offset = vec2f(select(-1.0, 1.0, (i & 1u) != 0u),
                           select(-1.0, 1.0, (i & 2u) != 0u)) * delta;
        color += textureSample(tex0, linearClamp, p + offset).rgb * 0.125;
        color += textureSample(tex0, linearClamp, p + offset * 2.0).rgb * 0.0625;
    }
    return vec4f(color, 1);
}

fn sampleGlow(index: i32, uv: vec2f) -> vec4f {
    return textureSampleLevel(glowPyramid, linearClamp, uv, f32(index));
}

fn film(rgb: vec3f) -> vec3f {
    let c = max(rgb, vec3f(0));
    let y = c*(2.51*c + 0.03)/(c*(2.43*c + 0.59) + 0.14);
    return pow(saturate(y), vec3f(0.4545));
}

// Depth32Float does not expose a filtering sampler on every WebGPU adapter.
// Reconstruct the original clamped bilinear lookup explicitly.
fn linearDepth(uv: vec2f) -> f32 {
    let size = vec2i(textureDimensions(depth1));
    let p = clamp(uv * vec2f(size) - 0.5, vec2f(0), vec2f(size - 1));
    let lo = vec2i(p);
    let hi = min(lo + 1, size - 1);
    let t = fract(p);
    let top = mix(textureLoad(depth1, lo, 0),
                  textureLoad(depth1, vec2i(hi.x, lo.y), 0), t.x);
    let bottom = mix(textureLoad(depth1, vec2i(lo.x, hi.y), 0),
                     textureLoad(depth1, hi, 0), t.x);
    return mix(top, bottom, t.y);
}
