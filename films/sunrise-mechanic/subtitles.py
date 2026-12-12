"""Keep the Mandarin caption selectable, with the MP4 track initially disabled."""
import mmap
import struct
import sys


def children(mp4, start, end, target):
    while start+8 <= end:
        size, kind = struct.unpack_from('>I4s',mp4,start)
        head=8
        if size == 0:
            size=end-start
        if size == 1:
            size=struct.unpack_from('>Q',mp4,start+8)[0]
            head=16
        if size<head or start+size>end:
            raise ValueError('malformed MP4 box')
        if kind==target:
            yield (start+head, start+size)
        start+=size


def subtitle_header(mp4):
    moov, = children(mp4,0,len(mp4),b'moov')
    found=[]
    for track in children(mp4,*moov,b'trak'):
        media, = children(mp4,*track,b'mdia')
        handler, = children(mp4,*media,b'hdlr')
        if mp4[handler[0]+8:handler[0]+12] == b'sbtl':
            header, = children(mp4,*track,b'tkhd')
            found.append(header[0])
    sole_header, = found
    return sole_header


if __name__=='__main__':
    for path in sys.argv[1:]:
        with open(path,'r+b') as f, mmap.mmap(f.fileno(),0) as m:
            flag=subtitle_header(m)+3
            if m[flag] not in (2,3):
                raise ValueError('unexpected track flags')
            m[flag] &= 0xFE
