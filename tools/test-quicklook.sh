#!/bin/sh
# tools/test-quicklook.sh : checks shell/scripts/yukishell-quicklook.sh (a big photo gets a small cached preview, a small one is shown as is)
s=$(cd "$(dirname "$0")/.." && pwd)/shell/scripts/yukishell-quicklook.sh
command -v magick >/dev/null || { echo "quicklook skipped (no magick)"; exit 0; }
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
export XDG_RUNTIME_DIR="$t/run"; mkdir -p "$XDG_RUNTIME_DIR" "$t/Dir"
magick -size 1800x1400 xc: +noise Random -quality 100 "$t/big photo.jpg"
magick -size 40x30 xc:pink "$t/small.png"
printf 'hello\n' > "$t/a.txt"
f() { sh "$s" "$1" | head -n 1 | cut -f "$2"; }
big=$(f "$t/big photo.jpg" 5)
case "$big" in "$XDG_RUNTIME_DIR"/yukishell-ql/*.png) ;; *) echo "Error: big photo preview is '$big'"; exit 1 ;; esac
[ "$(magick identify -format '%w' "$big")" -le 480 ] || { echo "Error: big photo preview is not small"; exit 1; }
[ "$(f "$t/big photo.jpg" 5)" = "$big" ] || { echo "Error: the preview was not reused"; exit 1; }
[ "$(f "$t/small.png" 5)" = "$t/small.png" ] || { echo "Error: a small picture got a preview"; exit 1; }
[ "$(f "$t/a.txt" 1)" = text ] && [ -z "$(f "$t/a.txt" 5)" ] || { echo "Error: text file"; exit 1; }
[ "$(f "$t/Dir" 1)" = folder ] || { echo "Error: folder"; exit 1; }
[ -z "$(find "$XDG_RUNTIME_DIR" -name '*.*.png')" ] || { echo "Error: a half-written preview was left behind"; exit 1; }
echo "quicklook ok"
