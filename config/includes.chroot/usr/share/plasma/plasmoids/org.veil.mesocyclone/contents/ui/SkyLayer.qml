// SkyLayer: the moving sky behind Mesocyclone: drifting clouds, rain, snow, fog, twinkling
// stars, and lightning flashes in a storm. Calm and cheap: a few dozen shapes at 30 frames.
import QtQuick

Item {
    id: sky
    property string weather: "clear"     // clear | night | clouds | rain | snow | fog | storm
    property bool running: true

    property var parts: []
    property real t: 0
    function reset() {
        var p = [], n = weather === "rain" || weather === "storm" ? 140 : weather === "snow" ? 90 : weather === "night" ? 70 : 0
        for (var i = 0; i < n; i++) p.push({ x: Math.random(), y: Math.random(), s: 0.4 + Math.random() * 0.6, ph: Math.random() * 6.28 })
        parts = p
    }
    onWeatherChanged: reset()
    Component.onCompleted: reset()

    Timer {
        interval: 33; repeat: true; running: sky.running && sky.visible
        onTriggered: { sky.t += 0.033; art.requestPaint() }
    }
    // a lightning flash now and then
    property real flash: 0
    Timer {
        interval: 5000 + Math.random() * 7000; repeat: true
        running: sky.running && sky.weather === "storm"
        onTriggered: { flashAnim.restart(); interval = 4000 + Math.random() * 9000 }
    }
    SequentialAnimation {
        id: flashAnim
        NumberAnimation { target: sky; property: "flash"; to: 0.55; duration: 60 }
        NumberAnimation { target: sky; property: "flash"; to: 0.1; duration: 90 }
        NumberAnimation { target: sky; property: "flash"; to: 0.4; duration: 50 }
        NumberAnimation { target: sky; property: "flash"; to: 0; duration: 400 }
    }
    Rectangle { anchors.fill: parent; color: "#dfe9ff"; opacity: sky.flash }

    Canvas {
        id: art
        anchors.fill: parent
        onPaint: {
            var c = getContext("2d"); c.reset()
            var W = width, H = height, t = sky.t, w = sky.weather
            // soft clouds drifting across the top (not on clear nights)
            if (w !== "night") {
                var nClouds = w === "clear" ? 2 : w === "clouds" ? 5 : 6
                for (var k = 0; k < nClouds; k++) {
                    var cx = ((k * 0.27 + t * (0.006 + k * 0.002)) % 1.3 - 0.15) * W
                    var cy = H * (0.08 + (k % 3) * 0.09)
                    var r = W * (0.08 + (k % 2) * 0.04)
                    var a = w === "clear" ? 0.10 : w === "storm" ? 0.10 : 0.16
                    var g = c.createRadialGradient(cx, cy, 0, cx, cy, r * 1.6)
                    g.addColorStop(0, Qt.rgba(1, 1, 1, a)); g.addColorStop(1, Qt.rgba(1, 1, 1, 0))
                    c.fillStyle = g
                    c.beginPath(); c.ellipse(cx - r * 1.8, cy - r * 0.7, r * 3.6, r * 1.4); c.fill()
                }
            }
            if (w === "fog") {
                for (var f = 0; f < 4; f++) {
                    var fy = H * (0.35 + f * 0.17), off = Math.sin(t * 0.2 + f) * W * 0.05
                    var fg = c.createLinearGradient(0, fy - 40, 0, fy + 40)
                    fg.addColorStop(0, "rgba(220,230,240,0)"); fg.addColorStop(0.5, "rgba(220,230,240,0.10)"); fg.addColorStop(1, "rgba(220,230,240,0)")
                    c.fillStyle = fg; c.fillRect(off - 40, fy - 40, W + 80, 80)
                }
            }
            var p = sky.parts
            if (w === "rain" || w === "storm") {
                c.strokeStyle = "rgba(190,225,255,0.28)"; c.lineWidth = 1.2
                c.beginPath()
                for (var i = 0; i < p.length; i++) {
                    var x = (p[i].x * W + t * 60 * p[i].s) % W, y = ((p[i].y + t * (0.9 + p[i].s * 0.8)) % 1) * H
                    c.moveTo(x, y); c.lineTo(x - 4 * p[i].s, y + 16 * p[i].s)
                }
                c.stroke()
            } else if (w === "snow") {
                c.fillStyle = "rgba(255,255,255,0.75)"
                for (var j = 0; j < p.length; j++) {
                    var sx = (p[j].x * W + Math.sin(t * 0.8 + p[j].ph) * 14) % W, sy = ((p[j].y + t * 0.05 * (0.5 + p[j].s)) % 1) * H
                    c.beginPath(); c.arc(sx, sy, 1.2 + p[j].s * 1.8, 0, Math.PI * 2); c.fill()
                }
            } else if (w === "night") {
                for (var s = 0; s < p.length; s++) {
                    var tw = 0.35 + 0.65 * Math.abs(Math.sin(t * 0.6 + p[s].ph))
                    c.fillStyle = Qt.rgba(1, 1, 1, 0.55 * tw * p[s].s)
                    c.beginPath(); c.arc(p[s].x * W, p[s].y * H * 0.6, 0.6 + p[s].s, 0, Math.PI * 2); c.fill()
                }
            }
        }
    }
}
