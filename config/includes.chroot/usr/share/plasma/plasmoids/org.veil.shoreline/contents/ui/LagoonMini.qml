// LagoonMini: Lagoon Player's slim player bar: the album art, a scrolling title on an
// LCD strip, a seek bar and play controls. It's the player inside Lagoon's own window
// and in Shoreline. Talks straight to Lagoon's engine (lagoon-engine).
// (The desktop widget is the capsule skin: LagoonCapsule.qml.)
//
// This is the one copy; hook 0480 copies it into Lagoon and Shoreline when the ISO is built.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

Item {
    id: mini

    property bool compact: false          // Shoreline: no volume slider, a little shorter
    property bool active: visible         // only ask the engine while showing
    property bool heartbeat: true         // tells Lagoon a mini player is showing (not inside Lagoon itself)
    // inside Lagoon, its own play / next / previous are used, so radio and its lists behave
    property var toggleAction: null
    property var nextAction: null
    property var prevAction: null
    property bool followPrefsTheme: true  // false: the host sets themeIndex
    implicitWidth: compact ? 300 : 400
    implicitHeight: compact ? 84 : 104

    // ---- state from the engine ----
    property real pos: 0
    property real dur: 0
    property bool paused: true
    property bool idle: true
    property real volume: 70
    property string title: ""
    property string artist: ""
    property string path: ""
    property string art: ""
    property int kbps: 0
    property int themeIndex: 0
    readonly property bool playing: !idle && !paused
    readonly property var themes: [["#8fbbe8", "#4a90d9"], ["#7fe9ff", "#20a4c4"], ["#5cffb0", "#22aa74"],
                                   ["#c9a2ff", "#8660d6"], ["#ffb36b", "#d67430"], ["#ff96b6", "#ce527c"]]
    readonly property color glow: themes[themeIndex][0]
    readonly property color deep: themes[themeIndex][1]
    readonly property bool abyss: Kirigami.Theme.backgroundColor.hslLightness < 0.06
    function tone(g, a) { return abyss ? a : g }

    // ---- engine plumbing ----
    property int seq: 0
    property var callbacks: ({})
    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            var cb = mini.callbacks[source]
            delete mini.callbacks[source]
            disconnectSource(source)
            if (cb) cb(data["stdout"] || "")
        }
    }
    function run(cmd, cb) {
        seq += 1
        var src = cmd + " #m" + seq
        if (cb) callbacks[src] = cb
        exec.connectSource(src)
    }
    function q(v) { return "'" + String(v).replace(/'/g, "'\\''") + "'" }
    function fmt(s) {
        if (!(s > 0)) return "0:00"
        s = Math.floor(s); var m = Math.floor(s / 60); var r = s % 60
        return m + ":" + (r < 10 ? "0" : "") + r
    }

    function poll() {
        run("lagoon-engine status", function (out) {
            out.split("\n").forEach(function (l) {
                if (!l.trim().length) return
                var j; try { j = JSON.parse(l) } catch (e) { return }
                var d = j.data
                switch (j.request_id) {
                case 1: mini.pos = d || 0; break
                case 2: mini.dur = d || 0; break
                case 3: mini.paused = d === true; break
                case 4: mini.title = d || ""; break
                case 5:
                    var m = d || {}
                    var get = function (k) { return m[k] || m[k.toUpperCase()] || m[k.charAt(0).toUpperCase() + k.slice(1)] || "" }
                    mini.artist = get("artist") || get("icy-name")
                    if (get("title")) mini.title = get("title")
                    break
                case 6:
                    var p = d || ""
                    if (p !== mini.path) {
                        mini.path = p; mini.art = ""
                        if (p && p.indexOf("://") < 0) run("lagoon-engine art " + q(p), function (o) { mini.art = o.trim() })
                    }
                    break
                case 7: if (typeof d === "number") mini.volume = d; break
                case 8: mini.kbps = d ? Math.round(d / 1000) : 0; break
                case 9: mini.idle = d === true; break
                }
            })
        })
    }
    Timer { interval: 900; repeat: true; running: mini.active; triggeredOnStart: true; onTriggered: mini.poll() }
    // tell Lagoon a mini player is showing, so closing the big window doesn't stop the music
    Timer { interval: 5000; repeat: true; running: mini.active && mini.heartbeat; triggeredOnStart: true; onTriggered: mini.run("lagoon-engine mini-alive") }
    Component.onCompleted: if (followPrefsTheme) run("lagoon-engine prefs", function (out) {
        var m = out.match(/^theme=(\d+)/m)
        if (m) mini.themeIndex = Math.max(0, Math.min(themes.length - 1, parseInt(m[1])))
    })

    function toggle() { if (toggleAction) toggleAction(); else run("lagoon-engine toggle"); paused = !paused; refresh.restart() }
    function next() { if (nextAction) nextAction(); else run("lagoon-engine next"); refresh.restart() }
    function prev() { if (prevAction) prevAction(); else run("lagoon-engine prev"); refresh.restart() }
    function seekTo(f) { if (dur > 0) { pos = f * dur; run("lagoon-engine send " + q(JSON.stringify({ command: ["seek", f * dur, "absolute"] }))) } }
    function setVolume(v) {
        volume = Math.round(Math.max(0, Math.min(100, v)))
        run("lagoon-engine send " + q(JSON.stringify({ command: ["set_property", "volume", volume] })))
        volSave.restart()
    }
    function openLagoon() { run("sh -c " + q("pgrep -u $(id -u) -f 'plasmawindowed org.veil.lagoon' >/dev/null || setsid lagoon-player >/dev/null 2>&1 &")) }
    Timer { id: refresh; interval: 250; onTriggered: mini.poll() }
    Timer { id: volSave; interval: 600; onTriggered: mini.run("lagoon-engine set-pref volume " + Math.round(mini.volume)) }

    readonly property string line: lcdText(idle, title, artist)
    function lcdText(isIdle, t, a) {
        if (isIdle) return t ? "STOPPED · " + t : "LAGOON PLAYER · PRESS PLAY"
        return a ? t + " — " + a : t
    }

    // ---- look ----
    Rectangle {
        id: shell
        anchors.fill: parent
        radius: 14
        border.width: 1
        border.color: "#80c8d2dc"
        gradient: Gradient {
            GradientStop { position: 0.0; color: mini.tone("#46515e", "#141517") }
            GradientStop { position: 0.08; color: mini.tone("#2a333e", "#0c0d0e") }
            GradientStop { position: 1.0; color: mini.tone("#131920", "#050607") }
        }
        // the gloss
        Rectangle {
            x: 1; y: 1; width: parent.width - 2; height: parent.height * 0.42; radius: parent.radius - 1
            gradient: Gradient { GradientStop { position: 0; color: "#38ffffff" } GradientStop { position: 1; color: "#00ffffff" } }
        }
        // a soft glow of the theme colour along the bottom edge while playing
        Rectangle {
            anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width * 0.7; height: 2; radius: 1
            color: mini.glow; opacity: mini.playing ? 0.8 : 0.15
            Behavior on opacity { NumberAnimation { duration: 400 } }
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: mini.compact ? 9 : 11
        spacing: mini.compact ? 9 : 11

        // album art (click: open Lagoon)
        Item {
            Layout.preferredWidth: mini.height - (mini.compact ? 18 : 22)
            Layout.preferredHeight: Layout.preferredWidth
            Rectangle {
                anchors.fill: parent; radius: 9
                color: "#0c1118"; border.width: 1; border.color: "#90c8d2dc"
                clip: true
                Image {
                    anchors.fill: parent; anchors.margins: 1
                    source: mini.art ? "file://" + mini.art : ""
                    fillMode: Image.PreserveAspectCrop
                    visible: status === Image.Ready
                    asynchronous: true
                }
                Kirigami.Icon {
                    anchors.centerIn: parent
                    width: parent.width * 0.55; height: width
                    source: "multimedia-audio-player"
                    visible: !mini.art
                }
                Rectangle {
                    x: 1; y: 1; width: parent.width - 2; height: parent.height * 0.45; radius: 8
                    gradient: Gradient { GradientStop { position: 0; color: "#40ffffff" } GradientStop { position: 1; color: "#00ffffff" } }
                }
            }
            MouseArea {
                id: artArea
                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                hoverEnabled: true
                onClicked: mini.openLagoon()
                Accessible.role: Accessible.Button; Accessible.name: "Open Lagoon Player"
                PlasmaComponents.ToolTip { text: "Open Lagoon Player"; visible: artArea.containsMouse }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: mini.compact ? 4 : 6

            // the LCD strip, with the title scrolling when it doesn't fit
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: mini.compact ? 26 : 30
                radius: 6
                border.width: 1; border.color: "#60000000"
                gradient: Gradient {
                    GradientStop { position: 0; color: "#061016" }
                    GradientStop { position: 1; color: "#0b1d26" }
                }
                Item {
                    id: lcd
                    anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                    clip: true
                    Text {
                        id: marquee
                        anchors.verticalCenter: parent.verticalCenter
                        text: mini.line
                        color: mini.glow
                        font.family: "Monospace"; font.pixelSize: mini.compact ? 12 : 13; font.bold: true
                        readonly property bool scrolls: implicitWidth > lcd.width
                        x: 0
                        onTextChanged: x = 0
                        NumberAnimation on x {
                            running: marquee.scrolls && mini.active
                            from: 0; to: -(marquee.implicitWidth + 40)
                            duration: Math.max(4000, (marquee.implicitWidth + 40) * 28)
                            loops: Animation.Infinite
                        }
                    }
                    Text {   // the second copy that follows the first round
                        visible: marquee.scrolls
                        anchors.verticalCenter: parent.verticalCenter
                        x: marquee.x + marquee.implicitWidth + 40
                        text: marquee.text; color: marquee.color; font: marquee.font
                    }
                }
            }

            // seek bar with times
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                PlasmaComponents.Label { text: mini.fmt(mini.pos); color: "#a3b1c0"; font.pixelSize: 10; font.family: "Monospace" }
                Item {
                    id: seekBar
                    Layout.fillWidth: true; Layout.preferredHeight: 14
                    readonly property real frac: mini.dur > 0 ? Math.max(0, Math.min(1, mini.pos / mini.dur)) : 0
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width; height: 5; radius: 2.5
                        color: "#99000000"; border.width: 1; border.color: "#30c8d2dc"
                        Rectangle {
                            width: parent.width * seekBar.frac; height: parent.height; radius: 2.5
                            gradient: Gradient { orientation: Gradient.Horizontal
                                GradientStop { position: 0; color: mini.deep } GradientStop { position: 1; color: mini.glow } }
                        }
                    }
                    MouseArea {
                        anchors.fill: parent; anchors.margins: -4
                        enabled: mini.dur > 0
                        cursorShape: Qt.PointingHandCursor
                        onClicked: (m) => mini.seekTo(Math.max(0, Math.min(1, (m.x - 4) / seekBar.width)))
                    }
                }
                PlasmaComponents.Label { text: mini.fmt(mini.dur); color: "#a3b1c0"; font.pixelSize: 10; font.family: "Monospace" }
            }

            // volume (desktop widget only)
            RowLayout {
                visible: !mini.compact
                Layout.fillWidth: true
                spacing: 6
                Kirigami.Icon { source: mini.volume < 1 ? "audio-volume-muted" : mini.volume < 50 ? "audio-volume-low" : "audio-volume-high"
                                Layout.preferredWidth: 14; Layout.preferredHeight: 14 }
                Item {
                    id: volBar
                    Layout.fillWidth: true; Layout.preferredHeight: 12
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width; height: 4; radius: 2; color: "#99000000"
                        Rectangle { width: parent.width * mini.volume / 100; height: parent.height; radius: 2; color: "#c3ccd6" }
                    }
                    MouseArea {
                        anchors.fill: parent; anchors.margins: -4
                        cursorShape: Qt.PointingHandCursor
                        function at(x) { return Math.max(0, Math.min(100, (x - 4) / volBar.width * 100)) }
                        onPressed: (m) => mini.setVolume(at(m.x))
                        onPositionChanged: (m) => { if (pressed) mini.setVolume(at(m.x)) }
                    }
                }
            }
        }

        // the buttons
        RowLayout {
            spacing: mini.compact ? 3 : 5
            MiniBtn { kind: "prev"; size: mini.compact ? 28 : 32; tip: "Previous"; onClicked: mini.prev() }
            MiniBtn { kind: mini.playing ? "pause" : "play"; hot: true; size: mini.compact ? 38 : 44; tip: mini.playing ? "Pause" : "Play"; onClicked: mini.toggle() }
            MiniBtn { kind: "next"; size: mini.compact ? 28 : 32; tip: "Next"; onClicked: mini.next() }
        }
    }

    // scroll anywhere over the player to change the volume
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: (w) => mini.setVolume(mini.volume + (w.angleDelta.y > 0 ? 5 : -5))
    }

    component MiniBtn: MouseArea {
        id: b
        property string kind: "play"
        property bool hot: false
        property int size: 32
        property string tip: ""
        implicitWidth: size; implicitHeight: size
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Accessible.role: Accessible.Button
        Accessible.name: tip
        PlasmaComponents.ToolTip { text: b.tip; visible: b.containsMouse && b.tip.length > 0 }
        Rectangle {
            anchors.fill: parent; radius: width / 2
            scale: b.pressed ? 0.92 : 1
            border.width: 1; border.color: b.hot ? "#e6f6ff" : "#a0c8d2dc"
            gradient: Gradient {
                GradientStop { position: 0.0; color: b.hot ? "#ffffff" : (b.containsMouse ? "#c3ccd6" : "#a9b4c1") }
                GradientStop { position: 0.42; color: b.hot ? mini.glow : mini.tone("#46515e", "#141517") }
                GradientStop { position: 1.0; color: b.hot ? Qt.darker(mini.deep, 1.6) : mini.tone("#12171e", "#050607") }
            }
            Rectangle { x: parent.width * 0.2; y: parent.height * 0.08; width: parent.width * 0.6; height: parent.height * 0.36
                        radius: height / 2; color: "white"; opacity: 0.3 }
            Canvas {
                anchors.centerIn: parent
                width: parent.width * 0.38; height: width
                property string k: b.kind
                onKChanged: requestPaint()
                onPaint: {
                    var c = getContext("2d"); var w = width, hh = height
                    c.reset(); c.fillStyle = b.hot ? "#0e141b" : "#e8edf2"; c.beginPath()
                    if (k === "play") { c.moveTo(w * 0.18, 0); c.lineTo(w, hh / 2); c.lineTo(w * 0.18, hh); c.closePath(); c.fill() }
                    else if (k === "pause") { c.fillRect(w * 0.12, 0, w * 0.28, hh); c.fillRect(w * 0.6, 0, w * 0.28, hh) }
                    else if (k === "next") { c.moveTo(0, 0); c.lineTo(w * 0.7, hh / 2); c.lineTo(0, hh); c.closePath(); c.fill(); c.fillRect(w * 0.76, 0, w * 0.2, hh) }
                    else if (k === "prev") { c.moveTo(w, 0); c.lineTo(w * 0.3, hh / 2); c.lineTo(w, hh); c.closePath(); c.fill(); c.fillRect(w * 0.04, 0, w * 0.2, hh) }
                }
            }
        }
    }
}
