"""Use the WindWorld Tint bridge with a dedicated twin-only cache."""
import gzip
import json
from pathlib import Path
import re
import subprocess

from web import glsl

SHADERS = Path(__file__).resolve().parent / 'shaders'


def source():
    names = 'core', 'materials', 'water', 'glass'
    return '\n'.join((SHADERS / (name+'.wgsl')).read_text('utf8') for name in names)


def stages(wgsl, binary=None, refresh=False):
    entries = set(re.findall(r'@(?:vertex|fragment)\s+fn\s+(\w+)', wgsl))
    filename = glsl.bundle_name(wgsl, entries, {1})
    path = SHADERS / filename
    if path.is_file() and not refresh:
        with gzip.open(path, 'rt', encoding='utf8') as f:
            shaders = json.load(f)
        if set(shaders) != entries:
            raise ValueError('潮尺预编译着色器入口不匹配')
        return shaders
    binary = binary or glsl.compiler()
    if not binary:
        raise RuntimeError('缺少匹配的潮尺着色器，请将 WINDFILM_TINT 指向支持 GLSL 的 Tint')
    try:
        result = glsl.shaders(binary, wgsl, entries, {1})
    except subprocess.CalledProcessError as e:
        raise ValueError(e.stderr) from e
    if refresh:
        payload = json.dumps(result, sort_keys=True, separators=(',', ':')).encode()
        path.write_bytes(gzip.compress(payload, mtime=0))
        print(path)
    return result


if __name__ == '__main__':
    stages(source(), refresh=True)
