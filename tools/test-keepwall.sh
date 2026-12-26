#!/bin/sh
# A wallpaper that was moved or deleted lives on as YukiShell's own copy (shell/scripts/yukishell-setwall.sh --keep)
set -eu
here=$(cd "$(dirname "$0")/.." && pwd); t=$(mktemp -d); trap 'rm -rf -- "${t:?}"' EXIT
fail() { echo "keepwall: $1" >&2; exit 1; }
command -v jq >/dev/null || { echo "keepwall: skipped (no jq)"; exit 0; }
export HOME="$t/home" XDG_STATE_HOME="$t/state" XDG_RUNTIME_DIR="$t/run" PATH="$t/bin:$PATH"
s="$here/shell/scripts/yukishell-setwall.sh"; w="$HOME/my pics"; k="$t/state/hypr-yukishell/wallpaper"
mkdir -p "$w" "$t/bin" "$t/run"; printf '#!/bin/sh\necho "[{\\"name\\":\\"DP-1\\"}]"\n' > "$t/bin/hyprctl"
for n in awww awww-daemon swww pgrep mpvpaper; do printf '#!/bin/sh\nexit 1\n' > "$t/bin/$n"; done; chmod +x "$t"/bin/*
a="$w/Hi (yuki) \$x '1.jpg"; echo one > "$a"

[ -z "$(sh "$s" --keep "$a")" ] || fail "a picture that is there was replaced"
cmp -s "$a" "$k/all/${a##*/}" || fail "no copy was made"
echo two > "$a"; sh "$s" --keep "$a"; [ "$(cat "$k/all/${a##*/}")" = two ] || fail "an edited picture kept its old copy"
rm -- "$a"; c=$(sh "$s" --keep "$a"); [ "$c" = "$k/all/${a##*/}" ] || fail "gone, but the copy wasn't offered: '$c'"
[ -z "$(sh "$s" --keep "$c")" ] && [ "$(cat "$c")" = two ] || fail "the copy itself was touched"
[ -z "$(sh "$s" --keep "$w/never.jpg")" ] || fail "offered a copy that doesn't exist"
echo v > "$w/v.mp4"; sh "$s" --keep "$w/v.mp4"; [ ! -e "$k/all/v.mp4" ] || fail "copied a video"
for i in 1 2 3; do echo $i > "$w/n$i.png"; sh "$s" --keep "$w/n$i.png"; sleep 0.02; done   # a light and dark pair needs two
[ "$(ls -A "$k/all" | tr '\n' ' ')" = "n2.png n3.png " ] || fail "kept: $(ls -A "$k/all" | tr '\n' ' ')"

# one monitor's own wallpaper
echo m > "$w/mon.png"; sh "$s" --output DP-1 "$w/mon.png" >/dev/null; rm -- "$w/mon.png"; sh "$s" --outputs-restore
[ "$(sh "$s" --outputs-list)" = "$(printf 'DP-1\t%s\t%s' "$k/DP-1/mon.png" "$k/DP-1/mon.png")" ] || fail "monitor: $(sh "$s" --outputs-list)"
sh "$s" --outputs-clear; [ ! -e "$k/DP-1" ] && [ -e "$k/all/n3.png" ] || fail "clearing the monitors' wallpapers left or took the wrong copy"
echo "keepwall: ok"
