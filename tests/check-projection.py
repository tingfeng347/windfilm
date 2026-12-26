"""Project a continuous XYZ bearing field. No GPU, FFmpeg or NumPy required."""
from array import array
import math
import subprocess as sp
import sys

face, border, width = 128, 8, 512
height = width // 2
cmd = [sys.argv[1], str(face), str(border), str(width), '1', '3']
source = array('H')
coords = [(i + .5 - face/2) / (face/2 - border) for i in range(face)]
for k in range(6):
    for y in coords:
        for x in coords:
            ray = [(1,-y,-x), (-1,-y,x), (x,1,y), (x,-1,-y), (x,-y,1), (-x,-y,-1)][k]
            length = math.sqrt(1+x*x+y*y)
            source.extend(round((v/length + 1)*32767.5) for v in ray)
            source.append(65535)
data = source.tobytes()
out = sp.check_output(cmd, input=data)
if len(out) != width*height*8:
    raise RuntimeError('Incomplete projection')
if sp.check_output(cmd[:-2] + ['2', '1'], input=data*2) != out*2:
    raise RuntimeError('Different output with multiple frames or worker counts')
pixels = memoryview(out).cast('H')
error = 0
for j in range(height):
    phi = math.pi*(.5 - (j+.5)/height)
    r, y = math.cos(phi), math.sin(phi)
    for i in range(width):
        lon = 2*math.pi*((i+.5)/width - .5)
        expected = (r*math.sin(lon), y, r*math.cos(lon), 1)
        start = (j*width+i)*4
        for a,b in zip(pixels[start:start+4], expected):
            error = max(error, abs(a - (b+1)*32767.5))
print(f'Max bearing error {error:.3f} / 65535')
if error >= 4:
    raise RuntimeError('Wrong axes, pole, wrap or cube boundary')
for bad, message in ((data[:-1], b'Incomplete spherical frame'), (data+b'x', b'Unexpected cube stream')):
    failed = sp.run(cmd, input=bad, capture_output=True)
    if failed.returncode == 0 or message not in failed.stderr:
        raise RuntimeError(f'Bad stream accepted or unexpected failure: {failed.stderr!r}')

# Constant per-face colours would jump from pure blue to pure red at +45°.
# At the top front-right corner all three contributing faces must be present.
cube = array('H')
for face_id in range(6):
    pixel = array('H', [65535 if face_id == c else 0 for c in (0, 2, 4)] + [65535])
    cube.extend(pixel * (face*face))
field = memoryview(sp.check_output(cmd, input=cube.tobytes())).cast('H')
for y, count in [(height//2, 2), (round(height * (.5 - math.atan(1/math.sqrt(2))/math.pi)), 3)]:
    x = 5*width//8
    start = (y*width + x)*4
    channels = field[start:start+3]
    if sum(v > 10000 for v in channels) != count or abs(sum(channels) - 65535) > 1:
        raise RuntimeError(f'Incorrect {count}-face overlap at {x}, {y}: {list(channels)}')
