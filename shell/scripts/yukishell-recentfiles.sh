#!/bin/sh
# yukishell-recentfiles.sh [XBEL]: the files apps opened lately (the desktop's recently-used list, default
# ~/.local/share/recently-used.xbel), newest first, only those still there, at most 40. Folders end in "/".
f=${1:-${XDG_DATA_HOME:-$HOME/.local/share}/recently-used.xbel}
[ -r "$f" ] || exit 0
# LC_ALL=C: %XX decodes to that byte, so UTF-8 names come out whole
LC_ALL=C awk '
BEGIN { for (i = 0; i < 256; i++) hex[sprintf("%02X", i)] = sprintf("%c", i) }
/<bookmark / {
    if (!match($0, /href="file:\/\/[^"]*"/)) next
    u = substr($0, RSTART + 13, RLENGTH - 14)
    m = match($0, /modified="[^"]*"/) ? substr($0, RSTART + 10, RLENGTH - 11) : ""
    gsub(/&apos;|&#39;/, "\047", u); gsub(/&quot;/, "\"", u); gsub(/&lt;/, "<", u); gsub(/&gt;/, ">", u)   # GLib writes it\047s as it&apos;s
    gsub(/&amp;/, "\\&", u)   # last: a file really named "&apos;" is written &amp;apos;
    out = ""
    while (match(u, /%[0-9A-Fa-f][0-9A-Fa-f]/)) { out = out substr(u, 1, RSTART - 1) hex[toupper(substr(u, RSTART + 1, 2))]; u = substr(u, RSTART + 3) }
    print m "\t" out u
}' "$f" | sort -r | cut -f2- | awk '!seen[$0]++' | {
    n=0
    while IFS= read -r p && [ "$n" -lt 40 ]; do
        if [ -d "$p" ]; then printf '%s/\n' "$p"; n=$((n + 1))
        elif [ -e "$p" ]; then printf '%s\n' "$p"; n=$((n + 1)); fi
    done
}
