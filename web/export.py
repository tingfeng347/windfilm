"""Package WindFilm draw commands and resources into a standalone document."""
from array import array
import base64
import gzip
import hashlib
import html
import json
import math
import os
from pathlib import Path
import subprocess as sp
import sys
from tempfile import TemporaryDirectory
from urllib.parse import quote

WEB = Path(__file__).resolve().parent
ROOT = WEB.parent


def pack(data, level=3):
    return base64.b64encode(gzip.compress(data, compresslevel=level, mtime=0)).decode('ascii')


def recording(lines, count):
    setup, frames, buffers, lenses = [], [], {}, {}
    commands = setup
    for line in lines.splitlines():
        command = json.loads(line)
        if command[0] == 'frame':
            if frames and (not commands or commands[-1][0] != 'present'):
                raise ValueError('网页绘制指令不完整')
            commands = []
            frames.append(commands)
        elif command[0] == 'buffer':
            buffers[command[1]] = command[2:] + [bool(frames)]
        elif command[0] == 'lens':
            lenses[command[1]] = command[2:]
        elif command[0] == 'texture':
            setup.append(command)
        else:
            if command[:3] == ['draw', 'screen', 'aperture']:
                source = next(view for binding, _, view in command[10:] if binding == 8)
                commands[-1].append(source)
            commands.append(command)
    if len(frames) != count or not frames or not commands or commands[-1][0] != 'present':
        raise ValueError('网页绘制指令不完整')
    return dict(setup=setup, frames=frames, buffers=buffers, lenses=lenses)


def chapters(info, options):
    visible = min(info['frames'], info['cutBlack'])
    if not isinstance(options, dict) or visible < 1:
        raise ValueError('交互配置必须是对象，影片至少需要一个可见帧')
    starts = [0] + [frame for frame in info['cuts'] if 0 < frame < visible]
    shots = options.get('shots', [dict(frame=frame, title=f'镜头 {index+1}')
                                  for index, frame in enumerate(starts)])
    if not isinstance(shots, list) or not shots:
        raise ValueError('shots 必须是非空的镜头列表')
    shots = [shot.copy() if isinstance(shot, dict) else shot for shot in shots]
    explore = options.get('explore')
    if isinstance(explore, dict):
        explore = explore.copy()
    previous = -1
    for index, shot in enumerate(shots + ([explore] if explore is not None else [])):
        if not isinstance(shot, dict) or not isinstance(shot.get('title'), str) or not shot['title'].strip():
            raise ValueError('镜头必须提供非空的 title')
        frame = shot.get('frame')
        if type(frame) is not int or not 0 <= frame < visible:
            raise ValueError(f'交互场景的 frame 须在 0 至 {visible-1} 之间，不能使用片尾黑场')
        if index < len(shots):
            if (index == 0 and frame != 0) or frame <= previous:
                raise ValueError('shots 须从第 0 帧开始，按帧号递增')
            previous = frame
        floor = shot.get('floor', options.get('floor'))
        if floor is not None and (type(floor) not in (int, float) or not math.isfinite(floor)):
            raise ValueError('floor 必须是相机最低高度的有限数值')
        shot['floor'] = floor
    for index, shot in enumerate(shots):
        end = shots[index+1]['frame'] if index+1 < len(shots) else visible
        still = shot.setdefault('still', (shot['frame']+end)//2)
        if type(still) is not int or not shot['frame'] <= still < end:
            raise ValueError('暂停选镜头时使用的 still 必须在该镜头内')
    return visible, shots, explore


def camera_constants(source, transfers):
    """Factor constant camera words (e.g. viewport size) out of all time samples."""
    cameras = [item for item in transfers if item[0] == 'CAMERA' and item[4]]
    if len(cameras) < 2 or len({item[3] for item in cameras}) != 1 or cameras[0][3] % 4:
        return {}
    fields = None
    with source.open('rb') as assets:
        for _, _, offset, size, _ in cameras:
            assets.seek(offset)
            words = memoryview(assets.read(size)).cast('I')
            if fields is None:
                fields = {i: value for i, value in enumerate(words) if value}
            else:
                fields = {i: value for i, value in fields.items() if words[i] == value}
    return fields


def shared_prefix(a, b, stride):
    """Match complete records only. Never quantize a coordinate or reorder triangles."""
    end = min(len(a), len(b))
    step = 4096 * stride
    start = 0
    while start < end and a[start:start+step] == b[start:start+step]:
        start += step
    pos = min(start, end)
    while pos + stride <= end and a[pos:pos+stride] == b[pos:pos+stride]:
        pos += stride
    return pos


def index_deltas(payload):
    indices = array('I', payload)
    if sys.byteorder != 'little':
        indices.byteswap()
    previous = 0
    for i, value in enumerate(indices):
        indices[i] = (value - previous) & 0xffffffff
        previous = value
    if sys.byteorder != 'little':
        indices.byteswap()
    return indices.tobytes()


def blocks(data, source, batch_size=24, block_bytes=12*1024*1024, shared=None, prefix='', steps=1,
           tracks=None):
    frames = data.pop('frames')
    transfers = list(data['buffers'].values())
    for commands in [data['setup'], *frames]:
        transfers.extend(command for command in commands if command[0] == 'upload')
    if shared is None:
        shared = {}
    # Split the payload, not just the commands. Shared geometry stays in one
    # place. Buffers referenced in several phases keep one copy, by first use.
    phase = {}
    if steps > 1:
        for i, frame in enumerate(frames):
            for cmd in frame:
                if cmd[0] == 'draw':
                    for token in [cmd[9], *(b[1] for b in cmd[10:])]:
                        if token and data['buffers'][token][4]:
                            phase.setdefault(data['buffers'][token][2], i % steps)
    ranges = []
    previous_end = 0
    for transfer in sorted(transfers, key=lambda item: item[2]):
        offset, size = transfer[2:4]
        if offset != previous_end:
            raise ValueError('网页资源偏移无效')
        previous_end = offset + size
        separate = size > 256*1024
        dynamic = transfer[0] != 'upload' and transfer[4]
        if (not ranges or separate or ranges[-1][1] or dynamic != ranges[-1][2]
                or previous_end - ranges[-1][0] > block_bytes):
            ranges.append((offset, separate, dynamic, []))
        ranges[-1][3].append(transfer)
    if previous_end != source.stat().st_size:
        raise ValueError('网页缓冲数据不完整')

    constants = camera_constants(source, transfers) if steps > 1 else {}
    if constants:
        data['cameraWords'] = list(constants.items())

    def dependencies(commands):
        used = set()
        for command in commands:
            if command[0] == 'upload':
                used.add(command[-1])
            elif command[0] == 'draw':
                if command[9]:
                    used.add(data['buffers'][command[9]][-1])
                for _, buffer, _ in command[10:]:
                    if buffer:
                        used.add(data['buffers'][buffer][-1])
        return sorted(used)

    # One independent base per layout, scoped to this capture. The runtime can
    # seek directly to any shot without walking a chain of previous frames.
    bases = {}

    def embed(key, payload, kind=None):
        encoded = pack(payload)
        layout = ''
        # Choose a byte-plane layout from a bounded sample. Keep the original
        # bytes unless the gain also holds for the complete buffer.
        strides = {'INDEX': (4,), 'STORAGE': (32, 48, 64)}.get(kind, ())
        candidates = [n for n in strides if len(payload) % n == 0]
        if candidates:
            def shuffle(data, stride):
                return b''.join(data[i::stride] for i in range(stride))
            sample = payload[:96*1024]
            stride = min(candidates, key=lambda n: len(pack(shuffle(sample, n))))
            base = bases.setdefault((kind, stride), (key, payload))
            head = shared_prefix(payload, base[1], stride) if base[0] != key else 0
            if head < 64 * 1024:
                head = 0
            tail = payload[head:]
            shuffled = pack(shuffle(tail, stride), 9)
            flags = f' data-stride="{stride}"'
            if head:
                flags += f' data-head="{head}" data-base="{base[0][7:]}"'
            if kind == 'INDEX':
                delta = pack(shuffle(index_deltas(tail), 4), 9)
                if len(delta) < len(shuffled) * .95:
                    shuffled = delta
                    flags += ' data-delta="1"'
            if len(shuffled) < len(encoded) * .95:
                encoded = shuffled
                layout = flags
            # Compress repeated records without using a different GPU index
            # order (which can change derivatives at subpixel triangle edges).
            if kind == 'STORAGE' and len(payload) <= block_bytes:
                rows = [sample[i:i+stride] for i in range(0, len(sample), stride)]
                if len(set(rows)) < .8*len(rows):
                    table = {}
                    indices = array('I')
                    for i in range(0, len(payload), stride):
                        indices.append(table.setdefault(payload[i:i+stride], len(table)))
                    if sys.byteorder != 'little':
                        indices.byteswap()
                    dictionary = shuffle(b''.join(table), stride)
                    compact = pack(dictionary + shuffle(indices.tobytes(), 4))
                    if len(compact) < len(encoded) * .95:
                        encoded = compact
                        layout = f' data-stride="{stride}" data-records="{len(indices)}"'
        return f'<script id="{key}" type="text/plain"{layout}>{encoded}</script>'

    chunks = []
    with source.open('rb') as assets:
        for begin, _, _, entries in ranges:
            groups = {}
            for transfer in entries:
                groups.setdefault(phase.get(transfer[2], 0), []).append(transfer)
            assets.seek(begin)
            raw = assets.read(entries[-1][2] + entries[-1][3] - begin)
            if constants and any(item[0] == 'CAMERA' and item[4] for item in entries):
                raw = bytearray(raw)
                for kind, _, offset, size, dynamic in entries:
                    if kind == 'CAMERA' and dynamic:
                        words = memoryview(raw)[offset-begin:offset-begin+size].cast('I')
                        for i in constants:
                            words[i] = 0
            for group in groups.values():
                payload = raw if len(groups) == 1 else b''.join(
                    raw[offset-begin:offset-begin+size] for _, _, offset, size, *_ in group)
                digest = hashlib.sha256(payload).digest()
                if digest not in shared:
                    shared[digest] = len(shared)
                    kind = group[0][0] if len(group) == 1 and len(payload) > 256*1024 else None
                    chunks.append(embed(f'assets-{shared[digest]}', payload, kind))
                offset = 0
                for transfer in group:
                    transfer[2] = offset
                    offset += transfer[3]
                    transfer.append(shared[digest])
    data.update(batchSize=batch_size, batches=[], initial=dependencies(data['setup']),
                screen=frames[0][-1][1], prefix=prefix)
    # One track per sample offset. Only track 0 includes the optional explore frame.
    for phase_index in range(steps):
        track = dict(batches=[], prefix=f'{prefix}sub{phase_index}-') if phase_index else data
        if phase_index:
            data.setdefault('subtracks', []).append(track)
        packed = []
        for start in range(phase_index, len(frames), batch_size*steps):
            batch = frames[start:start+batch_size*steps:steps]
            commands = (command for frame in batch for command in frame)
            track['batches'].append(dependencies(commands))
            packed.append(json.dumps(batch, separators=(',', ':')).encode())
        # request() caches both commands and their exact dependencies per prefix.
        if tracks is not None:
            key = (tuple(hashlib.sha256(raw).digest() for raw in packed),
                   tuple(tuple(ids) for ids in track['batches']))
            if key in tracks:
                track['prefix'] = tracks[key]
                continue
            tracks[key] = track['prefix']
        for i, raw in enumerate(packed):
            chunks.append(embed(f"{track['prefix']}frames-{i}", raw))
    return '\n'.join(chunks)


def share_setup(master, motion):
    def signature(profile):
        commands = [item for item in profile['setup'] if item[0] != 'texture']
        buffers = {key: spec for key, spec in profile['buffers'].items() if not spec[4]}
        return commands, buffers

    if signature(master) != signature(motion):
        return
    source = {item[1]: item for item in motion['setup'] if item[0] == 'texture'}
    targets = [item for item in master['setup'] if item[0] == 'texture']
    same = {item[1] for item in targets if source.get(item[1]) == item}
    for item in master['setup']:
        if item[0] in ('upload', 'noise') and item[1] not in same:
            return
        if item[0] == 'pass' and any(view[0] and view[0] not in same for view in item[1:3]):
            return
        if item[0] == 'draw' and any(view[0] and view[0] not in same for _, _, view in item[10:]):
            return
    master['sharedTextures'] = sorted(same)
    master['setup'] = [item for item in targets if item[1] not in same]
    master['initial'] = []


def prepare(scene):
    from renderer.build import build_release

    build = ROOT / 'build/web' / scene.name
    build_release(WEB, build, f'-Dscene={scene.as_posix()}')
    binary = build / 'bin' / ('capture.exe' if os.name == 'nt' else 'capture')
    info = json.loads(sp.check_output([binary, '--info'], cwd=ROOT))
    return binary, info


def opening(page, scene):
    """Only embed the selected film's stills. New scenes get a neutral title."""
    folder = WEB / 'openings'
    css = (folder / 'title.css').read_text('utf8')
    titles = {
        'last-jump': 'THE LAST JUMP',
        'before-rain': 'BEFORE THE RAIN',
        'knock-back': 'KNOCK BACK',
        'sunrise-mechanic': 'THE SUNRISE MECHANIC',
        'transit': '',
    }
    key = scene.name if scene.parent == ROOT / 'films' else None
    if scene == ROOT / '.agents/skills/windworld/assets':
        key = 'transit'
    poster = ''
    if key in titles:
        css += (folder / f'{key}.css').read_text('utf8')

        def still(suffix):
            data = (folder / f'{key}{suffix}.webp').read_bytes()
            return 'data:image/webp;base64,' + base64.b64encode(data).decode('ascii')

        poster = ('<picture aria-hidden="true">'
                  f'<source media="(max-aspect-ratio: 4/5)" srcset="{still("-portrait")}">'
                  f'<img alt="" src="{still("")}" fetchpriority="high"></picture>')
    return (page.replace('/*OPENING_CSS*/', css).replace('/*POSTER*/', poster)
            .replace('/*SUBTITLE*/', titles.get(key, '')))


def package(scene, binary, info, width, dimensions, navigation='', *, demo=False):
    from . import glsl

    compiler = glsl.compiler()
    if demo and not compiler:
        raise RuntimeError('发布演示需要 Dawn Tint。请先运行 python3 render.py build 或设置 WINDFILM_TINT。')
    dual_resolution = width is None and info['width'] > 2560
    width, height = dimensions(info, info['width'] if width is None else width)
    script = scene / 'interaction.js'
    custom = script.is_file()
    config = scene / 'interaction.json'
    options = json.loads(config.read_text('utf8')) if config.exists() else {}
    visible, shots, explore = chapters(info, options)
    steps = info.get('subframes', 1)
    args = [binary, '--start', '0', '--count', str(visible)]
    if explore is not None:
        if not custom:
            raise ValueError('explore 需要对应的 interaction.js')
        args.extend(['--explore', str(explore['frame'])])
    elif custom:
        args.append('--interactive')
    shared = {}
    tracks = {} if steps > 1 else None
    entries = set()
    storage_slots = set()

    def capture(size, prefix=''):
        cmd = args + ['--width', str(size[0]), '--height', str(size[1])]
        cmd.extend(['--samples', '1'])
        if prefix:
            cmd.append('--playback')
        with TemporaryDirectory(dir=binary.parent.parent) as folder:
            relative = Path(folder).relative_to(ROOT)
            lines = sp.check_output(cmd, cwd=ROOT, env=dict(os.environ, WINDFILM_CAPTURE=str(relative)))
            profile = recording(lines, visible * steps + int(explore is not None))
            if compiler:
                storage_slots.update(slot for kind, slot, *_ in profile['buffers'].values() if kind == 'STORAGE')
                for commands in [profile['setup'], *profile['frames']]:
                    for command in commands:
                        if command[0] == 'draw':
                            entries.update(name for name in command[1:3] if name)
            profile.update(width=size[0], height=size[1], shader=(Path(folder) / 'scene.wgsl').read_text('utf8'))
            return profile, blocks(profile, Path(folder) / 'assets.bin', shared=shared, prefix=prefix, steps=steps, tracks=tracks)

    data, chunks = capture((width,height))
    data.update(title=info['title'], fps=info['fps'], frameCount=visible, shots=shots, explore=explore)
    data['subframes'] = steps
    if steps > 1:
        data['cuts'] = info['cuts']
    if dual_resolution:
        motion, live = capture(dimensions(info, 2560), 'live-')
        if motion['shader'] != data['shader']:
            raise ValueError('交互分辨率和母版需要使用相同的 WGSL')
        del motion['shader']
        share_setup(data, motion)
        data['motion'] = motion
        chunks = live + '\n' + chunks
        if steps > 1:
            economy, extra = capture(dimensions(info, 1600), 'eco-')
            if economy.pop('shader') != data['shader']:
                raise ValueError('低功耗档与母版需要使用相同的 WGSL')
            share_setup(economy, motion)
            data['economy'] = economy
            chunks = extra + '\n' + chunks
    logic = script.read_text('utf8') if custom else 'function createInteraction() { return {}; }'
    scripts = ['fullscreen.js', 'runtime.js', 'webgpu.js', 'camera.js', 'noise.js']
    if compiler:
        try:
            stages = glsl.shaders(compiler, data['shader'], entries, storage_slots)
        except (OSError, sp.CalledProcessError, KeyError, ValueError) as exc:
            detail = getattr(exc, 'stderr', None) or str(exc)
            if demo:
                raise RuntimeError(f'{scene.name} WebGL 2 着色器编译失败，{detail}') from exc
            print(f'{scene.name} 仅导出 WebGPU 版本，WebGL 2 编译失败，{detail}', file=sys.stderr)
        else:
            chunks += '\n<script id="glsl" type="text/plain">' + pack(json.dumps(stages).encode()) + '</script>'
            scripts.append('webgl.js')
    sources = [(WEB / name).read_text('utf8') for name in scripts]
    module = '\n'.join([*sources, logic, (WEB / 'app.js').read_text('utf8')]).replace('</script', '<\\/script')
    page = (WEB / 'index.html').read_text('utf8').replace('/*NAVIGATION*/', navigation)
    page = opening(page, scene)
    page = page.replace('/*REEL*/', 'WindFilm.webm' if demo else '')
    page = page.replace('/*TITLE*/', html.escape(info['title']))
    page = page.replace('/*SCENE*/', pack(json.dumps(data, separators=(',', ':')).encode()))
    page = page.replace('/*SCRIPT*/', module).replace('/*ASSETS*/', chunks)
    return page


def export(scene, destination, width, dimensions, *, demo=False):
    page = package(scene, *prepare(scene), width, dimensions, demo=demo)
    target = destination / 'index.html'
    destination.mkdir(parents=True, exist_ok=True)
    target.write_text(page, encoding='utf8')
    return target


def collection(scenes, destination, width, dimensions):
    entries = [(scene, *prepare(scene)) for scene in scenes]
    if not entries:
        raise ValueError('没有可导出的影片')
    urls = ['index.html' if index == 0 else 'scene-' + scene.name + '.html'
            for index, (scene, _, _) in enumerate(entries)]
    destination.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=destination) as temp:
        for index, (scene, binary, info) in enumerate(entries):
            options = []
            for position, (_, _, other) in enumerate(entries):
                selected = ' selected' if position == index else ''
                options.append(f'<option value="{quote(urls[position])}"{selected}>{html.escape(other["title"])}</option>')
            select = '<select id="scenes" aria-label="切换场景">' + ''.join(options) + '</select>'
            page = package(scene, binary, info, width, dimensions, select)
            (Path(temp) / urls[index]).write_text(page, encoding='utf8')
        for url in reversed(urls):
            (Path(temp) / url).replace(destination / url)
    return destination / urls[0]


if __name__ == '__main__':
    sys.exit(sp.call([sys.executable, ROOT / 'render.py', 'web', *sys.argv[1:]]))
