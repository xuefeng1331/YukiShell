import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "I18n.js" as I18n
import "Fonts.js" as Fonts
import "Tile.js" as Tile

Scope {
    id: root
    property var hub: null
    readonly property var dock: hub ? hub.dock : null
    readonly property var bar: hub ? hub.bar : null
    readonly property string fam: dock ? dock.fontFamily : "Open Runde"
    readonly property bool darkMode: dock ? dock.darkMode : true

    readonly property bool enabled: bar ? bar.windowBar : false
    readonly property bool showTitle: bar ? bar.windowBarTitle : true
    readonly property bool everyWindow: bar ? bar.windowBarAll === true : false
    readonly property var tileNames: ({ left: "Left Half", right: "Right Half", top: "Top Half", bottom: "Bottom Half", fill: "Fill",
                                        topleft: "Top Left Quarter", topright: "Top Right Quarter", bottomleft: "Bottom Left Quarter",
                                        bottomright: "Bottom Right Quarter", center: "Center" })

    readonly property var clients: hub ? (hub.glassClients || []) : []
    readonly property var activeTl: ToplevelManager.activeToplevel
    readonly property string activeAddr: {
        if (!activeTl) return "";
        var ts = Hyprland.toplevels.values;
        for (var i = 0; i < ts.length; i++)
            if (ts[i].wayland === activeTl) return "0x" + String(ts[i].address).replace(/^0x/, "");
        return "";
    }
    readonly property var active: {
        for (var i = 0; i < clients.length; i++) {
            var c = clients[i];
            if (("0x" + String(c.address).replace(/^0x/, "")) !== activeAddr && String(c.address) !== activeAddr) continue;
            if (!c.mapped || c.hidden || c.fullscreen) return null;
            if (c.class === "org.quickshell" || c.class === "quickshell") return null;
            if (c.size && (c.size[0] < 220 || c.size[1] < 120)) return null;
            return c;
        }
        return null;
    }
    Binding { target: root.hub; property: "winBarWantsGeo"; value: root.enabled; when: root.hub !== null }
    function dispatch(d) { Hyprland.dispatch(d + "({ window = \"address:" + activeAddr + "\" })"); }
    // right after the active window changes, the lights belong to a window you have not seen yet: a fast second click on the red light
    // would close the next window that slid under the pointer
    property real activeSince: 0
    onActiveAddrChanged: {
        activeSince = Date.now();
        if (activeAddr) recent = [activeAddr].concat(recent.filter(function (a) { return a !== activeAddr; })).slice(0, 64);
    }
    function close(a) { Hyprland.dispatch('hl.dsp.window.close({ window = "address:' + (a || activeAddr) + '" })'); }
    function minimize(a) { Hyprland.dispatch('hl.dsp.window.move({ workspace = "special:minimized", follow = false, window = "address:' + (a || activeAddr) + '" })'); }
    function zoom(a) { Hyprland.dispatch('hl.dsp.window.fullscreen_state({ internal = 2, client = 0, window = "address:' + (a || activeAddr) + '" })'); }

    // ── every window (Settings > Desktop & Dock > Window buttons > On every window) ──
    // the other visible windows get grey buttons that light up while pointed at, unless another window lies over that spot
    function norm(a) { return "0x" + String(a).replace(/^0x/, ""); }
    property var recent: []          // addresses, the most recently focused first: which of two floating windows is on top
    readonly property var clientBy: { var m = {}; for (var i = 0; i < clients.length; i++) m[norm(clients[i].address)] = clients[i]; return m; }
    // which visible windows have their buttons' spot covered by another window drawn over them
    readonly property var stack: {
        var none = { list: [], hidden: {} };
        if (!enabled || !hub) return none;
        var mons = hub.monData || [], vis = {}, rank = {}, cs = [], list = [], hidden = {}, i, j;
        for (i = 0; i < mons.length; i++) {
            if (mons[i].activeWorkspace) vis[mons[i].activeWorkspace.name] = 1;
            if (mons[i].specialWorkspace && mons[i].specialWorkspace.name) vis[mons[i].specialWorkspace.name] = 2;
        }
        for (i = 0; i < recent.length; i++) rank[recent[i]] = i;
        for (i = 0; i < clients.length; i++) {
            var c = clients[i];
            if (!c.mapped || c.hidden || !c.at || !c.size || !c.workspace || !vis[c.workspace.name]) continue;
            if (c.class === "org.quickshell" || c.class === "quickshell") continue;
            cs.push(c);
        }
        function over(x, y) {   // x is drawn over y
            var sx = vis[x.workspace.name] === 2, sy = vis[y.workspace.name] === 2;
            if (sx !== sy) return sx;
            var zx = Number(x.fullscreen) === 2, zy = Number(y.fullscreen) === 2;   // fullscreen covers everything; a maximized (1) window stays under the floating ones
            if (zx !== zy) return zx;
            var fx = !!(x.floating || x.pinned), fy = !!(y.floating || y.pinned);
            if (fx !== fy) return fx;
            if (!!x.fullscreen !== !!y.fullscreen) return !!x.fullscreen;
            var rx = rank[norm(x.address)], ry = rank[norm(y.address)];
            if (rx === undefined) rx = 1000 + (x.focusHistoryID || 0);
            if (ry === undefined) ry = 1000 + (y.focusHistoryID || 0);
            return rx < ry;
        }
        var bw = showTitle ? 240 : 70;   // about where its buttons (and name) go
        for (i = 0; i < cs.length; i++) {
            var w = cs[i], a = norm(w.address);
            if (w.fullscreen || w.size[0] < 220 || w.size[1] < 120) continue;
            var bx = w.at[0] + 7, by = w.at[1] + 5, hid = false, ww = Math.min(bw, w.size[0] - 14);
            for (j = 0; j < cs.length && !hid; j++) {
                var o = cs[j];
                if (o === w || o.monitor !== w.monitor || !over(o, w)) continue;
                hid = Number(o.fullscreen) === 2 || (o.at[0] < bx + ww && bx < o.at[0] + o.size[0] && o.at[1] < by + 30 && by < o.at[1] + o.size[1]);
            }
            if (hid) hidden[a] = true; else list.push(a);
        }
        return { list: list.sort(), hidden: hidden };
    }
    readonly property var others: everyWindow ? stack.list.filter(function (a) { return a !== activeAddr; }) : []

    component Lights: Row {
        id: lr
        property bool lit: true          // false: grey, an inactive window's buttons until they are pointed at
        property bool menu: false        // the green one opens Move & Resize on hover (the active window's)
        signal greenHover(bool on)
        signal used(int index)
        spacing: 8
        Repeater {
            model: [{ c: "#FF5F57", g: "×" }, { c: "#FEBC2E", g: "−" }, { c: "#28C840", g: "↗" }]
            delegate: Rectangle {
                id: light
                required property var modelData
                required property int index
                width: 13; height: 13; radius: 6.5
                color: lr.lit ? modelData.c : (root.darkMode ? Qt.rgba(1, 1, 1, 0.3) : Qt.rgba(0, 0, 0, 0.2))
                Behavior on color { ColorAnimation { duration: 120 } }
                border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.14)
                scale: lMa.pressed ? 0.86 : 1
                Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutQuint } }
                TLGlyph {
                    anchors.fill: parent
                    kind: light.modelData.g
                    opacity: lr.lit ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                }
                MouseArea {
                    id: lMa
                    anchors.fill: parent; anchors.margins: -3
                    cursorShape: Qt.PointingHandCursor
                    hoverEnabled: lr.menu && light.index === 2
                    onContainsMouseChanged: if (lr.menu) lr.greenHover(containsMouse)
                    onClicked: lr.used(light.index)
                }
            }
        }
    }

    Variants {
        model: root.enabled ? Quickshell.screens : []
        PanelWindow {
            id: w
            RightClickGuard {}
            required property var modelData
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.namespace: "yukiwinbar"
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            mask: Region { item: cluster; regions: [ Region { item: tileMenu.open ? tileHit : null } ] }   // tileHit: the mask doesn't follow tileMenu's scale

            readonly property var c: root.active
            readonly property bool here: c && c.monitor !== undefined && modelData && Hyprland.monitorFor(modelData) && Hyprland.monitorFor(modelData).id === c.monitor
                                         && !root.stack.hidden[root.activeAddr]   // under a floating window: its buttons would be drawn on top of that one
            onHereChanged: if (here) root.activeSince = Date.now()   // uncovered under the pointer: the same half second as a new window
            readonly property real wx: c ? c.at[0] - modelData.x : 0
            readonly property real wy: c ? c.at[1] - modelData.y : 0

            Item {
                id: cluster
                visible: w.here && opacity > 0.01
                opacity: w.here ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                x: w.wx + 12
                y: w.wy + 10
                width: lights.width + (root.showTitle ? titleRow.width + 12 : 0)
                height: 20
                Behavior on x { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -5
                    radius: 11
                    color: root.darkMode ? Qt.rgba(0, 0, 0, 0.28) : Qt.rgba(1, 1, 1, 0.3)
                    opacity: hover.hovered ? 1 : 0.55
                    Behavior on opacity { NumberAnimation { duration: 180 } }
                }
                HoverHandler { id: hover }

                Lights {
                    id: lights
                    anchors.verticalCenter: parent.verticalCenter
                    menu: true
                    onGreenHover: on => tileMenu.want(on)
                    onUsed: i => {
                        if (Date.now() - root.activeSince < 500) return;   // a normal double-click
                        if (i === 0) root.close();
                        else if (i === 1) root.minimize();
                        else { tileMenu.close(); root.zoom(); }
                        if (root.bar) root.bar.playSound("tink", 0.4);
                    }
                }
                Row {
                    id: titleRow
                    visible: root.showTitle
                    anchors.left: lights.right; anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    Image {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 14; height: 14
                        sourceSize: Qt.size(32, 32)
                        asynchronous: true; smooth: true
                        source: {
                            var cl = w.c;
                            if (!cl) return "";
                            var e = cl.class ? ((hub && hub.steamEntry(cl.class)) || DesktopEntries.heuristicLookup(cl.class)) : null;
                            return e && e.icon ? Quickshell.iconPath(e.icon, true) : "";
                        }
                    }
                    MorphText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: {
                            var cl = w.c;
                            if (!cl) return "";
                            var e = cl.class ? ((hub && hub.steamEntry(cl.class)) || DesktopEntries.heuristicLookup(cl.class)) : null;
                            return e && e.name ? e.name : (cl.class || "");
                        }
                        duration: 260
                        color: root.darkMode ? "white" : "#1D1D1F"
                        font.family: Fonts.forWeight(Font.DemiBold, root.fam); font.pixelSize: 11; font.weight: Font.DemiBold
                    }
                }
            }

            Capture {   // what is behind the Move & Resize popover, for its glass: taken while the hover waits to open it
                id: tileSnap
                width: w.width; height: w.height
                opacity: 0
                source: openT.running || tileMenu.open || tileMenu.visible ? w.modelData : null
                live: false
                paintCursor: false
            }
            Item { id: tileHit; anchors.fill: tileMenu }
            // hover the green light: Move & Resize, like macOS
            Rectangle {
                id: tileMenu
                property bool open: false
                function want(on) { if (on) { closeT.stop(); if (!open) openT.restart(); } else { openT.stop(); closeT.restart(); } }
                function close() { openT.stop(); closeT.stop(); open = false; }
                Timer { id: openT; interval: 450; onTriggered: if (w.here) tileMenu.open = true }
                Timer { id: closeT; interval: 300; onTriggered: tileMenu.open = false }
                Connections { target: w; function onCChanged() { if (!w.c) tileMenu.close(); } }
                HoverHandler { onHoveredChanged: tileMenu.want(hovered) }

                visible: opacity > 0.01
                opacity: open ? 1 : 0
                scale: open ? 1 : 0.94
                transformOrigin: Item.TopLeft
                Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                x: cluster.x + 2 * 21 - 5
                y: cluster.y + cluster.height + 8
                width: col.width + 20; height: col.height + 18
                radius: 12
                color: "transparent"
                readonly property color ink: root.darkMode ? "white" : "#1D1D1F"
                property string hot: ""
                LiquidPane {   // the menus' Liquid Glass
                    anchors.fill: parent
                    backdrop: tileSnap.hasContent ? tileSnap : null
                    shaderUrl: root.dock ? root.dock.glassShaderUrl : ""
                    liquid: !!root.dock && root.dock.liquidActive && tileSnap.hasContent
                    dark: root.darkMode
                    bx: tileMenu.x; by: tileMenu.y
                    shadowAmt: 0
                    flatInner: 1
                    rimTint: 1
                    ringW: 0
                    cornerR: tileMenu.radius
                    tint: root.dock ? root.dock.paneTint : 0.42
                    thickness: 22
                    strength: root.dock ? root.dock.glassLiquidEff : 1
                    rim: root.dock ? root.dock.glassRimEff : 0.45
                    grain: root.dock ? root.dock.glassGrain : 0.03
                    blur: root.dock ? root.dock.glassBlurEff : 5
                    accentTint: root.dock ? root.dock.accentTintVec : Qt.vector4d(0, 0, 0, 0)
                }
                MenuBorder {
                    z: 2
                    anchors.fill: parent
                    cornerR: tileMenu.radius
                    dark: root.darkMode
                    tint: root.bar ? root.bar.menuBorderColor : "#8A9AB5"
                }

                Column {
                    id: col
                    x: 10; y: 9
                    spacing: 6
                    Text { textFormat: Text.PlainText
                        text: tileMenu.hot ? I18n.tr(root.tileNames[tileMenu.hot]) : I18n.tr("Move & Resize")
                        color: tileMenu.ink; opacity: 0.6
                        font.family: Fonts.forWeight(Font.DemiBold, root.fam); font.pixelSize: 11; font.weight: Font.DemiBold
                    }
                    Grid {
                        columns: 5; spacing: 4
                        Repeater {
                            model: ["left", "right", "top", "bottom", "fill", "topleft", "topright", "bottomleft", "bottomright", "center"]
                            delegate: Rectangle {
                                id: tb
                                required property string modelData
                                readonly property var r: Tile.rect(modelData, { x: 3, y: 3, w: 24, h: 16 }, 2, { w: 14, h: 9 })
                                width: 34; height: 26; radius: 6
                                color: tbMa.containsMouse ? (root.darkMode ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.08)) : "transparent"
                                Rectangle {
                                    anchors.centerIn: parent
                                    width: 30; height: 22; radius: 4
                                    color: "transparent"
                                    border.width: 1.2; border.color: Qt.rgba(tileMenu.ink.r, tileMenu.ink.g, tileMenu.ink.b, 0.45)
                                    Rectangle {
                                        x: tb.r.x; y: tb.r.y; width: tb.r.w; height: tb.r.h; radius: 2
                                        color: tbMa.containsMouse && root.dock ? root.dock.accent : tileMenu.ink
                                        opacity: tbMa.containsMouse ? 1 : 0.7
                                    }
                                }
                                MouseArea {
                                    id: tbMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onContainsMouseChanged: tileMenu.hot = containsMouse ? tb.modelData : (tileMenu.hot === tb.modelData ? "" : tileMenu.hot)
                                    onClicked: { if (root.bar) root.bar.tile(tb.modelData, root.activeAddr); tileMenu.close(); }
                                }
                            }
                        }
                    }
                    Text { textFormat: Text.PlainText
                        visible: !!(root.bar && root.activeAddr && root.bar.tilePrev[root.activeAddr])
                        text: I18n.tr("Return to Previous Size")
                        color: backMa.containsMouse && root.dock ? root.dock.accent : tileMenu.ink
                        font.family: Fonts.forWeight(Font.Medium, root.fam); font.pixelSize: 12; font.weight: Font.Medium
                        MouseArea {
                            id: backMa
                            anchors.fill: parent; anchors.margins: -3
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { if (root.bar) root.bar.tile("restore", root.activeAddr); tileMenu.close(); }
                        }
                    }
                }
            }
        }
    }

    Variants {
        model: root.others
        PanelWindow {
            id: ow
            RightClickGuard {}
            required property string modelData
            readonly property var c: root.clientBy[modelData] || null
            readonly property var scr: {
                if (!c) return null;
                var sc = Quickshell.screens;
                for (var i = 0; i < sc.length; i++) { var hm = Hyprland.monitorFor(sc[i]); if (hm && hm.id === c.monitor) return sc[i]; }
                return null;
            }
            // these buttons may have just appeared under the pointer (the window over them went away): not a click meant for them
            readonly property real born: Date.now()
            screen: scr
            visible: !!c && !!scr
            anchors { top: true; left: true }
            margins.left: c && scr ? c.at[0] - scr.x + 7 : 0
            margins.top: c && scr ? c.at[1] - scr.y + 5 : 0
            implicitWidth: oc.width + 10
            implicitHeight: 30
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.namespace: "yukiwinbar"
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            mask: Region { item: ol }   // only the lights take the pointer: a click on the name reaches the window, as on its title bar

            Item {
                id: oc
                x: 5; y: 5
                width: ol.width + (root.showTitle ? otitle.width + 12 : 0)
                height: 20
                Rectangle {
                    anchors.fill: parent; anchors.margins: -5
                    radius: 11
                    color: root.darkMode ? Qt.rgba(0, 0, 0, 0.28) : Qt.rgba(1, 1, 1, 0.3)
                    opacity: ohv.hovered ? 1 : 0.55
                    Behavior on opacity { NumberAnimation { duration: 180 } }
                }
                Lights {
                    id: ol
                    anchors.verticalCenter: parent.verticalCenter
                    lit: ohv.hovered
                    HoverHandler { id: ohv }
                    onUsed: i => {
                        if (Date.now() - ow.born < 500) return;
                        if (i === 0) root.close(ow.modelData);
                        else if (i === 1) root.minimize(ow.modelData);
                        else root.zoom(ow.modelData);
                        if (root.bar) root.bar.playSound("tink", 0.4);
                    }
                }
                Row {
                    id: otitle
                    visible: root.showTitle
                    anchors.left: ol.right; anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    opacity: 0.7
                    readonly property var e: ow.c && ow.c.class ? ((root.hub && root.hub.steamEntry(ow.c.class)) || DesktopEntries.heuristicLookup(ow.c.class)) : null
                    Image {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 14; height: 14
                        sourceSize: Qt.size(32, 32)
                        asynchronous: true; smooth: true
                        source: otitle.e && otitle.e.icon ? Quickshell.iconPath(otitle.e.icon, true) : ""
                    }
                    Text { textFormat: Text.PlainText
                        anchors.verticalCenter: parent.verticalCenter
                        text: otitle.e && otitle.e.name ? otitle.e.name : (ow.c ? ow.c.class || "" : "")
                        color: root.darkMode ? "white" : "#1D1D1F"
                        font.family: Fonts.forWeight(Font.DemiBold, root.fam); font.pixelSize: 11; font.weight: Font.DemiBold
                    }
                }
            }
        }
    }
}
