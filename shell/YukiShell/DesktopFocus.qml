import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: df
    property bool enabled: true
    property bool cycling: false
    property bool focused: false
    property bool hovered: false
    property bool grab: false
    property string lastActive: ""

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "openlayer" && event.data.indexOf("yuki") !== 0 && event.data !== "quickshell") cycleT.restart();
            // the window you last used closed or left the workspace (minimize, hide, send), or a Super+number/scroll workspace
            // switch (binds.lua sends "yukiws"): Hyprland hands the keyboard to some window even with the pointer on the desktop
            else if ((event.name === "closewindow" && event.data === df.lastActive)
                     || (event.name === "movewindowv2" && event.data.split(",")[0] === df.lastActive)
                     || (event.name === "custom" && event.data === "yukiws")) reclaimT.restart();
            else if (event.name === "activewindowv2") df.lastActive = event.data;
            // Hyprland gives a new window no keyboard while the desktop holds it: hand it over (nameless XWayland drag popups stay
            // unfocused, see rules.lua; a window opened on another workspace does not pull you there)
            else if (event.name === "openwindow" && df.focused) {
                var p = event.data.split(","), ws = Hyprland.focusedWorkspace;
                // without warping the pointer into it (Hyprland's focus does): a click you were already aiming would land mid-window
                if (ws && p[1] === ws.name && (p[2] !== "" || p.slice(3).join(",") !== ""))
                    Quickshell.execDetached(["hyprctl", "eval", "local w = hl.get_config(\"cursor.no_warps\"); hl.config({ cursor = { no_warps = true } }); "
                        + "hl.dispatch(hl.dsp.focus({ window = \"address:0x" + p[0] + "\" })); hl.config({ cursor = { no_warps = w } })"]);
            }
        }
    }
    Timer { id: cycleT; interval: 400; onTriggered: { df.cycling = true; df.cycling = false; } }
    Timer { id: reclaimT; interval: 90; onTriggered: if (df.enabled && df.hovered && !df.focused) { df.grab = true; grabT.restart(); } }
    Timer { id: grabT; interval: 120; onTriggered: df.grab = false }
    // take the keyboard now (Spotlight hands it here so its release can't pick a window); false when there is no desktop layer
    function absorb() {
        if (!df.enabled || df.cycling) return false;
        df.grab = true; grabT.restart();
        return true;
    }

    Variants {
        model: (df.enabled && !df.cycling) ? Quickshell.screens : []
        PanelWindow {
            RightClickGuard {}
            required property var modelData
            screen: modelData
            anchors { left: true; right: true; top: true; bottom: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.namespace: "yukidesktop"
            WlrLayershell.layer: WlrLayer.Background
            WlrLayershell.keyboardFocus: df.grab ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand
            Item {
                anchors.fill: parent
                focus: true
                onActiveFocusChanged: df.focused = activeFocus
                HoverHandler { onHoveredChanged: df.hovered = hovered }
                Component.onDestruction: { df.focused = false; df.hovered = false; }
            }
        }
    }
}
