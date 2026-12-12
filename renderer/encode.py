"""Stream and package offline renders with FFmpeg. All paths stay inside the checkout."""
import hashlib
import json
import mmap
from pathlib import Path
import struct
import subprocess as sp
import sys
from tempfile import TemporaryDirectory

FFMPEG = ['ffmpeg', '-nostdin', '-v', 'error', '-xerror', '-y']
BT709 = ['-color_primaries', 'bt709', '-color_trc', 'bt709', '-colorspace', 'bt709',
         '-color_range', 'tv']
# Keep color information on the filtered frames as well as the container.
COLOR = 'setparams=range=tv:color_primaries=bt709:color_trc=bt709:colorspace=bt709'
AVC = ['-c:v', 'libx264', '-crf', '14', '-preset', 'fast', '-g', '48']
AAC = ['-c:a', 'aac', '-b:a', '320k', '-ar', '48000', '-ac', '2']


def children(mp4, start, end, target):
    while start + 8 <= end:
        size, kind = struct.unpack_from('>I4s', mp4, start)
        head = 8
        if size == 0:
            size = end - start
        elif size == 1:
            size = struct.unpack_from('>Q', mp4, start + 8)[0]
            head = 16
        if size < head or start + size > end:
            raise ValueError('损坏的 MP4 数据块')
        if kind == target:
            yield start + head, start + size
        start += size


def disable_caption(path):
    # Some MP4 muxers enable a lone subtitle track even with -disposition:s:0 0.
    with path.open('r+b') as f, mmap.mmap(f.fileno(), 0) as mp4:
        moov, = children(mp4, 0, len(mp4), b'moov')
        flags = []
        for track in children(mp4, *moov, b'trak'):
            media, = children(mp4, *track, b'mdia')
            handler, = children(mp4, *media, b'hdlr')
            if mp4[handler[0]+8:handler[0]+12] == b'sbtl':
                header, = children(mp4, *track, b'tkhd')
                flags.append(header[0]+3)
        flag, = flags
        if mp4[flag] not in (2, 3):
            raise ValueError('未知的字幕轨道标记')
        mp4[flag] &= 0xfe


def probe(path):
    return json.loads(sp.check_output(['ffprobe', '-v', 'error', '-of', 'json',
                                       '-show_format', '-show_streams', path]))


def check_frames(path, frames):
    stream = probe(path)['streams'][0]
    if stream['codec_type'] != 'video' or int(stream.get('nb_frames', 0)) != frames:
        raise ValueError(f'{path} 视频不完整，应有 {frames} 帧')
    if any(stream.get(key) != 'bt709' for key in ('color_space', 'color_transfer', 'color_primaries')):
        raise ValueError(f'{path} 缺少 BT.709 色彩标记')


def tracks(film, master):
    inputs, maps = [], ['-map', '0:v:0']
    mix, subs = film.source / 'audio/mix.wav', film.source / 'zh.srt'
    if mix.is_file():
        inputs += ['-i', mix]
        maps += ['-map', '1:a:0']
        maps += ['-c:a', 'alac'] if master and film.info['lossless_audio'] else AAC
    if subs.is_file():
        inputs += ['-i', subs]
        maps += ['-map', '2:s:0' if mix.is_file() else '1:s:0', '-c:s', 'mov_text',
                 '-disposition:s:0', '0', '-metadata:s:s:0', 'language=zho',
                 '-metadata:s:s:0', 'handler_name=简体中文']
        if mix.is_file():
            maps += ['-metadata:s:a:0', 'language=zho']
    return inputs + maps + ['-metadata', 'title=' + film.info['title'], '-movflags', '+faststart']


def publish(film, temp, name):
    check_frames(temp, film.info['frames'])
    if (film.source / 'zh.srt').is_file():
        disable_caption(temp)
    target = film.output / name
    temp.replace(target)
    print(target, flush=True)


def convert(fmt):
    return ['-vf', 'scale=in_range=full:out_color_matrix=bt709:out_range=tv:'
            f'flags=bicubic+accurate_rnd+full_chroma_int,format={fmt},setsar=1,{COLOR}', *BT709]


def preview(film, size, samples):
    with TemporaryDirectory(dir=film.output) as folder:
        dest = Path(folder) / 'preview.mp4'
        film.pipe(size, samples, ['--start', '0', '--count', str(film.info['frames'])],
                  tracks(film, False) + convert('yuv420p') + AVC + [dest])
        publish(film, dest, dest.name)


def hevc(requested, deep):
    encoders = sp.check_output(['ffmpeg', '-hide_banner', '-encoders'])
    codec = requested
    if codec == 'auto':
        hardware = sys.platform == 'darwin' and b'hevc_videotoolbox' in encoders
        codec = 'hevc_videotoolbox' if hardware else 'libx265'
    if codec.encode() not in encoders:
        raise RuntimeError(f'当前 FFmpeg 缺少 {codec} 编码器')
    use_hw = codec == 'hevc_videotoolbox'
    fmt = ('p010le' if use_hw else 'yuv420p10le') if deep else 'yuv420p'
    quality = (['-b:v', '106M', '-maxrate', '150M'] if use_hw else
               ['-crf', '15', '-preset', 'fast', '-x265-params', 'log-level=error'])
    return (convert(fmt) + ['-an', '-c:v', codec, '-profile:v', 'main10' if deep else 'main',
                            '-tag:v', 'hvc1', '-g', '48', '-video_track_timescale', '24000'] + quality)


def fingerprint(film, samples, settings):
    # Sound and subtitles are muxed afresh, so a mix edit needn't invalidate the picture.
    root = film.source.parents[1]
    h = hashlib.sha256(json.dumps([film.info, samples, settings], sort_keys=True).encode())
    h.update(sp.check_output(['ffmpeg', '-version']))
    sources = [root / 'CMakeLists.txt', root / 'render.py', Path(__file__), film.binary]
    for folder in (root / 'renderer', film.source):
        sources.extend(p for p in sorted(folder.rglob('*'))
                       if p.suffix in ('.cpp', '.h', '.hpp', '.wgsl', '.rle', '.cmake')
                       and not {'out', 'build', 'audio'}.intersection(p.relative_to(folder).parts))
    for source in sources:
        h.update(source.relative_to(root).as_posix().encode())
        h.update(hashlib.sha256(source.read_bytes()).digest())
    return h.hexdigest()


def reusable(segment, key, frames):
    try:
        expected = segment.with_suffix('.sha256').read_text(encoding='ascii')
        if not expected.startswith(key + ' '):
            return False
        if expected.split() != [key, digest(segment)]:
            return False
        check_frames(segment, frames)
        return True
    except (OSError, ValueError, sp.CalledProcessError):
        return False


def digest(path):
    h = hashlib.sha256()
    with path.open('rb') as file:
        for data in iter(lambda: file.read(1 << 20), b''):
            h.update(data)
    return h.hexdigest()


def master(film, args, temp):
    info = film.info
    settings = hevc(args.encoder, info['deep'])
    key = fingerprint(film, args.samples, settings)
    cache = film.binary.parents[2] / 'reels' / film.source.name
    cache.mkdir(parents=True, exist_ok=True)
    bounds = [0, *info['cuts'], info['frames']]
    if sorted(set(bounds)) != bounds:
        raise ValueError('影片的分段帧号必须严格递增且位于片长内')
    lines = ['ffconcat version 1.0']
    for start, end in zip(bounds, bounds[1:]):
        segment = cache / f'{start:06d}.mp4'
        lines.append(f"file '{segment.name}'")
        if args.resume and reusable(segment, key, end-start):
            print(f'复用第 {start}–{end-1} 帧', flush=True)
            continue
        print(f'渲染第 {start}–{end-1} 帧', flush=True)
        partial = segment.with_suffix('.part.mp4')
        film.pipe((info['width'], info['height']), args.samples or info['samples'],
                  ['--start', str(start), '--count', str(end-start)], settings + [partial],
                  deep=info['deep'], master=args.samples is None)
        check_frames(partial, end-start)
        partial.replace(segment)
        segment.with_suffix('.sha256').write_text(key + ' ' + digest(segment), encoding='ascii')
    playlist = cache / 'list.ffconcat'
    playlist.write_text('\n'.join(lines) + '\n', encoding='ascii')
    sp.run(FFMPEG + ['-f', 'concat', '-i', playlist] + tracks(film, True) +
           ['-c:v', 'copy', '-tag:v', 'hvc1', '-video_track_timescale', '24000', temp], check=True)


def movie(film, args):
    info = film.info
    name = info['title']
    high = film.output / (name + '-4K.mp4')
    with TemporaryDirectory(dir=film.output) as directory:
        temp = Path(directory) / 'video.mp4'
        if args.compat:
            if not high.is_file():
                raise ValueError(f'没有可用于转换的 4K 版 {high}')
            check_frames(high, info['frames'])
        else:
            master(film, args, temp)
            publish(film, temp, high.name)
        width = 2 * round(info['width'] * 540 / info['height'])
        scale = f'scale={width}:1080:flags=lanczos,format=yuv420p,setsar=1,{COLOR}'
        sp.run(FFMPEG + ['-i', high] + tracks(film, False) + ['-vf', scale] + BT709 + AVC +
               [temp], check=True)
        publish(film, temp, name + '.mp4')
