import QtQuick
import Quickshell.Wayland
import "OwnWindows.js" as OwnWindows

// A ScreencopyView that recovers: a failed capture (the window resized or went full screen) ends recording for good otherwise
ScreencopyView {
    id: v
    property var source: null
    property bool kicked: false
    property int tries: 0
    // Never let go of a capture while a frame may be on its way: Hyprland's answer then reaches an object that is gone and it ends
    // the whole Wayland connection ("invalid object", the shell crashed; MacShell #41). So a source that goes away, a switch to
    // another one, or a kick first stops asking for frames and lets go a moment later.
    property var held: null
    readonly property var target: kicked ? null : source
    readonly property bool letting: held !== target
    captureSource: held
    onTargetChanged: if (held === null && !mustWait()) held = target; else letGo.restart();
    Component.onCompleted: if (mustWait()) letGo.restart(); else held = target;
    Timer { id: letGo; interval: 250; onTriggered: { if (v.mustWait()) { restart(); return; } v.held = v.target; if (v.kicked && v.held === null) rearm.restart(); } }
    // taking on a source asks for its first frame at once (a screen has no appId, and can't be gone like a window)
    function mustWait() { return !!target && target.appId !== undefined && Date.now() < OwnWindows.quietUntil; }
    onSourceChanged: tries = 0
    onHasContentChanged: {
        if (hasContent) tries = 0;
        else if (source !== null && !kicked) kick();
    }
    function shoot() { if (captureSource !== null && !letting && Date.now() >= OwnWindows.quietUntil) captureFrame(); }
    function kick() { kicked = true; }   // detached once the grace is over, attached again 250 ms after that

    // paced frames for the glass (see swapAt in shell.qml): with pace set to the hub, a Capture that is wanted asks for a frame when
    // our last frame is on screen, and no more often than minGap ms
    property var pace: null
    property bool wanted: false
    property int minGap: 0
    property real askedAt: 0
    onWantedChanged: if (wanted) ask()
    Connections { target: v.wanted ? v.pace : null; function onCopyNow() { v.ask(); } }
    Timer { id: gapT; onTriggered: v.ask() }
    function ask() {
        if (!wanted || captureSource === null || letting) return;
        var n = Date.now(), left = Math.max(askedAt + minGap, OwnWindows.quietUntil) - n;
        if (left > 0) { gapT.interval = left; gapT.restart(); return; }
        if (pace && !pace.copyOk()) return;   // the copyNow after our frames settle asks again
        askedAt = n;
        captureFrame();
    }
    Timer { id: rearm; interval: 250; onTriggered: v.kicked = false }
    // a capture that fails before its first frame is dropped without hasContent changing, and stayed dead: the glass then
    // showed the desktop where that window was. It fails most while a window animates open or resizes, so the first retry is
    // soon; then less often each time (0.3, 0.6, 1.2 … up to every 9.6 s for one that can't be captured)
    Timer {
        interval: 300 * Math.pow(2, Math.min(v.tries, 5))
        running: v.source !== null && !v.kicked && !v.hasContent
        onTriggered: { v.tries++; v.kick(); }
    }
}
