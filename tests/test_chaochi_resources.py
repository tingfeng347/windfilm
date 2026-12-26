"""Only the pinned cartography is needed for an offline source build."""
import hashlib
from io import BytesIO
import json
import lzma
from pathlib import Path
import struct
from tempfile import TemporaryDirectory
from unittest import TestCase, mock
from zipfile import ZipFile

import render
from renderer import assets
from twins.chaochi import geometry, package
from twins.chaochi.geo import resource


class GeographyTests(TestCase):
    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.source = self.root / '本地地图.xz'
        self.raw = struct.pack('<4s4i', b'CC03', 2, 2, 80, 0) + bytes(4 + 401 * 176)
        self.data = lzma.compress(self.raw)
        self.source.write_bytes(self.data)
        self.entry = dict(asset='map-cc03-v1.xz', bytes=len(self.data),
                          sha256=hashlib.sha256(self.data).hexdigest())
        self.target = self.root / 'cache' / resource.NAME
        for key, value in [('CACHE', self.target.parent), ('FILES', {resource.NAME: self.entry})]:
            swap = mock.patch.object(assets, key, value)
            swap.start()
            self.addCleanup(swap.stop)
        net = mock.patch.object(assets, 'urlopen', side_effect=AssertionError('unexpected download'))
        self.get = net.start()
        self.addCleanup(net.stop)

    def test_cold_offline_failure_precedes_build(self):
        with mock.patch.object(geometry, 'build_release') as build, self.assertRaisesRegex(
                FileNotFoundError, '--geo.*assets --chaochi'):
            geometry.generate(self.root / 'build', offline=True)
        build.assert_not_called()
        self.assertFalse(self.target.exists())

    def test_import_then_build_offline_or_from_warm_cache(self):
        self.assertEqual(resource.load(self.source, offline=True), self.data)
        self.source.unlink()
        self.assertEqual(resource.load(), self.data)
        with mock.patch.object(geometry, 'build_release'), mock.patch.object(
                geometry.subprocess, 'run'), mock.patch.object(geometry, 'manifest'):
            meshes, _ = geometry.generate(self.root / 'build', offline=True)
        self.assertEqual((meshes / 'map.bin').read_bytes(), b'CC01' + self.raw[4:])
        self.assertEqual(len((meshes / 'anchors.txt').read_bytes().splitlines()), 7)
        self.get.assert_not_called()

    def test_invalid_import_preserves_cache_and_offline_never_repairs_over_network(self):
        resource.load(self.source)
        for corrupt in [self.data[:-1], self.data + b'x', b'x' * len(self.data)]:
            self.source.write_bytes(corrupt)
            with self.assertRaisesRegex(ValueError, 'SHA-256'):
                resource.load(self.source)
            self.assertEqual(self.target.read_bytes(), self.data)
        self.target.write_bytes(b'broken')
        with self.assertRaisesRegex(ValueError, 'SHA-256'):
            resource.load(offline=True)
        self.assertEqual(self.target.read_bytes(), b'broken')
        self.get.assert_not_called()

    def test_prefetch_only_versioned_map_then_offline(self):
        self.get.side_effect = None
        self.get.return_value = BytesIO(self.data)
        render.main(['assets', '--chaochi'])
        self.assertEqual(resource.load(offline=True), self.data)
        self.get.assert_called_once_with(assets.URL + self.entry['asset'], timeout=45)

    def test_offline_archive_checks_head_and_only_adds_the_map(self):
        resource.load(self.source)
        manifest = dict(release=assets.VERSION, files=assets.FILES)

        def export(cmd, cwd, check):
            self.assertEqual(cmd[0:2], ['git', 'archive'])
            self.assertEqual(cmd[-1], 'HEAD')
            with ZipFile(cmd[cmd.index('-o') + 1], 'w') as dest:
                dest.writestr('windworld/resources.json', json.dumps(manifest))

        with mock.patch.object(package, 'OUT', self.root / 'out/chaochi'), mock.patch.object(
                package.subprocess, 'run', side_effect=export):
            target = package.offline_source()
            original = target.read_bytes()
            name = f'windworld/build/resources/{assets.VERSION}/{resource.NAME}'
            with ZipFile(target) as archive:
                self.assertEqual(archive.namelist(), ['windworld/resources.json', name])
                self.assertEqual(archive.read(name), self.data)
            manifest['files'] = {}
            with self.assertRaisesRegex(ValueError, 'HEAD'):
                package.offline_source()
            self.assertEqual(target.read_bytes(), original)
        self.get.assert_not_called()
