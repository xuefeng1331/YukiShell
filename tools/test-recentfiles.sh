#!/bin/sh
# tools/test-recentfiles.sh : checks shell/scripts/yukishell-recentfiles.sh (newest first, %-decoding, XML entities, gone files dropped, folders)
s=$(cd "$(dirname "$0")/.." && pwd)/shell/scripts/yukishell-recentfiles.sh
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
mkdir -p "$t/Dir A"
touch "$t/old.txt" "$t/日本 & co.pdf" "$t/it's.txt" "$t/&apos;.txt"
cat > "$t/r.xbel" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<xbel version="1.0">
  <bookmark href="file://$t/old.txt" added="2026-01-01T00:00:00Z" modified="2026-01-01T00:00:00Z" visited="2026-01-01T00:00:00Z">
  </bookmark>
  <bookmark href="file://$t/%E6%97%A5%E6%9C%AC%20&amp;%20co.pdf" added="2026-03-01T00:00:00Z" modified="2026-03-01T00:00:00Z" visited="2026-03-01T00:00:00Z">
  </bookmark>
  <bookmark href="file://$t/gone.txt" added="2026-04-01T00:00:00Z" modified="2026-04-01T00:00:00Z" visited="2026-04-01T00:00:00Z">
  </bookmark>
  <bookmark href="file://$t/Dir%20A" added="2026-02-01T00:00:00Z" modified="2026-02-01T00:00:00Z" visited="2026-02-01T00:00:00Z">
  </bookmark>
  <bookmark href="file://$t/it&apos;s.txt" added="2026-03-02T00:00:00Z" modified="2026-03-02T00:00:00Z" visited="2026-03-02T00:00:00Z">
  </bookmark>
  <bookmark href="file://$t/&amp;apos;.txt" added="2026-03-03T00:00:00Z" modified="2026-03-03T00:00:00Z" visited="2026-03-03T00:00:00Z">
  </bookmark>
  <bookmark href="https://example.com/" added="2026-05-01T00:00:00Z" modified="2026-05-01T00:00:00Z" visited="2026-05-01T00:00:00Z">
  </bookmark>
</xbel>
EOF
exp="$t/&apos;.txt
$t/it's.txt
$t/日本 & co.pdf
$t/Dir A/
$t/old.txt"
out=$(sh "$s" "$t/r.xbel")
[ "$out" = "$exp" ] || { printf 'Error: got\n%s\nwant\n%s\n' "$out" "$exp"; exit 1; }
[ -z "$(sh "$s" "$t/none.xbel")" ] || { echo "Error: a missing list printed files"; exit 1; }
echo "recentfiles ok"
