// The widget gallery: every widget on the left, the chosen one on your own wallpaper in each size on the right. A click adds it.
// Picking widgets from a window is an idea from 4sakenme's MacShell fork (github.com/4sakenme/MacOsSHell-New).
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets
import "I18n.js" as I18n
import "Fonts.js" as Fonts
import "OwnWindows.js" as OwnWindows

Window {
    onVisibleChanged: if (!visible) OwnWindows.closed()
    id: win
    RightClickGuard {}
    required property var host              // YukiWidgets
    readonly property var dock: host.dock
    readonly property var bar: host.hub ? host.hub.bar : null
    readonly property bool dark: host.darkGlass
    readonly property color accent: bar ? bar.accent : "#0A84FF"
    readonly property string fam: host.fontFamily
    function ff(weight) { return Fonts.forWeight(weight, win.fam); }

    readonly property color cBg: dark ? Qt.rgba(0.118, 0.118, 0.125, 0.86) : Qt.rgba(0.961, 0.961, 0.969, 0.88)
    readonly property color cSide: dark ? "#29292B" : "#E9E9EC"
    readonly property color cText: dark ? "#F5F5F7" : "#1D1D1F"
    readonly property color cText2: dark ? Qt.rgba(1, 1, 1, 0.58) : Qt.rgba(0, 0, 0, 0.54)
    readonly property color cText3: dark ? Qt.rgba(1, 1, 1, 0.34) : Qt.rgba(0, 0, 0, 0.32)
    readonly property color cLine: dark ? Qt.rgba(1, 1, 1, 0.09) : Qt.rgba(0, 0, 0, 0.10)
    readonly property color cField: dark ? Qt.rgba(1, 1, 1, 0.09) : Qt.rgba(0, 0, 0, 0.06)

    title: "Widget Gallery"
    width: 1010; height: 610
    minimumWidth: 820; minimumHeight: 500
    visible: true
    color: "transparent"
    flags: Qt.Window | Qt.FramelessWindowHint
    onClosing: host.galleryOpen = false
    Component.onCompleted: floatTimer.restart()
    property int floatTries: 0
    Timer {
        id: floatTimer
        interval: 60; repeat: true
        onTriggered: {
            var sel = 'window = "title:^(' + win.title + ')$"';
            Hyprland.dispatch('hl.dsp.window.float({ action = "enable", ' + sel + ' })');
            Hyprland.dispatch('hl.dsp.window.set_prop({ prop = "border_size", value = "0", ' + sel + ' })');
            Hyprland.dispatch('hl.dsp.window.set_prop({ prop = "rounding", value = "' + frame.radius + '", ' + sel + ' })');
            // it opens tiled, as big as the screen, so the size has to be asked for once it floats
            if (win.floatTries >= 1) {
                Hyprland.dispatch('hl.dsp.window.resize({ x = 1010, y = 610, "exact", ' + sel + ' })');
                Hyprland.dispatch('hl.dsp.window.center({ ' + sel + ' })');
            }
            if (++win.floatTries >= 6) stop();
        }
    }

    property string query: ""
    property string type: "weather"
    property int styleIdx: 0
    property string failed: ""
    readonly property var shownTypes: {
        var q = query.trim().toLowerCase();
        return host.catalog.filter(function (c) { return q === "" || c.name.toLowerCase().indexOf(q) >= 0 || c.type.indexOf(q) >= 0; });
    }
    readonly property var cur: {
        for (var i = 0; i < host.catalog.length; i++) if (host.catalog[i].type === type) return host.catalog[i];
        return host.catalog[0];
    }
    readonly property string style: cur.styles[Math.min(styleIdx, cur.styles.length - 1)]
    onTypeChanged: { styleIdx = 0; failed = ""; }
    Binding { target: win.host; property: "previewType"; value: win.type }
    Component.onDestruction: host.previewType = ""

    function step(d) {
        for (var i = 0; i < shownTypes.length; i++)
            if (shownTypes[i].type === type) { type = shownTypes[Math.max(0, Math.min(shownTypes.length - 1, i + d))].type; return; }
        if (shownTypes.length) type = shownTypes[0].type;
    }
    function add(size) {
        failed = "";
        if (type === "image") { host.pickImage("", size); return true; }
        if (host.addWidget(type, style, size, "")) return true;
        failed = I18n.tr("No free space on the desktop for another widget.");
        return false;
    }

    Rectangle {
        id: frame
        anchors.fill: parent
        radius: 14
        color: win.cBg
        border.width: 1
        border.color: win.dark ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.20)

        Shortcut { sequences: ["Escape"]; autoRepeat: false; onActivated: { if (searchInput.text !== "") searchInput.text = ""; else win.close(); } }
        Shortcut { sequences: ["Ctrl+W"]; onActivated: win.close() }
        Shortcut { sequences: ["Ctrl+F"]; onActivated: searchInput.forceActiveFocus() }
        Shortcut { sequences: ["Up"]; onActivated: win.step(-1) }
        Shortcut { sequences: ["Down"]; onActivated: win.step(1) }

        MouseArea { x: parent.width - 8; y: parent.height - 8; width: 8; height: 8; z: 100; cursorShape: Qt.SizeFDiagCursor; onPressed: win.startSystemResize(Qt.BottomEdge | Qt.RightEdge) }
        MouseArea { x: parent.width - 5; y: 10; width: 5; height: parent.height - 20; z: 100; cursorShape: Qt.SizeHorCursor; onPressed: win.startSystemResize(Qt.RightEdge) }
        MouseArea { x: 10; y: parent.height - 5; width: parent.width - 20; height: 5; z: 100; cursorShape: Qt.SizeVerCursor; onPressed: win.startSystemResize(Qt.BottomEdge) }

        Rectangle {
            id: side
            x: 1; y: 1
            width: 224; height: parent.height - 2
            radius: 13
            color: win.cSide
            Rectangle { anchors.right: parent.right; width: 14; height: parent.height; color: parent.color }
            Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: win.cLine }
            DragHandler { target: null; onActiveChanged: if (active) win.startSystemMove() }

            Rectangle {
                x: 16; y: 16; width: 13; height: 13; radius: 7
                color: closeMa.containsMouse || win.active ? "#FF5F57" : win.cText3
                TLGlyph { visible: closeMa.containsMouse; anchors.centerIn: parent; kind: "×" }
                MouseArea { id: closeMa; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; onClicked: win.close() }
            }

            Rectangle {
                id: searchBox
                x: 12; y: 46
                width: parent.width - 24; height: 32; radius: 10
                color: win.cField
                border.width: searchInput.activeFocus ? 2 : 0
                border.color: Qt.rgba(win.accent.r, win.accent.g, win.accent.b, 0.55)
                WGlyph { x: 9; anchors.verticalCenter: parent.verticalCenter; width: 14; height: 14; kind: "search"; color: win.cText2 }
                TextInput {
                    id: searchInput
                    x: 30; width: parent.width - 40
                    anchors.verticalCenter: parent.verticalCenter
                    clip: true
                    color: win.cText; selectionColor: win.accent
                    font.family: win.ff(Font.Normal); font.pixelSize: 13
                    onTextChanged: { win.query = text; if (win.shownTypes.length && !win.shownTypes.some(function (c) { return c.type === win.type; })) win.type = win.shownTypes[0].type; }
                    Text { textFormat: Text.PlainText; visible: parent.text === ""; text: I18n.tr("Search"); color: win.cText3; font: parent.font }
                }
            }

            ListView {
                id: list
                WheelScroll {}
                x: 8; y: 90
                width: parent.width - 16; height: parent.height - y - 10
                spacing: 2
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: win.shownTypes
                delegate: Rectangle {
                    id: row
                    required property var modelData
                    readonly property bool sel: modelData.type === win.type
                    readonly property int placed: win.host.rev >= 0 ? win.host.count(modelData.type) : 0
                    width: list.width; height: 38; radius: 9
                    color: sel ? (win.dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.10))
                               : (rowMa.containsMouse ? (win.dark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0, 0, 0, 0.05)) : "transparent")
                    Rectangle {
                        id: tile
                        x: 9; anchors.verticalCenter: parent.verticalCenter
                        width: 24; height: 24; radius: 7
                        color: row.modelData.tint
                        WGlyph { visible: kind !== ""; anchors.centerIn: parent; width: 15; height: 15; kind: row.modelData.glyph || ""; color: "white" }
                        ClockGlyph { visible: !!row.modelData.clock; anchors.centerIn: parent; width: 16; height: 16; kind: row.modelData.clock || "alarm"; color: "white" }
                        Text { textFormat: Text.PlainText
                            visible: !!row.modelData.letter
                            anchors.centerIn: parent
                            text: row.modelData.letter || ""
                            color: "white"; font.family: win.ff(Font.DemiBold); font.pixelSize: 13; font.weight: Font.DemiBold
                        }
                    }
                    Text { textFormat: Text.PlainText
                        x: 42; anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - x - (row.placed > 0 ? 34 : 10)
                        elide: Text.ElideRight
                        text: row.modelData.name
                        color: win.cText
                        font.family: win.ff(row.sel ? Font.DemiBold : Font.Normal); font.pixelSize: 13; font.weight: row.sel ? Font.DemiBold : Font.Normal
                    }
                    Text { textFormat: Text.PlainText
                        visible: row.placed > 0
                        anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                        text: row.placed
                        color: win.cText2; font.family: win.ff(Font.Normal); font.pixelSize: 12; font.features: { "tnum": 1 }
                    }
                    MouseArea { id: rowMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.type = row.modelData.type }
                }
            }
            Text { textFormat: Text.PlainText
                visible: win.shownTypes.length === 0
                anchors.horizontalCenter: list.horizontalCenter; y: list.y + 24
                text: I18n.tr("No matches")
                color: win.cText2; font.family: win.ff(Font.Normal); font.pixelSize: 13
            }
        }

        Item {
            id: head
            x: side.width + 1; width: parent.width - x; height: 58
            DragHandler { target: null; onActiveChanged: if (active) win.startSystemMove() }
            Text { textFormat: Text.PlainText
                x: 20; anchors.verticalCenter: parent.verticalCenter
                text: win.cur.name
                color: win.cText; font.family: win.ff(Font.DemiBold); font.pixelSize: 17; font.weight: Font.DemiBold
            }
            GlassSegmented {
                visible: win.cur.styles.length > 1
                anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter
                model: win.cur.styles.map(function (s) { return win.host.styleNames[s]; })
                current: win.styleIdx
                onPicked: i => win.styleIdx = i
                dark: win.dark; textColor: win.cText; fontFamily: win.fam
                trackColor: win.cField; baseColor: win.cSide
            }
        }

        ClippingRectangle {
            id: stage
            x: head.x + 18; y: head.height
            width: head.width - 36; height: parent.height - y - (failTxt.visible ? 48 : 18)
            radius: 16
            color: "#1C1C1E"

            // laid out in desktop pixels and scaled as one, so the glass bends the same piece of wallpaper it sits on
            Item {
                id: room
                readonly property var scr: win.host.screenSize()
                readonly property var dS: win.host.dims("1x1")
                readonly property var dM: win.host.dims("2x1")
                readonly property var dL: win.host.dims("2x2")
                readonly property int gap: 40
                readonly property int cap: 34
                readonly property real needW: dM[0] + gap + dL[0]
                readonly property real needH: Math.max(dS[1] + dM[1] + 2 * cap + 14, dL[1] + cap)
                readonly property real k: Math.min(1, stage.width / (needW + 2 * gap), stage.height / (needH + 2 * 30))
                readonly property real padX: (width - needW) / 2
                readonly property real padY: (height - needH) / 2 + 6
                readonly property real ox: Math.max(0, (scr[0] - width) / 2)
                readonly property real oy: Math.max(0, (scr[1] - height) / 2)
                width: stage.width / k; height: stage.height / k
                scale: k; transformOrigin: Item.TopLeft

                Image {
                    x: -room.ox; y: -room.oy
                    width: Math.max(room.scr[0], room.width); height: Math.max(room.scr[1], room.height)
                    source: win.host.mainScreen ? win.host.fileUrl(win.host.wallpaperFor(win.host.mainScreen.name)) : ""
                    retainWhileLoading: true
                    sourceSize.width: room.scr[0]
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }

                Repeater {
                    model: [
                        { size: "small",  span: "1x1", x: 0, y: 0 },
                        { size: "medium", span: "2x1", x: 0, y: room.dS[1] + room.cap + 14 },
                        { size: "large",  span: "2x2", x: room.dM[0] + room.gap, y: 0 }
                    ]
                    delegate: Item {
                        id: pv
                        required property var modelData
                        readonly property var d: win.host.dims(modelData.span)
                        property bool done: false
                        x: room.padX + modelData.x; y: room.padY + modelData.y
                        width: d[0]; height: d[1]
                        activeFocusOnTab: true
                        function place() { if (win.add(modelData.size)) { done = true; doneT.restart(); } }
                        Keys.onReturnPressed: place()
                        Keys.onSpacePressed: place()
                        Accessible.role: Accessible.Button
                        Accessible.name: I18n.tr("Add") + " " + win.cur.name + ", " + sizeTxt.text
                        Accessible.onPressAction: place()
                        Timer { id: doneT; interval: 1200; onTriggered: pv.done = false }

                        WidgetVisual {
                            anchors.fill: parent
                            host: win.host
                            preview: true
                            wtype: win.type; wstyle: win.style
                            wsize: win.host.sizeClass(pv.modelData.span, win.type)
                            wlay: win.host.layoutOf(pv.modelData.span, win.type)
                            wsrc: win.type === "image" && win.host.mainScreen ? win.host.wallpaperFor(win.host.mainScreen.name) : ""
                            sx: room.ox + pv.x; sy: room.oy + pv.y
                            sname: win.host.mainScreen ? win.host.mainScreen.name : ""
                            sw: room.scr[0]; sh: room.scr[1]
                        }
                        Rectangle {
                            anchors.fill: parent; anchors.margins: -4
                            visible: pvMa.containsMouse || pv.activeFocus
                            radius: 32 * win.host.widgetScale
                            color: "transparent"
                            border.width: 3; border.color: win.accent
                        }
                        Rectangle {
                            x: -14; y: -14; width: 28; height: 28; radius: 14
                            color: "#30D158"
                            WGlyph { visible: pv.done; anchors.centerIn: parent; width: 17; height: 17; kind: "check"; color: "white" }
                            Rectangle { visible: !pv.done; anchors.centerIn: parent; width: 12; height: 2.4; radius: 1.2; color: "white" }
                            Rectangle { visible: !pv.done; anchors.centerIn: parent; width: 2.4; height: 12; radius: 1.2; color: "white" }
                        }
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: parent.height + 9
                            width: sizeTxt.implicitWidth + 20; height: 24; radius: 12
                            color: Qt.rgba(0, 0, 0, 0.45)
                            Text { textFormat: Text.PlainText
                                id: sizeTxt
                                anchors.centerIn: parent
                                text: win.host.sizeNames[pv.modelData.size]
                                color: "white"; font.family: win.ff(Font.Medium); font.pixelSize: 14; font.weight: Font.Medium
                            }
                        }
                        MouseArea { id: pvMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pv.place() }
                    }
                }
            }
        }
        Text { textFormat: Text.PlainText
            id: failTxt
            readonly property string msg: win.failed !== "" ? win.failed : win.host.pickError
            visible: msg !== ""
            x: stage.x; y: parent.height - 34
            width: stage.width; elide: Text.ElideRight
            text: msg
            color: "#FF6961"; font.family: win.ff(Font.Normal); font.pixelSize: 13
        }
    }
}
