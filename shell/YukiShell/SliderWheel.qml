// SliderWheel: put one inside a slider. Each wheel notch moves it one step (up = more). Inside a page that scrolls, a slider
// that slid under a still pointer lets the page scroll on; it takes the wheel once the pointer moves on it.
// (A wheel handler that turns an event down doesn't hand it back to the page, so the wheel part stays off until then.)
import QtQuick

Item {
    id: w
    anchors.fill: parent
    property real value: 0
    property real from: 0
    property real to: 1
    property real step: (to - from) * 0.03
    property real snap: 0            // round to multiples of this, when > 0
    property bool busy: false        // wheeling now (a timer's restart blinks its running off)
    signal moved(real v)
    signal done()                    // the wheel paused: sliders that apply on release apply now

    property bool armed: false
    property point p0
    property real acc: 0
    property real pageMovedAt: 0
    Timer { id: idle; interval: 400; onTriggered: { w.done(); w.busy = false; } }

    readonly property Item page: {   // the scrolling page around the slider, if any
        for (var p = w.parent; p; p = p.parent)
            if (p.contentY !== undefined && p.interactive && p.contentHeight > p.height + 1) return p;
        return null;
    }
    Connections { target: w.page; function onContentYChanged() { w.pageMovedAt = Date.now(); } }
    // the slider's own hover MouseArea, when it has one: a HoverHandler up here hides the hover from every MouseArea under it
    // (even with blocking: false, Qt 6.12), so the slider never saw the pointer leave and its value bubble stayed up
    property MouseArea hoverSource: null
    function hoverAt(h, p) { w.armed = h && Date.now() - w.pageMovedAt > 150; w.p0 = p; }
    function moveAt(p) { if (!w.armed && Math.abs(p.x - w.p0.x) + Math.abs(p.y - w.p0.y) > 1) w.armed = true; }
    HoverHandler {
        enabled: !w.hoverSource
        onHoveredChanged: w.hoverAt(hovered, point.scenePosition)
        onPointChanged: if (hovered) w.moveAt(point.scenePosition)
    }
    Connections {
        target: w.hoverSource
        function onContainsMouseChanged() { var m = w.hoverSource; w.hoverAt(m.containsMouse, m.mapToItem(null, m.mouseX, m.mouseY)); }
        function onPositionChanged() { var m = w.hoverSource; if (m.containsMouse) w.moveAt(m.mapToItem(null, m.mouseX, m.mouseY)); }
    }
    WheelHandler {
        target: null
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        enabled: w.armed || w.busy || !w.page
        onWheel: e => {
            w.acc += e.angleDelta.y / 120;   // whole notches; a hi-res wheel or touchpad adds up to one
            var n = w.acc > 0 ? Math.floor(w.acc) : Math.ceil(w.acc);
            w.busy = true;
            idle.restart();
            if (n === 0) return;
            w.acc -= n;
            var v = w.value + n * w.step;
            if (w.snap > 0) v = Math.round(v / w.snap) * w.snap;
            w.moved(Math.max(w.from, Math.min(w.to, v)));
        }
    }
}
