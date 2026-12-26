import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

// Hot corners (Settings > Desktop & Dock): push the pointer into a screen corner and hold it there a moment to open Mission
// Control, the Notification Center, a Quick Note... (or, with Activate by Click, click there). A one-pixel layer sits in each
// corner that has an action. Not while a window
// is full screen or in Game Mode, so games keep their corners.
Scope {
    id: root
    property var hub: null
    readonly property var bar: hub ? hub.bar : null
    readonly property var acts: bar ? [bar.hotCornerTL, bar.hotCornerTR, bar.hotCornerBL, bar.hotCornerBR] : ["", "", "", ""]
    readonly property bool click: bar ? bar.hotCornerClick : false

    function run(a) {
        if (!hub) return;
        if (a === "mission") { if (hub.mission) hub.mission.toggle(); }
        else if (a === "apps") { if (hub.mission) hub.mission.showActiveApp(); }
        else if (a === "notifications") { if (bar) bar.notifPopRequest(true); }
        else if (a === "controlcenter") { if (bar) bar.ccRequest(true); }
        else if (a === "note") { if (hub.note) hub.note.toggle(); }
        else if (a === "desktop") hub.showDesktop("");
        else if (a === "lock") Quickshell.execDetached(["sh", Quickshell.env("HOME") + "/.config/quickshell/YukiLock/lock-via-ipc.sh"]);
    }

    // Mission Control opens over the corners, on the same layer: they go away and come back a moment later, on top of it, so a
    // second push closes it as it does on a Mac
    property bool lifting: false
    Connections { target: root.hub ? root.hub.mission : null; function onShownChanged() { if (root.hub.mission.shown) { root.lifting = true; relift.restart(); } } }
    Timer { id: relift; interval: 120; onTriggered: root.lifting = false }

    Variants {
        model: Quickshell.screens
        Scope {
            id: scr
            required property var modelData
            readonly property bool blocked: !root.bar || root.bar.gaming || root.bar.screenFullscreen[modelData.name] === true
            Variants {
                model: [0, 1, 2, 3]   // top left, top right, bottom left, bottom right
                PanelWindow {
                    id: corner
                    RightClickGuard {}
                    required property int modelData
                    readonly property string act: String(root.acts[modelData] || "")
                    visible: act !== "" && !scr.blocked && !root.lifting
                    screen: scr.modelData
                    color: "transparent"
                    anchors { top: corner.modelData < 2; bottom: corner.modelData >= 2; left: corner.modelData % 2 === 0; right: corner.modelData % 2 === 1 }
                    implicitWidth: 1; implicitHeight: 1
                    exclusionMode: ExclusionMode.Ignore
                    WlrLayershell.layer: WlrLayer.Overlay
                    WlrLayershell.namespace: "yukihotcorner"
                    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                    // a pointer crossing the corner on its way elsewhere doesn't count; one push, one action, until it leaves. Leaving
                    // means out for a moment: a panel that takes the keyboard (Quick Note) makes Hyprland send the pointer in again
                    property bool armed: true
                    HoverHandler { id: hv; enabled: !root.click; onHoveredChanged: if (hovered) { if (corner.armed) dwell.restart(); } else { dwell.stop(); rearm.restart(); } }
                    Timer { id: dwell; interval: 150; onTriggered: if (hv.hovered && corner.armed) { corner.armed = false; root.run(corner.act); } }
                    Timer { id: rearm; interval: 300; onTriggered: if (!hv.hovered) corner.armed = true }
                    TapHandler { enabled: root.click; onTapped: root.run(corner.act) }
                }
            }
        }
    }
}
