// Sonar: a glowing line graph of recent readings, like a sonar trace.
// series: a list of { values: [...], color: "#..." }; max: the top of the graph
// (0 = fit to the biggest value). Newest reading on the right.
// (Copied into the Sonar gadget by hook 0496.)
import QtQuick

Item {
    id: graph
    property var series: []
    property real max: 100
    property int points: 60
    property bool grid: true
    onSeriesChanged: cv.requestPaint()
    onWidthChanged: cv.requestPaint()
    onHeightChanged: cv.requestPaint()

    readonly property real ceiling: {
        if (max > 0) return max
        var m = 1
        for (var i = 0; i < series.length; i++)
            for (var j = 0; j < series[i].values.length; j++) m = Math.max(m, series[i].values[j])
        return m * 1.15
    }

    Canvas {
        id: cv
        anchors.fill: parent
        onPaint: {
            var c = getContext("2d"); c.reset()
            var w = width, h = height
            if (graph.grid) {
                c.strokeStyle = "rgba(120,200,255,0.10)"; c.lineWidth = 1
                for (var gy = 1; gy < 4; gy++) { c.beginPath(); c.moveTo(0, Math.round(h * gy / 4) + 0.5); c.lineTo(w, Math.round(h * gy / 4) + 0.5); c.stroke() }
                for (var gx = 1; gx < 6; gx++) { c.beginPath(); c.moveTo(Math.round(w * gx / 6) + 0.5, 0); c.lineTo(Math.round(w * gx / 6) + 0.5, h); c.stroke() }
            }
            var step = w / Math.max(1, graph.points - 1)
            for (var s = 0; s < graph.series.length; s++) {
                var v = graph.series[s].values, col = graph.series[s].color
                if (!v || v.length < 2) continue
                var x0 = w - (v.length - 1) * step
                var yAt = function (i) { return h - 2 - (h - 4) * Math.min(1, v[i] / graph.ceiling) }
                // the area under the line
                c.beginPath(); c.moveTo(x0, h)
                for (var i = 0; i < v.length; i++) c.lineTo(x0 + i * step, yAt(i))
                c.lineTo(w, h); c.closePath()
                var fill = c.createLinearGradient(0, 0, 0, h)
                fill.addColorStop(0, Qt.rgba(Qt.color(col).r, Qt.color(col).g, Qt.color(col).b, 0.30))
                fill.addColorStop(1, Qt.rgba(Qt.color(col).r, Qt.color(col).g, Qt.color(col).b, 0.02))
                c.fillStyle = fill; c.fill()
                // glow, then the line
                for (var pass = 0; pass < 2; pass++) {
                    c.beginPath()
                    for (var k = 0; k < v.length; k++) { if (k === 0) c.moveTo(x0, yAt(0)); else c.lineTo(x0 + k * step, yAt(k)) }
                    c.lineJoin = "round"; c.lineCap = "round"
                    c.lineWidth = pass === 0 ? 5 : 1.8
                    c.globalAlpha = pass === 0 ? 0.22 : 1
                    c.strokeStyle = col; c.stroke()
                }
                c.globalAlpha = 1
            }
        }
    }
}
