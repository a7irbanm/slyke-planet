#!/bin/bash
set -euo pipefail

if (( $# > 1 )); then
  echo 'Usage: ./render.sh [Dripleen|Day|Day2]' >&2
  exit 2
fi

film=${1:-Dripleen}
title='A Day on the Slyke Planet'
case "$film" in
  Dripleen)
    frames=daylong.mm
    score=twenty.cpp
    title+=' — A Dripleen Takes Flight'
    ;;
  Day)
    frames=frames.mm
    score=score.cpp
    ;;
  Day2)
    frames=new.mm
    score=score.cpp
    title+=' — The Dripleens'
    ;;
  *)
    echo 'Usage: ./render.sh [Dripleen|Day|Day2]' >&2
    exit 2
    ;;
esac

ffmpeg=${FFMPEG:-ffmpeg}
for tool in clang++ "$ffmpeg"; do
  if ! command -v "$tool" >/dev/null; then
    echo "Missing executable: $tool. See README.md for prerequisites." >&2
    exit 1
  fi
done

cd "$(dirname "$0")"
mkdir -p build
work=$(mktemp -d "build/$film.XXXXXX")
cleanup() {
  rm -f "$work"/{frames,score,music.raw,film.mp4}
  rmdir "$work"
}
trap cleanup EXIT

echo "Building ${film}..."
clang++ -std=c++17 -O2 -fobjc-arc "src/$frames" -o "$work/frames" \
  -framework Foundation -framework CoreGraphics -framework ImageIO
clang++ -std=c++17 -O3 "src/$score" -o "$work/score"
"$work/score" > "$work/music.raw"

# Stream BGRA frames directly to the encoder. Only the stereo score needs a raw file.
"$work/frames" | "$ffmpeg" -hide_banner -loglevel error -stats \
  -f rawvideo -pixel_format bgra -video_size 1280x720 -framerate 30 -i pipe:0 \
  -f s16le -ar 48000 -ac 2 -i "$work/music.raw" \
  -c:v libx264 -pix_fmt yuv420p -preset fast -crf 16 \
  -c:a aac -b:a 192k -movflags +faststart -metadata title="$title" "$work/film.mp4"

mv "$work/film.mp4" "build/$film.mp4"
echo "Wrote build/$film.mp4"
