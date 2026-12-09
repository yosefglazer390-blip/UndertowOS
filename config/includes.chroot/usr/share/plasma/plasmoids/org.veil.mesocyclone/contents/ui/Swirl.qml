// Swirl: the mesocyclone, a rotating storm cloud seen from above: glowing spiral arms
// round a bright eye. Mesocyclone's mark, its loading spinner, and a faint shape in the sky.
import QtQuick

Item {
    id: sw
    property bool running: true
    property real speed: 1          // turns per 24 seconds
    implicitWidth: 64; implicitHeight: 64

    Canvas {
        id: art
        anchors.fill: parent
        onWidthChanged: requestPaint()
        onPaint: {
            var c = getContext("2d"); c.reset()
            var R = Math.min(width, height) / 2
            c.translate(width / 2, height / 2)
            // spiral arms, each a fading curved stroke
            for (var arm = 0; arm < 4; arm++) {
                c.save(); c.rotate(arm * Math.PI / 2)
                for (var i = 0; i < 26; i++) {
                    var t = i / 26
                    var a = t * Math.PI * 1.35, r = R * (0.16 + t * 0.82)
                    var a2 = (i + 1) / 26 * Math.PI * 1.35, r2 = R * (0.16 + (i + 1) / 26 * 0.82)
                    c.strokeStyle = Qt.rgba(0.35 + 0.4 * (1 - t), 0.85, 0.95, 0.9 * (1 - t))
                    c.lineWidth = Math.max(1, R * 0.12 * (1 - t * 0.7))
                    c.lineCap = "round"
                    c.beginPath(); c.moveTo(Math.cos(a) * r, Math.sin(a) * r); c.lineTo(Math.cos(a2) * r2, Math.sin(a2) * r2); c.stroke()
                }
                c.restore()
            }
            // the eye
            var g = c.createRadialGradient(0, 0, 0, 0, 0, R * 0.28)
            g.addColorStop(0, "rgba(255,255,255,0.95)"); g.addColorStop(0.5, "rgba(140,240,255,0.6)"); g.addColorStop(1, "rgba(56,227,214,0)")
            c.fillStyle = g; c.beginPath(); c.arc(0, 0, R * 0.28, 0, Math.PI * 2); c.fill()
        }
    }
    RotationAnimation on rotation {
        running: sw.running
        from: 0; to: -360
        duration: 24000 / sw.speed
        loops: Animation.Infinite
    }
}
