"""Contract of the separate twin command and the offline/loopback bundle."""
from contextlib import redirect_stderr
from io import StringIO
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest import TestCase, mock
import hashlib
import json

import render
from twins.chaochi import bundle, server, shaders, unity


class TwinBundleTests(TestCase):
    @mock.patch.object(render, 'require', side_effect=AssertionError('film tool'))
    @mock.patch.object(server, 'serve')
    @mock.patch.object(bundle, 'build', return_value=Path('index.html'))
    def test_entry(self, build, serve, require):
        render.main(['twin', 'chaochi'])
        build.assert_called_once_with(False, geo=None, offline=False)
        serve.assert_not_called()
        render.main(['twin', 'chaochi', '--exchange', '--serve', '--no-open', '--port', '0'])
        build.assert_called_with(True, geo=None, offline=False)
        serve.assert_called_once_with(build.return_value, 0, False)
        require.assert_not_called()

    @mock.patch.object(unity, 'build')
    @mock.patch.object(unity, 'preflight')
    @mock.patch.object(bundle, 'build', return_value=Path('out/chaochi/index.html'))
    def test_unity_requests_exchange_and_preflights_before_build(self, build, preflight, generate):
        args = ['twin', 'chaochi', '--offline', '--geo', 'local/map.xz',
                '--unity', 'Unity Editor', '--unity-out', '工程']
        render.main(args)
        preflight.assert_called_once_with(Path('Unity Editor'), Path('工程'))
        build.assert_called_once_with(True, geo=Path('local/map.xz'), offline=True)
        generate.assert_called_once_with(Path('Unity Editor'), Path('工程'), Path('out/chaochi/exchange'))
        preflight.side_effect = FileExistsError('project')
        with self.assertRaises(FileExistsError):
            render.main(args)
        self.assertEqual(build.call_count, 1)

    def test_bad_flags(self):
        for flags in (['--port', '1234'], ['--no-open'], ['--serve', '--port', '65536'],
                      ['--serve', '--offline'], ['--unity-out', 'unused']):
            with self.subTest(flags=flags), redirect_stderr(StringIO()), self.assertRaises(SystemExit):
                render.options(['twin', 'chaochi', *flags])

    def test_integrity(self):
        items = bundle.archives()
        self.assertEqual(len(items), 7)
        for item in items:
            self.assertEqual(hashlib.sha256(item['raw'].encode()).hexdigest(), item['sha256'])
        with TemporaryDirectory() as folder, mock.patch.object(bundle, 'DATA', Path(folder)):
            bundle.DATA.joinpath('archive.json').write_text(json.dumps(items), 'utf8')
            bundle.DATA.joinpath(items[0]['file']).write_bytes(b'altered')
            with self.assertRaisesRegex(ValueError, '校验失败'):
                bundle.archives()

    def test_script_encoding_and_cached_glsl(self):
        payload = ['</script>', '鰂鱼涌', '\ufeff']
        code = bundle.script_value(payload)
        self.assertNotIn('<', code)
        self.assertEqual(json.loads(code), payload)
        with mock.patch.object(shaders.glsl, 'compiler', side_effect=AssertionError('no Tint')):
            self.assertIn('compositeFS', shaders.stages(shaders.source()))

    def test_distributable(self):
        with TemporaryDirectory() as tmp, mock.patch.object(bundle, 'scene_data', return_value={}), \
                mock.patch.object(bundle, 'relief', return_value=''), \
                mock.patch.object(bundle, 'resources', return_value=''):
            target = bundle.write(None, Path(tmp) / '潮尺')
            doc = target.read_bytes()
            self.assertEqual(doc.count(server.MARKER), 1)
            self.assertNotIn(server.SERVICE, doc)
            self.assertNotIn(b'<script src=', doc)
            for name in ('server.py', 'NETWORK.md', '使用说明.md', 'data/stations.json'):
                self.assertEqual((target.parent/name).read_bytes(), (bundle.HERE/name).read_bytes())
            cmd = (target.parent/'联网观测.cmd').read_bytes()
            self.assertIn(b'%~dp0server.py', cmd)
            self.assertNotIn(b'\n', cmd.replace(b'\r\n', b''))
