"""Fetch versioned demo files and lossless mixes without writing into film sources."""
import hashlib
from http.client import HTTPException
import json
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory
import time
from urllib.request import urlopen
import wave

ROOT = Path(__file__).resolve().parents[1]
MANIFEST = json.loads((ROOT / 'resources.json').read_text(encoding='utf8'))
FILES = MANIFEST['files']
VERSION = MANIFEST['release']
CACHE = ROOT / 'build' / 'resources' / VERSION
URL = f'https://github.com/tingfeng347/windworld/releases/download/{VERSION}/'


def checksum(path):
    digest = hashlib.sha256()
    with path.open('rb') as f:
        for chunk in iter(lambda: f.read(256 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


def download(name, path):
    entry = FILES[name]
    for attempt in range(3):
        try:
            with urlopen(URL + entry.get('asset', name), timeout=45) as response, path.open('wb') as out:
                total = 0
                for chunk in iter(lambda: response.read(256 * 1024), b''):
                    total += len(chunk)
                    if total > entry['bytes']:
                        raise OSError('下载超过声明的文件大小')
                    out.write(chunk)
            if total != entry['bytes'] or checksum(path) != entry['sha256']:
                raise OSError('文件大小或 SHA-256 不符')
            return
        except (OSError, HTTPException) as error:
            if attempt == 2:
                raise RuntimeError(f'无法获取 {name}，请检查网络并重试，{error}') from error
            time.sleep(2 ** attempt)


def decode(source, target):
    # FFmpeg WAV headers vary by version. Recreate the original 44-byte header.
    command = ['ffmpeg', '-nostdin', '-v', 'error', '-xerror', '-i', source, '-f', 's24le', '-']
    pcm = subprocess.check_output(command)
    with wave.open(str(target), 'wb') as out:
        out.setparams((2, 3, 48000, 0, 'NONE', 'not compressed'))
        out.writeframes(pcm)


def cached(name):
    entry = FILES[name]
    if 'wav_sha256' in entry:
        return CACHE / Path(name).with_suffix('.wav'), entry['wav_sha256']
    return CACHE / name, entry['sha256']


def fetch(name):
    target, digest = cached(name)
    if target.is_file() and checksum(target) == digest:
        return target
    CACHE.mkdir(parents=True, exist_ok=True)
    print(f'正在获取 {VERSION}/{name}', flush=True)
    with TemporaryDirectory(dir=CACHE) as tmp:
        source = Path(tmp) / name
        download(name, source)
        ready = Path(tmp) / target.name
        if source != ready:
            decode(source, ready)
            if checksum(ready) != digest:
                raise RuntimeError(f'{name} 解码后与原始 WAV 不符')
        ready.replace(target)
    return target


def mix(scene):
    local = scene / 'audio/mix.wav'
    key = scene.name + '.flac'
    if local.is_file() or key not in FILES:
        return local
    return fetch(key)


def manage(args):
    if args.name:
        if args.name + '.flac' not in FILES:
            raise ValueError(f'{args.name} 没有发布的母带')
        print(fetch(args.name + '.flac'))
        return
    for name in FILES:
        path, digest = cached(name)
        if args.clean or args.list:
            if not path.is_file():
                if args.list:
                    print(f'{name} 未缓存')
                continue
            valid = checksum(path) == digest
            if args.clean and valid:
                path.unlink()
                print(f'已清理 {path}')
            else:
                status = '已校验' if valid else '校验失败，保留文件'
                print(f'{name} {path.stat().st_size} bytes {status} {path}')
        elif args.all or (args.demos and not name.endswith('.flac')):
            print(fetch(name))
