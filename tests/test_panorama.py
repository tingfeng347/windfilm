"""360° export contracts, including a six-colour cube without a GPU."""
from pathlib import Path
import shutil
import subprocess as sp
from tempfile import TemporaryDirectory
import unittest

import render
from renderer import encode, panorama


class Panorama(unittest.TestCase):
    def test_options(self):
        film = render.films()[0]
        args = render.options(['panorama', film])
        self.assertEqual((args.width, args.samples, args.frame), (4096, 1, None))
        self.assertEqual(render.options(['panorama', film, '--frame', '0']).frame, 0)
        self.assertTrue(render.options(['verify', film, '--panorama']).panorama)

    def test_illegal_moov_position_leaves_data_intact(self):
        with TemporaryDirectory() as temp:
            path = Path(temp) / 'bad.mp4'
            data = panorama.box(b'moov', b'') + panorama.box(b'mdat', b'pixels')
            path.write_bytes(data)
            with self.assertRaises(ValueError):
                panorama.mark_spherical(path)
            self.assertEqual(path.read_bytes(), data)

    @unittest.skipUnless(shutil.which('ffmpeg') and shutil.which('ffprobe'), 'requires FFmpeg')
    def test_cube_to_sphere(self):
        # Face order is right, left, up, down, forward, back.
        colors = [(255,0,0), (0,255,0), (0,0,255), (255,255,0), (255,0,255), (0,255,255)]

        class Cube:
            info = dict(title='Sphere', frames=3, fps=24, cutBlack=3)

            def pipe(self, size, samples, frames, output):
                self.args = size, samples, frames
                pixels = b''.join(bytes(rgb)*256**2 for rgb in colors)
                sp.run(encode.FFMPEG + ['-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', '256x256',
                       '-framerate', '144', '-i', '-', *output], input=pixels*3, check=True)

        with TemporaryDirectory() as temp:
            film = Cube()
            film.output = film.source = Path(temp)
            panorama.export(film, 1024, 1, with_viewer=True)
            viewer = (film.output / '360-preview.html').read_text('utf8')
            self.assertIn('data:video/mp4;base64,AAAA', viewer)
            self.assertIn('<title>Sphere', viewer)
            self.assertNotIn('/*MP4*/', viewer)
            self.assertEqual(film.args, ((256, 256), 1, ['--cubemap', '--start', '0', '--count', '3']))
            path = film.output / 'Sphere-360.mp4'
            panorama.check(film, path)
            frame = sp.check_output(encode.FFMPEG + ['-i', path, '-frames:v', '1',
                                    '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-'])
            self.assertEqual(len(frame), 1024*512*3)
            for (x,y), rgb in zip([(768,256),(256,256),(512,4),(512,508),(512,256),(1,256)], colors):
                offset = 3*(y*1024+x)
                for actual, expected in zip(frame[offset:offset+3], rgb):
                    self.assertLess(abs(actual - expected), 8)
