import QtQuick
import Quickshell.Wayland

// A ScreencopyView that recovers: a failed capture (the window resized or went full screen) ends recording for good otherwise
ScreencopyView {
    id: v
    property var source: null
    property bool kicked: false
    property int tries: 0
    captureSource: kicked ? null : source
    onSourceChanged: tries = 0
    onHasContentChanged: {
        if (hasContent) tries = 0;
        else if (source !== null && !kicked) kick();
    }
    function kick() { kicked = true; rearm.restart(); }
    Timer { id: rearm; interval: 250; onTriggered: v.kicked = false }
    // a capture that fails before its first frame is dropped without hasContent changing, and stayed dead: the glass then
    // showed the desktop where that window was. Try again, less often each time (1, 2, 4, then every 8 s)
    Timer {
        interval: 1000 * Math.pow(2, Math.min(v.tries, 3))
        running: v.source !== null && !v.kicked && !v.hasContent
        onTriggered: { v.tries++; v.kick(); }
    }
}
