// Desktop — the files, folders and apps sitting on your desktop, exactly as macOS shows them.
//
// Everything in the XDG Desktop directory appears here. Click to select (Ctrl / Shift-click adds, drag on empty desktop for a
// selection rectangle), drag to move one or many icons (positions live in ~/.config/hypr-yukishell/yukishell/desktop.json), double-click to open,
// drop one icon onto another to make a folder, drop onto a folder to move into it, right-click for the menu.
// Any folder can be linked onto the desktop (right-click → Add Folder to Desktop…), and folders can be given a colour.
//
// All pointer handling is in ONE MouseArea per screen that hit-tests the icon grid; DesktopIcon.qml only draws.
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "I18n.js" as I18n
import "Fonts.js" as Fonts
import "ColorUtil.js" as ColorUtil
import "EmojiData.js" as EmojiData

Scope {
    id: root
    property var hub: null
    readonly property var dock: hub ? hub.dock : null
    readonly property string mainName: { var m = hub && hub.mainScreen ? hub.mainScreen : (Quickshell.screens.length > 0 ? Quickshell.screens[0] : null); return m ? m.name : ""; }
    readonly property var bar: hub ? hub.bar : null
    readonly property string fam: dock ? dock.fontFamily : "Open Runde"
    readonly property color accent: dock ? dock.accent : "#0A84FF"
    readonly property color onAccent: ColorUtil.ink(accent)
    readonly property bool darkMode: dock ? dock.darkMode : true
    readonly property int iconSize: dock ? Math.max(32, Math.min(128, Math.round(dock.desktopIconSize || 48))) : 48
    readonly property string home: Quickshell.env("HOME")
    property string xdgDesktop: ""
    readonly property string dir: xdgDesktop !== "" ? xdgDesktop : home + "/Desktop"

    readonly property bool enabled: dock ? dock.desktopIcons : true
    readonly property var df: hub ? hub.dfocus : null     // DesktopFocus: told when the pointer / keyboard is on the desktop

    onXdgDesktopChanged: if (enabled) scan()
    property var items: []                  // { name, path, isDir, isApp, kind }
    property var places: ({})               // "screen::name" → { x, y }

    // ── selection (path → true) ──
    property var selection: ({})
    readonly property int selectionCount: Object.keys(selection).length
    function keepUnreadable(p) { Quickshell.execDetached(["sh", "-c", "[ -s \"$1\" ] && cp -f -- \"$1\" \"$1.unreadable\" && for i in 1 2 3 4 5 6 7 8 9 10; do notify-send -a yukibar 'Settings could not be read' \"Kept as $1.unreadable. Using the defaults until it is fixed.\" && break; sleep 1; done", "sh", p]); }   // a typo in a hand edit: keep the file before the next save writes over it
    function isSelected(path) { return selection[path] === true; }
    function selectOnly(path) { var m = {}; m[path] = true; selection = m; }
    function clearSelection() { if (selectionCount > 0) selection = ({}); }
    function toggleSelect(path) {
        var m = {}; for (var k in selection) m[k] = true;
        if (m[path]) delete m[path]; else m[path] = true;
        selection = m;
    }
    function selectedItems() {
        var out = [];
        for (var i = 0; i < items.length; i++) if (selection[items[i].path] === true) out.push(items[i]);
        return out;
    }
    // forget selected things that are gone after a rescan
    onItemsChanged: {
        if (selectionCount === 0) return;
        var alive = {}, m = {}, changed = false;
        for (var i = 0; i < items.length; i++) alive[items[i].path] = true;
        for (var k in selection) { if (alive[k]) m[k] = true; else changed = true; }
        if (changed) selection = m;
    }

    // One grid for the icons and the widgets, like a phone's home screen: each widget cell holds 2 x 2 icons (one when the icons are
    // too big for that), so icons line up with the widgets' edges and a widget simply takes the icon places it covers.
    readonly property var wgrid: hub && hub.widgets ? hub.widgets : null
    readonly property int basePitchX: wgrid ? wgrid.gridCell + wgrid.gridGapX : 186
    readonly property int basePitchY: wgrid ? wgrid.gridCell + wgrid.gridGapY : 182
    readonly property int perCell: (iconSize + 32 <= basePitchX / 2 && iconSize + 38 <= basePitchY / 2) ? 2 : 1
    readonly property int cellW: Math.floor(basePitchX / perCell)
    readonly property int cellH: Math.floor(basePitchY / perCell)
    readonly property int labelLines: cellH - iconSize - 15 >= 28 ? 2 : 1   // under the highlight box (icon + 12) and a 3 px gap, 14 px a line

    // is the widgets host in edit mode? Then it must receive the pointer, not us.
    readonly property bool widgetsEditing: hub && hub.widgets ? hub.widgets.editing : false
    // cut out of the desktop's own click area: the widgets that take clicks live in the widgets window
    component WidgetHole: Region {
        property string on: ""
        property int i: 0
        readonly property var r: root.hub && root.hub.widgets && root.isMainScreen(on) ? root.hub.widgets.clickRect(i) : [0, 0, 0, 0]
        x: r[0]; y: r[1]; width: r[2]; height: r[3]
        intersection: Intersection.Subtract
    }

    Process {
        running: true
        command: ["sh", "-c", "if command -v xdg-user-dir >/dev/null 2>&1; then xdg-user-dir DESKTOP; else printf '%s/Desktop' \"$HOME\"; fi"]
        stdout: StdioCollector { onStreamFinished: if (text.trim() !== "") root.xdgDesktop = text.trim() }
    }

    function positionKey(screenName, name) { return screenName + "::" + name; }
    function rectanglesOverlap(x, y, width, height, r, gap) {
        var g = gap || 0;
        return x < r.x + r.width + g && x + width + g > r.x
            && y < r.y + r.height + g && y + height + g > r.y;
    }
    function widgetRects(screenName) {
        var w = hub ? hub.widgets : null, screens = Quickshell.screens, out = [];
        // the widgets live on the main display; other monitors have no widget footprint to reserve
        if (!w || !w.model || !isMainScreen(screenName)) return out;
        // a widget being dragged or resized counts where it will land, so the icons make room while it moves
        var gh = w.dragGhost;
        for (var i = 0; i < w.model.count; i++) {
            var m = w.model.get(i), g = gh && gh.id === m.wid ? gh : null, d = w.dims(g ? g.span : m.wspan);
            out.push({ x: g ? g.x : m.wx, y: g ? g.y : m.wy, width: d[0], height: d[1] });
        }
        return out;
    }
    // the Dock's footprint on a screen (null when it is off or on another monitor), and the strip the top bar takes
    function dockRect(screenName, screenW, screenH) {
        var d = dock;
        if (!d || !d.dockEnabled || (d.monitor && d.monitor !== "" && d.monitor !== screenName)) return null;
        var dw = Math.min(screenW, Math.max(440, d.bgWidth || 540));
        var dh = Math.max(76, d.bgHeight || 88);
        return { x: (screenW - dw) / 2, y: screenH - dh - 10, width: dw, height: dh + 10 };
    }
    function barBottom() { return (bar && bar.barEnabled) ? bar.barH : 0; }
    // the free band between the top bar and the Dock, where menus and sheets belong
    function freeBottom(screenName, screenW, screenH, x0, x1) {
        var r = dockRect(screenName, screenW, screenH);
        return (r && x0 < r.x + r.width && x1 > r.x) ? r.y : screenH;
    }
    // things a menu / sheet must not hide behind: the widgets (own window) and the Dock (own layer)
    function blockers(screenName, screenW, screenH) {
        var out = [], wr = widgetRects(screenName);
        for (var i = 0; i < wr.length; i++) out.push({ x: wr[i].x - 6, y: wr[i].y - 6, width: wr[i].width + 12, height: wr[i].height + 12 });
        var d = dockRect(screenName, screenW, screenH);
        if (d) out.push({ x: d.x - 6, y: d.y - 6, width: d.width + 12, height: d.height + 12 });
        return out;
    }
    // the free spot for a w x h box nearest to (px, py): inside the screen, under the top bar, off the widgets and the Dock
    function placeNear(w, h, px, py, screenName, screenW, screenH) {
        var bl = blockers(screenName, screenW, screenH);
        var x0 = 8, x1 = Math.max(8, screenW - w - 8), y0 = barBottom() + 8, y1 = Math.max(y0, screenH - 8 - h);
        function overlapArea(x, y) {
            var a = 0;
            for (var i = 0; i < bl.length; i++) {
                var ox = Math.min(x + w, bl[i].x + bl[i].width) - Math.max(x, bl[i].x);
                var oy = Math.min(y + h, bl[i].y + bl[i].height) - Math.max(y, bl[i].y);
                if (ox > 0 && oy > 0) a += ox * oy;
            }
            return a;
        }
        function score(x, y) { return overlapArea(x, y) * 1000 + (x - px) * (x - px) + (y - py) * (y - py); }
        var bx = Math.max(x0, Math.min(x1, px)), by = Math.max(y0, Math.min(y1, py)), best = score(bx, by);
        if (overlapArea(bx, by) > 0 || bx !== px || by !== py) {
            for (var x = x0; x <= x1; x += 24)
                for (var y = y0; y <= y1; y += 24) {
                    var sc = score(x, y);
                    if (sc < best) { best = sc; bx = x; by = y; }
                }
        }
        return { x: bx, y: by, score: best };
    }
    function collidesWithDock(x, y, screenName, screenW, screenH) {
        var r = dockRect(screenName, screenW, screenH);
        return !!r && rectanglesOverlap(x, y, cellW, cellH, r, 4);
    }
    // the icon places of a screen that no widget and no Dock covers; x/y is where the icon item goes, key names the place
    function gridCells(screenName, screenW, screenH) {
        var g = wgrid ? wgrid.gridInfo(screenW, screenH) : null, cells = [];
        if (!g) return cells;   // shortcut: no icons until the widgets host is up (made right after the desktop); add a fallback grid if it can ever fail to load
        var k = perCell, h1 = wgrid.dims("1x1")[1], wr = widgetRects(screenName);
        // a widget cell split into k places with the same gap between them as between widget cells
        var sw = (k * g.cellW - (k - 1) * g.pitchX) / k, sh = (k * h1 - (k - 1) * g.pitchY) / k;
        // rightmost column first, top to bottom, like the macOS desktop
        for (var col = g.cols * k - 1; col >= 0; col--)
            for (var row = 0; row < g.rows * k; row++) {
                var sx = g.left + col * g.pitchX / k, sy = g.top + row * g.pitchY / k, hit = false;
                for (var i = 0; i < wr.length && !hit; i++) hit = rectanglesOverlap(sx, sy, sw, sh, wr[i], 0);
                var x = Math.round(sx + sw / 2 - cellW / 2), y = Math.round(sy + sh / 2 - (iconSize + 15 + 14 * labelLines) / 2);
                if (!hit && !collidesWithDock(x, y, screenName, screenW, screenH)) cells.push({ key: col + ":" + row, x: x, y: y });
            }
        return cells;
    }
    // as on a Mac, the icons live on the main display only (the one with the widgets); the others show just the wallpaper
    function isMainScreen(screenName) { return screenName !== "" && screenName === mainName; }
    function computeLayout(screenName, screenW, screenH) {
        if (!isMainScreen(screenName)) return ({});
        var cells = gridCells(screenName, screenW, screenH), result = ({}), taken = ({});
        for (var i = 0; i < items.length; i++) {
            var name = items[i].name, wanted = places[positionKey(screenName, name)];
            // the main display is off or unplugged and another screen stands in: keep its layout instead of scrambling the icons
            if (!wanted && dock && dock.monitorPrimary && screenName !== dock.monitorPrimary) wanted = places[positionKey(dock.monitorPrimary, name)];
            if (!wanted) wanted = places[name];
            var best = null, bestDistance = Infinity;
            for (var j = 0; j < cells.length; j++) {
                var c = cells[j];
                if (taken[c.key]) continue;
                if (!wanted) { best = c; break; }
                var wantedX = Number(wanted.x) < 0 ? screenW + Number(wanted.x) : Number(wanted.x);
                var dx = c.x - wantedX, dy = c.y - Number(wanted.y), dist = dx * dx + dy * dy;
                if (dist < bestDistance) { bestDistance = dist; best = c; }
            }
            result[name] = best;
            if (best) taken[best.key] = true;
        }
        return result;
    }
    function nearestFreePlace(name, screenName, x, y, screenW, screenH, layout) {
        var cells = gridCells(screenName, screenW, screenH), taken = ({}), best = null, bestDistance = Infinity;
        for (var key in layout) if (key !== name && layout[key]) taken[layout[key].key] = true;
        for (var i = 0; i < cells.length; i++) {
            var c = cells[i];
            if (taken[c.key]) continue;
            var dx = c.x - x, dy = c.y - y, dist = dx * dx + dy * dy;
            if (dist < bestDistance) { bestDistance = dist; best = c; }
        }
        return best;
    }

    function pointOverWidget(x, y, screenName) {
        var rects = widgetRects(screenName);
        for (var i = 0; i < rects.length; i++)
            if (x >= rects[i].x && x <= rects[i].x + rects[i].width && y >= rects[i].y && y <= rects[i].y + rects[i].height) return true;
        return false;
    }

    // ── folder colours ──
    // path → colour name. The coloured folders come from the icon pack (folder_color_<name>); where the pack has none, SVGs written once
    // into ~/.cache/yukishell/desktop-folders are the fallback.
    property var folderColors: ({})
    readonly property var folderPalette: ({
        blue:   ["#8FD0F7", "#5BB4EE", "#74C4F5", "#3C9FE4"],
        red:    ["#FF9F98", "#F2625A", "#FF8179", "#E5483F"],
        orange: ["#FFC980", "#FF9F43", "#FFB45F", "#F5821F"],
        yellow: ["#FFE88F", "#F7C948", "#FFDC66", "#EDB11A"],
        green:  ["#A8EAA3", "#5CCB6B", "#8EDF91", "#34B34A"],
        purple: ["#D5AEF7", "#A66BE0", "#C493F2", "#8E4CD1"],
        pink:   ["#FFB5D3", "#F76FA3", "#FF95C0", "#EA4B88"],
        gray:   ["#CDD1D7", "#9AA0A8", "#BABFC6", "#7E848C"]
    })
    // the dots of the menu's colour row: "none" = the normal theme folder
    readonly property var folderSwatches: [
        { name: "none", color: "#8E8E93" }, { name: "red", color: "#F2625A" }, { name: "orange", color: "#FF9F43" },
        { name: "yellow", color: "#F7C948" }, { name: "green", color: "#5CCB6B" }, { name: "blue", color: "#4DA8EC" },
        { name: "purple", color: "#A66BE0" }, { name: "pink", color: "#F76FA3" }, { name: "gray", color: "#9AA0A8" }
    ]
    readonly property string folderDir: home + "/.cache/yukishell/desktop-folders"
    property bool folderIconsReady: false
    function folderSvg(c) {
        return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 128 128"><defs>'
            + '<linearGradient id="back" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="' + c[0] + '"/><stop offset="1" stop-color="' + c[1] + '"/></linearGradient>'
            + '<linearGradient id="front" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="' + c[2] + '"/><stop offset="1" stop-color="' + c[3] + '"/></linearGradient></defs>'
            + '<path d="M10 36c0-5 4-9 9-9h30l11 11h58c5 0 9 4 9 9v12H10z" fill="url(#back)"/>'
            + '<path d="M10 46h108c5 0 9 4 9 9v45c0 5-4 9-9 9H19c-5 0-9-4-9-9z" fill="url(#front)"/>'
            + '<path d="M10 46h108c5 0 9 4 9 9v4H10z" fill="#ffffff" opacity="0.18"/></svg>';
    }
    function folderGenCommand() {
        var cmd = ["sh", "-c", "d=\"$1\"; shift; mkdir -p \"$d\"; while [ $# -ge 2 ]; do printf '%s' \"$2\" > \"$d/$1.svg\"; shift 2; done", "sh", folderDir];
        for (var n in folderPalette) { cmd.push(n); cmd.push(folderSvg(folderPalette[n])); }
        return cmd;
    }
    Process {
        running: true
        command: root.folderGenCommand()
        onExited: root.folderIconsReady = true
    }
    FileView {
        id: colorFile
        path: root.home + "/.config/hypr-yukishell/yukishell/desktop-colors.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { root.folderColors = JSON.parse(text()); } catch (e) { root.folderColors = ({}); root.keepUnreadable(path); } }
    }
    // ── folder glyphs (the symbol on a folder: code, music, games, ...) ──
    // The icon pack ships folder_color_<colour>_<glyph>.svg. path → glyph name, kept in ~/.config/hypr-yukishell/yukishell/desktop-glyphs.json.
    property var folderGlyphs: ({})
    property var glyphList: ["code", "desktop", "documents", "downloads", "games", "github", "music", "pictures", "projects", "public", "steam", "templates", "videos"]
    FileView {
        id: glyphFile
        path: root.home + "/.config/hypr-yukishell/yukishell/desktop-glyphs.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { root.folderGlyphs = JSON.parse(text()); } catch (e) { root.folderGlyphs = ({}); root.keepUnreadable(path); } }
    }
    function setFolderGlyph(paths, name) {
        setFolderPic(paths, "");
        var m = {}; for (var k in folderGlyphs) m[k] = folderGlyphs[k];
        for (var i = 0; i < paths.length; i++) { if (name === "") delete m[paths[i]]; else m[paths[i]] = name; }
        folderGlyphs = m;
        Quickshell.execDetached(["sh", "-c", "mkdir -p \"$HOME/.config/hypr-yukishell/yukishell\" && printf '%s' \"$1\" > \"$HOME/.config/hypr-yukishell/yukishell/desktop-glyphs.json\"", "sh", JSON.stringify(m)]);
    }
    // ── folder emoji (any emoji drawn on a folder), kept in ~/.config/hypr-yukishell/yukishell/desktop-emojis.json ──
    property var folderEmoji: ({})
    FileView {
        id: emojiFile
        path: root.home + "/.config/hypr-yukishell/yukishell/desktop-emojis.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { root.folderEmoji = JSON.parse(text()); } catch (e) { root.folderEmoji = ({}); root.keepUnreadable(path); } }
    }
    // the first emoji of a text (a pasted sentence would not fit on a folder): one symbol with its variation selector / skin tone / keycap
    // mark, a flag (two regional indicators) or a whole ZWJ sequence (family, profession, ...)
    function firstEmoji(text) {
        var t = String(text || "").replace(/[\r\n]+/g, " ").trim();
        if (t === "") return "";
        var cps = Array.from(t), e = cps[0], i = 1;
        function cpOf(c) { return c.codePointAt(0); }
        function isRI(c) { var n = cpOf(c); return n >= 0x1F1E6 && n <= 0x1F1FF; }
        if (isRI(e) && cps.length > 1 && isRI(cps[1])) { e += cps[1]; i = 2; }
        while (i < cps.length && i < 14) {
            var n = cpOf(cps[i]);
            if (n === 0xFE0F || n === 0x20E3 || (n >= 0x1F3FB && n <= 0x1F3FF)) { e += cps[i]; i++; }
            else if (n === 0x200D && i + 1 < cps.length) { e += cps[i] + cps[i + 1]; i += 2; }
            else break;
        }
        return e;
    }
    function setFolderEmoji(paths, emoji) {
        if (emoji !== "") setFolderPic(paths, "");
        var m = {}; for (var k in folderEmoji) m[k] = folderEmoji[k];
        for (var i = 0; i < paths.length; i++) { if (emoji === "") delete m[paths[i]]; else m[paths[i]] = emoji; }
        folderEmoji = m;
        Quickshell.execDetached(["sh", "-c", "mkdir -p \"$HOME/.config/hypr-yukishell/yukishell\" && printf '%s' \"$1\" > \"$HOME/.config/hypr-yukishell/yukishell/desktop-emojis.json\"", "sh", JSON.stringify(m)]);
    }
    // which glyphs the installed icon pack really has (looked up once: every folder_color_purple_<glyph> file in the icon folders)
    Process {
        running: true
        command: ["sh", "-c", "for d in \"$HOME/.local/share/icons\" \"$HOME/.icons\" /usr/share/icons /usr/local/share/icons; do [ -d \"$d\" ] && find -L \"$d\" -name 'folder_color_purple_*.svg' -printf '%f\\n' 2>/dev/null; done | sed 's/^folder_color_purple_//; s/\\.svg$//' | sort -u"]
        stdout: StdioCollector {
            onStreamFinished: {
                var l = text.split("\n").map(function (x) { return x.trim(); }).filter(function (x) { return x !== ""; });
                if (l.length > 0) root.glyphList = l;
            }
        }
    }
    // the icon for a folder colour + glyph, "" when the pack has no such file
    function glyphIcon(color, glyph) {
        if (!glyph) return "";
        var a = Quickshell.iconPath("folder_color_" + (color || "blue") + "_" + glyph, true);
        if (a !== "") return a;
        // Papirus and the like: folder-<colour>-<glyph>, folder-<glyph> in the theme's own colour
        return Quickshell.iconPath(color ? "folder-" + packColor(color) + "-" + glyph : "folder-" + glyph, true);
    }
    function packColor(c) { return c === "purple" ? "violet" : (c === "gray" ? "grey" : c); }
    // the icon pack's own folder in a colour (folder_color_green, or Papirus' folder-green), "" when it has none
    function colorFolderIcon(c) {
        var a = Quickshell.iconPath("folder_color_" + c, true);
        return a !== "" ? a : Quickshell.iconPath("folder-" + packColor(c), true);
    }
    function setFolderColor(paths, name) {
        setFolderPic(paths, "");
        var m = {}; for (var k in folderColors) m[k] = folderColors[k];
        for (var i = 0; i < paths.length; i++) { if (name === "none") delete m[paths[i]]; else m[paths[i]] = name; }
        folderColors = m;
        Quickshell.execDetached(["sh", "-c", "mkdir -p \"$HOME/.config/hypr-yukishell/yukishell\" && printf '%s' \"$1\" > \"$HOME/.config/hypr-yukishell/yukishell/desktop-colors.json\"", "sh", JSON.stringify(m)]);
    }
    // ── a folder's own picture: any image, or a file inside it (its picture or icon) ──
    // path → file, kept in ~/.config/hypr-yukishell/yukishell/desktop-folder-icons.json. It wins over the colour and symbol; choosing those takes it off.
    property var folderPics: ({})
    FileView {
        path: root.home + "/.config/hypr-yukishell/yukishell/desktop-folder-icons.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { root.folderPics = JSON.parse(text()); } catch (e) { root.folderPics = ({}); root.keepUnreadable(path); } }
    }
    function setFolderPic(paths, file) {
        var m = {}, had = false; for (var k in folderPics) m[k] = folderPics[k];
        for (var i = 0; i < paths.length; i++) { if (m[paths[i]] !== undefined) had = true; if (file === "") delete m[paths[i]]; else m[paths[i]] = file; }
        if (file === "" && !had) return;   // nothing to take off: no write
        folderPics = m;
        Quickshell.execDetached(["sh", "-c", "mkdir -p \"$HOME/.config/hypr-yukishell/yukishell\" && printf '%s' \"$1\" > \"$HOME/.config/hypr-yukishell/yukishell/desktop-folder-icons.json\"", "sh", JSON.stringify(m)]);
    }
    function isPicturePath(p) { return /\.(png|jpe?g|webp|gif|bmp|avif|svg)$/i.test(p); }
    function isVideoPath(p) { return /\.(mp4|webm|mkv|mov|m4v)$/i.test(p); }
    // a video's still lives in the cache, which may be cleared: it's copied to ~/.local/share/yukishell/folder-icons for the folder
    // shortcut: copies are never removed (about 20 KB each); clean up unused ones if that ever adds up
    property var keepFor: []
    function keepPicture(paths, src) {
        keepFor = paths;
        keepProc.running = false;
        keepProc.command = ["sh", "-c", "d=\"$HOME/.local/share/yukishell/folder-icons\"; mkdir -p \"$d\" && cp -f -- \"$1\" \"$d/\" && printf '%s' \"$d/${1##*/}\"", "sh", src];
        keepProc.running = true;
    }
    Process {
        id: keepProc
        stdout: StdioCollector { onStreamFinished: { var t = text.trim(); if (t !== "") root.setFolderPic(root.keepFor, t); } }
    }
    // the picture for any file: the picture itself, an app's icon, else its type's icon
    function pathIcon(p) {
        if (isPicturePath(p)) return fileUrl(p);
        if (/\.desktop$/i.test(p)) return appIcon(p);
        return bar && bar.fileIcon ? bar.fileIcon(p, false) : Quickshell.iconPath("text-x-generic");
    }
    property var picFor: []
    function pickPicture(paths) {
        if (picProc.running) return;
        picFor = paths;
        picProc.running = true;
    }
    Process {
        id: picProc
        command: ["sh", "-c", "d=\"$HOME/Pictures\"; [ -d \"$d\" ] || d=\"$HOME\"; "
            + "if command -v kdialog >/dev/null 2>&1; then kdialog --getopenfilename \"$d\" 'Pictures (*.png *.jpg *.jpeg *.webp *.gif *.bmp *.avif *.svg)'; "
            + "elif command -v zenity >/dev/null 2>&1; then zenity --file-selection --filename=\"$d/\" --file-filter='Pictures | *.png *.PNG *.jpg *.JPG *.jpeg *.JPEG *.webp *.gif *.bmp *.avif *.svg'; "
            + "elif command -v yad >/dev/null 2>&1; then yad --file --filename=\"$d/\"; fi"]
        stdout: StdioCollector { onStreamFinished: { var t = text.trim(); if (t !== "") root.setFolderPic(root.picFor, t); } }
    }

    // ── info for Quick Preview ──
    property var info: ({})
    function loadInfo(it) {
        info = ({});
        statProc.running = false;
        statProc.command = ["sh", "-c",
            "stat -L --printf '%s\\t%W\\t%Y\\t%A\\t%U\\n' -- \"$1\" 2>/dev/null || stat --printf '%s\\t%W\\t%Y\\t%A\\t%U\\n' -- \"$1\"; "
            + "if [ -d \"$1\" ]; then ls -A -- \"$1\" 2>/dev/null | wc -l; else { file -b --mime-type -- \"$1\" 2>/dev/null || echo; }; fi; "
            + "if [ -L \"$1\" ]; then readlink -f -- \"$1\"; fi; true", "sh", it.path];
        statProc.running = true;
    }
    Process {
        id: statProc
        stdout: StdioCollector {
            onStreamFinished: {
                var l = text.split("\n"), a = (l[0] || "").split("\t");
                root.info = { size: Number(a[0]), birth: Number(a[1]), mod: Number(a[2]), perms: a[3] || "", owner: a[4] || "",
                              extra: (l[1] || "").trim(), link: (l[2] || "").trim(), ready: true };
            }
        }
    }
    function humanSize(n) {
        if (isNaN(n)) return "\u2014";
        var u = ["bytes", "KB", "MB", "GB", "TB"], i = 0, v = n;
        while (v >= 1000 && i < u.length - 1) { v /= 1000; i++; }
        return (i === 0 ? String(n) : (v >= 100 ? v.toFixed(0) : v.toFixed(1))) + " " + u[i];
    }
    function fmtDate(sec) {
        if (!sec || sec <= 0 || isNaN(sec)) return "\u2014";
        return Qt.formatDateTime(new Date(sec * 1000), "ddd d MMM yyyy, HH:mm");
    }
    function kindOf(it, f) {
        if (it.isApp) return I18n.tr("Application");
        if (it.isDir) return it.isLink ? I18n.tr("Folder link") : I18n.tr("Folder");
        var m = f && f.extra ? f.extra : "";
        var e = it.name.indexOf(".") > 0 ? it.name.split(".").pop().toUpperCase() : "";
        if (it.kind === "Image") return I18n.tr("Image") + (e ? " (" + e + ")" : "");
        if (m.indexOf("text/") === 0) return I18n.tr("Text document") + (e ? " (" + e + ")" : "");
        if (m.indexOf("video/") === 0) return I18n.tr("Video") + (e ? " (" + e + ")" : "");
        if (m.indexOf("audio/") === 0) return I18n.tr("Audio") + (e ? " (" + e + ")" : "");
        if (m === "application/pdf") return "PDF " + I18n.tr("document");
        return e ? e + " " + I18n.tr("file") : I18n.tr("Document");
    }

    // ── linking a folder onto the desktop ──
    signal linkFinished(int code)
    signal pathPicked(string path)
    property bool picking: false
    function linkFolder(path) {
        linkProc.running = false;
        linkProc.command = ["sh", "-c",
            "p=\"$1\"; d=\"$2\"; case \"$p\" in '~') p=\"$HOME\";; '~/'*) p=\"$HOME/${p#'~/'}\";; esac; "
            + "[ \"$p\" != / ] && p=\"${p%/}\"; [ -e \"$p\" ] || exit 1; mkdir -p \"$d\"; "
            + "n=$(basename \"$p\"); [ \"$p\" = / ] && n=root; t=\"$d/$n\"; i=2; "
            + "while [ -e \"$t\" ] || [ -L \"$t\" ]; do t=\"$d/$n $i\"; i=$((i+1)); done; ln -s -- \"$p\" \"$t\"", "sh", path, root.dir];
        linkProc.running = true;
    }
    Process {
        id: linkProc
        onExited: code => { root.linkFinished(code); if (code === 0) rescan.restart(); }
    }
    function pickFolder() {
        if (pickProc.running) return;
        picking = true;
        pickProc.running = true;
    }
    Process {
        id: pickProc
        command: ["sh", "-c",
            "if command -v kdialog >/dev/null 2>&1; then kdialog --getexistingdirectory \"$HOME\"; "
            + "elif command -v zenity >/dev/null 2>&1; then zenity --file-selection --directory --filename=\"$HOME/\"; "
            + "elif command -v yad >/dev/null 2>&1; then yad --file --directory --filename=\"$HOME/\"; fi"]
        stdout: StdioCollector { onStreamFinished: { var t = text.trim(); if (t !== "") root.pathPicked(t); } }
        onExited: root.picking = false
    }

    // the picture for one item (also used by the menu bar's glass backdrop, so the glass shows the same icons)
    function iconSourceFor(m, plain) {   // plain: a folder's normal icon, leaving out its own picture
        if (m.kind === "Image") return fileUrl(m.path);
        if (m.isDir) {
            if (!plain && folderPics[m.path]) return pathIcon(folderPics[m.path]);
            var c = folderColors[m.path];
            var gi = glyphIcon(c, folderGlyphs[m.path]);
            if (gi !== "") return gi;
            if (c && folderPalette[c] !== undefined) {
                // the icon pack's own coloured folder first: folder_color_<name> (folder_color_green.svg, ...)
                var pk = colorFolderIcon(c);
                if (pk !== "") return pk;
                // the pack has none of that colour: the built-in generated SVG
                if (folderIconsReady) return fileUrl(folderDir + "/" + c + ".svg");
            }
            return dock && dock.iconSrc ? dock.iconSrc("folder") : Quickshell.iconPath("folder");
        }
        if (m.isApp) return appIcon(m.path);
        return bar && bar.fileIcon ? bar.fileIcon(m.path, false) : Quickshell.iconPath("text-x-generic", "application-x-executable");   // a PDF, video ... by its type
    }
    function fileUrl(path) {
        return "file://" + encodeURI(path).replace(/#/g, "%23").replace(/\?/g, "%3F");
    }


    function scan() {
        lsProc.running = false;
        lsProc.command = ["sh", "-c",
            "mkdir -p \"$1\"; cd \"$1\" && find . -mindepth 1 -maxdepth 1 ! -name '.*' -printf '%Y\\t%y\\t%f\\n' 2>/dev/null | LC_ALL=C sort -t\"$(printf '\\t')\" -k1,1 -k3,3f | head -200", "sh", root.dir];
        lsProc.running = true;
    }
    Process {
        id: lsProc
        stdout: StdioCollector {
            onStreamFinished: {
                var out = [], ls = text.split("\n");
                for (var i = 0; i < ls.length; i++) {
                    var c = ls[i].split("\t");
                    if (c.length < 3) continue;
                    var name = c[2], isDir = c[0] === "d", isLink = c[1] === "l", isApp = /\.desktop$/i.test(name);
                    var e = name.toLowerCase().split(".").pop();
                    out.push({ name: name, path: root.dir + "/" + name, isDir: isDir, isApp: isApp, isLink: isLink,
                               kind: isDir ? "Folder" : (["png", "jpg", "jpeg", "webp", "gif", "bmp", "avif"].indexOf(e) >= 0 ? "Image" : "File") });
                }
                root.items = out;
            }
        }
    }
    FileView {
        id: placeFile
        path: root.home + "/.config/hypr-yukishell/yukishell/desktop.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { root.places = JSON.parse(text()); } catch (e) { root.places = ({}); root.keepUnreadable(path); } }
    }

    function savePlaces() {
        Quickshell.execDetached(["sh", "-c", "mkdir -p \"$HOME/.config/hypr-yukishell/yukishell\" && printf '%s' \"$1\" > \"$HOME/.config/hypr-yukishell/yukishell/desktop.json\"", "sh", JSON.stringify(places)]);
    }
    function setPlace(name, screenName, x, y) {
        var m = {}; for (var k in places) m[k] = places[k];
        m[positionKey(screenName, name)] = { x: x, y: y };
        places = m; savePlaces();
    }
    // several icons at once (a group drag): one write
    function setPlaces(screenName, byName) {
        var m = {}; for (var k in places) m[k] = places[k];
        for (var n in byName) m[positionKey(screenName, n)] = byName[n];
        places = m; savePlaces();
    }
    readonly property string folderScript: decodeURIComponent(String(Qt.resolvedUrl("assets/open-folder.sh")).replace(/^file:\/\//, ""))
    // fast clicking reads as two double-clicks: the same item opened twice in a row only counts once
    property var lastOpen: ({ path: "", at: 0 })
    function openItem(it) {
        if (it.path === lastOpen.path && Date.now() - lastOpen.at < 1500) return;
        lastOpen = { path: it.path, at: Date.now() };
        if (it.isApp) {
            var id = it.name.replace(/\.desktop$/i, "");
            var launchScript = "if command -v dex >/dev/null 2>&1; then dex \"$1\" && exit 0; fi; "
                + "if command -v gtk-launch >/dev/null 2>&1; then gtk-launch \"$2\" 2>/dev/null && exit 0; fi; "
                + "exec_line=$(awk -F= '$0 == \"[Desktop Entry]\" { active=1; next } active && /^\\[/ { exit } active && $1 == \"Exec\" { sub(/^[^=]*=/, \"\"); print; exit }' \"$1\"); "
                + "terminal=$(awk -F= '$0 == \"[Desktop Entry]\" { active=1; next } active && /^\\[/ { exit } active && $1 == \"Terminal\" { print tolower($2); exit }' \"$1\"); "
                + "exec_line=$(printf '%s\\n' \"$exec_line\" | sed -E 's/%[fFuUdDnNickvm]//g; s/%%/%/g'); "
                + "[ -n \"$exec_line\" ] || exec xdg-open \"$1\"; "
                + "if [ \"$terminal\" = true ]; then for t in x-terminal-emulator kitty foot alacritty wezterm konsole xfce4-terminal xterm; do c=$(command -v \"$t\" 2>/dev/null) || continue; \"$c\" -e sh -c \"$exec_line\" && exit 0; done; fi; "
                + "exec sh -c \"$exec_line\"";
            Quickshell.execDetached(["sh", "-c", launchScript, "sh", it.path, id]);
            return;
        }
        // folders open in a graphical file manager (the system default, unless that is a terminal program); files go through the Bar's viewer / xdg-open
        if (it.isDir) { Quickshell.execDetached(["bash", folderScript, it.path]); return; }
        if (hub && hub.bar && hub.bar.openPath) { hub.bar.openPath(it.path); return; }
        Quickshell.execDetached(["xdg-open", it.path]);
    }
    function newFolder() {
        Quickshell.execDetached(["sh", "-c", "cd \"$1\" && n='untitled folder'; i=2; while [ -e \"$n\" ]; do n=\"untitled folder $i\"; i=$((i+1)); done; mkdir \"$n\"", "sh", root.dir]);
        rescan.restart();
    }
    // dropping one icon onto another makes a folder holding both, the way macOS does
    function combine(aPath, bPath) {
        Quickshell.execDetached(["sh", "-c",
            "d=\"$1\"; a=\"$2\"; b=\"$3\"; n=\"$d/New Folder\"; i=2; while [ -e \"$n\" ]; do n=\"$d/New Folder $i\"; i=$((i+1)); done; "
            + "mkdir \"$n\" && mv \"$a\" \"$b\" \"$n\"/", "sh", root.dir, aPath, bPath]);
        rescan.restart();
    }
    function moveInto(srcPath, folderPath) { moveMany([srcPath], folderPath); }
    function moveMany(paths, folderPath) {
        Quickshell.execDetached(["sh", "-c", "d=\"$1\"; shift; for f in \"$@\"; do [ \"$f\" = \"$d\" ] || mv -- \"$f\" \"$d\"/; done", "sh", folderPath].concat(paths));
        rescan.restart();
    }
    // icons that have just been thrown away: hidden at once (the folder is only re-read a moment later)
    property var trashHidden: ({})
    Timer { id: trashHiddenClear; interval: 1800; onTriggered: root.trashHidden = ({}) }
    function trash(path) { trashMany([path]); }
    function trashMany(paths) {
        var th = {}; for (var hk in trashHidden) th[hk] = true;
        for (var hi = 0; hi < paths.length; hi++) th[paths[hi]] = true;
        trashHidden = th; trashHiddenClear.restart();
        // gio first (it knows other drives' trash folders). Without it, the XDG trash by hand: a free name (a plain mv used to
        // replace an older trashed file of the same name) and the .trashinfo file managers need to list and restore it
        Quickshell.execDetached(["sh", "-c",
            "t=\"${XDG_DATA_HOME:-$HOME/.local/share}/Trash\"; for f in \"$@\"; do f=${f%/}; gio trash -- \"$f\" 2>/dev/null && continue; "
            + "mkdir -p \"$t/files\" \"$t/info\" || continue; b=${f##*/}; n=$b; i=2; "
            + "while [ -e \"$t/files/$n\" ] || [ -e \"$t/info/$n.trashinfo\" ]; do n=\"$b.$i\"; i=$((i+1)); done; "
            + "p=$(jq -rn --arg p \"$(realpath -s -- \"$f\")\" '$p | @uri | gsub(\"%2F\"; \"/\")'); "
            + "printf '[Trash Info]\\nPath=%s\\nDeletionDate=%s\\n' \"$p\" \"$(date +%Y-%m-%dT%H:%M:%S)\" > \"$t/info/$n.trashinfo\" "
            + "&& { mv -- \"$f\" \"$t/files/$n\" || rm -f \"$t/info/$n.trashinfo\"; }; done", "sh"].concat(paths));
        clearSelection();
        rescan.restart();
    }
    Timer { id: rescan; interval: 400; onTriggered: root.scan() }
    Timer { interval: 3000; repeat: true; running: root.enabled; triggeredOnStart: true; onTriggered: root.scan() }

    Variants {
        model: root.enabled ? Quickshell.screens : []
        PanelWindow {
            id: w
            RightClickGuard {}
            required property var modelData
            screen: modelData
            property int widgetRevision: root.hub && root.hub.widgets ? root.hub.widgets.rev : 0
            property real widgetScale: root.hub && root.hub.widgets ? root.hub.widgets.widgetScale : 1
            property var layoutMap: {
                var _revision = widgetRevision, _scale = widgetScale, _items = root.items.length, _places = root.places;
                return root.computeLayout(modelData.name, width, height);
            }
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.namespace: "yukidesktopicons"
            WlrLayershell.layer: WlrLayer.Bottom
            // this window covers the desktop, so it also does DesktopFocus's job: the keyboard comes here when you click the desktop
            WlrLayershell.keyboardFocus: (root.df && root.df.grab) ? WlrKeyboardFocus.Exclusive
                                         : (root.df && root.df.enabled ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None)

            // The whole screen takes the pointer (empty desktop: selection rectangle, right-click menu) EXCEPT
            //   * the widgets that take clicks (Player, Notes, Reminders...), which live in the widgets window, and
            //   * everything, while the widgets are being edited (the widgets window needs the pointer then).
            mask: Region {
                item: root.widgetsEditing ? null : iconLayer
                regions: [
                    WidgetHole { on: w.modelData.name; i: 0 },
                    WidgetHole { on: w.modelData.name; i: 1 },
                    WidgetHole { on: w.modelData.name; i: 2 },
                    WidgetHole { on: w.modelData.name; i: 3 },
                    WidgetHole { on: w.modelData.name; i: 4 },
                    WidgetHole { on: w.modelData.name; i: 5 },
                    WidgetHole { on: w.modelData.name; i: 6 },
                    WidgetHole { on: w.modelData.name; i: 7 }
                ]
            }

            // a sheet on screen (open, or still fading out): its window is up
            readonly property bool sheetShown: renameSheet.open || renameSheet.prog > 0.01 || previewSheet.open || previewSheet.prog > 0.01
                || picSheet.open || picSheet.prog > 0.01 || linkSheet.open || linkSheet.prog > 0.01 || glyphSheet.open || glyphSheet.prog > 0.01
                || emojiSheet.open || emojiSheet.prog > 0.01
            readonly property bool sheetOpen: renameSheet.open || previewSheet.open || picSheet.open || linkSheet.open || glyphSheet.open || emojiSheet.open
            // a sheet's own window takes the keys (a text field in it takes them over right after); closed, the desktop has them again
            onSheetOpenChanged: if (sheetOpen) sheetKeys.forceActiveFocus(); else deskFocus.forceActiveFocus()
            function closeSheets() { renameSheet.open = false; previewSheet.open = false; picSheet.open = false; linkSheet.open = false; glyphSheet.open = false; emojiSheet.open = false; }
            // puts a sheet in the middle of the band between the top bar and the Dock, off the widgets
            function placeSheet(sh) {
                var top = root.barBottom() + 8;
                var bottom = root.freeBottom(modelData.name, width, height, (width - sh.width) / 2, (width + sh.width) / 2) - 8;
                var p = root.placeNear(sh.width, sh.height, (width - sh.width) / 2, top + Math.max(0, (bottom - top - sh.height) / 2) - 16, modelData.name, width, height);
                sh.x = p.x; sh.y = p.y;
            }
            // the centre of an icon, where a sheet grows out of
            function iconCenter(it) {
                var p = it ? layoutMap[it.name] : null;
                return p ? Qt.point(p.x + root.cellW / 2, p.y + (root.iconSize + 12) / 2) : Qt.point(width / 2, height / 2);
            }

            // ── interaction state of this screen ──
            property bool dragActive: false      // icons are being dragged
            property real dragDX: 0
            property real dragDY: 0
            property string dropPath: ""         // icon the dragged ones would land on
            property bool marqueeActive: false
            property real mqX0: 0
            property real mqY0: 0
            property real mqX1: 0
            property real mqY1: 0

            // the icon under a point (the whole cell counts), or null
            // the right-click menu for whatever is at this point: a widget's settings, the icon (selected), or the empty desktop
            function contextAt(mx, my) {
                if (root.pointOverWidget(mx, my, modelData.name)) { dctx.show({ widget: true }, mx, my); return; }
                var it = iconAt(mx, my);
                if (it) { if (!root.isSelected(it.path)) root.selectOnly(it.path); }
                else root.clearSelection();
                dctx.show(it, mx, my);
            }
            Connections { target: root.wgrid; enabled: root.isMainScreen(w.modelData.name); function onMenuAsked(x, y) { w.contextAt(x, y); } }
            // a window of this screen's workspace at this point (the desktop, under the windows, never gets clicks there)
            function windowAt(mx, my) {
                var mon = Hyprland.monitorFor(modelData), ws = mon && mon.activeWorkspace ? mon.activeWorkspace.id : -1;
                var cs = root.hub ? root.hub.glassClients || [] : [];   // hyprctl clients, kept fresh by shell.qml
                for (var i = 0; i < cs.length; i++) {
                    var o = cs[i];
                    if (!o || !o.at || !o.size || !o.workspace || o.workspace.id !== ws || o.hidden || o.mapped === false) continue;
                    var x = o.at[0] - modelData.x, y = o.at[1] - modelData.y;
                    if (mx >= x && my >= y && mx < x + o.size[0] && my < y + o.size[1]) return true;
                }
                return false;
            }
            function iconAt(x, y) {
                for (var i = 0; i < root.items.length; i++) {
                    var p = layoutMap[root.items[i].name];
                    if (p && x >= p.x + 4 && x <= p.x + root.cellW - 4 && y >= p.y + 2 && y <= p.y + root.cellH - 2) return root.items[i];
                }
                return null;
            }
            // icons touched by the selection rectangle
            function itemsInRect(x0, y0, x1, y1) {
                var l = Math.min(x0, x1), r = Math.max(x0, x1), t = Math.min(y0, y1), b = Math.max(y0, y1), out = [];
                for (var i = 0; i < root.items.length; i++) {
                    var p = layoutMap[root.items[i].name];
                    if (!p) continue;
                    var bx = p.x + (root.cellW - (root.iconSize + 12)) / 2, bw = root.iconSize + 12;
                    if (bx < r && bx + bw > l && p.y < b && p.y + root.cellH - 8 > t) out.push(root.items[i]);
                }
                return out;
            }
            // The icons thrown into the Trash shrink, turn a little and fly into the Trash icon one after the other, then the Trash hops.
            // the Trash icon lifts while a dragged icon is held over it
            property bool trashArmed: false
            property bool dockRevealed: false     // an auto-hidden Dock was brought up because an icon is held at the bottom edge
            function setDockReveal(on) {
                if (dockRevealed === on) return;
                dockRevealed = on;
                if (root.dock && root.dock.trashReveal) root.dock.trashReveal(modelData.name, on);
            }
            function updateTrashArmOff() {
                setDockReveal(false);
                if (trashArmed) { trashArmed = false; if (root.dock && root.dock.trashArm) root.dock.trashArm(modelData.name, false); }
            }
            function updateTrashArm(x, y) {
                // nothing is thrown here: the Trash only lifts while the icon is held over it. The throw happens in finishDrag, on release.
                if (y >= height - 28) setDockReveal(true);
                else if (!trashArmed) setDockReveal(false);
                var on = !!(root.dock && root.dock.trashHit && root.dock.trashHit(modelData.name, x, y));
                if (on === trashArmed) return;
                trashArmed = on;
                if (root.dock && root.dock.trashArm) root.dock.trashArm(modelData.name, on);
            }
            function flyToTrash(list, dx, dy, px, py) {
                if (root.dock && root.dock.trashExpect) root.dock.trashExpect();     // this one already animates: the Dock must not hop a second time
                var tc = root.dock && root.dock.trashCenter ? root.dock.trashCenter(modelData.name) : null;
                var tx = tc ? tc.x : px, ty = tc ? tc.y : py;
                for (var i = 0; i < list.length; i++) {
                    var p = layoutMap[list[i].name];
                    if (!p) continue;
                    flyComp.createObject(flyLayer, { src: root.iconSourceFor(list[i]), size: root.iconSize,
                                                     sx: p.x + dx + root.cellW / 2, sy: p.y + dy + 6 + root.iconSize / 2,
                                                     tx: tx, ty: ty, delay: Math.min(i, 8) * 55 });
                }
                pulseT.interval = 380 + Math.min(list.length - 1, 8) * 55;
                pulseT.restart();
            }
            Timer { id: pulseT; onTriggered: if (root.dock && root.dock.trashPulse) root.dock.trashPulse(w.modelData.name) }
            // drop the dragged icons: onto a folder / another icon, or snap each to the nearest free cell
            function finishDrag(px, py) {
                var moved = root.selectedItems().filter(function (it) { return !!layoutMap[it.name]; });
                var dx = dragDX, dy = dragDY;
                // decided at the moment of release, before the Dock is allowed to slide away again
                var overTrash = !!(root.dock && root.dock.trashHit && root.dock.trashHit(modelData.name, px, py));
                updateTrashArmOff();
                dragActive = false; dragDX = 0; dragDY = 0; dropPath = "";
                if (moved.length === 0) return;
                // let go over the Dock's Trash: only now are the dragged icons thrown away
                if (overTrash) {
                    flyToTrash(moved, dx, dy, px, py);
                    root.trashMany(moved.map(function (it) { return it.path; }));
                    return;
                }
                var target = iconAt(px, py);
                if (target && root.isSelected(target.path)) target = null;
                if (target && target.isDir) { root.moveMany(moved.map(function (it) { return it.path; }), target.path); return; }
                if (target && moved.length === 1) { root.combine(moved[0].path, target.path); return; }

                var layout = {}, k;
                for (k in layoutMap) layout[k] = layoutMap[k];
                var start = {};
                for (var i = 0; i < moved.length; i++) { start[moved[i].name] = layout[moved[i].name]; delete layout[moved[i].name]; }
                var result = {}, any = false;
                for (var j = 0; j < moved.length; j++) {
                    var n = moved[j].name, o = start[n];
                    var f = root.nearestFreePlace(n, modelData.name, o.x + dx, o.y + dy, width, height, layout);
                    if (f) { layout[n] = f; result[n] = { x: f.x, y: f.y }; any = true; }
                    else layout[n] = o;
                }
                if (any) root.setPlaces(modelData.name, result);
            }

            Item {
                id: iconLayer
                anchors.fill: parent

                // DesktopFocus's job while this window covers the desktop: the bar shows "Desktop" while the keyboard is here, and the
                // keyboard comes back here when the window you used goes away with the pointer still on the desktop
                Item {
                    id: deskFocus
                    focus: true
                    onActiveFocusChanged: if (root.df) root.df.focused = activeFocus
                    Component.onDestruction: if (root.df) { root.df.focused = false; root.df.hovered = false; }
                }
                HoverHandler { onHoveredChanged: if (root.df) root.df.hovered = hovered }

                // ── the one pointer handler: select, marquee, drag, open, menu ──
                MouseArea {
                    id: ptr
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    property real px: 0
                    property real py: 0
                    property bool addMode: false          // Ctrl / Shift held at press
                    property var pressedItem: null        // icon the press landed on
                    property string collapseTo: ""        // click on one of several selected icons (no drag) → select just it
                    property var baseSel: ({})            // selection a marquee starts from
                    property bool moved: false
                    property bool plain: false            // a click on the bare wallpaper that had nothing else to do
                    property bool ignoring: false         // the press landed on a widget: the desktop does nothing (no menu, no selection)

                    onPressed: mouse => {
                        px = mouse.x; py = mouse.y; moved = false; collapseTo = "";
                        // on a widget the desktop does nothing, except offering its settings
                        ignoring = root.pointOverWidget(mouse.x, mouse.y, w.modelData.name);
                        if (mouse.button === Qt.RightButton) { w.contextAt(mouse.x, mouse.y); return; }
                        if (ignoring) return;
                        addMode = (mouse.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)) !== 0;
                        pressedItem = w.iconAt(mouse.x, mouse.y);
                        plain = !pressedItem && !addMode && !dctx.open && root.selectionCount === 0;
                        dctx.item = undefined;
                        if (pressedItem) {
                            if (addMode) root.toggleSelect(pressedItem.path);
                            else if (!root.isSelected(pressedItem.path)) root.selectOnly(pressedItem.path);
                            else if (root.selectionCount > 1) collapseTo = pressedItem.path;
                        } else {
                            baseSel = addMode ? root.selection : ({});
                            if (!addMode) root.clearSelection();
                        }
                    }
                    onPositionChanged: mouse => {
                        // the right button still held after opening the menu: the row under the pointer lights up (let go to pick it)
                        if (pressed && (mouse.buttons & Qt.RightButton) && dctx.open) { var r = dctx.rowAt(mouse.x, mouse.y); if (r >= 0 || dctx.hot >= 0) dctx.hot = r; return; }
                        if (ignoring || !pressed || !(mouse.buttons & Qt.LeftButton)) return;
                        if (!moved && Math.abs(mouse.x - px) + Math.abs(mouse.y - py) < 6) return;
                        moved = true;
                        if (pressedItem) {
                            if (!root.isSelected(pressedItem.path)) return;   // Ctrl-click that deselected it: nothing to drag
                            w.dragActive = true;
                            w.dragDX = mouse.x - px;
                            w.dragDY = mouse.y - py;
                            var t = w.iconAt(mouse.x, mouse.y);
                            w.updateTrashArm(mouse.x, mouse.y);
                            w.dropPath = (t && !root.isSelected(t.path) && (t.isDir || root.selectionCount === 1)) ? t.path : "";
                        } else {
                            w.marqueeActive = true;
                            w.mqX0 = px; w.mqY0 = py; w.mqX1 = mouse.x; w.mqY1 = mouse.y;
                            var hit = w.itemsInRect(px, py, mouse.x, mouse.y), m = {};
                            for (var k in baseSel) m[k] = true;
                            for (var i = 0; i < hit.length; i++) m[hit[i].path] = true;
                            root.selection = m;
                        }
                    }
                    onReleased: mouse => {
                        if (mouse.button === Qt.RightButton) {   // let go on a row after dragging onto it: pick it; a plain right click leaves the menu open
                            var r = dctx.rowAt(mouse.x, mouse.y);
                            if (r >= 0 && Math.abs(mouse.x - px) + Math.abs(mouse.y - py) > 6) dctx.run(dctx.menuModel[r].k);
                            return;
                        }
                        if (ignoring) return;
                        if (w.dragActive) w.finishDrag(mouse.x, mouse.y);
                        else if (!moved && collapseTo !== "") root.selectOnly(collapseTo);
                        else if (!moved && plain && root.hub && root.hub.bar && root.hub.bar.clickWallpaper) root.hub.showDesktop(w.modelData.name);
                        w.marqueeActive = false;
                        pressedItem = null;
                    }
                    onCanceled: { w.updateTrashArmOff(); w.dragActive = false; w.dragDX = 0; w.dragDY = 0; w.dropPath = ""; w.marqueeActive = false; pressedItem = null; }
                    onDoubleClicked: mouse => {
                        if (ignoring || mouse.button !== Qt.LeftButton || addMode) return;
                        var it = w.iconAt(mouse.x, mouse.y);
                        if (it) root.openItem(it);
                    }
                }

                Repeater {
                    model: root.isMainScreen(w.modelData.name) ? root.items : []
                    delegate: DesktopIcon {
                        id: icon
                        required property var modelData
                        readonly property var place: w.layoutMap[modelData.name] || null
                        readonly property bool moving: w.dragActive && selected
                        visible: place !== null && root.trashHidden[modelData.path] !== true
                        x: (place ? place.x : 0) + (moving ? w.dragDX : 0)
                        y: (place ? place.y : 0) + (moving ? w.dragDY : 0)
                        Behavior on x { enabled: !icon.moving; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                        Behavior on y { enabled: !icon.moving; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                        width: root.cellW; height: root.cellH
                        labelLines: root.labelLines
                        expanded: selected && root.selectionCount === 1
                        accent: root.accent
                        z: moving ? 10 : (selected ? 2 : 1)
                        item: modelData
                        fam: root.fam
                        iconSize: root.iconSize
                        selected: root.isSelected(modelData.path)
                        dropTarget: w.dropPath === modelData.path
                        dragging: moving
                        source: root.iconSourceFor(modelData)
                        fallback: modelData.isDir && root.folderPics[modelData.path] ? root.iconSourceFor(modelData, true) : ""
                        emoji: modelData.isDir && !root.folderPics[modelData.path] ? (root.folderEmoji[modelData.path] || "") : ""
                    }
                }

                // icons flying into the Trash
                Item { id: flyLayer; anchors.fill: parent; z: 80 }
                Component {
                    id: flyComp
                    Item {
                        id: g
                        property string src: ""
                        property real size: 48
                        property real sx: 0
                        property real sy: 0
                        property real tx: 0
                        property real ty: 0
                        property int delay: 0
                        width: size; height: size
                        x: sx - size / 2; y: sy - size / 2
                        transformOrigin: Item.Center
                        Image {
                            anchors.fill: parent
                            source: g.src
                            sourceSize: Qt.size(g.size * 2, g.size * 2)
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                        }
                        SequentialAnimation {
                            running: true
                            PauseAnimation { duration: g.delay }
                            ParallelAnimation {
                                NumberAnimation { target: g; property: "x"; to: g.tx - g.size / 2; duration: 380; easing.type: Easing.InOutQuad }
                                // up a little first, then down into the Dock: a short arc instead of a straight line
                                SequentialAnimation {
                                    NumberAnimation { target: g; property: "y"; to: Math.min(g.sy, g.ty) - g.size * 0.35 - g.size / 2; duration: 140; easing.type: Easing.OutCubic }
                                    NumberAnimation { target: g; property: "y"; to: g.ty - g.size / 2; duration: 240; easing.type: Easing.InCubic }
                                }
                                NumberAnimation { target: g; property: "scale"; to: 0.28; duration: 380; easing.type: Easing.InCubic }
                                NumberAnimation { target: g; property: "rotation"; to: -14; duration: 380; easing.type: Easing.InOutQuad }
                                SequentialAnimation {
                                    PauseAnimation { duration: 230 }
                                    NumberAnimation { target: g; property: "opacity"; to: 0; duration: 150 }
                                }
                            }
                            ScriptAction { script: g.destroy() }
                        }
                    }
                }

                // selection rectangle
                Rectangle {
                    visible: w.marqueeActive
                    x: Math.min(w.mqX0, w.mqX1); y: Math.min(w.mqY0, w.mqY1)
                    width: Math.abs(w.mqX1 - w.mqX0); height: Math.abs(w.mqY1 - w.mqY0)
                    radius: 4
                    color: Qt.rgba(1, 1, 1, 0.12)
                    border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.45)
                    z: 5
                }

                // ── right-click menu ──
                // Its own layer above the windows (this one sits under them, so the menu used to hide behind any window it overlapped and
                // stay open when you clicked one). Liquid Glass like the Dock's menu, over a still of the screen taken as it opens. It
                // grows out of the click and fades away; a press anywhere else closes it (a right press on the desktop opens it there
                // instead), holding the right button and letting go on a row picks it, and the arrow keys, Return and Escape work.
                PanelWindow {
                    id: menuWin
                    RightClickGuard {}
                    screen: w.modelData
                    visible: dctx.open || dctx.prog > 0
                    anchors { top: true; bottom: true; left: true; right: true }
                    exclusionMode: ExclusionMode.Ignore
                    color: "transparent"
                    WlrLayershell.namespace: "yukideskmenu"
                    WlrLayershell.layer: WlrLayer.Overlay
                    WlrLayershell.keyboardFocus: dctx.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

                    Capture {   // what is behind the menu, for the glass
                        id: menuSnap
                        width: menuWin.width; height: menuWin.height
                        opacity: 0
                        source: menuWin.visible && dctx.liquid ? w.modelData : null
                        live: false
                        paintCursor: false
                        onHasContentChanged: if (hasContent) dctx.reveal()
                    }
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.AllButtons
                        enabled: dctx.open
                        property real px: 0
                        property real py: 0
                        onPressed: mouse => {
                            px = mouse.x; py = mouse.y;
                            var again = mouse.button === Qt.RightButton && !w.windowAt(mouse.x, mouse.y);
                            dctx.close();
                            if (again) w.contextAt(mouse.x, mouse.y);
                        }
                        onPositionChanged: mouse => { if ((mouse.buttons & Qt.RightButton) && dctx.open) { var r = dctx.rowAt(mouse.x, mouse.y); if (r >= 0 || dctx.hot >= 0) dctx.hot = r; } }
                        onReleased: mouse => {
                            var r = mouse.button === Qt.RightButton ? dctx.rowAt(mouse.x, mouse.y) : -1;
                            if (r >= 0 && Math.abs(mouse.x - px) + Math.abs(mouse.y - py) > 6) dctx.run(dctx.menuModel[r].k);
                        }
                    }

                    Item {
                        id: dctx
                        property var item: undefined
                        readonly property bool open: item !== undefined
                        property real prog: 0                  // 0 gone … 1 fully open
                        property bool closing: false
                        property bool placed: false            // positioned for THIS click (else it showed for a frame where the last one was)
                        property int hot: -1                   // the highlighted row: pointer or arrow keys
                        property real ox: 0                    // where the click was, inside the menu: it grows out of there
                        property real oy: 0
                        property real clickX: 0
                        property real clickY: 0
                        readonly property bool dark: root.darkMode
                        readonly property real k: root.dock ? root.dock.labelK : 1
                        readonly property real pad: Math.round(5 * k)
                        readonly property bool liquid: !!root.dock && root.dock.liquidActive
                        // Holding the Scope here keeps the menu's actions working: looking "root" up from inside the
                        // delegate's handler fails at runtime, which is what used to make Move to Trash do nothing.
                        readonly property var app: root
                        width: 224 * k
                        height: col.height + 2 * pad
                        visible: placed && prog > 0
                        opacity: prog
                        transform: Scale {
                            origin.x: dctx.ox; origin.y: dctx.oy
                            xScale: dctx.closing ? 1 : 0.92 + 0.08 * dctx.prog
                            yScale: dctx.closing ? 1 : 0.92 + 0.08 * dctx.prog
                        }
                        NumberAnimation { id: inA; target: dctx; property: "prog"; to: 1; duration: 170; easing.type: Easing.OutCubic }
                        NumberAnimation { id: outA; target: dctx; property: "prog"; to: 0; duration: 150; easing.type: Easing.InQuad }

                        LiquidPane {
                            anchors.fill: parent
                            backdrop: menuSnap.hasContent ? menuSnap : null
                            shaderUrl: root.dock ? root.dock.glassShaderUrl : ""
                            liquid: dctx.liquid && menuSnap.hasContent
                            dark: dctx.dark
                            bx: dctx.x; by: dctx.y
                            shadowAmt: 0
                            flatInner: 1
                            rimTint: 1
                            ringW: 0
                            cornerR: 14 * dctx.k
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
                            cornerR: 14 * dctx.k
                            dark: dctx.dark
                            tint: root.bar ? root.bar.menuBorderColor : "#8A9AB5"
                        }

                        // Opens with its top-RIGHT corner under the pointer (the menu sits to the left of the click). It flips to the other side
                        // of the pointer when it would run off the screen, under the top bar, or behind a widget or the Dock.
                        function positionAt() {
                            var W = iconLayer.width, H = iconLayer.height, n = w.modelData.name;
                            var opts = [root.placeNear(width, height, clickX - width, clickY, n, W, H),
                                        root.placeNear(width, height, clickX, clickY, n, W, H),
                                        root.placeNear(width, height, clickX - width, clickY - height, n, W, H),
                                        root.placeNear(width, height, clickX, clickY - height, n, W, H)];
                            var r = opts[0];
                            for (var i = 1; i < opts.length; i++) if (opts[i].score < r.score) r = opts[i];
                            x = r.x; y = r.y;
                            ox = Math.max(0, Math.min(width, clickX - x));
                            oy = Math.max(0, Math.min(height, clickY - y));
                        }
                        // The rows are fixed when the menu opens and kept until it has finished fading out. They used to be bound to `item`,
                        // so on dismiss (item → undefined) the menu turned into the empty-desktop menu for the length of its fade-out.
                        property var menuModel: []
                        function buildModel(it) {
                            var a = dctx.app, hasDir = a.selectedItems().some(function (x) { return x.isDir; });
                            if (it && it.widget) return [{ t: "Widget Settings\u2026", k: "widgets" }];
                            if (!it) return [{ t: "New Folder", k: "newfolder" }, { t: "Add Folder to Desktop\u2026", k: "link" },
                                             { t: "sep" }, { t: "Edit Widgets\u2026", k: "editwidgets" }, { t: "Desktop Settings\u2026", k: "settings" }, { t: "Change Wallpaper\u2026", k: "wallpaper" }];
                            var m = [{ t: "Open", k: "open" }];
                            if (a.selectionCount <= 1) { m.push({ t: "Quick Preview", k: "ql" }); m.push({ t: "Rename\u2026", k: "rename" }); }
                            if (hasDir) { m.push({ t: "sep" }); m.push({ t: "colors" }); m.push({ t: "Folder Icon\u2026", k: "glyph" }); m.push({ t: "Folder Emoji\u2026", k: "emoji" }); }
                            m.push({ t: "sep" });
                            if (a.selectionCount <= 1) m.push({ t: "Copy Path", k: "copy" });
                            m.push({ t: "Move to Trash", k: "trash", danger: true });
                            m.push({ t: "sep" }); m.push({ t: "New Folder", k: "newfolder" });
                            return m;
                        }
                        function show(it, mx, my) {
                            outA.stop(); inA.stop();
                            prog = 0; closing = false; placed = false; hot = -1;
                            menuModel = buildModel(it);
                            item = it;
                            clickX = mx; clickY = my;
                            Qt.callLater(function () {
                                if (!dctx.open) return;
                                dctx.positionAt();
                                dctx.placed = true;
                                if (!dctx.liquid || menuSnap.hasContent) dctx.reveal(); else revealT.restart();
                            });
                        }
                        // opens once it's in place and the still of the screen is in (or didn't come)
                        function reveal() {
                            if (!open || !placed || inA.running || prog > 0) return;
                            revealT.stop();
                            inA.start();
                            forceActiveFocus();
                        }
                        Timer { id: revealT; interval: 150; onTriggered: dctx.reveal() }
                        function close() {
                            if (!open) return;
                            item = undefined;
                            closing = true;
                            inA.stop(); outA.start();
                        }
                        // the row under a point on the screen, for letting go of the right button on it; -1 for none
                        function rowAt(mx, my) {
                            if (!open || !placed) return -1;
                            var r = col.childAt(mx - x - col.x, my - y - col.y);
                            return r && r.modelData && r.modelData.k ? r.index : -1;
                        }
                        function step(d) {   // the next row the arrow keys land on, skipping separators and the colour dots
                            var n = menuModel.length;
                            for (var i = 1; i <= n; i++) {
                                var j = ((hot < 0 ? (d > 0 ? -1 : 0) : hot) + d * i + n * 2) % n;
                                if (menuModel[j].k) { hot = j; return; }
                            }
                        }
                        Keys.onPressed: ev => {
                            if (ev.key === Qt.Key_Escape) close();
                            else if (ev.key === Qt.Key_Down || ev.key === Qt.Key_Tab) step(1);
                            else if (ev.key === Qt.Key_Up || ev.key === Qt.Key_Backtab) step(-1);
                            else if ((ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter || ev.key === Qt.Key_Space) && hot >= 0) run(menuModel[hot].k);
                            else return;
                            ev.accepted = true;
                        }
                        function run(k) {
                            if (!dctx.open) return;   // a second click while it fades out ran New Folder (and the others) again
                            var a = dctx.app, it = dctx.item, sel = a.selectedItems();
                            dctx.close();
                            if (k === "open" && it) { for (var i = 0; i < sel.length; i++) a.openItem(sel[i]); }
                            else if (k === "ql" && it) { if (it.kind === "Image") picSheet.begin(it); else previewSheet.begin(it); }
                            else if (k === "rename" && it) renameSheet.begin(it);
                            else if (k === "link") linkSheet.begin();
                            else if (k === "settings" && a.dock) a.dock.openPrefs("dock");
                            else if (k === "widgets" && a.dock) a.dock.openPrefs("widgets");
                            else if (k === "editwidgets" && a.wgrid) { a.wgrid.editing = true; a.wgrid.openGallery(); }
                            else if (k === "glyph") glyphSheet.begin(sel.filter(function (s2) { return s2.isDir; }).map(function (s2) { return s2.path; }));
                            else if (k === "emoji") emojiSheet.begin(sel.filter(function (s2) { return s2.isDir; }));
                            else if (k.indexOf("color:") === 0) {
                                var dirs = sel.filter(function (s2) { return s2.isDir; }).map(function (s2) { return s2.path; });
                                a.setFolderColor(dirs, k.substring(6));
                            }
                            else if (k === "copy" && it) Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | wl-copy", "sh", it.path]);
                            else if (k === "trash" && it) {
                                w.flyToTrash(sel, 0, 0, dctx.clickX, dctx.clickY);      // the same fly-into-the-Trash as a drag and drop
                                a.trashMany(sel.map(function (s) { return s.path; }));
                            }
                            else if (k === "newfolder") a.newFolder();
                            else if (k === "wallpaper" && a.dock) a.dock.openPrefs("wallpaper");
                        }
                        Column {
                            id: col
                            x: dctx.pad; y: dctx.pad; width: dctx.width - 2 * dctx.pad
                            Repeater {
                                model: dctx.menuModel
                                delegate: Item {
                                    id: mrow
                                    required property var modelData
                                    required property int index
                                    readonly property bool sep: modelData.t === "sep"
                                    readonly property bool colors: modelData.t === "colors"
                                    width: parent.width
                                    height: sep ? Math.round(11 * dctx.k) : (colors ? Math.round(30 * dctx.k) : Math.round(22 * dctx.k))
                                    Rectangle {
                                        visible: mrow.sep
                                        x: 10 * dctx.k; y: 4 * dctx.k; width: parent.width - 20 * dctx.k; height: 1
                                        color: dctx.dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.12)
                                    }
                                    Rectangle {
                                        visible: !mrow.sep && !mrow.colors && dctx.hot === mrow.index
                                        x: 4 * dctx.k; width: parent.width - 8 * dctx.k; height: parent.height - 2 * dctx.k; y: dctx.k
                                        radius: 8 * dctx.k
                                        color: dctx.app.accent
                                    }
                                    // folder colour dots
                                    Row {
                                        visible: mrow.colors
                                        anchors.centerIn: parent
                                        spacing: Math.round(6 * dctx.k)
                                        Repeater {
                                            model: dctx.app.folderSwatches
                                            delegate: Item {
                                                id: sw
                                                required property var modelData
                                                width: Math.round(16 * dctx.k); height: width
                                                Rectangle {
                                                    anchors.fill: parent; radius: width / 2
                                                    color: sw.modelData.name === "none" ? "transparent" : sw.modelData.color
                                                    border.width: sw.modelData.name === "none" ? 1.5 : 1
                                                    border.color: sw.modelData.name === "none" ? (dctx.dark ? Qt.rgba(1, 1, 1, 0.55) : Qt.rgba(0, 0, 0, 0.4)) : Qt.rgba(0, 0, 0, 0.22)
                                                    scale: swMa.containsMouse ? 1.18 : 1
                                                    Behavior on scale { NumberAnimation { duration: 90 } }
                                                    Rectangle {   // the "no colour" dot is a ring with a slash
                                                        visible: sw.modelData.name === "none"
                                                        anchors.centerIn: parent
                                                        width: parent.width * 0.9; height: 1.5; rotation: -45
                                                        color: dctx.dark ? Qt.rgba(1, 1, 1, 0.55) : Qt.rgba(0, 0, 0, 0.4)
                                                    }
                                                }
                                                MouseArea { id: swMa; anchors.fill: parent; hoverEnabled: true; enabled: dctx.open; onClicked: dctx.run("color:" + sw.modelData.name) }
                                            }
                                        }
                                    }
                                    Text { textFormat: Text.PlainText
                                        visible: !mrow.sep && !mrow.colors
                                        x: 11 * dctx.k; anchors.verticalCenter: parent.verticalCenter
                                        text: I18n.tr(mrow.modelData.t)
                                        color: dctx.hot === mrow.index ? ColorUtil.ink(dctx.app.accent)
                                               : (mrow.modelData.danger ? "#FF453A" : (dctx.dark ? Qt.rgba(1, 1, 1, 0.92) : Qt.rgba(0, 0, 0, 0.86)))
                                        font.family: dctx.app.fam; font.pixelSize: Math.max(9, Math.round(13 * dctx.k))
                                    }
                                    MouseArea {
                                        id: mMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        enabled: dctx.open && !mrow.sep && !mrow.colors
                                        onEntered: dctx.hot = mrow.index
                                        onExited: if (dctx.hot === mrow.index) dctx.hot = -1
                                        onClicked: dctx.run(mrow.modelData.k)
                                    }
                                }
                            }
                        }
                    }
                }
                // ── the sheets: Rename, Quick Preview, Folder Icon, Folder Emoji, Add Folder ──
                // Their own layer above the windows, like the right-click menu: in this window (under the windows and the widgets) a sheet
                // opened behind whatever covered the middle of the screen. One at a time; a press outside it or Escape closes it. The glass
                // is over a still of the screen taken as one opens. Hidden while a sheet's file dialog is up, so the dialog is usable.
                PanelWindow {
                    id: sheetWin
                    RightClickGuard {}
                    screen: w.modelData
                    visible: w.sheetShown && !root.picking
                    anchors { top: true; bottom: true; left: true; right: true }
                    exclusionMode: ExclusionMode.Ignore
                    color: "transparent"
                    WlrLayershell.namespace: "yukidesksheet"
                    WlrLayershell.layer: WlrLayer.Top
                    WlrLayershell.keyboardFocus: w.sheetOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
                    // a sheet waits for the still (or does without it after a moment)
                    readonly property bool snapReady: sheetSnap.hasContent || snapLate.late
                    Capture {
                        id: sheetSnap
                        width: sheetWin.width; height: sheetWin.height
                        opacity: 0
                        source: sheetWin.visible ? w.modelData : null
                        live: false
                        paintCursor: false
                    }
                    Timer {
                        id: snapLate
                        property bool late: false
                        interval: 250
                        running: sheetWin.visible
                        onRunningChanged: if (running) late = false
                        onTriggered: late = true
                    }
                    Item {
                        id: sheetKeys
                        anchors.fill: parent
                        focus: true
                        Keys.onEscapePressed: w.closeSheets()

                        // click outside a sheet closes it
                        MouseArea {
                            anchors.fill: parent
                            z: 55
                            visible: w.sheetOpen
                            enabled: w.sheetOpen && !root.picking
                            acceptedButtons: Qt.AllButtons
                            onPressed: w.closeSheets()
                        }

                        // ───────── Rename ─────────
                        DesktopSheet {
                            id: renameSheet
                            z: 60
                            property var item: null
                            title: I18n.tr("Rename")
                            backdrop: sheetSnap
                            ready: sheetWin.snapReady
                            glass: root.dock
                            dark: root.darkMode
                            fam: root.fam
                            k: root.dock ? root.dock.labelK : 1
                            contentW: 340; contentH: 56
                            onCloseRequested: open = false
                            function begin(it) {
                                item = it;
                                w.placeSheet(renameSheet);
                                var c = w.iconCenter(it);
                                ox = c.x - x; oy = c.y - y;
                                nameIn.text = it.name;
                                open = true;
                                Qt.callLater(function () { nameIn.forceActiveFocus(); nameIn.selectAll(); });
                            }
                            function commit() {
                                var it = item, t = nameIn.text.trim();
                                if (t.indexOf("/") >= 0 || t === "." || t === "..") return;   // "../x" moved the file off the desktop: stay open to fix it
                                open = false;
                                if (!it || t === "" || t === it.name) return;
                                Quickshell.execDetached(["sh", "-c", "if [ ! -e \"$2/$3\" ] && [ ! -L \"$2/$3\" ]; then mv -- \"$1\" \"$2/$3\"; fi", "sh", it.path, root.dir, t]);
                                rescan.restart();
                            }
                            Rectangle {
                                x: Math.round(16 * renameSheet.k); y: Math.round(2 * renameSheet.k)
                                width: renameSheet.width - 2 * x; height: Math.round(36 * renameSheet.k)
                                radius: Math.round(11 * renameSheet.k)
                                color: root.darkMode ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.07)
                                TextInput {
                                    id: nameIn
                                    anchors.fill: parent; anchors.leftMargin: Math.round(12 * renameSheet.k); anchors.rightMargin: Math.round(12 * renameSheet.k)
                                    verticalAlignment: TextInput.AlignVCenter
                                    color: root.darkMode ? "white" : "#1d1d1f"
                                    selectionColor: root.accent; selectedTextColor: root.onAccent
                                    font.family: root.fam; font.pixelSize: Math.max(10, Math.round(14 * renameSheet.k))
                                    selectByMouse: true
                                    clip: true
                                    onAccepted: renameSheet.commit()
                                    Keys.onEscapePressed: renameSheet.open = false
                                }
                            }
                        }

                        // ───────── Quick Preview ─────────
                        DesktopSheet {
                            id: previewSheet
                            z: 60
                            property var item: null
                            title: I18n.tr("Quick Preview")
                            backdrop: sheetSnap
                            ready: sheetWin.snapReady
                            glass: root.dock
                            dark: root.darkMode
                            fam: root.fam
                            k: root.dock ? root.dock.labelK : 1
                            contentW: 400
                            // The size is fixed when the sheet opens. The rows used to arrive (and the sheet grow) AFTER it had opened, which
                            // rebuilt the whole glass (canvases, mask, blur) in the middle of the animation. Now the sheet waits for the
                            // file info (a few ms), sizes itself once, then opens.
                            property int lockedRows: 4
                            property bool pending: false
                            contentH: 96 + lockedRows * 20 + 18
                            onCloseRequested: open = false
                            function begin(it) {
                                item = it;
                                pending = true;
                                pvWait.restart();
                                root.loadInfo(it);           // root.info is reset here; openNow() runs from onInfoChanged once it is filled
                            }
                            function openNow() {
                                if (!pending) return;
                                pending = false; pvWait.stop();
                                lockedRows = pvRows.length;
                                w.placeSheet(previewSheet);
                                var c = w.iconCenter(item);
                                ox = c.x - x; oy = c.y - y;
                                open = true;
                            }
                            Timer { id: pvWait; interval: 400; onTriggered: previewSheet.openNow() }
                            Connections { target: root; function onInfoChanged() { if (previewSheet.pending && root.info && root.info.ready) previewSheet.openNow(); } }
                            // rows of "label / value"
                            readonly property var pvRows: {
                                var it = item, f = root.info, r = [];
                                if (!it) return r;
                                var n = Number(f.extra);
                                r.push([I18n.tr("Size"), it.isDir ? (f.ready ? n + " " + (n === 1 ? I18n.tr("item") : I18n.tr("items")) : "—") : root.humanSize(f.size)]);
                                r.push([I18n.tr("Created"), root.fmtDate(f.birth)]);
                                r.push([I18n.tr("Modified"), root.fmtDate(f.mod)]);
                                if (it.kind === "Image" && probe.status === Image.Ready) r.push([I18n.tr("Dimensions"), probe.implicitWidth + " × " + probe.implicitHeight]);
                                r.push([I18n.tr("Where"), root.dir]);
                                if (f.link) r.push([I18n.tr("Links to"), f.link]);
                                if (f.perms) r.push([I18n.tr("Permissions"), f.perms + (f.owner ? "  •  " + f.owner : "")]);
                                return r;
                            }
                            Image { id: probe; visible: false; asynchronous: true; source: previewSheet.item && previewSheet.item.kind === "Image" ? root.fileUrl(previewSheet.item.path) : "" }
                            Item {
                                anchors.fill: parent
                                Image {
                                    id: pvIcon
                                    x: Math.round(18 * previewSheet.k); y: Math.round(2 * previewSheet.k)
                                    width: Math.round(76 * previewSheet.k); height: width
                                    asynchronous: true; smooth: true; mipmap: true
                                    fillMode: previewSheet.item && previewSheet.item.kind === "Image" ? Image.PreserveAspectCrop : Image.PreserveAspectFit
                                    sourceSize: Qt.size(256, 256)
                                    source: previewSheet.item ? root.iconSourceFor(previewSheet.item) : ""
                                }
                                Column {
                                    x: pvIcon.x + pvIcon.width + Math.round(16 * previewSheet.k)
                                    y: Math.round(8 * previewSheet.k)
                                    width: previewSheet.width - x - Math.round(18 * previewSheet.k)
                                    spacing: Math.round(4 * previewSheet.k)
                                    Text { textFormat: Text.PlainText
                                        width: parent.width
                                        text: previewSheet.item ? (previewSheet.item.isApp ? previewSheet.item.name.replace(/\.desktop$/i, "") : previewSheet.item.name) : ""
                                        color: previewSheet.fg
                                        font.family: root.fam; font.weight: Font.DemiBold; font.pixelSize: Math.max(11, Math.round(15 * previewSheet.k))
                                        wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideMiddle
                                    }
                                    Text { textFormat: Text.PlainText
                                        width: parent.width
                                        text: previewSheet.item ? root.kindOf(previewSheet.item, root.info) : ""
                                        color: previewSheet.fg2
                                        font.family: root.fam; font.pixelSize: Math.max(9, Math.round(12 * previewSheet.k))
                                        elide: Text.ElideRight
                                    }
                                }
                                Column {
                                    x: Math.round(18 * previewSheet.k)
                                    y: Math.round(92 * previewSheet.k)
                                    width: previewSheet.width - 2 * x
                                    spacing: 0
                                    Repeater {
                                        model: previewSheet.pvRows
                                        delegate: Item {
                                            id: pr
                                            required property var modelData
                                            width: parent.width; height: Math.round(20 * previewSheet.k)
                                            Text { textFormat: Text.PlainText
                                                width: Math.round(88 * previewSheet.k)
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: pr.modelData[0]
                                                color: previewSheet.fg2
                                                font.family: root.fam; font.pixelSize: Math.max(9, Math.round(12 * previewSheet.k))
                                            }
                                            Text { textFormat: Text.PlainText
                                                x: Math.round(92 * previewSheet.k)
                                                width: parent.width - x
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: pr.modelData[1]
                                                color: previewSheet.fg
                                                font.family: root.fam; font.pixelSize: Math.max(9, Math.round(12 * previewSheet.k))
                                                elide: Text.ElideMiddle
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ───────── Quick Preview of a picture ─────────
                        // Light weight on purpose (see PictureSheet.qml): the glass sheet repaints CPU canvases whenever it changes size, which
                        // is what made big pictures lag.
                        PictureSheet {
                            id: picSheet
                            z: 60
                            backdrop: sheetSnap
                            ready: sheetWin.snapReady
                            glass: root.dock
                            dark: root.darkMode
                            fam: root.fam
                            k: root.dock ? root.dock.labelK : 1
                            maxW: w.width * 0.30 - 2 * pad
                            maxH: w.height * 0.30 - headH - pad - Math.round(2 * k)
                            property bool pending: false
                            onCloseRequested: open = false
                            function begin(it) {
                                item = it;
                                var url = root.fileUrl(it.path);
                                pending = true;
                                pendTimer.restart();
                                freeTimer.stop();
                                if (source === url && loaded) { openNow(); return; }
                                if (source === url && status === Image.Error) { fallback(); return; }
                                source = url;                       // opens from onPictureReady once it has been decoded
                            }
                            function openNow() {
                                pending = false; pendTimer.stop();
                                w.placeSheet(picSheet);
                                open = true;
                            }
                            // a picture that cannot be read (or takes far too long) falls back to the info card
                            function fallback() {
                                var it = item;
                                pending = false; pendTimer.stop();
                                if (it) previewSheet.begin(it);
                            }
                            onPictureReady: if (pending) openNow()
                            onPictureFailed: if (pending) fallback()
                            Timer { id: pendTimer; interval: 3000; onTriggered: picSheet.fallback() }
                            // once it has closed, let go of the picture so it does not stay in memory
                            Timer { id: freeTimer; interval: 600; onTriggered: if (!picSheet.open && !picSheet.pending) picSheet.source = "" }
                            onOpenChanged: { if (open) freeTimer.stop(); else freeTimer.restart(); }
                        }

                        // ───────── Folder Icon (pick the symbol on a folder) ─────────
                        DesktopSheet {
                            id: glyphSheet
                            z: 60
                            property var paths: []
                            readonly property int cols: 6
                            readonly property var cells: [""].concat(root.glyphList)
                            readonly property int rows: Math.ceil(cells.length / cols)
                            // the folder colour the previews are drawn in (that of the first chosen folder)
                            readonly property string tint: paths.length > 0 ? (root.folderColors[paths[0]] || "") : ""
                            // the folder's own picture, and (one folder chosen) the files in it to take one from, pictures first
                            readonly property string pic: paths.length > 0 ? (root.folderPics[paths[0]] || "") : ""
                            readonly property bool one: paths.length === 1
                            property var files: []
                            property var thumbs: ({})          // video → its still
                            property bool listed: false
                            readonly property int fileRows: Math.min(2, Math.max(1, Math.ceil(files.length / cols)))
                            title: I18n.tr("Folder Icon")
                            backdrop: sheetSnap
                            ready: sheetWin.snapReady
                            glass: root.dock
                            dark: root.darkMode
                            fam: root.fam
                            k: root.dock ? root.dock.labelK : 1
                            contentW: cols * 64 + 28
                            contentH: rows * 76 + 14 + (one ? 24 + fileRows * 76 : 0) + 44
                            onCloseRequested: open = false
                            function begin(p) {
                                if (!p || p.length === 0) return;
                                paths = p;
                                files = []; thumbs = ({}); listed = false;
                                if (p.length === 1) { filesProc.running = false; filesProc.command = filesProc.cmd.concat([p[0]]); filesProc.running = true; }
                                w.placeSheet(glyphSheet);
                                ox = width / 2; oy = height / 2;
                                open = true;
                            }
                            function pick(g) { root.setFolderGlyph(paths, g); open = false; }
                            function usePic(f) { if (thumbs[f]) root.keepPicture(paths, thumbs[f]); else root.setFolderPic(paths, f); open = false; }
                            function choosePicture() { root.pickPicture(paths); open = false; }
                            Process {
                                id: filesProc
                                // the folder first (a late answer for another folder is ignored), every file, then a still of each video, made into
                                // the wallpaper picker's cache under the same names, so either one's stills serve both
                                readonly property var cmd: ["sh", "-c", "printf 'D\\t%s\\n' \"$1\"; cd -- \"$1\" || exit; "
                                    + "find -L . -mindepth 1 -maxdepth 1 ! -name '.*' ! -type d -printf 'F\\t%f\\n' | sort -f; printf 'E\\n'; "
                                    + "tc=\"$HOME/.cache/yukishell/thumbs\"; mkdir -p \"$tc\"; "
                                    + "find -L . -mindepth 1 -maxdepth 1 ! -name '.*' -type f -printf '%f\\n' | grep -iE '[.](mp4|webm|mkv|mov|m4v)$' | sort -f | head -n 48 | "
                                    + "while IFS= read -r f; do v=\"$1/$f\"; t=\"$tc/$(printf '%s:%s' \"$v\" \"$(stat -c %Y \"$v\" 2>/dev/null)\" | md5sum | cut -c1-16).jpg\"; "
                                    + "[ -s \"$t\" ] || nice -n 15 ffmpeg -loglevel error -y -ss 1 -i \"$v\" -frames:v 1 -vf 'scale=360:-2' \"$t\" </dev/null >/dev/null 2>&1; "
                                    + "[ -s \"$t\" ] && printf 'T\\t%s\\t%s\\n' \"$f\" \"$t\"; done", "sh"]
                                property string dir: ""
                                property var acc: []
                                stdout: SplitParser {
                                    onRead: data => {
                                        var c = data.split("\t");
                                        if (c[0] === "D") { filesProc.dir = c[1]; filesProc.acc = []; return; }
                                        if (filesProc.dir !== glyphSheet.paths[0]) return;
                                        var d = filesProc.dir;
                                        if (c[0] === "F") { var a = filesProc.acc; a.push(c[1]); filesProc.acc = a; }
                                        else if (c[0] === "E") {   // pictures, then videos, then the rest
                                            var l = filesProc.acc;
                                            var rest = l.filter(function (x) { return !root.isPicturePath(x) && !root.isVideoPath(x); });
                                            l = l.filter(root.isPicturePath).concat(l.filter(root.isVideoPath)).concat(rest);
                                            glyphSheet.files = l.slice(0, 48).map(function (x) { return d + "/" + x; });
                                            glyphSheet.listed = true;
                                        } else if (c[0] === "T") {
                                            var m = Object.assign({}, glyphSheet.thumbs);
                                            m[d + "/" + c[1]] = c[2];
                                            glyphSheet.thumbs = m;
                                        }
                                    }
                                }
                            }
                            Grid {
                                id: glyphGrid
                                x: Math.round(14 * glyphSheet.k); y: Math.round(4 * glyphSheet.k)
                                columns: glyphSheet.cols
                                Repeater {
                                    model: glyphSheet.cells
                                    delegate: Item {
                                        id: gcell
                                        required property string modelData
                                        width: Math.round(64 * glyphSheet.k); height: Math.round(76 * glyphSheet.k)
                                        readonly property string src: modelData === "" ? "" : root.glyphIcon(glyphSheet.tint, modelData)
                                        readonly property bool current: glyphSheet.paths.length > 0 && glyphSheet.pic === "" && (root.folderGlyphs[glyphSheet.paths[0]] || "") === modelData
                                        Rectangle {
                                            anchors.fill: parent; anchors.margins: Math.round(2 * glyphSheet.k)
                                            radius: Math.round(10 * glyphSheet.k)
                                            color: gMa.containsMouse ? (glyphSheet.dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.09)) : "transparent"
                                            border.width: gcell.current ? 2 : 0
                                            border.color: root.accent
                                        }
                                        Image {
                                            x: Math.round((parent.width - width) / 2); y: Math.round(8 * glyphSheet.k)
                                            width: Math.round(40 * glyphSheet.k); height: width
                                            sourceSize: Qt.size(width * 2, height * 2)
                                            asynchronous: true; cache: true; smooth: true
                                            fillMode: Image.PreserveAspectFit
                                            source: gcell.modelData !== "" ? gcell.src
                                                : ((glyphSheet.tint !== "" && root.colorFolderIcon(glyphSheet.tint) !== "") ? root.colorFolderIcon(glyphSheet.tint)
                                                   : (root.dock && root.dock.iconSrc ? root.dock.iconSrc("folder") : Quickshell.iconPath("folder")))
                                        }
                                        Text { textFormat: Text.PlainText
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            y: Math.round(52 * glyphSheet.k)
                                            width: parent.width - 4; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                                            text: gcell.modelData === "" ? I18n.tr("Default") : gcell.modelData.charAt(0).toUpperCase() + gcell.modelData.slice(1)
                                            color: glyphSheet.fg2
                                            font.family: root.fam; font.pixelSize: Math.max(8, Math.round(11 * glyphSheet.k))
                                        }
                                        MouseArea { id: gMa; anchors.fill: parent; hoverEnabled: true; onClicked: glyphSheet.pick(gcell.modelData) }
                                    }
                                }
                            }
                            Text { textFormat: Text.PlainText
                                visible: glyphSheet.one
                                x: Math.round(20 * glyphSheet.k); y: glyphGrid.y + glyphGrid.height + Math.round(4 * glyphSheet.k)
                                text: I18n.tr("From This Folder")
                                color: glyphSheet.fg2
                                font.family: root.fam; font.pixelSize: Math.max(9, Math.round(12 * glyphSheet.k)); font.weight: Font.DemiBold
                            }
                            Flickable {   // two rows at most; more scroll
                                WheelScroll {}
                                id: filesFlick
                                visible: glyphSheet.one
                                x: glyphGrid.x; y: glyphGrid.y + glyphGrid.height + Math.round(24 * glyphSheet.k)
                                width: glyphGrid.width; height: glyphSheet.fileRows * Math.round(76 * glyphSheet.k)
                                clip: true
                                contentHeight: filesGrid.height
                                boundsBehavior: Flickable.StopAtBounds
                                Grid {
                                    id: filesGrid
                                    columns: glyphSheet.cols
                                    Repeater {
                                        model: glyphSheet.files
                                        delegate: Item {
                                            id: fcell
                                            required property string modelData
                                            width: Math.round(64 * glyphSheet.k); height: Math.round(76 * glyphSheet.k)
                                            Rectangle {
                                                anchors.fill: parent; anchors.margins: Math.round(2 * glyphSheet.k)
                                                radius: Math.round(10 * glyphSheet.k)
                                                color: fMa.containsMouse ? (glyphSheet.dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.09)) : "transparent"
                                                // a video's folder picture is a copy of its still, under the same name
                                                readonly property string still: glyphSheet.thumbs[fcell.modelData] || ""
                                                border.width: glyphSheet.pic === fcell.modelData || (still !== "" && glyphSheet.pic.endsWith(still.substring(still.lastIndexOf("/")))) ? 2 : 0
                                                border.color: root.accent
                                            }
                                            Image {
                                                x: Math.round((parent.width - width) / 2); y: Math.round(8 * glyphSheet.k)
                                                width: Math.round(40 * glyphSheet.k); height: width
                                                sourceSize: Qt.size(width * 2, height * 2)
                                                asynchronous: true; cache: true; smooth: true
                                                fillMode: Image.PreserveAspectFit
                                                source: glyphSheet.thumbs[fcell.modelData] ? root.fileUrl(glyphSheet.thumbs[fcell.modelData]) : root.pathIcon(fcell.modelData)
                                            }
                                            Text { textFormat: Text.PlainText
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                y: Math.round(52 * glyphSheet.k)
                                                width: parent.width - 4; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideMiddle
                                                text: fcell.modelData.substring(fcell.modelData.lastIndexOf("/") + 1)
                                                color: glyphSheet.fg2
                                                font.family: root.fam; font.pixelSize: Math.max(8, Math.round(11 * glyphSheet.k))
                                            }
                                            MouseArea { id: fMa; anchors.fill: parent; hoverEnabled: true; onClicked: glyphSheet.usePic(fcell.modelData) }
                                        }
                                    }
                                }
                            }
                            Text { textFormat: Text.PlainText
                                visible: glyphSheet.one && glyphSheet.listed && glyphSheet.files.length === 0
                                anchors.centerIn: filesFlick
                                text: I18n.tr("No files in this folder")
                                color: glyphSheet.fg2
                                font.family: root.fam; font.pixelSize: Math.max(9, Math.round(12 * glyphSheet.k))
                            }
                            Rectangle {
                                x: Math.round(18 * glyphSheet.k)
                                y: (glyphSheet.one ? filesFlick.y + filesFlick.height : glyphGrid.y + glyphGrid.height) + Math.round(8 * glyphSheet.k)
                                width: cpText.implicitWidth + Math.round(28 * glyphSheet.k); height: Math.round(28 * glyphSheet.k)
                                radius: Math.round(11 * glyphSheet.k)
                                color: cpMa.pressed ? (root.darkMode ? Qt.rgba(1, 1, 1, 0.26) : Qt.rgba(0, 0, 0, 0.16))
                                                    : (root.darkMode ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.09))
                                Text { textFormat: Text.PlainText
                                    id: cpText
                                    anchors.centerIn: parent
                                    text: I18n.tr("Choose Picture…")
                                    color: glyphSheet.fg
                                    font.family: root.fam; font.pixelSize: Math.max(10, Math.round(13 * glyphSheet.k))
                                }
                                MouseArea { id: cpMa; anchors.fill: parent; onClicked: glyphSheet.choosePicture() }
                            }
                        }

                        // ───────── Folder Emoji (put any emoji on a folder) ─────────
                        // A live preview of the folder on top, a search / paste bar, the category tabs and the full emoji set. Tapping an emoji puts it
                        // on the folder at once (tap the chosen one again, or "Remove Emoji", to take it off). The sheet stays open until Done.
                        DesktopSheet {
                            id: emojiSheet
                            z: 60
                            property var items: []
                            property var paths: []
                            property int cat: 0
                            property string query: ""
                            readonly property bool searching: query !== ""
                            readonly property string current: paths.length > 0 ? (root.folderEmoji[paths[0]] || "") : ""
                            readonly property var catIcons: ["😀", "👋", "🐻", "🍔", "✈️", "⚽", "💡", "🔣", "🏳️"]
                            readonly property var shown: {
                                var out = [], L = EmojiData.list, q = query.toLowerCase();
                                for (var i = 0; i < L.length; i++) {
                                    if (q !== "" ? L[i][4].indexOf(q) >= 0 : L[i][3] === cat) out.push(L[i][0]);
                                }
                                return out;
                            }
                            readonly property color hoverBg: dark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.08)
                            readonly property color pillBg: dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.07)
                            title: I18n.tr("Folder Emoji")
                            backdrop: sheetSnap
                            ready: sheetWin.snapReady
                            glass: root.dock
                            dark: root.darkMode
                            fam: root.fam
                            k: root.dock ? root.dock.labelK : 1
                            contentW: 372
                            contentH: 424
                            onCloseRequested: open = false
                            function begin(list) {
                                if (!list || list.length === 0) return;
                                items = list;
                                paths = list.map(function (it) { return it.path; });
                                cat = 0; query = ""; emojiIn.text = "";
                                w.placeSheet(emojiSheet);
                                ox = width / 2; oy = height / 2;
                                open = true;
                                Qt.callLater(function () { emojiIn.forceActiveFocus(); });
                            }
                            function apply(e) { root.setFolderEmoji(paths, e); }
                            function tap(e) { apply(current === e ? "" : e); }
                            function pasteIn() { if (!pasteProc.running) pasteProc.running = true; }
                            Process {
                                id: pasteProc
                                command: ["sh", "-c", "wl-paste -n 2>/dev/null | head -c 96"]
                                stdout: StdioCollector {
                                    onStreamFinished: {
                                        var e = root.firstEmoji(text);
                                        if (e !== "") { emojiSheet.apply(e); emojiIn.text = ""; emojiSheet.query = ""; }
                                    }
                                }
                            }

                            // ── live preview ──
                            Item {
                                id: hero
                                x: 0; y: 0; width: parent.width; height: Math.round(104 * emojiSheet.k)
                                readonly property real isz: Math.round(68 * emojiSheet.k)
                                Image {
                                    id: heroImg
                                    x: Math.round((parent.width - width) / 2); y: Math.round(2 * emojiSheet.k)
                                    width: hero.isz; height: hero.isz
                                    sourceSize: Qt.size(width * 2, height * 2)
                                    asynchronous: true; cache: true; smooth: true; mipmap: true
                                    fillMode: Image.PreserveAspectFit
                                    source: emojiSheet.items.length > 0 ? root.iconSourceFor(emojiSheet.items[0]) : ""
                                }
                                Text { textFormat: Text.PlainText
                                    visible: emojiSheet.current !== ""
                                    x: heroImg.x + Math.round((heroImg.width - width) / 2)
                                    y: heroImg.y + Math.round(heroImg.height * 0.30)
                                    text: emojiSheet.current
                                    font.pixelSize: Math.round(hero.isz * 0.46)
                                    renderType: Text.QtRendering
                                }
                                Text { textFormat: Text.PlainText
                                    x: Math.round(24 * emojiSheet.k); y: heroImg.y + hero.isz + Math.round(6 * emojiSheet.k)
                                    width: parent.width - 2 * x
                                    horizontalAlignment: Text.AlignHCenter
                                    elide: Text.ElideMiddle
                                    text: emojiSheet.items.length > 1 ? (emojiSheet.items.length + " " + I18n.tr("folders"))
                                                                      : (emojiSheet.items.length === 1 ? emojiSheet.items[0].name : "")
                                    color: emojiSheet.fg2
                                    font.family: root.fam; font.pixelSize: Math.max(9, Math.round(12 * emojiSheet.k))
                                }
                            }

                            // ── search / paste bar ──
                            Rectangle {
                                id: emojiBar
                                x: Math.round(16 * emojiSheet.k); y: Math.round(108 * emojiSheet.k)
                                width: emojiSheet.width - 2 * x - pasteBtn.width - Math.round(8 * emojiSheet.k)
                                height: Math.round(34 * emojiSheet.k)
                                radius: height / 2
                                color: emojiSheet.pillBg
                                border.width: emojiIn.activeFocus ? 1.5 : 0
                                border.color: root.accent
                                TextInput {
                                    id: emojiIn
                                    anchors.fill: parent; anchors.leftMargin: Math.round(16 * emojiSheet.k); anchors.rightMargin: Math.round(16 * emojiSheet.k)
                                    verticalAlignment: TextInput.AlignVCenter
                                    color: root.darkMode ? "white" : "#1d1d1f"
                                    selectionColor: root.accent; selectedTextColor: root.onAccent
                                    font.family: root.fam; font.pixelSize: Math.max(10, Math.round(14 * emojiSheet.k))
                                    selectByMouse: true
                                    clip: true
                                    // plain words search the emoji by name; an emoji typed or pasted here goes onto the folder
                                    onTextEdited: {
                                        var t = text;
                                        if (/^[\x00-\x7f]*$/.test(t)) { emojiSheet.query = t.trim(); }
                                        else {
                                            var e = root.firstEmoji(t);
                                            if (e !== "") emojiSheet.apply(e);
                                            text = ""; emojiSheet.query = "";
                                        }
                                    }
                                    Keys.onEscapePressed: emojiSheet.open = false
                                    onAccepted: emojiSheet.open = false
                                    Text { textFormat: Text.PlainText
                                        visible: emojiIn.text === ""
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: I18n.tr("Search, or paste an emoji")
                                        color: emojiSheet.fg2
                                        font: emojiIn.font
                                    }
                                }
                            }
                            Rectangle {
                                id: pasteBtn
                                x: emojiSheet.width - width - Math.round(16 * emojiSheet.k); y: emojiBar.y
                                width: Math.round(76 * emojiSheet.k); height: emojiBar.height
                                radius: height / 2
                                color: pbMa.pressed ? (root.darkMode ? Qt.rgba(1, 1, 1, 0.26) : Qt.rgba(0, 0, 0, 0.16))
                                                    : (pbMa.containsMouse ? (root.darkMode ? Qt.rgba(1, 1, 1, 0.20) : Qt.rgba(0, 0, 0, 0.12)) : emojiSheet.pillBg)
                                Text { textFormat: Text.PlainText
                                    anchors.centerIn: parent
                                    text: I18n.tr("Paste")
                                    color: emojiSheet.fg
                                    font.family: root.fam; font.weight: Font.Medium; font.pixelSize: Math.max(10, Math.round(13 * emojiSheet.k))
                                }
                                MouseArea { id: pbMa; anchors.fill: parent; hoverEnabled: true; onClicked: emojiSheet.pasteIn() }
                            }

                            // ── category tabs (replaced by a result count while searching) ──
                            Item {
                                id: tabs
                                x: Math.round(16 * emojiSheet.k); y: Math.round(150 * emojiSheet.k)
                                width: Math.round(340 * emojiSheet.k); height: Math.round(30 * emojiSheet.k)
                                Row {
                                    visible: !emojiSheet.searching
                                    Repeater {
                                        model: emojiSheet.catIcons
                                        delegate: Item {
                                            required property int index
                                            required property string modelData
                                            width: Math.round(340 * emojiSheet.k / 9); height: tabs.height
                                            Rectangle {
                                                anchors.centerIn: parent
                                                width: Math.round(32 * emojiSheet.k); height: Math.round(26 * emojiSheet.k); radius: height / 2
                                                color: emojiSheet.cat === index ? (root.darkMode ? Qt.rgba(1, 1, 1, 0.20) : Qt.rgba(0, 0, 0, 0.13))
                                                                                : (tbMa.containsMouse ? emojiSheet.hoverBg : "transparent")
                                            }
                                            Text { textFormat: Text.PlainText
                                                anchors.centerIn: parent
                                                text: modelData
                                                opacity: emojiSheet.cat === index ? 1 : 0.62
                                                font.pixelSize: Math.max(10, Math.round(16 * emojiSheet.k))
                                            }
                                            MouseArea { id: tbMa; anchors.fill: parent; hoverEnabled: true; onClicked: { emojiSheet.cat = index; grid.positionViewAtBeginning(); } }
                                        }
                                    }
                                }
                                Text { textFormat: Text.PlainText
                                    visible: emojiSheet.searching
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: Math.round(4 * emojiSheet.k)
                                    text: emojiSheet.shown.length === 0 ? I18n.tr("No emoji found") : (emojiSheet.shown.length + " " + I18n.tr("results"))
                                    color: emojiSheet.fg2
                                    font.family: root.fam; font.pixelSize: Math.max(9, Math.round(12 * emojiSheet.k))
                                }
                            }
                            Rectangle {
                                x: Math.round(16 * emojiSheet.k); y: Math.round(184 * emojiSheet.k)
                                width: emojiSheet.width - 2 * x; height: 1
                                color: emojiSheet.dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.09)
                            }

                            // ── the emoji ──
                            GridView {
                                WheelScroll {}
                                id: grid
                                x: Math.round(16 * emojiSheet.k); y: Math.round(190 * emojiSheet.k)
                                width: Math.round(340 * emojiSheet.k); height: Math.round(178 * emojiSheet.k)
                                clip: true
                                cellWidth: Math.round(340 * emojiSheet.k / 8); cellHeight: Math.round(38 * emojiSheet.k)
                                boundsBehavior: Flickable.StopAtBounds
                                model: emojiSheet.shown
                                delegate: Item {
                                    id: ec
                                    required property string modelData
                                    width: grid.cellWidth; height: grid.cellHeight
                                    readonly property bool chosen: emojiSheet.current === modelData
                                    Rectangle {
                                        anchors.fill: parent; anchors.margins: Math.round(2 * emojiSheet.k)
                                        radius: Math.round(9 * emojiSheet.k)
                                        color: ec.chosen ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.38) : (ecMa.containsMouse ? emojiSheet.hoverBg : "transparent")
                                        border.width: ec.chosen ? 1.5 : 0
                                        border.color: root.accent
                                    }
                                    Text { textFormat: Text.PlainText
                                        anchors.centerIn: parent
                                        text: ec.modelData
                                        font.pixelSize: Math.max(10, Math.round(22 * emojiSheet.k))
                                        renderType: Text.QtRendering
                                    }
                                    MouseArea { id: ecMa; anchors.fill: parent; hoverEnabled: true; onClicked: emojiSheet.tap(ec.modelData) }
                                }
                            }

                            // ── footer: remove / done ──
                            Rectangle {
                                id: removeBtn
                                readonly property bool live: emojiSheet.current !== ""
                                x: Math.round(16 * emojiSheet.k); y: Math.round(378 * emojiSheet.k)
                                width: Math.round(128 * emojiSheet.k); height: Math.round(34 * emojiSheet.k)
                                radius: height / 2
                                opacity: live ? 1 : 0.38
                                color: live && rmMa.containsMouse ? Qt.rgba(1, 0.27, 0.23, 0.26) : Qt.rgba(1, 0.27, 0.23, 0.14)
                                Text { textFormat: Text.PlainText
                                    anchors.centerIn: parent
                                    text: I18n.tr("Remove Emoji")
                                    color: "#FF6A5F"
                                    font.family: root.fam; font.weight: Font.Medium; font.pixelSize: Math.max(10, Math.round(13 * emojiSheet.k))
                                }
                                MouseArea { id: rmMa; anchors.fill: parent; hoverEnabled: true; enabled: removeBtn.live; onClicked: emojiSheet.apply("") }
                            }
                            Rectangle {
                                x: emojiSheet.width - width - Math.round(16 * emojiSheet.k); y: removeBtn.y
                                width: Math.round(92 * emojiSheet.k); height: removeBtn.height
                                radius: height / 2
                                color: dnMa.pressed ? Qt.darker(root.accent, 1.2) : root.accent
                                Text { textFormat: Text.PlainText
                                    anchors.centerIn: parent
                                    text: I18n.tr("Done")
                                    color: root.onAccent
                                    font.family: root.fam; font.weight: Font.DemiBold; font.pixelSize: Math.max(10, Math.round(13 * emojiSheet.k))
                                }
                                MouseArea { id: dnMa; anchors.fill: parent; onClicked: emojiSheet.open = false }
                            }
                        }

                        // ───────── Add Folder to Desktop ─────────
                        DesktopSheet {
                            id: linkSheet
                            z: 60
                            property string error: ""
                            title: I18n.tr("Add Folder to Desktop")
                            backdrop: sheetSnap
                            ready: sheetWin.snapReady
                            glass: root.dock
                            dark: root.darkMode
                            fam: root.fam
                            k: root.dock ? root.dock.labelK : 1
                            contentW: 420; contentH: 128
                            onCloseRequested: open = false
                            function begin() {
                                error = "";
                                pathIn.text = "";
                                w.placeSheet(linkSheet);
                                ox = width / 2; oy = height / 2;
                                open = true;
                                Qt.callLater(function () { pathIn.forceActiveFocus(); });
                            }
                            function commit() {
                                var t = pathIn.text.trim();
                                if (t === "") { error = I18n.tr("Type or choose a folder."); return; }
                                error = "";
                                root.linkFolder(t);
                            }
                            Connections {
                                target: root
                                function onLinkFinished(code) {
                                    if (!linkSheet.open) return;
                                    if (code === 0) linkSheet.open = false;
                                    else linkSheet.error = I18n.tr("That folder doesn't exist.");
                                }
                                function onPathPicked(p) { if (linkSheet.open) { pathIn.text = p; linkSheet.error = ""; } }
                            }
                            Text { textFormat: Text.PlainText
                                x: Math.round(18 * linkSheet.k); y: Math.round(0 * linkSheet.k)
                                text: I18n.tr("Shows the folder on your desktop as a link. The original stays where it is.")
                                width: linkSheet.width - 2 * x
                                wrapMode: Text.Wrap
                                color: linkSheet.fg2
                                font.family: root.fam; font.pixelSize: Math.max(9, Math.round(12 * linkSheet.k))
                            }
                            Rectangle {
                                id: pathBox
                                x: Math.round(18 * linkSheet.k); y: Math.round(40 * linkSheet.k)
                                width: linkSheet.width - 2 * x - chooseBtn.width - Math.round(8 * linkSheet.k)
                                height: Math.round(36 * linkSheet.k)
                                radius: Math.round(11 * linkSheet.k)
                                color: root.darkMode ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.07)
                                TextInput {
                                    id: pathIn
                                    anchors.fill: parent; anchors.leftMargin: Math.round(12 * linkSheet.k); anchors.rightMargin: Math.round(12 * linkSheet.k)
                                    verticalAlignment: TextInput.AlignVCenter
                                    color: root.darkMode ? "white" : "#1d1d1f"
                                    selectionColor: root.accent; selectedTextColor: root.onAccent
                                    font.family: root.fam; font.pixelSize: Math.max(10, Math.round(14 * linkSheet.k))
                                    selectByMouse: true
                                    clip: true
                                    onAccepted: linkSheet.commit()
                                    onTextChanged: linkSheet.error = ""
                                    Keys.onEscapePressed: linkSheet.open = false
                                    Text { textFormat: Text.PlainText
                                        visible: pathIn.text === ""
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "/home/" + (Quickshell.env("USER") || "user")
                                        color: linkSheet.fg2
                                        font: pathIn.font
                                    }
                                }
                            }
                            Rectangle {
                                id: chooseBtn
                                x: pathBox.x + pathBox.width + Math.round(8 * linkSheet.k); y: pathBox.y
                                width: Math.round(84 * linkSheet.k); height: pathBox.height
                                radius: Math.round(11 * linkSheet.k)
                                color: chMa.pressed ? (root.darkMode ? Qt.rgba(1, 1, 1, 0.26) : Qt.rgba(0, 0, 0, 0.16))
                                                    : (root.darkMode ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.09))
                                Text { textFormat: Text.PlainText
                                    anchors.centerIn: parent
                                    text: I18n.tr("Choose…")
                                    color: linkSheet.fg
                                    font.family: root.fam; font.pixelSize: Math.max(10, Math.round(13 * linkSheet.k))
                                }
                                MouseArea { id: chMa; anchors.fill: parent; onClicked: root.pickFolder() }
                            }
                            Text { textFormat: Text.PlainText
                                x: Math.round(18 * linkSheet.k); y: Math.round(88 * linkSheet.k)
                                width: linkSheet.width - 2 * x - addBtn.width - Math.round(10 * linkSheet.k)
                                text: linkSheet.error
                                color: "#FF6A5F"
                                font.family: root.fam; font.pixelSize: Math.max(9, Math.round(12 * linkSheet.k))
                                elide: Text.ElideRight
                            }
                            Rectangle {
                                id: addBtn
                                x: linkSheet.width - width - Math.round(18 * linkSheet.k); y: Math.round(84 * linkSheet.k)
                                width: Math.round(84 * linkSheet.k); height: Math.round(34 * linkSheet.k)
                                radius: Math.round(11 * linkSheet.k)
                                color: addMa.pressed ? Qt.darker(root.accent, 1.2) : root.accent
                                Text { textFormat: Text.PlainText
                                    anchors.centerIn: parent
                                    text: I18n.tr("Add")
                                    color: root.onAccent
                                    font.family: root.fam; font.weight: Font.DemiBold; font.pixelSize: Math.max(10, Math.round(13 * linkSheet.k))
                                }
                                MouseArea { id: addMa; anchors.fill: parent; onClicked: linkSheet.commit() }
                            }
                        }
                    }
                }
            }
        }
    }

    // a .desktop file's icon, read out of the file itself
    property var appIcons: ({})
    function appIcon(path) {
        // Use the Dock's icon resolver so themed and absolute Icon= values work the same way.
        if (appIconNames[path] !== undefined && dock && dock.iconSrc) return dock.iconSrc(appIconNames[path]);
        if (appIcons[path] !== undefined) return appIcons[path];
        iconQueue.push(path);
        iconTimer.restart();
        return Quickshell.iconPath("application-x-executable", true);
    }
    property var iconQueue: []
    property var appIconNames: ({})
    Timer {
        id: iconTimer
        interval: 60
        onTriggered: {
            if (root.iconQueue.length === 0) return;
            var p = root.iconQueue.shift();
            iconProc.pending = p;
            iconProc.command = ["sh", "-c", "grep -m1 '^Icon=' \"$1\" | cut -d= -f2-", "sh", p];
            iconProc.running = true;
        }
    }
    Process {
        id: iconProc
        property string pending: ""
        stdout: StdioCollector {
            onStreamFinished: {
                var name = text.trim(), m = {};
                for (var k in root.appIcons) m[k] = root.appIcons[k];
                m[iconProc.pending] = name === "" ? Quickshell.iconPath("application-x-executable", true)
                                    : (name.charAt(0) === "/" ? "file://" + name : Quickshell.iconPath(name, true));
                if (name !== "") { var nm = {}; for (var k2 in root.appIconNames) nm[k2] = root.appIconNames[k2]; nm[iconProc.pending] = name; root.appIconNames = nm; }
                root.appIcons = m;
                if (root.iconQueue.length > 0) iconTimer.restart();
            }
        }
    }
}