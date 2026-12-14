"""Render six synchronized perspective views and encode a mono 360° MP4."""
import base64
from fractions import Fraction
import html
import mmap
from pathlib import Path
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
    video = encode.check_frames(path, info['frames'])
    if not any(item.get('projection') == 'equirectangular'
               for item in video.get('side_data_list', [])):
        raise ValueError('缺少 360° 等距柱状投影标记')
    if (video['width'] != 2 * video['height'] or video['codec_name'] != 'h264'
            or Fraction(video['avg_frame_rate']) != info['fps']):
        raise ValueError('全景视频的画幅、编码或帧率错误')


def verify(film):
    path = film.output / (film.info['title'] + '-360.mp4')
    check(film, path)
    sp.run(encode.FFMPEG + ['-i', path, '-map', '0:v', '-map', '0:a?', '-f', 'null', '-'], check=True)
    print(path)


def viewer(film, movie, folder):
    """Keep the offline viewer portable even for high bitrate masters."""
    template = Path(__file__).resolve().parents[1] / 'web/panorama.html'
    prefix, suffix = template.read_bytes().split(b'/*MP4*/')
    title = html.escape(film.info['title']).encode('utf8')
    preview = folder / 'viewer.mp4'
    sp.run(encode.FFMPEG + ['-i', movie, '-map', '0:v:0', '-map', '0:a?',
                           '-vf', 'scale=min(2048\\,iw):-2', '-c:v', 'libx264', '-crf', '18',
                           '-preset', 'fast', '-c:a', 'copy', '-movflags', '+faststart', preview],
           check=True)
    dest = folder / '360-preview.html'
    with dest.open('wb') as page, preview.open('rb') as video:
        page.write(prefix.replace(b'/*TITLE*/', title))
        while chunk := video.read(3 * 1024 * 1024):
            page.write(base64.b64encode(chunk))
        page.write(suffix.replace(b'/*TITLE*/', title))
    target = film.output / dest.name
    dest.replace(target)
    print(target)


def export(film, width, samples, frame=None, with_viewer=False):
    if frame is not None and not 0 <= frame < film.info['frames']:
        raise ValueError('全景帧号超出影片范围')
    face = width // 4
    # Project in full-resolution RGB before converting to subsampled YUV.
    filters = ('format=gbrp,tile=3x2,v360=input=c3x2:in_forder=rludfb:output=e'
               f':w={width}:h={width//2}:interp=cubic')
    with TemporaryDirectory(dir=film.output) as folder:
        if frame is not None:
            dest = Path(folder) / f'{frame}-360.png'
            frames = ['--frame', str(frame)]
            output = ['-vf', filters + ',format=rgb24', '-frames:v', '1']
        else:
            dest = Path(folder) / (film.info['title'] + '-360.mp4')
            frames = ['--start', '0', '--count', str(film.info['frames'])]
            output = encode.tracks(film, False, faststart=False)
            convert = encode.convert('yuv420p')
            convert[1] = filters + ',' + convert[1]
            output += convert + encode.avc_options(film.info)
        film.pipe((face, face), samples, ['--cubemap', *frames], output + [dest])
        if frame is None:
            mark_spherical(dest)
            check(film, dest)
            if (film.source / 'zh.srt').is_file():
                encode.disable_caption(dest)
        target = film.output / dest.name
        dest.replace(target)
        print(target)
        if with_viewer:
            viewer(film, target, Path(folder))
