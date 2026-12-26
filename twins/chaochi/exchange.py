"""Offline Chaochi glTF 2.0 exchange. No renderer, CAD tool or network required."""

import csv
import hashlib
import json
import math
import shutil
import struct
import zlib
from array import array
from datetime import datetime
from pathlib import Path
from tempfile import TemporaryDirectory

RESOURCES = Path(__file__).with_suffix('')
STATIONS = ('qby', 'sp', 'tsim', 'tai_miu', 'tai_po', 'tai_o', 'wag')
VERSIONS = ('1034', '1035', '1040', '1041', '1044', '1049', '1055')
SNAPSHOT = VERSIONS.index('1040')
VIEWS = ('Aerial', 'Walk', 'Reverse', 'Close')
TILE_RADIUS = 6500  # Keep whole 2 km tiles so buildings at the crop edge remain intact.
SPACE = dict(unit='m', up='+Y', east='+X', north='-Z', horizontal='EPSG:2326',
             originE=832000, originN=824000, stationDatum='海图基准面',
             context='区域地形与海面仅作背景，近景设施为示意模型，未现场测绘。')


def _json(path):
    return json.loads(path.read_bytes())


def _write(path, value):
    path.write_text(json.dumps(value, ensure_ascii=False, allow_nan=False, indent=2) + '\n', 'utf8')


def _verified(path, source):
    raw = path.read_bytes()
    if hashlib.sha256(raw).hexdigest() != source['sha256']:
        raise ValueError(f'{path.name}: SHA-256 mismatch')
    return raw


def _history(data, scene):
    """Bind by source name and ID, never CSV order or proximity."""
    meta = _json(data / 'sources.json')
    raw = _verified(data / 'csdi.json', meta['coordinates'])
    features = json.loads(raw)['features']
    positions = {f['attributes']['TideStation_sc']: f['geometry'] for f in features}
    sites = {s['id']: s for s in scene['stations']}
    stations = _json(data / 'stations.json')
    names = {s['sourceName']: s['id'] for s in stations}
    if (set(sites) != set(STATIONS) or set(names.values()) != set(STATIONS)
            or set(names) != set(positions)
            or not all(len(items) == 7 for items in (features, stations, scene['stations']))):
        raise ValueError('Expected seven unique stations in scene, registry and CSDI')
    for station in stations:
        site = sites[station['id']]
        point = positions[station['sourceName']]
        if (len(site['views']) != 4 or site['name'] != station['name']
                or any(abs(site[key] - station[key]) > 1e-6 or round(point[axis], 6) != station[key]
                       for key, axis in [('lon', 'x'), ('lat', 'y')])):
            raise ValueError(f'{site["id"]}: station coordinates, name or views disagree')

    archives = _json(data / 'archive.json')
    if [v['file'] for v in archives] != [v + '.csv' for v in VERSIONS]:
        raise ValueError('Expected all seven September 24 archives, in order')
    for frame, edition in enumerate(archives, 1):
        observations = {}
        file = edition['file']
        stamp = datetime.fromisoformat(edition['version'])
        if stamp.strftime('%Y%m%d-%H%M%z') != '20250924-' + file[:4] + '+0800':
            raise ValueError(f'{file}: archive date or timezone mismatch')
        raw = _verified(data / file, edition)
        rows = csv.reader(raw.decode('utf-8-sig').splitlines(), strict=True)
        if next(rows, None) != ['潮汐站', '日期', '时间', '高度（米）']:
            raise ValueError(f'{file}: unexpected columns')
        for name, date, time, reading in rows:
            key = names.get(name)
            observed = datetime.fromisoformat(f'{date}T{time}:00+08:00')
            if not key or key in observations or observed > stamp:
                raise ValueError(f'{file}:{rows.line_num}: unexpected station or timestamp')
            height = None if reading in ('---', '----') else float(reading)
            if height is not None and not math.isfinite(height):
                raise ValueError(f'{file}:{rows.line_num}: invalid height')
            observations[key] = dict(sourceName=name, sourceLine=rows.line_num,
                                     observedAt=observed.isoformat(), raw=reading, heightM=height,
                                     status='missing' if height is None else 'observed')
        if set(observations) != set(STATIONS):
            raise ValueError(f'{file}: missing station row')
        if {key for key, row in observations.items() if row['heightM'] is None} != {'wag'}:
            raise ValueError(f'{file}: missing-data pattern changed, review the archive')
        edition.update(frame=frame, observations=observations)
    return dict(snapshotFrame=SNAPSHOT + 1, stations=stations, archives=archives, sources=meta)


def _datatable(path, archives):
    # UE DataTable. A numeric default (including zero) cannot represent ----.
    with path.open('w', encoding='utf-8', newline='') as stream:
        writer = csv.writer(stream)
        writer.writerow(['Name', 'StationId', 'ArchiveAt', 'ObservedAt', 'HeightText',
                         'Status', 'ArchiveCsv', 'SourceLine'])
        for edition in archives:
            for key in STATIONS:
                row = edition['observations'][key]
                writer.writerow([key + '_' + edition['file'][:4], key, edition['version'],
                                 row['observedAt'], row['raw'], row['status'], edition['file'],
                                 row['sourceLine']])


# Hand-drawn strokes in a 24 x 24 em. No font files or rasterizer dependency.
def _plate(lines, width, height):
    glyphs = _json(RESOURCES / 'strokes.json')
    ink, pearl = b'\x1d\x39\x3d', b'\xf5\xf1\xd8'
    # Use powers of two for UE mip generation, retaining the designed aspect on the quad.
    source_width, source_height = width, height
    width, height = (1 << (n - 1).bit_length() for n in (width, height))
    sx, sy = width / source_width, height / source_height
    pixels = bytearray(ink * (width * height))
    for text, y, em, weight in lines:
        widths = [em if ord(c) > 127 else em * .60 for c in text]
        x = (source_width - sum(widths)) * .5
        brush = [(dy, round(sx * math.sqrt(weight*weight - (dy/sy)**2)))
                 for dy in range(-int(weight*sy), int(weight*sy)+1)]
        for char, cell in zip(text, widths):
            for stroke in glyphs[char].split('|'):
                points = [(sx*(x + int(a) * cell/24), sy*(y + int(b) * em/24))
                          for a, b in (point.split(',') for point in stroke.split())]
                for (x0, y0), (x1, y1) in zip(points, points[1:]):
                    steps = int(math.hypot(x1-x0, y1-y0)) + 1
                    for step in range(steps + 1):
                        col = round(x0 + (x1-x0)*step/steps)
                        row = round(y0 + (y1-y0)*step/steps)
                        for dy, span in brush:
                            start = (width*(row+dy) + col-span)*3
                            pixels[start:start+(2*span+1)*3] = pearl*(2*span+1)
            x += cell

    def chunk(tag, data):
        return struct.pack('>I', len(data)) + tag + data + struct.pack('>I', zlib.crc32(tag + data))

    scanlines = b''.join(b'\0' + pixels[i:i+width*3] for i in range(0, len(pixels), width*3))
    return (b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>2I5B', width, height, 8, 2, 0, 0, 0))
            + chunk(b'IDAT', zlib.compress(scanlines)) + chunk(b'IEND', b''))


def _readings(key, editions):
    # Seven padded rows. Blender moves between them in exact one-row steps.
    lines = []
    for i, edition in enumerate(editions):
        row = edition['observations'][key]
        display = '缺测' if row['heightM'] is None else row['raw'] + ' m'
        lines += [(display, i*160 + 13, 76, 2.5 if row['heightM'] is None else 4),
                  (row['observedAt'][11:16] + ' HKT', i*160 + 97, 44, 2)]
    return _plate(lines, 384, len(editions)*160)


# Keep IDs 0..14 in sync with the C++ station and regional mesh generators.
# Surface, metalness, roughness. Vertex paint is sRGB in the generator, linear
# in glTF. Unsigned shorts preserve even the darkest original 8-bit values.
SURFACES = [
    ('Paint', .06, .43), ('Metal', .70, .36), ('Wood', 0, .77),
    ('Brick', 0, .86), ('Rock', 0, .90), ('Concrete', 0, .78),
    ('Glass', .15, .14), ('Leaf', 0, .68), ('Rubber', 0, .70),
    ('Roof', .18, .48), ('Light', 0, .26), ('Sign', .04, .48),
    ('Terrain', 0, .97), ('City', .02, .74), ('Staff', .05, .53),
    ('Water', .12, .19), ('Reading', .02, .59), ('Indicator', .05, .48),
]
SIGN, WATER, READING, INDICATOR = 11, 15, 16, 17
LINEAR = tuple(round(65535 * (v/12.92 if v <= .04045 else ((v + .055)/1.055)**2.4))
               for v in (i/255 for i in range(256)))
MESH_VERTEX = struct.Struct('<8f')
VERTEX = struct.Struct('<6f4H')
TRI = struct.Struct('<3I')


class Primitive:
    def __init__(self, surface):
        self.surface = surface
        self.vertices = bytearray()
        self.indices = bytearray()
        self.low = [math.inf] * 3
        self.high = [-math.inf] * 3
        self.texture = None

    def vertex(self, x, y, z, normal, paint):
        if not math.isfinite(x+y+z):
            raise ValueError('Nonfinite position')
        for j, value in enumerate((x, y, z)):
            if value < self.low[j]:
                self.low[j] = value
            if value > self.high[j]:
                self.high[j] = value
        if self.surface in (SIGN, READING):
            self.vertices += MESH_VERTEX.pack(x, y, z, *normal, *paint)
        else:
            self.vertices += VERTEX.pack(x, y, z, *normal, LINEAR[paint >> 16],
                                         LINEAR[paint >> 8 & 255], LINEAR[paint & 255], 65535)

    def quad(self, corners, normal, paint):
        i = len(self.vertices) // VERTEX.size
        for corner in corners:
            self.vertex(*corner, normal, paint)
        self.indices += TRI.pack(i, i+1, i+2) + TRI.pack(i, i+2, i+3)


def _read_mesh(path, *, region=None, site=None):
    """Partition triangles by material without duplicating the source mesh per slot."""
    raw = memoryview(path.read_bytes()) if region is None else region[0]
    if len(raw) < 8:
        raise ValueError(f'{path}: missing mesh header')
    count, indices = struct.unpack_from('<2I', raw)
    split = 8 + count*MESH_VERTEX.size
    if indices % 3 or bool(count) != bool(indices) or len(raw) != split + indices*4:
        raise ValueError(f'{path}: invalid mesh size')
    triangles = raw[split:]
    vertices = enumerate(MESH_VERTEX.iter_unpack(raw[8:split]))
    if site is not None:
        # The complete mesh has already passed the input checks below.
        ox, oz = site['x'], site['z']
        c, s = math.cos(site['yaw']), math.sin(site['yaw'])
        triangles = b''.join(triangles[4*first:4*(first+n)]
                             for tx, tz, first, n in region[1]
                             if (tx-ox)**2 + (tz-oz)**2 <= TILE_RADIUS**2)
        used = sorted({index for (index,) in struct.iter_unpack('<I', triangles)})
        vertices = ((i, MESH_VERTEX.unpack_from(raw, 8 + i*MESH_VERTEX.size)) for i in used)

    groups, materials, remap = {}, bytearray(count), array('I', [0])*count
    for i, (x, y, z, color, nx, ny, nz, surface) in vertices:
        norm = math.hypot(nx, ny, nz)
        if (not norm or not math.isfinite(norm) or not color.is_integer() or not 0 <= color <= 0xffffff
                or not surface.is_integer() or not 0 <= surface < WATER):
            raise ValueError(f'{path}: bad vertex {i}')
        if site is not None:
            # Inverse of the station node transform. Elevation is unchanged.
            x, z = c*(x-ox) - s*(z-oz), s*(x-ox) + c*(z-oz)
            nx, nz = c*nx - s*nz, s*nx + c*nz
        slot, paint = int(surface), int(color)
        if slot not in groups:
            groups[slot] = Primitive(slot)
        part = groups[slot]
        materials[i] = slot
        remap[i] = len(part.vertices) // VERTEX.size
        if slot == SIGN:
            paint = ((paint >> 16)/255, (paint & 255)/255)
        part.vertex(x, y, z, (nx/norm, ny/norm, nz/norm), paint)
    for a, b, c in TRI.iter_unpack(triangles):
        if max(a, b, c) >= count or not materials[a] == materials[b] == materials[c]:
            raise ValueError(f'{path}: invalid triangle {a}, {b}, {c}')
        groups[materials[a]].indices += TRI.pack(remap[a], remap[b], remap[c])
    if any(not part.indices for part in groups.values()):
        raise ValueError(f'{path}: surface with no triangles')
    return list(groups.values())


def _region_source(meshes):
    raw = memoryview((meshes / 'region.mesh').read_bytes())
    tiles = _json(meshes / 'tiles.json')
    end = 0
    for x, z, start, n in tiles:
        if (start != end or n <= 0 or n % 3 or not math.isfinite(x+z)
                or not isinstance(start, int) or not isinstance(n, int)):
            raise ValueError('Invalid regional tile range')
        end += n
    if not end or len(raw) < 8 or end != struct.unpack_from('<I', raw, 4)[0]:
        raise ValueError('Incomplete regional tile index')
    return raw, tiles


def _region(glb, meshes, source, site=None):
    parts = _read_mesh(meshes / 'region.mesh', region=source, site=site)
    if not parts:
        raise ValueError('Missing regional geometry')
    root = glb.node('Region', extras=dict(contextOnly=True))
    for part in parts:
        name = SURFACES[part.surface][0]
        glb.node(name, root, mesh=glb.mesh(name, [part]))


def _water(radius):
    part = Primitive(WATER)
    part.quad([(-radius, 0, radius), (radius, 0, radius),
               (radius, 0, -radius), (-radius, 0, -radius)], (0, 1, 0), 0x467875)
    return [part]


def _indicator():
    part = Primitive(INDICATOR)
    for depth, half, paint in ((.013, .006, 0xfff5db), (.014, .003, 0xc3452d)):
        part.quad([(-.134, -half, depth), (.154, -half, depth),
                   (.154, half, depth), (-.134, half, depth)], (0, 0, 1), paint)
    return [part]


def _panel(key, archives):
    part = Primitive(READING)
    part.texture = (key, _readings(key, archives))
    # Top-left UV origin. Only the snapshot's own row is visible in the GLB.
    v = SNAPSHOT / len(archives)
    w = (SNAPSHOT+1) / len(archives)
    for x, y, uv in [(.145, .014, (0, w)), (.565, .014, (1, w)),
                     (.565, .189, (1, v)), (.145, .189, (0, v))]:
        part.vertex(x, y, .022, (0, 0, 1), uv)
    part.indices += TRI.pack(0, 1, 2) + TRI.pack(0, 2, 3)
    return [part]


def _pose(view, rise=0):
    """Right-handed camera looking down local -Z, roll zero, vertical field of view."""
    eye, target = view['eye'], view['target']
    x, y, z = (a-b for a, b in zip(eye, target))
    if not (math.hypot(x, y, z) > 0 and 0 < view['fov'] < 180):
        raise ValueError('Invalid view')
    yaw = math.atan2(x, z) / 2
    pitch = -math.atan2(y, math.hypot(x, z)) / 2
    c, s = math.cos(yaw), math.sin(yaw)
    a, b = math.cos(pitch), math.sin(pitch)
    return dict(translation=[eye[0], eye[1]+rise, eye[2]], rotation=[c*b, s*a, -s*b, c*a])


class GLB:
    """Assemble aligned chunks and stream them once, sharing geometry across exports."""

    def __init__(self, name, extras):
        self.doc = dict(asset=dict(version='2.0', generator='WindWorld / Chaochi'), scene=0,
                        scenes=[dict(name=name, extras=extras, nodes=[])])
        self.materials = {}
        self.shared = {}
        self.chunks = []
        self.length = 0

    def add(self, table, entry):
        items = self.doc.setdefault(table, [])
        items.append(entry)
        return len(items)-1

    def node(self, name, parent=None, **attributes):
        index = self.add('nodes', dict(name=name, **attributes))
        if parent is None:
            self.doc['scenes'][0]['nodes'].append(index)
        else:
            self.doc['nodes'][parent].setdefault('children', []).append(index)
        return index

    def camera(self, name, view, parent=None, rise=0):
        overview = parent is None
        perspective = dict(yfov=math.radians(view['fov']), znear=10 if overview else .035,
                           zfar=600000 if overview else 65000, aspectRatio=16/9)
        index = self.add('cameras', dict(name=name, type='perspective', perspective=perspective))
        self.node(name, parent, camera=index, **_pose(view, rise))

    def chunk(self, data, **attributes):
        view = self.add('bufferViews', dict(buffer=0, byteOffset=self.length,
                                           byteLength=len(data), **attributes))
        self.chunks.extend([data, bytes(-len(data) % 4)])
        self.length += len(data) + len(self.chunks[-1])
        return view

    def material(self, part):
        name, metal, roughness = SURFACES[part.surface]
        if part.texture:
            name += '_' + part.texture[0]
        if name in self.materials:
            return self.materials[name]
        pbr = dict(metallicFactor=metal, roughnessFactor=roughness)
        material = dict(name=name, pbrMetallicRoughness=pbr,
                        doubleSided=True, extras=dict(surfaceId=part.surface))
        if part.texture:
            png = self.chunk(part.texture[1])
            image = self.add('images', dict(name=name, bufferView=png, mimeType='image/png'))
            self.doc.setdefault('samplers', [dict(magFilter=9729, minFilter=9729, wrapS=33071, wrapT=33071)])
            texture = self.add('textures', dict(source=image, sampler=0))
            pbr['baseColorTexture'] = dict(index=texture)
            material.update(emissiveTexture=dict(index=texture), emissiveFactor=[.33]*3)
        elif part.surface == SIGN:
            raise ValueError('Sign has no station identity')
        self.materials[name] = self.add('materials', material)
        return self.materials[name]

    def primitive(self, part):
        vertices = self.chunk(part.vertices, target=34962, byteStride=VERTEX.size)
        indices = self.chunk(part.indices, target=34963)
        count = len(part.vertices) // VERTEX.size

        def attribute(offset, kind, component=5126, **extra):
            return self.add('accessors', dict(bufferView=vertices, byteOffset=offset,
                                             type=kind, componentType=component, count=count, **extra))

        attrs = dict(POSITION=attribute(0, 'VEC3', min=part.low, max=part.high),
                     NORMAL=attribute(12, 'VEC3'))
        if part.texture:
            attrs['TEXCOORD_0'] = attribute(24, 'VEC2')
        else:
            attrs['COLOR_0'] = attribute(24, 'VEC4', 5123, normalized=True)
        index = self.add('accessors', dict(bufferView=indices, componentType=5125,
                                           type='SCALAR', count=len(part.indices)//4))
        return dict(attributes=attrs, indices=index, material=self.material(part))

    def mesh(self, name, parts):
        if not parts:
            raise ValueError(f'{name}: empty mesh')
        return self.add('meshes', dict(name=name, primitives=[self.primitive(p) for p in parts]))

    def write(self, path):
        self.doc['buffers'] = [dict(byteLength=self.length)]
        raw = json.dumps(self.doc, ensure_ascii=False, allow_nan=False, separators=(',', ':')).encode()
        raw += b' ' * (-len(raw) % 4)
        size = 28 + len(raw) + self.length
        header = struct.pack('<4sIII4s', b'glTF', 2, size, len(raw), b'JSON')
        binary = struct.pack('<I4s', self.length, b'BIN\0')
        digest = hashlib.sha256()
        with path.open('wb') as stream:
            for chunk in (header, raw, binary, *self.chunks):
                stream.write(chunk)
                digest.update(chunk)
        triangles = sum(self.doc['accessors'][part['indices']]['count'] // 3
                        for node in self.doc['nodes'] if 'mesh' in node
                        for part in self.doc['meshes'][node['mesh']]['primitives'])
        return dict(file=path.name, bytes=size, sha256=digest.hexdigest(),
                    cameras=len(self.doc['cameras']), triangles=triangles)


def _station(glb, site, history, facility, boats, staff, panel, *, local):
    key = site['id']
    edition = history['archives'][SNAPSHOT]
    row = edition['observations'][key]
    height = row['heightM']
    angle = 0 if local else site['yaw'] / 2
    extras = dict(stationId=key, stationName=site['name'], longitude=site['lon'], latitude=site['lat'],
                  easting=SPACE['originE']+site['x'], northing=SPACE['originN']-site['z'],
                  yawRad=site['yaw'], archiveAt=edition['version'], archiveCsv=edition['file'], **row)
    root = glb.node('Station_' + key, translation=[0, 0, 0] if local else [site['x'], 0, site['z']],
                    rotation=[0, math.sin(angle), 0, math.cos(angle)], extras=extras)
    glb.node('Facility_' + key, root, mesh=glb.mesh('Facility_' + key, facility))
    for name, view in zip(VIEWS[:-1], site['views']):
        glb.camera(name + '_' + key, view, root)
    close = site['views'][-1]
    reading = glb.mesh('Reading_' + key, panel)
    if height is None:
        # The absence of a measured plane also removes the instrument scale.
        # The neutral backdrop and plaque placement do not encode a height.
        glb.node('Reading_' + key, root, mesh=reading,
                 translation=[-.18, close['target'][1]-.10, 0])
        glb.camera('Close_' + key, close, root)
        return

    # Mesh identities are shared across stations. The whole observed assembly
    # moves by exactly one local Y offset, including the close camera.
    if not glb.shared:
        glb.shared = dict(staff=glb.mesh('Staff', staff), water=glb.mesh('LocalWater', _water(100)),
                          indicator=glb.mesh('Indicator', _indicator()))
    glb.node('Staff_' + key, root, mesh=glb.shared['staff'])
    level = glb.node('Level_' + key, root, mesh=glb.shared['water'], translation=[0, height, 0])
    glb.node('Indicator_' + key, level, mesh=glb.shared['indicator'])
    glb.node('Reading_' + key, level, mesh=reading)
    if boats:
        glb.node('Afloat_' + key, level, mesh=glb.mesh('Afloat_' + key, boats))
    glb.camera('Close_' + key, close, level, rise=-3.40)


def _generate(meshes, data, out):
    scene = _json(meshes / 'scene.json')
    history = _history(data, scene)
    snapshot = history['archives'][SNAPSHOT]
    source = data.parent / 'geo' / 'sources.json'
    geography = _json(source)
    (out / 'geo').mkdir(exist_ok=True)
    shutil.copyfile(source, out / 'geo' / 'sources.json')
    region = _region_source(meshes)
    extras = dict(**SPACE, snapshot=snapshot['version'], snapshotSource=snapshot['url'],
                  snapshotSHA256=snapshot['sha256'], receivedAt=snapshot['receivedAt'],
                  geography='geo/sources.json', terrainCredit=geography['credit'],
                  credit=history['sources']['tides']['credit'],
                  coordinates=history['sources']['coordinates']['credit'],
                  rights=history['sources']['rights'], history='history.json')
    if 'horizon' in geography:
        extras['horizonCredit'] = geography['horizon']['credit']
    network = GLB('Chaochi', extras)
    network.camera('Overview', scene['overview'])
    backdrop = dict(contextOnly=True, description='海面背景，不表示潮位')
    # The top ray of the 49 degree overview meets sea level 366 km from
    # the camera. Only the decorative backdrop extends beyond the survey.
    network.node('Backdrop', mesh=network.mesh('Backdrop', _water(430000)), extras=backdrop)
    _region(network, meshes, region)
    staff = _read_mesh(meshes / 'staff.mesh')
    stations = []
    for site in scene['stations']:
        key = site['id']
        facility = _read_mesh(meshes / (key + '.mesh'))
        boats = _read_mesh(meshes / (key + '-afloat.mesh'))
        for part in facility:
            if part.surface == SIGN:
                part.texture = (key, _plate([(site['name'], 28, 144, 4)], 480, 200))
        panel = _panel(key, history['archives'])
        local_space = dict(extras, localOrigin=key, toRegionYawRad=site['yaw'], tileRadiusM=TILE_RADIUS,
                           originE=SPACE['originE']+site['x'], originN=SPACE['originN']-site['z'])
        for axis in ('east', 'north'):
            del local_space[axis]
        local = GLB('Chaochi_' + key, local_space)
        local.node('Backdrop', mesh=local.mesh('Backdrop', _water(12000)), extras=backdrop)
        _region(local, meshes, region, site)
        for target in (network, local):
            _station(target, site, history, facility, boats, staff, panel, local=target is local)
        stations.append(local.write(out / (key + '.glb')))

    assets = [network.write(out / 'chaochi.glb'), *stations]

    (out / 'data').mkdir(exist_ok=True)
    for name in ['README.md', 'archive.json', 'csdi.json', 'stations.json', 'sources.json',
                 *(v + '.csv' for v in VERSIONS)]:
        shutil.copyfile(data / name, out / 'data' / name)
    _write(out / 'history.json', history)
    _datatable(out / 'observations.csv', history['archives'])
    for name in ['README.md', 'blender.py']:
        shutil.copyfile(RESOURCES / name, out / name)
    _write(out / 'manifest.json', dict(format='glTF 2.0', assets=assets, space=SPACE,
                                       viewOrder=VIEWS, closeReferenceM=3.40, scene=scene,
                                       snapshot=extras['snapshot'], history='history.json'))


def export(meshes: Path, data: Path, out: Path) -> Path:
    """Build all eight files before replacing an existing exchange, publish manifest last."""
    out.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=out) as temp:
        stage = Path(temp)
        _generate(meshes, data, stage)
        for path in sorted(stage.rglob('*'), key=lambda p: p.name == 'manifest.json'):
            dest = out / path.relative_to(stage)
            if path.is_dir():
                dest.mkdir(exist_ok=True)
            else:
                path.replace(dest)
    return out / 'manifest.json'
