"""Compare WebGPU frames with the archived Metal projects on macOS."""
import argparse
import json
import os
from pathlib import Path
import statistics
import subprocess as sp
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
FRAMES = [35, 90, 172, 227, 320, 385, 437, 520, 563, 606, 660, 700, 719]
HEIGHTS = {'before-rain': 252, 'knock-back': 192, 'last-jump': 236, 'sunrise-mechanic': 236}


def original(folder, size, samples):
    sp.run(['make', '-s', 'build/film'], cwd=folder, check=True)
    env = {k: v for k, v in os.environ.items()
           if not k.startswith('SAMPLES') and k not in ('MASTER', 'FILM_16BIT', 'RING_SAMPLES')}
    cmd = ['build/film', *map(str, size), str(samples)]
    if folder.name == 'last-jump':
        return b''.join(sp.check_output([*cmd, str(f), '1'], cwd=folder, env=env) for f in FRAMES)
    args = [str(FRAMES[0]), str(len(FRAMES)), 'list', *map(str, FRAMES)]
    return sp.check_output(cmd + args, cwd=folder, env=env)


def compare(reference, name, samples):
    w, h = 448, HEIGHTS[name]
    native = original(reference / name, (w, h), samples)
    cmd = [ROOT / 'build/native/bin' / name, '--width', str(w), '--height', str(h),
           '--samples', str(samples)]
    current = sp.check_output(cmd + [v for f in FRAMES for v in ('--frame', str(f))], cwd=ROOT)
    stride = w * h * 4
    if len(current) != len(native) or len(current) != stride * len(FRAMES):
        raise ValueError(f'{name} returned an incomplete image sequence')
    errors = {}
    for i, frame in enumerate(FRAMES):
        row = slice(i * stride, (i + 1) * stride)
        a, b = bytearray(native[row]), bytearray(current[row])
        del a[3::4], b[3::4]  # Ignore alpha in the raw BGRA streams.
        errors[frame] = sum(abs(x - y) for x, y in zip(a, b)) / len(a)
    return {'width': w, 'height': h, 'mean': statistics.mean(errors.values()),
            'max_frame_mean': max(errors.values()), 'per_frame': errors}


def main():
    if sys.platform != 'darwin':
        sys.exit('The original Metal renderer requires macOS.')
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--samples', type=int, default=1)
    args = parser.parse_args()
    sp.run([sys.executable, ROOT / 'render.py', 'build'], check=True)
    results = {}
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp)
        archive = folder / 'metal.tar'
        sp.run(['git', 'archive', '-o', archive, 'metal-original'], check=True, cwd=ROOT)
        sp.run(['tar', '-xf', archive], cwd=folder, check=True)
        for name in HEIGHTS:
            row = results[name] = compare(folder, name, args.samples)
            print(f"{name}: mean {row['mean']:.4f}, max frame {row['max_frame_mean']:.4f}", flush=True)
    path = ROOT / 'out' / f'metal-comparison-{args.samples}.json'
    path.parent.mkdir(exist_ok=True)
    path.write_text(json.dumps(results, indent=2) + '\n', encoding='utf-8')


if __name__ == '__main__':
    main()
