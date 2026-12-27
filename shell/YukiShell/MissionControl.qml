import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "I18n.js" as I18n
import "Fonts.js" as Fonts
import "MissionLayout.js" as MissionLayout

// Mission Control (every window on the current desktop, spread out, with the desktops along the top) and App Exposé (one app's
// windows on every desktop, its minimized ones in a row at the bottom). Click a window to go to it, click a desktop to switch, drop a
// window on a desktop to move it there. Inside Mission Control a three-finger sideways swipe (or Ctrl+Left / Ctrl+Right) slides to the
// next desktop with the windows following the fingers; past the last desktop it makes a new one.
Scope {
    id: root
    property var hub: null
    readonly property var dock: hub ? hub.dock : null
    readonly property var bar: hub ? hub.bar : null
    readonly property string fam: dock ? dock.fontFamily : "Open Runde"
    // borders as the windows have them on the desktop: their thickness, the accent colour, full on the active window
    readonly property int borderW: bar ? Math.max(0, Math.min(8, Math.round(bar.windowBorder))) : 1
    readonly property color accent: bar ? bar.accent : "#0A84FF"
    function ink(a) { return Qt.rgba(accent.r, accent.g, accent.b, a); }
    readonly property string activeAddr: Hyprland.activeToplevel ? "0x" + String(Hyprland.activeToplevel.address).replace(/^0x/, "") : ""
    readonly property bool dark: dock ? dock.darkMode : true

    property bool shown: false
    property string appClass: ""          // "" = Mission Control, a window class = App Exposé
    property int serial: 0                // bumped on every open: the windows are laid out again

    function open(cls) {
        appClass = cls || "";
        if (hub) hub.kickGeo();
        openWs = focusedWs(); settle = null;
        serial++;
        shown = true;
    }
    // Hyprland ignores focus changes while this layer holds the keyboard, and when it lets go it puts focus back on the window that
    // had it, on that window's desktop. So what to land on is sent once the keyboard is back: the picked window, or the desktop
    // a swipe or Ctrl+arrow moved to (else leaving would jump back to the desktop Mission Control was opened on)
    property var settle: null
    property int openWs: 0
    function focusedWs() { var m = Hyprland.focusedMonitor; return m && m.activeWorkspace ? m.activeWorkspace.id : 0; }
    function close() {
        if (!shown) return;
        if (!settle) { var ws = focusedWs(); if (ws > 0 && ws !== openWs) settle = { ws: ws }; }
        shown = false;
        if (settle) settleT.restart();
    }
    Timer {
        id: settleT; interval: 40
        onTriggered: {
            var s = root.settle; root.settle = null;
            if (!s) return;
            if (s.mini) { if (root.hub) root.hub.showWindow(s.mini); }
            else if (s.addr) root.eval_("hl.dispatch(hl.dsp.focus({ workspace = \"" + s.ws + "\" })); hl.dispatch(hl.dsp.focus({ window = \"address:" + s.addr + "\" })); "
                                        + "hl.dispatch(hl.dsp.window.bring_to_top())");
            else root.deskGo(s.ws);
        }
    }
    function toggle() { if (shown && appClass === "") close(); else open(""); }
    function showApp(cls) { if (shown && appClass === cls) close(); else open(cls); }
    function showActiveApp() {
        var a = Hyprland.activeToplevel, o = a ? a.lastIpcObject : null;
        if (o && o["class"]) showApp(o["class"]); else toggle();
    }

    function eval_(lua) { Quickshell.execDetached(["hyprctl", "eval", lua]); }
    function goTo(c) { settle = { ws: c.ws, addr: c.addr }; close(); }
    function goToWs(id) { settle = { ws: id }; close(); }
    function deskGo(id) { eval_("hl.dispatch(hl.dsp.focus({ workspace = \"" + id + "\" }))"); }   // Mission Control stays open
    function restoreMini(addr) { settle = { mini: addr }; close(); }   // back to this desktop, focused
    // a desktop for the swipe past the last one: after every desktop that exists, so it lands on the right
    function newDeskId() {
        var ws = Hyprland.workspaces ? Hyprland.workspaces.values : [], top = 0;
        for (var i = 0; i < ws.length; i++) if (ws[i].id > top) top = ws[i].id;
        return top + 1;
    }

    // the gestures in hypr/scripts/shell.lua fire these as soon as Hyprland recognises the swipe (no process is started)
    GlobalShortcut { appid: "yukishell"; name: "missionControl"; description: "Mission Control"; onPressed: root.toggle() }
    GlobalShortcut { appid: "yukishell"; name: "appExpose"; description: "App Exposé"; onPressed: root.showActiveApp() }

    // ── the sideways swipe while open ──
    // Hyprland's own workspace swipe would change the desktop under the view and only say so when the fingers lift. While Mission
    // Control is up the horizontal 3-finger gesture is swapped for one that reports its progress as custom events (no process per
    // update), and input.lua's workspace swipe is put back when it closes.
    // shortcut: a shell crash while it is open leaves the swap in place until Hyprland's config is reloaded (hyprctl reload)
    signal swipe(string phase, real dx)
    property real swipeDistance: 300   // touchpad units per desktop: gestures:workspace_swipe_distance, read on each swipe start
    readonly property string luaTake: 'pcall(hl.gesture, { fingers = 3, direction = "horizontal", action = "unset" }); '
        + 'hl.gesture({ fingers = 3, direction = "horizontal", action = { '
        + 'start = function(e) local ok, d = pcall(hl.get_config, "gestures.workspace_swipe_distance"); '
        + 'hl.dispatch(hl.dsp.event("yukishell-mcswipe:start:" .. tostring(ok and tonumber(d) or 0))) end, '
        + 'update = function(e) hl.dispatch(hl.dsp.event("yukishell-mcswipe:update:" .. tostring((e.delta and e.delta.x) or 0))) end, '
        + 'finish = function(e) hl.dispatch(hl.dsp.event("yukishell-mcswipe:finish:0")) end } })'
    readonly property string luaGive: 'pcall(hl.gesture, { fingers = 3, direction = "horizontal", action = "unset" }); '
        + 'hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })'   // as input.lua sets it
    property bool swipeTaken: false
    function takeSwipe(on) { if (on === swipeTaken) return; swipeTaken = on; eval_(on ? luaTake : luaGive); }
    readonly property bool wantSwipe: shown && appClass === ""
    onWantSwipeChanged: takeSwipe(wantSwipe)
    Component.onDestruction: takeSwipe(false)
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name !== "custom") return;
            var t = String(event.data);
            if (t.indexOf("yukishell-mcswipe:") === 0) { var f = t.split(":"); root.swipe(f[1], Number(f[2]) || 0); }
        }
    }
    function sendTo(addr, id) {
        eval_("hl.dispatch(hl.dsp.window.move({ workspace = \"" + id + "\", follow = false, window = \"address:" + addr + "\" }))");
        if (hub) hub.kickGeo();
    }
    function iconFor(cls) { return bar && bar.appIconFor ? bar.appIconFor(cls) : ""; }

    readonly property var clients: hub ? (hub.glassClients || []) : []
    function monFor(name) {
        var ms = hub ? (hub.monData || []) : [];
        for (var i = 0; i < ms.length; i++) if (ms[i].name === name) return ms[i];
        return null;
    }

    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: w
            RightClickGuard {}
            required property var modelData
            screen: modelData
            readonly property var mon: root.monFor(modelData.name)
            readonly property int monId: mon ? mon.id : -1
            readonly property int curWs: mon && mon.activeWorkspace ? mon.activeWorkspace.id : 0
            readonly property bool focusedHere: Hyprland.focusedMonitor !== null && Hyprland.focusedMonitor.name === modelData.name

            property real t: root.shown ? 1 : 0
            Behavior on t { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }
            visible: root.shown || t > 0.002
            anchors { left: true; right: true; top: true; bottom: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.namespace: "yukimission"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: root.shown && w.focusedHere ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            // ── the windows of this screen, laid out once per open (and again when one of them closes) ──
            readonly property real sw: modelData.width       // the screen's size: the window itself is 0 x 0 until it is shown
            readonly property real sh: modelData.height
            readonly property real stripH: Math.round(sh * 0.15)
            ListModel { id: wm }
            Item { id: mcFrames; Connections { target: mcFrames.Window.window; function onFrameSwapped() { if (root.hub) root.hub.noteSwap(); } } }   // paces window copies
            property int sel: -1
            property int n0: 0            // windows of the current desktop (and App Exposé's minimized ones): the ones you can pick
            function pickable() { var r = []; for (var i = 0; i < wm.count; i++) if (wm.get(i).desk === 0) r.push(i); return r; }
            property var moved: ({})      // dropped on another desktop: gone from here before Hyprland's list says so
            property string key: ""
            // fresh: a new open (everything flies in from where it is); otherwise only what changed moves to its new place
            function build(fresh) {
                var cs = root.clients, i, c, all = root.appClass === "";
                var sp = w.spaces, ci = sp.indexOf(w.curWs);
                // Mission Control also lays out the desktops on both sides, off screen, ready to be swiped in
                var prevWs = all && ci > 0 ? sp[ci - 1] : 0, nextWs = all && ci >= 0 && ci < sp.length - 1 ? sp[ci + 1] : 0;
                var desks = [[], [], []], minis = [];   // previous, current, next
                for (i = 0; i < cs.length; i++) {
                    c = cs[i];
                    if (!c.workspace || c.monitor !== w.monId || !c.mapped || moved[c.address]) continue;
                    // special workspaces have no id at all in Hyprland 0.57: by name
                    if (!all && String(c.workspace.name) === "special:minimized" && c["class"] === root.appClass) { minis.push(c); continue; }
                    if (!(c.workspace.id > 0) || c.hidden) continue;
                    if (!all) { if (c["class"] === root.appClass) desks[1].push(c); continue; }
                    var id = c.workspace.id;
                    if (id === w.curWs) desks[1].push(c); else if (id === prevWs) desks[0].push(c); else if (id === nextWs) desks[2].push(c);
                }
                function byPlace(a, b) { return (a.at[1] - b.at[1]) || (a.at[0] - b.at[0]); }   // reading order: they move the least
                for (i = 0; i < 3; i++) desks[i].sort(byPlace);
                var k = w.curWs + "|" + [desks[0], desks[1], desks[2], minis].map(function (l) {
                    return l.map(function (c) { return c.address + c.workspace.id + "," + c.at + "," + c.size; }).join(";"); }).join("|");
                if (!fresh && k === key) return;
                key = k;
                var minisH = minis.length > 0 ? Math.round(w.sh * 0.2) : 0;
                var top = stripH + 40, mx = 70, W = w.sw - 2 * mx, H = w.sh - top - 70 - minisH;
                var out = [];
                function rect(c) { return { x: c.at[0] - (w.mon ? w.mon.x : 0), y: c.at[1] - (w.mon ? w.mon.y : 0), w: Math.max(80, c.size[0]), h: Math.max(60, c.size[1]) }; }
                function add(c, g, desk, mini) {
                    var here = !mini && desk === 0 && c.workspace.id === w.curWs && !!w.mon;
                    out.push({ addr: c.address, cls: c["class"] || "", title: c.title || "", ws: c.workspace.id, floating: !!c.floating,
                               here: here, desk: desk, mini: mini, gx: g.x, gy: g.y, gw: g.w, gh: g.h,
                               rx: here ? c.at[0] - w.mon.x : g.x + g.w * 0.08, ry: here ? c.at[1] - w.mon.y : g.y + g.h * 0.08,
                               rw: here ? c.size[0] : g.w * 0.84, rh: here ? c.size[1] : g.h * 0.84 });
                }
                for (var d = 0; d < 3; d++) {
                    var g = MissionLayout.arrange(desks[d].map(rect), W, H, 36, 0.85);
                    for (i = 0; i < desks[d].length; i++) add(desks[d][i], { x: g[i].x + mx, y: g[i].y + top, w: g[i].w, h: g[i].h }, d - 1, false);
                }
                var mg = MissionLayout.grid(minis.map(rect), W, minisH - 16, 28, 0.3);
                for (i = 0; i < minis.length; i++) add(minis[i], { x: mg[i].x + mx, y: mg[i].y + w.sh - minisH - 24, w: mg[i].w, h: mg[i].h }, 0, true);
                n0 = desks[1].length + minis.length;
                if (fresh) { wm.clear(); for (i = 0; i < out.length; i++) wm.append(out[i]); sel = -1; return; }
                var want = {};
                for (i = 0; i < out.length; i++) want[out[i].addr] = out[i];
                for (i = wm.count - 1; i >= 0; i--) if (!want[wm.get(i).addr]) wm.remove(i);
                for (i = 0; i < out.length; i++) {
                    var j = -1;
                    for (var n = 0; n < wm.count; n++) if (wm.get(n).addr === out[i].addr) { j = n; break; }
                    if (j >= 0) wm.set(j, out[i]); else wm.append(out[i]);
                }
                if (sel >= wm.count || (sel >= 0 && wm.get(sel).desk !== 0)) sel = -1;
            }
            Connections {
                target: root
                function onSerialChanged() { w.moved = ({}); w.build(true); }
            }
            onVisibleChanged: if (!visible) wm.clear()
            // windows closed, re-tiled or moved away while Mission Control is up: the rest move to their new places
            Connections {
                target: root.hub
                enabled: root.shown
                function onGlassClientsChanged() { w.build(false); }
            }

            // ── desktops along the top ──
            readonly property var spaces: {
                var ids = {}, cs = root.clients, i, out = [];
                if (curWs > 0) ids[curWs] = true;
                for (i = 0; i < cs.length; i++)
                    if (cs[i].workspace && cs[i].workspace.id > 0 && cs[i].monitor === monId) ids[cs[i].workspace.id] = true;
                for (var k in ids) out.push(parseInt(k));
                out.sort(function (a, b) { return a - b; });
                return out;
            }
            function freeWs() {
                var used = {}, cs = root.clients, i, n = 1;
                for (i = 0; i < cs.length; i++) if (cs[i].workspace) used[cs[i].workspace.id] = true;
                var ws = Hyprland.workspaces ? Hyprland.workspaces.values : [];
                for (i = 0; i < ws.length; i++) if (ws[i].id === curWs) used[curWs] = true;
                while (used[n]) n++;
                return n;
            }
            function spaceAt(p) {   // p in window coordinates
                for (var i = 0; i < spaceRow.children.length; i++) {
                    var s = spaceRow.children[i];
                    if (!s.wsId) continue;
                    var q = s.mapFromItem(content, p.x, p.y);
                    if (q.x >= 0 && q.y >= 0 && q.x <= s.width && q.y <= s.height) return s.wsId;
                }
                return 0;
            }
            property int dropWs: 0

            // ── desktops side by side: the current one at 0, the previous one at -width, the next one at +width, all moved by swipeX ──
            Spring { id: swp; target: 0; response: 0.34; damping: 1.0; epsilon: 0.3 }
            readonly property real swipeX: swp.value
            function springTo(v) { if (swp.target === v) swp.target = v + 0.5; swp.target = v; }   // (re)start even if the target is the same
            readonly property int deskIdx: spaces.indexOf(curWs)
            // the last desktop has a new one on its right, but only ONE spare: from an empty last desktop the swipe only gives a little
            readonly property bool nextIsNew: root.appClass === "" && deskIdx >= 0 && deskIdx === spaces.length - 1 && n0 > 0
            function hasDesk(dir) { return root.appClass === "" && deskIdx >= 0 && deskIdx + dir >= 0 && (deskIdx + dir < spaces.length || (dir > 0 && nextIsNew)); }
            function deskTo(dir) { if (hasDesk(dir)) root.deskGo(dir > 0 && nextIsNew ? root.newDeskId() : spaces[deskIdx + dir]); }
            function rubber(v) { var c = sw * 0.12; return c * (1 - Math.exp(-v / (c * 2.5))); }   // past the ends it only gives a little
            property bool swiping: false
            property real swRaw: 0
            property real swVel: 0
            property real swT: 0
            Connections {
                target: root
                function onSwipe(phase, dx) {
                    if (!root.shown || root.appClass !== "" || !w.focusedHere) return;
                    var now = Date.now(), k = w.sw / root.swipeDistance;
                    if (phase === "start") {
                        if (dx > 10) root.swipeDistance = dx;   // the user's own swipe distance: the same feel as outside
                        w.swiping = true; w.swRaw = swp.value; w.swVel = 0; w.swT = now;   // grabbed mid-flight: from where it is
                        return;
                    }
                    if (!w.swiping) return;
                    if (phase === "update") {
                        w.swRaw += dx * k;
                        w.swVel = w.swVel * 0.5 + (dx * k / (Math.max(4, now - w.swT) / 1000)) * 0.5;
                        w.swT = now;
                        var v = w.swRaw;
                        if (v < 0 && !w.hasDesk(1)) v = -w.rubber(-v);
                        if (v > 0 && !w.hasDesk(-1)) v = w.rubber(v);
                        swp.target = Math.max(-w.sw, Math.min(w.sw, v)); swp.snap();   // 1:1 under the fingers
                    } else if (phase === "finish") {
                        w.swiping = false;
                        var off = swp.value, vel = now - w.swT > 80 ? 0 : w.swVel, dir = 0;
                        // a quarter of the way, or a flick, lands on the neighbour (a flick back the other way cancels)
                        if ((off < -w.sw * 0.25 || vel < -900) && vel < 400 && w.hasDesk(1)) dir = 1;
                        else if ((off > w.sw * 0.25 || vel > 900) && vel > -400 && w.hasDesk(-1)) dir = -1;
                        swp.velocity = vel;
                        w.springTo(-dir * w.sw);
                        if (dir !== 0) w.deskTo(dir);
                    }
                }
                function onShownChanged() { if (!root.shown) { w.swiping = false; swp.target = 0; swp.snap(); } }
            }
            // the desktop changed (a swipe landed, Ctrl+arrows, a bind): what was one desktop over IS now the current one, so the
            // tiles are re-tagged and the row shifted by one width in the same instant (nothing moves on screen) and the spring
            // carries on to 0 from there; a change nobody swiped slides in from its side
            property int lastWs: 0
            onCurWsChanged: {
                if (root.shown && root.appClass === "" && lastWs > 0 && curWs > 0 && curWs !== lastWs && !swiping) {
                    var dir = curWs > lastWs ? 1 : -1, v = swp.velocity;
                    w.build(false);
                    swp.target = swp.value + dir * sw; swp.snap();
                    swp.velocity = v;
                    springTo(0);
                }
                lastWs = curWs;
            }

            Item {
                id: content
                anchors.fill: parent
                focus: root.shown
                Keys.onPressed: e => {
                    var ids = w.pickable(), n = ids.length, at = ids.indexOf(w.sel);
                    if (e.key === Qt.Key_Escape) { root.close(); e.accepted = true; }
                    else if ((e.modifiers & Qt.ControlModifier) && (e.key === Qt.Key_Left || e.key === Qt.Key_Right)) { w.deskTo(e.key === Qt.Key_Right ? 1 : -1); e.accepted = true; }
                    else if (n > 0 && (e.key === Qt.Key_Right || e.key === Qt.Key_Down || e.key === Qt.Key_Tab)) { w.sel = ids[(at + 1) % n]; e.accepted = true; }
                    else if (n > 0 && (e.key === Qt.Key_Left || e.key === Qt.Key_Up || e.key === Qt.Key_Backtab)) { w.sel = ids[at < 0 ? n - 1 : (at + n - 1) % n]; e.accepted = true; }
                    else if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && at >= 0) { var m = wm.get(w.sel); if (m.mini) root.restoreMini(m.addr); else root.goTo(m); e.accepted = true; }
                }

                // the wallpaper, a little blurred and dimmed, fading in over the real desktop
                Item {
                    anchors.fill: parent
                    opacity: w.t
                    Image {
                        id: wall
                        anchors.fill: parent
                        source: root.dock ? root.dock.fileUrl(root.dock.wallpaperFor(w.modelData.name)) : ""
                        retainWhileLoading: true
                        fillMode: Image.PreserveAspectCrop
                        sourceSize.width: Math.round(w.width / 2)
                        asynchronous: true
                        visible: false
                    }
                    MultiEffect { anchors.fill: parent; source: wall; blurEnabled: true; blurMax: 48; blur: 0.5; autoPaddingEnabled: false }
                    Rectangle { anchors.fill: parent; color: Qt.rgba(0, 0, 0, 0.30) }
                    TapHandler { onTapped: root.close() }
                }

                Text { textFormat: Text.PlainText
                    anchors.centerIn: parent
                    visible: w.n0 === 0 && root.shown && Math.abs(w.swipeX) < 1
                    opacity: w.t * 0.7
                    text: I18n.tr("No open windows")
                    color: "white"
                    font.family: Fonts.forWeight(Font.DemiBold, root.fam); font.pixelSize: 20; font.weight: Font.DemiBold
                }

                // ── desktop strip ──
                Item {
                    id: strip
                    visible: root.appClass === ""
                    width: parent.width; height: w.stripH
                    y: -height * 0.6 * (1 - w.t)
                    opacity: w.t
                    Row {
                        id: spaceRow
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: 4
                        spacing: 18
                        Repeater {
                            model: w.spaces
                            delegate: Item {
                                id: sp
                                required property var modelData
                                readonly property int wsId: modelData
                                readonly property bool cur: wsId === w.curWs
                                readonly property bool hot: spHover.hovered || w.dropWs === wsId
                                height: w.stripH - 46
                                width: Math.round(height * w.sw / Math.max(1, w.sh))
                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: -border.width
                                    radius: 7 + border.width
                                    color: "transparent"
                                    border.width: Math.max(1, root.borderW)
                                    border.color: sp.cur ? root.accent : root.ink(sp.hot ? 0.55 : 0)
                                }
                                Item {
                                    id: spPic
                                    anchors.fill: parent
                                    layer.enabled: true
                                    layer.effect: MultiEffect { maskEnabled: true; maskSource: spMask; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 }
                                    Image { anchors.fill: parent; source: wall.source; fillMode: Image.PreserveAspectCrop; sourceSize.width: 320; asynchronous: true }
                                    Repeater {   // the desktop's windows as small tiles with their icons
                                        model: root.clients.filter(function (c) { return c.workspace && c.workspace.id === sp.wsId && c.monitor === w.monId && w.mon; })
                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property real k: sp.width / Math.max(1, w.sw)
                                            x: (modelData.at[0] - w.mon.x) * k; y: (modelData.at[1] - w.mon.y) * k
                                            width: modelData.size[0] * k; height: modelData.size[1] * k
                                            radius: 3
                                            color: Qt.rgba(0.16, 0.16, 0.18, 0.92)
                                            border.width: Math.min(1, root.borderW)
                                            border.color: "0x" + String(modelData.address).replace(/^0x/, "") === root.activeAddr ? root.accent : root.ink(0.25)
                                            Image {
                                                anchors.centerIn: parent
                                                width: Math.min(28, parent.width * 0.6, parent.height * 0.6); height: width
                                                source: root.iconFor(parent.modelData["class"] || "")
                                                sourceSize: Qt.size(64, 64)
                                                asynchronous: true
                                            }
                                        }
                                    }
                                }
                                Item { id: spMask; anchors.fill: parent; visible: false; layer.enabled: true; Rectangle { anchors.fill: parent; radius: 7; color: "black" } }
                                Text { textFormat: Text.PlainText
                                    anchors.top: parent.bottom; anchors.topMargin: 8
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: I18n.tr("Desktop") + " " + sp.wsId
                                    color: "white"
                                    font.family: Fonts.forWeight(Font.DemiBold, root.fam); font.pixelSize: 12; font.weight: Font.DemiBold
                                    style: Text.Raised; styleColor: Qt.rgba(0, 0, 0, 0.35)
                                }
                                HoverHandler { id: spHover }
                                TapHandler { onTapped: root.goToWs(sp.wsId) }
                            }
                        }
                        // a new, empty desktop
                        Item {
                            height: w.stripH - 46
                            width: Math.round(height * w.sw / Math.max(1, w.sh)) * 0.5
                            Rectangle {
                                anchors.fill: parent
                                radius: 8
                                color: Qt.rgba(1, 1, 1, plusHover.hovered ? 0.22 : 0.12)
                                border.width: Math.max(1, root.borderW); border.color: root.ink(plusHover.hovered ? 0.85 : 0.35)
                            }
                            Text { textFormat: Text.PlainText; anchors.centerIn: parent; text: "+"; color: "white"; font.pixelSize: 30; font.weight: Font.Light }
                            HoverHandler { id: plusHover }
                            TapHandler { onTapped: root.goToWs(w.freeWs()) }
                        }
                    }
                }

                Text { textFormat: Text.PlainText
                    visible: w.nextIsNew && w.swipeX < -1
                    x: w.sw - w.swipeX / 2 - width / 2
                    anchors.verticalCenter: parent.verticalCenter
                    opacity: Math.min(1, -w.swipeX / (w.sw * 0.3))
                    text: "+"; color: "white"; font.pixelSize: 96; font.weight: Font.Light
                }

                // ── the windows ──
                Repeater {
                    model: wm
                    delegate: Item {
                        id: wi
                        required property int index
                        required property string addr
                        required property string cls
                        required property string title
                        required property int ws
                        required property bool floating
                        required property bool here
                        required property int desk
                        required property bool mini
                        required property real gx
                        required property real gy
                        required property real gw
                        required property real gh
                        required property real rx
                        required property real ry
                        required property real rw
                        required property real rh
                        // the grid place eases to a new spot when the layout changes while open (a window left or was re-tiled)
                        property real ax: gx
                        property real ay: gy
                        property real aw: gw
                        property real ah: gh
                        Behavior on ax { enabled: w.t > 0.99; NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                        Behavior on ay { enabled: w.t > 0.99; NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                        Behavior on aw { enabled: w.t > 0.99; NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                        Behavior on ah { enabled: w.t > 0.99; NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                        readonly property real k: w.t
                        readonly property bool hot: hov.hovered || w.sel === index
                        readonly property bool dragging: drag.active
                        x: rx + (ax - rx) * k + (dragging ? drag.activeTranslation.x : 0) + desk * w.sw + w.swipeX
                        y: ry + (ay - ry) * k + (dragging ? drag.activeTranslation.y : 0)
                        width: rw + (aw - rw) * k
                        height: rh + (ah - rh) * k
                        z: dragging ? 10 : (hot ? 5 : (floating ? 2 : 1))
                        opacity: here ? 1 : k
                        scale: dragging ? 0.55 : 1
                        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                        RectangularShadow {
                            anchors.fill: parent
                            radius: 10
                            blur: 28; spread: wi.hot && !wi.dragging ? 4 : 0; offset.y: wi.hot && !wi.dragging ? 0 : 8
                            color: wi.hot && !wi.dragging ? root.ink(0.7 * wi.k) : Qt.rgba(0, 0, 0, 0.45 * wi.k)
                            Behavior on color { ColorAnimation { duration: 120 } }
                        }
                        Item {
                            id: pic
                            anchors.fill: parent
                            layer.enabled: true
                            layer.effect: MultiEffect { maskEnabled: true; maskSource: picMask; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 }
                            Rectangle { anchors.fill: parent; color: Qt.rgba(0.13, 0.13, 0.15, 1) }
                            Capture {
                                id: cap
                                anchors.fill: parent
                                source: (w.visible && root.hub && root.hub.windowCapture) ? (root.hub.tlTick, root.hub.tlFor(wi.addr)) : null
                                // paced by our frames (swapAt in shell.qml): a still window was copied 4 times a second while open
                                pace: root.hub
                                wanted: root.shown
                                minGap: 250
                            }
                            Image {   // no picture (yet): the app's icon
                                anchors.centerIn: parent
                                visible: !cap.hasContent
                                width: Math.min(96, parent.width * 0.4, parent.height * 0.4); height: width
                                source: root.iconFor(wi.cls)
                                sourceSize: Qt.size(128, 128)
                                asynchronous: true
                            }
                        }
                        Item { id: picMask; anchors.fill: parent; visible: false; layer.enabled: true; Rectangle { anchors.fill: parent; radius: 10; color: "black" } }
                        Rectangle {   // the window's own border
                            visible: root.borderW > 0
                            anchors.fill: parent
                            anchors.margins: -root.borderW
                            radius: 10 + root.borderW
                            color: "transparent"
                            border.width: root.borderW
                            border.color: (wi.hot && !wi.dragging) || wi.addr === root.activeAddr ? root.accent : root.ink(0.25)
                            Behavior on border.color { ColorAnimation { duration: 120 } }
                        }
                        Image {   // the app's icon on the bottom edge, as macOS draws it
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.verticalCenter: parent.bottom
                            width: 52; height: 52
                            opacity: wi.k
                            source: root.iconFor(wi.cls)
                            sourceSize: Qt.size(104, 104)
                            asynchronous: true
                        }
                        Rectangle {   // title, while the pointer is on the window
                            id: pill
                            visible: wi.hot && !wi.dragging && wi.title !== ""
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: parent.bottom; anchors.topMargin: 32
                            width: Math.min(titleText.implicitWidth + 24, Math.max(160, parent.width + 80)); height: 26
                            radius: 13
                            color: "transparent"
                            // where it is over the wallpaper (the window it belongs to moves while Mission Control opens)
                            readonly property point at: (wi.x, wi.y, wi.scale, width, visible) ? mapToItem(wall, 0, 0) : Qt.point(0, 0)
                            LiquidPane {   // Liquid Glass over the wallpaper, like the menus
                                anchors.fill: parent
                                backdrop: pill.visible ? wall : null
                                shaderUrl: root.dock ? root.dock.glassShaderUrl : ""
                                liquid: !!root.dock && root.dock.liquidActive && pill.visible
                                dark: root.dark
                                bx: pill.at.x; by: pill.at.y
                                shadowAmt: 0
                                flatInner: 1
                                rimTint: 1
                                ringW: 0
                                cornerR: pill.radius
                                tint: root.dock ? root.dock.paneTint : 0.42
                                thickness: 12
                                strength: root.dock ? root.dock.glassLiquidEff : 1
                                rim: root.dock ? root.dock.glassRimEff : 0.45
                                grain: root.dock ? root.dock.glassGrain : 0.03
                                blur: root.dock ? root.dock.glassBlurEff + 6 : 11
                                accentTint: root.dock ? root.dock.accentTintVec : Qt.vector4d(0, 0, 0, 0)
                            }
                            MenuBorder {
                                anchors.fill: parent
                                cornerR: pill.radius
                                dark: root.dark
                                tint: root.bar ? root.bar.menuBorderColor : "#8A9AB5"
                            }
                            Text { textFormat: Text.PlainText
                                id: titleText
                                anchors.centerIn: parent
                                width: parent.width - 24
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                text: wi.title
                                color: root.dark ? "white" : "#1D1D1F"
                                font.family: Fonts.forWeight(Font.DemiBold, root.fam); font.pixelSize: 12; font.weight: Font.DemiBold
                            }
                        }

                        HoverHandler { id: hov }
                        TapHandler { onTapped: { if (wi.mini) root.restoreMini(wi.addr); else root.goTo({ addr: wi.addr, ws: wi.ws }); } }
                        DragHandler {
                            id: drag
                            target: null
                            enabled: root.appClass === ""
                            onCentroidChanged: if (active) w.dropWs = w.spaceAt(wi.mapToItem(content, centroid.position.x, centroid.position.y))
                            onActiveChanged: {
                                if (active) return;
                                var ws = w.dropWs;
                                w.dropWs = 0;
                                if (ws > 0 && ws !== wi.ws) { root.sendTo(wi.addr, ws); var mv = w.moved; mv[wi.addr] = true; w.moved = mv; w.build(false); }
                            }
                        }
                    }
                }
            }
        }
    }
}
