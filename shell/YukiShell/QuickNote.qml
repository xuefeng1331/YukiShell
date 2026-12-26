import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "I18n.js" as I18n

// Quick Note: a small note over everything, bottom right of the screen you're on (Super+Shift+N, a hot corner, or
// `qs -c YukiShell ipc call quicknote toggle`). One plain text file, ~/Documents/Quick Note.txt: saved as you type, read again
// each time it opens (so an edit made elsewhere shows), Escape or the close button puts it away.
Scope {
    id: root
    property var hub: null
    readonly property var bar: hub ? hub.bar : null
    readonly property string fam: bar ? bar.fontFamily : "Open Runde"
    readonly property string boldFam: hub && hub.boldFontFamily ? hub.boldFontFamily : "Open Runde Semibold"
    readonly property color accent: bar ? bar.accent : "#0A84FF"
    readonly property real uiS: bar ? bar.uiScale : 1
    readonly property string path: Quickshell.env("HOME") + "/Documents/Quick Note.txt"

    property bool shown: false
    property var onScreen: null
    function open() {
        var m = Hyprland.focusedMonitor, ss = Quickshell.screens;
        onScreen = ss.length > 0 ? ss[0] : null;
        for (var i = 0; m && i < ss.length; i++) if (ss[i].name === m.name) onScreen = ss[i];
        note.reload();
        shown = true;
    }
    function close() { if (shown) { save(); shown = false; } }
    function toggle() { if (shown) close(); else open(); }

    property bool loaded: false
    function save() { if (loaded && edit.text !== note.text()) note.setText(edit.text); }
    FileView {
        id: note
        path: root.path
        blockLoading: true
        onLoaded: { root.loaded = true; if (edit.text !== text()) edit.text = text(); }
        onLoadFailed: { root.loaded = true; mkdir.running = true; }   // no note yet: Documents may be missing too
    }
    Process { id: mkdir; command: ["mkdir", "-p", "--", Quickshell.env("HOME") + "/Documents"] }
    Timer { id: saveSoon; interval: 600; onTriggered: root.save() }
    // a window closing as the note opens: Hyprland's refocus after it takes the keyboard back from the note. Asking for it again
    // (letting go, then grabbing) gets it back; a few tries per opening, so a compositor that keeps refusing can't make it loop
    property int grabs: 0
    property bool regrab: false
    onShownChanged: grabs = 0
    Timer { id: regrabT; interval: 60; onTriggered: { root.regrab = false; edit.forceActiveFocus(); } }

    PanelWindow {
        id: win
        RightClickGuard {}
        visible: root.shown || card.opacity > 0.01
        screen: root.onScreen
        color: "transparent"
        anchors { bottom: true; right: true }
        margins { bottom: Math.round(24 * root.uiS); right: Math.round(24 * root.uiS) }
        implicitWidth: Math.round(360 * root.uiS) + 60
        implicitHeight: Math.round(300 * root.uiS) + 60
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "yukinote"
        WlrLayershell.keyboardFocus: root.shown && !root.regrab ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        // the mask doesn't follow the card's scale: measured as it grows from 0.9, it left the top strip (the close button) dead
        mask: Region { item: cardHit }

        RectangularShadow {
            anchors.fill: card
            radius: card.radius
            blur: 36 * root.uiS
            offset.y: 10 * root.uiS
            color: Qt.rgba(0, 0, 0, 0.5)
            opacity: card.opacity
        }
        Item { id: cardHit; anchors.fill: card }
        Rectangle {
            id: card
            readonly property real pad: 14 * root.uiS
            width: Math.round(360 * root.uiS); height: Math.round(300 * root.uiS)
            anchors.right: parent.right; anchors.bottom: parent.bottom
            radius: 18 * root.uiS
            color: Qt.rgba(0.17, 0.17, 0.19, 0.84)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.14)
            // grows out of the corner it lives in
            transformOrigin: Item.BottomRight
            opacity: root.shown ? 1 : 0
            scale: root.shown ? 1 : 0.9
            Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

            Text { textFormat: Text.PlainText
                id: title
                x: card.pad; y: card.pad - 2
                text: I18n.tr("Quick Note")
                color: "#ffffff"
                font.family: root.boldFam; font.pixelSize: 15 * root.uiS; font.weight: Font.DemiBold
            }
            // close: the red light, as on a window
            Rectangle {
                anchors.right: parent.right; anchors.rightMargin: card.pad
                anchors.verticalCenter: title.verticalCenter
                width: 14 * root.uiS; height: width; radius: width / 2
                color: closeMa.containsMouse ? "#ff5f57" : Qt.rgba(1, 1, 1, 0.22)
                Text { textFormat: Text.PlainText
                    anchors.centerIn: parent
                    visible: closeMa.containsMouse
                    text: "×"; color: "#4d0000"
                    font.pixelSize: 12 * root.uiS; font.weight: Font.Bold
                }
                MouseArea { id: closeMa; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; onClicked: root.close() }
            }
            Flickable {
                id: fl
                x: card.pad; y: title.y + title.height + 10 * root.uiS
                width: card.width - 2 * card.pad
                height: card.height - y - card.pad
                contentHeight: edit.contentHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                function follow(r) {   // keep the cursor in sight while typing
                    if (r.y < contentY) contentY = r.y;
                    else if (r.y + r.height > contentY + height) contentY = r.y + r.height - height;
                }
                TextEdit {
                    id: edit
                    width: fl.width
                    wrapMode: TextEdit.Wrap
                    selectByMouse: true
                    color: "#f2f2f4"
                    selectionColor: root.accent; selectedTextColor: "#ffffff"
                    font.family: root.fam; font.pixelSize: 14 * root.uiS
                    onCursorRectangleChanged: fl.follow(cursorRectangle)
                    onTextChanged: if (root.loaded && root.shown) saveSoon.restart()
                    Keys.onEscapePressed: root.close()
                    onActiveFocusChanged: if (!activeFocus && root.shown && root.grabs < 3) { root.grabs++; root.regrab = true; regrabT.restart(); }
                    Text { textFormat: Text.PlainText
                        visible: edit.text === ""
                        text: I18n.tr("Type a note…")
                        color: Qt.rgba(1, 1, 1, 0.35)
                        font: edit.font
                    }
                }
            }
            Connections {
                target: root
                function onShownChanged() { if (root.shown) { edit.forceActiveFocus(); edit.cursorPosition = edit.length; } }
            }
        }
    }
}
