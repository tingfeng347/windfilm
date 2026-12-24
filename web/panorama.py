"""Package a panoramic movie as a self-contained WebGL 2 preview."""
import base64
import html
from pathlib import Path
import subprocess as sp

from renderer import encode


def viewer(film, movie, folder):
    """Downscale the preview without changing the spherical master."""
    template = Path(__file__).with_name('panorama.html')
    prefix, suffix = template.read_bytes().split(b'/*MP4*/')
    suffix = suffix.replace(b'/*FULLSCREEN*/', template.with_name('fullscreen.js').read_bytes())
    title = html.escape(film.info['title']).encode('utf8')
    preview = folder / 'viewer.mp4'
    sp.run(encode.FFMPEG + ['-i', movie, '-map', '0:v:0', '-map', '0:a?',
                           '-vf', 'scale=min(2048\\,iw):-2', '-c:v', 'libx264', '-crf', '18',
                           '-preset', 'fast', '-c:a', 'copy', '-movflags', '+faststart', preview],
           check=True)
    dest = folder / '360-preview.html'
    with dest.open('wb') as page, preview.open('rb') as video:
        page.write(prefix.replace(b'/*TITLE*/', title))
        # Whole triples keep base64 padding at the end of the data URL.
        while chunk := video.read(3 * 1024 * 1024):
            page.write(base64.b64encode(chunk))
        page.write(suffix.replace(b'/*TITLE*/', title))
    target = film.output / dest.name
    dest.replace(target)
    print(target)
