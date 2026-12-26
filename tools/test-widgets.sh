#!/bin/sh
# every widget the gallery offers must have something that draws it, or it shows up as a second Weather
cd "$(dirname "$0")/../shell/YukiShell" || exit 1
fail=0
types=$(sed -n '/readonly property var catalog:/,/^    \]/p' YukiWidgets.qml | grep -o 'type: "[a-z]*"' | cut -d'"' -f2)
[ "$(echo "$types" | wc -l)" -ge 11 ] || { echo "widget catalog not found or too short"; fail=1; }
for t in $types; do
    grep -q "wtype === \"$t\"" WidgetVisual.qml || grep -q "[{ ]$t: c[A-Z]" ExtraWidgets.qml || [ "$t" = weather ] || { echo "nothing draws the widget \"$t\""; fail=1; }
done
# a note or reminder file that is missing for a moment (an editor replacing it) must never be filled with sample text
grep -q 'onLoadFailed: setText' ExtraWidgets.qml && { echo "ExtraWidgets writes a file when loading it fails"; fail=1; }
exit $fail
