// Sonar: a glass dial gauge with a needle, in the style of the old Vista sidebar meters.
// value 0..100. The coloured band runs sea-green → amber → coral; the needle eases to
// each new reading. (Copied into the Sonar gadget by hook 0496.)
import QtQuick

Item {
    id: dial
    property real value: 0
    property string label: ""
    property string caption: Math.round(value) + "%"
    property color accent: "#3fc8ff"
    implicitWidth: 140; implicitHeight: 140

    property real shown: 0
    Behavior on shown { NumberAnimation { duration: 650; easing.type: Easing.OutBack; easing.overshoot: 0.8 } }
    onValueChanged: shown = Math.max(0, Math.min(100, value))
    Component.onCompleted: shown = Math.max(0, Math.min(100, value))
    onShownChanged: needle.requestPaint()
    onWidthChanged: { face.requestPaint(); needle.requestPaint() }
    onHeightChanged: { face.requestPaint(); needle.requestPaint() }

    readonly property real a0: Math.PI * 0.75     // where 0% sits (bottom left)
    readonly property real sweep: Math.PI * 1.5   // 270° round to 100%

    // the face: glass bowl, tick marks and the coloured band (drawn once)
    Canvas {
        id: face
        anchors.fill: parent
        onPaint: {
            var c = getContext("2d"); c.reset()
            var s = Math.min(width, height), cx = width / 2, cy = height / 2, r = s / 2 - 2
            // rim
            var rim = c.createLinearGradient(0, cy - r, 0, cy + r)
            rim.addColorStop(0, "#c8e6ff"); rim.addColorStop(0.5, "#4a6a88"); rim.addColorStop(1, "#1a2836")
            c.beginPath(); c.arc(cx, cy, r, 0, Math.PI * 2); c.fillStyle = rim; c.fill()
            // bowl
            var bowl = c.createRadialGradient(cx, cy - r * 0.35, r * 0.1, cx, cy, r * 0.95)
            bowl.addColorStop(0, "#2c4560"); bowl.addColorStop(0.7, "#0e1824"); bowl.addColorStop(1, "#05090e")
            c.beginPath(); c.arc(cx, cy, r * 0.93, 0, Math.PI * 2); c.fillStyle = bowl; c.fill()
            // coloured band
            var bands = [[0, 0.6, "#2fd3a0"], [0.6, 0.8, "#ffc861"], [0.8, 1.0, "#ff6f61"]]
            for (var i = 0; i < bands.length; i++) {
                c.beginPath()
                c.arc(cx, cy, r * 0.74, dial.a0 + dial.sweep * bands[i][0], dial.a0 + dial.sweep * bands[i][1])
                c.lineWidth = r * 0.09; c.strokeStyle = bands[i][2]; c.globalAlpha = 0.85; c.stroke()
            }
            c.globalAlpha = 1
            // ticks: a long one every 10%, short ones between
            for (var t = 0; t <= 50; t++) {
                var a = dial.a0 + dial.sweep * t / 50, big = t % 5 === 0
                var r1 = r * (big ? 0.58 : 0.63), r2 = r * 0.68
                c.beginPath()
                c.moveTo(cx + Math.cos(a) * r1, cy + Math.sin(a) * r1)
                c.lineTo(cx + Math.cos(a) * r2, cy + Math.sin(a) * r2)
                c.lineWidth = big ? Math.max(1.5, r * 0.025) : 1
                c.strokeStyle = big ? "#e8f4ff" : "#8aa4bc"; c.stroke()
            }
        }
    }

    // the needle, cap and gloss (redrawn as it moves)
    Canvas {
        id: needle
        anchors.fill: parent
        onPaint: {
            var c = getContext("2d"); c.reset()
            var s = Math.min(width, height), cx = width / 2, cy = height / 2, r = s / 2 - 2
            var a = dial.a0 + dial.sweep * dial.shown / 100
            // glow
            c.beginPath(); c.moveTo(cx, cy); c.lineTo(cx + Math.cos(a) * r * 0.78, cy + Math.sin(a) * r * 0.78)
            c.lineWidth = r * 0.09; c.lineCap = "round"; c.strokeStyle = dial.accent; c.globalAlpha = 0.25; c.stroke()
            c.globalAlpha = 1
            // blade: a thin triangle
            var px = Math.cos(a + Math.PI / 2) * r * 0.035, py = Math.sin(a + Math.PI / 2) * r * 0.035
            c.beginPath()
            c.moveTo(cx + Math.cos(a) * r * 0.8, cy + Math.sin(a) * r * 0.8)
            c.lineTo(cx + px - Math.cos(a) * r * 0.14, cy + py - Math.sin(a) * r * 0.14)
            c.lineTo(cx - px - Math.cos(a) * r * 0.14, cy - py - Math.sin(a) * r * 0.14)
            c.closePath(); c.fillStyle = "#ff5a4a"; c.fill()
            // cap
            var cap = c.createRadialGradient(cx - r * 0.03, cy - r * 0.04, 1, cx, cy, r * 0.12)
            cap.addColorStop(0, "#ffffff"); cap.addColorStop(0.5, "#9ab6d0"); cap.addColorStop(1, "#2a3c50")
            c.beginPath(); c.arc(cx, cy, r * 0.11, 0, Math.PI * 2); c.fillStyle = cap; c.fill()
            // gloss over the top half of the glass
            var g = c.createLinearGradient(0, cy - r * 0.92, 0, cy)
            g.addColorStop(0, "rgba(255,255,255,0.32)"); g.addColorStop(1, "rgba(255,255,255,0.02)")
            c.beginPath(); c.arc(cx, cy - r * 0.08, r * 0.86, Math.PI * 1.08, Math.PI * 1.92); c.closePath()
            c.fillStyle = g; c.fill()
        }
    }

    // the reading, in the lower gap of the dial
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height / 2 + Math.min(parent.width, parent.height) * 0.16
        spacing: -2
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: dial.caption; color: "#ffffff"; font.bold: true
            font.pixelSize: Math.max(10, Math.min(dial.width, dial.height) * 0.13)
            style: Text.Outline; styleColor: "#80000000"
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: dial.label; color: "#b9d4ec"
            font.pixelSize: Math.max(8, Math.min(dial.width, dial.height) * 0.085)
        }
    }
}
