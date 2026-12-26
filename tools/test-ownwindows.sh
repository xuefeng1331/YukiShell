#!/bin/sh
# OwnWindows.js: each real window of ours says when it closes, and frames are only asked for through Capture.qml, which waits for that
cd "$(dirname "$0")/../shell/YukiShell" || exit 1
for f in $(grep -lE '^ *Window \{' *.qml); do grep -q 'OwnWindows.closed()' "$f" || { echo "$f: a Window without OwnWindows.closed()"; exit 1; }; done
bad=$(grep -nE '\.captureFrame\(\)' *.qml | grep -v 'screenSnap'); [ -z "$bad" ] || { echo "use shoot() instead: $bad"; exit 1; }
