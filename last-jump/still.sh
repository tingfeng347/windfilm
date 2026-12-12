#!/bin/bash
set -eo pipefail
cd "$(dirname "$0")"
make -s
W=${W:-1024}
H=$(( W * 135 / 256 ))
for frame in "$@"; do
    build/film "$W" "$H" "${SAMPLES:-1}" "$frame" 1 | ffmpeg -y -v error -f rawvideo -pixel_format bgra -video_size "${W}x${H}" -i - -frames:v 1 "build/${frame}.png"
done
