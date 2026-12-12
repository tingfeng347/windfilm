"""Exercise device selection without requiring the CI host to own a particular GPU."""
import contextlib
import io
import subprocess
import unittest
from pathlib import Path
from unittest.mock import patch

from renderer import encode


class EncoderSelection(unittest.TestCase):
    info = dict(width=4096, height=2160, deep=True, fps=24)

    def choose(self, platform, codecs, requested='auto', fail=()):
        offered = b''.join(b' V....D ' + codec.encode() + b' dummy\n' for codec in codecs)
        attempted = []

        def check(options, info):
            self.assertIs(info, self.info)
            codec = options[options.index('-c:v') + 1]
            attempted.append(codec)
            if codec in fail:
                raise subprocess.CalledProcessError(1, 'ffmpeg', stderr=b'driver rejected Main10')

        with patch.object(encode.sys, 'platform', platform), \
                patch.object(encode.sp, 'check_output', return_value=offered), \
                patch.object(encode, 'test_encoder', side_effect=check), \
                contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
            settings = encode.hevc(requested, self.info)
        return attempted, settings

    def test_platform_order_and_software_fallback(self):
        for platform, hardware in [('darwin', 'hevc_videotoolbox'),
                                   ('win32', 'hevc_amf'), ('linux', 'hevc_nvenc')]:
            with self.subTest(platform=platform):
                attempts, options = self.choose(platform, ['libx265', hardware])
                self.assertEqual(attempts, [hardware])
                self.assertIn('format=p010le', options[options.index('-vf') + 1])
                attempts, options = self.choose(platform, ['libx265', hardware], fail=[hardware])
                self.assertEqual(attempts, [hardware, 'libx265'])
                self.assertIn('format=yuv420p10le', options[options.index('-vf') + 1])

    def test_hybrid_laptop_and_explicit_selection(self):
        codecs = ['hevc_qsv', 'hevc_nvenc', 'libx265']
        calls, _ = self.choose('win32', codecs, fail=['hevc_nvenc'])
        self.assertEqual(calls, ['hevc_nvenc', 'hevc_qsv'])
        calls, _ = self.choose('win32', codecs, requested='libx265')
        self.assertEqual(calls, ['libx265'])
        with self.assertRaisesRegex(RuntimeError, 'driver rejected'):
            self.choose('win32', codecs, requested='hevc_nvenc', fail=['hevc_nvenc'])
        with self.assertRaisesRegex(RuntimeError, 'hevc_qsv'):
            self.choose('win32', ['hevc_qsv_extra', 'libx265'], requested='hevc_qsv')

    def test_vaapi_uploads_to_a_render_node(self):
        with patch.object(Path, 'glob', return_value=[Path('/dev/dri/renderD129')]):
            calls, options = self.choose('linux', ['libx265', 'hevc_vaapi'])
        self.assertEqual(calls, ['hevc_vaapi'])
        self.assertTrue(options[options.index('-vf') + 1].endswith(',hwupload'))
        self.assertEqual(options[options.index('-vaapi_device') + 1], str(Path('/dev/dri/renderD129')))

    def test_probe_rejects_silent_depth_downgrade(self):
        stream = dict(codec_name='hevc', width=4096, height=2160,
                      pix_fmt='yuv420p', avg_frame_rate='24/1')
        with patch.object(encode.sp, 'run') as run, patch.object(encode, 'check_frames', return_value=stream):
            with self.assertRaisesRegex(ValueError, '位深'):
                encode.test_encoder([], self.info)
            self.assertIn('color=black:s=4096x2160:r=24,format=rgba64le', run.call_args.args[0])
