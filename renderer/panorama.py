"""Render six synchronized perspective views and encode a mono 360° MP4."""
from fractions import Fraction
import json
import mmap
from pathlib import Path
import shutil
import struct
import subprocess as sp
from tempfile import TemporaryDirectory

from . import encode


def box(kind, payload):
    return struct.pack('>I4s', 8 + len(payload), kind) + payload


def mark_spherical(path):
    """Insert Spherical Video V2 inside the AVC sample description.

    The temporary MP4 is written with moov last, so growing it leaves every
    audio, subtitle and video chunk offset unchanged. Only moov is read into RAM.
    """
    header = box(b'svhd', bytes(4) + b'WindFilm\0')
    projection = box(b'prhd', bytes(16)) + box(b'equi', bytes(20))
    metadata = box(b'sv3d', header + box(b'proj', projection))
    with path.open('r+b') as file:
        with mmap.mmap(file.fileno(), 0, access=mmap.ACCESS_READ) as mp4:
            moov, = encode.children(mp4, 0, len(mp4), b'moov')
            pos = moov[0] - 8
            if moov[1] != len(mp4) or mp4[pos+4:pos+8] != b'moov':
                raise ValueError('全景封装需要文件末尾的标准 moov')
            data = bytearray(mp4[pos:])
        # FFmpeg maps our video stream first. FullBox stsd has 8 bytes before avc1.
        offsets = [0]
        start, end = 8, len(data)
        for tag in (b'trak', b'mdia', b'minf', b'stbl', b'stsd', b'avc1'):
            start, end = next(encode.children(data, start, end, tag), (None, None))
            if start is None:
                raise ValueError(f'全景视频缺少 {tag!r}')
            offsets.append(start - 8)
            if tag == b'stsd':
                start += 8
        for offset in offsets:
            size, = struct.unpack_from('>I', data, offset)
            if size < 8:
                raise ValueError('全景封装不支持扩展长度的轨道头')
            struct.pack_into('>I', data, offset, size + len(metadata))
        data[end:end] = metadata
        file.seek(pos)
        file.write(data)


def check(film, path):
    info = film.info
    streams = encode.probe(path)['streams']
    video = encode.check_frames(path, info['frames'], streams=streams)
    if not any(item.get('projection') == 'equirectangular'
               for item in video.get('side_data_list', [])):
        raise ValueError('缺少 360° 等距柱状投影标记')
    if (video['width'] != 2 * video['height'] or video['codec_name'] != 'h264'
            or Fraction(video['avg_frame_rate']) != info['fps']):
        raise ValueError('全景视频的画幅、编码或帧率错误')
    duration = Fraction(video.get('duration', '0'))
    expected = Fraction(info['frames'], info['fps'])
    if abs(duration - expected) > Fraction(1, 1000):
        raise ValueError('全景视频时长与原片不匹配')

    audio = [stream for stream in streams if stream.get('codec_type') == 'audio']
    subtitles = [stream for stream in streams if stream.get('codec_type') == 'subtitle']
    wants_audio = getattr(film, 'mix', film.source / 'audio/mix.wav').is_file()
    wants_subtitles = (film.source / 'zh.srt').is_file()
    if len(audio) != int(wants_audio):
        raise ValueError('全景视频音轨与原片不匹配')
    if audio and (audio[0].get('codec_name') != 'aac'
                  or audio[0].get('sample_rate') != '48000'
                  or audio[0].get('channels') != 2):
        raise ValueError('全景视频音轨编码、采样率或声道错误')
    # Allow for AAC packet padding and millisecond edit-list rounding.
    if audio and abs(Fraction(audio[0].get('duration', '0')) - expected) > Fraction(3, 100):
        raise ValueError('全景视频音轨时长与原片不匹配')
    if len(subtitles) != int(wants_subtitles):
        raise ValueError('全景视频字幕轨道与原片不匹配')
    if subtitles and (subtitles[0].get('codec_name') != 'mov_text'
                      or subtitles[0].get('tags', {}).get('language') != 'zho'
                      or subtitles[0].get('disposition', {}).get('default') != 0):
        raise ValueError('全景视频应包含默认关闭的中文 mov_text 字幕轨道')
    return video


def verify(film):
    path = film.output / (film.info['title'] + '-360.mp4')
    video = check(film, path)
    check_timing(path, video, film.info['frames'], film.info['fps'])
    sp.run(encode.FFMPEG + ['-i', path, '-map', '0:v', '-map', '0:a?', '-f', 'null', '-'], check=True)
    print(path)


def check_timing(path, video, count, fps):
    """B-frames arrive in decode order. Verify the sorted presentation timeline."""
    step = 1 / (Fraction(video['time_base']) * fps)
    if step.denominator != 1 or int(video.get('duration_ts', -1)) != count * step:
        raise ValueError(f'{path} 视频时间刻度或总时长错误')
    packets = json.loads(sp.check_output([
        'ffprobe', '-v', 'error', '-select_streams', 'v:0',
        '-show_entries', 'packet=pts,duration', '-of', 'json', path]))['packets']
    if len(packets) != count:
        raise ValueError(f'{path} 视频包数与帧数不一致')
    for i, packet in enumerate(sorted(packets, key=lambda p: int(p.get('pts', -1)))):
        if int(packet.get('pts', -1)) != i * step or int(packet.get('duration', -1)) != step:
            raise ValueError(f'{path} 第 {i} 帧的显示时间戳或时长错误')


def clocks(fps):
    # The default millisecond movie clock can truncate a 92-frame edit list.
    scale = str(fps * 1000)
    return ['-video_track_timescale', scale, '-movie_timescale', scale]


def projection(width):
    # Preserve the 1280 / 80 / 4096 recipe at 2K. Bound the working set for
    # larger outputs to six 4096-pixel faces and an 8192-pixel projection.
    face = min(4096, 16 * round(width * 5 / 128))
    return face, face // 16, min(8192, width * 2)


def capture(film, width, samples, quality, start, count, dest, *, still=False, mux=True):
    frames = ['--cubemap']
    if still:
        frames += ['--frame', str(start)]
    else:
        frames += ['--start', str(start), '--count', str(count)]
    options = {}
    if quality == 'high':
        # Keep the six faces, the interpolation and the final scale in RGB
        # until the one conversion to YUV for the video encoder.
        face, border, projected = projection(width)
        stitch = film.binary.with_name('windfilm-stitch' + film.binary.suffix)
        cmd = [stitch, str(face), str(border), str(projected), str(count), '5']
        frames.extend(['--cube-border', str(border)])
        options = dict(deep=True, projection=(cmd, (projected, projected // 2)))
        scale = (f'scale={width}:{width//2}:in_range=full:'
                 'flags=lanczos+accurate_rnd+full_chroma_int:sws_dither=ed')
        filters = scale + ':out_range=full,format=rgb48be' if still else (
            scale + ':out_color_matrix=bt709:out_range=tv,format=yuv420p,setsar=1,' + encode.COLOR)
        convert = ['-vf', filters] if still else ['-vf', filters, *encode.BT709]
    else:
        face = width // 4
        filters = ('format=gbrp,tile=3x2,v360=input=c3x2:in_forder=rludfb:output=e'
                   f':w={width}:h={width//2}:interp=cubic')
        convert = ['-vf', filters + ',format=rgb24'] if still else encode.convert('yuv420p', prefilter=filters)
    if still:
        output = convert + ['-frames:v', '1']
    else:
        output = encode.tracks(film, False, faststart=False) if mux else ['-an']
        info = dict(film.info, frames=count, cutBlack=film.info['cutBlack'] - start)
        output += convert + encode.avc_options(info) + clocks(info['fps'])
    film.pipe((face, face), samples, frames, output + [dest], **options)


def resume_movie(film, width, samples, quality, dest):
    info = film.info
    fps = info['fps']
    # Only the author knows when shadow maps and other temporal state can be
    # reset. Never split a continuous shot into arbitrary fixed-size slices.
    bounds = [0, *info['cuts'], info['frames']]
    if sorted(set(bounds)) != bounds:
        raise ValueError('影片的分段帧号必须严格递增且位于片长内')
    cache = film.binary.parents[2] / 'reels' / film.source.name / 'panorama' / f'{quality}-{width}'
    cache.mkdir(parents=True, exist_ok=True)
    settings = [width, quality, encode.digest(Path(__file__))]
    if quality == 'high':
        settings.append(encode.digest(film.binary.with_name('windfilm-stitch' + film.binary.suffix)))
    key = encode.fingerprint(film, samples, settings)
    lines = ['ffconcat version 1.0']
    for a, b in zip(bounds, bounds[1:]):
        clip = cache / f'{a:06d}-{b:06d}.mp4'
        stamp = f'{key}-{a}-{b}'
        # Round endpoints, not individual durations, so errors never accumulate.
        us = round(b * 1_000_000 / fps) - round(a * 1_000_000 / fps)
        lines += [f"file '{clip.name}'", f'duration {us}us']
        if encode.reusable(clip, stamp, b-a):
            print(f'复用全景第 {a}–{b-1} 帧', flush=True)
            continue
        print(f'渲染全景第 {a}–{b-1} 帧', flush=True)
        partial = clip.with_suffix('.part.mp4')
        capture(film, width, samples, quality, a, b-a, partial, mux=False)
        stream = encode.check_frames(partial, b-a)
        if (stream['width'], stream['height'], stream['codec_name'], stream['pix_fmt']) != (
                width, width//2, 'h264', 'yuv420p'):
            raise ValueError(f'{partial} 全景片段画幅或编码错误')
        check_timing(partial, stream, b-a, fps)
        partial.replace(clip)
        clip.with_suffix('.sha256').write_text(stamp + ' ' + encode.digest(clip), encoding='ascii')
    playlist = cache / 'list.ffconcat'
    playlist.write_text('\n'.join(lines) + '\n', encoding='ascii')
    sp.run([*encode.FFMPEG, '-f', 'concat', '-safe', '1', '-i', playlist,
            *encode.tracks(film, False, faststart=False), '-c:v', 'copy', *clocks(fps), dest], check=True)


def progressive(path):
    """Relocate moov without remuxing away sv3d. Missing qt-faststart is OK."""
    move = shutil.which('qt-faststart')
    if not move:
        return

    def hashes(file):
        return sp.check_output([*encode.FFMPEG, '-i', file, '-map', '0', '-c', 'copy',
                                '-f', 'streamhash', '-hash', 'sha256', '-'])

    fast = path.with_suffix('.fast.mp4')
    sp.run([move, path, fast], check=True, stdout=sp.DEVNULL)
    with fast.open('rb') as file, mmap.mmap(file.fileno(), 0, access=mmap.ACCESS_READ) as data:
        moov, = encode.children(data, 0, len(data), b'moov')
        media = next(encode.children(data, 0, len(data), b'mdat'), None)
        if media is None or moov[1] > media[0]:
            raise ValueError('全景 MP4 索引前移失败')
    if hashes(path) != hashes(fast):
        raise ValueError('全景 MP4 索引前移后码流不一致')
    fast.replace(path)


def export(film, width, samples, frame=None, with_viewer=False, *, quality='standard', resume=False):
    if quality not in ('standard', 'high'):
        raise ValueError('全景质量须为 standard 或 high')
    if frame is not None and resume:
        raise ValueError('全景静帧不能续渲')
    if frame is not None and with_viewer:
        raise ValueError('离线全景播放器需要视频')
    if frame is not None and not 0 <= frame < film.info['frames']:
        raise ValueError('全景帧号超出影片范围')
    with TemporaryDirectory(dir=film.output) as folder:
        if frame is not None:
            dest = Path(folder) / f'{frame}-360.png'
            capture(film, width, samples, quality, frame, 1, dest, still=True)
            print(dest.replace(film.output / dest.name))
            return
        dest = Path(folder) / (film.info['title'] + '-360.mp4')
        if resume:
            resume_movie(film, width, samples, quality, dest)
        else:
            capture(film, width, samples, quality, 0, film.info['frames'], dest)
        mark_spherical(dest)
        if resume or quality == 'high':
            progressive(dest)

        def validate(film, path):
            video = check(film, path)
            if video['width'] != width:
                raise ValueError('全景视频宽度与请求不一致')
            check_timing(path, video, film.info['frames'], film.info['fps'])

        target = encode.publish(film, dest, dest.name, validate=validate)
        if with_viewer:
            from web.panorama import viewer
            viewer(film, target, Path(folder))
