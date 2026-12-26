import QtQuick

Item {
    id: m

    property string text: ""
    property color color: "white"
    property string fam: "Open Runde"
    property real pixelSize: 16
    property int weight: Font.Medium
    property real fade: 18
    property real startPad: 0
    property real speed: 34
    property bool animate: true

    height: Math.ceil(pixelSize * 1.3)
    readonly property bool overflow: probe.implicitWidth > width - startPad
    readonly property real endX: Math.min(0, width - startPad - probe.implicitWidth)   // the title's end at the right edge
    property real scrollX: 0
    property real textOp: 1

    Text { textFormat: Text.PlainText
        id: probe
        visible: false
        text: m.text
        font.family: m.fam
        font.pixelSize: m.pixelSize
        font.weight: m.weight
    }

    Item {
        id: strip
        anchors.fill: parent
        visible: false
        clip: true
        layer.enabled: true
        Text { textFormat: Text.PlainText
            x: m.startPad + m.scrollX
            opacity: m.textOp
            text: m.text
            color: m.color
            height: strip.height
            verticalAlignment: Text.AlignVCenter
            font.family: m.fam
            font.pixelSize: m.pixelSize
            font.weight: m.weight
        }
    }

    ShaderEffect {
        anchors.fill: parent
        readonly property Item source: strip
        // an edge fades only while text is hidden past it: the start and the end of the title both rest crisp
        readonly property real full: m.overflow ? Math.min(0.45, m.fade / Math.max(1, m.width)) : 0
        readonly property real fadeLeft: full * Math.min(1, -m.scrollX / Math.max(1, m.fade))
        readonly property real fadeRight: full * Math.min(1, (m.scrollX - m.endX) / Math.max(1, m.fade))
        fragmentShader: Qt.resolvedUrl("hfade.frag.qsb")
    }

    // still at the start 7.5 s, roll to the end, still at the end 3.3 s, then fade back to the start
    function reset() { m.scrollX = 0; m.textOp = 1; if (roll.running) roll.restart(); }
    onTextChanged: reset()
    onWidthChanged: reset()
    SequentialAnimation {
        id: roll
        running: m.overflow && m.animate && m.visible
        loops: Animation.Infinite
        onRunningChanged: if (!running) { m.scrollX = 0; m.textOp = 1; }
        PauseAnimation { duration: 7500 }
        NumberAnimation {
            target: m
            property: "scrollX"
            from: 0
            to: m.endX
            duration: Math.max(1, -m.endX / m.speed * 1000)
            easing.type: Easing.InOutSine
        }
        PauseAnimation { duration: 3300 }
        NumberAnimation { target: m; property: "textOp"; to: 0; duration: 180; easing.type: Easing.InCubic }
        PropertyAction { target: m; property: "scrollX"; value: 0 }
        NumberAnimation { target: m; property: "textOp"; to: 1; duration: 220; easing.type: Easing.OutCubic }
    }
}
