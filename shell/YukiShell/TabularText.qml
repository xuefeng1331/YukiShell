// TabularText: a Text whose digits each take the width of the widest digit, for numbers that tick (clock, timer, stopwatch).
// Open Runde has no tabular figures ("tnum" does nothing with it), so with a plain Text a "1" was narrower than a "0": the number
// changed width every second and pushed whatever sat beside it. Runs of other characters keep their normal spacing.
import QtQuick

Item {
    id: tt
    property string text: ""
    property font font
    property color color: "white"
    property int horizontalAlignment: Text.AlignLeft
    property int verticalAlignment: Text.AlignVCenter
    property int renderType: Text.QtRendering
    property bool hideColons: false     // the clock's flashing separators: they keep their place
    readonly property var parts: text.match(/\d|\D+/g) || []
    readonly property real digitW: {
        var w = 0, follow = fm.font;     // advanceWidth() alone isn't run again when the font changes
        for (var d = 0; d <= 9; d++) w = Math.max(w, fm.advanceWidth(String(d)));
        return Math.ceil(w);
    }
    implicitWidth: row.width
    implicitHeight: Math.max(row.height, fm.height)

    FontMetrics { id: fm; font: tt.font }
    Row {
        id: row
        x: tt.horizontalAlignment === Text.AlignRight ? tt.width - width
         : (tt.horizontalAlignment === Text.AlignHCenter ? Math.round((tt.width - width) / 2) : 0)
        y: tt.verticalAlignment === Text.AlignTop ? 0
         : (tt.verticalAlignment === Text.AlignBottom ? tt.height - height : Math.round((tt.height - height) / 2))
        Repeater {
            model: tt.parts.length      // a count, so the pieces are only rebuilt when their number changes
            Text { textFormat: Text.PlainText
                required property int index
                readonly property string part: tt.parts[index] || ""
                readonly property bool digit: part.length === 1 && part >= "0" && part <= "9"
                width: digit ? tt.digitW : implicitWidth
                horizontalAlignment: Text.AlignHCenter
                text: part
                font: tt.font
                color: tt.color
                opacity: tt.hideColons && part === ":" ? 0 : 1
                renderType: tt.renderType
            }
        }
    }
}
