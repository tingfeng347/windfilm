#!/bin/bash
# Batch renderer. Intermediate files are not exposed as final cuts.
set -eo pipefail
cd "$(dirname "$0")"
make -s
mkdir -p out build
title="最后一次跃迁"
streams=(-map 0:v:0 -map 1:a:0 -map 2:s:0)
sound=(-c:a aac -b:a 320k -ar 48000 -c:s mov_text -disposition:s:0 0
  -metadata:s:a:0 language=zho -metadata:s:s:0 language=zho
  -metadata:s:s:0 handler_name="简体中文" -metadata title="$title" -movflags +faststart)
bt=(-color_primaries bt709 -color_trc bt709 -colorspace bt709 -color_range tv)
if [ "${1:-}" != "small" ]; then
  build/film 4096 2160 "${SAMPLES:-8}" 0 720 |
    ffmpeg -v error -y -f rawvideo -framerate 24 -pixel_format bgra -video_size 4096x2160 -i - \
    -i audio/mix.wav -i zh.srt "${streams[@]}" \
    -vf 'scale=out_color_matrix=bt709:out_range=tv,format=yuv420p' "${bt[@]}" \
    -c:v hevc_videotoolbox -tag:v hvc1 -b:v 82M -g 48 -maxrate 120M "${sound[@]}" "build/master.mp4"
  test "$(ffprobe -v error -select_streams v:0 -show_entries stream=nb_frames -of csv=p=0 build/master.mp4)" = "720"
  python3 -B subtitles.py build/master.mp4
  mv build/master.mp4 "out/$title-4K.mp4"
fi
ffmpeg -v error -y -i "out/$title-4K.mp4" -i audio/mix.wav -i zh.srt "${streams[@]}" \
  -vf 'scale=2048:1080:flags=lanczos,format=yuv420p' "${bt[@]}" -c:v libx264 -crf 14 -preset fast -g 48 \
  "${sound[@]}" "build/small.mp4"
test "$(ffprobe -v error -select_streams v:0 -show_entries stream=nb_frames -of csv=p=0 build/small.mp4)" = "720"
python3 -B subtitles.py build/small.mp4
mv build/small.mp4 "out/$title.mp4"
