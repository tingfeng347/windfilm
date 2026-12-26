"""Build optional WebGL 2 shaders from the same WGSL used by the WebGPU renderer."""
import gzip
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess as sp
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]


def compiler():
    name = 'tint.exe' if os.name == 'nt' else 'tint'
    bundled = ROOT / 'build/native/_deps/windfilm_dawn-src/bin' / name
    binary = Path(os.environ.get('WINDFILM_TINT', bundled))
    if not binary.is_file():
        return None
    try:
        help_text = sp.check_output([binary, '--help'], stderr=sp.STDOUT, timeout=10)
    except sp.CalledProcessError as exc:
        # Some Tint builds print the full help but return 1 without an input file.
        if exc.returncode != 1:
            return None
        help_text = exc.output or b''
    except (OSError, sp.SubprocessError):
        return None
    # Windows SDKs can ship Tint without the GLSL writer.
    return binary if re.search(rb'--format[^\r\n]*\bglsl\b', help_text) else None


def bundle_name(source, entries, storage_slots):
    # Bump the version when changing the WebGL translation or binding contract.
    key = json.dumps([1, source, sorted(entries), sorted(storage_slots)], separators=(',', ':'))
    return hashlib.sha256(key.encode()).hexdigest() + '.json.gz'


def storage_textures(source, bindings, slots):
    """WebGL 2 has texture fetches instead of read-only storage buffers.

    A texel holds 16 bytes. Preserve vec3f padding and the bit pattern of
    integer fields, even when that pattern would represent a floating NaN.
    """
    storage = r'var<storage,\s*read>\s+(\w+)\s*:\s*array<(\w+)>\s*;'
    for declaration in list(re.finditer(storage, source)):
        name, element = declaration.groups()
        if bindings.get(name) not in slots:
            # Compute-only resources have no draw bindings in the browser.
            continue
        body = ''
        if element in ('vec3f', 'vec4f'):
            fields = [element]
        else:
            struct = re.search(r'struct\s+' + element + r'\s*\{([^}]+)\}', source)
            body = re.sub(r'//[^\n]*|/\*.*?\*/', '', struct[1], flags=re.S) if struct else ''
            fields = re.findall(r':\s*(\w+)', body)
        packed = fields == ['vec4f', 'vec2f', 'u32', 'u32'] and not re.search(r'@(align|size)\s*\(', body)
        if not packed and (not fields or set(fields) - {'vec3f', 'vec4f'}):
            raise ValueError(f'WebGL 2 不支持存储数组 {name} 的布局 {element}')
        load = f'wfRead_{name}'
        source = re.sub(r'\b' + name + r'\[([^\[\]]+)\]', rf'{load}(u32(\1))', source)
        if packed:
            source = source.replace(declaration[0], f"""var {name}: texture_2d<u32>;
fn {load}Texel(i: u32) -> vec4u {{
    let w = textureDimensions({name}).x;
    return textureLoad({name}, vec2u(i % w, i / w), 0);
}}
fn {load}(i: u32) -> {element} {{
    let a = {load}Texel(2u * i);
    let b = {load}Texel(2u * i + 1u);
    return {element}(bitcast<vec4f>(a), bitcast<vec2f>(b.xy), b.z, b.w);
}}""")
            continue
        columns = []
        for index, field in enumerate(fields):
            item = f'{load}Texel(base + {index}u)'
            columns.append(item + '.xyz' if field == 'vec3f' else item)
        value = columns[0] if element in ('vec3f', 'vec4f') else f"{element}({', '.join(columns)})"
        source = source.replace(declaration[0], f"""var {name}: texture_2d<f32>;
fn {load}Texel(i: u32) -> vec4f {{
    let w = textureDimensions({name}).x;
    return textureLoad({name}, vec2u(i % w, i / w), 0);
}}
fn {load}(i: u32) -> {element} {{
    let base = i * {len(fields)}u;
    return {value};
}}""")
    return source


def es300(glsl, bindings):
    """Adapt Tint's ES 3.1 stage interface to GLSL ES 3.0 and WebGL binding APIs."""
    glsl = glsl[glsl.index('#version 310 es') + len('#version 310 es'):]
    glsl = re.sub(r'layout\(binding = \d+, std140\)', 'layout(std140)', glsl)
    glsl = re.sub(r'layout\(location = \d+\) ((?:flat )?(?:in|out) \w+ tint_interstage_)', r'\1', glsl)
    # WindFilm draws always start at instance 0 and use the full [0,1] depth range.
    glsl = re.sub(r'layout\(location = 0\) uniform uint tint_immediates\[\d+\];', '', glsl)
    glsl = glsl.replace('uintBitsToFloat(tint_immediates[0u])', '0.0')
    glsl = glsl.replace('uintBitsToFloat(tint_immediates[1u])', '1.0')
    glsl = glsl.replace('tint_immediates[0u]', '0u')
    if 'tint_immediates[' in glsl or 'std430' in glsl:
        raise ValueError('WebGL 2 无法绑定此着色器的缓冲区或内置参数')
    header = """#version 300 es
precision highp float;
precision highp int;
int mix(int a, int b, bool chooseB) { return chooseB ? b : a; }
uint mix(uint a, uint b, bool chooseB) { return chooseB ? b : a; }
"""
    blocks = {}
    for symbol, name in re.findall(r'uniform ([vf]_(\w+)_block_ubo) \{', glsl):
        blocks[symbol] = bindings[name]
    # Tint combines each texture and sampler into a single GLSL uniform.
    textures = {}
    for sampler_type, symbol, pair in re.findall(r'uniform highp (u?sampler\w+) ([vf]_(\w+));', glsl):
        if pair in bindings:
            textures[symbol] = [bindings[pair], None]
            if sampler_type == 'usampler2D':
                textures[symbol].append('uint')
        else:
            (texture, sampler), = [(a, b) for a in bindings for b in bindings if pair == a + '_' + b]
            textures[symbol] = [bindings[texture], bindings[sampler]]
    return dict(code=header + glsl, blocks=blocks, textures=textures)


def shaders(binary, source, entries, storage_slots):
    name = bundle_name(source, entries, storage_slots)
    if binary is None:
        if os.environ.get('WINDFILM_WRITE_GLSL') == '1':
            raise RuntimeError('生成预编译着色器需要支持 GLSL 的 Tint，请检查 WINDFILM_TINT')
        bundle = ROOT / 'web/shaders' / name
        if not bundle.is_file():
            raise ValueError('无匹配的预编译着色器，请将 WINDFILM_TINT 指向支持 GLSL 的 Tint')
        with gzip.open(bundle, 'rt', encoding='utf8') as file:
            stages = json.load(file)
        if not isinstance(stages, dict) or set(stages) != entries:
            raise ValueError('预编译着色器入口不匹配')
        return stages
    bindings = {name: int(slot) for slot, name in re.findall(
        r'@binding\((\d+)\)\s+var(?:<[^>]+>)?\s+(\w+)\s*:', source)}
    result = {}
    with TemporaryDirectory() as folder:
        path = Path(folder) / 'scene.wgsl'
        path.write_text(storage_textures(source, bindings, storage_slots), encoding='utf8')
        for entry in sorted(entries):
            # WebGL supplies bounds checks. Skip Dawn-specific metadata uniforms.
            glsl = sp.check_output([binary, '--format', 'glsl', '--entry-point', entry,
                                    '--disable-robustness', 'true', path], encoding='utf8', stderr=sp.PIPE)
            result[entry] = es300(glsl, bindings)
    if os.environ.get('WINDFILM_WRITE_GLSL') == '1':
        target = ROOT / 'build/shaders' / name
        target.parent.mkdir(parents=True, exist_ok=True)
        payload = json.dumps(result, sort_keys=True, separators=(',', ':')).encode()
        target.write_bytes(gzip.compress(payload, mtime=0))
    return result
