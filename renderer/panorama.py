"""Render six synchronized perspective views and encode a mono 360° MP4."""
from fractions import Fraction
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


def verify(film):
    path = film.output / (film.info['title'] + '-360.mp4')
    check(film, path)
    sp.run(encode.FFMPEG + ['-i', path, '-map', '0:v', '-map', '0:a?', '-f', 'null', '-'], check=True)
    print(path)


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
        output += convert + encode.avc_options(info)
    film.pipe((face, face), samples, frames, output + [dest], **options)


def export(film, width, samples, frame=None, with_viewer=False, *, quality='standard'):
    if quality not in ('standard', 'high'):
        raise ValueError('全景质量须为 standard 或 high')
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
        capture(film, width, samples, quality, 0, film.info['frames'], dest)
        mark_spherical(dest)
        target = encode.publish(film, dest, dest.name, validate=check)
        if with_viewer:
            from web.panorama import viewer
            viewer(film, target, Path(folder))
