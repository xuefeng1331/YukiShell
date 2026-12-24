import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

// Stage Manager (Settings > Desktop & Dock): one app's windows at a time on each desktop. The other apps wait in a strip on the
// left of the screen, as a picture of their last window; click one to bring it on stage, and the app that was there takes its
// place in the strip. Opening or switching to another app (Alt+Tab, the Dock) does the same. Waiting windows are parked on
// special:stage; turning Stage Manager off, or starting the shell with it off, puts every one back on its desktop.
// Left alone: full-screen windows, Game Mode, pinned windows, the shell's own, and dialogs (small windows, password prompts,
// file pickers), which belong to whatever asked for them.
Scope {
    id: root
    property var hub: null
    readonly property var bar: hub ? hub.bar : null
    readonly property bool on: !!bar && bar.stageManager === true
    readonly property var clients: hub ? (hub.glassClients || []) : []
    readonly property int curWs: { var m = Hyprland.focusedMonitor; return m && m.activeWorkspace ? m.activeWorkspace.id : 0; }
    readonly property string activeAddr: Hyprland.activeToplevel ? "0x" + String(Hyprland.activeToplevel.address).replace(/^0x/, "") : ""
    property var parked: ({})   // address → the desktop it was parked from

    Binding { target: root.hub; property: "stageWantsGeo"; value: root.on || root.parkedCount > 0; when: !!root.hub }
    readonly property int parkedCount: { var n = 0; for (var i = 0; i < clients.length; i++) if (isParked(clients[i])) n++; return n; }

    function isParked(c) { return !!c && !!c.workspace && String(c.workspace.name) === "special:stage"; }
    function ignored(c) {
        return !c || !c.mapped || c.pinned || !c.workspace || !c["class"]
            || /portal|polkit|kdialog|zenity|quickshell|pinentry|gcr-prompter/i.test(c["class"])
            || (c.size && (c.size[0] < 360 || c.size[1] < 240));
    }
    function byAddr(a) { for (var i = 0; i < clients.length; i++) if (clients[i].address === a) return clients[i]; return null; }
    // the focused window; Quickshell only learns it at the next focus change, Hyprland's focus order has it already
    function focused() {
        var c = byAddr(activeAddr);
        for (var i = 0; !c && i < clients.length; i++) if (clients[i].focusHistoryID === 0) c = clients[i];
        return c;
    }

    // put cls on stage on desktop ws: its parked windows come back, the other apps' windows there go to the strip
    function stage(cls, focusAddr, ws) {
        if (!(ws > 0)) return;
        var p = {}, k, moves = [], i, c;
        for (k in parked) p[k] = parked[k];
        for (i = 0; i < clients.length; i++) {
            c = clients[i];
            if (ignored(c)) continue;
            if (isParked(c)) {
                if (c["class"] === cls && (p[c.address] || ws) === ws) { moves.push([c.address, String(ws)]); delete p[c.address]; }
            } else if (c.workspace.id === ws && c["class"] !== cls && !c.fullscreen) {
                moves.push([c.address, "special:stage"]); p[c.address] = ws;
            }
        }
        parked = p;
        var lua = "";
        for (i = 0; i < moves.length; i++)
            lua += 'hl.dispatch(hl.dsp.window.move({ workspace = "' + moves[i][1] + '", follow = false, window = "address:' + moves[i][0] + '" })); ';
        lua += 'local sp = hl.get_active_special_workspace(); if sp and sp.name == "special:stage" then hl.dispatch(hl.dsp.workspace.toggle_special("stage")) end; ';
        if (focusAddr) lua += hub.noWarpOn + 'hl.dispatch(hl.dsp.focus({ window = "address:' + focusAddr + '" })); ' + hub.noWarpOff;
        busy = true; settle.restart();
        Quickshell.execDetached(["hyprctl", "eval", lua]);
        if (hub) hub.kickGeo();
    }
    // every parked window back where it came from (Stage Manager off)
    function release() {
        var lua = "", c, i;
        for (i = 0; i < clients.length; i++) {
            c = clients[i];
            if (!isParked(c)) continue;
            lua += 'hl.dispatch(hl.dsp.window.move({ workspace = "' + (parked[c.address] || curWs || 1) + '", follow = false, window = "address:' + c.address + '" })); ';
        }
        parked = ({});
        if (lua !== "") Quickshell.execDetached(["hyprctl", "eval", lua]);
        if (hub) hub.kickGeo();
    }

    // the focused window decides what's on stage, once the moves it caused have landed
    property bool busy: false
    Timer { id: settle; interval: 350; onTriggered: { root.busy = false; root.check(); } }
    Timer { id: soon; interval: 120; onTriggered: root.check() }
    function check() {
        if (!on || busy || !bar || bar.gaming || (hub.mission && hub.mission.shown)) return;
        var c = focused();
        if (ignored(c) || c.fullscreen) return;
        if (isParked(c)) { stage(c["class"], c.address, parked[c.address] || curWs); return; }
        var ws = c.workspace.id, i, o;
        if (!(ws > 0)) return;
        for (i = 0; i < clients.length; i++) {   // anything of another app still on this desktop?
            o = clients[i];
            if (!ignored(o) && !isParked(o) && o.workspace.id === ws && o["class"] !== c["class"] && !o.fullscreen) { stage(c["class"], c.address, ws); return; }
        }
    }
    onActiveAddrChanged: soon.restart()
    onOnChanged: { if (on) soon.restart(); else release(); }
    // after a restart or a crash: with Stage Manager off nothing stays parked (asked of Hyprland itself: the window list is only
    // fetched while some part wants it); with it on, the parked windows belong to this desktop
    Component.onCompleted: if (!on) Quickshell.execDetached(["hyprctl", "eval",
        'local cur = hl.get_active_workspace(); if not cur then return end; '
        + 'for _, w in ipairs(hl.get_windows()) do '
        +   'if w.workspace and w.workspace.name == "special:stage" then '
        +     'hl.dispatch(hl.dsp.window.move({ workspace = tostring(cur.id), follow = false, window = "address:" .. w.address })) '
        +   'end '
        + 'end'])
    property bool adopted: false
    onClientsChanged: {
        if (!on) return;
        if (!adopted && clients.length > 0) {
            adopted = true;
            var p = {};
            for (var i = 0; i < clients.length; i++) if (isParked(clients[i])) p[clients[i].address] = curWs || 1;
            parked = p;
        }
        soon.restart();   // a window that just opened is in the list now
    }

    // the strip: the parked apps of the desktop you're on, the most recently used first, one picture each
    readonly property var groups: {
        var out = [], seen = {}, cs = clients.slice().sort(function (a, b) { return a.focusHistoryID - b.focusHistoryID; }), c;
        for (var i = 0; i < cs.length; i++) {
            c = cs[i];
            if (!isParked(c) || ignored(c) || (parked[c.address] || curWs) !== curWs) continue;
            if (seen[c["class"]]) { seen[c["class"]].n++; continue; }
            seen[c["class"]] = { cls: c["class"], addr: c.address, n: 1, a: c.size && c.size[1] > 0 ? c.size[0] / c.size[1] : 1.5 };
            out.push(seen[c["class"]]);
        }
        return out.slice(0, 6);
    }

    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: strip
            RightClickGuard {}
            required property var modelData
            readonly property bool here: Hyprland.focusedMonitor !== null && Hyprland.focusedMonitor.name === modelData.name
            readonly property bool blocked: !root.bar || root.bar.gaming || root.bar.screenFullscreen[modelData.name] === true
            visible: root.on && here && !blocked && root.groups.length > 0
            screen: modelData
            color: "transparent"
            anchors { left: true; top: true; bottom: true }
            implicitWidth: 196
            exclusiveZone: implicitWidth
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "yukistage"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            Column {
                anchors.verticalCenter: parent.verticalCenter
                x: 22
                spacing: 26
                Repeater {
                    model: root.groups
                    Item {
                        id: g
                        required property var modelData
                        // the shape of the window, within 152 x 100
                        width: Math.round(Math.min(152, 100 * modelData.a)); height: Math.round(Math.min(100, 152 / modelData.a))
                        scale: ma.containsMouse ? 1.05 : 1
                        Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                        RectangularShadow { anchors.fill: pic; radius: 10; blur: 22; offset.y: 6; color: Qt.rgba(0, 0, 0, 0.5) }
                        // more than one window: a second card peeks out behind (over the shadow, which hid it)
                        Rectangle { visible: g.modelData.n > 1; x: 8; y: -7; width: parent.width - 16; height: parent.height; radius: 10; color: Qt.rgba(0.42, 0.42, 0.46, 0.9) }
                        Item {
                            id: pic
                            anchors.fill: parent
                            layer.enabled: true
                            layer.effect: MultiEffect { maskEnabled: true; maskSource: picMask; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 }
                            Rectangle { anchors.fill: parent; color: Qt.rgba(0.13, 0.13, 0.15, 1) }
                            Capture {
                                id: cap
                                anchors.fill: parent
                                source: (strip.visible && root.hub && root.hub.windowCapture) ? (root.hub.tlTick, root.hub.tlFor(g.modelData.addr)) : null
                                pace: root.hub
                                wanted: strip.visible
                                minGap: 1000
                            }
                            Image {
                                anchors.centerIn: parent
                                visible: !cap.hasContent
                                width: 48; height: 48
                                source: root.bar ? root.bar.appIconFor(g.modelData.cls) : ""
                                sourceSize: Qt.size(96, 96)
                                asynchronous: true
                            }
                        }
                        Item { id: picMask; anchors.fill: parent; visible: false; layer.enabled: true; Rectangle { anchors.fill: parent; radius: 10; color: "black" } }
                        Image {   // the app's icon on the picture's corner
                            x: -10; y: parent.height - 30
                            width: 38; height: 38
                            source: root.bar ? root.bar.appIconFor(g.modelData.cls) : ""
                            sourceSize: Qt.size(76, 76)
                            asynchronous: true
                        }
                        MouseArea {
                            id: ma
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.stage(g.modelData.cls, g.modelData.addr, root.curWs)
                        }
                    }
                }
            }
        }
    }
}
