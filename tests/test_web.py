import base64
import gzip
import json
from pathlib import Path
import re
import shutil
import struct
import tempfile
import unittest
from unittest.mock import patch

import render
from web.export import blocks, chapters, collection, export, recording


def unpack(page, name):
    encoded = re.search(fr'id="{name}" type="text/plain">([^<]+)</script>', page)[1]
    return gzip.decompress(base64.b64decode(encoded))


class WebExport(unittest.TestCase):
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

    def test_large_mesh_bytes_round_trip(self):
        for kind, stride in [('INDEX', 4), ('STORAGE', 48)]:
            raw = b''.join(i.to_bytes(stride, 'little') for i in range(70000))
            data = dict(buffers={1: [kind, -1, 0, len(raw), False]},
                        setup=[], frames=[[['present', 5]]])
            with tempfile.TemporaryDirectory() as folder:
                source = Path(folder) / 'assets.bin'
                source.write_bytes(raw)
                page = blocks(data, source)
            encoded = re.search(fr'data-stride="{stride}">([^<]+)', page)[1]
            lanes = gzip.decompress(base64.b64decode(encoded))
            restored = bytearray(len(raw))
            for lane in range(stride):
                restored[lane::stride] = lanes[lane*70000:(lane+1)*70000]
            self.assertEqual(raw, restored)

    def test_rejects_missing_frame_end(self):
        with self.assertRaises(ValueError):
            recording(b'["frame",0]\n["pass"]', 1)

    @unittest.skipUnless(shutil.which('cmake'), 'requires CMake and C++20')
    def test_capture_without_gpu(self):
        with tempfile.TemporaryDirectory() as folder:
            target = export(render.ROOT / 'tests', Path(folder), None, render.dimensions)
            page = target.read_text('utf8')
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
            self.assertEqual(struct.unpack_from('<4f', assets, buffer[2]), (index, 0, 1, 1))

    @unittest.skipUnless(shutil.which('cmake'), 'requires CMake and C++20')
    def test_starter_has_full_animation_and_two_pixel_sizes(self):
        starter = render.ROOT / '.agents/skills/windfilm/assets'
        with tempfile.TemporaryDirectory() as folder:
            page = export(starter, Path(folder), None, render.dimensions).read_text('utf8')
        scene = json.loads(unpack(page, 'scene'))
        self.assertEqual((scene['width'], scene['height']), (3840, 2160))
        frames = [frame for index in range(len(scene['batches']))
                  for frame in json.loads(unpack(page, f'frames-{index}'))]
        self.assertEqual(len(frames), 192)
        self.assertTrue(all(sum(command[0] == 'present' for command in frame) == 1 for frame in frames))
        live = scene['motion']
        self.assertEqual((live['width'], live['height']), (2560, 1440))
        self.assertEqual(len(live['batches']), len(scene['batches']))
        self.assertEqual(len(json.loads(unpack(page, 'live-frames-0'))), live['batchSize'])
        self.assertEqual([shot['frame'] for shot in scene['shots']], [0, 96])
        self.assertTrue(any(buffer[0] == 'CAMERA' for buffer in scene['buffers'].values()))
