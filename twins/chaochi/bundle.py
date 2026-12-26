"""Self-contained twin. Geometry, fonts, historical records and shaders stay local."""
import base64
from concurrent.futures import ThreadPoolExecutor
import gzip
import hashlib
import json
from pathlib import Path
import shutil
import struct
import zlib
import tempfile

from . import geometry, shaders

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
DATA = HERE / 'data'
WEB = HERE / 'web'
OUT = ROOT / 'out' / 'chaochi'


def read(path):
    return path.read_text('utf-8')


def archives():
    records = json.loads(read(DATA / 'archive.json'))
    if len(records) != 7:
        raise ValueError('缺少历史档案')
    for record in records:
        raw = (DATA / record['file']).read_bytes()
        if hashlib.sha256(raw).hexdigest() != record['sha256']:
            raise ValueError('原始档案校验失败 ' + record['file'])
        record['raw'] = raw.decode('utf8')
    return records


def scene_data(meshes):
    shader = shaders.source()
    scene = json.loads(read(meshes / 'scene.json'))
    scene.update(tiles=json.loads(read(meshes / 'tiles.json')),
                 shader=shader, stages=shaders.stages(shader), history=archives(),
                 sources=json.loads(read(DATA / 'sources.json')),
                 geography=json.loads(read(HERE / 'geo/sources.json')))
    return scene


def script_value(scene):
    return json.dumps(scene, ensure_ascii=False, allow_nan=False, separators=(',', ':')).replace('<', r'\u003c')


def pack_mesh(path):
    raw = path.read_bytes()
    payload = base64.b64encode(gzip.compress(raw, compresslevel=6, mtime=0)).decode('ascii')
    return f'<script type="application/octet-stream" id="mesh-{path.stem}">{payload}</script>'


def relief(meshes):
    """Small transparent hillshade directly on the survey grid for the non-GPU view."""
    raw = (meshes / 'map.bin').read_bytes()
    _, width, height, cell, _ = struct.unpack_from('<4s4i', raw)
    h = raw[20:20+width*height]
    pixels = bytearray()
    for j in range(height):
        pixels.append(0)
        for i in range(width):
            k = j*width+i
            if not h[k]:
                pixels.append(0)
                continue
            slope = h[k+int(i+1<width)]-h[k-int(i>0)] + h[k+width*int(j+1<height)]-h[k-width*int(j>0)]
            pixels.append(min(255, max(1, 68 + h[k]//3 + slope*2)))

    def chunk(tag, data):
        return struct.pack('>I', len(data)) + tag + data + struct.pack('>I', zlib.crc32(tag+data))

    palette = bytes(v for i in range(256) for v in (i*3//4+38, i*2//3+80, i//2+90))
    payload = (b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>2I5B', width, height, 8, 3, 0, 0, 0))
               + chunk(b'PLTE', palette) + chunk(b'tRNS', b'\0')
               + chunk(b'IDAT', zlib.compress(pixels, 7)) + chunk(b'IEND', b''))
    image = base64.b64encode(payload).decode('ascii')
    return (f'<img id="relief" alt="香港测站分布，正北向上" width="{width}" height="{height}" '
            f'data-cell="{cell}" src="data:image/png;base64,{image}">')


def resources(meshes, scene):
    ids = [s['id'] for s in scene['stations']]
    names = ['region', 'staff', 'blank', *ids, *(s+'-afloat' for s in ids)]
    with ThreadPoolExecutor(max_workers=3) as pool:
        packed = '\n'.join(pool.map(pack_mesh, (meshes / (name+'.mesh') for name in names)))
    return packed + '\n<script id="scene-data" type="application/json">' + script_value(scene) + '</script>'


def engine():
    sources = [HERE / 'observations.js', HERE / 'sync.js', ROOT / 'web/webgpu.js']
    # A retired WebGL context may emit an asynchronous lost event. Bind its
    # failure callback to this instance so it cannot take down the new one.
    legacy = ('function legacy(canvas, fail, stages){\n' + read(ROOT / 'web/webgl.js') +
              '\nreturn webGL(stages)\n}')
    scripts = [read(WEB / (name+'.js')) for name in ('renderer', 'camera', 'preferences', 'charts')]
    return '\n;\n'.join([*map(read, sources), legacy, *scripts])


def write(meshes, out=OUT):
    scene = scene_data(meshes)
    css = '\n'.join(read(WEB / name) for name in ('style.css', 'preferences.css', 'charts.css'))
    js = '\n;\n'.join([engine(), read(WEB / 'dock.js'), read(WEB / 'markers.js'), read(WEB / 'panel.js'), read(WEB / 'app.js')])
    doc = read(WEB / 'index.html').replace('/*STYLES*/', css).replace('/*CODE*/', js)
    doc = doc.replace('<!--RELIEF-->', relief(meshes))
    page = doc.replace('<!--RESOURCES-->', resources(meshes, scene))
    if page.count('<!--CHAOCHI_SERVICE-->') != 1:
        raise ValueError('联网标记丢失')
    out.mkdir(parents=True, exist_ok=True)
    target = out / 'index.html'
    with tempfile.TemporaryDirectory(dir=out) as tmp:
        staged = Path(tmp) / target.name
        staged.write_bytes(page.encode('utf-8'))
        (out / 'data').mkdir(exist_ok=True)
        shutil.copyfile(DATA / 'stations.json', out / 'data/stations.json')
        for name in ('server.py', 'NETWORK.md', '使用说明.md'):
            shutil.copyfile(HERE / name, out / name)
        launcher = '联网观测.cmd'
        (out / launcher).write_bytes(read(HERE / launcher).replace('\n', '\r\n').encode('ascii'))
        staged.replace(target)
    print(f'{target} ({target.stat().st_size/1e6:.1f} MB)')
    return target


def build(exchange=False, *, geo=None, offline=False):
    meshes, _ = geometry.generate(geo=geo, offline=offline)
    target = write(meshes)
    if exchange:
        from .exchange import export
        print(export(meshes, DATA, OUT / 'exchange'))
    return target
