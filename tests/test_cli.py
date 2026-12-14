"""Interface contracts used by both native builds and the export script."""
import contextlib
import io
from pathlib import Path
import struct
import tempfile
import unittest
from unittest.mock import patch

import render
from renderer import encode
from renderer.build import find_cmake


class Commands(unittest.TestCase):
    @patch('renderer.build.sys.platform', 'win32')
    @patch('renderer.build.shutil.which', return_value=None)
    def test_visual_studio_cmake(self, which):
        with patch.object(Path, 'is_file', return_value=False), self.assertRaisesRegex(RuntimeError, 'Visual Studio'):
            find_cmake()
        tool = r'C:\Visual Studio\bin\cmake.exe'
        with patch.object(Path, 'is_file', return_value=True), patch('renderer.build.sp.check_output', return_value=tool + '\r\n'):
            self.assertEqual(find_cmake(), tool)

    def test_listing_requires_no_build_or_gpu(self):
        output = io.StringIO()
        with patch('render.build') as build, contextlib.redirect_stdout(output):
            render.main(['list'])
        build.assert_not_called()
        self.assertEqual(output.getvalue().splitlines(), render.films())
        self.assertIsNone(render.options(['build']).name)

    def test_preserves_frame_order(self):
        film = render.films()[0]
        args = render.options(['still', film, '35', '0', '5', '--samples', '1'])
        self.assertEqual(args.frames, [35, 0, 5])
        self.assertEqual(args.samples, 1)

    def test_invalid_combinations(self):
        film = render.films()[0]
        for args in (['build', '../renderer'], ['movie', film, '--preview', '--resume'],
                     ['panorama', film, '--width', '1025'], ['panorama', film, '--width', '0'],
                     ['panorama', film, '--viewer', '--frame', '0'],
                     ['verify', film, '--preview', '--panorama'],
                     ['movie', film, '--width', '512'], ['still', film, '1', '--samples', '0'],
                     ['movie', film, '--samples', '129'], ['movie', film, '--compat', '--samples', '1']):
            with self.subTest(args=args), contextlib.redirect_stderr(io.StringIO()), self.assertRaises(SystemExit):
                render.options(args)

    def test_even_dimensions(self):
        for w, h, expected in [(4096, 2160, 236), (3840, 2160, 252), (4032, 1728, 192)]:
            info = {'width': w, 'height': h}
            self.assertEqual(render.dimensions(info, 448), (448, expected))
            with self.assertRaises(ValueError):
                render.dimensions(info, 447)


def box(kind, data):
    return struct.pack('>I4s', len(data) + 8, kind) + data


class Export(unittest.TestCase):
    def test_subtitle_starts_disabled_without_changing_video(self):
        def track(kind, enabled):
            tkhd = box(b'tkhd', bytes([0, 0, 0, 2 + enabled]))
            hdlr = box(b'hdlr', bytes(8) + kind)
            return box(b'trak', tkhd + box(b'mdia', hdlr))

        video = track(b'vide', True)
        with tempfile.TemporaryDirectory() as path:
            file = Path(path) / '中文字幕.mp4'
            file.write_bytes(box(b'moov', video + track(b'sbtl', True)))
            for _ in range(2):
                encode.disable_caption(file)
                self.assertEqual(file.read_bytes(), box(b'moov', video + track(b'sbtl', False)))
            for count in (0, 2):
                data = box(b'moov', video + track(b'sbtl', True) * count)
                file.write_bytes(data)
                with self.assertRaisesRegex(ValueError, f'找到 {count} 条'):
                    encode.disable_caption(file)
                self.assertEqual(file.read_bytes(), data)

    def test_malformed_boxes_are_rejected(self):
        with self.assertRaises(ValueError):
            list(encode.children(struct.pack('>I4s', 9, b'moov'), 0, 8, b'moov'))

    def test_resume_rejects_stale_or_damaged_reels(self):
        with tempfile.TemporaryDirectory() as path, patch.object(encode, 'check_frames') as check:
            segment = Path(path) / '000024.mp4'
            self.assertFalse(encode.reusable(segment, 'key', 48))
            segment.write_bytes(b'encoded frames')
            segment.with_suffix('.sha256').write_text('key ' + encode.digest(segment))
            self.assertTrue(encode.reusable(segment, 'key', 48))
            check.assert_called_once_with(segment, 48)
            self.assertFalse(encode.reusable(segment, 'other', 48))
            check.side_effect = ValueError('wrong frame count')
            self.assertFalse(encode.reusable(segment, 'key', 47))
            segment.write_bytes(b'damaged')
            check.reset_mock()
            self.assertFalse(encode.reusable(segment, 'key', 48))
            check.assert_not_called()

    def test_missing_bt709_tag_rejects_export(self):
        video = {'codec_type': 'video', 'nb_frames': '720', 'color_space': 'bt709'}
        with patch.object(encode, 'probe', return_value={'streams': [video]}):
            with self.assertRaisesRegex(ValueError, 'BT.709'):
                encode.check_frames('preview.mp4', 720)


if __name__ == '__main__':
    unittest.main()
