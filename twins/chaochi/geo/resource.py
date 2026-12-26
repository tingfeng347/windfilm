"""Resolve the pinned CC03 dataset. Local and offline paths never use the network."""
from hashlib import sha256
from pathlib import Path
from tempfile import TemporaryDirectory

from renderer import assets

NAME = 'chaochi-hongkong.xz'


def read_verified(path):
    entry = assets.FILES[NAME]
    with path.open('rb') as source:
        data = source.read(entry['bytes'] + 1)
    if len(data) != entry['bytes'] or sha256(data).hexdigest() != entry['sha256']:
        raise ValueError(f'地理资源大小或 SHA-256 不符，请检查 {path}，需要 {entry["asset"]}')
    return data


def load(local=None, *, offline=False):
    target, _ = assets.cached(NAME)
    if local is not None:
        # Verify before touching a good cache. Publish the exact bytes we checked.
        payload = read_verified(Path(local))
        target.parent.mkdir(parents=True, exist_ok=True)
        with TemporaryDirectory(dir=target.parent) as tmp:
            staged = Path(tmp) / NAME
            staged.write_bytes(payload)
            staged.replace(target)
        return payload
    if offline:
        if not target.is_file():
            raise FileNotFoundError(
                f'离线模式缺少 {target}。请传入 --geo {assets.FILES[NAME]["asset"]}，'
                '或预先运行 python render.py assets --chaochi')
        return read_verified(target)
    try:
        return read_verified(assets.fetch(NAME))
    except RuntimeError as error:
        raise RuntimeError(f'{error}。也可使用 --offline --geo {assets.FILES[NAME]["asset"]}') from error
