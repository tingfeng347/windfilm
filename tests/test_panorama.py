"""360° export contracts, including a six-colour cube without a GPU."""
import json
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
            export.assert_called_once_with(film.return_value, 4096, 1, 0, False, quality='high', resume=False)

    def test_timing_accepts_reordering_but_rejects_missing_or_shortened_frames(self):
        stream = dict(time_base='1/24000', duration_ts=3000)
        for pts, last, valid in [([0, 2000, 1000], 1000, True), ([0, 0, 2000], 1000, False),
                                 ([0, 1000, 2000], 992, False), ([0, 1000], 1000, False)]:
            packets = [dict(pts=t, duration=last if t == 2000 else 1000) for t in pts]
            with self.subTest(packets=packets), patch('subprocess.check_output',
                                                       return_value=json.dumps(dict(packets=packets))):
                if valid:
                    panorama.check_timing('movie.mp4', stream, 3, 24)
                else:
                    with self.assertRaises(ValueError):
                        panorama.check_timing('movie.mp4', stream, 3, 24)

    def test_resume_only_with_movie_and_valid_boundaries(self):
        name = render.films()[0]
        self.assertTrue(render.options(['panorama', name, '--resume']).resume)
        with self.assertRaises(SystemExit), patch('sys.stderr'):
            render.options(['panorama', name, '--resume', '--frame', '0'])
        for cuts in ([0], [10], [8, 3], [2, 2]):
            film = SimpleNamespace(info=dict(frames=10, fps=30, cuts=cuts))
            with self.assertRaisesRegex(ValueError, '分段'):
                panorama.resume_movie(film, 1024, 1, 'high', None)

    @unittest.skipUnless(shutil.which('ffmpeg') and shutil.which('ffprobe'), 'requires FFmpeg')
    def test_resume_reuses_picture_repairs_one_clip_and_remuxes_subtitles(self):
        # 92 / 24 does not fit an MP4 movie clock of 1000 ticks per second.
        # Generate real H.264 packets without needing WebGPU for this test.
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            source = root / 'films' / 'test'
            binary = root / 'build/native/bin/test'
            source.mkdir(parents=True)
            binary.parent.mkdir(parents=True)
            (root / 'renderer').mkdir()
            for path in (root / 'renderer/encode.py', root / 'render.py', root / 'CMakeLists.txt', binary):
                path.touch()
            film = SimpleNamespace(source=source, output=root, binary=binary, info=dict(
                title='Sphere', cutBlack=96, frames=96, fps=24, cuts=[92]))
            movie = root / 'Sphere-360.mp4'
            calls = []

            def capture(film, width, samples, quality, start, count, dest, *, mux):
                self.assertFalse(mux)
                calls.append((start, count))
                sp.run([*encode.FFMPEG, '-f', 'lavfi', '-i', 'color=blue:s=1024x512:r=24',
                        '-frames:v', str(count), '-c:v', 'libx264', '-preset', 'ultrafast',
                        '-vf', encode.COLOR, *encode.BT709, *panorama.clocks(24), dest], check=True)

            with patch.object(panorama, 'capture', side_effect=capture):
                panorama.export(film, 1024, 1, resume=True)
                self.assertEqual(calls, [(0, 92), (92, 4)])
                calls.clear()
                (source / 'zh.srt').write_text('1\n00:00:00,000 --> 00:00:02,100\n字幕\n', encoding='utf8')
                with patch('shutil.which', return_value=None):
                    panorama.export(film, 1024, 1, resume=True)
                self.assertEqual(calls, [])
                panorama.verify(film)
                (source / 'audio').mkdir()
                sp.run([*encode.FFMPEG, '-f', 'lavfi', '-i', 'anullsrc=r=48000:cl=stereo',
                        '-t', '4', source / 'audio/mix.wav'], check=True)
                clip = next((root / 'build/reels').rglob('000092-000096.mp4'))
                clip.write_bytes(b'truncated')
                panorama.export(film, 1024, 1, resume=True)
                self.assertEqual(calls, [(92, 4)])
                panorama.verify(film)
                if shutil.which('qt-faststart'):
                    data = movie.read_bytes()
                    self.assertLess(data.index(b'moov'), data.index(b'mdat'))
                # A changed sample count must invalidate both segments.
                calls.clear()
                panorama.export(film, 1024, 2, resume=True)
                self.assertEqual(calls, [(0, 92), (92, 4)])

    def test_failed_projection_keeps_prior_file(self):
        with TemporaryDirectory() as tmp:
            path = Path(tmp) / 'Old-360.mp4'
            path.write_bytes(b'original')
            film = SimpleNamespace(info=dict(title='Old', frames=2, fps=25, cutBlack=2), output=path.parent)
            with patch.object(panorama, 'capture', side_effect=sp.CalledProcessError(1, 'stitch')), \
                    self.assertRaises(sp.CalledProcessError):
                panorama.export(film, 1024, 1, quality='high')
            self.assertEqual(path.read_bytes(), b'original')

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
            export.assert_called_once_with(film.return_value, 4096, 1, None, False, quality='standard', resume=False)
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
