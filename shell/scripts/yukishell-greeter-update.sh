#!/bin/sh
# yukishell-greeter-update.sh                  copy this version of the login screen (shell/YukiLock) over the copy greetd runs,
#                                              which only root can change (pkexec asks for your password)
#   --ask <title> <message>                    YukiShell's check after login: does nothing when the login screen isn't in use or
#                                              is already this version; otherwise says why (a notification) and asks, once per version
src=$(cd "$(dirname "$(readlink -f "$0")")/../YukiLock" && pwd) || exit 1
g=/usr/local/share/yukishell
install='set -e; g=/usr/local/share/yukishell; rm -rf "$g/YukiLock.new"; cp -r "$1/." "$g/YukiLock.new"
rm -rf "$g/YukiLock.new/__pycache__"; chmod -R a+rX "$g/YukiLock.new"; rm -rf "$g/YukiLock"; mv "$g/YukiLock.new" "$g/YukiLock"
install -d -m 1777 /var/lib/yukigreet/users
install -Dm644 "$g/YukiLock/greeter-audio.conf" /etc/systemd/user/wireplumber.service.d/yukishell-greeter.conf'
[ "$1" = --ask ] || exec pkexec sh -c "$install" sh "$src"

grep -qs yukishell /etc/greetd/config.toml || exit 0
diff -rq -x __pycache__ "$src/" "$g/YukiLock/" >/dev/null 2>&1 && exit 0
v=$(cd "$src" && find . -name __pycache__ -prune -o -type f -print | LC_ALL=C sort | xargs -d '\n' sha256sum | sha256sum | cut -c1-16)
st="${XDG_STATE_HOME:-$HOME/.local/state}/hypr-yukishell/greeter-asked"
[ "$(cat "$st" 2>/dev/null)" = "$v" ] && exit 0
notify-send -a YukiShell "$2" "$3"
pkexec sh -c "$install" sh "$src"; c=$?
# asked once: installed, or the prompt was dismissed (126). 127 is no password agent yet (or not allowed): ask again next time
if [ "$c" -eq 0 ] || [ "$c" -eq 126 ]; then mkdir -p "${st%/*}" && printf '%s\n' "$v" > "$st"; fi
exit "$c"
