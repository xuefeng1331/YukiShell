// WheelScroll: put one inside a vertical Flickable, ListView or GridView. The wheel moves the list straight to its place instead
// of starting Flickable's glide: a click while it was still gliding only stopped the glide, so the first click after scrolling did
// nothing. At its end the turn goes on to the list around it, as Flickable does.
import QtQuick

WheelHandler {
    // declared inside a Flickable, a handler can land on its contentItem
    readonly property var flick: outer(parent, true)
    target: null
    enabled: !!flick && flick.interactive
    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    property real step: 64   // pixels per wheel notch

    function outer(it, self) {
        var p = self ? it : (it ? it.parent : null);
        while (p && p.contentY === undefined) p = p.parent;
        return p;
    }
    function scroll(f, d) {
        var top = f.originY, bottom = f.originY + Math.max(0, f.contentHeight - f.height);
        var y = Math.max(top, Math.min(bottom, f.contentY - d));
        if (Math.abs(y - f.contentY) < 0.5) return false;
        f.contentY = y;
        return true;
    }
    onWheel: e => {
        // Qt on Wayland gives a wheel notch a 15 px pixelDelta too: only a touchpad (it has a scroll phase) follows its pixels
        var d = e.phase !== Qt.NoScrollPhase && e.pixelDelta.y !== 0 ? e.pixelDelta.y : e.angleDelta.y / 120 * step;
        if (d === 0) return;
        for (var f = flick; f; f = outer(f, false))
            if (f.interactive && scroll(f, d)) return;
    }
}
