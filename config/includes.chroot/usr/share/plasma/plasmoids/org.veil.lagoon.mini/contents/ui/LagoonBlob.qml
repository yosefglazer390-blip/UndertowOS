// LagoonBlob: Lagoon Player's desktop player, the "Aero" skin: a glassy, rounded-triangle
// shell with a glowing aqua rim, a lens-shaped screen (song title, artist, track number,
// a seven-segment clock, time left, format, a curved spectrum), a seek slider, a volume
// knob, and gel buttons. Everything works: it drives Lagoon's engine (lagoon-engine)
// directly, so it plays your music with Lagoon's big window closed.
//
// Drawn in the design's own coordinates (the mock-up, 990 x 910) and scaled to fit.
import QtQuick
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

Item {
    id: root
    property bool active: visible
    property bool heartbeat: true
    property bool collapsed: false
    signal closeRequested()
    implicitWidth: 520
    implicitHeight: 478

    // ---- palette (from the mock-up) ----
    readonly property color aqua: "#38e3d6"
    readonly property color blue: "#3a62ff"
    readonly property color green: "#5cff9a"
    readonly property color lcd: "#8ff3ff"
    readonly property color lcdDim: "#5aa9bd"

    // ---- design coordinates → pixels ----
    readonly property real k: Math.min(width / 990, height / 910)
    readonly property real ox: (width - 990 * k) / 2
    readonly property real oy: (height - 910 * k) / 2
    function px(x) { return ox + (x - 20) * k }
    function py(y) { return oy + (y - 60) * k }
    function pz(v) { return v * k }

    // ---- state from the engine ----
    property real pos: 0
    property real dur: 0
    property bool paused: true
    property bool idle: true
    property real volume: 70
    property bool muted: false
    property string songTitle: ""
    property string artist: ""
    property string album: ""
    property string nowPath: ""
    property int kbps: 0
    property int track: 0
    property int tracks: 0
    property string shuffle: "off"
    property string repeatMode: "all"
    readonly property bool playing: !idle && !paused
    property bool seeking: false

    readonly property string titleText: songTitle || (idle ? "Lagoon Player" : "")
    readonly property string subText: idle ? (songTitle ? "Stopped" : "Press play to start your music")
                                           : [artist, album].filter(function (x) { return x && x.length }).join(" · ")
    readonly property string formatText: fmtLine(nowPath, kbps)
    function fmtLine(p, rate) {
        if (!p) return "READY"
        if (p.indexOf("://") > 0) return (rate ? rate + " kbps | " : "") + "RADIO"
        var ext = (p.split(".").pop() || "").toUpperCase()
        if (ext.length > 4) ext = ""
        return (rate ? rate + " kbps" : "") + (rate && ext ? " | " : "") + ext
    }
    function two(n) { return (n < 10 ? "0" : "") + n }
    function clock(s) {
        if (!(s > 0)) return "00:00"
        s = Math.floor(s)
        var m = Math.floor(s / 60)
        return (m > 99 ? "99" : two(m)) + ":" + two(s % 60)
    }

    // ---- engine plumbing ----
    property int seq: 0
    property var callbacks: ({})
    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            var cb = root.callbacks[source]
            delete root.callbacks[source]
            disconnectSource(source)
            if (cb) cb(data["stdout"] || "")
        }
    }
    function run(cmd, cb) {
        seq += 1
        var src = cmd + " #b" + seq
        if (cb) callbacks[src] = cb
        exec.connectSource(src)
    }
    function q(v) { return "'" + String(v).replace(/'/g, "'\\''") + "'" }
    function mpv(c) { run("lagoon-engine send " + q(JSON.stringify({ command: c }))) }

    function poll() {
        run("lagoon-engine status", function (out) {
            out.split("\n").forEach(function (l) {
                if (!l.trim().length) return
                var j; try { j = JSON.parse(l) } catch (e) { return }
                var d = j.data
                switch (j.request_id) {
                case 1: if (!root.seeking) root.pos = d || 0; break
                case 2: root.dur = d || 0; break
                case 3: root.paused = d === true; break
                case 4: root.songTitle = d || ""; break
                case 5:
                    var m = d || {}
                    var get = function (key) { return m[key] || m[key.toUpperCase()] || m[key.charAt(0).toUpperCase() + key.slice(1)] || "" }
                    root.artist = get("artist") || get("icy-name")
                    root.album = get("album")
                    if (get("title")) root.songTitle = get("title")
                    else if (get("icy-title")) root.songTitle = get("icy-title")
                    break
                case 6: root.nowPath = d || ""; break
                case 7: if (typeof d === "number" && !knobArea.pressed) root.volume = d; break
                case 8: root.kbps = d ? Math.round(d / 1000) : 0; break
                case 9: root.idle = d === true; break
                case 10: root.track = typeof d === "number" && d >= 0 ? d + 1 : 0; break
                case 11: root.tracks = typeof d === "number" ? d : 0; break
                case 12: root.muted = d === true; break
                case 13: root.shuffle = d || "off"; break
                case 14: root.repeatMode = d || "all"; break
                }
            })
            // a file with no title tag: show its name
            if (!root.songTitle && root.nowPath && root.nowPath.indexOf("://") < 0)
                root.songTitle = root.nowPath.split("/").pop().replace(/\.[^.]+$/, "")
        })
    }
    Timer { interval: 700; repeat: true; running: root.active; triggeredOnStart: true; onTriggered: root.poll() }
    Timer { interval: 5000; repeat: true; running: root.active && root.heartbeat; triggeredOnStart: true; onTriggered: root.run("lagoon-engine mini-alive") }
    Timer { id: refresh; interval: 250; onTriggered: root.poll() }
    Timer { id: volSave; interval: 600; onTriggered: root.run("lagoon-engine set-pref volume " + Math.round(root.volume)) }

    function toggle() { run("lagoon-engine toggle"); paused = !paused; refresh.restart() }
    function stop() { run("lagoon-engine stop"); idle = true; pos = 0; refresh.restart() }
    function next() { run("lagoon-engine next"); refresh.restart() }
    function prev() { run("lagoon-engine prev"); refresh.restart() }
    function seekTo(f) { if (dur > 0) { pos = f * dur; mpv(["seek", f * dur, "absolute"]) } }
    function setVolume(v) {
        volume = Math.round(Math.max(0, Math.min(100, v)))
        mpv(["set_property", "volume", volume])
        if (muted) { mpv(["set_property", "mute", false]); muted = false }
        volSave.restart()
    }
    function toggleMute() { run("lagoon-engine mute"); muted = !muted }
    function toggleShuffle() { shuffle = shuffle === "on" ? "off" : "on"; run("lagoon-engine shuffle " + shuffle) }
    function cycleRepeat() {
        repeatMode = repeatMode === "off" ? "all" : repeatMode === "all" ? "one" : "off"
        run("lagoon-engine repeat " + repeatMode)
    }
    function openLagoon() { run("sh -c " + q("pgrep -u $(id -u) -f 'plasmawindowed org.veil.lagoon' >/dev/null || setsid lagoon-player >/dev/null 2>&1 &")) }

    // a closed smooth path through points (design coordinates), scaled about a centre
    function blobPath(ctx, pts, s, cx, cy) {
        var P = pts.map(function (p) { return [px(cx + (p[0] - cx) * s), py(cy + (p[1] - cy) * s)] })
        var n = P.length
        ctx.beginPath()
        ctx.moveTo(P[0][0], P[0][1])
        for (var i = 0; i < n; i++) {
            var p0 = P[(i - 1 + n) % n], p1 = P[i], p2 = P[(i + 1) % n], p3 = P[(i + 2) % n]
            ctx.bezierCurveTo(p1[0] + (p2[0] - p0[0]) / 6, p1[1] + (p2[1] - p0[1]) / 6,
                              p2[0] - (p3[0] - p1[0]) / 6, p2[1] - (p3[1] - p1[1]) / 6, p2[0], p2[1])
        }
        ctx.closePath()
    }
    readonly property var shellPts: [[300, 150], [560, 95], [790, 110], [880, 190], [960, 350], [1000, 520], [960, 700],
                                     [860, 840], [620, 945], [330, 945], [130, 880], [45, 740], [70, 560], [170, 330]]
    readonly property var lensPts: [[195, 510], [228, 400], [318, 302], [470, 252], [650, 236], [758, 252], [798, 330],
                                    [806, 450], [790, 538], [700, 576], [470, 582], [262, 572]]

    // drop songs on the player: they're added to your Music folder and start playing
    property string dropNote: ""
    Timer { id: dropNoteTimer; interval: 4000; onTriggered: root.dropNote = "" }
    DropArea {
        id: songDrop
        anchors.fill: parent
        z: 50
        keys: ["text/uri-list"]
        onDropped: (d) => {
            if (!d.hasUrls) return
            var paths = []
            for (var i = 0; i < d.urls.length; i++) { var u = String(d.urls[i]); if (u.indexOf("file://") === 0) paths.push(decodeURIComponent(u.slice(7))) }
            if (!paths.length) return
            d.acceptProposedAction()
            root.dropNote = "Adding…"
            root.run("lagoon-engine import --play " + paths.map(root.q).join(" "), function (out) {
                var a = parseInt((out.match(/added=(\d+)/) || [0, 0])[1]), h = parseInt((out.match(/had=(\d+)/) || [0, 0])[1])
                root.dropNote = a ? "Added " + a + " to Music" : h ? "Already in Music" : "No songs there"
                dropNoteTimer.restart(); refresh.restart()
            })
        }
        Rectangle {   // a glow round the screen while something is dragged over
            visible: songDrop.containsDrag
            x: root.px(200); y: root.py(240); width: root.pz(600); height: root.pz(340); radius: root.pz(120)
            color: Qt.rgba(0.22, 0.89, 0.84, 0.12); border.width: 3; border.color: root.aqua
            Text { anchors.centerIn: parent; text: "Drop to add & play"; color: root.lcd; font.family: "Noto Sans Mono"; font.pixelSize: root.pz(34); font.weight: Font.DemiBold }
        }
    }

    // scroll anywhere: volume
    WheelHandler {
        enabled: !root.collapsed
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: (w) => root.setVolume(root.volume + (w.angleDelta.y > 0 ? 4 : -4))
    }

    // =================== the full player ===================
    Item {
        id: full
        anchors.fill: parent
        visible: !root.collapsed

        // ---- the shell: glass body, glowing rim, dark inner panel ----
        Canvas {
            id: shell
            anchors.fill: parent
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                var c = getContext("2d"); c.reset()
                var cx = 525, cy = 540
                // a soft aqua aura behind the whole player
                c.save()
                c.shadowColor = "rgba(56,227,214,0.45)"; c.shadowBlur = root.pz(80)
                root.blobPath(c, root.shellPts, 0.97, cx, cy)
                c.fillStyle = "rgba(20,60,90,0.6)"; c.fill()
                c.restore()
                // drop shadow + outer glass
                c.save()
                c.shadowColor = "rgba(0,0,0,0.7)"; c.shadowBlur = root.pz(40); c.shadowOffsetY = root.pz(18)
                root.blobPath(c, root.shellPts, 1, cx, cy)
                var g = c.createLinearGradient(0, root.py(90), 0, root.py(950))
                g.addColorStop(0, "#5a6b7c"); g.addColorStop(0.18, "#2a3542"); g.addColorStop(0.6, "#121a24"); g.addColorStop(1, "#2b3846")
                c.fillStyle = g; c.fill()
                c.restore()
                // outer edge highlight
                root.blobPath(c, root.shellPts, 1, cx, cy)
                c.lineWidth = root.pz(3); c.strokeStyle = "rgba(220,240,255,0.55)"; c.stroke()
                // the channel the neon tube sits in
                root.blobPath(c, root.shellPts, 0.915, cx, cy)
                c.lineWidth = root.pz(38); c.strokeStyle = "rgba(4,7,11,0.92)"; c.stroke()
                // thin light edges either side of the channel
                root.blobPath(c, root.shellPts, 0.96, cx, cy)
                c.lineWidth = root.pz(1.5); c.strokeStyle = "rgba(190,225,245,0.30)"; c.stroke()
                root.blobPath(c, root.shellPts, 0.872, cx, cy)
                c.lineWidth = root.pz(1.5); c.strokeStyle = "rgba(190,225,245,0.22)"; c.stroke()
                // panel seams across the outer shell
                function seam(x1, y1, x2, y2) {
                    c.lineCap = "round"
                    c.strokeStyle = "rgba(5,8,12,0.95)"; c.lineWidth = root.pz(4)
                    c.beginPath(); c.moveTo(root.px(x1), root.py(y1)); c.lineTo(root.px(x2), root.py(y2)); c.stroke()
                    c.strokeStyle = "rgba(200,230,250,0.35)"; c.lineWidth = root.pz(1.5)
                    c.beginPath(); c.moveTo(root.px(x1 + 3), root.py(y1 + 2)); c.lineTo(root.px(x2 + 3), root.py(y2 + 2)); c.stroke()
                }
                seam(812, 120, 790, 158); seam(905, 300, 872, 318); seam(625, 945, 615, 905); seam(118, 470, 158, 482); seam(300, 152, 318, 190)
                // inner dark panel
                root.blobPath(c, root.shellPts, 0.85, cx, cy)
                var ip = c.createLinearGradient(0, root.py(180), 0, root.py(900))
                ip.addColorStop(0, "#3a4654"); ip.addColorStop(0.12, "#1b232d"); ip.addColorStop(0.7, "#0b1017"); ip.addColorStop(1, "#18212b")
                c.fillStyle = ip; c.fill()
                // a raised bevel round the inner panel: light along the top, dark underneath
                root.blobPath(c, root.shellPts, 0.85, cx, cy)
                var bv = c.createLinearGradient(0, root.py(170), 0, root.py(900))
                bv.addColorStop(0, "rgba(220,240,255,0.65)"); bv.addColorStop(0.4, "rgba(120,160,190,0.25)"); bv.addColorStop(1, "rgba(0,0,0,0.6)")
                c.lineWidth = root.pz(6); c.strokeStyle = bv; c.stroke()
                // big top gloss on the glass
                c.save()
                root.blobPath(c, root.shellPts, 1, cx, cy); c.clip()
                var tg = c.createLinearGradient(0, root.py(90), 0, root.py(330))
                tg.addColorStop(0, "rgba(255,255,255,0.30)"); tg.addColorStop(1, "rgba(255,255,255,0)")
                c.fillStyle = tg
                c.beginPath(); c.ellipse(root.px(180), root.py(70), root.pz(760), root.pz(260)); c.fill()
                c.restore()
                // vent on the top left, and speaker grilles
                c.strokeStyle = "rgba(10,14,20,0.9)"; c.lineWidth = root.pz(6); c.lineCap = "round"
                for (var i = 0; i < 4; i++) {
                    c.beginPath(); c.moveTo(root.px(350 + i * 20), root.py(206 - i * 8)); c.lineTo(root.px(366 + i * 20), root.py(190 - i * 8)); c.stroke()
                }
                function grille(x, y, w, h, rot) {
                    c.save(); c.translate(root.px(x), root.py(y)); c.rotate(rot)
                    c.fillStyle = "#0a0f15"; c.strokeStyle = "rgba(150,190,220,0.35)"; c.lineWidth = root.pz(2)
                    c.beginPath(); c.roundedRect(-root.pz(w) / 2, -root.pz(h) / 2, root.pz(w), root.pz(h), root.pz(w) / 2, root.pz(w) / 2); c.fill(); c.stroke()
                    c.strokeStyle = "rgba(60,80,100,0.9)"; c.lineWidth = root.pz(2)
                    for (var j = -h / 2 + 10; j < h / 2 - 6; j += 9) { c.beginPath(); c.moveTo(-root.pz(w) / 2 + root.pz(5), root.pz(j)); c.lineTo(root.pz(w) / 2 - root.pz(5), root.pz(j)); c.stroke() }
                    c.restore()
                }
                grille(915, 490, 26, 150, -0.12)
                grille(185, 800, 26, 120, -0.75)
                // water droplets on the glass
                var drops = [[200, 380, 7], [118, 640, 5], [560, 880, 6], [640, 105, 5], [655, 115, 3], [905, 760, 6], [345, 880, 4], [820, 875, 4]]
                drops.forEach(function (d) {
                    var dg = c.createRadialGradient(root.px(d[0] - d[2] * 0.3), root.py(d[1] - d[2] * 0.3), 0, root.px(d[0]), root.py(d[1]), root.pz(d[2]))
                    dg.addColorStop(0, "rgba(255,255,255,0.85)"); dg.addColorStop(0.5, "rgba(200,240,255,0.25)"); dg.addColorStop(1, "rgba(200,240,255,0.05)")
                    c.fillStyle = dg; c.beginPath(); c.arc(root.px(d[0]), root.py(d[1]), root.pz(d[2]), 0, Math.PI * 2); c.fill()
                })
            }
        }

        // ---- the neon tube: breathes softly while music plays ----
        Canvas {
            id: rim
            anchors.fill: parent
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                var c = getContext("2d"); c.reset()
                var cx = 525, cy = 540
                var r = c.createLinearGradient(root.px(80), root.py(900), root.px(960), root.py(150))
                r.addColorStop(0, "#2ce6c8"); r.addColorStop(0.35, "#2a7dff"); r.addColorStop(0.6, "#2f4dff"); r.addColorStop(0.85, "#36e0e6"); r.addColorStop(1, "#7fffe0")
                c.save()
                c.shadowColor = "#38e3d6"; c.shadowBlur = root.pz(34)
                root.blobPath(c, root.shellPts, 0.915, cx, cy)
                c.lineWidth = root.pz(22); c.strokeStyle = r; c.stroke()
                c.restore()
                // the bright core of the tube
                root.blobPath(c, root.shellPts, 0.915, cx, cy)
                c.lineWidth = root.pz(6); c.strokeStyle = "rgba(220,255,250,0.55)"; c.stroke()
                // specular glints where light catches the tube (top left, top right)
                function glint(x, y, w, h) {
                    c.save()
                    c.beginPath(); c.rect(root.px(x), root.py(y), root.pz(w), root.pz(h)); c.clip()
                    root.blobPath(c, root.shellPts, 0.905, cx, cy)
                    c.lineWidth = root.pz(3); c.strokeStyle = "rgba(255,255,255,0.85)"; c.stroke()
                    c.restore()
                }
                glint(160, 220, 140, 150)
                glint(700, 100, 150, 70)
            }
            SequentialAnimation on opacity {
                running: root.playing && root.active && !root.collapsed
                loops: Animation.Infinite
                NumberAnimation { to: 0.72; duration: 1600; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.0; duration: 1600; easing.type: Easing.InOutSine }
                onRunningChanged: if (!running) rim.opacity = 1
            }
        }

        // ---- the screen ----
        Canvas {
            id: lens
            anchors.fill: parent
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                var c = getContext("2d"); c.reset()
                var cx = 500, cy = 410
                // bezel
                root.blobPath(c, root.lensPts, 1.045, cx, cy)
                var b = c.createLinearGradient(0, root.py(220), 0, root.py(600))
                b.addColorStop(0, "#8a98a8"); b.addColorStop(0.5, "#2a333e"); b.addColorStop(1, "#6d7a88")
                c.fillStyle = b; c.fill()
                root.blobPath(c, root.lensPts, 1.045, cx, cy)
                c.lineWidth = root.pz(2); c.strokeStyle = "rgba(230,245,255,0.5)"; c.stroke()
                // glass
                root.blobPath(c, root.lensPts, 1, cx, cy)
                var s = c.createRadialGradient(root.px(470), root.py(330), 0, root.px(500), root.py(420), root.pz(420))
                s.addColorStop(0, "#123247"); s.addColorStop(0.55, "#071923"); s.addColorStop(1, "#02080d")
                c.fillStyle = s; c.fill()
                // the curved glare across the top
                c.save()
                root.blobPath(c, root.lensPts, 1, cx, cy); c.clip()
                c.strokeStyle = "rgba(140,200,230,0.22)"; c.lineWidth = root.pz(2)
                c.beginPath(); c.moveTo(root.px(240), root.py(440)); c.quadraticCurveTo(root.px(430), root.py(250), root.px(800), root.py(268)); c.stroke()
                // inner shadow along the screen's edge
                root.blobPath(c, root.lensPts, 1, cx, cy)
                c.lineWidth = root.pz(26); c.strokeStyle = "rgba(0,0,0,0.55)"; c.stroke()
                // a diagonal reflection across the glass
                var rf = c.createLinearGradient(root.px(250), root.py(260), root.px(420), root.py(520))
                rf.addColorStop(0, "rgba(255,255,255,0)"); rf.addColorStop(0.45, "rgba(180,230,255,0.07)"); rf.addColorStop(0.55, "rgba(180,230,255,0.02)"); rf.addColorStop(1, "rgba(255,255,255,0)")
                c.fillStyle = rf
                c.beginPath(); c.moveTo(root.px(250), root.py(250)); c.lineTo(root.px(380), root.py(250)); c.lineTo(root.px(250), root.py(560)); c.lineTo(root.px(190), root.py(560)); c.closePath(); c.fill()
                var gl = c.createLinearGradient(0, root.py(236), 0, root.py(330))
                gl.addColorStop(0, "rgba(255,255,255,0.13)"); gl.addColorStop(1, "rgba(255,255,255,0)")
                c.fillStyle = gl
                c.beginPath(); c.moveTo(root.px(300), root.py(330)); c.quadraticCurveTo(root.px(420), root.py(240), root.px(780), root.py(250)); c.lineTo(root.px(780), root.py(230)); c.lineTo(root.px(300), root.py(230)); c.fill()
                c.restore()
            }
        }

        // ---- the curved spectrum, on the right of the screen ----
        property var levels: [3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 11, 10]
        Timer {
            interval: 120; repeat: true; running: root.active && root.playing && !root.collapsed
            onTriggered: {
                var L = [], t = Date.now() / 260
                for (var i = 0; i < 12; i++) {
                    var base = 3 + i * 0.75
                    L.push(Math.max(1, Math.min(13, Math.round(base + Math.sin(t * (0.9 + i * 0.17) + i * 1.3) * 3 + (Math.random() - 0.5) * 2))))
                }
                full.levels = L
            }
        }
        onLevelsChanged: spectrum.requestPaint()
        Canvas {
            id: spectrum
            anchors.fill: parent
            onWidthChanged: requestPaint()
            onPaint: {
                var c = getContext("2d"); c.reset()
                c.save()
                root.blobPath(c, root.lensPts, 1, 500, 410); c.clip()
                var cx = root.px(560), cy = root.py(330)
                for (var i = 0; i < 12; i++) {
                    var a = Math.PI * 0.47 - (i / 11) * (Math.PI * 0.47 - 0.12)   // sweeps from low down up to the right
                    var on = root.playing ? Math.min(11, full.levels[i]) : 1
                    for (var sgm = 0; sgm < 11; sgm++) {
                        var rr = root.pz(196 + sgm * 7)
                        var x = cx + Math.cos(a) * rr, y = cy + Math.sin(a) * rr
                        c.save(); c.translate(x, y); c.rotate(a)
                        var lit = sgm < on
                        var f = sgm / 10
                        if (lit && sgm === on - 1) { c.shadowColor = "#9effc8"; c.shadowBlur = root.pz(8) } else c.shadowBlur = 0
                        c.fillStyle = lit ? (sgm === on - 1 ? "#e6fff2" : Qt.rgba(0.2 + f * 0.25, 0.72 + f * 0.28, 0.9 - f * 0.5, 0.95)) : "rgba(60,140,170,0.10)"
                        c.fillRect(-root.pz(2.2), -root.pz(8), root.pz(4.4), root.pz(16))
                        c.restore()
                    }
                }
                c.restore()
            }
        }

        // ---- the words on the screen ----
        // the song title (scrolls when it's long), with the artist and album under it
        Item {
            id: titleBox
            x: root.px(300); y: root.py(318)
            width: root.px(610) - root.px(300); height: root.pz(40)
            clip: true
            Text {
                id: titleLine
                anchors.verticalCenter: parent.verticalCenter
                text: root.titleText
                color: root.lcd
                font.family: "Noto Sans Mono"; font.pixelSize: root.pz(30); font.weight: Font.DemiBold
                style: Text.Raised; styleColor: Qt.rgba(0.56, 0.95, 1, 0.25)
                readonly property bool scrolls: implicitWidth > titleBox.width
                x: 0
                onTextChanged: x = 0
                SequentialAnimation on x {
                    running: titleLine.scrolls && root.active && !root.collapsed
                    loops: Animation.Infinite
                    PauseAnimation { duration: 1800 }
                    NumberAnimation { from: 0; to: titleBox.width - titleLine.implicitWidth; duration: Math.max(2500, (titleLine.implicitWidth - titleBox.width) * 30) }
                    PauseAnimation { duration: 1400 }
                    NumberAnimation { to: 0; duration: 600; easing.type: Easing.OutCubic }
                }
            }
        }
        Text {
            x: root.px(300); y: root.py(358)
            width: root.px(600) - root.px(300)
            text: root.subText
            color: root.lcdDim
            font.family: "Noto Sans Mono"; font.pixelSize: root.pz(21)
            elide: Text.ElideRight
        }
        Text { x: root.px(288); y: root.py(398); text: "TRACK"; color: root.lcdDim; font.family: "Noto Sans Mono"; font.pixelSize: root.pz(17) }
        Text { x: root.px(288); y: root.py(418); text: root.tracks > 0 ? root.two(root.track) + "/" + root.two(root.tracks) : "--/--"
               color: root.lcd; font.family: "Noto Sans Mono"; font.pixelSize: root.pz(30) }
        Text { x: root.px(288); y: root.py(462); text: "TIME"; color: root.lcdDim; font.family: "Noto Sans Mono"; font.pixelSize: root.pz(17) }
        SevenSeg {
            x: root.px(288); y: root.py(484)
            height: root.pz(50); width: root.pz(150)
            value: root.clock(root.pos)
            on: root.lcd
        }
        Text { x: root.px(466); y: root.py(462); text: "REMAIN"; color: root.lcdDim; font.family: "Noto Sans Mono"; font.pixelSize: root.pz(17) }
        Text { x: root.px(466); y: root.py(488); text: root.dur > 0 ? root.clock(Math.max(0, root.dur - root.pos)) : "--:--"
               color: root.lcd; font.family: "Noto Sans Mono"; font.pixelSize: root.pz(30) }
        Text { x: root.px(288); y: root.py(540); text: root.dropNote || root.formatText; color: root.dropNote ? root.lcd : root.lcdDim; font.family: "Noto Sans Mono"; font.pixelSize: root.pz(17) }

        // double-click the screen: open Lagoon Player
        MouseArea {
            x: root.px(220); y: root.py(300); width: root.pz(330); height: root.pz(270)
            acceptedButtons: Qt.LeftButton
            onDoubleClicked: root.openLagoon()
            Accessible.role: Accessible.Button; Accessible.name: "Open Lagoon Player"
        }

        // ---- window keys: faint symbols on the screen itself (make small, open Lagoon, close) ----
        Rectangle {   // a hairline under them, like a section of the display
            x: root.px(596); y: root.py(290); width: root.pz(128); height: Math.max(1, root.pz(1.2))
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 0.5; color: Qt.rgba(0.56, 0.95, 1, 0.28) }
                GradientStop { position: 1; color: "transparent" }
            }
        }
        ScreenKey { x: root.px(598); y: root.py(252); width: root.pz(38); height: root.pz(34); glyph: "min"; tip: "Make small"; onClicked: root.collapsed = true }
        ScreenKey { x: root.px(640); y: root.py(252); width: root.pz(38); height: root.pz(34); glyph: "full"; tip: "Open Lagoon Player"; onClicked: root.openLagoon() }
        ScreenKey { x: root.px(682); y: root.py(252); width: root.pz(38); height: root.pz(34); glyph: "close"; tip: "Close"; onClicked: root.closeRequested() }

        // ---- mute ----
        RoundKey {
            x: root.px(781); y: root.py(518); width: root.pz(58); height: width
            icon: root.muted || root.volume < 1 ? "audio-volume-muted" : "audio-volume-high"
            lit: !root.muted
            tip: root.muted ? "Unmute" : "Mute"
            onClicked: root.toggleMute()
        }

        // ---- volume rocker on the left edge ----
        Rocker { x: root.px(140); y: root.py(578); width: root.pz(30); height: root.pz(105) }

        // ---- seek slider ----
        Item {
            id: seekBox
            x: root.px(192); y: root.py(612); width: root.pz(418); height: root.pz(56)
            readonly property real frac: root.dur > 0 ? Math.max(0, Math.min(1, root.pos / root.dur)) : 0
            Rectangle {   // the groove
                anchors.fill: parent; radius: height / 2
                border.width: 1; border.color: "#7090a8"
                gradient: Gradient { GradientStop { position: 0; color: "#05080c" } GradientStop { position: 1; color: "#26313c" } }
            }
            Rectangle {   // the channel
                x: root.pz(22); width: parent.width - root.pz(44); height: root.pz(10); radius: height / 2
                anchors.verticalCenter: parent.verticalCenter
                color: "#020406"; border.width: 1; border.color: "#3a4b5a"
                Rectangle {
                    width: Math.max(height, parent.width * seekBox.frac); height: parent.height; radius: height / 2
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: root.blue }
                        GradientStop { position: 1; color: root.aqua }
                    }
                }
                Repeater {   // ticks
                    model: 13
                    Rectangle {
                        required property int index
                        x: parent.width * (0.52 + index * 0.04); y: -root.pz(7); width: 1; height: root.pz(5)
                        color: "#5d7387"
                    }
                }
            }
            Rectangle {   // the glass thumb
                x: root.pz(22) + (seekBox.width - root.pz(44)) * seekBox.frac - width / 2
                anchors.verticalCenter: parent.verticalCenter
                width: root.pz(26); height: root.pz(46); radius: width / 2
                border.width: 1; border.color: "#d8f6ff"
                gradient: Gradient {
                    GradientStop { position: 0; color: "#ffffff" }
                    GradientStop { position: 0.45; color: "#9fdcef" }
                    GradientStop { position: 1; color: "#2c6f8a" }
                }
                Rectangle { anchors.centerIn: parent; width: root.pz(6); height: parent.height * 0.5; radius: width / 2; color: root.aqua; opacity: 0.9 }
            }
            MouseArea {
                anchors.fill: parent
                enabled: root.dur > 0
                cursorShape: Qt.PointingHandCursor
                function frac(x) { return Math.max(0, Math.min(1, (x - root.pz(22)) / (seekBox.width - root.pz(44)))) }
                onPressed: (m) => { root.seeking = true; root.pos = frac(m.x) * root.dur }
                onPositionChanged: (m) => { if (pressed) root.pos = frac(m.x) * root.dur }
                onReleased: (m) => { root.seekTo(frac(m.x)); root.seeking = false }
                Accessible.role: Accessible.Slider; Accessible.name: "Position"
            }
        }

        // ---- volume knob ----
        Item {
            id: knob
            readonly property real cx: root.px(713)
            readonly property real cy: root.py(640)
            readonly property real r: root.pz(84)
            x: cx - r; y: cy - r; width: 2 * r; height: 2 * r
            readonly property real angle: -135 + 270 * root.volume / 100     // degrees, 0 = up
            Canvas {
                id: knobArt
                anchors.fill: parent
                anchors.margins: -knob.r * 0.2      // room for the knob's shadow
                property real a: knob.angle
                property bool m: root.muted
                onAChanged: requestPaint()
                onMChanged: requestPaint()
                onWidthChanged: requestPaint()
                onPaint: {
                    var c = getContext("2d"); c.reset()
                    var w = width, h = height, R = w / 2 / 1.2
                    c.translate(w / 2, h / 2)
                    // the well
                    var wg = c.createRadialGradient(0, -R * 0.2, R * 0.2, 0, 0, R)
                    wg.addColorStop(0, "#3c4856"); wg.addColorStop(1, "#05080b")
                    c.fillStyle = wg; c.beginPath(); c.arc(0, 0, R, 0, Math.PI * 2); c.fill()
                    c.strokeStyle = "rgba(170,210,235,0.45)"; c.lineWidth = 1.5; c.stroke()
                    // ridges round the bezel
                    c.strokeStyle = "rgba(150,180,205,0.35)"; c.lineWidth = Math.max(1, R * 0.02)
                    for (var t = 0; t < 60; t++) {
                        var ta = t * Math.PI / 30
                        c.beginPath(); c.moveTo(Math.cos(ta) * R * 0.93, Math.sin(ta) * R * 0.93); c.lineTo(Math.cos(ta) * R * 0.99, Math.sin(ta) * R * 0.99); c.stroke()
                    }
                    // the level ring
                    var start = -Math.PI / 2 - Math.PI * 0.75
                    c.lineCap = "round"
                    c.strokeStyle = "rgba(92,255,154,0.15)"; c.lineWidth = R * 0.07
                    c.beginPath(); c.arc(0, 0, R * 0.86, start, start + Math.PI * 1.5); c.stroke()
                    c.save()
                    c.shadowColor = "#5cff9a"; c.shadowBlur = R * 0.25
                    c.strokeStyle = m ? "rgba(92,255,154,0.25)" : "#5cff9a"
                    c.beginPath(); c.arc(0, 0, R * 0.86, start, start + Math.PI * 1.5 * root.volume / 100); c.stroke()
                    c.restore()
                    // the brushed-metal knob
                    var kr = R * 0.7
                    c.save()
                    c.shadowColor = "rgba(0,0,0,0.8)"; c.shadowBlur = R * 0.15; c.shadowOffsetY = R * 0.05
                    var kg = c.createLinearGradient(-kr, -kr, kr, kr)
                    kg.addColorStop(0, "#d9e1e8"); kg.addColorStop(0.35, "#6c7884"); kg.addColorStop(0.55, "#2a333c"); kg.addColorStop(0.8, "#8592a0"); kg.addColorStop(1, "#c4ced8")
                    c.fillStyle = kg; c.beginPath(); c.arc(0, 0, kr, 0, Math.PI * 2); c.fill()
                    c.restore()
                    c.strokeStyle = "rgba(255,255,255,0.05)"; c.lineWidth = 1
                    for (var i = 1; i < 18; i++) { c.beginPath(); c.arc(0, 0, kr * i / 18, 0, Math.PI * 2); c.stroke() }
                    var sh = c.createRadialGradient(-kr * 0.3, -kr * 0.4, 0, 0, 0, kr)
                    sh.addColorStop(0, "rgba(255,255,255,0.35)"); sh.addColorStop(0.6, "rgba(255,255,255,0)")
                    c.fillStyle = sh; c.beginPath(); c.arc(0, 0, kr, 0, Math.PI * 2); c.fill()
                    // a dark ring where the face meets the bezel
                    c.strokeStyle = "rgba(0,0,0,0.6)"; c.lineWidth = R * 0.04
                    c.beginPath(); c.arc(0, 0, kr + R * 0.02, 0, Math.PI * 2); c.stroke()
                    // the pointer
                    c.rotate(a * Math.PI / 180)
                    c.strokeStyle = "#f2f7fb"; c.lineWidth = R * 0.06; c.lineCap = "round"
                    c.beginPath(); c.moveTo(0, -kr * 0.55); c.lineTo(0, -kr * 0.92); c.stroke()
                }
            }
            MouseArea {
                id: knobArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.SizeVerCursor
                property real startY: 0
                property real startVol: 0
                // drag up / down (or around) to turn
                onPressed: (m) => { startY = m.y; startVol = root.volume }
                onPositionChanged: (m) => { if (pressed) root.setVolume(startVol + (startY - m.y) * 0.6) }
                onDoubleClicked: root.toggleMute()
                Accessible.role: Accessible.Dial; Accessible.name: "Volume " + Math.round(root.volume) + "%"
            }
            PlasmaComponents.ToolTip { text: "Volume " + Math.round(root.volume) + "%"; visible: knobArea.containsMouse || knobArea.pressed }
        }

        // ---- repeat and shuffle ----
        ModeKey {
            x: root.px(798); y: root.py(586); width: root.pz(40); height: width
            icon: root.repeatMode === "one" ? "media-playlist-repeat-song" : "media-playlist-repeat"
            lit: root.repeatMode !== "off"
            tip: root.repeatMode === "off" ? "Repeat: off" : root.repeatMode === "one" ? "Repeat: this song" : "Repeat: all"
            onClicked: root.cycleRepeat()
        }
        ModeKey {
            x: root.px(635); y: root.py(714); width: root.pz(40); height: width
            icon: "media-playlist-shuffle"
            lit: root.shuffle === "on"
            tip: root.shuffle === "on" ? "Shuffle: on" : "Shuffle: off"
            onClicked: root.toggleShuffle()
        }

        // ---- transport: play, stop, previous, next ----
        GelKey { x: root.px(203); y: root.py(690); glyph: root.playing ? "pause" : "play"; tip: root.playing ? "Pause" : "Play"; onClicked: root.toggle() }
        GelKey { x: root.px(311); y: root.py(690); glyph: "stop"; tip: "Stop"; onClicked: root.stop() }
        GelKey { x: root.px(419); y: root.py(690); glyph: "prev"; tip: "Previous"; onClicked: root.prev() }
        GelKey { x: root.px(527); y: root.py(690); glyph: "next"; tip: "Next"; onClicked: root.next() }
    }

    // =================== made small: a little glass pebble ===================
    Item {
        id: pebble
        visible: root.collapsed
        width: Math.min(root.width, 340); height: 84
        anchors.right: parent.right; anchors.bottom: parent.bottom
        Rectangle {
            anchors.fill: parent; radius: height / 2
            border.width: 2; border.color: root.aqua
            gradient: Gradient {
                GradientStop { position: 0; color: "#4a5a6a" }
                GradientStop { position: 0.2; color: "#1b232d" }
                GradientStop { position: 1; color: "#0b1017" }
            }
            Rectangle {
                x: parent.height * 0.4; y: 2; width: parent.width - parent.height * 0.8; height: parent.height * 0.42; radius: height / 2
                gradient: Gradient { GradientStop { position: 0; color: "#40ffffff" } GradientStop { position: 1; color: "#00ffffff" } }
            }
        }
        Row {
            anchors.verticalCenter: parent.verticalCenter
            x: 16; spacing: 10
            GelKey { width: 54; height: 44; glyph: root.playing ? "pause" : "play"; tip: root.playing ? "Pause" : "Play"; onClicked: root.toggle() }
            Column {
                width: pebble.width - 16 - 54 - 10 - 10 - 44 - 18
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                Text { width: parent.width; text: root.titleText; color: root.lcd; elide: Text.ElideRight
                       font.family: "Noto Sans Mono"; font.pixelSize: 15; font.weight: Font.DemiBold }
                Text { width: parent.width; text: root.clock(root.pos) + (root.artist ? "  ·  " + root.artist : ""); color: root.lcdDim; elide: Text.ElideRight
                       font.family: "Noto Sans Mono"; font.pixelSize: 12 }
            }
            GlassKey { width: 44; height: 36; anchors.verticalCenter: parent.verticalCenter; glyph: "full"; tip: "Make big again"; onClicked: root.collapsed = false }
        }
    }

    // =================== pieces ===================
    // seven-segment digits, with the unlit segments faintly showing, like a real LCD
    component SevenSeg: Canvas {
        id: ss
        property string value: "00:00"
        property color on: "#8ff3ff"
        onValueChanged: requestPaint()
        onWidthChanged: requestPaint()
        onPaint: {
            var c = getContext("2d"); c.reset()
            var segs = { "0": "abcdef", "1": "bc", "2": "abged", "3": "abgcd", "4": "fgbc", "5": "afgcd", "6": "afgedc", "7": "abc", "8": "abcdefg", "9": "abcdfg", "-": "g" }
            var h = height, dw = h * 0.52, t = h * 0.12, gap = h * 0.16, colonW = h * 0.22
            var x = 0
            function seg(x0, which, lit) {
                var L = dw - t, Hh = (h - t) / 2
                var pts = {
                    a: [x0 + t / 2, 0, L, true], d: [x0 + t / 2, h - t, L, true], g: [x0 + t / 2, Hh, L, true],
                    f: [x0, t / 2, Hh - t / 2, false], b: [x0 + dw - t, t / 2, Hh - t / 2, false],
                    e: [x0, Hh + t / 2, Hh - t / 2, false], c: [x0 + dw - t, Hh + t / 2, Hh - t / 2, false]
                }[which]
                c.fillStyle = lit ? ss.on : Qt.rgba(ss.on.r, ss.on.g, ss.on.b, 0.08)
                c.beginPath()
                if (pts[3]) {      // horizontal, with pointed ends
                    c.moveTo(pts[0] + t * 0.15, pts[1] + t / 2); c.lineTo(pts[0] + t * 0.6, pts[1]); c.lineTo(pts[0] + pts[2] - t * 0.6, pts[1])
                    c.lineTo(pts[0] + pts[2] - t * 0.15, pts[1] + t / 2); c.lineTo(pts[0] + pts[2] - t * 0.6, pts[1] + t); c.lineTo(pts[0] + t * 0.6, pts[1] + t)
                } else {           // vertical
                    c.moveTo(pts[0] + t / 2, pts[1] + t * 0.15); c.lineTo(pts[0] + t, pts[1] + t * 0.6); c.lineTo(pts[0] + t, pts[1] + pts[2] - t * 0.2)
                    c.lineTo(pts[0] + t / 2, pts[1] + pts[2] + t * 0.3); c.lineTo(pts[0], pts[1] + pts[2] - t * 0.2); c.lineTo(pts[0], pts[1] + t * 0.6)
                }
                c.closePath(); c.fill()
            }
            c.shadowColor = Qt.rgba(ss.on.r, ss.on.g, ss.on.b, 0.6); c.shadowBlur = h * 0.15
            for (var i = 0; i < value.length; i++) {
                var ch = value[i]
                if (ch === ":") {
                    c.fillStyle = ss.on
                    c.fillRect(x + colonW * 0.3, h * 0.28, t * 0.9, t * 0.9); c.fillRect(x + colonW * 0.3, h * 0.66, t * 0.9, t * 0.9)
                    x += colonW; continue
                }
                var on = segs[ch] || ""
                "abcdefg".split("").forEach(function (sname) { seg(x, sname, on.indexOf(sname) >= 0) })
                x += dw + gap
            }
        }
    }

    // a key drawn on the screen: a faint glowing symbol that brightens when pointed at
    component ScreenKey: MouseArea {
        id: sk
        property string glyph: "min"
        property string tip: ""
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Accessible.role: Accessible.Button; Accessible.name: tip
        PlasmaComponents.ToolTip { text: sk.tip; visible: sk.containsMouse }
        Rectangle {   // a soft lit patch of screen behind the symbol on hover
            anchors.fill: parent; radius: height * 0.3
            color: Qt.rgba(0.22, 0.89, 0.84, sk.pressed ? 0.22 : 0.12)
            opacity: sk.containsMouse ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 150 } }
        }
        Canvas {
            anchors.centerIn: parent; width: parent.height * 0.42; height: width
            property string g: sk.glyph
            property bool hov: sk.containsMouse
            onGChanged: requestPaint()
            onHovChanged: requestPaint()
            onPaint: {
                var c = getContext("2d"); c.reset(); var w = width
                c.shadowColor = "#38e3d6"; c.shadowBlur = w * (hov ? 0.6 : 0.3)
                c.strokeStyle = hov ? "#d9fcff" : Qt.rgba(0.56, 0.95, 1, 0.55)
                c.lineWidth = Math.max(1.5, w * 0.13); c.lineCap = "round"; c.beginPath()
                if (g === "min") { c.moveTo(w * 0.1, w * 0.6); c.lineTo(w * 0.9, w * 0.6) }
                else if (g === "close") { c.moveTo(w * 0.15, w * 0.15); c.lineTo(w * 0.85, w * 0.85); c.moveTo(w * 0.85, w * 0.15); c.lineTo(w * 0.15, w * 0.85) }
                else { c.moveTo(w * 0.55, w * 0.1); c.lineTo(w * 0.9, w * 0.1); c.lineTo(w * 0.9, w * 0.45); c.moveTo(w * 0.9, w * 0.1); c.lineTo(w * 0.1, w * 0.9)
                       c.moveTo(w * 0.1, w * 0.55); c.lineTo(w * 0.1, w * 0.9); c.lineTo(w * 0.45, w * 0.9) }
                c.stroke()
            }
        }
    }

    // a glass key (the small pebble's "make big again")
    component GlassKey: MouseArea {
        id: gk
        property string glyph: "min"
        property string tip: ""
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Accessible.role: Accessible.Button; Accessible.name: tip
        PlasmaComponents.ToolTip { text: gk.tip; visible: gk.containsMouse }
        Rectangle {
            anchors.fill: parent; radius: height / 2
            scale: gk.pressed ? 0.96 : 1
            border.width: 0
            gradient: Gradient {   // the brow's own metal, a shade darker
                GradientStop { position: 0; color: gk.pressed ? "#5d6a78" : (gk.containsMouse ? "#a7b5c4" : "#8794a3") }
                GradientStop { position: 1; color: gk.pressed ? "#7c8999" : (gk.containsMouse ? "#7f8d9d" : "#647181") }
            }
            Rectangle {   // a soft highlight on top
                x: parent.width * 0.15; y: 1; width: parent.width * 0.7; height: parent.height * 0.4; radius: height / 2
                gradient: Gradient { GradientStop { position: 0; color: "#40ffffff" } GradientStop { position: 1; color: "#00ffffff" } }
            }
        }
        Canvas {
            anchors.centerIn: parent; width: parent.height * 0.5; height: width
            property string g: gk.glyph
            property bool hov: gk.containsMouse
            onGChanged: requestPaint()
            onHovChanged: requestPaint()
            onPaint: {
                var c = getContext("2d"); c.reset(); var w = width
                if (gk.containsMouse) { c.shadowColor = "#38e3d6"; c.shadowBlur = w * 0.5 }
                c.strokeStyle = gk.containsMouse ? "#0b3a44" : "#2a3440"; c.lineWidth = Math.max(1.5, w * 0.13); c.lineCap = "round"; c.beginPath()
                if (g === "min") { c.moveTo(w * 0.1, w * 0.55); c.lineTo(w * 0.9, w * 0.55) }
                else if (g === "close") { c.moveTo(w * 0.15, w * 0.15); c.lineTo(w * 0.85, w * 0.85); c.moveTo(w * 0.85, w * 0.15); c.lineTo(w * 0.15, w * 0.85) }
                else { c.moveTo(w * 0.55, w * 0.1); c.lineTo(w * 0.9, w * 0.1); c.lineTo(w * 0.9, w * 0.45); c.moveTo(w * 0.9, w * 0.1); c.lineTo(w * 0.1, w * 0.9)
                       c.moveTo(w * 0.1, w * 0.55); c.lineTo(w * 0.1, w * 0.9); c.lineTo(w * 0.45, w * 0.9) }
                c.stroke()
            }
        }
    }

    // a big rounded gel key (play, stop, previous, next)
    component GelKey: MouseArea {
        id: gel
        property string glyph: "play"
        property string tip: ""
        readonly property bool hot: glyph === "pause"
        width: root.pz(96); height: root.pz(78)
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Accessible.role: Accessible.Button; Accessible.name: tip
        PlasmaComponents.ToolTip { text: gel.tip; visible: gel.containsMouse }
        Rectangle {   // the socket it sits in
            anchors.fill: parent; anchors.margins: -Math.max(2, gel.height * 0.05)
            radius: height * 0.32
            color: "#05080c"; border.width: 1; border.color: "#2f3d4a"
        }
        Rectangle {   // a glow while hovered, or while playing (the pause key)
            anchors.fill: parent; anchors.margins: -Math.max(3, gel.height * 0.07)
            radius: height * 0.33
            color: "transparent"; border.width: 2; border.color: "#38e3d6"
            opacity: gel.containsMouse ? 0.7 : (gel.hot ? 0.45 : 0)
            Behavior on opacity { NumberAnimation { duration: 200 } }
        }
        Rectangle {
            anchors.fill: parent; radius: height * 0.3
            scale: gel.pressed ? 0.95 : 1
            border.width: 1; border.color: gel.containsMouse ? "#bff6ff" : "#6f8496"
            gradient: Gradient {
                GradientStop { position: 0; color: "#6f7d8b" }
                GradientStop { position: 0.45; color: "#2b3540" }
                GradientStop { position: 0.55; color: "#151b22" }
                GradientStop { position: 1; color: "#2a3540" }
            }
            Rectangle {
                x: parent.width * 0.1; y: 2; width: parent.width * 0.8; height: parent.height * 0.4; radius: height / 2
                gradient: Gradient { GradientStop { position: 0; color: "#50ffffff" } GradientStop { position: 1; color: "#00ffffff" } }
            }
            Rectangle {   // a faint reflected light along the bottom edge
                anchors.bottom: parent.bottom; anchors.bottomMargin: 2
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width * 0.6; height: Math.max(1, parent.height * 0.04); radius: height / 2
                color: "#38e3d6"; opacity: 0.35
            }
        }
        Canvas {
            anchors.centerIn: parent; width: parent.height * 0.4; height: width
            property string g: gel.glyph
            onGChanged: requestPaint()
            onPaint: {
                var c = getContext("2d"); c.reset(); var w = width
                c.shadowColor = "#38e3d6"; c.shadowBlur = w * 0.35
                var gr = c.createLinearGradient(0, 0, 0, w); gr.addColorStop(0, "#c9fbff"); gr.addColorStop(1, "#38c8e6")
                c.fillStyle = gr; c.beginPath()
                if (g === "play") { c.moveTo(w * 0.12, 0); c.lineTo(w, w / 2); c.lineTo(w * 0.12, w); c.closePath(); c.fill() }
                else if (g === "pause") { c.fillRect(w * 0.1, 0, w * 0.3, w); c.fillRect(w * 0.6, 0, w * 0.3, w) }
                else if (g === "stop") { c.fillRect(w * 0.08, w * 0.08, w * 0.84, w * 0.84) }
                else if (g === "prev") { c.fillRect(0, 0, w * 0.2, w); c.moveTo(w, 0); c.lineTo(w * 0.25, w / 2); c.lineTo(w, w); c.closePath(); c.fill() }
                else if (g === "next") { c.moveTo(0, 0); c.lineTo(w * 0.75, w / 2); c.lineTo(0, w); c.closePath(); c.fill(); c.fillRect(w * 0.8, 0, w * 0.2, w) }
            }
        }
    }

    // round glass key with an icon (mute)
    component RoundKey: MouseArea {
        id: rk
        property string icon: ""
        property bool lit: true
        property string tip: ""
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Accessible.role: Accessible.Button; Accessible.name: tip
        PlasmaComponents.ToolTip { text: rk.tip; visible: rk.containsMouse }
        Rectangle {
            anchors.fill: parent; radius: width / 2
            scale: rk.pressed ? 0.93 : 1
            border.width: 2; border.color: rk.containsMouse ? "#9fe6ff" : (rk.lit ? "#3f86c8" : "#4a5866")
            gradient: Gradient {
                GradientStop { position: 0; color: "#4b5a69" }
                GradientStop { position: 0.45; color: "#1a222b" }
                GradientStop { position: 1; color: "#06090d" }
            }
            Rectangle {
                x: parent.width * 0.2; y: parent.height * 0.06; width: parent.width * 0.6; height: parent.height * 0.36; radius: height / 2
                gradient: Gradient { GradientStop { position: 0; color: "#55ffffff" } GradientStop { position: 1; color: "#00ffffff" } }
            }
        }
        Kirigami.Icon {
            anchors.centerIn: parent; width: parent.width * 0.46; height: width
            source: rk.icon; isMask: true; color: rk.lit ? "#8fd8ff" : "#6c7a86"
        }
    }

    // small mode toggle (repeat, shuffle): glows when on
    component ModeKey: MouseArea {
        id: mk
        property string icon: ""
        property bool lit: false
        property string tip: ""
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Accessible.role: Accessible.CheckBox; Accessible.name: tip; Accessible.checked: lit
        PlasmaComponents.ToolTip { text: mk.tip; visible: mk.containsMouse }
        Rectangle {
            anchors.fill: parent; radius: width / 2
            color: mk.lit ? Qt.rgba(0.22, 0.89, 0.84, 0.18) : (mk.containsMouse ? "#22ffffff" : "transparent")
        }
        Kirigami.Icon {
            anchors.centerIn: parent; width: parent.width * 0.7; height: width
            source: mk.icon; isMask: true
            color: mk.lit ? root.aqua : "#8193a3"
        }
    }

    // the two-way rocker on the left edge: louder / quieter
    component Rocker: Item {
        id: rock
        Rectangle {
            anchors.fill: parent; radius: width / 2
            border.width: 1; border.color: "#a8bccb"
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "#5c6a78" }
                GradientStop { position: 0.5; color: "#c9d4de" }
                GradientStop { position: 1; color: "#3f4b57" }
            }
        }
        Rectangle { anchors.centerIn: parent; width: parent.width * 0.7; height: 2; color: "#27313b" }
        MouseArea {
            width: parent.width; height: parent.height / 2
            cursorShape: Qt.PointingHandCursor
            onClicked: root.setVolume(root.volume + 5)
            Accessible.role: Accessible.Button; Accessible.name: "Louder"
        }
        MouseArea {
            y: parent.height / 2; width: parent.width; height: parent.height / 2
            cursorShape: Qt.PointingHandCursor
            onClicked: root.setVolume(root.volume - 5)
            Accessible.role: Accessible.Button; Accessible.name: "Quieter"
        }
    }
}
