"""Exercise device selection and video output without requiring a GPU."""
import contextlib
import io
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch

from renderer import encode


@unittest.skipUnless(shutil.which('ffmpeg') and shutil.which('ffprobe'), 'requires FFmpeg')
class VideoOutput(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.encoder = subprocess.run(encode.FFMPEG + ['-h', 'encoder=libx264'],
                                     stdout=subprocess.PIPE, stderr=subprocess.PIPE).stdout
        if b'yuv420p' not in cls.encoder:
            raise unittest.SkipTest('requires libx264')

    def test_segment_boundaries_follow_frame_clock(self):
        if b'libx265' not in subprocess.check_output(encode.FFMPEG + ['-encoders']):
            self.skipTest('requires libx265')
        # Match NVENC's three-frame decode delay. A four-frame edit list can
        # then report 166 ms even though the frame clock spans 166 2/3 ms.
        def pipe(size, samples, frames, options, **kwargs):
            subprocess.run(encode.FFMPEG + [
                '-f', 'lavfi', '-i', 'color=blue:size=64x64:rate=24',
                '-frames:v', frames[-1], '-bsf:v', 'setts=dts=DTS-1:pts=PTS', *options], check=True)

        with tempfile.TemporaryDirectory() as directory, patch.object(encode, 'fingerprint', return_value='test'):
            root = Path(directory)
            info = dict(title='sample', width=64, height=64, fps=24, frames=12, cuts=[4, 8],
                        deep=False, samples=1)
            film = SimpleNamespace(source=root / 'sample', binary=root / 'native/bin/sample', pipe=pipe, info=info)
            args = SimpleNamespace(encoder='libx265', resume=False, samples=None)
            video = root / 'master.mp4'
            encode.master(film, args, video)
            pts = subprocess.check_output(['ffprobe', '-v', 'error', '-show_entries', 'packet=pts',
                                           '-of', 'csv=p=0', video])
            self.assertEqual(sorted(map(int, pts.split())), list(range(0, 12000, 1000)))

    def test_compat_preserves_ten_bit_black_after_downscaling(self):
        if b'yuv420p10le' not in self.encoder:
            self.skipTest('requires a 10-bit test source')
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            film = SimpleNamespace(source=root, output=root, info=dict(
                title='sample', width=4032, height=1728, frames=10, cutBlack=2))
            # Store two blue frames followed by the master's exact 10-bit black.
            source = ("color=blue:size=4032x1728:rate=24,format=yuv420p10le,"
                      "lutyuv=y=64:u=512:v=512:enable='gte(n,2)'")
            subprocess.run(encode.FFMPEG + [
                '-f', 'lavfi', '-i', source, '-frames:v', '10', '-vf', encode.COLOR,
                '-c:v', 'libx264', '-preset', 'ultrafast', '-qp', '0', *encode.BT709,
                root / 'sample-4K.mp4'], check=True)
            encode.movie(film, SimpleNamespace(compat=True))
            pixels = subprocess.check_output(encode.FFMPEG + [
                '-i', root / 'sample.mp4', '-vf', "select='eq(n,2)'", '-f', 'rawvideo', '-'])
            self.assertEqual(set(pixels[:2520*1080]), {16})
            self.assertEqual(set(pixels[2520*1080:]), {128})

    def test_preview_starts_clean_black_on_the_cut(self):
        # A dark gradient can leave chroma from the previous picture in predicted frames.
        w, h = 256, 128
        gradient = bytes(c for y in range(h) for x in range(w)
                         for c in (7*(x % 32), 7*(y % 32), 0, 255))
        raw = gradient * 2 + bytes(4*w*h) * 3

        def pipe(size, samples, frames, options):
            subprocess.run(encode.FFMPEG + [
                '-f', 'rawvideo', '-pixel_format', 'bgra', '-video_size', f'{w}x{h}',
                '-framerate', '24', '-i', '-', *options], input=raw, check=True)

        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            film = SimpleNamespace(source=root, output=root, pipe=pipe,
                                   info=dict(title='sample', frames=5, cutBlack=2))
            encode.preview(film, (w, h), 1)
            pixels = subprocess.check_output(encode.FFMPEG + [
                '-i', root / 'preview.mp4', '-pix_fmt', 'yuv420p', '-f', 'rawvideo', '-'])
            black = bytes([16]) * (w*h) + bytes([128]) * (w*h//2)
            self.assertNotEqual(pixels[len(black):2*len(black)], black)
            self.assertEqual(pixels[2*len(black):], black * 3)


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
