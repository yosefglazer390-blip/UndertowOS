// WeatherIcon: Mesocyclone's glossy weather symbols, drawn (no image files): sun, moon,
// clouds, rain, drizzle, snow, sleet, fog and thunder, from a WMO weather code.
// This is the one copy; hook 0490 copies it into the desktop widget.
import QtQuick

Canvas {
    id: icon
    property int code: 0
    property bool isDay: true
    implicitWidth: 64
    implicitHeight: 64

    // what to draw for a weather code
    readonly property string kind: {
        var c = code
        if (c === 0) return "clear"
        if (c === 1) return "mostly"
        if (c === 2) return "partly"
        if (c === 3) return "cloudy"
        if (c === 45 || c === 48) return "fog"
        if (c >= 51 && c <= 55) return "drizzle"
        if (c === 56 || c === 57 || c === 66 || c === 67) return "sleet"
        if ((c >= 61 && c <= 65) || (c >= 80 && c <= 82)) return c === 65 || c === 82 ? "heavyrain" : "rain"
        if ((c >= 71 && c <= 77) || c === 85 || c === 86) return "snow"
        if (c >= 95) return "thunder"
        return "cloudy"
    }
    onKindChanged: requestPaint()
    onIsDayChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        var c = getContext("2d"); c.reset()
        var s = Math.min(width, height)
        c.save()
        c.translate((width - s) / 2, (height - s) / 2)
        c.scale(s / 100, s / 100)          // draw in a 100 x 100 box

        function sun(x, y, r) {
            c.save()
            c.shadowColor = "rgba(255,190,60,0.8)"; c.shadowBlur = r * 0.9
            c.strokeStyle = "#ffcf4a"; c.lineWidth = r * 0.16; c.lineCap = "round"
            for (var i = 0; i < 8; i++) {
                var a = i * Math.PI / 4
                c.beginPath(); c.moveTo(x + Math.cos(a) * r * 1.3, y + Math.sin(a) * r * 1.3)
                c.lineTo(x + Math.cos(a) * r * 1.7, y + Math.sin(a) * r * 1.7); c.stroke()
            }
            var g = c.createRadialGradient(x - r * 0.35, y - r * 0.4, r * 0.1, x, y, r)
            g.addColorStop(0, "#fffbe0"); g.addColorStop(0.45, "#ffd84a"); g.addColorStop(1, "#ff9a1f")
            c.fillStyle = g; c.beginPath(); c.arc(x, y, r, 0, Math.PI * 2); c.fill()
            c.restore()
            var gl = c.createLinearGradient(0, y - r, 0, y)
            gl.addColorStop(0, "rgba(255,255,255,0.7)"); gl.addColorStop(1, "rgba(255,255,255,0)")
            c.fillStyle = gl; c.beginPath(); c.ellipse(x - r * 0.6, y - r * 0.85, r * 1.2, r * 0.8); c.fill()
        }
        function moon(x, y, r) {
            // a crescent: the moon's disc less a bite, traced as one shape so its glow follows it
            var x2 = x + r * 0.55, y2 = y - r * 0.35, r2 = r * 0.85
            var dx = x2 - x, dy = y2 - y, d = Math.sqrt(dx * dx + dy * dy)
            var a = (r * r - r2 * r2 + d * d) / (2 * d), h = Math.sqrt(Math.max(0, r * r - a * a))
            var mx = x + a * dx / d, my = y + a * dy / d
            var px = mx - h * dy / d, py = my + h * dx / d, qx = mx + h * dy / d, qy = my - h * dx / d
            function arcDir(cx, cy, rr, from, to, wantInside, ox, oy, orr) {
                // pick the direction whose middle lies inside (or outside) the other circle
                var span = ((to - from) % (2 * Math.PI) + 2 * Math.PI) % (2 * Math.PI)
                var mid = from + span / 2
                var mxp = cx + Math.cos(mid) * rr, myp = cy + Math.sin(mid) * rr
                var inside = Math.hypot(mxp - ox, myp - oy) < orr
                return inside === wantInside ? false : true
            }
            var t1 = Math.atan2(py - y, px - x), t2 = Math.atan2(qy - y, qx - x)
            var s1 = Math.atan2(qy - y2, qx - x2), s2 = Math.atan2(py - y2, px - x2)
            c.save()
            c.shadowColor = "rgba(170,210,255,0.8)"; c.shadowBlur = r * 0.8
            var g = c.createRadialGradient(x - r * 0.3, y - r * 0.3, r * 0.1, x, y, r)
            g.addColorStop(0, "#ffffff"); g.addColorStop(0.6, "#dfe9ff"); g.addColorStop(1, "#9db4e8")
            c.fillStyle = g
            c.beginPath()
            c.moveTo(px, py)
            c.arc(x, y, r, t1, t2, arcDir(x, y, r, t1, t2, false, x2, y2, r2))      // the outer edge, away from the bite
            c.arc(x2, y2, r2, s1, s2, arcDir(x2, y2, r2, s1, s2, true, x, y, r))    // the inner edge, inside the disc
            c.closePath(); c.fill()
            c.restore()
        }
        function cloud(x, y, w, dark) {
            // three puffs and a flat base, glossy
            c.save()
            c.shadowColor = "rgba(0,20,40,0.45)"; c.shadowBlur = w * 0.12; c.shadowOffsetY = w * 0.05
            var g = c.createLinearGradient(0, y - w * 0.45, 0, y + w * 0.25)
            if (dark) { g.addColorStop(0, "#c3ccd8"); g.addColorStop(1, "#5d6a7a") }
            else { g.addColorStop(0, "#ffffff"); g.addColorStop(1, "#b9d3ea") }
            c.fillStyle = g
            c.beginPath()
            c.arc(x - w * 0.24, y, w * 0.2, Math.PI * 0.5, Math.PI * 1.5)
            c.arc(x - w * 0.06, y - w * 0.14, w * 0.24, Math.PI * 1.05, Math.PI * 1.85)
            c.arc(x + w * 0.2, y - w * 0.04, w * 0.2, Math.PI * 1.25, Math.PI * 0.5)
            c.closePath(); c.fill()
            c.restore()
            var gl = c.createLinearGradient(0, y - w * 0.4, 0, y - w * 0.05)
            gl.addColorStop(0, "rgba(255,255,255,0.75)"); gl.addColorStop(1, "rgba(255,255,255,0)")
            c.fillStyle = gl
            c.beginPath(); c.ellipse(x - w * 0.22, y - w * 0.36, w * 0.36, w * 0.2); c.fill()
        }
        function drops(n, x, y, w, len, col) {
            c.strokeStyle = col; c.lineWidth = 3.4; c.lineCap = "round"
            c.save(); c.shadowColor = col; c.shadowBlur = 4
            for (var i = 0; i < n; i++) {
                var dx = x - w / 2 + (i + 0.5) * w / n
                c.beginPath(); c.moveTo(dx + 3, y + (i % 2) * 5); c.lineTo(dx - 2, y + len + (i % 2) * 5); c.stroke()
            }
            c.restore()
        }
        function flakes(n, x, y, w) {
            c.save(); c.strokeStyle = "#ffffff"; c.lineWidth = 2.2; c.lineCap = "round"
            c.shadowColor = "#bfe6ff"; c.shadowBlur = 4
            for (var i = 0; i < n; i++) {
                var fx = x - w / 2 + (i + 0.5) * w / n, fy = y + (i % 2) * 9, r = 5
                for (var k = 0; k < 3; k++) {
                    var a = k * Math.PI / 3
                    c.beginPath(); c.moveTo(fx - Math.cos(a) * r, fy - Math.sin(a) * r); c.lineTo(fx + Math.cos(a) * r, fy + Math.sin(a) * r); c.stroke()
                }
            }
            c.restore()
        }
        function bolt(x, y, sc) {
            c.save()
            c.shadowColor = "rgba(255,220,60,0.9)"; c.shadowBlur = 10
            var g = c.createLinearGradient(0, y, 0, y + 34 * sc)
            g.addColorStop(0, "#fff6b0"); g.addColorStop(1, "#ffb21f")
            c.fillStyle = g
            c.beginPath()
            c.moveTo(x + 4 * sc, y); c.lineTo(x - 8 * sc, y + 18 * sc); c.lineTo(x + 1 * sc, y + 18 * sc)
            c.lineTo(x - 5 * sc, y + 34 * sc); c.lineTo(x + 11 * sc, y + 13 * sc); c.lineTo(x + 2 * sc, y + 13 * sc); c.lineTo(x + 9 * sc, y)
            c.closePath(); c.fill()
            c.restore()
        }
        function fogLines() {
            c.save(); c.lineCap = "round"; c.lineWidth = 5
            var g = c.createLinearGradient(10, 0, 90, 0)
            g.addColorStop(0, "rgba(220,235,250,0.2)"); g.addColorStop(0.5, "rgba(230,240,255,0.95)"); g.addColorStop(1, "rgba(220,235,250,0.2)")
            c.strokeStyle = g
            ;[[60, 14, 86], [72, 22, 78], [84, 16, 70]].forEach(function (l) { c.beginPath(); c.moveTo(l[1], l[0]); c.lineTo(l[2], l[0]); c.stroke() })
            c.restore()
        }
        var body = isDay ? sun : moon
        switch (kind) {
        case "clear": body(50, 50, 24); break
        case "mostly": body(44, 44, 22); cloud(64, 70, 46, false); break
        case "partly": body(36, 38, 20); cloud(58, 64, 66, false); break
        case "cloudy": cloud(40, 46, 52, true); cloud(54, 62, 74, false); break
        case "fog": cloud(50, 44, 66, true); fogLines(); break
        case "drizzle": cloud(50, 46, 72, false); drops(4, 50, 64, 46, 9, "#7fd7ff"); break
        case "rain": cloud(50, 42, 74, true); drops(4, 50, 60, 50, 18, "#5ec8ff"); break
        case "heavyrain": cloud(50, 40, 78, true); drops(6, 50, 58, 60, 24, "#3fb4ff"); break
        case "sleet": cloud(50, 42, 72, true); drops(2, 38, 62, 20, 14, "#5ec8ff"); flakes(2, 64, 64, 26); break
        case "snow": cloud(50, 42, 72, false); flakes(4, 50, 64, 54); break
        case "thunder": cloud(50, 40, 78, true); bolt(50, 52, 1.1); drops(2, 50, 60, 64, 14, "#5ec8ff"); break
        }
        c.restore()
    }
}
