#!/bin/sh
# Created on Tue Dec  8 09:10:00 2026
#
# @author: macbuildssys

# Usage: record.sh [wallpaper.png or .jpg, as a full path]
# Makes perch-demo.mp4 and perch-demo.gif next to this script. Needs ffmpeg and
# the qml tool. The Qt tools run with QSG_FIXED_ANIMATION_STEP so every frame
# moves on by the same amount
set -e
here=$(cd "$(dirname "$0")" && pwd)
frames=$(mktemp -d)
trap 'rm -rf "$frames"' EXIT
QSG_FIXED_ANIMATION_STEP=1 /usr/lib/qt6/bin/qml "$here/Record.qml" -- ${1:+"$1"} "$frames"
ffmpeg -y -loglevel error -framerate 30 -i "$frames/%05d.png" -c:v libx264 -crf 20 -pix_fmt yuv420p -movflags +faststart "$here/perch-demo.mp4"
ffmpeg -y -loglevel error -i "$here/perch-demo.mp4" -vf "fps=12,scale=800:-1:flags=lanczos,split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle" "$here/perch-demo.gif"
