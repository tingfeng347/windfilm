#!/bin/bash
# The picture and sound are independent. Each cut starts with a fresh HEVC keyframe.
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p out build/reels
title="日出维修员"
streams=(-map 0:v:0 -map 1:a:0 -map 2:s:0)
sound=(-c:a aac -b:a 320k -ar 48000 -c:s mov_text -disposition:s:0 0
  -metadata:s:a:0 language=zho -metadata:s:s:0 language=zho
  -metadata:s:s:0 handler_name="简体中文" -metadata title="$title" -movflags +faststart)
bt=(-color_primaries bt709 -color_trc bt709 -colorspace bt709 -color_range tv)
mode=${1:-movie}
samples=${SAMPLES:-20}
duration_ok(){
    test "$(ffprobe -v error -select_streams v:0 -show_entries stream=nb_frames -of csv=p=0 "$1")" = "$2"
}
reel(){
    local first="$1" count="$2" dest="build/reels/$1.mp4"
    if [[ "$mode" == resume && -f "$dest" && -f "$dest.key" ]] &&
        [[ "$(cat "$dest.key")" == "$scene_key" ]] && duration_ok "$dest" "$count"; then
        echo "Reusing $dest" >&2
    else
        echo "Rendering $first + $count" >&2
        MASTER=1 FILM_16BIT=1 build/film 4096 2160 "$samples" "$first" "$count" |
          ffmpeg -nostdin -v error -y -f rawvideo -framerate 24 -pixel_format rgba64le -video_size 4096x2160 -i - \
          -filter_threads 3 -vf 'scale=out_color_matrix=bt709:out_range=tv:flags=bicubic+accurate_rnd+full_chroma_int,format=p010le' "${bt[@]}" \
          -c:v hevc_videotoolbox -profile:v main10 -tag:v hvc1 -b:v 106M -g 48 -maxrate 150M \
          -video_track_timescale 24000 -an "$dest.part.mp4"
        duration_ok "$dest.part.mp4" "$count"
        mv "$dest.part.mp4" "$dest"
        printf '%s\n' "$scene_key" > "$dest.key"
    fi
    echo "file '$first.mp4'" >>build/reels/list.ffconcat
}
case "$mode" in
    movie|picture|resume)
        make -s build/film
        scene_key=$({ printf 'samples %s\n' "$samples"; shasum -a 256 main.mm shared.h *.hpp *.metal Makefile render.sh; } | shasum -a 256)
        echo 'ffconcat version 1.0' > build/reels/list.ffconcat
        cuts=(0 120 240 279 312 341 384 444 471 510 582 648 720)
        for ((i=0;i<${#cuts[@]}-1;i++)); do
            reel "${cuts[i]}" "$((cuts[i+1]-cuts[i]))"
        done
        ffmpeg -nostdin -v error -y -f concat -safe 0 -i build/reels/list.ffconcat -c copy -tag:v hvc1 \
            -video_track_timescale 24000 build/film-part.mp4
        duration_ok build/film-part.mp4 720
        mv build/film-part.mp4 build/picture.mp4
        if [[ "$mode" == picture ]]; then exit 0; fi
        ;;
    preview)
        make -s build/film
        build/film 1024 540 "${SAMPLES:-5}" 0 720 |
          ffmpeg -nostdin -v error -y -f rawvideo -framerate 24 -pixel_format bgra -video_size 1024x540 -i - \
          -i audio/mix.wav -i zh.srt "${streams[@]}" \
          -vf 'scale=out_color_matrix=bt709:out_range=tv,format=yuv420p' "${bt[@]}" \
          -c:v libx264 -crf 16 -preset veryfast -g 48 "${sound[@]}" build/preview-part.mp4
        duration_ok build/preview-part.mp4 720
        python3 -B subtitles.py build/preview-part.mp4
        mv build/preview-part.mp4 build/preview.mp4
        exit 0
        ;;
    mux|small) ;;
    *) echo "Usage: ./render.sh [movie|picture|resume|preview|mux|small]" >&2; exit 2 ;;
esac
if [[ "$mode" != small ]]; then
    film=build/picture.mp4
    if [[ "$mode" == mux && ! -f "$film" ]]; then film="out/$title-4K.mp4"; fi
    ffmpeg -nostdin -v error -y -i "$film" -i audio/mix.wav -i zh.srt "${streams[@]}" \
      -c:v copy -tag:v hvc1 -bsf:v 'hevc_metadata=colour_primaries=1:transfer_characteristics=1:matrix_coefficients=1:video_full_range_flag=0' \
      "${bt[@]}" -video_track_timescale 24000 "${sound[@]}" "build/master.mp4"
    duration_ok build/master.mp4 720
    python3 -B subtitles.py build/master.mp4
    mv build/master.mp4 "out/$title-4K.mp4"
fi
ffmpeg -nostdin -v error -y -i "out/$title-4K.mp4" -i audio/mix.wav -i zh.srt "${streams[@]}" \
  -vf 'scale=2048:1080:flags=lanczos+accurate_rnd,format=yuv420p' "${bt[@]}" -c:v libx264 -crf 14 -preset fast -g 48 \
  "${sound[@]}" "build/small.mp4"
duration_ok build/small.mp4 720
python3 -B subtitles.py build/small.mp4
mv build/small.mp4 "out/$title.mp4"
