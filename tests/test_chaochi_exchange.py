"""Offline exchange contracts against the checked-in seven editions."""

import csv
from hashlib import sha256
import json
import math
from pathlib import Path
import shutil
import struct
from tempfile import TemporaryDirectory
import unittest

from twins.chaochi import exchange


DATA = Path(__file__).resolve().parents[1] / 'twins/chaochi/data'


def triangle(slot):
    points = [(0, 0, 0), (1, 0, 0), (0, 1, 0)]
    return (struct.pack('<2I', 3, 3)
            + b''.join(struct.pack('<8f', *p, 0x804020, 0, 0, 2, slot) for p in points)
            + struct.pack('<3I', 0, 1, 2))


def glb(path):
    raw = path.read_bytes()
    magic, version, length, size, tag = struct.unpack_from('<4sIII4s', raw)
    assert (magic, version, length, tag) == (b'glTF', 2, len(raw), b'JSON')
    doc = json.loads(raw[20:20+size])
    binary = raw[28+size:]
    assert struct.unpack_from('<I4s', raw, 20+size) == (len(binary), b'BIN\0')
    assert doc['buffers'] == [dict(byteLength=len(binary))]
    for item in doc['bufferViews']:
        assert item['byteOffset'] % 4 == 0
        assert item['byteOffset'] + item['byteLength'] <= len(binary)
    for image in doc['images']:
        view = doc['bufferViews'][image['bufferView']]
        assert binary[view['byteOffset']:].startswith(b'\x89PNG')
    return doc, binary


class ChaochiExchange(unittest.TestCase):
    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        root = Path(temp.name)
        self.out = root / 'exchange'
        self.data = root / 'data'
        self.meshes = root / 'meshes'
        shutil.copytree(DATA, self.data)
        (root / 'geo').mkdir()
        (root / 'geo/sources.json').write_text('{"credit":"fixture","horizon":{"credit":"ridge"}}', 'utf8')
        self.meshes.mkdir()
        view = dict(eye=[.39, 3.65, 1.41], target=[.175, 3.528, 0], fov=28.4)
        sites = json.loads((self.data / 'stations.json').read_bytes())
        for i, site in enumerate(sites):
            key = site['id']
            site.update(x=100+i, z=-200-i, yaw=.5, views=[view]*4)
            (self.meshes / (key+'.mesh')).write_bytes(triangle(11))
            (self.meshes / (key+'-afloat.mesh')).write_bytes(triangle(1) if key == 'tai_o' else bytes(8))
        (self.meshes / 'scene.json').write_text(json.dumps(dict(stations=sites, overview=view)), 'utf8')
        near = triangle(12)[8:-12]
        far = bytearray(near)
        for i in range(3):
            struct.pack_into('<f', far, i*32, 20000.0+float(i == 1))
        region = struct.pack('<2I', 6, 6) + near + far + struct.pack('<6I', 0, 1, 2, 3, 4, 5)
        (self.meshes / 'region.mesh').write_bytes(region)
        (self.meshes / 'tiles.json').write_text('[[0,0,0,3],[20000,0,3,3]]')
        (self.meshes / 'staff.mesh').write_bytes(triangle(14))

    def test_embedded_geometry_views_and_archives(self):
        index = exchange.export(self.meshes, self.data, self.out)
        assets = json.loads(index.read_bytes())['assets']
        self.assertEqual(len(assets), 8)
        for item in assets:
            path = self.out / item['file']
            doc, binary = glb(path)
            self.assertEqual(len(doc['cameras']), 29 if path.stem == 'chaochi' else 4)
            self.assertEqual(path.stat().st_size, item['bytes'])
            self.assertEqual(sha256(path.read_bytes()).hexdigest(), item['sha256'])
            self.assertEqual(doc['asset']['version'], '2.0')
            self.assertEqual(doc['scenes'][0]['extras']['horizonCredit'], 'ridge')
            self.assertNotIn('animations', doc)
            self.assertNotIn('extensionsRequired', doc)
            self.assertTrue(all('pbrMetallicRoughness' in m for m in doc['materials']))
            if path.stem == 'chaochi':
                self.assertIn('Region', {n['name'] for n in doc['nodes']})
            else:
                self.assertEqual(doc['scenes'][0]['extras']['localOrigin'], path.stem)
                root = next(n for n in doc['nodes'] if n['name'] == 'Station_' + path.stem)
                self.assertEqual(root['translation'], [0, 0, 0])
                self.assertEqual(root['rotation'], [0, 0, 0, 1])
                terrain = next(m for m in doc['meshes'] if m['name'] == 'Terrain')
                position = terrain['primitives'][0]['attributes']['POSITION']
                accessor = doc['accessors'][position]
                self.assertEqual(accessor['count'], 3)
                offset = doc['bufferViews'][accessor['bufferView']]['byteOffset']
                x, y, z, nx, ny, nz = struct.unpack_from('<6f', binary, offset)
                c, s = math.cos(.5), math.sin(.5)
                self.assertAlmostEqual(c*x+s*z+root['extras']['easting']-832000, 0, places=4)
                self.assertAlmostEqual(c*z-s*x+824000-root['extras']['northing'], 0, places=4)
                self.assertEqual(y, 0)
                self.assertAlmostEqual(c*nx+s*nz, 0)
                self.assertAlmostEqual(c*nz-s*nx, 1)
        doc, binary = glb(self.out / 'chaochi.glb')
        nodes = {n['name']: n for n in doc['nodes']}
        self.assertEqual(nodes['Station_tai_o']['translation'], [105, 0, -205])
        self.assertAlmostEqual(nodes['Station_tai_o']['rotation'][1], math.sin(.25))
        a = nodes['Station_tai_o']['extras']
        b = nodes['Station_qby']['extras']
        self.assertEqual(a['heightM'], b['heightM'])
        self.assertNotEqual(a['observedAt'], b['observedAt'])
        self.assertIsNone(nodes['Station_wag']['extras']['heightM'])
        self.assertNotIn('Level_wag', nodes)
        self.assertNotIn('Staff_wag', nodes)
        self.assertIn('Reading_wag', nodes)
        children = [doc['nodes'][i]['name'] for i in nodes['Level_tai_o']['children']]
        self.assertEqual(set(children), {'Reading_tai_o', 'Close_tai_o', 'Afloat_tai_o', 'Indicator_tai_o'})
        y = nodes['Level_tsim']['translation'][1] + nodes['Close_tsim']['translation'][1]
        self.assertAlmostEqual(y, 3.65 + 3.14 - 3.40)
        slot = doc['meshes'][nodes['Terrain']['mesh']]['primitives'][0]
        loc = doc['accessors'][slot['attributes']['POSITION']]
        self.assertEqual(loc['count'], 6)
        offset = doc['bufferViews'][loc['bufferView']]['byteOffset']
        vertex = struct.unpack_from('<6f4H', binary, offset)
        self.assertEqual(vertex[3:6], (0, 0, 1))
        self.assertAlmostEqual(vertex[6]/65535, .21586, places=4)
        self.assertEqual(vertex[9], 65535)

        history = json.loads((self.out / 'history.json').read_bytes())
        self.assertEqual(history['snapshotFrame'], 3)
        rows = [r for v in history['archives'] for r in v['observations'].values()]
        self.assertEqual(len(rows), 49)
        self.assertEqual(sum(r['heightM'] is None for r in rows), 7)
        self.assertEqual(len({(r['sourceName'], r['observedAt']) for r in rows if r['heightM'] is not None}), 31)
        for edition in history['archives']:
            raw = (self.out / 'data' / edition['file']).read_bytes()
            self.assertEqual(sha256(raw).hexdigest(), edition['sha256'])
        with (self.out / 'observations.csv').open(encoding='utf8') as stream:
            data = {r['Name']: r for r in csv.DictReader(stream)}
        self.assertEqual(len(data), 49)
        self.assertEqual(data['wag_1040']['HeightText'], '----')
        self.assertEqual(data['tai_o_1041']['HeightText'], '3.45')

    def test_reordered_rows_bind_to_name_and_keep_original_line(self):
        path = self.data / '1040.csv'
        header, *rows = path.read_text('utf-8-sig').splitlines()
        raw = '\n'.join([header, *reversed(rows)]).encode('utf-8-sig')
        path.write_bytes(raw)
        records = self.data / 'archive.json'
        archives = json.loads(records.read_bytes())
        archives[2]['sha256'] = sha256(raw).hexdigest()
        records.write_text(json.dumps(archives), 'utf8')
        history = exchange._history(self.data, json.loads((self.meshes / 'scene.json').read_bytes()))
        self.assertEqual(history['archives'][2]['observations']['tai_o']['sourceLine'], 3)
        self.assertEqual(history['archives'][2]['observations']['tai_o']['observedAt'][11:16], '10:30')

    def test_input_failure_preserves_prior_package(self):
        self.out.mkdir()
        marker = self.out / 'manifest.json'
        marker.write_text('previous')
        (self.data / '1041.csv').write_bytes(b'corrupt')
        with self.assertRaisesRegex(ValueError, '1041.csv'):
            exchange.export(self.meshes, self.data, self.out)
        self.assertEqual(marker.read_text(), 'previous')
        self.assertEqual(list(self.out.iterdir()), [marker])

    def test_rejects_bad_indices_or_normals(self):
        path = self.meshes / 'staff.mesh'
        for offset, value in [(-4, 3), (8+24, 0)]:
            raw = bytearray(triangle(14))
            struct.pack_into('<I', raw, offset, value)
            path.write_bytes(raw)
            with self.assertRaises(ValueError):
                exchange._read_mesh(path)

    def test_rejects_overlapping_or_partial_tiles(self):
        for data in ('[[0,0,0,3],[1,0,0,3]]', '[[0,0,0,3]]'):
            (self.meshes / 'tiles.json').write_text(data)
            with self.assertRaisesRegex(ValueError, 'tile'):
                exchange.export(self.meshes, self.data, self.out)

    def test_camera_looks_down_negative_z(self):
        eye, target = [-3, 22, 4], [8, 0, -17]
        x, y, z, w = exchange._pose(dict(eye=eye, target=target, fov=42))['rotation']
        forward = [-2*(x*z+w*y), 2*(w*x-y*z), 2*(x*x+y*y)-1]
        for actual, a, b in zip(forward, target, eye):
            self.assertAlmostEqual(actual, (a-b)/math.dist(eye, target))


if __name__ == '__main__':
    unittest.main()
