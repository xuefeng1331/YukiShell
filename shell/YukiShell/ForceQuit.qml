import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "I18n.js" as I18n

// Force Quit Applications: every app with a window and the memory it holds (Super+Alt+Esc, the Apple menu, Spotlight, the bar's
// system monitor, or `qs -c YukiShell ipc call forcequit toggle`). On the overlay layer with the keyboard to itself, so it also
// opens over a full-screen game that no longer answers. Quitting takes a second click: nothing the app hasn't saved survives it.
Scope {
    id: root
    property var hub: null
    readonly property var bar: hub ? hub.bar : null
    readonly property string fam: bar ? bar.fontFamily : "Open Runde"
    readonly property string boldFam: hub && hub.boldFontFamily ? hub.boldFontFamily : "Open Runde Semibold"
    readonly property color accent: bar ? bar.accent : "#0A84FF"
    readonly property real uiS: bar ? bar.uiScale : 1
    readonly property bool still: bar ? bar.reduceMotion : false

    property bool shown: false
    property var onScreen: null
    property int picked: 0       // pid
    property bool sure: false    // the button was clicked once
    onPickedChanged: sure = false
    property var memory: ({})    // pid -> kB
    function open() {
        var m = Hyprland.focusedMonitor, ss = Quickshell.screens;
        onScreen = ss.length > 0 ? ss[0] : null;
        for (var i = 0; m && i < ss.length; i++) if (ss[i].name === m.name) onScreen = ss[i];
        Hyprland.refreshToplevels();
        picked = 0; sure = false;
        shown = true;
    }
    function close() { shown = false; }
    function toggle() { if (shown) close(); else open(); }

    // one row per process, not per window; YukiShell itself isn't offered, and neither are ghosts of closed windows (shell.qml tlGhost)
    readonly property var apps: {
        if (!shown) return [];
        var ts = Hyprland.toplevels.values, seen = {}, out = [];
        for (var i = 0; i < ts.length; i++) {
            var o = ts[i].lastIpcObject, pid = o ? Math.floor(Number(o.pid)) : 0;
            if (!ts[i].wayland || !(pid > 1) || pid === Quickshell.processId || seen[pid]) continue;
            seen[pid] = true;
            var e = bar ? bar.lookup(o["class"]) : null;
            out.push({ pid: pid, name: e ? e.name : (o["class"] || ts[i].title || I18n.tr("Application")), icon: bar ? bar.iconSrc(e && e.icon ? e.icon : "application-x-executable") : "" });
        }
        return out.sort(function (a, b) { return a.name.localeCompare(b.name) || a.pid - b.pid; });
    }
    function step(d) {
        var at = -1;
        for (var i = 0; i < apps.length; i++) if (apps[i].pid === picked) at = i;
        if (apps.length > 0) { at = Math.max(0, Math.min(apps.length - 1, at + d)); picked = apps[at].pid; list.positionViewAtIndex(at, ListView.Contain); }
    }
    function quit() {
        if (!apps.some(function (a) { return a.pid === root.picked; })) return;   // it went by itself: its pid may be another program's now
        if (!sure) { sure = true; return; }
        Quickshell.execDetached(["kill", "-9", String(picked)]);
        picked = 0;
    }
    function size(kb) { return kb >= 1e6 ? (kb / 1048576).toFixed(1) + " GB" : Math.round(kb / 1024) + " MB"; }

    Timer { interval: 2000; repeat: true; triggeredOnStart: true; running: root.shown && root.apps.length > 0; onTriggered: if (!ps.running) ps.running = true }
    Process {
        id: ps
        command: ["ps", "-o", "pid=,rss=", "-p", root.apps.map(function (a) { return a.pid; }).join(",")]
        stdout: StdioCollector {
            onStreamFinished: {
                var m = {};
                text.trim().split("\n").forEach(function (l) { var f = l.trim().split(/\s+/); m[f[0]] = Number(f[1]) || 0; });
                root.memory = m;
            }
        }
    }
    IpcHandler {
        target: "forcequit"
        function toggle(): void { root.toggle(); }
    }

    PanelWindow {
        id: win
        RightClickGuard {}
        visible: root.shown || card.opacity > 0.01
        screen: root.onScreen
        color: "transparent"
        anchors { left: true; right: true; top: true; bottom: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "yukiforcequit"
        WlrLayershell.keyboardFocus: root.shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        mask: Region { item: root.shown ? catcher : null }

        MouseArea { id: catcher; anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: root.close() }
        RectangularShadow { anchors.fill: card; radius: card.radius; blur: 40 * root.uiS; offset.y: 12 * root.uiS; color: Qt.rgba(0, 0, 0, 0.5); opacity: card.opacity; scale: card.scale }
        Rectangle {
            id: card
            readonly property real pad: 16 * root.uiS
            anchors.centerIn: parent
            width: Math.round(380 * root.uiS); height: Math.round(400 * root.uiS)
            radius: 18 * root.uiS
            color: Qt.rgba(0.17, 0.17, 0.19, bar && bar.panelStyle === "normal" ? 1 : 0.92)
            border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.14)
            opacity: root.shown ? 1 : 0
            scale: root.shown ? 1 : 0.95
            Behavior on opacity { NumberAnimation { duration: root.still ? 0 : 150; easing.type: Easing.OutCubic } }
            Behavior on scale { enabled: !root.still; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            MouseArea { anchors.fill: parent }   // a click beside the rows doesn't close it

            focus: root.shown
            Keys.onEscapePressed: root.close()
            Keys.onUpPressed: root.step(-1)
            Keys.onDownPressed: root.step(1)
            Keys.onReturnPressed: root.quit()
            Keys.onEnterPressed: root.quit()

            Text { textFormat: Text.PlainText
                id: title
                x: card.pad; y: card.pad - 1
                text: I18n.tr("Force Quit Applications")
                color: "#ffffff"
                font.family: root.boldFam; font.pixelSize: 15 * root.uiS; font.weight: Font.DemiBold
            }
            Rectangle {
                anchors.right: parent.right; anchors.rightMargin: card.pad
                anchors.verticalCenter: title.verticalCenter
                width: 14 * root.uiS; height: width; radius: width / 2
                color: closeMa.containsMouse ? "#ff5f57" : Qt.rgba(1, 1, 1, 0.22)
                Text { textFormat: Text.PlainText; anchors.centerIn: parent; visible: closeMa.containsMouse; text: "×"; color: "#4d0000"; font.pixelSize: 12 * root.uiS; font.weight: Font.Bold }
                MouseArea { id: closeMa; anchors.fill: parent; anchors.margins: -8; hoverEnabled: true; onClicked: root.close() }
            }
            Rectangle {
                id: well
                x: card.pad; y: title.y + title.height + 12 * root.uiS
                width: card.width - 2 * card.pad
                height: quitBtn.y - y - 12 * root.uiS
                radius: 10 * root.uiS
                color: Qt.rgba(1, 1, 1, 0.05)
                Text { textFormat: Text.PlainText
                    anchors.centerIn: parent
                    visible: root.apps.length === 0
                    text: I18n.tr("No open apps")
                    color: Qt.rgba(1, 1, 1, 0.55)
                    font.family: root.fam; font.pixelSize: 13 * root.uiS
                }
                ListView {
                    id: list
                    anchors.fill: parent; anchors.margins: 6 * root.uiS
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: root.apps
                    delegate: Rectangle {
                        id: row
                        required property var modelData
                        readonly property bool on: root.picked === modelData.pid
                        width: list.width; height: 40 * root.uiS
                        radius: 8 * root.uiS
                        color: on ? root.accent : rowMa.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
                        readonly property color ink: on && bar ? bar.onAccent : "#f2f2f4"
                        Image {
                            id: pic
                            x: 8 * root.uiS; anchors.verticalCenter: parent.verticalCenter
                            width: 26 * root.uiS; height: width
                            source: row.modelData.icon
                            sourceSize: Qt.size(64, 64)
                            smooth: true; mipmap: true
                        }
                        Text { textFormat: Text.PlainText
                            anchors.left: pic.right; anchors.leftMargin: 10 * root.uiS
                            anchors.right: mem.left; anchors.rightMargin: 10 * root.uiS
                            anchors.verticalCenter: parent.verticalCenter
                            text: row.modelData.name
                            elide: Text.ElideRight
                            color: row.ink
                            font.family: root.fam; font.pixelSize: 14 * root.uiS
                        }
                        TabularText {
                            id: mem
                            anchors.right: parent.right; anchors.rightMargin: 10 * root.uiS
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.memory[row.modelData.pid] ? root.size(root.memory[row.modelData.pid]) : ""
                            color: row.ink; opacity: 0.7
                            font.family: root.fam; font.pixelSize: 12 * root.uiS
                        }
                        MouseArea { id: rowMa; anchors.fill: parent; hoverEnabled: true; onClicked: root.picked = row.modelData.pid }
                    }
                }
            }
            Rectangle {
                id: quitBtn
                enabled: root.picked !== 0
                anchors.right: parent.right; anchors.rightMargin: card.pad
                anchors.bottom: parent.bottom; anchors.bottomMargin: card.pad
                width: Math.max(108 * root.uiS, quitTxt.implicitWidth + 32 * root.uiS); height: 32 * root.uiS
                radius: 9 * root.uiS
                opacity: enabled ? 1 : 0.4
                color: root.sure ? (quitMa.pressed ? "#c4302b" : "#e0443e") : Qt.rgba(1, 1, 1, quitMa.pressed ? 0.24 : quitMa.containsMouse ? 0.19 : 0.13)
                Text { textFormat: Text.PlainText
                    id: quitTxt
                    anchors.centerIn: parent
                    text: root.sure ? I18n.tr("Force Quit?") : I18n.tr("Force Quit")
                    color: "#ffffff"
                    font.family: root.boldFam; font.pixelSize: 13 * root.uiS; font.weight: Font.DemiBold
                }
                MouseArea { id: quitMa; anchors.fill: parent; hoverEnabled: true; onClicked: root.quit() }
            }
        }
    }
}
