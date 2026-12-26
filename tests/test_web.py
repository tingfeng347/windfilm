import base64
import gzip
import hashlib
import json
from pathlib import Path
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

import render
from web import glsl
from web.export import blocks, chapters, collection, export, opening, recording


def unpack(page, name):
    encoded = re.search(fr'id="{name}" type="text/plain">([^<]+)</script>', page)[1]
    return gzip.decompress(base64.b64decode(encoded))


class WebExport(unittest.TestCase):
    def test_tint_requires_glsl_output_format(self):
        with patch.dict('os.environ', WINDFILM_TINT=sys.executable), \
                patch.object(subprocess, 'check_output') as probe:
            probe.return_value = b'--format <wgsl|hlsl>\r\n--glsl-desktop'
            self.assertIsNone(glsl.compiler())
            probe.return_value = b'--format <wgsl|glsl>'
            self.assertEqual(glsl.compiler(), Path(sys.executable))
            probe.side_effect = OSError()
            self.assertIsNone(glsl.compiler())

    def test_tint_help_can_exit_with_status_one(self):
        with patch.dict('os.environ', WINDFILM_TINT=sys.executable), \
                patch.object(subprocess, 'check_output') as probe:
            usage = b'Usage: tint [options] <input-file>\n--format <none|wgsl|ir|glsl>  Output format.'
            probe.side_effect = subprocess.CalledProcessError(1, 'tint', output=usage)
            self.assertEqual(glsl.compiler(), Path(sys.executable))
            probe.side_effect = subprocess.CalledProcessError(1, 'tint', output=b'--format <hlsl>\n--glsl-desktop')
            self.assertIsNone(glsl.compiler())
            probe.side_effect = subprocess.CalledProcessError(2, 'tint', output=usage)
            self.assertIsNone(glsl.compiler())

    def test_webgl_bundle_matches_only_its_shader_and_bindings(self):
        with tempfile.TemporaryDirectory() as folder, patch.object(glsl, 'ROOT', Path(folder)), \
                patch.dict('os.environ', WINDFILM_WRITE_GLSL='1'), \
                patch.object(subprocess, 'check_output', return_value='#version 310 es\nvoid main() {}'):
            stages = glsl.shaders('tint', 'source', {'vs', 'fs'}, {2, 3})
            shutil.copytree(Path(folder) / 'build/shaders', Path(folder) / 'web/shaders')
            with patch.dict('os.environ', WINDFILM_WRITE_GLSL='0'):
                self.assertEqual(glsl.shaders(None, 'source', {'fs', 'vs'}, {3, 2}), stages)
                for args in [('edited', {'vs', 'fs'}, {2, 3}), ('source', {'vs'}, {2, 3}),
                             ('source', {'vs', 'fs'}, {2})]:
                    with self.assertRaisesRegex(ValueError, 'Tint'):
                        glsl.shaders(None, *args)

    def test_openings_are_self_contained_and_specific_to_the_film(self):
        template = (render.ROOT / 'web/index.html').read_text('utf8')
        scenes = [render.FILMS / name for name in
                  ('last-jump', 'before-rain', 'knock-back', 'sunrise-mechanic')]
        scenes.append(render.ROOT / '.agents/skills/windworld/assets')
        posters = set()
        for scene in scenes:
            page = opening(template, scene)
            images = re.findall(r'data:image/webp;base64,([^"]+)', page)
            self.assertEqual(len(images), 2)
            for image in images:
                self.assertEqual(base64.b64decode(image, validate=True)[8:12], b'WEBP')
                posters.add(image)
            self.assertNotIn('/*OPENING_CSS*/', page)
        self.assertEqual(len(posters), 2 * len(scenes))
        self.assertNotIn('<picture', opening(template, render.FILMS / 'new-scene'))

    def test_direct_script_forwards_to_render(self):
        script = render.ROOT / 'web/export.py'
        help_text = subprocess.check_output([sys.executable, '-I', script, '--help'])
        self.assertIn(b'--width', help_text)

    def test_webgl_storage_skips_compute_and_preserves_vec3_padding(self):
        source = """struct Vertex { pos: vec3f, color: vec4f, }
@binding(1) var<storage, read> vertices: array<Vertex>;
@binding(26) var<storage, read> timeline: array<f32>;
fn fetch(i: u32) -> Vertex { return vertices[i]; }
"""
        translated = glsl.storage_textures(source, {'vertices': 1, 'timeline': 26}, {1})
        self.assertIn('@binding(1) var vertices: texture_2d<f32>', translated)
        self.assertIn('let base = i * 2u', translated)
        self.assertIn('Vertex(wfRead_verticesTexel(base + 0u).xyz, wfRead_verticesTexel(base + 1u))', translated)
        self.assertIn('return wfRead_vertices(u32(i))', translated)
        self.assertIn('var<storage, read> timeline: array<f32>', translated)
        with self.assertRaisesRegex(ValueError, 'timeline'):
            glsl.storage_textures(source, {'timeline': 26}, {26})

    def test_packed_storage_restores_floats_and_preserves_integer_words(self):
        source = """struct Point { pos: vec4f, uv: vec2f, normal: u32, tone: u32 }
@binding(9) var<storage,read> mesh: array<Point>;
@binding(1) var<storage, read> joints: array<vec4f>;
fn fetch(i: u32) -> Point { return mesh[i + 2u]; }
"""
        translated = glsl.storage_textures(source, {'mesh': 9, 'joints': 1}, {1, 9})
        self.assertIn('@binding(9) var mesh: texture_2d<u32>', translated)
        self.assertIn('@binding(1) var joints: texture_2d<f32>', translated)
        self.assertIn('fn wfRead_meshTexel(i: u32) -> vec4u', translated)
        self.assertIn('let a = wfRead_meshTexel(2u * i)', translated)
        self.assertIn('let b = wfRead_meshTexel(2u * i + 1u)', translated)
        self.assertIn('Point(bitcast<vec4f>(a), bitcast<vec2f>(b.xy), b.z, b.w)', translated)
        self.assertIn('return wfRead_mesh(u32(i + 2u))', translated)
        with self.assertRaisesRegex(ValueError, 'mesh'):
            glsl.storage_textures(source.replace('tone: u32', 'tone: vec3f'), {'mesh': 9}, {9})

        # Custom strides cannot be fetched as two adjacent 16-byte words.
        with self.assertRaisesRegex(ValueError, 'mesh'):
            glsl.storage_textures(source.replace('uv: vec2f', '@size(16) uv: vec2f'), {'mesh': 9}, {9})

    def test_unsigned_storage_marks_only_its_own_binding(self):
        stage = glsl.es300("""#version 310 es
uniform highp usampler2D v_mesh;
uniform highp sampler2D v_joints;
uniform highp sampler2D f_color_linearClamp;""",
                           {'mesh': 9, 'joints': 1, 'color': 12, 'linearClamp': 4})
        self.assertEqual(stage['textures'], {'v_mesh': [9, None, 'uint'], 'v_joints': [1, None],
                                              'f_color_linearClamp': [12, 4]})

    def test_webgl_shader_bindings_and_depth_range(self):
        stage = glsl.es300("""#version 310 es
layout(binding = 0, std140)
uniform v_shot_block_ubo { vec4 position; };
uniform highp sampler2D f_tex0_linearClamp;
uniform highp sampler2D v_vertices;
layout(location = 0) uniform uint tint_immediates[2];
gl_FragDepth = clamp(z, uintBitsToFloat(tint_immediates[0u]), uintBitsToFloat(tint_immediates[1u]));""",
                           dict(shot=0, tex0=8, linearClamp=4, vertices=1))
        self.assertTrue(stage['code'].startswith('#version 300 es'))
        self.assertIn('clamp(z, 0.0, 1.0)', stage['code'])
        self.assertNotIn('tint_immediates', stage['code'])
        self.assertEqual(stage['blocks'], {'v_shot_block_ubo': 0})
        self.assertEqual(stage['textures'], {'f_tex0_linearClamp': [8, 4], 'v_vertices': [1, None]})

    def test_standalone_does_not_build_native(self):
        name = render.films()[0]
        with patch('render.export_web') as web, patch('render.build') as native:
            render.main(['web', name, '--width', '512'])
        web.assert_called_once_with(name, 512)
        native.assert_not_called()

    def test_web_uses_default_resolution_pair(self):
        name = render.films()[0]
        self.assertIsNone(render.options(['web', name]).width)

    def test_web_without_name_exports_collection(self):
        with patch('web.export.collection') as group, patch('render.require'), patch('builtins.print'):
            render.main(['web'])
        group.assert_called_once_with([render.FILMS / name for name in render.films()],
                                      render.OUT / 'web', None, render.dimensions)

    def test_collection_selects_and_escapes_each_film(self):
        scenes = [Path('a'), Path('b')]
        prepared = [(Path('capture'), {'title': title}) for title in ('A & B', '<B>')]
        with tempfile.TemporaryDirectory() as folder, patch('web.export.prepare', side_effect=prepared), \
                patch('web.export.package', side_effect=lambda *args: args[-1]):
            root = Path(folder)
            home = collection(scenes, root, None, render.dimensions)
            self.assertEqual(home, root / 'index.html')
            self.assertIn('value="index.html" selected>A &amp; B', home.read_text('utf8'))
            self.assertIn('value="scene-b.html">&lt;B&gt;', home.read_text('utf8'))
            other = (root / 'scene-b.html').read_text('utf8')
            self.assertIn('value="scene-b.html" selected>&lt;B&gt;', other)
            self.assertIn('value="index.html">A &amp; B', other)

    def test_combined_preview(self):
        name = render.films()[0]
        with patch('render.export_web') as web, patch('render.build'), patch('render.require'), \
                patch('render.Film') as film, patch('render.encode.preview') as preview:
            film.return_value.info = dict(width=512, height=256)
            render.main(['movie', name, '--preview', '--width', '512', '--web'])
        preview.assert_called_once_with(film.return_value, (512, 256), 2)
        web.assert_called_once_with(name)

    def test_all_visible_frames_and_shots(self):
        info = dict(frames=120, cutBlack=115, cuts=[55, 90, 115])
        visible, shots, explore = chapters(info, {})
        self.assertEqual(visible, 115)
        self.assertEqual([shot['frame'] for shot in shots], [0, 55, 90])
        self.assertEqual([shot['still'] for shot in shots], [27, 72, 102])
        self.assertIsNone(explore)
        settings = dict(shots=[dict(frame=0, title='雨', still=9), dict(frame=40, title='云', floor=3)],
                        floor=0.2, explore=dict(frame=97, title='驾驶'))
        visible, shots, explore = chapters(info, settings)
        self.assertEqual([shot['floor'] for shot in shots], [0.2, 3])
        self.assertEqual(explore['frame'], 97)
        self.assertEqual(shots[0]['still'], 9)
        self.assertEqual(visible, 115)
        for options in [[], {'shots': []}, {'shots': [dict(frame=1, title='a')]},
                        {'explore': dict(frame=115, title='a')}, {'floor': float('inf')},
                        {'shots': [dict(frame=0, title='a', still=5), dict(frame=5, title='b')]}]:
            with self.subTest(options=options), self.assertRaises(ValueError):
                chapters(info, options)

    def test_batches_preserve_shared_mesh_and_rebase_frame_data(self):
        lines = b'["buffer",1,"STORAGE",1,0,8]\n'
        for frame in (0, 1):
            lines += (f'["frame",{frame}]\n["buffer",{frame+2},"CAMERA",0,{8+4*frame},4]\n'
                      f'["draw","v","f",0,0,0,3,1,0,0,[1,1,[0,-1,0]],[0,{frame+2},[0,-1,0]]]\n'
                      '["present",5]\n').encode()
        data = recording(lines, 2)
        with tempfile.TemporaryDirectory() as directory:
            source = Path(directory) / 'assets.bin'
            source.write_bytes(b'meshdataaaaabbbb')
            page = blocks(data, source, batch_size=1, block_bytes=4)
        self.assertEqual(data['batches'], [[0, 1], [0, 2]])
        self.assertEqual(data['buffers'][3][2:], [0, 4, True, 2])
        self.assertEqual(unpack(page, 'assets-0'), b'meshdata')
        self.assertEqual(unpack(page, 'assets-2'), b'bbbb')
        self.assertEqual(json.loads(unpack(page, 'frames-1'))[0][-1], ['present', 5])

    def test_first_person_can_bypass_aperture_at_the_source(self):
        lines = (b'["frame",0]\n["pass",[7,0,0],[0,-1,0],0,0]\n'
                 b'["draw","screen","aperture",0,0,0,3,1,0,0,[8,0,[4,-1,0]]]\n["end"]\n["present",5]')
        commands = recording(lines, 1)['frames'][0]
        self.assertEqual(commands[0][-1], [4, -1, 0])

    @unittest.skipUnless(shutil.which('node'), 'Node.js required')
    def test_seek_directly_to_shared_index_block(self):
        first = b''.join(struct.pack('<I', (i * 17) % 50001) for i in range(90000))
        second = first[:320000] + first[4000:64000]
        data = dict(buffers={1: ['INDEX', -1, 0, len(first), True],
                             2: ['INDEX', -1, len(first), len(second), True]},
                    setup=[], frames=[[['present', 5]]])
        with tempfile.TemporaryDirectory() as folder:
            source = Path(folder) / 'assets.bin'
            source.write_bytes(first + second)
            page = blocks(data, source)
        self.assertIn('data-head="320000" data-base="0"', page)
        self.assertIn('data-delta="1"', page)
        run = r"""
const page = require('node:fs').readFileSync(0,'utf8');
const document = {querySelector() {}, getElementById(id) {
  const [attrs, textContent] = page.split('id="'+id+'"')[1].split('<')[0].split('>');
  const dataset = Object.fromEntries(Array.from(attrs.matchAll(/data-(\w+)="(\d+)"/g),m=>[m[1],m[2]]));
  return {textContent, dataset};
}};
"""
        run += (render.ROOT / 'web/runtime.js').read_text()
        run += """
const block = n => unpack('assets-'+n, block);
block(1).then(bytes => process.stdout.write(new Uint8Array(bytes)));
"""
        self.assertEqual(second, subprocess.check_output(['node', '-e', run], input=page.encode()))

    def test_large_mesh_bytes_round_trip(self):
        for kind, stride in [('INDEX', 4), ('STORAGE', 32), ('STORAGE', 48), ('STORAGE', 64)]:
            raw = b''.join(i.to_bytes(stride, 'little') for i in range(70000))
            data = dict(buffers={1: [kind, -1, 0, len(raw), False]},
                        setup=[], frames=[[['present', 5]]])
            with tempfile.TemporaryDirectory() as folder:
                source = Path(folder) / 'assets.bin'
                source.write_bytes(raw)
                page = blocks(data, source)
            encoded = re.search(fr'data-stride="{stride}"(?: data-delta="1")?>([^<]+)', page)[1]
            lanes = gzip.decompress(base64.b64decode(encoded))
            restored = bytearray(len(raw))
            for lane in range(stride):
                restored[lane::stride] = lanes[lane*70000:(lane+1)*70000]
            if 'data-delta="1"' in page:
                self.assertEqual(kind, 'INDEX')
                previous = 0
                for offset in range(0, len(restored), 4):
                    previous = (previous + struct.unpack_from('<I', restored, offset)[0]) & 0xffffffff
                    struct.pack_into('<I', restored, offset, previous)
            self.assertEqual(raw, restored)

    @unittest.skipUnless(shutil.which('node'), 'requires Node.js')
    def test_vertex_dictionary_preserves_bytes_and_order(self):
        # Include non-float bit patterns and repeat records at different distances.
        raw = b''.join(hashlib.sha256(str((i*i) % 1009).encode()).digest() for i in range(20003))
        data = dict(buffers={1: ['STORAGE', 1, 0, len(raw), False]}, setup=[], frames=[[['present', 5]]])
        with tempfile.TemporaryDirectory() as folder:
            source = Path(folder) / 'assets.bin'
            source.write_bytes(raw)
            page = blocks(data, source)
        stride, count, encoded = re.search(r'data-stride="(\d+)" data-records="(\d+)">([^<]+)', page).groups()
        run = """
const source = require('node:fs').readFileSync(0,'utf8');
const document = {querySelector() {}, getElementById() {
  return {textContent:source,dataset:{stride:process.argv[1],records:process.argv[2]}};
}};
"""
        run += (render.ROOT / 'web/runtime.js').read_text()
        run += "\nunpack('assets-0').then(bytes => process.stdout.write(new Uint8Array(bytes)));"
        restored = subprocess.check_output(['node','-e',run,stride,count], input=encoded.encode())
        self.assertEqual(raw, restored)

    @unittest.skipUnless(shutil.which('node'), 'requires Node.js')
    def test_web_noise_matches_native_mt19937(self):
        source = (render.ROOT / 'web/noise.js').read_text()
        # SHA-256 of all 512*512 little-endian words from std::mt19937(seed).
        expected = {
            83: '8d660c0e2769955039fb336aee349bccc66f2b6d6464a6d1c49455039a09627d',
            482: '48c8303bd071967729716edb5262f566c605f77693a5a6e325e5fa7ead90a881',
            467: '89913058f0009ad82fb4f11c59898bea7946c6ae17a8ab3d86a5bb9dc7a04a34',
        }
        for seed, digest in expected.items():
            image = subprocess.check_output(['node', '-e', source+f'\nprocess.stdout.write(noiseRGBA({seed}))'])
            self.assertEqual(hashlib.sha256(image).hexdigest(), digest)

    @unittest.skipUnless(shutil.which('node'), 'requires Node.js')
    def test_ship_geometry(self):
        subprocess.run(['node', 'tests/check-ship-geometry.cjs'], cwd=render.ROOT, check=True)

    @unittest.skipUnless(shutil.which('cmake'), 'requires CMake and C++20')
    def test_ship_playback(self):
        with tempfile.TemporaryDirectory() as folder, patch.object(glsl, 'compiler', return_value=None):
            page = export(render.ROOT / 'films/last-jump', Path(folder), None, render.dimensions).read_text('utf8')
        stages = json.loads(unpack(page, 'glsl'))
        self.assertTrue(stages)
        for stage in stages.values():
            self.assertTrue(stage['code'].startswith('#version 300 es'))
        scene = json.loads(unpack(page, 'scene'))
        self.assertEqual((scene['frameCount'], scene['fps'], scene['subframes']), (714, 24, 2))
        shared = {c[1]: c for c in scene['motion']['setup'] if c[0] == 'texture'}
        self.assertEqual([c[2] for c in scene['motion']['setup'] if c[0] == 'noise'], [83])
        self.assertEqual(next(c[5] for c in shared.values() if c[2:4] == [8192, 4096]), 1)
        for layer, width in [(scene, 4096), (scene['motion'], 2560), (scene['economy'], 1600)]:
            self.assertEqual(layer['width'], width)
            self.assertEqual(layer['prefix'], scene['prefix'])
            self.assertEqual(layer['batches'], scene['batches'])
            self.assertEqual(layer['subtracks'], scene['subtracks'])
            # Per-profile constants are restored before orbit controls or still jitter.
            camera = dict(layer['cameraWords'])
            for index, value in [(7, layer['height']/width), (28, width), (29, layer['height'])]:
                self.assertEqual(camera[index], struct.unpack('<I', struct.pack('<f', value))[0])
            def track_frames(track):
                return [frame for i in range(len(track['batches']))
                        for frame in json.loads(unpack(page, f"{track['prefix']}frames-{i}"))]
            extra, = layer['subtracks']
            whole, halves = track_frames(layer), track_frames(extra)
            self.assertEqual((len(whole), len(halves)), (715, 714))
            self.assertEqual(sum(c[:3] == ['draw', 'screen', 'downsample'] for c in whole[0]), 7)
            composite = next(c for c in whole[0] if c[:3] == ['draw', 'screen', 'composite'])
            history = next(view[0] for slot, _, view in composite[10:] if slot == 10)
            textures = {i: shared[i] for i in layer.get('sharedTextures', [])}
            textures.update({c[1]: c for c in layer['setup'] if c[0] == 'texture'})
            self.assertEqual(textures[history][2:4], [4096, 2160] if layer is scene else [1, 1])
            def camera_block(frame):
                draw = next(c for c in frame if c[:2] == ['draw', 'boxModel'])
                return layer['buffers'][str(draw[10][1])][-1]
            self.assertNotIn(camera_block(halves[0]), layer['batches'][0])
            self.assertNotIn(camera_block(whole[0]), extra['batches'][0])
            frames = [f for pair in zip(whole, halves) for f in pair] + [whole[-1]]
            def revision(frame):
                return next(c[6] for c in frames[frame] if c[0] == 'pass' and len(c) == 7)
            self.assertEqual(revision(0), revision(719))
            self.assertNotEqual(revision(720), revision(721))
            self.assertEqual(revision(1104), revision(1427))
            self.assertTrue(any(c[:3] == ['draw', 'screen', 'horizon'] for c in frames[-1]))
            for frame, background in [(whole[0], 'drawSky'), (whole[690], 'drawSky'), (whole[-1], 'horizon')]:
                sky = next(i for i, c in enumerate(frame) if c[:3] == ['draw', 'screen', background])
                self.assertEqual(frame[sky][3], 4)  # Read-only depth test, after opaque draws.
                self.assertEqual(frame[sky-1][2], 'material')
                self.assertEqual(frame[sky+1], ['end'])
            boxes = next(c for c in frames[0] if c[:2] == ['draw', 'boxModel'])
            self.assertEqual(boxes[6], 36)
            self.assertGreater(boxes[7], 10000)
            self.assertNotEqual(boxes[9], 0)
        self.assertEqual(set(scene['economy']['sharedTextures']) - set(scene['sharedTextures']), {history})
        self.assertTrue(set(scene['sharedTextures']).issubset(scene['economy']['sharedTextures']))
        self.assertTrue(scene['sharedTextures'])

    @unittest.skipUnless(shutil.which('node'), 'requires Node.js')
    def test_camera_collisions(self):
        subprocess.run(['node', render.ROOT / 'tests/check-collision.cjs'], check=True)

    def test_rejects_missing_frame_end(self):
        with self.assertRaises(ValueError):
            recording(b'["frame",0]\n["pass"]', 1)

    @unittest.skipUnless(shutil.which('cmake'), 'requires CMake and C++20')
    def test_capture_without_gpu(self):
        with tempfile.TemporaryDirectory() as folder, patch.object(glsl, 'compiler', return_value=None):
            target = export(render.ROOT / 'tests', Path(folder), None, render.dimensions)
            page = target.read_text('utf8')
            self.assertNotIn('id="glsl"', page)
            self.assertNotIn('WindFilm.webm', page)
            self.assertIn('async function webGPU(', page)
            self.assertNotIn('function cameraSlide(', page)
            self.assertNotIn('collision', json.loads(unpack(page, 'scene')))
            from web.export import package, prepare
            sample = Path(folder)
            collision = 'function createCollision() { return cameraSlide(({post}) => post(0,0,.2,0,3)); }'
            (sample / 'collision.js').write_text(collision, encoding='utf8')
            guarded = package(sample, *prepare(render.ROOT / 'tests'), None, render.dimensions)
            self.assertTrue(json.loads(unpack(guarded, 'scene'))['collision'])
            self.assertIn('function cameraSlide(', guarded)
            self.assertIn(collision, guarded)
            with self.assertRaisesRegex(RuntimeError, 'Tint'):
                export(render.ROOT / 'tests', Path(folder), None, render.dimensions, demo=True)
        scene = json.loads(unpack(page, 'scene'))
        assets = unpack(page, 'assets-0')
        frames = json.loads(unpack(page, 'frames-0'))
        self.assertEqual(scene['title'], 'test')
        self.assertIn('fn grade(', scene['shader'])
        self.assertEqual(len(frames), 2)
        self.assertEqual(scene['frameCount'], 2)
        self.assertNotIn('type="range"', page)
        self.assertNotIn('id="timeline"', page)
        self.assertNotIn('id="scenes"', page)
        self.assertNotIn('/*NAVIGATION*/', page)
        for index, commands in enumerate(frames):
            self.assertEqual(commands[-1][0], 'present')
            composite = next(command for command in commands if command[:3] == ['draw','screen','composite'])
            buffer = scene['buffers'][str(composite[10][1])]
            self.assertEqual(buffer[0], 'CAMERA')
            # The test scene's color follows the four camera vectors.
            self.assertEqual(struct.unpack_from('<4f', assets, buffer[2] + 64), (index, 0, 1, 1))

    @unittest.skipUnless(shutil.which('cmake'), 'requires CMake and C++20')
    def test_starter_has_full_animation_and_half_frames(self):
        starter = render.ROOT / '.agents/skills/windworld/assets'
        with tempfile.TemporaryDirectory() as folder, patch.object(glsl, 'compiler', return_value=None):
            page = export(starter, Path(folder), None, render.dimensions).read_text('utf8')
        self.assertTrue(json.loads(unpack(page, 'glsl')))
        scene = json.loads(unpack(page, 'scene'))
        self.assertEqual((scene['width'], scene['height']), (3840, 2160))
        frames = [frame for index in range(len(scene['batches']))
                  for frame in json.loads(unpack(page, f'frames-{index}'))]
        self.assertEqual(len(frames), 192)
        self.assertEqual(scene['subframes'], 2)
        self.assertEqual(len(scene['subtracks'][0]['batches']), len(scene['batches']))
        self.assertNotEqual(unpack(page, 'sub1-frames-0'), unpack(page, 'frames-0'))
        self.assertTrue(all(sum(command[0] == 'present' for command in frame) == 1 for frame in frames))
        live = scene['motion']
        self.assertEqual((live['width'], live['height']), (2560, 1440))
        self.assertEqual(len(live['batches']), len(scene['batches']))
        self.assertEqual(len(json.loads(unpack(page, live['prefix'] + 'frames-0'))), live['batchSize'])
        self.assertEqual([shot['frame'] for shot in scene['shots']], [0, 96])
        self.assertTrue(any(buffer[0] == 'CAMERA' for buffer in scene['buffers'].values()))
