"""360° export contracts, including a six-colour cube without a GPU."""
from pathlib import Path
import shutil
import subprocess as sp
from tempfile import TemporaryDirectory
import unittest
from types import SimpleNamespace
from unittest.mock import patch

import render
from renderer import encode, panorama


class Panorama(unittest.TestCase):
    def test_options(self):
        film = render.films()[0]
        args = render.options(['panorama', film])
        self.assertEqual((args.width, args.samples, args.frame), (4096, 1, None))
        self.assertEqual(render.options(['panorama', film, '--frame', '0']).frame, 0)
        self.assertTrue(render.options(['verify', film, '--panorama']).panorama)

    def test_optional_high_quality_stitch(self):
        name = render.films()[0]
        self.assertEqual(render.options(['panorama', name]).quality, 'standard')
        self.assertEqual(panorama.projection(2048), (1280, 80, 4096))
        for w in range(1024, 8193, 8):
            face, border, projected = panorama.projection(w)
            self.assertTrue(256 <= face <= 4096 and 4 <= border <= face//4)
            self.assertTrue(w <= projected <= 8192 and projected % 2 == 0)
        with patch('render.require'), patch('render.build') as build, patch('render.Film') as film, \
                patch.object(panorama, 'export') as export:
            render.main(['panorama', name, '--quality', 'high', '--frame', '0'])
            self.assertEqual([call.args[0] for call in build.call_args_list], [name, 'windfilm-stitch'])
            export.assert_called_once_with(film.return_value, 4096, 1, 0, False, quality='high')

    def test_illegal_moov_position_leaves_data_intact(self):
        with TemporaryDirectory() as temp:
            path = Path(temp) / 'bad.mp4'
            data = panorama.box(b'moov', b'') + panorama.box(b'mdat', b'pixels')
            path.write_bytes(data)
            with self.assertRaises(ValueError):
                panorama.mark_spherical(path)
            self.assertEqual(path.read_bytes(), data)

    def test_only_explicit_panorama_commands_dispatch(self):
        name = render.films()[0]
        with patch('render.require'), patch('render.build'), patch('render.Film') as film, \
                patch('render.export_web'), patch('render.verify'), patch.object(encode, 'movie'), \
                patch.object(encode, 'preview'), patch.object(panorama, 'export') as export, \
                patch.object(panorama, 'verify') as verify:
            film.return_value.info = dict(width=512, height=256)
            for args in (['movie', name], ['movie', name, '--preview', '--web'],
                         ['web', name], ['still', name, '0'], ['verify', name]):
                render.main(args)
            export.assert_not_called()
            verify.assert_not_called()
            render.main(['panorama', name])
            export.assert_called_once_with(film.return_value, 4096, 1, None, False, quality='standard')
            render.main(['verify', name, '--panorama'])
            verify.assert_called_once_with(film.return_value)

    def test_verify_requires_matching_tracks_and_duration(self):
        video = dict(width=2048, height=1024, codec_type='video', codec_name='h264',
                     avg_frame_rate='24/1', duration='1.0', nb_frames='24',
                     color_space='bt709', color_transfer='bt709', color_primaries='bt709',
                     side_data_list=[dict(projection='equirectangular')])
        audio = dict(codec_type='audio', codec_name='aac', channels=2, sample_rate='48000', duration='1')
        subtitles = dict(codec_type='subtitle', codec_name='mov_text', tags=dict(language='zho'),
                         disposition=dict(default=0))
        with TemporaryDirectory() as temp:
            source = Path(temp)
            (source / 'audio').mkdir()
            (source / 'audio/mix.wav').touch()
            (source / 'zh.srt').touch()
            film = SimpleNamespace(info=dict(frames=24, fps=24), source=source)
            for streams, error in (([video, subtitles], '音轨'), ([video, audio], '字幕轨道'),
                                   ([dict(video, duration='0.96'), audio, subtitles], '视频时长'),
                                   ([video, dict(audio, duration='0.5'), subtitles], '音轨时长'),
                                   ([video, audio, dict(subtitles, disposition=dict(default=1))], '默认关闭')):
                with self.subTest(error=error), patch.object(encode, 'probe', return_value=dict(streams=streams)), \
                        self.assertRaisesRegex(ValueError, error):
                    panorama.check(film, source / 'broken.mp4')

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

            # A valid silent film becomes incomplete if the source gains a mix and subtitles.
            (film.source / 'audio').mkdir()
            sp.run(encode.FFMPEG + ['-f', 'lavfi', '-i', 'sine=duration=0.125',
                                    film.source / 'audio/mix.wav'], check=True)
            (film.source / 'zh.srt').write_text('1\n00:00:00,010 --> 00:00:00,110\n全景\n', encoding='utf8')
            with self.assertRaisesRegex(ValueError, '音轨'):
                panorama.verify(film)
            panorama.export(film, 1024, 1)
            panorama.verify(film)
            subtitles = sp.check_output(encode.FFMPEG + ['-i', path, '-map', '0:s:0', '-f', 'srt', '-'])
            self.assertIn('全景', subtitles.decode('utf8'))
