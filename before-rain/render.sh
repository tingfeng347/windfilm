#!/bin/bash
# Render a 3840 x 2160 master, then derive the 1080p SDR screening copy.
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p out build
title="雨停之前"
make -s build/film
test -f audio/mix.wav || (cd audio && uv run --no-project sound.py)
mix=(-map 0:v:0 -map 1:a:0 -c:a aac -ar 48000 -b:a 320k -ac 2 -movflags +faststart
  -metadata title="$title" -color_primaries bt709 -color_trc bt709 -colorspace bt709 -color_range tv -g 48)
checkframes () {
  test "$(ffprobe -v error -select_streams v:0 -show_entries stream=nb_frames -of csv=p=0 "$1")" = "720"
}
if [ "${1:-}" != "small" ]; then
  RING_SAMPLES="${RING_SAMPLES:-10}" build/film 3840 2160 "${SAMPLES:-8}" 0 720 |
    ffmpeg -nostdin -v error -y -f rawvideo -framerate 24 -pixel_format bgra -video_size 3840x2160 -i - \
      -i audio/mix.wav -vf 'scale=out_color_matrix=bt709:out_range=tv,format=yuv420p' \
      -c:v hevc_videotoolbox -tag:v hvc1 -b:v 112M -maxrate 150M "${mix[@]}" build/uhd.mp4
  checkframes build/uhd.mp4
  mv build/uhd.mp4 "out/$title-4K.mp4"
fi
ffmpeg -nostdin -y -v error -i "out/$title-4K.mp4" -i audio/mix.wav -vf 'scale=1920:1080:flags=lanczos,format=yuv420p' \
    -c:v libx264 -preset fast -crf 14 "${mix[@]}" build/fhd.mp4
checkframes build/fhd.mp4
mv build/fhd.mp4 "out/$title.mp4"
ffmpeg -nostdin -v error -y -ss 29.17 -i "out/$title-4K.mp4" -frames:v 1 -vf 'scale=1920:1080:flags=lanczos' -q:v 2 out/cover.jpg
ffmpeg -nostdin -v error -y -i "out/$title.mp4" \
    -vf "select='eq(n,50)+eq(n,237)+eq(n,378)+eq(n,465)+eq(n,552)+eq(n,700)',scale=800:450:flags=lanczos,tile=2x3:padding=4:color=black" \
    -frames:v 1 -q:v 2 out/frames.jpg
