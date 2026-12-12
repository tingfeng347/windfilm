#!/bin/bash
set -eo pipefail
cd "$(dirname "$0")"
make -s
W=${W:-1024}
H=$(( W * 135 / 256 ))
test "$#" -gt 0
build/film "$W" "$H" "${SAMPLES:-2}" "$1" "$#" list "$@" |
    ffmpeg -y -v error -f rawvideo -pixel_format bgra -video_size "${W}x${H}" -i - -threads 3 "build/view%d.png"
i=0
for n in "$@"; do i=$((i+1)); mv "build/view$i.png" "build/$n.png"; done
