import hashlib
from io import BytesIO
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

import render
from renderer import assets


class ResourceTests(unittest.TestCase):
    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.cache = self.root / 'cache'
        self.data = b'published page'
        self.files = {'test.html': dict(bytes=len(self.data), sha256=hashlib.sha256(self.data).hexdigest())}
        for key, value in [('CACHE', self.cache), ('FILES', self.files)]:
            swap = patch.object(assets, key, value)
            swap.start()
            self.addCleanup(swap.stop)

    def test_corrupt_response_then_retry_and_offline_hit(self):
        with patch.object(assets, 'urlopen', side_effect=[
                OSError('offline'), BytesIO(b'x' * len(self.data)), BytesIO(self.data)]) as get, \
                patch('time.sleep'):
            path = assets.fetch('test.html')
            self.assertEqual(path.read_bytes(), self.data)
            self.assertEqual(assets.fetch('test.html'), path)
            self.assertEqual(get.call_count, 3)
        other = self.cache / 'personal.wav'
        other.write_bytes(b'local')
        render.main(['assets', '--clean'])
        self.assertFalse(path.exists())
        self.assertEqual(other.read_bytes(), b'local')

    def test_versioned_download_preserves_local_demo_name(self):
        self.files['test.html']['asset'] = 'test-v2.html'
        with patch.object(assets, 'urlopen', return_value=BytesIO(self.data)) as get:
            self.assertEqual(assets.fetch('test.html'), self.cache / 'test.html')
            self.assertEqual(get.call_args.args[0], assets.URL + 'test-v2.html')

    def test_failed_transfer_does_not_replace_or_delete_edits(self):
        self.cache.mkdir()
        dest = self.cache / 'test.html'
        dest.write_bytes(b'edited')
        with patch.object(assets, 'urlopen', side_effect=lambda *a, **k: BytesIO(self.data + b'x')), \
                patch('time.sleep'), self.assertRaises(RuntimeError):
            assets.fetch(dest.name)
        render.main(['assets', '--clean'])
        self.assertEqual(list(self.cache.iterdir()), [dest])
        self.assertEqual(dest.read_bytes(), b'edited')

    def test_user_mix_and_unknown_film_need_no_network(self):
        scene = self.root / 'custom'
        with patch.object(assets, 'fetch') as get:
            self.assertFalse(assets.mix(scene).exists())
            self.files['custom.flac'] = {}
            local = scene / 'audio/mix.wav'
            local.parent.mkdir(parents=True)
            local.write_bytes(b'custom')
            self.assertEqual(assets.mix(scene), local)
            get.assert_not_called()
            local.unlink()
            assets.mix(scene)
            get.assert_called_once_with('custom.flac')

    def test_bad_decoded_wav_never_enters_cache(self):
        self.files['custom.flac'] = dict(self.files['test.html'], wav_sha256='0'*64)
        with patch.object(assets, 'urlopen', return_value=BytesIO(self.data)), \
                patch.object(assets, 'decode', side_effect=lambda src, dest: dest.write_bytes(b'bad')), \
                self.assertRaisesRegex(RuntimeError, 'WAV'):
            assets.fetch('custom.flac')
        self.assertFalse(list(self.cache.iterdir()))

    def test_demos_do_not_fetch_audio_or_builder_inputs(self):
        self.files['chaochi-hongkong.xz'] = self.files['test.html']
        self.files['custom.flac'] = dict(self.files['test.html'], wav_sha256='0'*64)
        with patch.object(assets, 'fetch') as get:
            render.main(['assets', '--demos'])
            get.assert_called_once_with('test.html')

    def test_only_video_and_verification_resolve_audio(self):
        name = render.films()[0]
        with patch.object(assets, 'mix') as get, patch.object(render, 'build'), \
                patch.object(render, 'require'), patch.object(render, 'Film'), \
                patch.object(render, 'export_web'), patch.object(render.encode, 'movie'), \
                patch('renderer.panorama.export'), patch.object(render, 'verify'):
            render.main(['web', name])
            render.main(['still', name, '0'])
            render.main(['panorama', name, '--frame', '0'])
            get.assert_not_called()
            render.main(['movie', name, '--compat'])
            render.main(['panorama', name])
            render.main(['verify', name])
            self.assertEqual(get.call_count, 3)
