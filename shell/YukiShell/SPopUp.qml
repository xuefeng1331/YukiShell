import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import "Fonts.js" as Fonts
import "I18n.js" as I18n

// A pop-up button: a filled pill as wide as its widest choice, so picking another one never resizes it, and a menu that grows
// out of the pill with the chosen row right over the pill's label (and shrinks back into it). Only the pill takes the pointer.
Item {
    id: pu
    required property var t
    property var model: []
    property int current: 0
    property real maxWidth: 280
    signal picked(int index)

    readonly property real padL: 10
    readonly property real gap: 8
    readonly property real chevW: 8
    readonly property real padR: 9
    FontMetrics { id: fm; font.family: pu.t.fam; font.pixelSize: 14; font.features: { "tnum": 1 } }   // tabular digits: times and sizes line up in the list
    readonly property real widest: {
        var w = 0;
        for (var i = 0; i < model.length; i++) w = Math.max(w, fm.advanceWidth(String(model[i])));
        return Math.ceil(w);
    }
    implicitWidth: Math.min(maxWidth, Math.max(56, widest + padL + gap + chevW + padR))
    implicitHeight: 28

    Rectangle {
        anchors.fill: parent; radius: 8
        color: pu.t.ctrl
        border.width: 1; border.color: pu.t.cardBorder
        Rectangle {
            anchors.fill: parent; radius: parent.radius
            color: pu.t.hover
            opacity: puMa.containsMouse ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        }
    }
    Text { textFormat: Text.PlainText
        id: lbl
        x: pu.padL
        width: pu.width - pu.padL - pu.gap - pu.chevW - pu.padR
        y: Math.round((pu.height - height) / 2)
        elide: Text.ElideRight
        text: pu.model[pu.current] !== undefined ? pu.model[pu.current] : ""
        color: pu.t.text; font: fm.font
    }
    Canvas {
        id: chev
        x: pu.width - pu.padR - width
        y: Math.round((pu.height - height) / 2)
        width: pu.chevW; height: 12
        property color ink: pu.t.text2
        onInkChanged: requestPaint()
        onPaint: {
            var c = getContext("2d"); c.reset();
            c.strokeStyle = ink; c.lineWidth = 1.4; c.lineCap = "round"; c.lineJoin = "round";
            c.beginPath(); c.moveTo(1, 4.2); c.lineTo(4, 1.2); c.lineTo(7, 4.2); c.stroke();
            c.beginPath(); c.moveTo(1, 7.8); c.lineTo(4, 10.8); c.lineTo(7, 7.8); c.stroke();
        }
    }
    function openMenu() { menu.open(); }
    MouseArea { id: puMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: menu.open() }

    Popup {
        id: menu
        readonly property real rowH: 28                 // the pill's height: the chosen row covers the pill exactly
        readonly property real lead: 22                 // the check mark's column, left of where the pill's label sits
        // a long list (a monitor's resolutions) opens below the pill with a field on top and scrolls: typing narrows it,
        // Return takes the first match
        readonly property bool filterable: pu.model.length > 12
        property string query: ""
        property int openAt: 0                          // the row over the pill, frozen while open: a pick doesn't move the menu
        property real p: 0                              // 0 = the pill's own rectangle, 1 = the whole menu
        function matches(s) { return query === "" || String(s).toLowerCase().indexOf(query.toLowerCase()) >= 0; }
        readonly property var shown: { var r = []; for (var i = 0; i < pu.model.length; i++) if (matches(pu.model[i])) r.push(i); return r; }
        readonly property real filterH: filterable ? rowH + 6 : 0
        padding: 4
        margins: 8
        width: pu.width + lead + 2 * padding
        x: pu.padL - (padding + lead + 6)              // the rows' labels start where the pill's label is
        height: filterH + Math.max(1, filterable ? Math.min(10, shown.length) : shown.length) * rowH + 2 * padding
        y: filterable ? pu.height + 6 : -(padding + openAt * rowH)
        onAboutToShow: {
            query = "";
            openAt = Math.max(0, pu.current);
            menuFlick.contentY = filterable ? Math.max(0, Math.min(pu.model.length * rowH - 10 * rowH, (pu.current - 3) * rowH)) : 0;
        }
        onOpened: if (filterable) filterIn.forceActiveFocus()
        modal: false; focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        enter: Transition {
            ParallelAnimation {
                NumberAnimation { property: "p"; from: 0; to: 1; duration: 260; easing.type: Easing.OutCubic }
                NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 90; easing.type: Easing.OutCubic }
            }
        }
        exit: Transition {
            ParallelAnimation {
                NumberAnimation { property: "p"; to: 0; duration: 180; easing.type: Easing.InOutCubic }
                NumberAnimation { property: "opacity"; to: 0; duration: 180; easing.type: Easing.InCubic }
            }
        }

        background: Item {
            id: bg
            // the pill inside the menu, re-read every frame of the morph (the window can push the menu inward at its edges)
            readonly property rect pill: { menu.p; menu.width; menu.height; var q = bg.mapFromItem(pu, 0, 0); return Qt.rect(q.x, q.y, pu.width, pu.height); }
            readonly property rect r: Qt.rect(pill.x * (1 - menu.p), pill.y * (1 - menu.p),
                                              pill.width + (bg.width - pill.width) * menu.p, pill.height + (bg.height - pill.height) * menu.p)
            MenuGlass {
                t: pu.t; from: pu; open: menu.visible
                x: bg.r.x; y: bg.r.y; width: bg.r.width; height: bg.r.height
                cornerR: 8 + 4 * menu.p
            }
        }
        contentItem: Item {
            id: ci
            Item {
                id: clipper
                clip: true
                x: bg.r.x - menu.leftPadding; y: bg.r.y - menu.topPadding
                width: bg.r.width; height: bg.r.height
                Item {
                    x: -clipper.x; y: -clipper.y
                    width: ci.width; height: ci.height
                    Item {
                        visible: menu.filterable
                        width: parent.width; height: menu.rowH
                        Rectangle { anchors.fill: parent; radius: 7; color: pu.t.dark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.05) }
                        TextInput {
                            id: filterIn
                            x: 9; width: parent.width - 18; anchors.verticalCenter: parent.verticalCenter
                            text: menu.query; onTextEdited: menu.query = text
                            color: pu.t.text; font.family: pu.t.fam; font.pixelSize: 13; clip: true
                            selectionColor: pu.t.accent; selectedTextColor: pu.t.onAccent
                            Keys.onReturnPressed: if (menu.shown.length > 0) { var i = menu.shown[0]; menu.close(); if (i !== pu.current) pu.picked(i); }
                            Text { textFormat: Text.PlainText; visible: filterIn.text === ""; text: I18n.tr("Filter"); color: pu.t.text3; font: filterIn.font }
                        }
                    }
                    Text { textFormat: Text.PlainText
                        visible: menu.shown.length === 0
                        y: menu.filterH; width: parent.width; height: menu.rowH
                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                        text: I18n.tr("No Results"); color: pu.t.text2; font.family: pu.t.fam; font.pixelSize: 13
                    }
                    Flickable {
                        id: menuFlick
                        WheelScroll {}
                        y: menu.filterH
                        width: parent.width; height: parent.height - menu.filterH
                        clip: menu.filterable
                        contentHeight: menuCol.height
                        boundsBehavior: Flickable.StopAtBounds
                        Column {
                            id: menuCol
                            Repeater {
                                model: pu.model
                                delegate: Rectangle {
                                    id: row
                                    required property var modelData
                                    required property int index
                                    visible: menu.matches(row.modelData)
                                    width: menu.width - 2 * menu.padding; height: visible ? menu.rowH : 0; radius: 8
                                    color: rowMa.containsMouse ? pu.t.accent : "transparent"
                                    Behavior on color { ColorAnimation { duration: 90 } }
                                    Text { textFormat: Text.PlainText
                                        x: 8; y: Math.round((parent.height - height) / 2)
                                        text: "✓"; visible: row.index === pu.current
                                        color: rowMa.containsMouse ? pu.t.onAccent : pu.t.text; font.family: Fonts.forWeight(Font.Bold, pu.t.fam); font.pixelSize: 12; font.bold: true
                                    }
                                    Text { textFormat: Text.PlainText
                                        x: menu.lead + 6; y: Math.round((parent.height - height) / 2)
                                        width: parent.width - x - 8; elide: Text.ElideRight
                                        text: row.modelData
                                        color: rowMa.containsMouse ? pu.t.onAccent : pu.t.text; font: fm.font
                                    }
                                    MouseArea {
                                        id: rowMa; anchors.fill: parent; hoverEnabled: true
                                        onClicked: { menu.close(); if (row.index !== pu.current) pu.picked(row.index); }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
