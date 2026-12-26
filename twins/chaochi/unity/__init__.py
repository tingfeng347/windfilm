"""Stage an editable built-in-pipeline Unity project from a fresh exchange export."""
import json
from pathlib import Path
import shutil
import subprocess
from tempfile import TemporaryDirectory
import time

from renderer.assets import checksum
from ..exchange import VERSIONS

HERE = Path(__file__).resolve().parent
TEMPLATE = HERE / 'template'
BASE = Path('Assets/Chaochi')


def preflight(editor, destination):
    if not editor.is_file():
        raise FileNotFoundError(f'请指定 Unity 编辑器可执行文件，找不到 {editor}')
    if destination.exists() or destination.is_symlink():
        raise FileExistsError(f'保留已有工程 {destination}，请用 --unity-out 指定不存在的目录')


def stage(project, exchange):
    """Keep the single master GLB outside Assets and copy only declared inputs."""
    manifest = json.loads((exchange / 'manifest.json').read_bytes())
    masters = [a for a in manifest['assets'] if a['file'] == 'chaochi.glb']
    master = exchange / 'chaochi.glb'
    if (len(masters) != 1 or master.stat().st_size != masters[0]['bytes']
            or checksum(master) != masters[0].get('sha256')):
        raise ValueError('全域 GLB 校验失败，请重新导出')
    for folder, names in [('ProjectSettings', ['ProjectVersion.txt']),
                          ('Packages', ['manifest.json', 'packages-lock.json'])]:
        (project / folder).mkdir(parents=True)
        for name in names:
            shutil.copyfile(TEMPLATE / folder / name, project / folder / name)
    (project / 'Source').mkdir()
    shutil.copyfile(master, project / 'Source' / master.name)
    for path in (TEMPLATE / 'Assets').rglob('*'):
        if path.is_file() and path.suffix in {'.meta', '.cs', '.shader', '.cginc'}:
            target = project / path.relative_to(TEMPLATE)
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(path, target)
    shutil.copyfile(HERE / 'README.md', project / BASE / 'README.md')
    archive = project / BASE / 'Archive'
    archive.mkdir()
    for name in ('manifest.json', 'history.json', 'observations.csv', 'geo/sources.json',
                 'data/README.md', 'data/archive.json', 'data/stations.json', 'data/sources.json',
                 'data/csdi.json', *('data/' + v + '.csv' for v in VERSIONS)):
        target = archive / name
        target.parent.mkdir(exist_ok=True)
        shutil.copyfile(exchange / name, target)


def _batch(editor, project, method, log, marker):
    result = subprocess.run([str(editor), '-batchmode', '-quit', '-projectPath', str(project),
                             '-logFile', str(log), '-executeMethod', 'Chaochi.Editor.' + method],
                            cwd=project)
    output = log.read_text('utf-8', errors='replace') if log.is_file() else ''
    if result.returncode or marker not in output:
        raise RuntimeError(f'Unity {method} 未完成，退出码 {result.returncode}，请查看 {log}')
    for line in output.splitlines():
        if line.startswith('CHAOCHI_'):
            print(line)


def _discard_import(project):
    # Unity's package manager can hold its working directory briefly after Editor exits.
    for attempt in range(41):
        try:
            shutil.rmtree(project)
            return
        except OSError as exc:
            if attempt == 40 or getattr(exc, 'winerror', None) not in (5, 32, 145):
                raise
            time.sleep(.25)


def build(editor, destination, exchange):
    preflight(editor, destination)
    editor, destination = editor.resolve(), destination.absolute()
    destination.parent.mkdir(parents=True, exist_ok=True)
    logs = HERE.parents[2] / 'build/chaochi/unity'
    logs.mkdir(parents=True, exist_ok=True)
    # Do not expose a partially imported project or copy a user's Library/Temp.
    with TemporaryDirectory(dir=destination.parent, prefix='.chaochi-') as tmp:
        project = Path(tmp) / 'Chaochi'
        stage(project, exchange)
        for method, marker in [('ChaochiBuild.Build', 'CHAOCHI_NATIVE_CREATED'),
                               ('ChaochiVerification.Package', 'CHAOCHI_PACKAGE_OK')]:
            log = logs / f'{Path(tmp).name}-{method}.log'
            _batch(editor, project, method, log, marker)
        for name in (BASE / 'Chaochi.unity', BASE / 'Chaochi.prefab', Path('Chaochi.unitypackage')):
            if not (project / name).stat().st_size:
                raise RuntimeError(f'Unity 产物为空，缺少 {name}')
        # Publish only portable files. Do not carry Library, Temp or absolute editor paths.
        ready = Path(tmp) / 'export'
        ready.mkdir()
        for name in ('Assets', 'Packages', 'ProjectSettings', 'Source', 'Verification',
                     'Chaochi.unitypackage'):
            (project / name).rename(ready / name)
        _discard_import(project)
        preflight(editor, destination)
        ready.rename(destination)
    return destination / BASE / 'Chaochi.unity'
