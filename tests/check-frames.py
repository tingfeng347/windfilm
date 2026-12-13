"""Validate the entire byte stream, including color order, padding and the black tail."""
import json
from pathlib import Path
import subprocess
import sys

binary = Path(sys.argv[1])
pixels = 258 * 132  # unaligned rows
blue = bytes([255, 0, 0, 255]) * pixels
magenta = bytes([255, 0, 255, 255]) * pixels
black = bytes(4 * pixels)


def check(args, expected):
    cmd = [binary, '--width', '258', '--height', '132', '--samples', '2', *args]
    actual = subprocess.check_output(cmd)
    if actual != expected:
        raise RuntimeError(f'Unexpected frame data for {args}, received {len(actual)} bytes')


check(['--start', '0', '--count', '3'], blue + magenta + black)
check(['--frame', '1', '--frame', '0'], magenta + blue)


# A successful C++ build does not guarantee that the driver accepts each film's
# WGSL or that the storage buffers match its bind group layouts.
for source in sorted(Path('films').glob('*/film.cpp')):
    film = binary.with_name(source.parent.name + binary.suffix)
    info = json.loads(subprocess.check_output([film, '--info']))
    width = 448
    height = max(120, 2 * round(width * info['height'] / info['width'] / 2))
    frame = min(35, info['frames'] - 1)
    args = [film, '--frame', str(frame), '--width', str(width), '--height', str(height), '--samples', '1']
    if info['deep']:
        args.append('--deep')
    image = subprocess.check_output(args)
    if len(image) != width * height * (8 if info['deep'] else 4):
        raise RuntimeError(f'Incomplete pixels from {film.name}')
    if info['check']:
        json.loads(subprocess.check_output([film, '--check']))

# All six views must be rendered at one time, including six copies of black.
jump = binary.with_name('last-jump' + binary.suffix)
if jump.exists():
    faces = subprocess.check_output([jump, '--cubemap', '--width', '256', '--height', '256',
                                     '--samples', '1', '--frame', '156', '--frame', '719'])
    face_bytes = 256 * 256 * 4
    if len(faces) != 12 * face_bytes or any(faces[6*face_bytes:]):
        raise RuntimeError('Invalid 360 degree frame count or black tail')
    if len({faces[i*face_bytes:(i+1)*face_bytes] for i in range(6)}) != 6:
        raise RuntimeError('Repeated camera direction in cubemap')
