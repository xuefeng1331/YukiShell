import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Polkit
import "I18n.js" as I18n

// The password sheet for apps that ask polkit (pkexec, Settings' installer, partition tools...). Opt-in: Settings > Users &
// Groups. polkit allows one agent per session, so turning it on stops KDE's agent (started at login by shell.lua) first, and
// turning it off starts KDE's again.
Scope {
    id: root
    property var hub: null
    readonly property var bar: hub ? hub.bar : null
    readonly property bool wanted: !!bar && bar.polkitSheet === true
    readonly property string fam: bar ? bar.fontFamily : "Open Runde"
    readonly property string boldFam: hub && hub.boldFontFamily ? hub.boldFontFamily : "Open Runde Semibold"
    readonly property color accent: bar ? bar.accent : "#0A84FF"
    readonly property color onAccent: bar ? bar.onAccent : "#FFFFFF"
    readonly property real uiS: bar ? bar.uiScale : 1
    readonly property string kdeAgent: "/usr/lib/polkit-kde-authentication-agent-1"

    // KDE's agent has to be gone before ours can register
    property bool ready: false
    onWantedChanged: handOver()
    Component.onCompleted: handOver()
    function handOver() {
        if (wanted) { tries = 0; takeOver.running = true; return; }
        if (ready) { ready = false; giveBack.restart(); }
    }
    Process {
        id: takeOver
        command: ["sh", "-c", 'pkill -x -f "$1"; i=0; while pgrep -x -f "$1" >/dev/null; do i=$((i+1)); [ $i -gt 30 ] && exit 1; sleep 0.1; done', "sh", root.kdeAgent]
        onExited: code => { root.ready = root.wanted && code === 0; }
    }
    // after our agent has unregistered (the Loader below is gone by now)
    Timer { id: giveBack; interval: 300; onTriggered: if (!root.wanted) root.kdeBack() }
    function kdeBack() { Quickshell.execDetached(["sh", "-c", '[ -x "$1" ] && ! pgrep -x -f "$1" >/dev/null && exec "$1"', "sh", root.kdeAgent]); }
    // polkitd can hold KDE's registration a moment after its process is gone: try again, and if ours never takes, KDE's comes back
    property int tries: 0
    function retry() {
        ready = false;
        if (++tries <= 10) { ready = true; return; }
        console.warn("Polkit: the password sheet could not register, so KDE's agent is back");
        kdeBack();
    }

    Loader {
        active: root.ready
        sourceComponent: Scope {
            id: s
            readonly property var flow: agent.flow
            readonly property bool showing: agent.isActive && flow !== null && !flow.isCompleted
            property bool busy: false
            property bool wrong: false   // the last password didn't work, until the next key
            readonly property string userName: {
                var id = flow ? flow.selectedIdentity : null;
                var n = id && id.displayName ? String(id.displayName) : "";
                return n.replace(/^unix-user:/, "") || Quickshell.env("USER") || "";
            }
            readonly property var targetScreen: {
                var m = Hyprland.focusedMonitor, sc = Quickshell.screens;
                for (var i = 0; m && i < sc.length; i++) if (sc[i].name === m.name) return sc[i];
                return sc.length ? sc[0] : null;
            }

            PolkitAgent {
                id: agent
                onAuthenticationRequestStarted: { s.busy = false; s.wrong = false; }
            }
            Timer { interval: 500; running: !agent.isRegistered; onTriggered: root.retry() }
            Connections {
                target: s.flow
                ignoreUnknownSignals: true
                function onAuthenticationFailed() { s.busy = false; s.wrong = true; sheet.fail(); }
                function onIsResponseRequiredChanged() { if (s.flow && s.flow.isResponseRequired) { s.busy = false; sheet.focusField(); } }
                function onSupplementaryMessageChanged() { if (s.flow && s.flow.supplementaryIsError) { s.busy = false; sheet.fail(); } }
            }
            function submit() {
                if (!flow || busy || !flow.isResponseRequired) return;
                busy = true;
                flow.submit(pw.text);
                pw.text = "";
            }
            function cancel() {
                if (flow) flow.cancelAuthenticationRequest();
                busy = false;
                pw.text = "";
            }

            PanelWindow {
                RightClickGuard {}
                visible: s.showing
                screen: s.targetScreen
                color: "transparent"
                anchors { top: true; bottom: true; left: true; right: true }
                exclusionMode: ExclusionMode.Ignore
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.namespace: "yukipolkit"
                WlrLayershell.keyboardFocus: s.showing ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

                MouseArea { anchors.fill: parent }

                Item {
                    id: sheet
                    function focusField() { pw.forceActiveFocus(); }
                    function fail() { pw.text = ""; shake.restart(); pw.forceActiveFocus(); }

                    width: Math.round(268 * root.uiS)
                    height: card.height
                    x: Math.round((parent.width - width) / 2)
                    y: Math.round(parent.height * 0.26)
                    opacity: s.showing ? 1 : 0
                    scale: s.showing ? 1 : 0.94
                    Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }

                    transform: Translate { id: shakeT }
                    SequentialAnimation {
                        id: shake
                        NumberAnimation { target: shakeT; property: "x"; to: -12; duration: 50 }
                        NumberAnimation { target: shakeT; property: "x"; to: 11; duration: 70 }
                        NumberAnimation { target: shakeT; property: "x"; to: -8; duration: 70 }
                        NumberAnimation { target: shakeT; property: "x"; to: 5; duration: 60 }
                        NumberAnimation { target: shakeT; property: "x"; to: 0; duration: 50 }
                    }
                    Connections {
                        target: s
                        function onShowingChanged() { if (s.showing) { pw.text = ""; pw.forceActiveFocus(); } }
                    }

                    RectangularShadow {
                        anchors.fill: card
                        radius: card.radius
                        blur: 40 * root.uiS
                        offset.y: 12 * root.uiS
                        color: Qt.rgba(0, 0, 0, 0.55)
                    }
                    Rectangle {
                        id: card
                        readonly property real pad: 20 * root.uiS
                        width: parent.width
                        height: col.implicitHeight + 2 * pad
                        radius: 20 * root.uiS
                        color: Qt.rgba(0.24, 0.24, 0.25, 0.86)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.16)

                        Column {
                            id: col
                            x: card.pad; y: card.pad
                            width: card.width - 2 * card.pad
                            spacing: 10 * root.uiS

                            // a padlock
                            Item {
                                width: parent.width; height: 64 * root.uiS
                                Item {
                                    width: 46 * root.uiS; height: 56 * root.uiS
                                    anchors.centerIn: parent
                                    Rectangle {
                                        width: parent.width * 0.64; height: parent.height * 0.62
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        radius: width / 2
                                        color: "transparent"
                                        border.width: Math.max(4, 6 * root.uiS)
                                        border.color: "#c9ccd1"
                                    }
                                    Rectangle {
                                        width: parent.width; height: parent.height * 0.56
                                        anchors.bottom: parent.bottom
                                        radius: 8 * root.uiS
                                        gradient: Gradient {
                                            GradientStop { position: 0; color: "#f7c96a" }
                                            GradientStop { position: 0.55; color: "#e6a33c" }
                                            GradientStop { position: 1; color: "#c97f22" }
                                        }
                                        border.width: 1
                                        border.color: Qt.rgba(0.55, 0.33, 0.05, 0.6)
                                        Rectangle { width: 6 * root.uiS; height: 11 * root.uiS; radius: width / 2; anchors.centerIn: parent; color: "#8a5410" }
                                    }
                                }
                            }
                            Text { textFormat: Text.PlainText
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                text: I18n.tr("Authentication Required")
                                font.family: root.boldFam; font.weight: Font.DemiBold; font.pixelSize: 13 * root.uiS
                                color: "#ffffff"
                            }
                            // the asking app's own words: plain text, so a message can't style itself to look like something else
                            Text {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.Wrap
                                textFormat: Text.PlainText
                                maximumLineCount: 6; elide: Text.ElideRight
                                text: s.flow ? String(s.flow.message) : ""
                                font.family: root.fam; font.pixelSize: 12 * root.uiS
                                color: Qt.rgba(1, 1, 1, 0.88)
                            }
                            Item { width: 1; height: 2 * root.uiS }
                            Text { textFormat: Text.PlainText
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.WordWrap
                                text: I18n.tr("Enter your password to allow this.")
                                font.family: root.fam; font.pixelSize: 12 * root.uiS
                                color: Qt.rgba(1, 1, 1, 0.88)
                            }
                            Rectangle {
                                width: parent.width; height: 26 * root.uiS; radius: 6 * root.uiS
                                color: Qt.rgba(1, 1, 1, 0.08)
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: 8 * root.uiS; width: parent.width - 16 * root.uiS
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                    text: s.userName
                                    font.family: root.fam; font.pixelSize: 12 * root.uiS
                                    color: "#ffffff"
                                }
                            }
                            Rectangle {
                                width: parent.width; height: 26 * root.uiS; radius: 6 * root.uiS
                                color: Qt.rgba(1, 1, 1, 0.08)
                                border.width: pw.activeFocus ? 2 : 0
                                border.color: Qt.alpha(root.accent, 0.7)
                                TextInput {
                                    id: pw
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: 8 * root.uiS; width: parent.width - 16 * root.uiS
                                    clip: true
                                    echoMode: s.flow && s.flow.responseVisible ? TextInput.Normal : TextInput.Password
                                    passwordCharacter: "•"
                                    enabled: !s.busy
                                    font.family: root.fam; font.pixelSize: 12 * root.uiS
                                    color: "#ffffff"
                                    selectionColor: root.accent; selectedTextColor: root.onAccent
                                    Keys.onReturnPressed: s.submit()
                                    Keys.onEnterPressed: s.submit()
                                    Keys.onEscapePressed: s.cancel()
                                    onTextEdited: s.wrong = false
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        visible: pw.text.length === 0
                                        textFormat: Text.PlainText
                                        text: s.flow && s.flow.inputPrompt && !/^password:?\s*$/i.test(s.flow.inputPrompt) ? String(s.flow.inputPrompt) : I18n.tr("Password")
                                        font: pw.font
                                        color: Qt.rgba(1, 1, 1, 0.35)
                                    }
                                }
                            }
                            Text {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter   // an empty line keeps its height: the buttons don't jump when a message appears
                                wrapMode: Text.Wrap
                                textFormat: Text.PlainText
                                text: s.flow && s.flow.supplementaryIsError ? String(s.flow.supplementaryMessage) : (s.wrong ? I18n.tr("That password didn't work. Try again.") : "")
                                font.family: root.fam; font.pixelSize: 11 * root.uiS
                                color: "#ff453a"
                            }
                            Repeater {
                                model: [{ t: I18n.tr("Allow"), main: true }, { t: I18n.tr("Cancel"), main: false }]
                                Rectangle {
                                    id: b
                                    required property var modelData
                                    width: col.width; height: 30 * root.uiS; radius: height / 2
                                    color: modelData.main ? root.accent : Qt.rgba(1, 1, 1, 0.14)
                                    opacity: (modelData.main && s.busy) ? 0.55 : (ma.pressed ? 0.8 : 1)
                                    Text { textFormat: Text.PlainText
                                        anchors.centerIn: parent
                                        text: b.modelData.t
                                        font.family: root.fam; font.pixelSize: 13 * root.uiS
                                        color: b.modelData.main ? root.onAccent : "#ffffff"
                                    }
                                    MouseArea { id: ma; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: b.modelData.main ? s.submit() : s.cancel() }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
