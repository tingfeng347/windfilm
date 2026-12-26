"""Validate the entire byte stream, including color order, padding and the black tail."""
import json
import math
import struct
import os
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

# A reflection and a successful first sample cannot validate the second sample.
cube = ['--cubemap', '--width', '256', '--height', '256']
face_bytes = 256 * 256 * 4
cmd = [binary, *cube, '--samples', '2', '--frame', '0']
if subprocess.check_output(cmd) != bytes([255, 0, 0, 255]) * (6 * 256**2):
    raise RuntimeError('Incorrect two-sample cubemap')
bad = subprocess.run(cmd, env=dict(os.environ, WINDFILM_TEST_BAD_CAMERA='1'), capture_output=True)
if bad.returncode == 0 or bad.stdout or b'gpu.camera(shot)' not in bad.stderr:
    raise RuntimeError(f'Expected the second camera binding to be rejected: {bad.stderr!r}')

# Exercise all six orientations through both the CPU and the GPU. Verify a
# corner too, where a wrong tangent or a swapped right/up axis is visible.
for bad_args in (['--cube-border', '8'], ['--cubemap', '--cube-border', '65']):
    invalid = subprocess.run([binary, '--frame', '0', '--height', '256', *bad_args], capture_output=True)
    if invalid.returncode == 0 or invalid.stdout or b'--cube-border' not in invalid.stderr:
        raise RuntimeError(f'Accepted invalid cube border: {bad_args}')
for margin in (0, 16):
    data = subprocess.check_output([*cmd, '--deep', '--cube-border', str(margin)])
    for x, y in ((128, 128), (1, 253)):
        u, v = (x-127.5)/(128-margin), (127.5-y)/(128-margin)
        length = math.sqrt(u*u + v*v + 1)
        # The test scene faces -Z. Positive image Y points down.
        rays = [(1,v,u), (-1,v,-u), (u,1,v), (u,-1,-v), (u,v,-1), (-u,v,1)]
        for face, ray in enumerate(rays):
            pixel = struct.unpack_from('<4H', data, ((face*256 + y)*256 + x)*8)
            if pixel[3] != 65535 or any(abs(c-(a/length+1)*32767.5) > 2 for c, a in zip(pixel, ray)):
                raise RuntimeError(f'Unexpected face {face} at {x}, {y} with border {margin}: {pixel}')

# All six views must be rendered at one time, including six copies of black.
jump = binary.with_name('last-jump' + binary.suffix)
if jump.exists():
    faces = subprocess.check_output([jump, *cube, '--samples', '1', '--frame', '156', '--frame', '719'])
    if len(faces) != 12 * face_bytes or any(faces[6*face_bytes:]):
        raise RuntimeError('Invalid 360 degree frame count or black tail')
    if len({faces[i*face_bytes:(i+1)*face_bytes] for i in range(6)}) != 6:
        raise RuntimeError('Repeated camera direction in cubemap')

# At 28 seconds the bright garden dome is in front of the camera. A negative
# intersection used to draw a second, detached dome on the opposite face.
sunrise = binary.with_name('sunrise-mechanic' + binary.suffix)
if sunrise.exists():
    faces = subprocess.check_output([sunrise, *cube, '--samples', '1', '--frame', '672'])

    def bright_pixels(face, y0):
        return sum(faces[face * face_bytes + 4 * (y * 256 + x) + 2] > 120
                   for y in range(y0, y0 + 24) for x in range(92, 136))

    front, rear = bright_pixels(4, 105), bright_pixels(5, 125)
    if front < 100 or rear > 50:
        raise RuntimeError(f'Unexpected dome coverage at frame 672: front={front}, rear={rear}')
