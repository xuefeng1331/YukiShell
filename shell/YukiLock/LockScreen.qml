import QtQuick
import QtQuick.Effects
import QtMultimedia
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.UPower
import "I18n.js" as I18n

Item {
    id: ls
    required property var st
    property bool isPrimary: true
    property bool shown: false
    readonly property real u: Math.max(0.6, height / 1200)
    readonly property string fam: "Open Runde"
    readonly property string famDisplay: fam
    readonly property bool leaving: st.unlocking

    // the Liquid Glass settings of the shell (Settings → Appearance); Acrylic and Normal get frosted glass without refraction
    readonly property var gCfg: st.glassCfg || ({})
    readonly property bool gFrosted: gCfg.s === "blur" || gCfg.s === "normal"
    readonly property real gTint: typeof gCfg.o === "number" ? gCfg.o : 0.42
    readonly property real gRim: gFrosted ? 0 : (typeof gCfg.r === "number" ? gCfg.r : 0.45)
    readonly property real gStrength: gFrosted ? 0 : (typeof gCfg.l === "number" ? gCfg.l : 1.5)
    // the sharp scene for Liquid Glass, as the shell's panels refract it; the blurred one for frosted glass (also for the
    // login screen's own controls, greeter.qml)
    readonly property Item glassSrc: gFrosted ? glassTex : sceneTex
    component LGlass: Glass { src: ls.glassSrc; frame: ls; tint: ls.gTint; rim: ls.gRim; strength: ls.gStrength }

    focus: true

    Timer { id: showTimer; interval: 450; running: true; onTriggered: ls.shown = true }
    Connections {
        target: wall
        function onStatusChanged() { if (wall.status === Image.Ready || wall.status === Image.Error) ls.shown = true; }
    }

    // the entrance comes in order (clock, media, notifications, sign-in); later changes don't wait
    property bool entered: false
    Timer { running: ls.shown; interval: 1200; onTriggered: ls.entered = true }
    function inDelay(ms) { return ls.entered || ls.leaving ? 0 : ms; }
    // unlocking: everything but the clock clears while the lock opens, then the screen dissolves
    property bool gone: false
    Timer { running: ls.leaving; interval: 150; onTriggered: ls.gone = true }

    opacity: shown && !gone ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: ls.leaving ? 420 : 650; easing.type: Easing.OutQuint } }

    Rectangle { anchors.fill: parent; color: "#0b0b10" }

    Item {
        id: scene
        anchors.fill: parent
        Image {
            id: wall
            anchors.fill: parent
            source: ls.st.wallpaper !== "" ? "file://" + ls.st.wallpaper : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            smooth: true
            sourceSize.width: Math.max(1, Math.min(ls.width * 1.15, 2560))
            scale: ls.leaving ? 1.06 : (ls.shown ? 1.0 : 1.09)
            Behavior on scale { NumberAnimation { duration: ls.leaving ? 520 : 650; easing.type: Easing.OutQuint } }
        }
        Loader {
            id: wallVideo
            anchors.fill: wall
            scale: wall.scale
            active: ls.st.wallpaperVideo !== ""
            sourceComponent: Item {
                MediaPlayer {
                    source: "file://" + ls.st.wallpaperVideo
                    loops: MediaPlayer.Infinite
                    videoOutput: vo
                    Component.onCompleted: play()
                }
                VideoOutput { id: vo; anchors.fill: parent; fillMode: VideoOutput.PreserveAspectCrop }
            }
        }
        MultiEffect {
            source: wallVideo.active ? wallVideo : wall
            anchors.fill: wall
            scale: wall.scale
            blurEnabled: true
            blurMax: 48
            blur: ls.st.engaged ? 0.55 : 0.0
            opacity: ls.st.engaged ? 1 : 0
            visible: opacity > 0.002
            Behavior on blur { NumberAnimation { duration: 650; easing.type: Easing.OutQuint } }
            Behavior on opacity { NumberAnimation { duration: 650; easing.type: Easing.OutQuint } }
        }
        Item {
            id: artBg
            anchors.fill: parent
            opacity: ls.st.artBg ? ls.clamp01(ls.artT) : 0
            visible: opacity > 0.003
            Rectangle { anchors.fill: parent; color: "#0c0c10" }

            Loader {
                id: canvasLoader
                anchors.fill: parent
                active: ls.canvasVideo !== "" && ls.artT > 0.01
                sourceComponent: Item {
                    anchors.fill: parent
                    MediaPlayer {
                        id: canvasMp
                        source: "file://" + ls.canvasVideo
                        loops: MediaPlayer.Infinite
                        videoOutput: canvasVo
                        Component.onCompleted: play()
                    }
                    VideoOutput {
                        id: canvasVo
                        anchors.fill: parent
                        fillMode: VideoOutput.PreserveAspectCrop
                    }
                }
            }
            MultiEffect {
                anchors.fill: parent
                source: canvasLoader.active ? canvasLoader : null
                visible: canvasLoader.active
                scale: 1.15
                blurEnabled: true; blurMax: 48; blur: 0.55
                saturation: 0.35
                brightness: -0.15
            }

            Repeater {
                model: canvasLoader.active ? 0 : 2
                delegate: MultiEffect {
                    required property int index
                    readonly property Item img: index === 0 ? ls.coverOld : ls.coverNew
                    anchors.fill: parent
                    scale: 1.25
                    source: img
                    autoPaddingEnabled: false
                    blurEnabled: true; blurMax: 64; blur: 1.0
                    saturation: 0.25
                    brightness: -0.16
                    opacity: index === 1 ? ls.bgProg : (ls.bgProg < 1 ? 1 : 0)
                    visible: img.status === Image.Ready && opacity > 0.003
                    z: index
                }
            }
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.22) }
                GradientStop { position: 0.35; color: Qt.rgba(0, 0, 0, 0.0) }
                GradientStop { position: 0.72; color: Qt.rgba(0, 0, 0, 0.0) }
                GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.30) }
            }
        }
    }

    ShaderEffectSource {
        id: sceneTex
        sourceItem: scene
        live: true
        visible: false
        textureSize: Qt.size(Math.max(1, Math.round(ls.width / 2)), Math.max(1, Math.round(ls.height / 2)))
    }
    MultiEffect {
        id: sceneBlurFx
        source: sceneTex
        width: sceneTex.textureSize.width; height: sceneTex.textureSize.height
        blurEnabled: true
        blurMax: 32
        blur: 0.35
        autoPaddingEnabled: false
        visible: false
    }
    ShaderEffectSource {
        id: glassTex
        sourceItem: sceneBlurFx
        live: true
        mipmap: true
        visible: false
    }

    Row {
        visible: ls.isPrimary
        anchors.top: parent.top; anchors.right: parent.right
        anchors.topMargin: 14 * ls.u; anchors.rightMargin: 22 * ls.u
        spacing: 12 * ls.u
        opacity: ls.shown && !ls.leaving ? 0.95 : 0
        Behavior on opacity { SequentialAnimation { PauseAnimation { duration: ls.inDelay(140) } NumberAnimation { duration: 650; easing.type: Easing.OutQuint } } }

        Glyph {
            anchors.verticalCenter: parent.verticalCenter
            visible: ls.st.ethernet && ls.st.wifiLevel <= 0
            width: 18 * ls.u; height: 18 * ls.u
            kind: "ethernet"
            color: "white"
        }
        Glyph {
            anchors.verticalCenter: parent.verticalCenter
            visible: ls.st.wifiLevel > 0 || (ls.st.wifiLevel === 0 && !ls.st.ethernet)
            width: 18 * ls.u; height: 18 * ls.u
            kind: "wifi"; level: Math.max(0, ls.st.wifiLevel); flag: ls.st.wifiLevel === 0
            color: "white"
        }
        Row {
            visible: UPower.displayDevice && UPower.displayDevice.isPresent
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6 * ls.u
            readonly property real pct: {
                var d = UPower.displayDevice;
                if (!d) return 0;
                return Math.round(d.percentage <= 1.0 ? d.percentage * 100 : d.percentage);
            }
            readonly property bool charging: UPower.displayDevice
                && (UPower.displayDevice.state === UPowerDeviceState.Charging || UPower.displayDevice.state === UPowerDeviceState.FullyCharged)
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: parent.pct + "%"
                color: "white"; font.family: ls.fam; font.pixelSize: 13 * ls.u; font.weight: Font.Medium
            }
            Item {
                anchors.verticalCenter: parent.verticalCenter
                width: 27 * ls.u; height: 13 * ls.u
                Rectangle {
                    id: batBody
                    width: parent.width - 3 * ls.u; height: parent.height
                    radius: 4 * ls.u
                    color: "transparent"
                    border.width: 1.2; border.color: Qt.rgba(1, 1, 1, 0.55)
                    Rectangle {
                        x: 2 * ls.u; y: 2 * ls.u
                        height: parent.height - 4 * ls.u
                        width: Math.max(2, (parent.width - 4 * ls.u) * parent.parent.parent.pct / 100)
                        radius: 2 * ls.u
                        color: parent.parent.parent.charging ? "#34c759" : (parent.parent.parent.pct <= 20 ? "#ff453a" : "white")
                    }
                }
                Rectangle {
                    x: batBody.width + 1 * ls.u; anchors.verticalCenter: batBody.verticalCenter
                    width: 1.6 * ls.u; height: 4.5 * ls.u; radius: 1
                    color: Qt.rgba(1, 1, 1, 0.55)
                }
            }
        }
    }

    FileView {
        id: notifFile
        path: Quickshell.env("HOME") + "/.cache/yukishell/lock-notifs.json"
        watchChanges: true; printErrors: false
        onFileChanged: reload()
    }
    readonly property var lockNotifs: { try { return notifFile.loaded ? JSON.parse(notifFile.text()) : []; } catch (e) { return []; } }
    ListModel { id: lnModel }
    onLockNotifsChanged: {
        var want = lockNotifs.slice(0, 4), i, j, k;
        for (i = lnModel.count - 1; i >= 0; i--) {
            var keep = false;
            for (j = 0; j < want.length; j++) if (want[j].id === lnModel.get(i).nid) keep = true;
            if (!keep) lnModel.remove(i);
        }
        for (i = 0; i < want.length; i++) {
            var at = -1;
            for (k = 0; k < lnModel.count; k++) if (lnModel.get(k).nid === want[i].id) { at = k; break; }
            var row = { nid: want[i].id, app: want[i].app || "", icon: want[i].icon || "", time: want[i].time || 0 };
            if (at < 0) lnModel.insert(i, row);
            else if (at !== i) lnModel.move(at, i, 1);
        }
    }
    FileView {
        id: clockFile
        path: Quickshell.env("HOME") + "/.config/hypr-yukishell/yukishell/clock.json"
        watchChanges: true; printErrors: false
        onFileChanged: reload()
    }
    readonly property var clockSt: { try { return clockFile.loaded ? JSON.parse(clockFile.text()) : null; } catch (e) { return null; } }
    property real nowMs: Date.now()
    Timer { interval: 250; repeat: true; running: ls.liveKind !== ""; onTriggered: ls.nowMs = Date.now() }
    readonly property string liveKind: !clockSt ? "" : (clockSt.ringing ? "ring" : ((clockSt.timer && clockSt.timer.state && clockSt.timer.state !== "idle") ? "timer"
                                       : ((clockSt.sw && (clockSt.sw.running || clockSt.sw.acc > 0)) ? "sw" : "")))
    function pad2(n) { return (n < 10 ? "0" : "") + n; }
    function fmtDur(ms) { var s = Math.ceil(ms / 1000), h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60); return (h > 0 ? h + ":" + pad2(m) : pad2(m)) + ":" + pad2(s % 60); }
    function notifAge(t) {
        var d = Math.floor((nowMs2 - t) / 60000);
        if (d < 1) return I18n.tr("now");
        if (d < 60) return d + I18n.tr("m ago");
        var dt = new Date(t);
        return ls.st.use24h ? pad2(dt.getHours()) + ":" + pad2(dt.getMinutes()) : Qt.formatTime(dt, "h:mm AP");
    }
    property real nowMs2: Date.now()
    Timer { interval: 30000; repeat: true; running: ls.lockNotifs.length > 0; onTriggered: ls.nowMs2 = Date.now() }
    function askPassword() { ls.forceActiveFocus(); ls.st.poke(); pwPulse.restart(); }

    Column {
        id: rightCol
        visible: ls.isPrimary
        anchors.right: parent.right; anchors.rightMargin: 18 * ls.u
        y: 48 * ls.u
        width: 340 * ls.u
        spacing: 8 * ls.u
        move: Transition { NumberAnimation { properties: "y"; duration: 420; easing.type: Easing.OutQuint } }
        opacity: ls.shown && !ls.leaving ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 650; easing.type: Easing.OutQuint } }

        Item {
            id: liveCard
            width: parent.width
            readonly property bool on: ls.liveKind !== ""
            height: on ? (ls.liveKind === "ring" ? 110 : 76) * ls.u : 0
            opacity: on ? 1 : 0
            visible: opacity > 0.01
            Behavior on height { NumberAnimation { duration: 420; easing.type: Easing.OutQuint } }
            Behavior on opacity { NumberAnimation { duration: 320 } }
            clip: true
            LGlass { anchors.fill: parent; cornerR: 22 * ls.u; thickness: 30; shadowAmt: 0.35 }
            readonly property var tm: ls.clockSt ? ls.clockSt.timer : null
            readonly property real remain: !tm ? 0 : (tm.state === "running" ? Math.max(0, tm.endAt - ls.nowMs) : tm.left)
            readonly property real swMs: (ls.clockSt && ls.clockSt.sw) ? ls.clockSt.sw.acc + (ls.clockSt.sw.running ? ls.nowMs - ls.clockSt.sw.startAt : 0) : 0
            Canvas {
                id: liveRing
                x: 16 * ls.u; y: 14 * ls.u
                width: 48 * ls.u; height: width
                property real f: ls.liveKind === "timer" && liveCard.tm && liveCard.tm.total > 0 ? liveCard.remain / liveCard.tm.total : 1
                onFChanged: requestPaint()
                onPaint: {
                    var c = getContext("2d"); c.reset();
                    var lw = 4.5 * ls.u, r = width / 2 - lw / 2;
                    c.lineWidth = lw; c.lineCap = "round";
                    c.strokeStyle = Qt.rgba(1, 1, 1, 0.22); c.beginPath(); c.arc(width / 2, height / 2, r, 0, Math.PI * 2); c.stroke();
                    c.strokeStyle = "#FF9F0A"; c.beginPath(); c.arc(width / 2, height / 2, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * Math.max(0.0001, f)); c.stroke();
                }
                ClockGlyph { anchors.centerIn: parent; visible: ls.liveKind === "sw" || ls.liveKind === "ring"; kind: ls.liveKind === "sw" ? "stopwatch" : "alarm"; color: "white"; width: 22 * ls.u; height: width }
            }
            Column {
                x: 78 * ls.u; y: 14 * ls.u
                width: parent.width - x - 16 * ls.u
                Text {
                    text: ls.liveKind === "timer" && liveCard.tm ? (liveCard.tm.label || I18n.tr("Timer")) + (liveCard.tm.state === "paused" ? I18n.tr(" · Paused") : "")
                        : (ls.liveKind === "sw" ? "Stopwatch" : (ls.liveKind === "ring" && ls.clockSt.ringing ? (ls.clockSt.ringing.kind === "timer" ? "Timer" : "Alarm") : ""))
                    color: "#FF9F0A"; font.family: ls.fam; font.pixelSize: 13 * ls.u; font.weight: Font.DemiBold
                }
                TabularText {
                    text: ls.liveKind === "timer" && liveCard.tm ? ls.fmtDur(liveCard.remain)
                        : (ls.liveKind === "sw" ? ls.fmtDur(liveCard.swMs).replace(/^(\d\d:\d\d)$/, "$1")
                        : (ls.liveKind === "ring" && ls.clockSt.ringing ? (ls.clockSt.ringing.kind === "timer" ? "Done" : ls.clockSt.ringing.time) : ""))
                    color: "white"; font.family: ls.fam; font.pixelSize: 30 * ls.u; font.weight: Font.Medium
                    font.features: { "tnum": 1 }
                }
            }
            Row {
                visible: ls.liveKind === "ring"
                x: 16 * ls.u; anchors.bottom: parent.bottom; anchors.bottomMargin: 12 * ls.u
                spacing: 8 * ls.u
                Repeater {
                    model: ls.liveKind === "ring" ? (ls.clockSt.ringing.kind === "timer" ? ["Stop"] : ["Snooze", "Stop"]) : []
                    delegate: Rectangle {
                        required property string modelData
                        width: (liveCard.width - 40 * ls.u) / (ls.clockSt.ringing.kind === "timer" ? 1 : 2); height: 30 * ls.u; radius: height / 2
                        color: modelData === "Stop" ? "#FF9F0A" : Qt.rgba(1, 1, 1, ringBtn.pressed ? 0.32 : 0.2)
                        Text { anchors.centerIn: parent; text: I18n.tr(parent.modelData); color: parent.modelData === "Stop" ? "black" : "white"; font.family: ls.fam; font.pixelSize: 13 * ls.u; font.weight: Font.DemiBold }
                        MouseArea { id: ringBtn; anchors.fill: parent; onClicked: Quickshell.execDetached(["qs", "-c", "YukiShell", "ipc", "call", "clock", parent.modelData === "Stop" ? "stop" : "snooze"]) }
                    }
                }
            }
        }

        Repeater {
            model: lnModel
            delegate: Item {
                id: nc
                required property int nid
                required property string app
                required property string icon
                required property real time
                required property int index
                width: rightCol.width
                height: (gone ? 0 : 62 * ls.u)
                Behavior on height { NumberAnimation { duration: 380; easing.type: Easing.OutQuint } }
                property real appear: 0
                property int enterDelay: 0
                Component.onCompleted: if (ls.shown) appearAnim.start()
                Connections { target: ls; function onShownChanged() { if (ls.shown) { nc.enterDelay = 140 + nc.index * 60; appearAnim.start(); } } }
                SequentialAnimation {
                    id: appearAnim
                    PauseAnimation { duration: nc.enterDelay }
                    NumberAnimation { target: nc; property: "appear"; from: 0; to: 1; duration: 560; easing.type: Easing.OutQuint }
                }
                property real dragX: 0
                property bool gone: false
                readonly property real far: Math.min(1, Math.abs(dragX) / (width * 0.75))
                opacity: appear * (1 - far)
                transform: Translate { x: (1 - nc.appear) * 40 * ls.u + nc.dragX }
                NumberAnimation { id: snapBack; target: nc; property: "dragX"; to: 0; duration: 420; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                SequentialAnimation {
                    id: flyOff
                    property real to: 0
                    NumberAnimation { target: nc; property: "dragX"; to: flyOff.to; duration: 260; easing.type: Easing.OutCubic }
                    ScriptAction { script: { nc.gone = true; Quickshell.execDetached(["qs", "-c", "YukiShell", "ipc", "call", "notifications", "dismiss", String(nc.nid)]); } }
                }

                LGlass { anchors.fill: parent; cornerR: 20 * ls.u; thickness: 30; shadowAmt: 0.3 }
                Rectangle { anchors.fill: parent; radius: 20 * ls.u; color: "white"; opacity: ncMa.pressed ? 0.12 : (ncMa.containsMouse ? 0.06 : 0); Behavior on opacity { NumberAnimation { duration: 140 } } }
                Image {
                    x: 14 * ls.u; anchors.verticalCenter: parent.verticalCenter
                    width: 34 * ls.u; height: width
                    source: nc.icon && status !== Image.Error ? nc.icon : "image://icon/preferences-system-notifications"
                    sourceSize: Qt.size(96, 96)
                    smooth: true; mipmap: true
                }
                Column {
                    x: 60 * ls.u; anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - x - 70 * ls.u
                    Text { width: parent.width; elide: Text.ElideRight; text: nc.app; color: "white"; font.family: ls.fam; font.pixelSize: 14 * ls.u; font.weight: Font.DemiBold }
                    Text { text: I18n.tr("Notification"); color: Qt.rgba(1, 1, 1, 0.72); font.family: ls.fam; font.pixelSize: 13 * ls.u }
                }
                Text {
                    anchors.right: parent.right; anchors.rightMargin: 14 * ls.u; y: 13 * ls.u
                    text: ls.notifAge(nc.time); color: Qt.rgba(1, 1, 1, 0.6); font.family: ls.fam; font.pixelSize: 12 * ls.u
                }
                MouseArea {
                    id: ncMa
                    anchors.fill: parent
                    hoverEnabled: true
                    preventStealing: true
                    cursorShape: dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                    property real pressSX: 0
                    property real startDX: 0
                    property real lastSX: 0
                    property real lastT: 0
                    property real vx: 0
                    property bool dragging: false
                    function sx(mouse) { return ncMa.mapToItem(ls, mouse.x, mouse.y).x; }
                    onPressed: mouse => { snapBack.stop(); pressSX = sx(mouse); lastSX = pressSX; startDX = nc.dragX; lastT = Date.now(); vx = 0; dragging = false; }
                    onPositionChanged: mouse => {
                        if (!pressed) return;
                        var x = sx(mouse);
                        if (!dragging && Math.abs(x - pressSX) > 6) { dragging = true; ls.st.poke(); }
                        if (!dragging) return;
                        nc.dragX = startDX + (x - pressSX);
                        var t = Date.now(), dt = Math.max(1, t - lastT);
                        vx = 0.7 * vx + 0.3 * ((x - lastSX) / dt * 1000);
                        lastSX = x; lastT = t;
                    }
                    onReleased: {
                        if (!dragging) return;
                        dragging = false;
                        if (Math.abs(nc.dragX) > nc.width / 3 || Math.abs(vx) > 900) {
                            var dir = (Math.abs(vx) > 900 ? vx : nc.dragX) > 0 ? 1 : -1;
                            flyOff.to = dir * (nc.width + 60 * ls.u); flyOff.restart();
                        } else snapBack.restart();
                    }
                    onCanceled: { dragging = false; snapBack.restart(); }
                    onClicked: if (Math.abs(nc.dragX) < 2) ls.askPassword()
                }
            }
        }
        Item {
            visible: ls.lockNotifs.length > 4
            width: parent.width; height: 26 * ls.u
            LGlass {
                anchors.horizontalCenter: parent.horizontalCenter
                width: moreTxt.implicitWidth + 24 * ls.u; height: parent.height
                cornerR: height / 2; thickness: 12; shadowAmt: 0.2
            }
            Text {
                id: moreTxt
                anchors.horizontalCenter: parent.horizontalCenter; anchors.verticalCenter: parent.verticalCenter
                text: (ls.lockNotifs.length - 4) + (ls.lockNotifs.length - 4 === 1 ? I18n.tr(" more notification") : I18n.tr(" more notifications"))
                color: Qt.rgba(1, 1, 1, 0.75); font.family: ls.fam; font.pixelSize: 12 * ls.u; font.weight: Font.Medium
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: ls.askPassword() }
        }
    }

    Item {
        id: clock
        anchors.horizontalCenter: parent.horizontalCenter
        y: (ls.shown && !ls.gone ? 0.075 : 0.035) * ls.height
        width: Math.max(dateTxt.implicitWidth, timeItem.width)
        transform: [
            Translate {
                y: -ls.pressTop * 0.45
                Behavior on y { enabled: !media.dragging; NumberAnimation { duration: 650; easing.type: Easing.OutQuint } }
            },
            Scale {
                origin.x: clock.width / 2; origin.y: 0
                xScale: 1 + 0.06 * ls.squishK(ls.pressTop)
                yScale: 1 - 0.14 * ls.squishK(ls.pressTop)
                Behavior on xScale { enabled: !media.dragging; NumberAnimation { duration: 650; easing.type: Easing.OutQuint } }
                Behavior on yScale { enabled: !media.dragging; NumberAnimation { duration: 650; easing.type: Easing.OutQuint } }
            }
        ]
        height: dateTxt.implicitHeight + timeItem.y - dateTxt.height + timeItem.height
        opacity: ls.shown && !ls.gone ? 1 : 0
        Behavior on y { NumberAnimation { duration: ls.leaving ? 420 : 650; easing.type: Easing.OutQuint } }
        Behavior on opacity { NumberAnimation { duration: ls.leaving ? 300 : 650; easing.type: Easing.OutQuint } }

        // the lock: unlatches when the password is right
        Item {
            id: padlock
            readonly property bool open: ls.leaving
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: dateTxt.top; anchors.bottomMargin: 10 * ls.u
            width: 16 * ls.u; height: 21 * ls.u
            layer.enabled: true
            layer.effect: MultiEffect { shadowEnabled: true; shadowBlur: 0.6; shadowOpacity: 0.25; shadowVerticalOffset: 1 }
            Rectangle {   // the shackle: lifts, then swings out to the right
                x: 3 * ls.u; y: 1 * ls.u
                width: 10 * ls.u; height: 15 * ls.u; radius: width / 2
                color: "transparent"; border.color: Qt.rgba(1, 1, 1, 0.92); border.width: Math.max(1.5, 2 * ls.u)
                transform: Translate {
                    x: padlock.open ? 6.5 * ls.u : 0
                    y: padlock.open ? -2 * ls.u : 0
                    Behavior on x { SequentialAnimation { PauseAnimation { duration: 80 } NumberAnimation { duration: 260; easing.type: Easing.OutQuint } } }
                    Behavior on y { SequentialAnimation { NumberAnimation { to: -4.5 * ls.u; duration: 80; easing.type: Easing.OutCubic } NumberAnimation { duration: 260; easing.type: Easing.OutQuint } } }
                }
            }
            Rectangle {   // the body
                anchors.bottom: parent.bottom
                width: parent.width; height: 12 * ls.u; radius: 3.5 * ls.u
                color: Qt.rgba(1, 1, 1, 0.92)
            }
        }

        MorphText {
            id: dateTxt
            horizontalAlignment: Text.AlignHCenter
            renderType: Text.NativeRendering
            anchors.horizontalCenter: parent.horizontalCenter
            text: I18n.locale().toString(ls.st.now, ls.ckShortDate ? I18n.tr("ddd MMM d") : I18n.tr("dddd, MMMM d"))
            color: Qt.rgba(1, 1, 1, 0.92)
            font.family: ls.ckFont === "serif" && ls.ckFontOk ? "Noto Serif Display" : ls.fam
            font.pixelSize: (ls.ckShortDate ? 23 : 25) * ls.u; font.weight: Font.DemiBold
            layer.enabled: true
            layer.effect: MultiEffect { shadowEnabled: true; shadowBlur: 0.6; shadowOpacity: 0.25; shadowVerticalOffset: 1 }
        }

        Item {
            id: timeItem
            anchors.top: dateTxt.bottom
            anchors.topMargin: -14 * ls.u
            anchors.horizontalCenter: parent.horizontalCenter
            width: timeTxt.implicitWidth + 40
            height: timeTxt.implicitHeight
            readonly property real mp: Math.max(48 * ls.u, ls.clockPx * 0.5)
            MorphText {
                id: timeTxt
                anchors.centerIn: parent
                horizontalAlignment: Text.AlignHCenter
                duration: 560
                useBlur: false
                animateWidth: false
                stretch: false
                scaleIn: 1.03; scaleOut: 0.97
                text: ls.st.use24h ? Qt.formatTime(ls.st.now, I18n.tr("H:mm")) : ((ls.st.now.getHours() % 12) || 12) + Qt.formatTime(ls.st.now, ":mm")
                color: "white"
                font.family: ls.ckFamily; font.pixelSize: ls.clockPx; font.weight: Font.Bold
                font.variableAxes: ({ "wght": ls.clockWght })
                font.letterSpacing: (ls.ckWeight < 330 ? 0 : -1.5) * ls.u
                renderType: Text.QtRendering
                visible: false
            }
            ShaderEffectSource {
                id: timeMaskRaw
                sourceItem: timeTxt; hideSource: true; visible: false; smooth: true
                sourceRect: Qt.rect(-timeItem.mp, -timeItem.mp, timeTxt.width + 2 * timeItem.mp, timeTxt.height + 2 * timeItem.mp)
            }
            MultiEffect {
                id: timeMaskFx
                width: timeMaskRaw.sourceRect.width; height: timeMaskRaw.sourceRect.height
                source: timeMaskRaw
                blurEnabled: true; blurMax: 48; blur: timeTxt.morphBlur
                autoPaddingEnabled: false
                visible: false
            }
            ShaderEffectSource { id: timeMask; sourceItem: timeMaskFx; visible: false; smooth: true }
            MultiEffect {
                id: timeHeightFx
                width: timeMaskFx.width; height: timeMaskFx.height
                source: timeMask
                blurEnabled: true; blurMax: 16
                blur: Math.max(0.12, Math.min(0.6, ls.clockPx * (ls.ckWeight < 330 ? 0.02 : 0.04) / 16))
                autoPaddingEnabled: false
                visible: false
            }
            ShaderEffectSource { id: timeHeight; sourceItem: timeHeightFx; visible: false; smooth: true }
            MultiEffect {
                x: timeTxt.x - timeItem.mp; y: timeTxt.y - timeItem.mp + 8 * ls.u
                width: timeMaskFx.width; height: timeMaskFx.height
                source: timeMask
                blurEnabled: true; blurMax: 64; blur: 1.0
                colorization: 1.0; colorizationColor: "black"; brightness: -1.0
                opacity: ls.ckGlass ? 0.22 : 0.12
                Behavior on opacity { NumberAnimation { duration: 500 } }
            }
            ShaderEffect {
                id: timeGlass
                x: timeTxt.x - timeItem.mp; y: timeTxt.y - timeItem.mp
                width: timeMaskFx.width; height: timeMaskFx.height
                fragmentShader: Qt.resolvedUrl("glasstext.frag.qsb")
                readonly property point fp: { ls.clockPx; clock.y; clock.x; timeItem.x; timeTxt.x; timeTxt.width; return timeGlass.mapToItem(ls, 0, 0); }
                property variant src: glassTex
                property variant mask: timeMask
                property variant hmap: timeHeight
                property vector2d itemSize: Qt.vector2d(width, height)
                property vector2d srcSize: Qt.vector2d(ls.width, ls.height)
                property vector2d srcOffset: Qt.vector2d(fp.x, fp.y)
                property real mode: ls.ckGlass ? 1 : 0
                property real intensity: ls.ckGlass ? ls.ckIntensity : 0.55 + 0.4 * ls.ckIntensity
                property real refract: (6 + 4 * (1 - ls.ckIntensity)) * ls.u
                property real bevel: 4.5
                property color tint: ls.ckTint
                property vector2d lightDir: Qt.vector2d(ls.lightX, ls.lightY)
                Behavior on mode { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }
                Behavior on intensity { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }
                Behavior on tint { ColorAnimation { duration: 500 } }
                onStatusChanged: if (status === ShaderEffect.Error) console.log("[yukilock] clock shader:", log)
            }
            Text {
                visible: timeGlass.status === ShaderEffect.Error
                anchors.fill: timeTxt
                text: timeTxt.text; font: timeTxt.font
                horizontalAlignment: Text.AlignHCenter
                color: Qt.rgba(1, 1, 1, 0.85)
            }
        }
    }

    readonly property string coverUrl: media.pl && media.pl.trackArtUrl ? media.pl.trackArtUrl : ""
    property int coverIdx: 0
    property real coverProg: 1
    property real coverSeed: 0
    property bool coverPending: false
    onCoverUrlChanged: {
        if (coverUrl === "" || !ls.isPrimary) return;
        var cur = coverIdx === 0 ? coverA : coverB;
        if (cur.source.toString() === coverUrl) return;
        if (cur.source.toString() === "") { cur.source = coverUrl; return; }
        (coverIdx === 0 ? coverB : coverA).source = coverUrl;
        coverPending = true;
        coverWait.restart();
        coverTry();
    }
    function coverTry() {
        if (!coverPending) return;
        var t = coverIdx === 0 ? coverB : coverA;
        if (t.status === Image.Loading && coverWait.running) return;
        coverPending = false;
        coverWait.stop();
        coverIdx = 1 - coverIdx;
        coverSeed = Math.random();
        coverAnim.restart();
        bgAnim.restart();
    }
    Timer { id: coverWait; interval: 1500; onTriggered: ls.coverTry() }
    NumberAnimation { id: coverAnim; target: ls; property: "coverProg"; from: 0; to: 1; duration: 1100; easing.type: Easing.InOutCubic }
    property real bgProg: 1
    NumberAnimation { id: bgAnim; target: ls; property: "bgProg"; from: 0; to: 1; duration: 650; easing.type: Easing.OutCubic }
    Image { id: coverA; visible: false; width: 600; height: 600; fillMode: Image.PreserveAspectCrop; asynchronous: true; mipmap: true; sourceSize: Qt.size(600, 600); onStatusChanged: ls.coverTry() }
    Image { id: coverB; visible: false; width: 600; height: 600; fillMode: Image.PreserveAspectCrop; asynchronous: true; mipmap: true; sourceSize: Qt.size(600, 600); onStatusChanged: ls.coverTry() }
    readonly property Item coverNew: coverIdx === 0 ? coverA : coverB
    readonly property Item coverOld: coverIdx === 0 ? coverB : coverA

    readonly property var player: {
        var ps = Mpris.players.values, best = null, bs = -1;
        for (var i = 0; i < ps.length; i++) {
            var p = ps[i];
            if (!p.trackTitle) continue;
            var sc = (p.isPlaying ? 100 : 0) + (p.trackArtUrl ? 8 : 0) + (p.trackArtist ? 4 : 0) + 2 + ((p.lengthSupported && p.length > 0) ? 1 : 0);
            if (sc > bs) { bs = sc; best = p; }
        }
        return best;
    }
    readonly property bool hasMedia: player !== null && player !== undefined && (player.trackTitle || "") !== ""
    readonly property bool artMode: (ls.st.npMode === "art" || ls.st.npMode === "artlyrics") && hasMedia && isPrimary && !leaving
    readonly property bool lyricsMode: (ls.st.npMode === "lyrics" || ls.st.npMode === "artlyrics") && hasMedia && isPrimary && !leaving
    readonly property bool sideMode: ls.st.npMode === "artlyrics" && hasMedia && isPrimary && !leaving
    property real sideT: sideMode ? 1 : 0
    Behavior on sideT { NumberAnimation { id: sideAnim; duration: 650; easing.type: Easing.OutQuint } }
    readonly property real sideGap: 32 * u
    readonly property real sideLyrW: Math.min(560 * u, width - 372 * u - sideGap - 96 * u)
    property real artT: artMode ? 1 : 0
    Behavior on artT { NumberAnimation { id: artAnim; duration: 650; easing.type: Easing.OutQuint } }
    property real lyrT: lyricsMode ? 1 : 0
    Behavior on lyrT { NumberAnimation { id: lyrAnim; duration: 650; easing.type: Easing.OutQuint } }
    readonly property bool npAnimating: artAnim.running || lyrAnim.running || sideAnim.running
    function clamp01(v) { return Math.max(0, Math.min(1, v)); }
    readonly property real squash: Math.max(artT, lyrT)
    readonly property var ckCfg: (ls.st.clockCfg && !ls.st.clockCfg.__ignore) ? ls.st.clockCfg : ({})
    readonly property string ckFont: ["rounded", "serif", "inter"].indexOf(ckCfg.f) >= 0 ? ckCfg.f : "rounded"
    readonly property bool ckFontOk: {
        var want = ckFont === "serif" ? "Noto Serif Display" : (ckFont === "inter" ? "Open Runde" : "Nunito");
        return Qt.fontFamilies().indexOf(want) >= 0;
    }
    readonly property string ckFamily: !ckFontOk ? "Open Runde"
        : (ckFont === "serif" ? "Noto Serif Display" : (ckFont === "inter" ? "Open Runde" : "Nunito"))
    readonly property int ckWeight: (typeof ckCfg.w === "number" && ckCfg.w >= 100 && ckCfg.w <= 1000) ? ckCfg.w : 1000
    readonly property bool ckGlass: ckCfg.m !== "solid"
    readonly property real ckIntensity: typeof ckCfg.i === "number" ? Math.max(0, Math.min(1, ckCfg.i))
                                       : (ckCfg.m === "liquid" ? 0.12 : (ckCfg.m === "solid" ? 0.8 : 0.6))
    readonly property color ckTint: (typeof ckCfg.c === "string" && ckCfg.c !== "") ? ckCfg.c : "#EEACBE"
    readonly property bool ckLiquid: ckGlass && ckIntensity < 0.35
    HoverHandler { id: lightHover }
    property real lightX: -0.6
    property real lightY: -0.8
    Behavior on lightX { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }
    Behavior on lightY { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }
    Timer {
        interval: 80; repeat: true; running: lightHover.hovered && ls.ckGlass && ls.isPrimary
        onTriggered: {
            var c = clock.mapToItem(ls, clock.width / 2, clock.height / 2);
            var dx = c.x - lightHover.point.position.x, dy = c.y - lightHover.point.position.y;
            var l = Math.sqrt(dx * dx + dy * dy) || 1;
            ls.lightX = -dx / l; ls.lightY = Math.min(-0.25, -dy / l);
        }
    }
    readonly property bool ckShortDate: ckCfg.d === "short"
    readonly property real ckBase: (ckFont === "serif" ? 168 : (ckFont === "rounded" ? 176 : 172))
                                   * (ckWeight < 330 ? 1.12 : 1.0)
    readonly property real clockPx: ckBase * (1 - 0.46 * squash) * u
    readonly property real clockWght: Math.max(100, Math.min(1000, ckWeight - 80 * squash * (ckWeight / 680)))
    readonly property real lyricsH: Math.min(ls.height * 0.42, 440 * ls.u)
    readonly property bool lyricsBelow: ls.st.mediaSlot !== "bottom"
    readonly property real panelRoom: Math.max(Math.max(0, artT) * (media.width + 24 * ls.u), lyricsBelow ? 0 : Math.max(0, lyrT) * (1 - sideT) * (lyricsH + 24 * ls.u))
    readonly property int springMs: 650
    readonly property real pressTop: media.dragging ? Math.max(0, media.slotTop - (media.base + media.dragOff)) : 0
    readonly property real pressBottom: media.dragging ? Math.max(0, (media.base + media.dragOff) - media.slotBottom) : 0
    function squishK(px) { return Math.min(1, px / (70 * u)); }

    Item {
        id: media
        visible: ls.isPrimary && opacity > 0.002
        readonly property bool expanded: ls.artMode
        readonly property real bigArt: width
        width: 372 * ls.u
        height: (150 * ls.u) + ((138 * ls.u) - (150 * ls.u)) * ls.artT
        x: (ls.width - width) / 2 - ls.sideT * (ls.sideLyrW + ls.sideGap) / 2
        readonly property bool on: ls.shown && !ls.leaving && ls.hasMedia
        onOnChanged: if (!on) ls.st.npMode = ""
        readonly property real slotTop: 0.075 * ls.height + clock.height + 22 * ls.u + ls.panelRoom
        readonly property real slotBottom: ls.height - login.height - 78 * ls.u - height - 26 * ls.u
        readonly property real base: ls.st.mediaSlot === "bottom" ? slotBottom : slotTop
        property real dragOff: 0
        property bool settling: false
        readonly property bool dragging: mediaDrag.active
        y: base + dragOff
        property bool settled: false
        Timer { running: ls.shown; interval: 900; onTriggered: media.settled = true }
        opacity: on ? 1 : 0
        scale: !on ? 0.94 : (dragging ? 1.04 : 1)
        transform: Scale {
            origin.x: media.width / 2; origin.y: ls.pressTop > 0 ? 0 : media.height
            xScale: 1 + 0.05 * ls.squishK(Math.max(ls.pressTop, ls.pressBottom))
            yScale: 1 - 0.10 * ls.squishK(Math.max(ls.pressTop, ls.pressBottom))
            Behavior on xScale { enabled: !media.dragging; NumberAnimation { duration: 650; easing.type: Easing.OutQuint } }
            Behavior on yScale { enabled: !media.dragging; NumberAnimation { duration: 650; easing.type: Easing.OutQuint } }
        }
        z: dragging ? 10 : 0
        Behavior on y { enabled: media.settled && !media.dragging && !media.settling && !ls.npAnimating; NumberAnimation { duration: 650; easing.type: Easing.OutQuint } }

        DragHandler {
            id: mediaDrag
            target: null
            xAxis.enabled: false
            cursorShape: Qt.ClosedHandCursor
            onTranslationChanged: {
                if (!active) return;
                var lo = media.slotTop - media.base, hi = media.slotBottom - media.base, t = translation.y;
                if (t < lo) t = lo - Math.sqrt(lo - t) * 7;
                else if (t > hi) t = hi + Math.sqrt(t - hi) * 7;
                media.dragOff = t;
            }
            onActiveChanged: {
                ls.st.poke();
                if (active) { settleAnim.stop(); return; }
                var cur = media.base + media.dragOff;
                var slot = Math.abs(cur - media.slotBottom) < Math.abs(cur - media.slotTop) ? "bottom" : "top";
                media.settling = true;
                var newBase = slot === "bottom" ? media.slotBottom : media.slotTop;
                media.dragOff = cur - newBase;
                ls.st.setMediaSlot(slot);
                settleAnim.restart();
            }
        }
        NumberAnimation {
            id: settleAnim
            target: media; property: "dragOff"; to: 0
            duration: 650; easing.type: Easing.OutQuint
            onFinished: media.settling = false
        }
        Behavior on opacity { SequentialAnimation { PauseAnimation { duration: ls.inDelay(90) } NumberAnimation { duration: 500; easing.type: Easing.OutQuint } } }
        Behavior on scale { SequentialAnimation { PauseAnimation { duration: ls.inDelay(90) } NumberAnimation { duration: 650; easing.type: Easing.OutQuint } } }

        property var pl: null
        Connections { target: ls; function onPlayerChanged() { if (ls.player) media.pl = ls.player; } }
        Component.onCompleted: pl = ls.player

        LGlass {
            anchors.fill: parent
            cornerR: 28 * ls.u; thickness: 26; tint: Math.max(ls.gTint, 0.48); shadowAmt: 0.55
        }
        HoverHandler { id: mediaHover }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 6 * ls.u
            width: 34 * ls.u; height: 4 * ls.u; radius: height / 2
            color: "white"
            opacity: media.dragging ? 0.7 : (mediaHover.hovered ? 0.35 : 0)
            Behavior on opacity { NumberAnimation { duration: 220 } }
        }

        Item {
            id: art
            parent: ls
            z: media.z + 1
            visible: media.visible
            opacity: media.opacity
            readonly property real r: (11 * ls.u) + ((28 * ls.u) - (11 * ls.u)) * ls.artT
            x: (media.x + 16 * ls.u) + ((media.x) - (media.x + 16 * ls.u)) * ls.artT
            y: (media.y + 16 * ls.u) + ((media.y - media.bigArt - 24 * ls.u) - (media.y + 16 * ls.u)) * ls.artT
            width: (58 * ls.u) + ((media.bigArt) - (58 * ls.u)) * ls.artT
            height: width
            RectangularShadow {
                anchors.fill: parent
                radius: art.r
                blur: 40 * ls.u; spread: 0
                offset.y: 14 * ls.u
                color: Qt.rgba(0, 0, 0, 0.55)
                opacity: Math.max(0, Math.min(1, ls.artT))
            }
            Rectangle { anchors.fill: parent; radius: art.r; color: Qt.rgba(1, 1, 1, 0.12) }
            TapHandler {
                onTapped: {
                    var m = ls.st.npMode;
                    ls.st.npMode = m === "" ? "art" : m === "art" ? "" : m === "lyrics" ? "artlyrics" : "lyrics";
                    ls.st.poke();
                }
            }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            Glyph {
                visible: artImg.status !== Image.Ready
                anchors.centerIn: parent; width: 24 * ls.u; height: 24 * ls.u
                kind: "note"; color: Qt.rgba(1, 1, 1, 0.6)
            }
            ShaderEffectSource { id: covOldSrc; sourceItem: ls.coverOld; visible: false; smooth: true; mipmap: true }
            ShaderEffectSource { id: covNewSrc; sourceItem: ls.coverNew; visible: false; smooth: true; mipmap: true }
            ShaderEffect {
                id: artImg
                anchors.fill: parent
                readonly property int status: ls.coverNew.status
                visible: ls.coverUrl !== ""
                opacity: ls.coverNew.status === Image.Ready ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutQuint } }
                fragmentShader: Qt.resolvedUrl("burn.frag.qsb")
                property variant oldTex: covOldSrc
                property variant newTex: covNewSrc
                property real progress: ls.coverProg
                property vector2d itemSize: Qt.vector2d(width, height)
                property real radius: art.r
                property real seed: ls.coverSeed
            }
            Rectangle {
                anchors.fill: parent; radius: art.r; color: "transparent"
                border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.14)
            }
        }

        Column {
            id: txtCol
            x: (87 * ls.u) + ((18 * ls.u) - (87 * ls.u)) * ls.artT
            y: (16 * ls.u + (58 * ls.u - height) / 2) + ((16 * ls.u) - (16 * ls.u + (58 * ls.u - height) / 2)) * ls.artT
            width: media.width - x - 18 * ls.u
            spacing: 2 * ls.u
            MorphText {
                width: parent.width; elide: Text.ElideRight
                text: media.pl ? (media.pl.trackTitle || "") : ""
                horizontalAlignment: media.expanded ? Text.AlignHCenter : Text.AlignLeft
                color: "white"; font.family: ls.fam; font.pixelSize: 15 * ls.u; font.weight: Font.DemiBold; animateWidth: false
            }
            MorphText {
                width: parent.width; elide: Text.ElideRight
                text: media.pl ? (media.pl.trackArtist || media.pl.identity || "") : ""
                horizontalAlignment: media.expanded ? Text.AlignHCenter : Text.AlignLeft
                color: Qt.rgba(1, 1, 1, 0.66); font.family: ls.fam; font.pixelSize: 13 * ls.u; animateWidth: false
            }
        }

        Item {
            id: scrub
            x: 18 * ls.u; width: parent.width - 36 * ls.u
            y: (88 * ls.u) + ((txtCol.y + txtCol.height + 10 * ls.u) - (88 * ls.u)) * ls.artT
            height: 16 * ls.u
            readonly property real len: media.pl && media.pl.lengthSupported ? media.pl.length : 0
            property real pos: 0
            readonly property real frac: len > 0 ? Math.max(0, Math.min(1, pos / len)) : 0
            function fmt(s) { s = Math.max(0, Math.floor(s)); var m = Math.floor(s / 60), r = s % 60; return m + ":" + (r < 10 ? "0" : "") + r; }
            Timer {
                interval: 500; repeat: true; triggeredOnStart: true
                running: media.visible && media.pl !== null
                onTriggered: {
                    if (!media.pl) return;
                    if (media.pl.positionSupported) {
                        media.pl.positionChanged(); scrub.pos = media.pl.position;
                        ls.posBase = scrub.pos; ls.posAt = Date.now(); ls.posPlaying = media.pl.isPlaying;
                    }
                }
            }
            TabularText {
                id: tL
                anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                text: scrub.fmt(scrub.pos)
                color: Qt.rgba(1, 1, 1, 0.6); font.family: ls.fam; font.pixelSize: 11 * ls.u; font.features: { "tnum": 1 }
            }
            TabularText {
                id: tR
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                text: scrub.len > 0 ? "-" + scrub.fmt(scrub.len - scrub.pos) : "--:--"
                color: Qt.rgba(1, 1, 1, 0.6); font.family: ls.fam; font.pixelSize: 11 * ls.u; font.features: { "tnum": 1 }
            }
            Item {
                id: bar
                anchors.left: tL.right; anchors.right: tR.left
                anchors.leftMargin: 10 * ls.u; anchors.rightMargin: 10 * ls.u
                anchors.verticalCenter: parent.verticalCenter
                height: (barMa.containsMouse || barMa.pressed ? 8 : 5) * ls.u
                Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }
                Rectangle { anchors.fill: parent; radius: height / 2; color: Qt.rgba(1, 1, 1, 0.22) }
                Rectangle {
                    height: parent.height; radius: height / 2
                    width: Math.max(height, parent.width * scrub.frac)
                    color: Qt.rgba(1, 1, 1, 0.88)
                    Behavior on width { NumberAnimation { duration: 480; easing.type: Easing.Linear } }
                }
                MouseArea {
                    id: barMa
                    anchors.fill: parent; anchors.margins: -8
                    hoverEnabled: true
                    enabled: media.pl !== null && media.pl.canSeek && scrub.len > 0
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: mouse => {
                        var f = Math.max(0, Math.min(1, (mouse.x - 8) / bar.width));
                        media.pl.position = f * scrub.len;
                        scrub.pos = f * scrub.len;
                        ls.posBase = scrub.pos; ls.posAt = Date.now();
                    }
                }
            }
        }

        Item {
            id: lyrBtn
            x: media.width - 16 * ls.u - width
            y: scrub.y + scrub.height + 6 * ls.u
            width: 32 * ls.u; height: 34 * ls.u
            readonly property bool active: ls.st.npMode === "lyrics" || ls.st.npMode === "artlyrics"
            opacity: ls.lyrStatus === "none" || ls.lyrStatus === "instrumental" ? 0.4 : 1
            Rectangle {
                anchors.centerIn: parent
                width: 30 * ls.u; height: width; radius: 9 * ls.u
                color: lyrBtn.active ? Qt.rgba(1, 1, 1, 0.92) : Qt.rgba(1, 1, 1, lyrMa.containsMouse ? 0.14 : 0)
                scale: lyrMa.pressed ? 0.88 : 1
                Behavior on color { ColorAnimation { duration: 220 } }
                Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutQuint } }
                Canvas {
                    id: quoteIcon
                    anchors.centerIn: parent
                    width: 18 * ls.u; height: width
                    property color ink: lyrBtn.active ? "#1c1c1e" : "white"
                    onInkChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    onPaint: {
                        var c = getContext("2d"); c.reset();
                        var s = width / 18; c.scale(s, s);
                        c.fillStyle = ink; c.strokeStyle = ink; c.lineWidth = 1.5; c.lineJoin = "round";
                        c.beginPath();
                        c.moveTo(4.5, 2.5); c.lineTo(13.5, 2.5); c.arcTo(16, 2.5, 16, 5, 2.5); c.lineTo(16, 10.5); c.arcTo(16, 13, 13.5, 13, 2.5);
                        c.lineTo(8, 13); c.lineTo(4.6, 15.8); c.lineTo(4.6, 13); c.arcTo(2, 13, 2, 10.5, 2.5); c.lineTo(2, 5); c.arcTo(2, 2.5, 4.5, 2.5, 2.5);
                        c.closePath(); c.stroke();
                        function q(x) { c.beginPath(); c.arc(x, 7, 1.35, 0, Math.PI * 2); c.fill(); c.beginPath(); c.moveTo(x + 1.2, 7); c.quadraticCurveTo(x + 1.3, 9.6, x - 0.6, 10.4); c.stroke(); }
                        q(6.6); q(10.8);
                    }
                }
            }
            MouseArea {
                id: lyrMa
                anchors.fill: parent; anchors.margins: -4
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    var m = ls.st.npMode;
                    ls.st.npMode = m === "" ? "lyrics" : m === "lyrics" ? "" : m === "art" ? "artlyrics" : "art";
                    if (ls.lyricsMode && (ls.lyrStatus === "idle" || ls.lyrStatus === "none")) ls.fetchLyrics();
                    ls.st.poke();
                }
            }
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            y: scrub.y + scrub.height + 6 * ls.u
            spacing: 26 * ls.u
            Repeater {
                model: ["prev", "play", "next"]
                delegate: Item {
                    id: tb
                    required property string modelData
                    readonly property bool big: modelData === "play"
                    width: (big ? 38 : 32) * ls.u; height: 34 * ls.u
                    readonly property bool can: media.pl !== null && (modelData === "prev" ? media.pl.canGoPrevious
                                                : modelData === "next" ? media.pl.canGoNext : media.pl.canTogglePlaying)
                    opacity: can ? 1 : 0.35
                    Rectangle {
                        anchors.centerIn: parent
                        width: 40 * ls.u; height: width; radius: width / 2
                        color: Qt.rgba(1, 1, 1, tma.pressed ? 0.20 : 0.12)
                        opacity: tma.containsMouse ? 1 : 0
                        scale: tma.containsMouse ? 1 : 0.6
                        Behavior on opacity { NumberAnimation { duration: 180 } }
                        Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutQuint } }
                    }
                    MorphGlyph {
                        anchors.centerIn: parent
                        width: (tb.big ? 26 : 22) * ls.u; height: width
                        kind: tb.modelData === "play" ? (media.pl && media.pl.isPlaying ? "pause" : "play") : tb.modelData
                        color: "white"
                        scale: tma.pressed ? 0.84 : 1
                        Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutQuint } }
                    }
                    MouseArea {
                        id: tma
                        anchors.fill: parent; anchors.margins: -4
                        hoverEnabled: true
                        enabled: tb.can
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (tb.modelData === "prev") media.pl.previous();
                            else if (tb.modelData === "next") media.pl.next();
                            else media.pl.togglePlaying();
                        }
                    }
                }
            }
        }
    }

    property real posBase: 0
    property real posAt: 0
    property bool posPlaying: false
    property real estPos: 0
    Timer {
        interval: 50; repeat: true
        running: ls.lyricsMode || ls.lyrT > 0.01
        onTriggered: ls.estPos = ls.posBase + (ls.posPlaying ? (Date.now() - ls.posAt) / 1000 : 0)
    }

    property string canvasVideo: ""
    readonly property string spotifyTrackId: {
        if (!media.pl) return "";
        var md = media.pl.metadata || {};
        var candidates = [String(md["xesam:url"] || ""), String(md["mpris:trackid"] || ""), String(media.pl.uniqueId || "")];
        for (var i = 0; i < candidates.length; i++) {
            var m = candidates[i].match(/(?:spotify:track:|open\.spotify\.com\/track\/|\/com\/spotify\/track\/)([a-zA-Z0-9]{22})/i);
            if (m) return m[1];
        }
        return "";
    }
    onTrackKeyChanged: { lyrFetchDelay.restart(); canvasDelay.restart(); }
    Timer {
        id: canvasDelay; interval: 500
        onTriggered: {
            ls.canvasVideo = "";
            if (media.pl && (ls.spotifyTrackId !== "" || (media.pl.identity || "").toLowerCase().indexOf("spotify") >= 0)) {
                canvasProc.running = false;
                var arg = ls.spotifyTrackId !== "" ? ls.spotifyTrackId : ((media.pl.trackArtist || "") + " " + (media.pl.trackTitle || ""));
                canvasProc.command = ["python3", Quickshell.env("HOME") + "/.config/quickshell/YukiLock/spotify-canvas.py", arg];
                canvasProc.running = true;
            }
        }
    }
    Process {
        id: canvasProc
        stdout: StdioCollector {
            onStreamFinished: {
                var p = (text || "").trim();
                if (p.length > 0) ls.canvasVideo = p;
            }
        }
    }

    property var lyrLines: []
    property string lyrStatus: "idle"
    readonly property string trackKey: media.pl ? (media.pl.trackArtist || "") + "\u0001" + (media.pl.trackTitle || "") : ""
    Timer { id: lyrFetchDelay; interval: 400; onTriggered: { ls.lyrTries = 0; ls.fetchLyrics(); } }
    property int lyrTries: 0
    Timer { id: lyrRetry; interval: 12000; onTriggered: ls.fetchLyrics() }
    function fetchLyrics() {
        if (!ls.isPrimary || !media.pl || !(media.pl.trackTitle || "")) { lyrLines = []; lyrStatus = "idle"; return; }
        lyrLines = []; lyrStatus = "loading";
        var len = media.pl.lengthSupported ? Math.round(media.pl.length) : 0;
        lyrProc.running = false;
        lyrProc.command = ["sh", "-c", ls.lyrScript, "sh", media.pl.trackArtist || "", media.pl.trackTitle || "", media.pl.trackAlbum || "", len > 0 ? String(len) : ""];
        lyrProc.running = true;
    }
    readonly property string lyrScript: [
        'a="$1"; t="$2"; al="$3"; d="${4:-0}"; c="$HOME/.cache/yukilock/lyrics"; mkdir -p "$c"',
        'k=$(printf "%s|%s" "$a" "$t" | md5sum | cut -c1-16); f="$c/$k.json"',
        '[ -s "$f" ] && { cat "$f"; exit 0; }',
        'tmp=$(mktemp); answered=0; r=""',
        'bare=$(printf "%s" "$t" | sed -E "s/ *[(\\[][^)\\]]*[)\\]]//g; s/ +- +(.*[Rr]emaster.*|[Ll]ive.*|[Rr]adio [Ee]dit.*)$//")',
        'ne() { code=$(curl -s --max-time 6 -A "Mozilla/5.0" -o "$tmp" -w "%{http_code}" -G "https://music.163.com/api/search/get" --data-urlencode "s=$1" -d type=1 -d limit=10); [ "$code" = 200 ] || return 1; answered=1',
        '  id=$(jq -r --arg t "$bare" --argjson d "$d" \'def n: ascii_downcase | gsub("[^\\\\p{L}\\\\p{N}]"; ""); ($t | n) as $q | [.result.songs[]? | select((.name | n) as $nm | ($nm == $q) or ($nm | startswith($q)) or ($q | startswith($nm))) | select($d == 0 or (((.duration / 1000) - $d) | fabs) <= 4)][0].id // empty\' "$tmp")',
        '  [ -n "$id" ] || return 1',
        '  curl -s --max-time 6 -A "Mozilla/5.0" -o "$tmp" "https://music.163.com/api/song/lyric?id=$id&lv=1" || return 1',
        '  l=$(jq -r ".lrc.lyric // empty" "$tmp"); case "$l" in *"[0"*|*"[1"*) ;; *) return 1;; esac',
        '  r=$(jq -nc --arg l "$l" "{syncedLyrics: \\$l}"); }',
        'ne "$a $bare" || ne "$bare"',
        'ua="YukiLock/1.0 (https://github.com/xuefeng1331/YukiShell)"; api=https://lrclib.net/api',
        'req() { n=0; while [ $n -lt 2 ]; do code=$(curl -s --max-time 8 -A "$ua" -o "$tmp" -w "%{http_code}" -G "$@"); case "$code" in 200) answered=1; return 0;; 404) answered=1; return 1;; 429) n=$((n+1)); sleep 1.5;; *) return 1;; esac; done; return 1; }',
        'pick=\'[.[] | select(.syncedLyrics != null or .plainLyrics != null) | select($d == 0 or (((.duration // 0) - $d) | fabs) <= 4)] | ([.[] | select(.syncedLyrics != null)][0] // .[0]) // empty\'',
        'lsearch() { req "$api/search" "$@" && r=$(jq -c --argjson d "$d" "$pick" "$tmp"); }',
        '[ -z "$r" ] && lsearch --data-urlencode "track_name=$t" --data-urlencode "artist_name=$a"',
        '[ -z "$r" ] && [ "$bare" != "$t" ] && lsearch --data-urlencode "track_name=$bare" --data-urlencode "artist_name=$a"',
        '[ -z "$r" ] && lsearch --data-urlencode "q=$a $bare"',
        'rm -f "$tmp"',
        'if [ -z "$r" ] || [ "$(printf "%s" "$r" | jq -r ".syncedLyrics // empty" 2>/dev/null)" = "" ]; then',
        '  g=$(python3 "$HOME/.config/quickshell/YukiLock/genius-lyrics.py" "$a" "$bare" "$c" 2>/dev/null || true)',
        '  if [ -n "$g" ] && [ "$g" != "{}" ]; then',
        '    gp=$(printf "%s" "$g" | jq -r ".plain // empty" 2>/dev/null)',
        '    if [ -n "$gp" ]; then r=$(jq -nc --arg p "$gp" "{plainLyrics: \\$p}"); answered=1; fi',
        '  fi',
        'fi',
        'if [ -n "$r" ]; then printf "%s" "$r" | jq -c "{synced: .syncedLyrics, plain: .plainLyrics, instrumental: .instrumental}" | tee "$f"',
        'elif [ "$answered" = 1 ]; then echo "{}" | tee "$f"',
        'else echo "{\\"retry\\":true}"; fi'
    ].join("\n")
    Process {
        id: lyrProc
        stdout: StdioCollector {
            onStreamFinished: {
                var o = {};
                try { o = JSON.parse(text || "{}"); } catch (e) { o = {}; }
                var out = [], i, m;
                if (o.synced) {
                    var ls2 = o.synced.split("\n");
                    for (i = 0; i < ls2.length; i++) {
                        var line = ls2[i], tags = [], re = /\[(\d+):(\d+(?:\.\d+)?)\]/g;
                        while ((m = re.exec(line)) !== null) tags.push(parseInt(m[1]) * 60 + parseFloat(m[2]));
                        var txt = line.replace(/\[[^\]]*\]/g, "").trim();
                        if (/^(制作人|作词|作曲|编曲|混音|母带|制作|和声|吉他|贝斯|鼓|录音|监制|出品|发行|OP|SP|Producer|Lyricist|Composer|Lyrics|Composed|Written)\s*[:：]/i.test(txt)) continue;
                        for (var j = 0; j < tags.length; j++) out.push({ t: tags[j], text: txt });
                    }
                    out.sort(function (a, b) { return a.t - b.t; });
                    ls.lyrLines = out; ls.lyrStatus = out.length > 0 ? "synced" : "none";
                } else if (o.plain) {
                    var pl = o.plain.split("\n");
                    for (i = 0; i < pl.length; i++) out.push({ t: -1, text: pl[i].trim() });
                    ls.lyrLines = out; ls.lyrStatus = "plain";
                } else if (o.retry) {
                    if (ls.lyrTries < 4) { ls.lyrTries++; ls.lyrStatus = "loading"; lyrRetry.restart(); }
                    else { ls.lyrLines = []; ls.lyrStatus = "offline"; }
                } else if (o.instrumental) {
                    ls.lyrLines = []; ls.lyrStatus = "instrumental";
                } else {
                    ls.lyrLines = []; ls.lyrStatus = "none";
                }
            }
        }
    }

    readonly property int lyrCur: {
        if (lyrStatus !== "synced") return -1;
        var p = estPos + 0.25, c = -1;
        for (var i = 0; i < lyrLines.length; i++) { if (lyrLines[i].t <= p) c = i; else break; }
        return c;
    }

    Item {
        id: lyr
        visible: ls.lyrT > 0.01 && media.visible
        clip: true
        z: media.z + 1
        readonly property real wTop: Math.min(ls.width - 80 * ls.u, 620 * ls.u)
        readonly property real hSide: media.width + 24 * ls.u + media.height
        readonly property real belowY: media.y + media.height + 24 * ls.u
        readonly property real belowH: Math.max(140 * ls.u, Math.min(ls.lyricsH, (ls.height - login.height - 78 * ls.u - 24 * ls.u) - belowY))
        readonly property real soloH: ls.lyricsBelow ? belowH : ls.lyricsH
        readonly property real soloY: ls.lyricsBelow ? belowY : media.y - ls.lyricsH - 24 * ls.u
        readonly property real sideY: media.y - media.width - 24 * ls.u
        width: wTop + (ls.sideLyrW - wTop) * ls.sideT
        height: soloH + (hSide - soloH) * ls.sideT
        x: (ls.width - wTop) / 2 + ((media.x + media.width + ls.sideGap) - (ls.width - wTop) / 2) * ls.sideT
        y: soloY + (sideY - soloY) * ls.sideT
        opacity: ls.clamp01(ls.lyrT) * media.opacity
        scale: 0.94 + 0.06 * ls.lyrT
        transformOrigin: ls.sideMode ? Item.Left : (ls.lyricsBelow ? Item.Top : Item.Bottom)

        property real manual: 0
        Timer { id: manualReset; interval: 3500; onTriggered: if (ls.lyrStatus === "synced") lyr.manual = 0 }
        WheelHandler {
            onWheel: ev => { lyr.manual = Math.max(-200 * ls.u, lyr.manual - ev.angleDelta.y * 0.6); manualReset.restart(); ls.st.poke(); }
        }
        Behavior on manual { NumberAnimation { duration: 260; easing.type: Easing.OutQuint } }

        readonly property real target: {
            var it = ls.lyrCur >= 0 ? lyrRep.itemAt(ls.lyrCur) : null;
            var base = it ? it.y - height * 0.30 : -height * 0.30;
            return base + manual;
        }

        Item {
            id: lyrView
            anchors.fill: parent
            clip: true
            layer.enabled: true
            layer.effect: ShaderEffect {
                fragmentShader: Qt.resolvedUrl("fade.frag.qsb")
                property real fadeTop: 0.24
                property real fadeBottom: 0.30
            }
            Column {
                id: lyrCol
                width: parent.width
                spacing: 20 * ls.u
                Repeater {
                    id: lyrRep
                    model: ls.lyrLines
                    delegate: Item {
                        id: ln
                        required property var modelData
                        required property int index
                        readonly property int rel: ls.lyrCur < 0 ? 0 : index - ls.lyrCur
                        readonly property bool cur: ls.lyrStatus === "synced" && index === ls.lyrCur
                        readonly property bool gap: (modelData.text || "") === ""
                        width: lyrCol.width
                        height: gap ? 34 * ls.u : lt.implicitHeight
                        transform: Translate {
                            id: lnTr
                            y: -lyr.target
                            Behavior on y { NumberAnimation { duration: 500 + Math.max(0, Math.min(8, ln.rel)) * 20; easing.type: Easing.OutQuint } }
                        }
                        opacity: ls.lyrStatus !== "synced" ? 0.9 : (cur ? 1 : (Math.abs(rel) === 1 ? 0.42 : 0.26))
                        Behavior on opacity { NumberAnimation { duration: 380 } }
                        Text {
                            id: lt
                            visible: !ln.gap
                            width: parent.width
                            text: ln.modelData.text
                            wrapMode: Text.WordWrap
                            color: "white"
                            font.family: ls.fam; font.pixelSize: 31 * ls.u; font.weight: Font.Bold
                            lineHeight: 1.08
                            transformOrigin: Item.Left
                            scale: ln.cur || ls.lyrStatus !== "synced" ? 1 : 0.965
                            Behavior on scale { NumberAnimation { duration: 420; easing.type: Easing.OutQuint } }
                            layer.enabled: ls.lyrStatus === "synced" && !ln.cur && Math.abs(ln.rel) <= 6
                            layer.effect: MultiEffect { blurEnabled: true; blurMax: 16; blur: Math.min(0.55, 0.14 * Math.abs(ln.rel)) }
                        }
                        Row {
                            visible: ln.gap
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 9 * ls.u
                            Repeater {
                                model: 3
                                delegate: Rectangle {
                                    required property int index
                                    width: 11 * ls.u; height: width; radius: width / 2
                                    color: "white"
                                    opacity: ln.cur ? 0.95 : 0.35
                                    SequentialAnimation on scale {
                                        running: ln.cur; loops: Animation.Infinite
                                        PauseAnimation { duration: index * 160 }
                                        NumberAnimation { from: 0.7; to: 1.15; duration: 520; easing.type: Easing.InOutSine }
                                        NumberAnimation { from: 1.15; to: 0.7; duration: 520; easing.type: Easing.InOutSine }
                                    }
                                }
                            }
                        }
                        readonly property real shownY: y + lnTr.y
                        readonly property bool inBand: shownY + height > lyr.height * 0.20 && shownY < lyr.height * 0.74
                        TapHandler {
                            enabled: ln.inBand && ls.lyrStatus === "synced" && media.pl && media.pl.canSeek
                            onTapped: {
                                media.pl.position = ln.modelData.t;
                                ls.posBase = ln.modelData.t; ls.posAt = Date.now(); scrub.pos = ln.modelData.t;
                                lyr.manual = 0; ls.st.poke();
                            }
                        }
                        HoverHandler { enabled: ln.inBand && ls.lyrStatus === "synced"; cursorShape: Qt.PointingHandCursor }
                    }
                }
            }
        }
        MorphText {
            anchors.centerIn: parent
            horizontalAlignment: Text.AlignHCenter
            visible: ls.lyrStatus === "loading" || ls.lyrStatus === "none" || ls.lyrStatus === "instrumental" || ls.lyrStatus === "offline"
            text: ls.lyrStatus === "loading" ? I18n.tr("Loading lyrics…") : (ls.lyrStatus === "instrumental" ? I18n.tr("Instrumental")
                  : (ls.lyrStatus === "offline" ? I18n.tr("Lyrics are unavailable right now") : I18n.tr("No lyrics for this song")))
            color: Qt.rgba(1, 1, 1, 0.55)
            font.family: ls.fam; font.pixelSize: 20 * ls.u; font.weight: Font.DemiBold
        }
    }

    Column {
        id: login
        visible: ls.isPrimary
        transform: [
            Translate {
                y: ls.pressBottom * 0.45
                Behavior on y { enabled: !media.dragging; NumberAnimation { duration: 650; easing.type: Easing.OutQuint } }
            },
            Scale {
                origin.x: login.width / 2; origin.y: login.height
                xScale: 1 + 0.06 * ls.squishK(ls.pressBottom)
                yScale: 1 - 0.14 * ls.squishK(ls.pressBottom)
                Behavior on xScale { enabled: !media.dragging; NumberAnimation { duration: 650; easing.type: Easing.OutQuint } }
                Behavior on yScale { enabled: !media.dragging; NumberAnimation { duration: 650; easing.type: Easing.OutQuint } }
            }
        ]
        anchors.horizontalCenter: parent.horizontalCenter
        y: ls.height - height - (ls.shown && !ls.leaving ? 78 : 30) * ls.u
        opacity: ls.shown && !ls.leaving ? 1 : 0
        spacing: 10 * ls.u
        Behavior on y { SequentialAnimation { PauseAnimation { duration: ls.inDelay(200) } NumberAnimation { duration: ls.leaving ? 380 : 650; easing.type: Easing.OutQuint } } }
        Behavior on opacity { SequentialAnimation { PauseAnimation { duration: ls.inDelay(200) } NumberAnimation { duration: ls.leaving ? 260 : 650; easing.type: Easing.OutQuint } } }

        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 70 * ls.u; height: width
            scale: ls.st.engaged ? 1.0 : 0.94
            Behavior on scale { NumberAnimation { duration: 650; easing.type: Easing.OutQuint } }
            Rectangle {
                anchors.fill: parent; radius: width / 2
                color: Qt.rgba(1, 1, 1, 0.16)
                Text {
                    anchors.centerIn: parent
                    visible: avatarImg.status !== Image.Ready
                    text: (ls.st.userName || "?").charAt(0).toUpperCase()
                    color: "white"; font.family: ls.fam; font.pixelSize: 30 * ls.u; font.weight: Font.DemiBold
                }
            }
            Item {
                id: avMask
                anchors.fill: parent; visible: false
                layer.enabled: true; layer.smooth: true
                Rectangle { anchors.fill: parent; radius: width / 2; color: "black" }
            }
            Image {
                id: avatarImg
                anchors.fill: parent
                source: ls.st.avatar !== "" ? "file://" + ls.st.avatar : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true; smooth: true; mipmap: true
                sourceSize: Qt.size(256, 256)
                layer.enabled: true; layer.smooth: true
                layer.effect: MultiEffect { maskEnabled: true; maskSource: avMask; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 }
            }
            Rectangle {
                anchors.fill: parent; radius: width / 2; color: "transparent"
                border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.22)
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: ls.st.userName
            color: "white"; font.family: ls.fam; font.pixelSize: 15 * ls.u; font.weight: Font.DemiBold
            layer.enabled: true
            layer.effect: MultiEffect { shadowEnabled: true; shadowBlur: 0.5; shadowOpacity: 0.3; shadowVerticalOffset: 1 }
        }

        Item {
            id: pwBox
            anchors.horizontalCenter: parent.horizontalCenter
            width: (ls.st.pass.length > 0 || ls.st.engaged ? 236 : 210) * ls.u
            height: 36 * ls.u
            Behavior on width { NumberAnimation { duration: 450; easing.type: Easing.OutQuint } }
            readonly property bool pressed: pwMa.pressed || ls.enterHeld
            transform: [
                Translate { id: shakeT; x: 0 },
                Scale {
                    origin.x: pwBox.width / 2; origin.y: pwBox.height / 2
                    xScale: pwBox.pressed ? 1.045 : 1.0
                    yScale: pwBox.pressed ? 0.86 : 1.0
                    Behavior on xScale { NumberAnimation { duration: pwBox.pressed ? 140 : 420; easing.type: Easing.OutQuint } }
                    Behavior on yScale { NumberAnimation { duration: pwBox.pressed ? 140 : 420; easing.type: Easing.OutQuint } }
                }
            ]

            SequentialAnimation {
                id: shake
                NumberAnimation { target: shakeT; property: "x"; to: -16 * ls.u; duration: 55; easing.type: Easing.OutQuint }
                NumberAnimation { target: shakeT; property: "x"; to: 14 * ls.u; duration: 80; easing.type: Easing.InOutQuad }
                NumberAnimation { target: shakeT; property: "x"; to: -10 * ls.u; duration: 75; easing.type: Easing.InOutQuad }
                NumberAnimation { target: shakeT; property: "x"; to: 7 * ls.u; duration: 70; easing.type: Easing.InOutQuad }
                NumberAnimation { target: shakeT; property: "x"; to: -3 * ls.u; duration: 65; easing.type: Easing.InOutQuad }
                NumberAnimation { target: shakeT; property: "x"; to: 0; duration: 90; easing.type: Easing.OutQuint }
            }
            Connections { target: ls.st; function onFailsChanged() { if (ls.st.fails > 0) shake.restart(); } }

            Item {
                id: pwGlow
                anchors.fill: parent
                opacity: 0
                RectangularShadow { anchors.fill: parent; radius: height / 2; blur: 26 * ls.u; spread: 2 * ls.u; color: Qt.rgba(1, 1, 1, 0.55) }
            }
            SequentialAnimation {
                id: pwPulse
                NumberAnimation { target: pwGlow; property: "opacity"; to: 1; duration: 280; easing.type: Easing.OutCubic }
                PauseAnimation { duration: 220 }
                NumberAnimation { target: pwGlow; property: "opacity"; to: 0; duration: 500; easing.type: Easing.InOutCubic }
            }
            LGlass {
                anchors.fill: parent
                cornerR: height / 2; thickness: 18; tint: Math.max(ls.gTint, 0.50); shadowAmt: 0.4
            }
            Rectangle {
                anchors.fill: parent; radius: height / 2; color: "transparent"
                border.width: 1.5; border.color: "white"
                opacity: pwGlow.opacity * 0.9
            }
            MouseArea {
                id: pwMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.IBeamCursor
                onPressed: { ls.forceActiveFocus(); ls.st.poke(); }
            }
            ContourGlow {
                cornerR: pwBox.height / 2
                hovered: pwMa.containsMouse || pwBox.pressed
                boost: pwBox.pressed ? 1.6 : 1.0
                at: pwMa.containsMouse ? Qt.point(pwMa.mouseX, pwMa.mouseY) : Qt.point(pwBox.width / 2, 0)
                glowColor: "white"
            }

            Text {
                anchors.left: parent.left; anchors.leftMargin: 21 * ls.u
                anchors.verticalCenter: parent.verticalCenter
                text: I18n.tr("Enter Password")
                color: Qt.rgba(1, 1, 1, 0.62)
                font.family: ls.fam; font.pixelSize: 14 * ls.u
                opacity: ls.st.pass.length === 0 ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 140 } }
            }

            ListModel { id: dotModel }
            function syncDots() {
                var want = ls.st.pass.length, alive = 0, i;
                for (i = 0; i < dotModel.count; i++) if (!dotModel.get(i).dying) alive++;
                while (alive < want) { dotModel.append({ dying: false }); alive++; }
                for (i = dotModel.count - 1; i >= 0 && alive > want; i--)
                    if (!dotModel.get(i).dying) { dotModel.setProperty(i, "dying", true); alive--; }
            }
            Connections { target: ls.st; function onPassChanged() { pwBox.syncDots(); } }
            Item {
                id: dotsBox
                anchors.left: parent.left; anchors.leftMargin: 16 * ls.u
                // makes room for the Caps Lock sign smoothly, so a long password doesn't jump when it comes and goes
                anchors.right: goBtn.left; anchors.rightMargin: (ls.st.capsLock ? capsIcon.width + 14 : 8) * ls.u
                Behavior on anchors.rightMargin { NumberAnimation { duration: 300; easing.type: Easing.OutQuint } }
                anchors.verticalCenter: parent.verticalCenter
                height: 12 * ls.u
                clip: true
                Row {
                    id: dotRow
                    anchors.verticalCenter: parent.verticalCenter
                    // a long password scrolls, leaving room for the text cursor; no animation of its own, the dots already grow
                    x: Math.min(0, parent.width - width - 4 * ls.u)
                    Repeater {
                        model: dotModel
                        delegate: Item {
                            id: dotCell
                            required property int index
                            required property bool dying
                            readonly property real step: 12 * ls.u
                            property real grow: 0
                            width: step * grow; height: 12 * ls.u
                            Component.onCompleted: grow = 1
                            onDyingChanged: if (dying) { grow = 0; dotGone.start(); }
                            Behavior on grow { NumberAnimation { duration: dotCell.dying ? 200 : 240; easing.type: Easing.OutCubic } }
                            Rectangle {   // keeps to the right end of its growing slot, so it never shows past the text cursor
                                x: dotCell.width - 9.5 * ls.u; anchors.verticalCenter: parent.verticalCenter
                                width: 7 * ls.u; height: width; radius: width / 2
                                color: "white"
                                opacity: dotCell.grow
                                scale: 0.35 + 0.65 * dotCell.grow
                            }
                            Timer { id: dotGone; interval: 230; onTriggered: { for (var i = dotModel.count - 1; i >= 0; i--) if (dotModel.get(i).dying) { dotModel.remove(i); break; } } }
                        }
                    }
                }
            }

            // the text cursor, after the last dot: blinks while you wait, stays lit while you type.
            // Shown whatever screen holds the keyboard (typing reaches the field from every screen), hidden while checking.
            Rectangle {
                id: caret
                readonly property bool on: login.visible && (ls.st.engaged || ls.st.pass.length > 0) && !ls.st.busy && !ls.st.unlocking
                property bool lit: true
                function wake() { lit = true; if (on) blink.restart(); }
                // rides on the dots, which grow and shrink smoothly: an animation of its own would trail behind them.
                // Whole pixels, or a thin line shimmers while it moves.
                x: Math.round(dotsBox.x + Math.min(dotsBox.width - width, dotRow.x + dotRow.width + 1 * ls.u))
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(1.5, Math.round(2 * ls.u)); height: Math.round(17 * ls.u); radius: width / 2
                color: "white"
                opacity: on && lit ? 0.9 : 0
                Behavior on opacity { NumberAnimation { duration: 120 } }
                onOnChanged: wake()
                Timer { id: blink; interval: 530; repeat: true; running: caret.on; onTriggered: caret.lit = !caret.lit }
                Connections { target: ls.st; function onPassChanged() { caret.wake(); } }
            }

            Item {
                id: capsIcon
                anchors.verticalCenter: parent.verticalCenter
                anchors.right: goBtn.on ? goBtn.left : parent.right
                anchors.rightMargin: goBtn.on ? 6 * ls.u : 12 * ls.u
                width: 18 * ls.u; height: width
                opacity: ls.st.capsLock ? 0.9 : 0
                scale: ls.st.capsLock ? 1 : 0.5
                Behavior on opacity { NumberAnimation { duration: 180 } }
                Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.OutQuint } }
                Canvas {
                    anchors.fill: parent
                    onWidthChanged: requestPaint()
                    onPaint: {
                        var c = getContext("2d"); c.reset();
                        var s = width / 18;
                        c.scale(s, s);
                        c.strokeStyle = "white"; c.fillStyle = "white";
                        c.lineWidth = 1.5; c.lineJoin = "round"; c.lineCap = "round";
                        c.beginPath();
                        c.moveTo(9, 2.2); c.lineTo(15.6, 9.2); c.lineTo(12, 9.2); c.lineTo(12, 12.4);
                        c.lineTo(6, 12.4); c.lineTo(6, 9.2); c.lineTo(2.4, 9.2); c.closePath();
                        c.stroke();
                        c.beginPath(); c.moveTo(6, 15.4); c.lineTo(12, 15.4); c.stroke();
                    }
                }
            }

            Item {
                id: goBtn
                anchors.right: parent.right; anchors.rightMargin: 6 * ls.u
                anchors.verticalCenter: parent.verticalCenter
                width: 24 * ls.u; height: width
                readonly property bool on: ls.st.pass.length > 0 || ls.st.busy
                opacity: on ? 1 : 0
                scale: on ? 1 : 0.4
                Behavior on opacity { NumberAnimation { duration: 200 } }
                Behavior on scale { NumberAnimation { duration: 340; easing.type: Easing.OutQuint } }
                Rectangle {
                    anchors.fill: parent; radius: width / 2
                    color: Qt.rgba(1, 1, 1, goMa.pressed ? 0.42 : 0.26)
                    visible: !ls.st.busy
                }
                Canvas {
                    id: arrow
                    anchors.fill: parent
                    visible: !ls.st.busy
                    onPaint: {
                        var c = getContext("2d"); c.reset();
                        var w = width;
                        c.strokeStyle = "white"; c.lineWidth = Math.max(1.6, w * 0.085); c.lineCap = "round"; c.lineJoin = "round";
                        c.beginPath(); c.moveTo(w * 0.28, w * 0.5); c.lineTo(w * 0.72, w * 0.5); c.stroke();
                        c.beginPath(); c.moveTo(w * 0.53, w * 0.31); c.lineTo(w * 0.72, w * 0.5); c.lineTo(w * 0.53, w * 0.69); c.stroke();
                    }
                    onWidthChanged: requestPaint()
                }
                Canvas {
                    anchors.fill: parent
                    visible: ls.st.busy
                    onPaint: {
                        var c = getContext("2d"); c.reset();
                        var w = width;
                        c.strokeStyle = "white"; c.lineWidth = Math.max(1.6, w * 0.09); c.lineCap = "round";
                        c.beginPath(); c.arc(w / 2, w / 2, w * 0.36, 0, Math.PI * 1.4); c.stroke();
                    }
                    onWidthChanged: requestPaint()
                    RotationAnimator on rotation { from: 0; to: 360; duration: 800; loops: Animation.Infinite; running: ls.st.busy }
                }
                MouseArea {
                    id: goMa
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ls.st.submit()
                }
            }
        }

        MorphText {
            horizontalAlignment: Text.AlignHCenter
            anchors.horizontalCenter: parent.horizontalCenter
            text: ls.st.message !== "" ? I18n.tr(ls.st.message) : I18n.tr(ls.st.hint || "Enter your password to unlock")
            color: ls.st.message !== "" ? Qt.rgba(1, 0.78, 0.76, 0.95) : Qt.rgba(1, 1, 1, 0.55)
            font.family: ls.fam; font.pixelSize: 12 * ls.u
            opacity: ls.st.engaged || ls.st.message !== "" ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 300 } }
        }
    }

    Timer { id: capsSoon; interval: 150; onTriggered: ls.st.checkCaps() }
    property bool enterHeld: false
    Keys.onReleased: event => { if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { if (!event.isAutoRepeat) ls.enterHeld = false; } }
    // typed while the password is being checked (a wrong one takes about 2 s): put in the field for the next try, not dropped
    property string ahead: ""
    Connections { target: ls.st; function onFailsChanged() { if (ls.ahead !== "") { ls.st.pass = ls.ahead; ls.ahead = ""; } } }
    // the text after this key, or null when the key doesn't edit it
    function edited(s, event) {
        if (event.key === Qt.Key_Escape || ((event.modifiers & Qt.ControlModifier) && (event.key === Qt.Key_U || event.key === Qt.Key_Backspace))) return "";
        if (event.key === Qt.Key_Backspace) return s.slice(0, -1);
        if (event.text !== "" && event.text.charCodeAt(0) >= 32 && !(event.modifiers & Qt.ControlModifier)) return s + event.text;
        return null;
    }
    Keys.onPressed: event => {
        ls.st.poke();
        event.accepted = true;
        if (event.key === Qt.Key_CapsLock && !event.isAutoRepeat) { ls.st.capsSeen(!ls.st.capsLock); capsSoon.restart(); }
        // a letter tells: upper case without Shift (or lower case with it) means Caps Lock is on
        var c = event.text;
        if (c.length === 1 && c.toUpperCase() !== c.toLowerCase() && !(event.modifiers & Qt.ControlModifier)) {
            var caps = (c === c.toUpperCase()) !== !!(event.modifiers & Qt.ShiftModifier);
            if (caps !== ls.st.capsLock) ls.st.capsSeen(caps);
        }
        if (ls.st.unlocking) return;
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (ls.st.busy) return;
            ls.enterHeld = true;
            if (event.isAutoRepeat) return;
            if (ls.st.pass.length === 0) pwPulse.restart();   // nothing to check yet: show where to type
            else ls.st.submit();
            return;
        }
        var s = ls.edited(ls.st.busy ? ls.ahead : ls.st.pass, event);
        if (s === null) return;
        if (ls.st.busy) { ls.ahead = s; return; }
        if (s.length > ls.st.pass.length) ls.st.message = "";
        ls.st.pass = s;
    }

    MouseArea {
        anchors.fill: parent
        z: -1
        hoverEnabled: true
        property point last: Qt.point(-1, -1)
        onPositionChanged: mouse => {
            if (last.x >= 0 && (Math.abs(mouse.x - last.x) > 2 || Math.abs(mouse.y - last.y) > 2)) ls.st.poke();
            last = Qt.point(mouse.x, mouse.y);
        }
        onClicked: { ls.forceActiveFocus(); ls.st.poke(); }
    }
}
