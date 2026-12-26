#!/usr/bin/env python3
"""Build and render a film from this checkout. Requires Python 3.9 or newer."""
import argparse
from contextlib import ExitStack
import json
import os
from pathlib import Path
import shutil
import subprocess as sp
import sys
from tempfile import TemporaryDirectory

from renderer import encode
from renderer.build import build_release

ROOT = Path(__file__).resolve().parent
BUILD = ROOT / 'build' / 'native'
FILMS = ROOT / 'films'
OUT = ROOT / 'out'
FFMPEG = encode.FFMPEG


def films():
    return sorted(path.parent.name for path in FILMS.glob('*/film.cpp'))


def require(*programs):
    for program in programs:
        if not shutil.which(program):
            raise RuntimeError(f'找不到 {program}，请检查 PATH 和 README 中的环境要求')


def build(name):
    build_release(ROOT, BUILD, target=name)


def dimensions(info, width):
    height = round(width * info['height'] / info['width'] / 2) * 2
    if not (256 <= width <= 8192 and 120 <= height <= 8192 and width % 2 == 0):
        raise ValueError('请使用偶数宽度，画幅须在 256×120 到 8192×8192 之间')
    return width, height


class Film:
    def __init__(self, name):
        self.source = FILMS / name
        self.output = OUT / name
        self.binary = BUILD / 'bin' / (name + ('.exe' if os.name == 'nt' else ''))
        self.info = json.loads(sp.check_output([self.binary, '--info'], cwd=ROOT))
        self.output.mkdir(parents=True, exist_ok=True)

    def pipe(self, size, samples, frames, encode, deep=False, master=False, *, projection=None):
        """Stream raw pixels to FFmpeg. A truncated render fails even if FFmpeg succeeds."""
        w, h = size
        command = [self.binary, '--width', str(w), '--height', str(h), '--samples', str(samples)]
        if deep:
            command.append('--deep')
        if master:
            command.append('--master')
        rate = self.info['fps']
        if projection:
            filter_command, (w, h) = projection
        elif '--cubemap' in frames:
            rate *= 6
        video = ['-f', 'rawvideo', '-pixel_format', 'rgba64le' if deep else 'bgra',
                 '-video_size', f'{w}x{h}', '-framerate', str(rate), '-i', '-']
        with ExitStack() as stack:
            source = stack.enter_context(sp.Popen(command + frames, cwd=ROOT, stdout=sp.PIPE))
            last = source
            if projection:
                last = stack.enter_context(sp.Popen(filter_command, stdin=source.stdout, stdout=sp.PIPE))
                source.stdout.close()
            sp.run(FFMPEG + video + encode, stdin=last.stdout, check=True)
            last.stdout.close()
            for proc in ([last, source] if projection else [source]):
                if proc.wait():
                    raise sp.CalledProcessError(proc.returncode, proc.args)

    def still(self, frames, width, samples):
        if any(frame < 0 or frame >= self.info['frames'] for frame in frames):
            raise ValueError(f"帧号范围为 0–{self.info['frames']-1}")
        frames = list(dict.fromkeys(frames))
        size = dimensions(self.info, width)
        requested = [arg for frame in frames for arg in ('--frame', str(frame))]
        with TemporaryDirectory(dir=self.output) as directory:
            folder = Path(directory)
            self.pipe(size, samples, requested, ['-pix_fmt', 'rgb24', folder / '%06d.png'])
            for index, frame in enumerate(frames, 1):
                target = self.output / f'{frame}.png'
                (folder / f'{index:06d}.png').replace(target)
                print(target)


def verify(film, preview):
    script = film.source / 'verify.py'
    if film.info['check']:
        result = sp.check_output([film.binary, '--check'], cwd=ROOT)
        json.loads(result)
        (film.output / 'contacts.json').write_bytes(result)
    if script.is_file():
        # The film checks use assertions, even if the parent has PYTHONOPTIMIZE set.
        cmd = [sys.executable, '-E', '-X', 'utf8', script]
        sp.run(cmd + (['--preview'] if preview else []), check=True, cwd=ROOT,
               env=dict(os.environ, WINDFILM_MIX=str(film.mix)))
        print(film.output / ('preview.json' if preview else 'checks.json'))
    else:
        title = film.info['title']
        paths = ['preview.mp4'] if preview else [title + '-4K.mp4', title + '.mp4']
        for path in paths:
            encode.check_frames(film.output / path, film.info['frames'])
            print(film.output / path)


def options(argv):
    parser = argparse.ArgumentParser(description='WindFilm 离屏渲染')
    commands = parser.add_subparsers(dest='action', required=True)
    names = films()
    commands.add_parser('list', help='列出影片')
    resources = commands.add_parser('assets', help='缓存混音、离线演示或地理资源')
    target = resources.add_mutually_exclusive_group(required=True)
    target.add_argument('name', nargs='?', choices=names, help='仅获取指定影片的原始混音')
    target.add_argument('--all', action='store_true', help='获取所有示例资源')
    target.add_argument('--demos', action='store_true', help='仅获取网页与混剪')
    target.add_argument('--chaochi', action='store_true', help='单独下载并校验《潮尺》地理资源')
    target.add_argument('--list', action='store_true', help='列出缓存大小与校验状态')
    target.add_argument('--clean', action='store_true', help='清理本版校验通过的资源缓存')
    web = commands.add_parser('web', help='导出独立 WebGPU 交互网页')
    web.add_argument('name', nargs='?', choices=names, help='省略时导出全部影片和场景切换入口')
    web.add_argument('--width', type=int, help='固定网页渲染宽度，省略时提供 2560 像素宽和原片画幅两档（原片更宽时）')
    twin = commands.add_parser('twin', help='单独构建可离线使用的三维数字孪生')
    twin.add_argument('name', choices=['chaochi'], help='chaochi 为香港七站潮位作品《潮尺》')
    twin.add_argument('--exchange', action='store_true', help='同时导出 GLB、观测表和 Blender 导入脚本')
    twin.add_argument('--offline', action='store_true', help='禁止下载地理资源或启动联网服务')
    twin.add_argument('--geo', type=Path, metavar='FILE', help='从本地 XZ 文件校验并缓存地理资源')
    twin.add_argument('--unity', type=Path, metavar='EDITOR', help='使用指定 Unity 编辑器从本次 GLB 生成并复验工程')
    twin.add_argument('--unity-out', type=Path, metavar='DIR', help='新工程路径，默认 out/Chaochi-Unity')
    twin.add_argument('--serve', action='store_true', help='构建后在本机启动天文台只读观测服务')
    twin.add_argument('--port', type=int, help='本机端口，默认 8765，传入 0 自动分配')
    twin.add_argument('--no-open', action='store_true', help='启动服务后不自动打开浏览器')
    build_cmd = commands.add_parser('build', help='构建指定影片，省略片名则构建全部')
    build_cmd.add_argument('name', nargs='?', choices=names)
    still = commands.add_parser('still', help='渲染一张或多张 PNG')
    still.add_argument('name', choices=names)
    still.add_argument('frames', nargs='+', type=int, help='帧号从 0 开始')
    still.add_argument('--width', type=int, default=1024)
    still.add_argument('--samples', type=int, default=2)
    sphere = commands.add_parser('panorama', help='导出单目 360° 全景 MP4 或单帧 PNG')
    sphere.add_argument('name', choices=names)
    sphere.add_argument('--width', type=int, default=4096, help='等距柱状投影宽度，默认 4096，高度为一半')
    sphere.add_argument('--samples', type=int, default=1)
    sphere.add_argument('--quality', choices=('standard', 'high'), default='standard',
                        help='high 使用带重叠边缘的六面、16 位拼接和超采样缩放')
    sphere.add_argument('--resume', action='store_true', help='按影片定义的切点缓存并复用已验证的全景视频片段')
    mode = sphere.add_mutually_exclusive_group()
    mode.add_argument('--viewer', action='store_true', help='同时生成可离线拖动环视的 HTML 预览')
    mode.add_argument('--frame', type=int, help='只渲染这一帧的全景 PNG')
    movie = commands.add_parser('movie', help='编码预览或正式成片')
    movie.add_argument('name', choices=names)
    movie.add_argument('--web', action='store_true', help='同时导出独立 WebGPU 网页')
    mode = movie.add_mutually_exclusive_group()
    mode.add_argument('--preview', action='store_true', help='生成低分辨率 H.264 预览')
    mode.add_argument('--resume', action='store_true', help='复用参数和源码都吻合的已完成片段')
    mode.add_argument('--compat', action='store_true', help='从已有 4K 版重建 1080p 兼容版')
    movie.add_argument('--samples', type=int, help='为所有镜头指定固定采样数')
    movie.add_argument('--width', type=int, help='预览宽度，默认 896')
    movie.add_argument('--encoder', choices=encode.ENCODERS, default='auto',
                       help='自动试用本机硬件，无法满足画幅和位深时使用 libx265')
    check = commands.add_parser('verify', help='解码并检查影片和音轨')
    check.add_argument('name', choices=names)
    checks = check.add_mutually_exclusive_group()
    checks.add_argument('--panorama', action='store_true', help='验证 360° 全景视频')
    checks.add_argument('--preview', action='store_true', help='只检查预览')
    args = parser.parse_args(argv)
    if args.action == 'twin':
        if args.offline and args.serve:
            parser.error('--offline 与 --serve 不能同时使用')
        if args.unity_out and not args.unity:
            parser.error('--unity-out 需要 --unity')
        if not args.serve and (args.no_open or args.port is not None):
            parser.error('--no-open 和 --port 需要 --serve')
        if args.port is not None and not 0 <= args.port <= 65535:
            parser.error('端口范围为 0 至 65535')
    if args.action == 'panorama' and (not 1024 <= args.width <= 8192 or args.width % 8):
        parser.error('全景宽度须为 1024 至 8192 之间的 8 的倍数')
    if args.action == 'panorama' and args.frame is not None and args.resume:
        parser.error('--resume 仅适用于全景视频，不能与 --frame 同用')
    if args.action == 'movie':
        if args.web and args.compat:
            parser.error('--compat 只转换已有视频，不能同时导出网页')
        if args.width is not None and not args.preview:
            parser.error('--width 只适用于预览')
        if args.samples is not None and args.compat:
            parser.error('--compat 使用现有的 4K 视频，无需设置采样数')
        if args.encoder != 'auto' and (args.preview or args.compat):
            parser.error('--encoder 只适用于 4K 版')
    if getattr(args, 'samples', None) is not None and not 1 <= args.samples <= 128:
        parser.error('采样数须在 1 到 128 之间')
    return args


def export_web(name, width=None):
    from web.export import collection, export
    if name:
        print(export(FILMS / name, OUT / name / 'web', width, dimensions))
    else:
        print(collection([FILMS / item for item in films()], OUT / 'web', width, dimensions))


def main(argv=None):
    args = options(argv)
    if args.action == 'list':
        print(*films(), sep='\n')
        return
    if args.action == 'assets':
        from renderer import assets
        if args.chaochi:
            from twins.chaochi.geo.resource import NAME
            print(assets.fetch(NAME))
            return
        assets.manage(args)
        return
    if args.action == 'build':
        build(args.name)
        return
    if args.action == 'web':
        export_web(args.name, args.width)
        return
    if args.action == 'twin':
        from twins.chaochi.bundle import build as build_twin
        if args.unity:
            from twins.chaochi import unity
            destination = args.unity_out or OUT / 'Chaochi-Unity'
            unity.preflight(args.unity, destination)
        page = build_twin(args.exchange or bool(args.unity), geo=args.geo, offline=args.offline)
        if args.unity:
            print(unity.build(args.unity, destination, page.parent / 'exchange'))
        if args.serve:
            from twins.chaochi.server import PORT, serve
            serve(page, PORT if args.port is None else args.port, not args.no_open)
        return
    require('ffmpeg')
    if args.action != 'still':
        require('ffprobe')
    build(args.name)
    film = Film(args.name)
    if (args.action in ('movie', 'verify')
            or (args.action == 'panorama' and args.frame is None)):
        from renderer import assets
        film.mix = assets.mix(film.source)
    if args.action == 'still':
        film.still(args.frames, args.width, args.samples)
    elif args.action == 'panorama':
        from renderer import panorama
        if args.quality == 'high':
            build('windfilm-stitch')
        panorama.export(film, args.width, args.samples, args.frame, args.viewer,
                        quality=args.quality, resume=args.resume)
    elif args.action == 'verify':
        if args.panorama:
            from renderer import panorama
            panorama.verify(film)
        else:
            verify(film, args.preview)
    elif args.preview:
        width = args.width if args.width is not None else 896
        encode.preview(film, dimensions(film.info, width), args.samples or 2)
    else:
        encode.movie(film, args)
    if args.action == 'movie' and args.web:
        export_web(args.name)


if __name__ == '__main__':
    try:
        main()
    except (OSError, ValueError, RuntimeError, sp.CalledProcessError) as error:
        sys.exit(f'渲染失败，{error}')
