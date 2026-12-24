#!/usr/bin/bash
# Local Chromium PNGs only. The panel falls back to the original on failure.
set -eu
umask 077
src=$1
pixels=$2
[[ -f "$src" && -r "$src" && "$pixels" =~ ^[1-9][0-9]{1,2}$ ]] || exit 1
limits=(-limit thread 1 -limit time 2 -limit disk 0 -limit width 1024 -limit height 1024)
size=$(/usr/bin/magick identify "${limits[@]}" -ping -format '%w %h' 'png:-[0]' < "$src")
read -r w h <<< "$size"
(( w>0 && h>0 && w<pixels && h<pixels )) || exit 1
out=$(/usr/bin/mktemp "${XDG_RUNTIME_DIR:?}/quiet-center-XXXXXXXX.png")
trap '/usr/bin/unlink "$out"' EXIT
/usr/bin/magick "${limits[@]}" 'png:-[0]' -colorspace RGB -filter Lanczos \
    -define filter:lobes=3 -resize "${pixels}x${pixels}" -colorspace sRGB \
    -unsharp '0x0.65+0.55+0.016' -strip "png:$out" < "$src"
printf '%s\n' "$out"
/usr/bin/magick identify -ping -format '%w %h\n' "$out"
trap - EXIT
