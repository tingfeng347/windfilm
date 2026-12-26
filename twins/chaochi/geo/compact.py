"""Regenerate the optional map derivative from fetch.py inputs (NumPy, pyproj).

Run from project root with python -m twins.chaochi.geo.compact. Published
builds use only the standard library and a separately versioned derivative.
"""
import gzip
from hashlib import sha256
from io import BytesIO
import json
import lzma
import math
from pathlib import Path
import struct
from zipfile import ZipFile

import numpy as np
from pyproj import Transformer

from ..geometry import ANCHORS, relief
from .fetch import CACHE

HERE = Path(__file__).parent
ORIGIN = 832000, 824000


def verify(source, expected):
    raw = (CACHE / source).read_bytes()
    if sha256(raw).hexdigest() != expected:
        raise ValueError(f'输入已变更，请先确认新来源与坐标再更新 sources.json，文件 {source}')
    return raw


def terrain(raw, interval):
    with ZipFile(BytesIO(raw)) as archive:
        with archive.open('Whole_HK_DTM_5m.asc') as f:
            header = dict((k.lower(), float(v)) for k, v in
                          (f.readline().decode('ascii').split() for _ in range(6)))
            if header != dict(ncols=12751, nrows=9601, xllcorner=799997.5, yllcorner=799997.5,
                              cellsize=5, nodata_value=-9999):
                raise ValueError('地形网格或坐标有变化')
            heights = np.array([np.fromstring(line, dtype=np.int16, sep=' ')
                                for i, line in enumerate(f) if i % interval == 0])
            grid = heights[:, ::interval].astype('float32')
    # Y = (sample / 8)^2 m. The wet side of the cartographic boundary
    # includes nonpositive cells. This derivative is not bathymetry.
    return np.rint(np.sqrt(np.clip(grid, 0, 1000))*8).astype('uint8')


def block(feature):
    a = feature['attributes']
    if a['TopHeight'] is None or a['BaseHeight'] is None:
        return
    h = a['TopHeight']-a['BaseHeight']
    if not 5 < h < 1000:
        return
    pts = max(feature['geometry']['rings'], key=len)
    edges = [(x1-x, y1-y) for (x, y), (x1, y1) in zip(pts, pts[1:])]
    dx, dy = max(edges, key=lambda pair: math.hypot(*pair))
    if not dx and not dy:
        return
    angle = round(math.atan2(dy, dx)*256/math.pi) % 256
    u, v = math.cos(angle*math.pi/256), math.sin(angle*math.pi/256)
    # Orient to the longest edge and shrink to an area-preserving rectangle.
    r = [(x-ORIGIN[0], y-ORIGIN[1]) for x, y in pts]
    east = [u*x+v*y for x, y in r]
    north = [u*y-v*x for x, y in r]
    cx, cy = (max(east)+min(east))*.5, (max(north)+min(north))*.5
    x, z = u*cx-v*cy, -v*cx-u*cy
    width, depth = max(east)-min(east), max(north)-min(north)
    area = abs(sum(x*y1-y*x1 for (x, y), (x1, y1) in zip(r, r[1:])))*.5
    if min(width, depth)<2 or area<35 or max(abs(x), abs(z))>32760:
        return
    if any(math.hypot(x-ax, z-az) < 110 for _, _, ax, az, _ in ANCHORS.values()):
        return
    shrink = min(1, math.sqrt(area/(width*depth)))
    def pack(d):
        return max(1, min(255, round(math.sqrt(d)*8)))
    return (h*math.sqrt(area), round(x), round(z), angle,
            pack(width*shrink), pack(depth*shrink), pack(h))


def skyline(pages, maximum):
    blocks = []
    for page, digest in enumerate(pages):
        features = json.loads(verify(f'buildings-{page:03}.json', digest))['features']
        blocks.extend(b for b in map(block, features) if b is not None)
    blocks = sorted(blocks, reverse=True)[:maximum]
    # Cluster by 2 km tiles for frustum culling and delta-friendly compression.
    blocks.sort(key=lambda r: (r[2]//2000, r[1]//2000, r[3], r[2], r[1]))
    return b''.join(struct.pack('<hh4B', *row[1:]) for row in blocks)


def horizon(tiles):
    """Coarser, far side of Deep Bay. Only the surrounding hills are needed."""
    scenes = [np.frombuffer(gzip.decompress(verify(t['name'], t['sha256'])), dtype='>i2')
              .reshape((3601, 3601))[:, :-1] for t in tiles]
    heights = np.hstack(scenes)
    z, x = np.mgrid[-64000:-7999:320, -64000:64001:320]
    lon, lat = Transformer.from_crs(2326, 4326, always_xy=True).transform(832000+x, 824000-z)
    cols = np.rint((lon-113)*3600).astype(int)
    rows = np.rint((23-lat)*3600).astype(int)
    h = heights[rows, cols].astype('float32')
    h[(h <= 1) | (z > -11500) & (x < 30000)] = 0
    return np.rint(np.sqrt(np.clip(h, 0, 1000))*8).astype('uint8')


def encode(grid, blocks, north, step):
    rows, cols = grid.shape
    header = struct.pack('<4s4i', b'CC03', cols, rows, step, len(blocks)//8)
    # Local 16-bit position deltas, then group like bytes across buildings.
    packed = bytearray(blocks)
    xy = np.frombuffer(packed, '<u2').reshape(-1, 4)[:, :2]
    xy[1:] -= xy[:-1]
    packed = b''.join(packed[i::8] for i in range(8))
    raw = header + relief(grid.tobytes(), cols, True) + packed + north.tobytes()
    return lzma.compress(raw, filters=[dict(id=lzma.FILTER_LZMA2, preset=9, pb=0)])


def main(interval=16, maximum=20000):
    transform = Transformer.from_crs(4326, 2326, always_xy=True)
    for lon, lat, dx, dz, yaw in ANCHORS.values():
        x, y = transform.transform(lon, lat)
        if abs(x-ORIGIN[0]-dx)>.01 or abs(y-ORIGIN[1]+dz)>.01:
            raise ValueError('投影结果与锚点不符')
    metadata = json.loads((HERE / 'sources.json').read_text('utf8'))
    raw = verify('Whole_HK_DTM_5m.zip', metadata['terrain']['sha256'])
    grid = terrain(raw, interval)
    blocks = skyline(metadata['buildings']['pageSHA256'], maximum)
    rows, cols = grid.shape
    north = horizon(metadata['horizon']['tiles'])
    encoded = encode(grid, blocks, north, interval*5)
    print(f'{cols} x {rows} @ {interval*5} m, {len(blocks)//8} blocks, {len(encoded)} bytes')
    target = CACHE.parent / 'hongkong.xz'
    target.write_bytes(encoded)
    print(target, sha256(encoded).hexdigest())


if __name__ == '__main__':
    main()
