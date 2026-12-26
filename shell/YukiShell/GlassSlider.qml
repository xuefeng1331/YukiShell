import QtQuick

Item {
    id: s

    property real from: 0
    property real to: 1
    property real value: 0
    property real stepSize: 0
    property int decimals: 3
    property string leftLabel: ""
    property string rightLabel: ""
    signal moved(real v)
    signal released()
    readonly property bool pressed: sma.pressed || sw.busy
    signal glassFailed()

    property color fg: "white"
    property color fillColor: fg
    property color knobColor: fg
    property color trackColor: Qt.rgba(1, 1, 1, 0.20)
    property color labelColor: Qt.rgba(1, 1, 1, 0.56)
    property string fontFamily: ""
    property real labelSize: 11
    property color baseColor: "#2B2B2D"
    property bool dark: true
    property real knobSize: 1.0
    property real pressGrow: 1.0
    property bool tileHover: false
    property bool glass: false
    property url shaderUrl: ""
    property real glassLiquid: 1.0
    property real glassRim: 0.45
    property real glassGrain: 0.03
    property real glassTint: 0.42
    property color borderTint: "#8A9AB5"
    property bool showValue: false
    property string valueSuffix: ""
    property var valueText: undefined
    property color bubbleColor: dark ? "#3A3A3C" : "#FFFFFF"
    property color bubbleText: dark ? "#F5F5F7" : "#1D1D1F"
    function fmtValue(v) {
        if (typeof valueText === "function") return valueText(v);
        var span = to - from;
        if ((stepSize >= 1 || (stepSize <= 0 && span >= 10)) && Math.abs(from - Math.round(from)) < 1e-9) return Math.round(v) + valueSuffix;
        if (valueSuffix === "" && from >= 0 && to <= 1) return Math.round(v * 100) + "%";
        var d = stepSize > 0 ? Math.min(3, Math.max(0, Math.ceil(-Math.log(stepSize) / Math.LN10 - 1e-9))) : 2;
        return String(Number(v.toFixed(d))) + valueSuffix;
    }

    width: 230
    height: (leftLabel !== "" || rightLabel !== "") ? 40 : 22
    opacity: enabled ? 1 : 0.4

    readonly property real cy: 11
    readonly property real trackX: 14
    readonly property real trackW: Math.max(1, width - 28)
    readonly property real pos: to > from ? Math.max(0, Math.min(1, (value - from) / (to - from))) : 0

    readonly property bool hovering: sma.containsMouse || sma.pressed || tileHover
    property real hoverT: hovering ? 1 : 0
    Behavior on hoverT { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 2.2 } }
    property real pressT: sma.pressed ? 1 : 0
    Behavior on pressT { NumberAnimation { duration: sma.pressed ? 420 : 300; easing.type: Easing.OutBack; easing.overshoot: 3.0 } }
    onPressTChanged: if (pressT > 0.02 && !ses.live) ses.scheduleUpdate()

    property real vel: 0
    property real jig: 0
    property real lastP: pos
    property real lastT: 0
    Behavior on jig { SpringAnimation { spring: 3.4; damping: 0.2; epsilon: 0.004 } }
    onPosChanged: {
        var now = Date.now();
        if (lastT > 0) {
            var dt = Math.max(1, now - lastT);
            vel = vel * 0.45 + ((pos - lastP) * trackW / dt) * 0.55;
            jig = Math.max(-1.5, Math.min(1.5, vel * 0.6));
        }
        lastP = pos; lastT = now;
        jigIdle.restart();
    }
    Timer { id: jigIdle; interval: 70; onTriggered: { s.vel = 0; s.jig = 0; } }

    Rectangle {
        x: s.trackX; y: s.cy - 2; width: s.trackW; height: 4; radius: 2
        color: s.trackColor
    }
    Rectangle {
        x: s.trackX; y: s.cy - 2
        width: s.pos * s.trackW
        height: 4; radius: 2
        color: s.fillColor
    }

    Text { textFormat: Text.PlainText
        visible: s.leftLabel !== ""
        y: 25
        text: s.leftLabel
        color: s.labelColor
        font.family: s.fontFamily; font.pixelSize: s.labelSize
    }
    Text { textFormat: Text.PlainText
        visible: s.rightLabel !== ""
        y: 25
        x: s.width - implicitWidth
        text: s.rightLabel
        color: s.labelColor
        font.family: s.fontFamily; font.pixelSize: s.labelSize
    }

    readonly property real m: 24
    Item {
        id: lyr
        visible: s.glass
        x: -s.m; y: -s.m
        width: s.width + 2 * s.m; height: s.height + 2 * s.m
        Rectangle { anchors.fill: parent; color: s.baseColor }
        Rectangle {
            x: s.m + s.trackX; y: s.m + s.cy - 2; width: s.trackW; height: 4; radius: 2
            color: s.trackColor
        }
        Rectangle {
            x: s.m + s.trackX; y: s.m + s.cy - 2
            width: s.pos * s.trackW
            height: 4; radius: 2
            color: s.fillColor
        }
    }
    ShaderEffectSource {
        id: ses
        sourceItem: s.glass ? lyr : null
        hideSource: true
        live: s.glass && s.pressT > 0.02
        mipmap: true
        visible: false
    }

    Item {
        id: knob
        readonly property real kw: (21 + 6 * s.pressGrow * s.pressT) * s.knobSize
        readonly property real kh: (14 + 3 * s.pressGrow * s.pressT) * s.knobSize
        width: Math.max(1, kw); height: Math.max(1, kh)
        x: s.trackX + s.pos * s.trackW - width / 2 - s.jig * 3
        y: s.cy - height / 2
        visible: true
        scale: 1 + 0.08 * Math.min(1.3, s.hoverT)
        rotation: s.jig * 7
        transform: Scale {
            origin.x: knob.width / 2; origin.y: knob.height / 2
            xScale: 1 + 0.32 * Math.min(1.5, Math.abs(s.jig))
            yScale: 1 - 0.16 * Math.min(1.5, Math.abs(s.jig))
        }
        readonly property real rad: Math.max(2, Math.min(height / 2, 8 + 3 * s.pressT))

        Rectangle {
            anchors.fill: parent
            radius: knob.rad
            color: s.knobColor
            border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.08)
            opacity: s.glass ? Math.max(0, 1 - s.pressT * 1.4) : 1
        }
        Loader {
            anchors.fill: parent
            active: s.glass && s.pressT > 0.02
            opacity: Math.min(1, s.pressT * 1.6)
            sourceComponent: Item {
                GlassSlab {
                    anchors.fill: parent
                    src: ses
                    srcSize: Qt.size(lyr.width, lyr.height)
                    origin: Qt.point(s.m + knob.x, s.m + knob.y)
                    glass: s.glass
                    shaderUrl: s.shaderUrl
                    dark: s.dark
                    cornerR: knob.rad
                    thickness: 16
                    strengthMul: 0.85
                    liquid: s.glassLiquid
                    rim: s.glassRim
                    grain: s.glassGrain
                    tint: s.glassTint
                    tintMul: 0
                    shadowAmt: 0
                    flatInner: 1
                    onFailed: s.glassFailed()
                }
                // the lens keeps the knob's own light (half-clear) so it never turns into a dark hole while it moves
                Rectangle {
                    anchors.fill: parent
                    radius: knob.rad
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.rgba(s.knobColor.r, s.knobColor.g, s.knobColor.b, 0.62) }
                        GradientStop { position: 1.0; color: Qt.rgba(s.knobColor.r, s.knobColor.g, s.knobColor.b, 0.42) }
                    }
                }
            }
        }
    }

    Item {
        id: bubble
        z: 10
        // while dragging or wheeling, then on hover over the knob only; a drag that ends on the knob waits until the pointer leaves it
        readonly property bool on: s.showValue && s.enabled && (sma.pressed || sw.busy || (sma.overKnob && !sma.justSet))
        opacity: on ? 1 : 0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: bubble.on ? 120 : 220; easing.type: Easing.OutCubic } }
        scale: on ? 1 : 0.85
        Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 2.0 } }
        transformOrigin: Item.Bottom
        width: Math.max(28, bt.implicitWidth + 14); height: 22
        x: Math.max(-6, Math.min(s.width - width + 6, knob.x + knob.width / 2 - width / 2))
        y: knob.y - height - 6 - 2 * s.pressT
        Rectangle {
            anchors.fill: parent
            radius: 11
            color: s.bubbleColor
            border.width: 1; border.color: s.dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.10)
        }
        TabularText {
            id: bt
            anchors.centerIn: parent
            text: s.fmtValue(s.value)
            color: s.bubbleText
            font.family: s.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold
            font.features: ({ "tnum": 1 })
        }
    }

    MouseArea {
        id: sma
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        readonly property bool overKnob: containsMouse && Math.abs(mouseX - (knob.x + knob.width / 2)) <= knob.width / 2 + 4
                                         && Math.abs(mouseY - s.cy) <= knob.height / 2 + 5
        property bool justSet: false
        onOverKnobChanged: if (!overKnob) justSet = false
        onExited: justSet = false
        function setFrom(mx) {
            var p = Math.max(0, Math.min(1, (mx - s.trackX) / s.trackW));
            var v = s.from + p * (s.to - s.from);
            if (s.stepSize > 0) v = Math.round(v / s.stepSize) * s.stepSize;
            var k = Math.pow(10, s.decimals);
            s.moved(Math.round(v * k) / k);
        }
        onPressed: mouse => setFrom(mouse.x)
        onPositionChanged: mouse => { if (pressed) setFrom(mouse.x); }
        onReleased: { justSet = overKnob; s.released(); }
        onCanceled: { justSet = overKnob; s.released(); }
    }
    SliderWheel {
        id: sw
        hoverSource: sma
        value: s.value; from: s.from; to: s.to
        step: s.stepSize > 0 ? Math.max(1, Math.round((s.to - s.from) * 0.03 / s.stepSize)) * s.stepSize : (s.to - s.from) * 0.03
        snap: s.stepSize
        onMoved: v => { var k = Math.pow(10, s.decimals); s.moved(Math.round(v * k) / k); }
        onDone: { sma.justSet = sma.overKnob; s.released(); }
    }
}
