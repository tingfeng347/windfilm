import json
import os
from pathlib import Path
import shutil
import subprocess as sp
from tempfile import TemporaryDirectory
from types import SimpleNamespace
import unittest
from unittest.mock import patch

from renderer import encode


class SharedModels(unittest.TestCase):
    def setUp(self):
        work = TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.root = Path(work.name).resolve()
        self.scene = self.root / 'films/example'
        self.scene.mkdir(parents=True)
        self.manifest = self.scene / 'models.json'
        self.manifest.write_text('["props/lamp"]')
        self.lamp = self.model('props/lamp', anchors={'Grip': [0, 1, 0]},
                               materials=['shade.json'], slots=['Shade'], files=['shape.hpp'])
        (self.lamp / 'shape.hpp').touch()
        (self.lamp / 'shade.json').write_text(json.dumps(dict(
            slots=['Shade'], colors={'Gold': [1, 0.5, 0]}, shader='paint.wgsl', textures=['paint.png'])))
        (self.lamp / 'paint.wgsl').write_text('// gold')
        (self.lamp / 'paint.png').write_bytes(b'gold')
        (self.root / 'renderer').mkdir()
        for name in ('renderer/encode.py', 'renderer/models.py', 'render.py', 'CMakeLists.txt', 'binary'):
            (self.root / name).touch()
        self.film = SimpleNamespace(source=self.scene, binary=self.root / 'binary', info={})

    def model(self, key, **options):
        folder = self.root / 'models' / key
        folder.mkdir(parents=True, exist_ok=True)
        data = dict(id=folder.name, version=1, unit='meter', up='+Y', forward='-Z', source='mesh.hpp')
        (folder / 'model.json').write_text(json.dumps({**data, **options}))
        (folder / 'mesh.hpp').touch()
        return folder

    def key(self):
        with patch.object(encode.sp, 'check_output', return_value=b'ffmpeg'):
            return encode.fingerprint(self.film, 1, [])

    def test_resume_tracks_only_declared_assets(self):
        initial = self.key()
        self.model('props/other', dependencies=['missing/unused'])
        (self.lamp / 'unused.hpp').touch()
        (self.scene / 'zh.srt').touch()
        (self.scene / 'audio').mkdir()
        (self.scene / 'audio/mix.wav').touch()
        self.assertEqual(initial, self.key())
        for name in ('model.json', 'mesh.hpp', 'shape.hpp', 'shade.json', 'paint.wgsl', 'paint.png'):
            with self.subTest(name=name):
                path = self.lamp / name
                data = path.read_bytes()
                path.write_bytes(data + b' ')
                self.assertNotEqual(initial, self.key())
                path.write_bytes(data)
        (self.lamp / 'paint.png').unlink()
        with self.assertRaisesRegex(ValueError, 'example.*props/lamp.*paint.png'):
            self.key()

    def test_no_declaration_does_not_consult_model_library(self):
        self.manifest.unlink()
        key = self.key()
        (self.lamp / 'model.json').write_text('invalid')
        (self.root / 'renderer/models.py').write_text('changed')
        self.assertEqual(key, self.key())
        self.manifest.write_text('[]')
        self.assertNotEqual(key, self.key())

    def test_transitive_dependencies_and_cycles(self):
        base = self.model('props/base')
        self.model('props/lamp', dependencies=['props/base'])
        key = self.key()
        (base / 'mesh.hpp').write_text('// changed')
        self.assertNotEqual(key, self.key())
        self.model('props/base', dependencies=['props/lamp'])
        with self.assertRaisesRegex(ValueError, 'props/lamp -> props/base -> props/lamp'):
            self.key()

    def test_invalid_declarations(self):
        for text in ('{}', '["../lamp"]', '["props/lamp","props/lamp"]', '[null]'):
            self.manifest.write_text(text)
            with self.subTest(text=text), self.assertRaises(ValueError):
                self.key()
        self.manifest.write_text('["props/lamp"]')
        for change in (dict(id='other'), dict(unit='inch'), dict(version=True), dict(extra=1),
                       dict(anchors={'Grip': [1, 0]}), dict(anchors={'Grip': [0, 1, float('inf')]}),
                       dict(source='../mesh.hpp'), dict(files='other.hpp'), dict(slots=['Missing']),
                       dict(anchors={'class': [0, 0, 0]}),
                       dict(materials=['shade.json'], slots=['Shade'], anchors={'Gold': [0, 0, 0]})):
            self.model('props/lamp', **change)
            with self.subTest(change=change), self.assertRaisesRegex(ValueError, 'props/lamp'):
                self.key()

    def test_reserved_namespace_and_duplicate_fields(self):
        self.model('props/shader')
        self.manifest.write_text('["props/shader"]')
        with self.assertRaisesRegex(ValueError, '保留名称'):
            self.key()
        self.manifest.write_text('["props/lamp"]')
        (self.lamp / 'shade.json').write_text('{"slots":[],"slots":["Shade"]}')
        with self.assertRaisesRegex(ValueError, '重复字段'):
            self.key()

    def test_duplicate_model_names_and_path_escape(self):
        self.model('sets/lamp')
        self.manifest.write_text('["props/lamp","sets/lamp"]')
        with self.assertRaisesRegex(ValueError, '重复.*lamp'):
            self.key()
        self.manifest.write_text('["props/lamp"]')
        outside = self.root / 'outside.hpp'
        outside.touch()
        try:
            (self.lamp / 'link.hpp').symlink_to(outside)
        except OSError:
            self.skipTest('symlinks unavailable')
        self.model('props/lamp', source='link.hpp')
        with self.assertRaisesRegex(ValueError, '越界'):
            self.key()

    def test_header_is_stable_and_dependencies_precede_consumers(self):
        from renderer.models import Assets

        self.model('sets/table', dependencies=['props/lamp'])
        self.manifest.write_text('["sets/table", "props/lamp"]')
        output = self.root / 'build'
        Assets(self.scene).generate(output)
        header = output / 'windfilm_assets.hpp'
        text = header.read_text()
        self.assertLess(text.index('props/lamp/mesh.hpp'), text.index('sets/table/mesh.hpp'))
        self.assertEqual(text.count('props/lamp/mesh.hpp'), 1)
        for token in ('Vec3 Grip', 'enum Paint { Shade }', 'lamp_Gold', 'lamp_Shade',
                      'lamp_Grip', 'models/props/lamp/paint.wgsl'):
            self.assertIn(token, text)
        stamp = header.stat().st_mtime_ns
        Assets(self.scene).generate(output)
        self.assertEqual(stamp, header.stat().st_mtime_ns)

    @unittest.skipUnless(shutil.which('cmake'), 'requires CMake and C++20')
    def test_capture_uses_generated_geometry_and_shader(self):
        # Build the real capture target in a temporary library, without a GPU or Dawn.
        web = Path(__file__).resolve().parents[1] / 'web'
        build = self.root / 'build'
        (self.root / 'renderer/shaders').mkdir()
        (self.root / 'renderer/shaders/common.wgsl').touch()
        (self.lamp / 'mesh.hpp').write_text('''
            namespace windfilm::assets::lamp {
            inline void draw() { panel(Grip, X, Y, Shade); }
            }
        ''')
        (self.scene / 'film.cpp').write_text('''
            #include "film.hpp"
            #include "model.hpp"
            #include "windfilm_assets.hpp"
            namespace windfilm {
            FilmInfo describe() { return {"test",256,128,1}; }
            void render(Renderer& r) {
                assets::lamp::draw();
                if (Model::bake(r.gpu,1).count != 6) throw std::runtime_error("mesh");
                r.gpu.loadSource(assets::shader());
            }
            }
        ''')
        sp.check_call(['cmake', '-S', web, '-B', build, f'-Dscene={self.scene.as_posix()}'], stdout=sp.DEVNULL)
        sp.check_call(['cmake', '--build', build, '--parallel', '2'], stdout=sp.DEVNULL)
        binary = build / 'bin' / ('capture.exe' if os.name == 'nt' else 'capture')
        sp.check_call([binary, '--frame', '0'], cwd=self.root, stdout=sp.DEVNULL,
                      env=dict(os.environ, WINDFILM_CAPTURE=str(build)))
        shader = (build / 'scene.wgsl').read_text()
        self.assertIn('const lamp_Shade: i32 = 0;', shader)
        self.assertIn('// gold', shader)
