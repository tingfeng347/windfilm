"""Exercise the editor boundary with a fake project and no Unity installation."""
from hashlib import sha256
import json
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest import TestCase, mock

from twins.chaochi import unity
from twins.chaochi.exchange import VERSIONS


class UnityProjectTests(TestCase):
    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.editor = self.root / 'Unity Editor'
        self.editor.touch()
        self.source = self.root / 'exchange'
        self.target = self.root / '新建 工程'
        self.master = self.source / 'chaochi.glb'
        for name in ('observations.csv', 'history.json', 'geo/sources.json', 'data/README.md',
                     'data/archive.json', 'data/stations.json', 'data/sources.json', 'data/csdi.json',
                     *('data/' + version + '.csv' for version in VERSIONS), 'data/unlisted.csv',
                     'chaochi.glb', 'blender.py', 'tai_o.glb'):
            item = self.source / name
            item.parent.mkdir(parents=True, exist_ok=True)
            item.write_bytes(name.encode())
        asset = dict(file=self.master.name, bytes=self.master.stat().st_size,
                     sha256=sha256(self.master.read_bytes()).hexdigest())
        (self.source / 'manifest.json').write_text(json.dumps(dict(assets=[asset])), 'utf8')
        swap = mock.patch.object(unity, 'HERE', self.root / 'twins/chaochi/unity')
        swap.start()
        self.addCleanup(swap.stop)
        unity.HERE.mkdir(parents=True)
        (unity.HERE / 'README.md').write_bytes(b'help')

    def test_preflight_preserves_existing_project(self):
        with self.assertRaises(FileNotFoundError):
            unity.preflight(self.root / 'missing', self.target)
        self.target.mkdir()
        existing = self.target / 'work'
        existing.write_bytes(b'keep')
        with self.assertRaises(FileExistsError):
            unity.build(self.editor, self.target, self.source)
        self.assertEqual(existing.read_bytes(), b'keep')

    def test_modified_master_rejected_before_import(self):
        self.master.write_bytes(b'x' * self.master.stat().st_size)
        with mock.patch.object(unity, '_batch') as batch, self.assertRaisesRegex(ValueError, 'GLB'):
            unity.build(self.editor, self.target, self.source)
        batch.assert_not_called()
        self.assertFalse(self.target.exists())

    def test_success_without_marker_and_nonzero_status_both_fail_closed(self):
        with mock.patch.object(unity.subprocess, 'run') as run:
            for code, evidence in [(0, 'stopped'), (1, 'CHAOCHI_NATIVE_CREATED')]:
                def launch(cmd, cwd):
                    self.assertIn('-batchmode', cmd)
                    Path(cmd[cmd.index('-logFile') + 1]).write_bytes(evidence.encode())
                    return mock.Mock(returncode=code)
                run.side_effect = launch
                with self.assertRaisesRegex(RuntimeError, 'ChaochiBuild.Build'):
                    unity.build(self.editor, self.target, self.source)
                self.assertFalse(self.target.exists())

    def test_portable_project_and_only_declared_sources(self):
        methods = []

        def execute(editor, project, method, log, marker):
            methods.append(method)
            if len(methods) == 1:
                (project / 'Library').mkdir()
                for name in ('Chaochi.unity', 'Chaochi.prefab'):
                    (project / unity.BASE / name).write_bytes(b'export')
            else:
                (project / 'Verification').mkdir()
                (project / 'Chaochi.unitypackage').write_bytes(b'package')

        with mock.patch.object(unity, '_batch', side_effect=execute):
            scene = unity.build(self.editor, self.target, self.source)
        self.assertEqual(methods, ['ChaochiBuild.Build', 'ChaochiVerification.Package'])
        self.assertTrue(scene.is_file())
        self.assertFalse((self.target / 'Library').exists())
        self.assertEqual(list(self.target.rglob('*.glb')), [self.target / 'Source/chaochi.glb'])
        self.assertEqual(len(list(scene.parent.rglob('*.csv'))), 8)
        self.assertFalse(list(self.target.rglob('*.py')))
        self.assertIn('2022.3.', (self.target / 'ProjectSettings/ProjectVersion.txt').read_text('utf8'))
        lock = json.loads((self.target / 'Packages/packages-lock.json').read_bytes())
        self.assertTrue(all(item['source'] == 'builtin' for item in lock['dependencies'].values()))
        for path in ['ChaochiReplay.cs', 'Editor/ChaochiBuild.cs', 'Editor/ChaochiVerification.cs']:
            self.assertTrue((scene.parent / path).is_file())
        self.assertTrue(list(scene.parent.rglob('*.shader')))
        for file in scene.parent.rglob('*'):
            if file.suffix in {'.cs', '.shader', '.cginc'}:
                self.assertTrue(Path(str(file) + '.meta').is_file(), file)
