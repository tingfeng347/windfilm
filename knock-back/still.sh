#!/bin/bash
set -eo pipefail
cd "$(dirname "$0")"
make -s build/film
w=${W:-1120}
h=$((w*3/7))
test "$((w%7))" -eq 0
a=$(mktemp -d build/frames.XXXXXX)
build/film "$w" "$h" "${SAMPLES:-2}" "$1" "$#" list "$@" |
    ffmpeg -v error -y -f rawvideo -pixel_format bgra -video_size "${w}x${h}" -i - -start_number 1 "$a/%d.png"
n=0
for frame in "$@"; do
    n=$((n+1))
    mv "$a/$n.png" "build/$frame.png"
done
rmdir "$a"
