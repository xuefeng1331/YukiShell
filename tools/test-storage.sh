#!/bin/sh
# Settings > Storage: only the listed places are cleaned, and nothing beside them (shell/scripts/yukishell-storage.py)
set -eu
here=$(cd "$(dirname "$0")/.." && pwd); t=$(mktemp -d); trap 'kill $holder 2>/dev/null || true; rm -rf -- "${t:?}"' EXIT
holder=
export HOME="$t/home" XDG_CACHE_HOME="$t/home/.cache" XDG_DATA_HOME="$t/home/.local/share" YUKI_STORAGE_ROOT="$t/root" PATH="$t/bin:$PATH"
c="$HOME/.cache"; s="$here/shell/scripts/yukishell-storage.py"
fail() { echo "storage: $1" >&2; exit 1; }
mkdir -p "$c/yay/tool/src" "$c/thumbnails/large" "$c/yukishell/anim" "$c/other" "$XDG_DATA_HOME/Trash/files" "$HOME/Documents" "$t/bin" "$t/root/usr/bin" "$t/root/var/lib/pacman"
# a clone with a PKGBUILD the user changed, build files, and links that lead out of it
git -C "$c/yay/tool" init -q; echo a > "$c/yay/tool/PKGBUILD"; git -C "$c/yay/tool" add PKGBUILD
git -C "$c/yay/tool" -c user.name=t -c user.email=t@t commit -qm x; echo mine >> "$c/yay/tool/PKGBUILD"
head -c 300000 /dev/zero > "$c/yay/tool/tool-1.pkg.tar.zst"; echo x > "$c/yay/tool/src/a b.c"; echo keep > "$c/yay/vcs.json"
echo keep > "$HOME/Documents/mine.txt"; ln -s "$HOME/Documents" "$c/yay/tool/docs"; ln -s "$HOME/Documents" "$c/thumbnails/docs"; ln -s "$HOME/Documents" "$c/yay/linked"
echo x > "$c/thumbnails/large/1.png"; echo keep > "$c/other/file"; head -c 5000 /dev/zero > "$XDG_DATA_HOME/Trash/files/old"
echo x > "$c/yukishell/anim/old.mp4"; echo x > "$c/yukishell/anim/playing.mp4"; echo x > "$c/yukishell/anim/new.mp4.part"; echo keep > "$c/yukishell/weather.json"
sleep 30 < "$c/yukishell/anim/playing.mp4" & holder=$!
printf '#!/bin/sh\necho "$*" >> "%s/calls"\necho "==> finished dry run: 3 candidates (disk space saved: 1.5 GiB)"\n' "$t" > "$t/root/usr/bin/paccache"
printf '#!/bin/sh\necho "$*" >> "%s/calls"\n' "$t" > "$t/bin/pkexec"; printf '#!/bin/sh\nexit 1\n' > "$t/bin/pgrep"; chmod +x "$t/root/usr/bin/paccache" "$t/bin/pkexec" "$t/bin/pgrep"

# a repo's own Git settings must not run a program or point the cleaning somewhere else
printf '#!/bin/sh\ntouch "%s/ran"\n' "$t" > "$t/evil"; chmod +x "$t/evil"
git -C "$c/yay/tool" config core.fsmonitor "$t/evil"; git init -q "$c/yay/moved"; echo x > "$c/yay/moved/junk"; git -C "$c/yay/moved" config core.worktree "$HOME/Documents"

out=$(python3 -I "$s" sizes); get() { printf '%s\n' "$out" | awk -F'\t' -v k="$1" '$1 == k { print $2 }'; }
[ "$(python3 -I "$s" sizes freed | grep -v '^disk')" = "$(printf '%s\n' "$out" | grep -v '^disk')" ] || fail "sizes freed says something else"
[ "$(get packages)" = 1610612736 ] || fail "packages size: $(get packages)"
[ "$(get aur)" -ge 300000 ] || fail "aur size: $(get aur)"
[ "$(get trash)" -ge 5000 ] || fail "trash size: $(get trash)"
printf '%s\n' "$out" | grep -q "^disk	[0-9]*	[0-9]*	/" || fail "no disk"

for i in aur thumbnails wallpapers; do python3 -I "$s" clean $i; done
[ "$(cat "$c/yay/tool/PKGBUILD")" = "a
mine" ] || fail "a changed PKGBUILD was lost"
for gone in yay/tool/tool-1.pkg.tar.zst yay/tool/src yay/tool/docs thumbnails/large thumbnails/docs yukishell/anim/old.mp4; do [ ! -e "$c/$gone" ] || fail "$gone is still there"; done
for kept in yay/vcs.json yay/linked other/file yukishell/weather.json yukishell/anim/playing.mp4 yukishell/anim/new.mp4.part; do [ -e "$c/$kept" ] || fail "$kept was deleted"; done
[ "$(cat "$HOME/Documents/mine.txt")" = keep ] || fail "followed a link out of the cache"
[ ! -e "$t/ran" ] || fail "a repo's own settings ran a program"
[ ! -e "$c/yay/moved/junk" ] || fail "a moved work tree was not cleaned"
[ -e "$XDG_DATA_HOME/Trash/files/old" ] || fail "the Trash isn't this script's to empty"

python3 -I "$s" clean packages; [ "$(tail -1 "$t/calls")" = "/usr/bin/paccache -rk2" ] || fail "paccache was called with $(tail -1 "$t/calls")"
: > "$t/root/var/lib/pacman/db.lck"; r=0; python3 -I "$s" clean packages || r=$?; [ $r = 3 ] || fail "cleaned during an install"
for bad in "clean trash" "clean ../x" "clean" "" "sizes x"; do ! python3 -I "$s" $bad 2>/dev/null || fail "accepted '$bad'"; done
echo "storage: ok"
