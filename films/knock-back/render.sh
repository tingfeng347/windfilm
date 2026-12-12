#!/bin/bash
# Metal outputs full-range RGB. Convert once to limited-range BT.709.
set -euo pipefail
cd "$(dirname "$0")"
make -s build/film audio
mkdir -p build out
title=回敲
ff=(ffmpeg -hide_banner -loglevel error -nostdin -y -filter_threads 2)
select=(-map 0:v:0 -map 1:a:0 -map_metadata -1 -sn -dn -metadata "title=$title" -metadata:s:a:0 language=und -movflags +faststart+write_colr)
color=(-color_primaries bt709 -color_trc bt709 -colorspace bt709 -color_range tv)
cuts=(-g 48 -force_key_frames 'expr:eq(n,120)+eq(n,240)+eq(n,408)+eq(n,576)+eq(n,712)')
h265=(-c:v hevc_videotoolbox -profile:v main10 -tag:v hvc1 -b:v 94M -maxrate:v 141M -bsf:v hevc_metadata=colour_primaries=1:transfer_characteristics=1:matrix_coefficients=1:sample_aspect_ratio=1/1:video_full_range_flag=0)
aac=(-c:a aac -b:a 320k -ar 48000)
file_ok(){
    test "$(ffprobe -v error -select_streams v:0 -show_entries stream=nb_frames -of csv=p=0 "$1")" = "$2"
}
if [ "${1:-}" = "preview" ]; then
    w=${W:-1344}
    h=$((w*3/7))
    build/film "$w" "$h" "${SAMPLES:-4}" 0 720 |
    "${ff[@]}" -f rawvideo -framerate 24 -pixel_format bgra -video_size "${w}x${h}" -i - \
        -i audio/mix.wav "${select[@]}" -vf 'scale=in_range=full:out_color_matrix=bt709:out_range=tv,format=yuv420p,setsar=1' \
        "${color[@]}" "${cuts[@]}" -c:v h264_videotoolbox -b:v 22M "${aac[@]}" build/preview.tmp.mp4
    file_ok build/preview.tmp.mp4 720
    mv build/preview.tmp.mp4 build/preview.mp4
    exit 0
fi
if [ "${1:-}" != "small" ]; then
    frames=(0 720)
    name=master
    if [ "${1:-}" = "test" ]; then
        frames=(0 18 list 3 44 120 173 198 231 287 331 368 402 444 514 566 590 649 679 711 712)
        name=test
    fi
    FILM16=1 build/film 4032 1728 "${SAMPLES:-16}" "${frames[@]}" |
    "${ff[@]}" -f rawvideo -framerate 24 -pixel_format rgba64le -video_size 4032x1728 -i - \
        -i audio/mix.wav "${select[@]}" -vf 'scale=in_range=full:out_color_matrix=bt709:out_range=tv:flags=accurate_rnd+full_chroma_int,format=p010le,setsar=1' \
        "${color[@]}" "${cuts[@]}" "${h265[@]}" -c:a alac "build/$name.mp4"
    file_ok "build/$name.mp4" "${frames[1]}"
    if [ "$name" = test ]; then exit 0; fi
    mv build/master.mp4 "out/$title-4K.mp4"
fi
"${ff[@]}" -i "out/$title-4K.mp4" -i audio/mix.wav "${select[@]}" \
    -vf 'scale=2520:1080:flags=lanczos+accurate_rnd,format=yuv420p,setsar=1' "${color[@]}" "${cuts[@]}" \
    -c:v libx264 -preset medium -tune film -crf 14 -threads 4 "${aac[@]}" build/h264.mp4
file_ok build/h264.mp4 720
mv build/h264.mp4 "out/$title.mp4"
"${ff[@]}" -ss 7.75 -i "out/$title-4K.mp4" -frames:v 1 -an \
    -vf 'scale=2016:864:flags=lanczos:in_color_matrix=bt709:out_color_matrix=bt601' -q:v 1 -update true out/cover.jpg
