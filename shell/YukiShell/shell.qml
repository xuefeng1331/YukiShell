import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland

ShellRoot {
    id: shellRoot
    property var yukiBar: null
    property var yukiDock: null
    property var yukiWidgets: null
    property var clockApp: null
    property var aboutApp: null
    property var missionControl: null
    property var windowBar: null
    property var cursorFinder: null
    property var polkitSheet: null
    property var quickNote: null
    property var hotCorners: null
    property var stageManager: null
    property var forceQuit: null
    FontLoader { id: uiFontLoader; source: Qt.resolvedUrl("assets/fonts/OpenRunde-Regular.otf") }
    FontLoader { id: uiBoldFontLoader; source: Qt.resolvedUrl("assets/fonts/OpenRunde-Semibold.otf") }

    Scope {
        id: sharedHub

        property var monData: []
        property var glassClients: []
        property var wallpaperMap: ({})
        property var wallOwn: ({})   // a monitor's own wallpaper (the picker's Left / Right): { "<OUTPUT>": { still, file } }
        property var winAlphaFile: ({})
        property real kittyBgAlpha: 1
        readonly property var winAlphaMap: {
            var m = {}, cs = glassClients || [], f = winAlphaFile;
            for (var i = 0; i < cs.length; i++) {
                var a = String(cs[i].address).replace(/^0x/, ""), cls = String(cs[i]["class"] || "");
                var bg = (cls === "kitty" || cls.indexOf("dash-") === 0) ? kittyBgAlpha : 1, win = 1;
                var e = f["0x" + a];
                if (e) { if (typeof e.bg === "number") bg = e.bg; if (typeof e.win === "number") win = e.win; }
                if (bg < 0.999 || win < 0.999) m[a] = { bg: bg, win: win };
            }
            return m;
        }
        property string dragHidden: ""   // a window the bar turned into its icon (YukiBar dragHide): out of the glass captures too
        function winAlpha(addr) {
            var a = String(addr).replace(/^0x/, ""), e = winAlphaMap[a];
            if (a === dragHidden) return { bg: 1, win: 0 };
            return e ? e : { bg: 1, win: 1 };
        }
        FileView {
            path: Quickshell.env("XDG_RUNTIME_DIR") + "/yukishell-winalpha.json"
            watchChanges: true
            printErrors: false
            onFileChanged: reload()
            onLoaded: { try { sharedHub.winAlphaFile = JSON.parse(text()) || {}; } catch (e) { } }
            onLoadFailed: sharedHub.winAlphaFile = ({})
        }
        FileView {
            path: Quickshell.env("HOME") + "/.config/kitty/kitty.conf"
            watchChanges: true
            printErrors: false
            onFileChanged: reload()
            onLoaded: {
                var m = /^\s*background_opacity\s+([0-9.]+)/m.exec(text());
                sharedHub.kittyBgAlpha = m ? Math.max(0, Math.min(1, parseFloat(m[1]))) : 1;
            }
        }
        // Ghosts: when a window closes while a window list is on its way, Quickshell puts it back in Hyprland.toplevels (and its
        // desktop's toplevels) and never drops it. It has no .wayland handle then, so ask for that wherever those lists are read
        property var tlNoHandle: ({})
        property int tlGhosts: 0
        function tlGhost(t) {
            var a = t.address;
            if (t.wayland) { if (tlNoHandle[a] !== undefined) delete tlNoHandle[a]; return false; }
            var now = Date.now(), s = tlNoHandle[a];
            if (s === undefined) { tlNoHandle[a] = now; return false; }
            return now - s > 2000 || closingWins[a] === true;
        }
        function tlAnyHandle(ts) {
            for (var i = 0; i < ts.length; i++) if (ts[i].wayland) return true;
            return false;
        }
        readonly property string boldFontFamily: uiBoldFontLoader.status === FontLoader.Ready ? uiBoldFontLoader.name : "Open Runde Semibold"

        property var bar: yukiBar
        readonly property bool desktopFocused: desktopFocus.focused
        property var dock: yukiDock
        readonly property var vis: audioVis
        property var widgets: yukiWidgets
        property var clock: clockApp
        property var about: aboutApp
        property var mission: missionControl
        property var note: quickNote
        property var forceQuit: shellRoot.forceQuit
        property var desktop: desktopIcons
        property var dfocus: desktopFocus
        function openSettings(pane) { yukiDock.openPrefs(pane); }

        // ── minimise / hide, the macOS way ──
        // Super+M and the yellow light park a window on special:minimized, Hide (hide-window) on special:hidden. Plain focus /
        // activate brings one back inside that special workspace opened on top of everything; these put it on this desktop instead.
        function addrOf(a) { return "0x" + String(a).replace(/^0x/, ""); }
        function hyprOf(tl) {
            var ts = Hyprland.toplevels.values;
            for (var i = 0; tl && i < ts.length; i++) if (ts[i].wayland === tl) return ts[i];
            return null;
        }
        function wsNameOf(h) {   // Hyprland 0.57 gives special workspaces no id, so names are what to compare
            if (!h) return "";
            if (h.workspace && h.workspace.name) return String(h.workspace.name);
            var o = h.lastIpcObject;
            return (o && o.workspace && o.workspace.name) ? String(o.workspace.name) : "";
        }
        function tuckedName(h) { var n = wsNameOf(h); return n === "special:minimized" || n === "special:hidden" ? n : ""; }
        function isTucked(tl) { return tuckedName(hyprOf(tl)) !== ""; }
        function tuckedAddr(addr) {
            var ts = Hyprland.toplevels.values, a = addrOf(addr);
            for (var i = 0; i < ts.length; i++) if (addrOf(ts[i].address) === a) return tuckedName(ts[i]);
            return "";
        }
        // focus without warping the pointer into the window (a Dock click keeps the pointer on the Dock, as on a Mac)
        readonly property string noWarpOn: 'local nw = hl.get_config("cursor.no_warps"); hl.config({ cursor = { no_warps = true } }); '
        readonly property string noWarpOff: 'hl.config({ cursor = { no_warps = nw } })'
        // focus + raise a window; a minimised one first comes back to the current desktop, a hidden one to where it was hidden from
        function showWindow(addr) {
            var a = addrOf(addr);
            if (tuckedAddr(a) === "special:hidden") { Quickshell.execDetached([Quickshell.env("HOME") + "/.config/hypr/bin/hide-window", "show", a]); return; }
            var sel = 'window = "address:' + a + '"';
            Quickshell.execDetached(["hyprctl", "eval",
                'local w = hl.get_window("address:' + a + '"); if not w then return end; '
                + 'if w.workspace and w.workspace.name == "special:minimized" then '
                +   'local cur = hl.get_active_workspace(); '
                +   'if cur then hl.dispatch(hl.dsp.window.move({ workspace = tostring(cur.id), follow = false, ' + sel + ' })) end; '
                +   'local sp = hl.get_active_special_workspace(); '
                +   'if sp and sp.name == "special:minimized" then hl.dispatch(hl.dsp.workspace.toggle_special("minimized")) end '
                + 'end; '
                + noWarpOn + 'hl.dispatch(hl.dsp.focus({ ' + sel + ' })); hl.dispatch(hl.dsp.window.bring_to_top()); ' + noWarpOff]);
        }
        // the same for a Wayland toplevel (Dock, menus); false when Hyprland does not know it
        function showToplevel(tl) {
            var h = hyprOf(tl);
            if (!h) return false;
            showWindow(h.address);
            return true;
        }
        // Window → Show Minimized / Hidden Windows: every one of them comes back
        function restoreAll(name) {
            if (name === "hidden") { Quickshell.execDetached([Quickshell.env("HOME") + "/.config/hypr/bin/hide-window", "show"]); return; }
            Quickshell.execDetached(["hyprctl", "eval",
                'local cur = hl.get_active_workspace(); if not cur then return end; '
                + 'for _, w in ipairs(hl.get_windows()) do '
                +   'if w.workspace and w.workspace.name == "special:minimized" then '
                +     'hl.dispatch(hl.dsp.window.move({ workspace = tostring(cur.id), follow = false, window = "address:" .. w.address })) '
                +   'end '
                + 'end; '
                + 'local sp = hl.get_active_special_workspace(); '
                + 'if sp and sp.name == "special:minimized" then hl.dispatch(hl.dsp.workspace.toggle_special("minimized")) end']);
        }

        // Show Desktop: goes to an empty desktop on that screen and, the next time, back to the one before. No window is moved, so
        // tiling, sizes and running games stay as they are
        property var deskBefore: ({})   // screen -> the desktop to go back to
        function showDesktop(screenName) {
            var m = Hyprland.focusedMonitor, ms = Hyprland.monitors.values;
            for (var i = 0; screenName && i < ms.length; i++) if (ms[i].name === screenName) m = ms[i];
            var ws = m ? m.activeWorkspace : null, b = m ? deskBefore[m.name] : undefined;
            if (!ws) return;
            var go = ws.toplevels.values.some(function (t) { return t.wayland; }) ? "emptynm" : b;
            if (go === undefined) return;   // empty already, and nothing to go back to
            var o = {};
            for (var k in deskBefore) o[k] = deskBefore[k];
            if (go === "emptynm") o[m.name] = ws.id > 0 ? String(ws.id) : "name:" + ws.name; else delete o[m.name];
            deskBefore = o;
            Hyprland.dispatch('hl.dsp.focus({ monitor = "' + m.name + '" })');
            Hyprland.dispatch('hl.dsp.focus({ workspace = "' + go + '" })');
        }

        property bool barWantsGeo: false
        property bool dockWantsGeo: false
        property bool winBarWantsGeo: false
        property bool stageWantsGeo: false
        property bool barWantsWallpaper: false
        property bool dockWantsWallpaper: false
        property bool widgetsWantWallpaper: false

        property bool captureQuiet: false
        readonly property bool wantQuiet: !!yukiBar && (yukiBar.recording || yukiBar.recRun || yukiBar.privacy.share.length > 0)
        onWantQuietChanged: { if (wantQuiet) { quietRelease.stop(); captureQuiet = true; } else quietRelease.restart(); }
        Timer { id: quietRelease; interval: 1500; onTriggered: sharedHub.captureQuiet = false }

        readonly property bool windowCapture: yukiDock ? yukiDock.windowCapture : true
        property bool churn: false
        readonly property bool captureHold: churn || !windowCapture || (!!yukiBar && yukiBar.gaming)
        readonly property bool glassHold: churn || (!!yukiBar && yukiBar.gaming)
        property bool captureCut: false
        readonly property bool previewHold: !windowCapture || (!!yukiBar && yukiBar.gaming)
        property var closingWins: ({})
        onCaptureHoldChanged: { if (captureHold) cutDelay.restart(); else { cutDelay.stop(); captureCut = false; } }
        Timer { id: cutDelay; interval: 500; onTriggered: sharedHub.captureCut = true }
        Timer { id: closingForget; interval: 3000; onTriggered: sharedHub.closingWins = ({}) }
        Timer { id: churnRelease; interval: 1200; onTriggered: sharedHub.churn = false }

        // Window copies for the glass are paced by our own frames. Hyprland fills a waiting copy at its next redraw of the screen,
        // changed or not (it keeps no damage per window yet), and our own redraw is one: a still window under open glass, under the
        // bar or by the Dock came back unchanged, the glass redrew, the screen redrew, the next copy came back… as often as the glass
        // asked (30–60 times a second), for nothing. So while the screen is still, a copy is asked for once our last frame is on
        // screen, and only a window that changes (or anything else on screen) fills it; while we draw frames anyway (an animation),
        // copies ride along with them. When such a copy comes back at once, the screen is changing (a video behind the glass):
        // copies then follow every frame for a second, as fast as before, and stillness is waited for again to see if it still is.
        // The glass windows report their frames (noteSwap); a Capture with pace: hub asks on copyNow.
        property real swapAt: 0
        property real copyAt: 0
        property real liveUntil: 0
        property int echo: 0
        property bool probing: false
        signal copyNow()
        readonly property real frameMs: {
            var r = 60;   // the slowest screen: a frame there takes longest to show
            for (var i = 0; i < monData.length; i++) if (monData[i].refreshRate > 1) r = Math.min(r, monData[i].refreshRate);
            return 1000 / r;
        }
        function noteSwap() {
            var n = Date.now();
            swapAt = n;
            quietT.restart();
            if (probing) { probing = false; if (n - copyAt < 4 * frameMs) liveUntil = n + 1000; }
            if (n < liveUntil) { copyAt = n; copyNow(); return; }
            // a copy's new texture passes through the glass's layers (backdrop, crop, blur) over 2 or 3 of our frames, in an order Qt
            // doesn't fix: the 4 frames after a copy are its echo. Frames still coming after them are an animation: copies ride along
            if (echo > 0) echo--;
            else { copyAt = n; echo = 4; copyNow(); }
        }
        // a frame waits up to two refreshes for the screen (one if a page flip is in flight): only then is our last one on it
        function copyOk() { var n = Date.now(); return n < liveUntil || n - swapAt >= 2 * frameMs + 4 || n - copyAt < 2; }
        Timer {
            id: quietT
            interval: Math.ceil(2 * sharedHub.frameMs) + 4
            onTriggered: { sharedHub.copyAt = Date.now(); sharedHub.echo = 4; sharedHub.probing = true; sharedHub.copyNow(); }
        }
        function tlPrune() {
            var ts = Hyprland.toplevels.values, live = {}, k;
            for (var i = 0; i < ts.length; i++) live[ts[i].address] = true;
            for (k in tlState.ready) if (!live[k]) delete tlState.ready[k];
        }

        Timer { id: wpKick; interval: 250; onTriggered: sharedHub.refreshWallpaper() }
        function refreshWallpaper() { if (!wpProc.running) wpProc.running = true; }

        // the main display: Displays → Main display while it is connected, else the first screen. The widgets, the desktop
        // icons, the menus' copies of them and the wallpaper clock live there
        readonly property var mainScreen: {
            var ss = Quickshell.screens, want = dock ? dock.monitorPrimary : "";
            for (var i = 0; i < ss.length; i++) if (ss[i].name === want) return ss[i];
            return ss.length > 0 ? ss[0] : null;
        }
        property bool wallpaperReady: false
        readonly property string firstWallpaperUrl: {
            if (!bar) return "";
            return bar.fileUrl(bar.wallpaperFor(mainScreen ? mainScreen.name : ""));
        }
        Image {
            visible: false
            asynchronous: true
            source: sharedHub.firstWallpaperUrl
            sourceSize.width: sharedHub.mainScreen ? sharedHub.mainScreen.width : 1920
            onStatusChanged: if (status === Image.Ready || status === Image.Error) sharedHub.wallpaperReady = true
        }
        Timer { interval: 2500; running: true; onTriggered: sharedHub.wallpaperReady = true }

        Process {
            id: geoProc
            command: ["sh", "-c", "printf '{\"m\":'; hyprctl -j monitors; printf ',\"c\":'; hyprctl -j clients; printf '}'"]
            stdout: StdioCollector {
                onStreamFinished: {
                    if (text === sharedHub.geoLast) return;
                    sharedHub.geoLast = text;
                    sharedHub.geoHot = true; geoCool.restart();
                    try { var o = JSON.parse(text); sharedHub.monData = o.m; sharedHub.glassClients = o.c; } catch (err) { }
                }
            }
        }
        // Steam games have no StartupWMClass; Steam's desktop entry for one runs steam://rungameid/<id>
        function steamEntry(appId) {
            var m = /^steam_app_(\d+)$/.exec(appId || "");
            if (!m) return null;
            var re = new RegExp("rungameid/" + m[1] + "(\\D|$)"), apps = DesktopEntries.applications.values;
            for (var i = 0; i < apps.length; i++) if (re.test(apps[i].execString || "")) return apps[i];
            return null;
        }
        property bool geoHot: true
        property string lastActive: ""
        property string geoLast: ""
        property string geoClientsLast: ""
        Timer { id: geoCool; interval: 1500; onTriggered: sharedHub.geoHot = false }
        Timer {
            id: geoNudge; interval: 50; repeat: true
            property int pass: 0
            onRunningChanged: if (running) pass = 0
            onTriggered: { if (sharedHub.ipcOk && !sharedHub.ipcBroken) sharedHub.ipcPoll(); if (++pass >= 3) stop(); }
        }
        Connections {
            target: Hyprland
            function onRawEvent(event) {
                if (event.name === "openwindow" || event.name === "closewindow") { sharedHub.churn = true; churnRelease.restart(); }
                if (event.name === "closewindow") {
                    var cw = {}, a = String(event.data).replace(/^0x/, "");
                    for (var k in sharedHub.closingWins) cw[k] = true;
                    cw[a] = true;
                    sharedHub.closingWins = cw;
                    closingForget.restart();
                }
                var en = event.name;
                if (en === "windowtitle" || en === "windowtitlev2" || en === "activewindow") return;
                if (en === "screencast" || en === "screencastv2") return;
                if (en === "workspace" || en === "workspacev2" || en === "focusedmon" || en === "focusedmonv2" || en === "activespecial" || en === "activespecialv2"
                    || en === "moveworkspace" || en === "moveworkspacev2" || en === "movewindow" || en === "movewindowv2" || en === "fullscreen"
                    || en === "changefloatingmode" || en === "openwindow" || en === "closewindow") {
                    try { Hyprland.refreshMonitors(); Hyprland.refreshToplevels(); } catch (err) { }
                    if (en.indexOf("workspace") >= 0 || en.indexOf("focusedmon") === 0) wpKick.restart();
                }
                if (en === "activewindowv2") { if (event.data === sharedHub.lastActive) return; sharedHub.lastActive = event.data; }
                if (en === "workspace" || en === "workspacev2" || en === "focusedmon" || en === "focusedmonv2" || en === "activewindowv2"
                    || en === "activespecial" || en === "activespecialv2" || en === "createworkspace" || en === "createworkspacev2"
                    || en === "destroyworkspace" || en === "destroyworkspacev2" || en === "activelayout" || en === "submap" || en === "urgent") geoNudge.restart();
                else { sharedHub.geoHot = true; geoCool.restart(); }
                tlDebounce.restart();
            }
        }

        property int tlTick: 0
        property var tlState: ({ ready: {}, last: 0, next: 0 })
        Timer { id: tlYoung; onTriggered: { sharedHub.tlState.next = 0; sharedHub.tlTick++; } }
        Timer { id: tlDebounce; interval: 120; onTriggered: { sharedHub.tlPrune(); sharedHub.tlSeed(); sharedHub.tlTick++; } }
        function tlArm() {
            var st = tlState, d = st.next - Date.now();
            tlYoung.interval = Math.max(10, d) + 15;
            tlYoung.restart();
        }
        function tlSeed() {
            var ts = Hyprland.toplevels.values, st = tlState, now = Date.now();
            for (var i = 0; i < ts.length; i++) {
                var a = ts[i].address;
                if (st.ready[a] === undefined) { st.ready[a] = Math.max(now + 200, st.last + 110); st.last = st.ready[a]; }
            }
        }
        function tlFor(addr) {
            var a = String(addr).replace(/^0x/, "");
            var ts = Hyprland.toplevels.values;
            for (var i = 0; i < ts.length; i++) {
                if (ts[i].address !== a) continue;
                var st = tlState, now = Date.now();
                if (st.ready[a] === undefined) {
                    st.ready[a] = Math.max(now + 200, st.last + 110);
                    st.last = st.ready[a];
                }
                if (st.ready[a] > now) {
                    if (st.next === 0 || st.ready[a] < st.next) { st.next = st.ready[a]; Qt.callLater(tlArm); }
                    return null;
                }
                return ts[i].wayland;
            }
            return null;
        }
        Timer {
            interval: sharedHub.geoHot ? 90 : 250
            repeat: true
            running: (sharedHub.barWantsGeo || sharedHub.dockWantsGeo || sharedHub.winBarWantsGeo || sharedHub.stageWantsGeo) && !sharedHub.ipcOk
            triggeredOnStart: true
            onTriggered: if (!geoProc.running) geoProc.running = true
        }

        property bool ipcOk: false
        property bool ipcBroken: false
        property int monTick: 0
        function ipcPoll() {
            var ts, ms, i, o, m, cl = [], mo = [], raw = 0, gh = 0, mapped;
            try {
                ts = Hyprland.toplevels.values;
                ms = Hyprland.monitors.values;
                mapped = tlAnyHandle(ts) || ToplevelManager.toplevels.values.length === 0;   // no window at all: only ghosts are left
                for (i = 0; i < ts.length; i++) {
                    o = ts[i].lastIpcObject;
                    if (!(o && o.address !== undefined)) continue;
                    raw++;
                    if (mapped && tlGhost(ts[i])) { gh++; continue; }
                    cl.push(o);
                }
                if (gh !== tlGhosts) { tlGhosts = gh; console.log("[yukishell] " + gh + " ghost window(s) in Quickshell's Hyprland list are hidden"); }
                for (i = 0; i < ms.length; i++) { m = ms[i].lastIpcObject; if (m && m.name !== undefined) mo.push(m); }
                Hyprland.refreshToplevels();
                // monitors change on workspace / monitor events, which refresh them at once (onRawEvent): every 6th tick is plenty
                if ((++monTick % 6) === 0) Hyprland.refreshMonitors();
            } catch (err) { ipcBroken = true; ipcOk = false; return; }
            if (mo.length === 0 || (ts.length > 0 && raw === 0)) { ipcOk = false; return; }
            ipcOk = true;
            tlSeed();
            // plain string keys, no JSON.stringify of nested arrays: this runs up to 60 times a second
            var gKey = "", key = "", j, c, at, sz;
            for (j = 0; j < cl.length; j++) {
                c = cl[j]; at = c.at; sz = c.size;
                gKey += c.address + "," + (at ? at[0] + "," + at[1] : "") + "," + (sz ? sz[0] + "," + sz[1] : "") + ","
                      + (c.workspace ? (c.workspace.name || c.workspace.id) : 0) + "," + c.monitor + "," + (c.floating ? 1 : 0) + ","
                      + c.fullscreen + "," + (c.mapped ? 1 : 0) + (c.hidden ? 1 : 0) + ";";
            }
            for (j = 0; j < mo.length; j++) {
                m = mo[j];
                key += m.name + "," + m.x + "," + m.y + "," + m.width + "," + m.height + "," + m.scale + ","
                     + (m.activeWorkspace ? m.activeWorkspace.name : "") + "," + (m.specialWorkspace ? m.specialWorkspace.name : "") + ";";   // names: 0.57 sends no id for special workspaces
            }
            key += "|" + gKey;
            if (key === geoLast) return;
            geoLast = key;
            if (gKey !== geoClientsLast) { geoClientsLast = gKey; geoHot = true; geoCool.restart(); }
            monData = mo;
            glassClients = cl;
        }
        function kickGeo() {
            geoLast = ""; geoHot = true; geoCool.restart(); tlDebounce.restart();
            kickPass = 0; kickT.restart();
        }
        property int kickPass: 0
        Timer {
            id: kickT; interval: 120; repeat: true
            onTriggered: {
                sharedHub.kickPass++;
                if (sharedHub.ipcOk && !sharedHub.ipcBroken) sharedHub.ipcPoll();
                else { try { Hyprland.refreshMonitors(); Hyprland.refreshToplevels(); } catch (err) { } if (!geoProc.running) geoProc.running = true; }
                if (sharedHub.kickPass >= 6) kickT.stop();
            }
        }
        Timer {
            interval: sharedHub.geoHot ? 16 : 400
            repeat: true
            running: (sharedHub.barWantsGeo || sharedHub.dockWantsGeo || sharedHub.winBarWantsGeo || sharedHub.stageWantsGeo) && !sharedHub.ipcBroken
            triggeredOnStart: true
            onTriggered: sharedHub.ipcPoll()
        }

        Process {
            id: wpProc
            command: ["sh", "-c",
                ""
                + "out=\"\"\n"
                + "st=\"${XDG_STATE_HOME:-$HOME/.local/state}/noctalia\"; ns=\"${NOCTALIA_STATE_HOME:-/nonexistent}\"\n"
                + "for f in \"$ns/settings.toml\" \"$st/settings.toml\" \"$HOME/.config/noctalia/settings.toml\" \"$HOME/.config/noctalia/config.toml\"; do\n"
                + "  [ -f \"$f\" ] || continue\n"
                + "  out=\"$out$(awk '\n"
                + "    /^[ \\t]*\\[\\[/ { sec = \"\"; next }\n"
                + "    /^[ \\t]*\\[/ { sec = $0; gsub(/[\\[\\] \\t\"]/, \"\", sec); next }\n"
                + "    sec ~ /^wallpaper\\.(default|last|monitors\\..+)$/ && /^[ \\t]*path[ \\t]*=/ {\n"
                + "      v = $0; sub(/^[^=]*=[ \\t]*\"/, \"\", v); sub(/\".*$/, \"\", v); print sec \"\\t\" v\n"
                + "    }' \"$f\")\n"
                + "\"\n"
                + "done\n"
                + "if [ -z \"$(printf %s \"$out\" | tr -d ' \\t\\n')\" ]; then\n"
                + "  p=$(swww query 2>/dev/null | sed -n 's/.*image: //p' | head -n1)\n"
                + "  [ -z \"$p\" ] && p=$(awww query 2>/dev/null | sed -n 's/.*image: //p' | head -n1)\n"
                + "  [ -z \"$p\" ] && p=$(hyprctl hyprpaper listactive 2>/dev/null | head -n1 | sed 's/.*= //')\n"
                + "  if [ -z \"$p\" ]; then f=\"$HOME/.config/hypr/hyprpaper.conf\"\n"
                + "    [ -f \"$f\" ] && p=$(grep -E '^[[:space:]]*(path|wallpaper)[[:space:]]*=' \"$f\" | head -n1 | sed -E 's/^[^=]*=[[:space:]]*//; s/^[^,\\/]*,//')\n"
                + "  fi\n"
                + "  p=$(printf %s \"$p\" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//')\n"
                + "  case \"$p\" in /*) ;; *) p=\"\" ;; esac\n"
                + "  [ -n \"$p\" ] && out=\"wallpaper.default$(printf '\\t')$p\"\n"
                + "fi\n"
                + "printf '%s' \"$out\"\n"
            ]
            stdout: StdioCollector {
                onStreamFinished: {
                    var m = {}, lines = text.split("\n");
                    for (var i = 0; i < lines.length; i++) {
                        var k = lines[i].indexOf("\t");
                        if (k <= 0) continue;
                        var key = lines[i].substring(0, k).trim(), val = lines[i].substring(k + 1).trim();
                        if (val !== "" && m[key] === undefined) m[key] = val;
                    }
                    if (JSON.stringify(m) !== JSON.stringify(sharedHub.wallpaperMap)) sharedHub.wallpaperMap = m;
                }
            }
        }

        Timer {
            interval: 4000
            repeat: true
            running: sharedHub.barWantsWallpaper || sharedHub.dockWantsWallpaper || sharedHub.widgetsWantWallpaper
            onTriggered: sharedHub.refreshWallpaper()
        }
    }

    AudioVis { id: audioVis }
    DesktopFocus { id: desktopFocus; enabled: sharedHub.bar ? sharedHub.bar.cursorFollowFocus !== false : true }
    // the files on the desktop; declared before the widgets are made, so its layer stays under theirs
    Desktop { id: desktopIcons; hub: sharedHub }

    function makePart(name, props) {
        var urls = ["file://" + String(Quickshell.shellDir).replace(/\/$/, "") + "/" + name + ".qml", Qt.resolvedUrl(name + ".qml")];
        var err = "";
        for (var i = 0; i < urls.length; i++) {
            var c = Qt.createComponent(urls[i], Component.PreferSynchronous);
            if (c.status === Component.Ready) {
                var o = c.createObject(shellRoot, props);
                if (o) return o;
            }
            console.warn("[startup] could not load", urls[i], c.status === Component.Error ? c.errorString() : "");
            if (c.status === Component.Error) err = c.errorString().replace(/^(file:\/\/\S*\/|qs:@\/qs\/)/gm, "").trim();
        }
        partErrors.push(err || name + ".qml didn't load");
        return null;
    }
    // settings from older versions move into ~/.config/hypr-yukishell/ before any part reads them. yuki-start does it too, but a
    // git pull reloads this file with the shell running, and the parts would otherwise write fresh defaults at the new place first
    Process {
        id: moveConfig
        command: ["sh", String(Quickshell.shellDir).replace(/\/$/, "") + "/../bin/yuki-move-config"]
        onExited: shellRoot.makeParts()
    }
    Component.onCompleted: moveConfig.running = true
    // Quickshell's stock reload popup, swapped for the bar's own notice. A good reload signals before the new bar exists (it is
    // made once yuki-move-config is done), so the notice waits for it; a failed one signals in the old shell, bar and all
    property var reloadState: null
    function reloadNotice(ok, err) { Quickshell.inhibitReloadPopup(); reloadState = { ok: ok, err: err }; if (yukiBar) yukiBar.reloadNotice(ok, err, false); }
    // a part with an error leaves Quickshell's reload "successful" with that part missing, so the notice names it
    property var partErrors: []
    Connections {
        target: Quickshell
        function onReloadCompleted() { shellRoot.reloadNotice(true, ""); }
        function onReloadFailed(errorString) { shellRoot.reloadNotice(false, String(errorString).trim()); }
    }
    function makeParts() {
        if (yukiBar) return;
        yukiBar = makePart("YukiBar", { hub: sharedHub });
        yukiDock = makePart("YukiDock", { hub: sharedHub, bar: yukiBar });
        yukiWidgets = makePart("YukiWidgets", { hub: sharedHub });
        clockApp = makePart("ClockApp", { hub: sharedHub });
        aboutApp = makePart("AboutApp", { hub: sharedHub });
        missionControl = makePart("MissionControl", { hub: sharedHub });
        windowBar = makePart("WindowBar", { hub: sharedHub });
        cursorFinder = makePart("CursorFinder", { hub: sharedHub });
        polkitSheet = makePart("Polkit", { hub: sharedHub });
        quickNote = makePart("QuickNote", { hub: sharedHub });
        hotCorners = makePart("HotCorners", { hub: sharedHub });
        stageManager = makePart("StageManager", { hub: sharedHub });
        forceQuit = makePart("ForceQuit", { hub: sharedHub });
        if (reloadState && yukiBar) yukiBar.reloadNotice(partErrors.length === 0, partErrors.join("\n"), true);
    }

    IpcHandler {
        target: "settings"
        function open(): void { yukiDock.openPrefs("general"); }
        function toggle(): void { yukiDock.togglePrefs("general"); }
        function pane(id: string): void { yukiDock.openPrefs(id); }
        function shot(path: string): void { yukiDock.shotPrefs(path); }
    }
    // qs -c YukiShell ipc call windows raise <address> | restore minimized | restore hidden   (not "show": qs's own `ipc show`)
    IpcHandler {
        target: "windows"
        function raise(addr: string): void { sharedHub.showWindow(addr); }
        function desktop(): void { sharedHub.showDesktop(""); }
        function restore(name: string): void { sharedHub.restoreAll(name === "hidden" ? "hidden" : "minimized"); }
    }
    IpcHandler {
        target: "clock"
        function open(): void { clockApp.open(); }
        function tab(name: string): void { clockApp.open(name); }
        function stop(): void { clockApp.stopRing(); }
        function snooze(): void { clockApp.snooze(); }
    }
    IpcHandler {
        target: "tile"
        // fill, center, left, right, top, bottom, topleft, topright, bottomleft, bottomright, restore
        function to(kind: string): void { if (yukiBar) yukiBar.tile(kind); }
        function window(kind: string, address: string): void { if (yukiBar) yukiBar.tile(kind, address); }
    }
    IpcHandler {
        target: "missioncontrol"
        function toggle(): void { if (missionControl) missionControl.toggle(); }
        function close(): void { if (missionControl) missionControl.close(); }
        function app(cls: string): void { if (missionControl) missionControl.showApp(cls); }
        function appActive(): void { if (missionControl) missionControl.showActiveApp(); }
    }
    IpcHandler {
        target: "stagemanager"
        function toggle(): void { if (yukiBar) yukiBar.stageManager = !yukiBar.stageManager; }
    }
    IpcHandler {
        target: "quicknote"
        function toggle(): void { if (quickNote) quickNote.toggle(); }
        function open(): void { if (quickNote) quickNote.open(); }
        function close(): void { if (quickNote) quickNote.close(); }
    }
    IpcHandler {
        target: "about"
        function open(): void { aboutApp.open(); }
        function close(): void { aboutApp.close(); }
        function toggle(): void { aboutApp.toggle(); }
    }
    IpcHandler {
        target: "airpods"
        function toggle(): void { yukiBar.podsPopRequest(); }
    }
    IpcHandler {
        target: "notifications"
        function open(): void { yukiBar.notifPopRequest(true); }
        function close(): void { yukiBar.notifPopRequest(false); }
        function clear(): void { yukiBar.notifClearAnimated(); }
        function dismiss(id: int): void { yukiBar.notifDelete(id); }
    }
    IpcHandler {
        target: "gaming"
        function toggle(): void { yukiBar.gamingMode = !yukiBar.gaming; }
        function on(): void { yukiBar.gamingMode = true; }
        function off(): void { yukiBar.gamingMode = false; yukiBar.gamingAutoActive = false; }
    }
    IpcHandler {
        target: "glass"
        function captures(on: bool): void { yukiDock.windowCapture = on; }
    }
}
