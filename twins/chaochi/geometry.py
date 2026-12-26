"""One geometry and camera manifest for WindWorld and glTF."""
import json
import lzma
from pathlib import Path
import struct
import subprocess
import sys

from renderer.build import build_release
from .geo import resource

HERE = Path(__file__).resolve().parent
BUILD = HERE.parents[1] / 'build' / 'chaochi'

# From the WGS 84 positions in stations.json, transformed by PROJ to EPSG:2326.
# Columns 1–2 guard against mismatching a refreshed registry and the cached map.
# Heading is an art direction for the local pier, not a survey of the apparatus.
ANCHORS = {
    'qby':     (114.213333, 22.291111,   8025.0693,   7088.1243, -0.43),
    'sp':      (113.894444, 22.220278, -24851.2141,  14905.0546,  3.01),
    'tsim':    (114.014167, 22.487222, -12475.5455, -14636.9866, -0.65),
    'tai_miu': (114.288611, 22.269722,  15784.2343,   9452.8123,  2.40),
    'tai_po':  (114.183889, 22.442500,   4990.0753,  -9675.5486, -0.69),
    'tai_o':   (113.865556, 22.255000, -27821.7478,  11054.2868, -2.44),
    'wag':     (114.302778, 22.183056,  17252.3505,  19048.5028,  0.80),
}
OVERVIEW = dict(eye=[-5350, 22300, 47150], target=[-5350, 0, 5200], fov=49)


def registry(data):
    stations = json.loads((data / 'stations.json').read_text('utf-8'))
    if sorted(s['id'] for s in stations) != sorted(ANCHORS):
        raise ValueError('请核对七站清单及投影坐标')
    for s in stations:
        lon, lat, x, z, yaw = ANCHORS[s['id']]
        if (s['lon'], s['lat']) != (lon, lat):
            raise ValueError('请重新投影测站 ' + s['id'])
        s.update(x=x, z=z, yaw=yaw)
    return stations


def manifest(meshes, stations):
    cameras = json.loads((meshes / 'cameras.json').read_text('utf-8'))
    doc = dict(stations=[dict(s, **cameras[s['id']]) for s in stations], overview=OVERVIEW)
    (meshes / 'scene.json').write_text(json.dumps(doc, ensure_ascii=False, indent=2), 'utf-8')
    return doc


def relief(data, width, encode):
    """Reversible median edge prediction on the byte DEM, in raster order."""
    out = bytearray(len(data))
    ref = data if encode else out
    for i, v in enumerate(data):
        a = ref[i-1] if i % width else 0
        b = ref[i-width] if i >= width else 0
        c = ref[i-width-1] if i >= width and i % width else 0
        p = min(max(a, b), max(min(a, b), a+b-c))
        if encode:
            d = (v-p+128) % 256 - 128
            out[i] = (d << 1) ^ (d >> 7)
        else:
            out[i] = (p+((v >> 1) ^ -(v & 1))) & 255
    return out


def write_map(meshes, stations, packed):
    content = bytearray(lzma.decompress(packed))
    magic, nx, nz, cell, count = struct.unpack_from('<4s4i', content)
    start = 20 + nx*nz
    if (magic != b'CC03' or not 35 <= cell <= 125 or min(nx, nz) < 2 or
            not 0 <= count <= 100000 or start + count*8 + 401*176 != len(content)):
        raise ValueError('地图数据头或长度异常')
    content[20:start] = relief(content[20:start], nx, False)
    blocks = content[start:start+8*count]
    for i in range(8):
        content[start+i:start+8*count:8] = blocks[i*count:(i+1)*count]
    x = z = 0
    for offset in range(start, start+8*count, 8):
        dx, dz = struct.unpack_from('<HH', content, offset)
        x, z = (x+dx) & 65535, (z+dz) & 65535
        struct.pack_into('<HH', content, offset, x, z)
    content[:4] = b'CC01'
    (meshes / 'map.bin').write_bytes(content)
    rows = [f"{s['id']} {s['x']} {s['z']} {s['yaw']}" for s in stations]
    (meshes / 'anchors.txt').write_text('\n'.join(rows), encoding='ascii')


def generate(build=BUILD, *, geo=None, offline=False):
    stations = registry(HERE / 'data')
    payload = resource.load(geo, offline=offline)
    native, meshes = build / 'native', build / 'meshes'
    meshes.mkdir(parents=True, exist_ok=True)
    write_map(meshes, stations, payload)
    build_release(HERE / 'scene', native)
    exe = native / 'bin' / ('chaochi.exe' if sys.platform == 'win32' else 'chaochi')
    subprocess.run([exe, *(s['id'] for s in stations)], cwd=meshes, check=True)
    return meshes, manifest(meshes, stations)
