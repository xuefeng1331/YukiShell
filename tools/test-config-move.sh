#!/bin/sh
# tools/test-config-move.sh : checks shell/bin/yuki-move-config moves the old settings folders into ~/.config/hypr-yukishell/
s=$(cd "$(dirname "$0")/.." && pwd)/shell/bin/yuki-move-config
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
c="$t/config"
fail() { echo "Error: $*"; find "$c" | sort; exit 1; }

# old folders only: moved, linked back, nothing lost
mkdir -p "$c/yukibar" "$c/yukishell/sub"
printf 'bar' > "$c/yukibar/settings.json"; printf 'k' > "$c/yukishell/sub/keybinds.tsv"; printf 'h' > "$c/yukishell/.hidden"
XDG_CONFIG_HOME="$c" sh "$s" >/dev/null
[ "$(cat "$c/hypr-yukishell/yukibar/settings.json")" = bar ] || fail "yukibar not moved"
[ "$(cat "$c/hypr-yukishell/yukishell/sub/keybinds.tsv")" = k ] && [ -f "$c/hypr-yukishell/yukishell/.hidden" ] || fail "yukishell not moved whole"
[ -L "$c/yukibar" ] && [ "$(cat "$c/yukibar/settings.json")" = bar ] || fail "no working link at the old place"
[ ! -e "$c/yukidock" ] || fail "made a folder that wasn't there"

# again: nothing changes
XDG_CONFIG_HOME="$c" sh "$s" >/dev/null
[ -L "$c/yukibar" ] && [ ! -L "$c/hypr-yukishell/yukibar" ] || fail "second run changed things"

# both exist: what the new folder lacks moves, a file both have stays as it is in each
mkdir -p "$c/yukidock" "$c/hypr-yukishell/yukidock"
printf 'old' > "$c/yukidock/pinned.json"; printf 'new' > "$c/hypr-yukishell/yukidock/settings.json"
XDG_CONFIG_HOME="$c" sh "$s" >/dev/null
[ "$(cat "$c/hypr-yukishell/yukidock/pinned.json")" = old ] && [ -L "$c/yukidock" ] || fail "merge into the new folder failed"
mkdir -p "$c/yukiwidgets" "$c/hypr-yukishell/yukiwidgets"
printf 'old' > "$c/yukiwidgets/settings.json"; printf 'new' > "$c/hypr-yukishell/yukiwidgets/settings.json"
XDG_CONFIG_HOME="$c" sh "$s" >/dev/null
[ "$(cat "$c/hypr-yukishell/yukiwidgets/settings.json")" = new ] && [ "$(cat "$c/yukiwidgets/settings.json")" = old ] \
    && [ ! -L "$c/yukiwidgets" ] || fail "a clash overwrote or removed a file"
echo "config move ok"
