"""Package only deliverables, excluding build logs, backups and edited projects."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

from renderer import assets as resources
from .bundle import OUT, ROOT, read
from .geo import resource


def digest(src):
    h = hashlib.sha256()
    with src:
        for chunk in iter(lambda: src.read(1024 * 1024), b''):
            h.update(chunk)
    return h.hexdigest()


def archive(target, source, names):
    root = 'chaochi' if source.name == 'chaochi' else 'exchange'
    entries = {root+'/'+name: source/name for name in names}
    hashes = {key: digest(path.open('rb')) for key, path in entries.items()}
    with ZipFile(target, 'w', ZIP_DEFLATED, compresslevel=6) as z:
        for key, path in entries.items():
            z.write(path, key)
        z.writestr(root+'/SHA256SUMS.txt', ''.join(f'{h}  {k.split("/",1)[1]}\n' for k, h in hashes.items()))
    with ZipFile(target) as z:
        for key, value in hashes.items():
            if digest(z.open(key)) != value:
                raise IOError(key)
    print(target.name, target.stat().st_size, 'bytes, verified', len(hashes), 'files')
    return digest(target.open('rb'))


def offline_source():
    """Archive committed sources and only the verified map. Never sweep a worktree."""
    payload = resource.load(offline=True)
    prefix = 'windworld/'
    target = OUT.parent / 'chaochi-source-offline.zip'
    target.parent.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=target.parent) as tmp:
        path = Path(tmp) / target.name
        subprocess.run(['git', 'archive', '--format=zip', '--prefix=' + prefix,
                        '-o', str(path), 'HEAD'], cwd=ROOT, check=True)
        with ZipFile(path, 'a') as archive:
            manifest = json.loads(archive.read(prefix + 'resources.json'))
            if (manifest['release'] != resources.VERSION or
                    manifest['files'].get(resource.NAME) != resources.FILES[resource.NAME]):
                raise ValueError('地理资源与 HEAD 不一致，请核对已提交的 resources.json')
            member = prefix + 'build/resources/' + resources.VERSION + '/' + resource.NAME
            if member in archive.namelist():
                raise ValueError('地图缓存不应签入源码')
            stamp = archive.getinfo(prefix + 'resources.json').date_time
            archive.writestr(ZipInfo(member, stamp), payload)
        with ZipFile(path) as archive:
            if archive.testzip() or archive.read(member) != payload:
                raise IOError('离线源码包校验失败')
        path.replace(target)
    print(target, target.stat().st_size, 'bytes, SHA-256', digest(target.open('rb')))
    return target


def package(exchange=False, blend=False):
    with TemporaryDirectory(dir=OUT.parent) as tmp:
        folder = Path(tmp)
        viewer = folder/'chaochi-viewer.zip'
        hashes = {viewer: archive(viewer, OUT, [
            '使用说明.md', 'index.html', '联网观测.cmd', 'server.py', 'NETWORK.md', 'data/stations.json'])}
        if exchange or blend:
            path = OUT/'exchange'
            assets = json.loads(read(path/'manifest.json'))['assets']
            ids = ['chaochi'] + [r['id'] for r in json.loads(read(OUT/'data/stations.json'))]
            if [r['file'] for r in assets] != [s+'.glb' for s in ids]:
                raise ValueError('三维场景清单不匹配')
            files = ['README.md', 'manifest.json', 'history.json', 'observations.csv',
                     'geo/sources.json', 'blender.py']
            files += ['data/'+name for name in ['README.md', 'archive.json', 'stations.json',
                      'csdi.json', 'sources.json', *(r['file'] for r in json.loads(read(path/'data/archive.json')))]]
            for scene in assets:
                name = scene['file']
                if ((path/name).stat().st_size != scene['bytes'] or
                        digest((path/name).open('rb')) != scene['sha256']):
                    raise ValueError(name)
                files.append(name)
                if blend:
                    files.append(Path(name).stem+'.blend')
            target = folder/('chaochi-3d.zip' if blend else 'chaochi-glb.zip')
            hashes[target] = archive(target, path, files)
        manifest = folder/'chaochi-sha256.txt'
        manifest.write_bytes(''.join(f'{h}  {p.name}\n' for p, h in hashes.items()).encode('ascii'))
        for p in [*hashes, manifest]:
            p.replace(OUT.parent/p.name)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description='打包已构建的潮尺网页及可选的三维场景')
    parser.add_argument('--exchange', action='store_true', help='另存 GLB 交换包')
    parser.add_argument('--blend', action='store_true', help='另存含 GLB 和已核验 Blender 工程的交换包')
    parser.add_argument('--offline-source', action='store_true', help='用 Git HEAD 和已校验的本地地图生成离线源码包')
    args = parser.parse_args()
    if args.offline_source:
        if args.exchange or args.blend:
            parser.error('--offline-source 单独使用')
        offline_source()
    else:
        package(args.exchange, args.blend)
