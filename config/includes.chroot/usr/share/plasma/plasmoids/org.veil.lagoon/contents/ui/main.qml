// Lagoon Player: Undertow music player.
// Library window + the graphite capsule player (from the mockup) + working 10-band equaliser.
// Sound comes from mpv, driven by the lagoon-engine helper.
// Opened in its own window by `lagoon-player` (plasmawindowed org.veil.lagoon).
import QtQuick
import QtQuick.Layouts
import QtQuick.Dialogs
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: root

    // Graphite or Abyss? Abyss is the theme with a true black background; this follows it live.
    readonly property bool abyss: Kirigami.Theme.backgroundColor.hslLightness < 0.06
    function tone(g, a) { return abyss ? a : g }
    preferredRepresentation: fullRepresentation
    Plasmoid.icon: "multimedia-audio-player"

    // ---------------- state ----------------
    property var tracks: []          // [{path,title,artist,album,secs,kbps}]
    property var ratings: ({})       // path -> stars
    property var queue: []           // what "next" walks through
    property int qIndex: -1
    property string nowPath: ""
    property bool radioMode: false
    property bool userStopped: false
    property bool wasPlaying: false
    property string art: ""

    property real pos: 0
    property real dur: 0
    property bool paused: true
    property bool idle: true
    property real volume: 70
    property string mTitle: ""
    property string mArtist: ""
    property string mAlbum: ""
    property int kbps: 0

    property int tab: 1              // 0 now playing, 1 library, 2 radio, 3 devices
    property string listView: "all"  // all | favorites | artists | albums
    property string query: ""
    property bool mini: false
    property int drawer: 0           // 0 equaliser, 1 colour themes
    property var radio: []
    property var devices: []
    property string folder: ""

    property bool eqOn: true
    property var gains: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    property string preset: "Flat"
    readonly property var bandLabels: ["32", "64", "125", "250", "500", "1K", "2K", "4K", "8K", "16K"]
    readonly property var presets: ({
        "Flat":        [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
        "Night Drive": [5, 6, 3, 0, -1, 0, 1, 3, 4, 3],
        "Bass Boost":  [8, 7, 5, 2, 0, 0, 0, 0, 0, 0],
        "Vocal":       [-2, -2, -1, 1, 4, 5, 4, 2, 0, -1],
        "Treble":      [0, 0, 0, 0, 0, 1, 3, 5, 7, 8],
        "Lagoon":      [3, 4, 2, 0, -2, -1, 1, 3, 5, 6]
    })

    property int themeIndex: 0
    readonly property var themes: [
        { name: "Steel",    light: "#8fbbe8", deep: "#4a90d9" },
        { name: "Lagoon",   light: "#7fe9ff", deep: "#20a4c4" },
        { name: "Aurora",   light: "#5cffb0", deep: "#22aa74" },
        { name: "Amethyst", light: "#c9a2ff", deep: "#8660d6" },
        { name: "Ember",    light: "#ffb36b", deep: "#d67430" },
        { name: "Rose",     light: "#ff96b6", deep: "#ce527c" }
    ]
    readonly property color glow: themes[themeIndex].light
    readonly property color deep: themes[themeIndex].deep
    readonly property color text1: "#e8edf2"
    readonly property color text2: "#a3b1c0"

    readonly property bool playing: !idle && !paused
    property var bars: [6, 10, 14, 9, 18, 22, 15, 11, 20, 24, 16, 12, 8, 6]
    Timer { interval: 140; repeat: true; running: root.playing
        onTriggered: { var b = []; var t = Date.now() / 300
            for (var i = 0; i < 14; i++) b.push(6 + Math.round(Math.abs(Math.sin(t * (0.7 + i * 0.13) + i * 1.7)) * (14 + Math.random() * 10)))
            root.bars = b } }
    readonly property string formatLine: {
        if (idle) return "READY"
        if (radioMode) return "RADIO" + (kbps ? " " + kbps + "KBPS" : "") + " LIVE"
        var ext = (nowPath.split(".").pop() || "").toUpperCase()
        if (ext.length > 4) ext = ""
        return (ext ? ext + " " : "") + (kbps ? kbps + "KBPS " : "") + "STEREO" + (eqOn ? " EQ" : "")
    }

    // What the library table shows
    readonly property var shown: {
        var list = tracks.slice()
        if (listView === "favorites") list = list.filter(t => (ratings[t.path] || 0) >= 4)
        var qq = query.trim().toLowerCase()
        if (qq.length) list = list.filter(t => (t.title + " " + t.artist + " " + t.album).toLowerCase().indexOf(qq) >= 0)
        if (listView === "artists") list.sort((a, b) => (a.artist + a.album + a.title).localeCompare(b.artist + b.album + b.title))
        if (listView === "albums") list.sort((a, b) => (a.album + a.title).localeCompare(b.album + b.title))
        return list
    }

    // ---------------- engine plumbing ----------------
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
            if (cb) cb(data["stdout"] || "", data["stderr"] || "")
        }
    }
    function run(cmd, cb) {
        seq += 1
        var src = cmd + " #" + seq
        if (cb) callbacks[src] = cb
        exec.connectSource(src)
    }
    function q(v) { return "'" + String(v).replace(/'/g, "'\\''") + "'" }
    function mpv(cmdArray) { run("lagoon-engine send " + q(JSON.stringify({ command: cmdArray }))) }
    function fmt(s) {
        if (!(s > 0)) return "0:00"
        s = Math.floor(s); var m = Math.floor(s / 60); var r = s % 60
        return m + ":" + (r < 10 ? "0" : "") + r
    }

    function loadLibrary() {
        run("lagoon-engine scan " + (folder.length ? q(folder) : ""), function (out) {
            var list = []
            out.split("\n").forEach(function (l) {
                var f = l.split("\t")
                if (f.length >= 2 && f[0]) list.push({ path: f[0], title: f[1] || "", artist: f[2] || "", album: f[3] || "",
                                                       secs: parseInt(f[4]) || 0, kbps: parseInt(f[5]) || 0 })
            })
            root.tracks = list
        })
        run("lagoon-engine ratings", function (out) {
            var m = {}
            out.split("\n").forEach(function (l) { var f = l.split("\t"); if (f.length === 2) m[f[0]] = parseInt(f[1]) || 0 })
            root.ratings = m
        })
    }

    function loadPrefs() {
        run("lagoon-engine prefs", function (out) {
            var p = {}
            out.split("\n").forEach(function (l) { var i = l.indexOf("="); if (i > 0) p[l.slice(0, i)] = l.slice(i + 1) })
            if (p.theme !== undefined) root.themeIndex = Math.max(0, Math.min(root.themes.length - 1, parseInt(p.theme) || 0))
            if (p.mode !== undefined) root.mini = p.mode === "mini"
            if (p.eq !== undefined) root.eqOn = p.eq !== "off"
            if (p.preset !== undefined) root.preset = p.preset
            if (p.gains !== undefined) {
                var g = p.gains.split(" ").map(x => parseFloat(x) || 0)
                if (g.length === 10) root.gains = g
            }
            if (p.folder !== undefined) root.folder = p.folder
            root.loadLibrary()
        })
        run("lagoon-engine radio", function (out) {
            var r = []
            out.split("\n").forEach(function (l) { var f = l.split("\t"); if (f.length === 3) r.push({ name: f[0], desc: f[1], url: f[2] }) })
            root.radio = r
        })
    }

    function refreshDevices() {
        run("lagoon-engine devices", function (out) {
            var d = []
            out.split("\n").forEach(function (l) { var f = l.split("\t"); if (f.length === 2) d.push({ name: f[0], path: f[1] }) })
            root.devices = d
        })
    }

    function poll() {
        run("lagoon-engine status", function (out) {
            out.split("\n").forEach(function (l) {
                if (!l.trim().length) return
                var j; try { j = JSON.parse(l) } catch (e) { return }
                var d = j.data
                switch (j.request_id) {
                case 1: root.pos = d || 0; break
                case 2: root.dur = d || 0; break
                case 3: root.paused = d === true; break
                case 4: root.mTitle = d || ""; break
                case 5:
                    var m = d || {}
                    var get = function (k) { return m[k] || m[k.toUpperCase()] || m[k.charAt(0).toUpperCase() + k.slice(1)] || "" }
                    root.mArtist = get("artist"); root.mAlbum = get("album")
                    if (get("title")) root.mTitle = get("title")
                    break
                case 6:
                    if (d && d !== root.nowPath) { root.nowPath = d; root.loadArt(d) }
                    break
                case 7: if (typeof d === "number") root.volume = d; break
                case 8: root.kbps = d ? Math.round(d / 1000) : 0; break
                case 9: root.idle = d === true; break
                }
            })
            // Auto-advance when a song finishes
            if (root.idle && root.wasPlaying && !root.userStopped && !root.radioMode) root.next()
            root.wasPlaying = !root.idle
        })
    }

    function loadArt(path) {
        if (path.indexOf("://") > 0) { root.art = ""; return }
        run("lagoon-engine art " + q(path), function (out) { root.art = out.trim() })
    }

    function playQueue(list, i) {
        if (!list.length) return
        root.queue = list
        root.qIndex = (i + list.length) % list.length
        root.radioMode = false
        root.userStopped = false
        root.wasPlaying = false
        var t = list[root.qIndex]
        root.mTitle = t.title; root.mArtist = t.artist; root.mAlbum = t.album
        run("lagoon-engine play " + q(t.path))
    }
    function playRadio(st) {
        root.radioMode = true; root.userStopped = false
        root.mTitle = st.name; root.mArtist = "Internet radio · SomaFM"; root.mAlbum = ""
        root.art = ""
        run("lagoon-engine play " + q(st.url))
    }
    function next() { if (queue.length) playQueue(queue, qIndex + 1) }
    function prev() { if (pos > 4) mpv(["seek", 0, "absolute"]); else if (queue.length) playQueue(queue, qIndex - 1) }
    function toggle() {
        if (idle) { playQueue(shown.length ? shown : tracks, 0); return }
        mpv(["cycle", "pause"]); paused = !paused
    }
    function stop() { userStopped = true; mpv(["stop"]) }
    function seekTo(frac) { if (dur > 0) { mpv(["seek", frac * dur, "absolute"]); pos = frac * dur } }
    function setVolume(v) { volume = Math.round(Math.max(0, Math.min(100, v))); mpv(["set_property", "volume", volume]); volSave.restart() }
    function rate(path, stars) {
        var r = Object.assign({}, ratings); r[path] = stars; ratings = r
        run("lagoon-engine rate " + q(path) + " " + stars)
    }
    function applyEq() {
        if (eqOn) run("lagoon-engine eq on " + gains.map(g => Math.round(g)).join(" "))
        else run("lagoon-engine eq off")
        run("lagoon-engine set-pref preset " + q(preset))
    }
    function choosePreset(name) { preset = name; gains = presets[name].slice(); applyEq() }
    function setTheme(i) { themeIndex = i; run("lagoon-engine set-pref theme " + i) }
    function setMini(m) { mini = m; run("lagoon-engine set-pref mode " + (m ? "mini" : "library")) }
    function setFolder(p) { folder = p; run("lagoon-engine set-pref folder " + q(p)); loadLibrary(); tab = 1 }

    Timer { id: volSave; interval: 600; onTriggered: root.run("lagoon-engine set-pref volume " + Math.round(root.volume)) }
    Timer { id: eqApply; interval: 250; onTriggered: root.applyEq() }
    Timer { interval: 700; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.poll() }

    Component.onCompleted: { run("lagoon-engine start"); loadPrefs(); refreshDevices() }

    FolderDialog {
        id: folderDialog
        title: "Choose a music folder"
        onAccepted: root.setFolder(decodeURIComponent(String(selectedFolder).replace(/^file:\/\//, "")))
    }

    // ---------------- reusable pieces ----------------
    component Glass: Rectangle {
        radius: 10
        border.width: 1
        border.color: "#66c8d2dc"
        gradient: Gradient {
            GradientStop { position: 0.0; color: root.tone("#3a4552", "#101214") }
            GradientStop { position: 0.06; color: root.tone("#252d37", "#0b0c0d") }
            GradientStop { position: 1.0; color: root.tone("#141a21", "#060708") }
        }
        Rectangle {
            x: 1; y: 1; width: parent.width - 2; height: Math.min(34, parent.height / 3); radius: parent.radius - 1
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#2effffff" }
                GradientStop { position: 1.0; color: "#00ffffff" }
            }
        }
    }

    component TabPill: MouseArea {
        id: tp
        property string label
        property bool on: false
        implicitWidth: lbl.implicitWidth + 30
        implicitHeight: 30
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Accessible.role: Accessible.PageTab
        Accessible.name: label
        Rectangle {
            anchors.fill: parent
            anchors.bottomMargin: -4
            radius: 7
            border.width: 1; border.color: tp.on ? "#80c8d2dc" : "#40c8d2dc"
            gradient: Gradient {
                GradientStop { position: 0.0; color: tp.on ? "#8d98a6" : (tp.containsMouse ? root.tone("#3a4552", "#101214") : root.tone("#2c343e", "#0c0e0f")) }
                GradientStop { position: 0.5; color: tp.on ? root.tone("#566270", "#181a1c") : root.tone("#232b35", "#0a0b0d") }
                GradientStop { position: 0.52; color: tp.on ? root.tone("#2c343e", "#0c0e0f") : root.tone("#1b222b", "#08090a") }
                GradientStop { position: 1.0; color: tp.on ? root.tone("#3f4955", "#121315") : root.tone("#1b222b", "#08090a") }
            }
        }
        PlasmaComponents.Label { id: lbl; anchors.centerIn: parent; text: tp.label; color: "white"; font.weight: tp.on ? Font.DemiBold : Font.Normal }
    }

    component RoundBtn: MouseArea {
        id: rb
        property string kind: "play"
        property bool hot: false
        property string tip: ""
        implicitWidth: 40; implicitHeight: 40
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Accessible.role: Accessible.Button
        Accessible.name: tip
        PlasmaComponents.ToolTip { text: rb.tip; visible: rb.containsMouse && rb.tip.length > 0 }
        Rectangle {
            anchors.fill: parent; radius: width / 2
            scale: rb.pressed ? 0.93 : 1
            border.width: 1; border.color: rb.hot ? "#e6f6ff" : "#a0c8d2dc"
            gradient: Gradient {
                GradientStop { position: 0.0; color: rb.hot ? "#ffffff" : (rb.containsMouse ? "#c3ccd6" : "#a9b4c1") }
                GradientStop { position: 0.4; color: rb.hot ? root.glow : root.tone("#46515e", "#141517") }
                GradientStop { position: 1.0; color: rb.hot ? Qt.darker(root.deep, 1.6) : root.tone("#12171e", "#050607") }
            }
            Rectangle { x: parent.width * 0.2; y: parent.height * 0.08; width: parent.width * 0.6; height: parent.height * 0.36
                        radius: height / 2; color: "white"; opacity: 0.3 }
            Canvas {
                anchors.centerIn: parent
                width: parent.width * 0.4; height: width
                property string k: rb.kind
                property bool h: rb.hot
                onKChanged: requestPaint()
                onHChanged: requestPaint()
                onPaint: {
                    var c = getContext("2d"); var w = width, hh = height
                    c.reset(); c.fillStyle = rb.hot ? root.tone("#0e141b", "#040506") : "#e8edf2"; c.strokeStyle = c.fillStyle
                    c.lineWidth = Math.max(2, w * 0.14); c.lineCap = "round"; c.beginPath()
                    if (k === "play") { c.moveTo(w * 0.18, 0); c.lineTo(w, hh / 2); c.lineTo(w * 0.18, hh); c.closePath(); c.fill() }
                    else if (k === "pause") { c.fillRect(w * 0.12, 0, w * 0.28, hh); c.fillRect(w * 0.6, 0, w * 0.28, hh) }
                    else if (k === "next") { c.moveTo(0, 0); c.lineTo(w * 0.7, hh / 2); c.lineTo(0, hh); c.closePath(); c.fill(); c.fillRect(w * 0.76, 0, w * 0.2, hh) }
                    else if (k === "prev") { c.moveTo(w, 0); c.lineTo(w * 0.3, hh / 2); c.lineTo(w, hh); c.closePath(); c.fill(); c.fillRect(w * 0.04, 0, w * 0.2, hh) }
                    else if (k === "plus") { c.moveTo(w / 2, 0); c.lineTo(w / 2, hh); c.moveTo(0, hh / 2); c.lineTo(w, hh / 2); c.stroke() }
                    else if (k === "minus") { c.moveTo(0, hh / 2); c.lineTo(w, hh / 2); c.stroke() }
                    else if (k === "stop") { c.fillRect(w * 0.1, w * 0.1, w * 0.8, hh * 0.8) }
                    else if (k === "mini") { c.rect(w * 0.1, hh * 0.25, w * 0.8, hh * 0.5); c.stroke() }
                    else if (k === "full") { c.rect(w * 0.05, hh * 0.05, w * 0.9, hh * 0.9); c.moveTo(w * 0.05, hh * 0.35); c.lineTo(w * 0.95, hh * 0.35); c.stroke() }
                }
            }
        }
    }

    component HSlider: Item {
        id: hs
        property real value: 0   // 0..1
        signal moved(real v)
        implicitHeight: 18
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width; height: 6; radius: 3
            color: "#99000000"; border.width: 1; border.color: "#30c8d2dc"
            Rectangle { width: parent.width * Math.max(0, Math.min(1, hs.value)); height: parent.height; radius: 3
                        gradient: Gradient { GradientStop { position: 0; color: root.glow } GradientStop { position: 1; color: root.deep } } }
        }
        Rectangle {
            x: hs.width * Math.max(0, Math.min(1, hs.value)) - width / 2
            anchors.verticalCenter: parent.verticalCenter
            width: 16; height: 16; radius: 8
            gradient: Gradient { GradientStop { position: 0; color: "white" } GradientStop { position: 0.6; color: "#a3b1c0" } GradientStop { position: 1; color: root.tone("#3a4552", "#101214") } }
            border.width: 1; border.color: root.tone("#0c1118", "#040506")
        }
        MouseArea {
            anchors.fill: parent; anchors.margins: -6
            cursorShape: Qt.PointingHandCursor
            function at(x) { return Math.max(0, Math.min(1, (x - 6) / hs.width)) }
            onPressed: (m) => hs.moved(at(m.x))
            onPositionChanged: (m) => { if (pressed) hs.moved(at(m.x)) }
        }
    }

    component Stars: Row {
        id: st
        property string path
        property int value: 0
        spacing: 1
        Repeater {
            model: 5
            delegate: PlasmaComponents.Label {
                required property int index
                text: index < st.value ? "★" : "☆"
                color: index < st.value ? "#ffd75a" : root.tone("#5d6977", "#1a1b1d")
                font.pixelSize: 14
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.rate(st.path, (st.value === index + 1) ? 0 : index + 1)
                }
            }
        }
    }

    // ---------------- window ----------------
    fullRepresentation: Item {
        id: win
        Layout.preferredWidth: root.mini ? 468 : 1120
        Layout.preferredHeight: 640
        Layout.minimumWidth: root.mini ? 468 : 980
        Layout.minimumHeight: 580
        focus: true
        Keys.onSpacePressed: root.toggle()
        Keys.onRightPressed: root.next()
        Keys.onLeftPressed: root.prev()
        Keys.onUpPressed: root.setVolume(root.volume + 5)
        Keys.onDownPressed: root.setVolume(root.volume - 5)

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: root.tone("#151d28", "#070809") }
                GradientStop { position: 1.0; color: root.tone("#0c1118", "#040506") }
            }
        }

        RowLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 14

            // ================= LIBRARY WINDOW =================
            Glass {
                visible: !root.mini
                Layout.fillWidth: true
                Layout.fillHeight: true

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 0

                    RowLayout {
                        spacing: 4
                        Layout.leftMargin: 4
                        TabPill { label: "Now Playing"; on: root.tab === 0; onClicked: root.tab = 0 }
                        TabPill { label: "Library"; on: root.tab === 1; onClicked: root.tab = 1 }
                        TabPill { label: "Radio"; on: root.tab === 2; onClicked: root.tab = 2 }
                        TabPill { label: "Devices"; on: root.tab === 3; onClicked: { root.tab = 3; root.refreshDevices() } }
                        Item { Layout.fillWidth: true }
                    }
                    Rectangle { Layout.fillWidth: true; height: 1; color: "#40c8d2dc" }

                    // ---------- Library tab ----------
                    RowLayout {
                        visible: root.tab === 1
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.topMargin: 10
                        spacing: 10

                        ColumnLayout {
                            Layout.preferredWidth: 180
                            Layout.fillHeight: true
                            spacing: 10

                            Rectangle { // album art
                                Layout.preferredWidth: 180; Layout.preferredHeight: 180
                                radius: 10; clip: true
                                gradient: Gradient {
                                    GradientStop { position: 0.0; color: Qt.lighter(root.deep, 1.5) }
                                    GradientStop { position: 1.0; color: Qt.darker(root.deep, 2.2) }
                                }
                                border.width: 1; border.color: "#80c8d2dc"
                                Image { anchors.fill: parent; anchors.margins: 1; source: root.art ? "file://" + root.art : ""
                                        fillMode: Image.PreserveAspectCrop; asynchronous: true; visible: status === Image.Ready }
                                Rectangle { width: parent.width; height: parent.height * 0.4; radius: 10
                                            gradient: Gradient { GradientStop { position: 0; color: "#50ffffff" } GradientStop { position: 1; color: "#00ffffff" } } }
                            }

                            PlasmaComponents.TextField {
                                Layout.fillWidth: true
                                placeholderText: "Search library"
                                onTextChanged: root.query = text
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 8; color: "#59000000"; border.width: 1; border.color: "#2ec8d2dc"
                                ColumnLayout {
                                    anchors.fill: parent; anchors.margins: 8; spacing: 2
                                    PlasmaComponents.Label { text: "PLAYLISTS"; color: root.text2; font.pixelSize: Kirigami.Theme.smallFont.pixelSize; font.letterSpacing: 1 }
                                    Repeater {
                                        model: [ { id: "all", label: "Now Playing" }, { id: "favorites", label: "Favourites ★4+" },
                                                 { id: "label", label: "LIBRARY" },
                                                 { id: "artists", label: "Artists" }, { id: "albums", label: "Albums" } ]
                                        delegate: MouseArea {
                                            id: navItem
                                            required property var modelData
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: modelData.id === "label" ? 26 : 30
                                            enabled: modelData.id !== "label"
                                            hoverEnabled: true
                                            onClicked: root.listView = modelData.id
                                            Rectangle {
                                                anchors.fill: parent; radius: 6
                                                visible: navItem.modelData.id === root.listView
                                                gradient: Gradient { GradientStop { position: 0; color: root.tone("#566270", "#181a1c") } GradientStop { position: 1; color: root.tone("#2c343e", "#0c0e0f") } }
                                                border.width: 1; border.color: "#60c8d2dc"
                                            }
                                            PlasmaComponents.Label {
                                                anchors.verticalCenter: parent.verticalCenter
                                                x: navItem.modelData.id === "label" ? 0 : 8
                                                text: navItem.modelData.label
                                                color: navItem.modelData.id === "label" ? root.text2 : root.text1
                                                font.pixelSize: navItem.modelData.id === "label" ? Kirigami.Theme.smallFont.pixelSize : Kirigami.Theme.defaultFont.pixelSize
                                                font.letterSpacing: navItem.modelData.id === "label" ? 1 : 0
                                            }
                                        }
                                    }
                                    Item { Layout.fillHeight: true }
                                }
                            }
                        }

                        // Track table
                        Rectangle {
                            id: tableBox
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 8; color: "#59000000"; border.width: 1; border.color: "#2ec8d2dc"
                            clip: true

                            readonly property real w: width - 16
                            readonly property var cols: [0.05, 0.25, 0.18, 0.18, 0.08, 0.14, 0.12]

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 0

                                Rectangle { // header
                                    Layout.fillWidth: true; Layout.preferredHeight: 30; radius: 6
                                    gradient: Gradient { GradientStop { position: 0; color: root.tone("#3a4552", "#101214") } GradientStop { position: 1; color: root.tone("#1e252e", "#090a0b") } }
                                    Row {
                                        anchors.fill: parent; anchors.leftMargin: 8
                                        Repeater {
                                            model: ["#", "Title", "Artist", "Album", "Length", "Rating", "Bitrate"]
                                            delegate: PlasmaComponents.Label {
                                                required property string modelData
                                                required property int index
                                                width: (tableBox.w - 8) * tableBox.cols[index]
                                                height: 30; verticalAlignment: Text.AlignVCenter
                                                text: modelData; color: root.text1; font.weight: Font.DemiBold
                                                font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                                            }
                                        }
                                    }
                                }

                                ListView {
                                    id: table
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    clip: true
                                    model: root.shown
                                    readonly property real cw: tableBox.w - 8
                                    readonly property var cols: tableBox.cols
                                    delegate: MouseArea {
                                        id: rowItem
                                        required property var modelData
                                        required property int index
                                        width: table.width
                                        height: 30
                                        hoverEnabled: true
                                        onDoubleClicked: root.playQueue(root.shown, index)
                                        readonly property bool current: modelData.path === root.nowPath && !root.idle
                                        Rectangle {
                                            anchors.fill: parent; radius: 5
                                            visible: rowItem.current || rowItem.containsMouse || rowItem.index % 2 === 1
                                            color: rowItem.current ? "transparent" : (rowItem.containsMouse ? root.tone("#1f8fbbe8", "#1f95e3f5") : "#0cffffff")
                                            gradient: rowItem.current ? currentGrad : null
                                            border.width: rowItem.current ? 1 : 0; border.color: root.glow
                                        }
                                        Gradient {
                                            id: currentGrad
                                            GradientStop { position: 0; color: Qt.rgba(0.56, 0.73, 0.91, 0.5) }
                                            GradientStop { position: 1; color: Qt.rgba(0.16, 0.3, 0.45, 0.6) }
                                        }
                                        Row {
                                            anchors.fill: parent; anchors.leftMargin: 8
                                            PlasmaComponents.Label { width: table.cw * table.cols[0]; height: 30; verticalAlignment: Text.AlignVCenter
                                                text: rowItem.current ? "▶" : (rowItem.index + 1); color: rowItem.current ? root.glow : root.text2 }
                                            PlasmaComponents.Label { width: table.cw * table.cols[1]; height: 30; verticalAlignment: Text.AlignVCenter
                                                text: rowItem.modelData.title; color: root.text1; elide: Text.ElideRight; font.weight: Font.DemiBold; rightPadding: 6 }
                                            PlasmaComponents.Label { width: table.cw * table.cols[2]; height: 30; verticalAlignment: Text.AlignVCenter
                                                text: rowItem.modelData.artist; color: root.text1; elide: Text.ElideRight; rightPadding: 6 }
                                            PlasmaComponents.Label { width: table.cw * table.cols[3]; height: 30; verticalAlignment: Text.AlignVCenter
                                                text: rowItem.modelData.album; color: root.text1; elide: Text.ElideRight; rightPadding: 6 }
                                            PlasmaComponents.Label { width: table.cw * table.cols[4]; height: 30; verticalAlignment: Text.AlignVCenter
                                                text: rowItem.modelData.secs ? root.fmt(rowItem.modelData.secs) : "—"; color: root.text1 }
                                            Item { width: table.cw * table.cols[5]; height: 30
                                                Stars { anchors.verticalCenter: parent.verticalCenter; path: rowItem.modelData.path; value: root.ratings[rowItem.modelData.path] || 0 } }
                                            PlasmaComponents.Label { width: table.cw * table.cols[6]; height: 30; verticalAlignment: Text.AlignVCenter
                                                text: rowItem.modelData.kbps ? rowItem.modelData.kbps + " kbps" : ""; color: root.text2 }
                                        }
                                    }
                                    PlasmaComponents.Label {
                                        anchors.centerIn: parent
                                        width: parent.width - 60
                                        visible: table.count === 0
                                        horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                                        color: root.text2
                                        text: root.tracks.length ? "Nothing matches." : "No music yet. Put songs in your Music folder, or pick another folder in Devices."
                                    }
                                }
                            }
                        }
                    }

                    // ---------- Now Playing tab ----------
                    RowLayout {
                        visible: root.tab === 0
                        Layout.fillWidth: true; Layout.fillHeight: true; Layout.margins: 20
                        spacing: 24
                        Rectangle {
                            Layout.preferredWidth: 280; Layout.preferredHeight: 280; radius: 14; clip: true
                            gradient: Gradient { GradientStop { position: 0; color: Qt.lighter(root.deep, 1.5) } GradientStop { position: 1; color: Qt.darker(root.deep, 2.2) } }
                            border.width: 1; border.color: "#80c8d2dc"
                            Image { anchors.fill: parent; anchors.margins: 1; source: root.art ? "file://" + root.art : ""; fillMode: Image.PreserveAspectCrop; visible: status === Image.Ready }
                            Rectangle { width: parent.width; height: parent.height * 0.4; radius: 14
                                        gradient: Gradient { GradientStop { position: 0; color: "#50ffffff" } GradientStop { position: 1; color: "#00ffffff" } } }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 6
                            PlasmaComponents.Label { Layout.fillWidth: true; text: root.idle ? "Nothing playing" : root.mTitle; color: root.text1
                                font.pixelSize: 26; font.weight: Font.DemiBold; elide: Text.ElideRight }
                            PlasmaComponents.Label { Layout.fillWidth: true; text: root.mArtist; color: root.glow; font.pixelSize: 18; elide: Text.ElideRight }
                            PlasmaComponents.Label { Layout.fillWidth: true; text: root.mAlbum; color: root.text2; font.pixelSize: 15; elide: Text.ElideRight }
                            Stars { visible: !root.radioMode && root.nowPath.length > 0; path: root.nowPath; value: root.ratings[root.nowPath] || 0; Layout.topMargin: 6 }
                            PlasmaComponents.Label { text: "Up next"; color: root.text2; Layout.topMargin: 20; visible: upNext.count > 0 }
                            ListView {
                                id: upNext
                                Layout.fillWidth: true; Layout.preferredHeight: 160; clip: true
                                model: root.radioMode ? [] : root.queue.slice(root.qIndex + 1, root.qIndex + 6)
                                delegate: PlasmaComponents.Label { required property var modelData; text: modelData.title + "  ·  " + modelData.artist
                                    color: root.text1; width: upNext.width; elide: Text.ElideRight; height: 28 }
                            }
                        }
                    }

                    // ---------- Radio tab ----------
                    ColumnLayout {
                        visible: root.tab === 2
                        Layout.fillWidth: true; Layout.fillHeight: true; Layout.margins: 14
                        spacing: 8
                        PlasmaComponents.Label { text: "Internet radio from SomaFM, free and listener-supported. Double-click to tune in."; color: root.text2 }
                        Repeater {
                            model: root.radio
                            delegate: MouseArea {
                                id: station
                                required property var modelData
                                Layout.fillWidth: true; Layout.preferredHeight: 52
                                hoverEnabled: true
                                onDoubleClicked: root.playRadio(modelData)
                                readonly property bool current: root.radioMode && root.nowPath === modelData.url && !root.idle
                                Rectangle { anchors.fill: parent; radius: 8
                                    color: station.current ? Qt.rgba(0.56, 0.73, 0.91, 0.3) : (station.containsMouse ? root.tone("#1f8fbbe8", "#1f95e3f5") : "#0cffffff")
                                    border.width: 1; border.color: station.current ? root.glow : "#26c8d2dc" }
                                RowLayout {
                                    anchors.fill: parent; anchors.margins: 10; spacing: 12
                                    Kirigami.Icon { source: "network-wireless"; Layout.preferredWidth: 26; Layout.preferredHeight: 26 }
                                    ColumnLayout { spacing: 0; Layout.fillWidth: true
                                        PlasmaComponents.Label { text: station.modelData.name; color: root.text1; font.weight: Font.DemiBold }
                                        PlasmaComponents.Label { text: station.modelData.desc; color: root.text2; font.pixelSize: Kirigami.Theme.smallFont.pixelSize } }
                                    PlasmaComponents.Label { text: station.current ? "● On air" : ""; color: root.glow }
                                }
                            }
                        }
                        Item { Layout.fillHeight: true }
                    }

                    // ---------- Devices tab ----------
                    ColumnLayout {
                        visible: root.tab === 3
                        Layout.fillWidth: true; Layout.fillHeight: true; Layout.margins: 14
                        spacing: 8
                        PlasmaComponents.Label { text: "Play music from a USB stick, music player or any folder."; color: root.text2 }
                        Repeater {
                            model: root.devices
                            delegate: MouseArea {
                                id: dev
                                required property var modelData
                                Layout.fillWidth: true; Layout.preferredHeight: 48
                                hoverEnabled: true
                                onClicked: root.setFolder(modelData.path)
                                Rectangle { anchors.fill: parent; radius: 8; color: dev.containsMouse ? root.tone("#1f8fbbe8", "#1f95e3f5") : "#0cffffff"; border.width: 1; border.color: "#26c8d2dc" }
                                RowLayout { anchors.fill: parent; anchors.margins: 10; spacing: 12
                                    Kirigami.Icon { source: "drive-removable-media-usb"; Layout.preferredWidth: 26; Layout.preferredHeight: 26 }
                                    PlasmaComponents.Label { text: dev.modelData.name; color: root.text1; Layout.fillWidth: true } }
                            }
                        }
                        PlasmaComponents.Label { visible: root.devices.length === 0; text: "No USB drives found. Plug one in, then open this tab again."; color: root.text2 }
                        RowLayout {
                            spacing: 8; Layout.topMargin: 10
                            PlasmaComponents.Button { text: "Choose folder…"; onClicked: folderDialog.open() }
                            PlasmaComponents.Button { text: "Use my Music folder"; onClicked: root.setFolder("") }
                        }
                        Item { Layout.fillHeight: true }
                    }

                    Rectangle { Layout.fillWidth: true; height: 1; color: "#33c8d2dc"; Layout.topMargin: 8 }
                    RowLayout {
                        Layout.fillWidth: true; Layout.topMargin: 6
                        PlasmaComponents.Label { text: root.shown.length + " items" + (root.folder ? " · " + root.folder : " · Music folder"); color: root.text2
                            font.pixelSize: Kirigami.Theme.smallFont.pixelSize; elide: Text.ElideMiddle; Layout.fillWidth: true }
                        PlasmaComponents.Label { text: root.idle ? "Stopped" : "Playing: " + root.mTitle; color: root.text2; font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                            elide: Text.ElideRight; Layout.maximumWidth: 280 }
                    }
                }
            }

            // ================= NOW PLAYING + EQUALISER COLUMN =================
            Item {
                Layout.preferredWidth: 440
                Layout.maximumWidth: 440
                Layout.fillHeight: true

                // The capsule: the "cool player" from the mockup
                Item {
                    id: cap
                    z: 2
                    width: 432; height: 192
                    anchors.top: parent.top; anchors.topMargin: 8
                    anchors.horizontalCenter: parent.horizontalCenter
                    readonly property real k: width / 480   // mockup was drawn 480 wide

                    // soft coloured glow behind the shell
                    Canvas {
                        x: -10 * cap.k; y: -6 * cap.k; width: parent.width + 20 * cap.k; height: parent.height + 16 * cap.k
                        opacity: 0.55
                        property color c: root.glow
                        onCChanged: requestPaint()
                        onPaint: {
                            var g = getContext("2d"); g.reset()
                            g.save(); g.translate(width / 2, height / 2); g.scale(1, height / width)
                            var r = g.createRadialGradient(0, 0, 0, 0, 0, width / 2)
                            var rgb = Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255)
                            r.addColorStop(0, "rgba(" + rgb + ",0.55)"); r.addColorStop(0.7, "rgba(" + rgb + ",0.12)"); r.addColorStop(1, "rgba(" + rgb + ",0)")
                            g.fillStyle = r; g.beginPath(); g.arc(0, 0, width / 2, 0, Math.PI * 2); g.fill(); g.restore()
                        }
                    }
                    // graphite shell
                    Rectangle {
                        anchors.fill: parent; radius: height / 2
                        border.width: 1; border.color: "#8cc8d4e1"
                        gradient: Gradient {
                            GradientStop { position: 0.00; color: "#7a8594" }
                            GradientStop { position: 0.22; color: root.tone("#353f4b", "#0f1012") }
                            GradientStop { position: 0.58; color: root.tone("#12171e", "#050607") }
                            GradientStop { position: 0.88; color: root.tone("#1d252f", "#090a0b") }
                            GradientStop { position: 1.00; color: root.tone("#44505e", "#131517") }
                        }
                        Rectangle { // top gloss
                            x: 34 * cap.k; y: 5 * cap.k; width: parent.width - 68 * cap.k; height: 74 * cap.k; radius: height / 2
                            gradient: Gradient { GradientStop { position: 0; color: "#61ffffff" } GradientStop { position: 1; color: "#0affffff" } }
                        }
                        Rectangle { // lower rim tint
                            anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter
                            width: parent.width * 0.7; height: 18 * cap.k; radius: height / 2; color: root.deep; opacity: 0.18
                        }
                    }
                    // screen bezel
                    Rectangle {
                        x: 100 * cap.k; y: 18 * cap.k; width: 280 * cap.k; height: 164 * cap.k; radius: 62 * cap.k
                        gradient: Gradient { GradientStop { position: 0; color: root.tone("#8cd2dce8", "#8cdbecf0") } GradientStop { position: 0.5; color: root.tone("#59384858", "#59101315") } GradientStop { position: 1; color: root.tone("#40d2dce8", "#40dbecf0") } }
                    }
                    // the screen (no dot-matrix grid)
                    Rectangle {
                        id: screen
                        x: 112 * cap.k; y: 30 * cap.k; width: 256 * cap.k; height: 140 * cap.k; radius: 52 * cap.k
                        clip: true
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.darker(root.deep, 1.9) }
                            GradientStop { position: 0.55; color: Qt.darker(root.deep, 4.2) }
                            GradientStop { position: 1.0; color: root.tone("#010a1a", "#00171c") }
                        }
                        Rectangle { width: parent.width; height: 46 * cap.k
                            gradient: Gradient { GradientStop { position: 0; color: "#29ffffff" } GradientStop { position: 1; color: "#00ffffff" } } }
                        Column {
                            x: 30 * cap.k; y: 16 * cap.k; width: parent.width - 60 * cap.k; spacing: 3 * cap.k
                            Row {
                                spacing: 8 * cap.k; height: 30 * cap.k
                                Text { id: clock; anchors.bottom: parent.bottom
                                    text: (root.playing ? "▶ " : (root.idle ? "■ " : "❚❚ ")) + root.fmt(root.pos)
                                    color: root.glow; font.family: "Noto Sans Mono"; font.pixelSize: 24 * cap.k
                                    style: Text.Raised; styleColor: Qt.rgba(root.glow.r, root.glow.g, root.glow.b, 0.35) }
                                Row { // little spectrum, decorative
                                    anchors.bottom: parent.bottom; spacing: 2 * cap.k
                                    Repeater {
                                        model: 14
                                        delegate: Rectangle {
                                            required property int index
                                            anchors.bottom: parent.bottom
                                            width: 5 * cap.k; height: (root.playing ? root.bars[index] : 4) * cap.k
                                            color: root.glow; opacity: 0.85
                                            Behavior on height { NumberAnimation { duration: 110 } }
                                        }
                                    }
                                }
                            }
                            Text { text: root.formatLine; color: root.glow; opacity: 0.75
                                font.family: "Noto Sans Mono"; font.pixelSize: 12 * cap.k; font.letterSpacing: 1 }
                            Item { // scrolling title
                                width: 196 * cap.k; height: 24 * cap.k; clip: true
                                Row {
                                    id: marquee
                                    property string t: root.idle ? "LAGOON PLAYER   ✦   DOUBLE-CLICK A SONG" : (root.mTitle + (root.mArtist ? " - " + root.mArtist : "")).toUpperCase()
                                    spacing: 0
                                    Text { id: mq1; text: marquee.t + "   ✦   "; color: root.glow; font.family: "Noto Sans Mono"; font.pixelSize: 18 * cap.k }
                                    Text { text: mq1.text; color: root.glow; font.family: "Noto Sans Mono"; font.pixelSize: 18 * cap.k }
                                    NumberAnimation on x {
                                        from: 0; to: -mq1.implicitWidth; duration: Math.max(4000, mq1.implicitWidth * 40)
                                        loops: Animation.Infinite; running: true
                                    }
                                }
                            }
                            Row { // volume pips (click to set)
                                spacing: 3 * cap.k
                                Repeater {
                                    model: 10
                                    delegate: Rectangle {
                                        required property int index
                                        width: 7 * cap.k; height: 7 * cap.k; color: root.glow
                                        opacity: index < Math.round(root.volume / 10) ? 1 : 0.2
                                        MouseArea { anchors.fill: parent; anchors.margins: -2; cursorShape: Qt.PointingHandCursor
                                            onClicked: root.setVolume((parent.index + 1) * 10) }
                                    }
                                }
                            }
                        }
                    }
                    // seek bar under the screen
                    Item {
                        x: 160 * cap.k; y: 184 * cap.k; width: 160 * cap.k; height: 14 * cap.k
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 6 * cap.k; radius: height / 2; color: "#99000000"
                            Rectangle { height: parent.height; radius: parent.radius; color: root.glow
                                width: parent.width * (root.dur > 0 ? Math.min(1, root.pos / root.dur) : 0) }
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: (m) => root.seekTo(m.x / width) }
                    }
                    // buttons, placed like the mockup
                    RoundBtn { x: 40 * cap.k; y: 30 * cap.k; width: 42 * cap.k; height: width; kind: "prev"; tip: "Previous (←)"; onClicked: root.prev() }
                    RoundBtn { x: 22 * cap.k; y: 80 * cap.k; width: 56 * cap.k; height: width; kind: root.playing ? "pause" : "play"; hot: true
                               tip: "Play / pause (Space)"; onClicked: root.toggle() }
                    RoundBtn { x: 40 * cap.k; y: 144 * cap.k; width: 42 * cap.k; height: width; kind: "next"; tip: "Next (→)"; onClicked: root.next() }
                    RoundBtn { x: cap.width - 80 * cap.k; y: 52 * cap.k; width: 44 * cap.k; height: width; kind: "plus"; tip: "Volume up (↑)"; onClicked: root.setVolume(root.volume + 10) }
                    RoundBtn { x: cap.width - 80 * cap.k; y: 110 * cap.k; width: 44 * cap.k; height: width; kind: "minus"; tip: "Volume down (↓)"; onClicked: root.setVolume(root.volume - 10) }
                    Rectangle { // status LED
                        x: cap.width - 60 * cap.k; y: 168 * cap.k; width: 8 * cap.k; height: width; radius: width / 2
                        color: root.playing ? "#5cffb0" : root.tone("#2a4c78", "#227588")
                        border.width: root.playing ? 2 : 0; border.color: "#405cffb0"
                    }
                }

                // Equaliser / Colour themes drawer, tucked under the capsule
                Glass {
                    anchors.top: cap.bottom; anchors.topMargin: -16
                    anchors.left: parent.left; anchors.right: parent.right
                    anchors.leftMargin: 24; anchors.rightMargin: 24
                    anchors.bottom: parent.bottom
                    radius: 16
                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 10; spacing: 8
                        RowLayout {
                            spacing: 4
                            TabPill { label: "Equalizer"; on: root.drawer === 0; onClicked: root.drawer = 0 }
                            TabPill { label: "Color themes"; on: root.drawer === 1; onClicked: root.drawer = 1 }
                        }
                        Rectangle { Layout.fillWidth: true; height: 1; color: "#40c8d2dc" }

                        // Equaliser
                        ColumnLayout {
                            visible: root.drawer === 0
                            Layout.fillWidth: true; Layout.fillHeight: true; spacing: 8
                            RowLayout {
                                Layout.fillWidth: true
                                PlasmaComponents.Label { text: "Preset: " + root.preset; color: root.text1; Layout.fillWidth: true }
                                MouseArea {
                                    implicitWidth: onLbl.implicitWidth + 16; implicitHeight: 24
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { root.eqOn = !root.eqOn; root.applyEq() }
                                    PlasmaComponents.Label { id: onLbl; anchors.centerIn: parent; text: root.eqOn ? "● On" : "○ Off"
                                        color: root.eqOn ? root.glow : root.text2 }
                                }
                            }
                            Flow {
                                Layout.fillWidth: true; spacing: 5
                                Repeater {
                                    model: Object.keys(root.presets)
                                    delegate: MouseArea {
                                        id: pre
                                        required property string modelData
                                        width: pl.implicitWidth + 16; height: 24
                                        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: root.choosePreset(modelData)
                                        Rectangle { anchors.fill: parent; radius: 12
                                            color: root.preset === pre.modelData ? Qt.rgba(0.56, 0.73, 0.91, 0.35) : (pre.containsMouse ? "#24ffffff" : "#10ffffff")
                                            border.width: 1; border.color: root.preset === pre.modelData ? root.glow : "#30c8d2dc" }
                                        PlasmaComponents.Label { id: pl; anchors.centerIn: parent; text: pre.modelData; color: root.text1
                                            font.pixelSize: Kirigami.Theme.smallFont.pixelSize }
                                    }
                                }
                            }
                            Rectangle {
                                Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 140
                                radius: 8; color: "#66000000"; border.width: 1; border.color: "#2ec8d2dc"
                                opacity: root.eqOn ? 1 : 0.45
                                RowLayout {
                                    anchors.fill: parent; anchors.margins: 8; spacing: 0
                                    Repeater {
                                        model: 10
                                        delegate: ColumnLayout {
                                            id: band
                                            required property int index
                                            Layout.fillWidth: true; Layout.fillHeight: true; spacing: 4
                                            Item {
                                                id: trackArea
                                                Layout.fillHeight: true; Layout.preferredWidth: 24; Layout.alignment: Qt.AlignHCenter
                                                readonly property real frac: (root.gains[band.index] + 12) / 24
                                                Rectangle { // groove
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    width: 6; height: parent.height; radius: 3; color: "#99000000"
                                                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; radius: 3
                                                        height: parent.height * trackArea.frac
                                                        gradient: Gradient { GradientStop { position: 0; color: root.glow } GradientStop { position: 1; color: root.deep } } }
                                                }
                                                Rectangle { // centre (0 dB) tick
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    y: parent.height / 2; width: 14; height: 1; color: "#60c8d2dc"
                                                }
                                                Rectangle { // knob
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    y: parent.height * (1 - trackArea.frac) - height / 2
                                                    width: 22; height: 14; radius: 7
                                                    border.width: 1; border.color: root.tone("#0c1118", "#040506")
                                                    gradient: Gradient { GradientStop { position: 0; color: "white" } GradientStop { position: 0.6; color: "#a3b1c0" } GradientStop { position: 1; color: root.tone("#3a4552", "#101214") } }
                                                }
                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.SizeVerCursor
                                                    function setAt(y) {
                                                        var f = 1 - Math.max(0, Math.min(1, y / trackArea.height))
                                                        var g = root.gains.slice(); g[band.index] = Math.round(f * 24 - 12)
                                                        root.gains = g; root.preset = "Custom"; eqApply.restart()
                                                    }
                                                    onPressed: (m) => setAt(m.y)
                                                    onPositionChanged: (m) => { if (pressed) setAt(m.y) }
                                                    onDoubleClicked: { var g = root.gains.slice(); g[band.index] = 0; root.gains = g; eqApply.restart() }
                                                }
                                            }
                                            PlasmaComponents.Label { Layout.alignment: Qt.AlignHCenter; text: root.bandLabels[band.index]
                                                color: root.text2; font.family: "Noto Sans Mono"; font.pixelSize: 10 }
                                        }
                                    }
                                }
                            }
                        }

                        // Colour themes
                        ColumnLayout {
                            visible: root.drawer === 1
                            Layout.fillWidth: true; Layout.fillHeight: true; spacing: 6
                            PlasmaComponents.Label { text: "Tints the screen, buttons and sliders"; color: root.text2 }
                            Repeater {
                                model: root.themes
                                delegate: MouseArea {
                                    id: th
                                    required property var modelData
                                    required property int index
                                    Layout.fillWidth: true; Layout.preferredHeight: 34
                                    hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: root.setTheme(index)
                                    Rectangle { anchors.fill: parent; radius: 8
                                        color: root.themeIndex === th.index ? Qt.rgba(1, 1, 1, 0.1) : (th.containsMouse ? "#14ffffff" : "transparent")
                                        border.width: 1; border.color: root.themeIndex === th.index ? th.modelData.light : "#20c8d2dc" }
                                    RowLayout { anchors.fill: parent; anchors.leftMargin: 10; spacing: 10
                                        Rectangle { width: 20; height: 20; radius: 10
                                            gradient: Gradient { GradientStop { position: 0; color: "white" } GradientStop { position: 0.5; color: th.modelData.light } GradientStop { position: 1; color: th.modelData.deep } } }
                                        PlasmaComponents.Label { text: th.modelData.name; color: root.text1; Layout.fillWidth: true }
                                        PlasmaComponents.Label { text: root.themeIndex === th.index ? "✓" : ""; color: th.modelData.light; Layout.rightMargin: 10 } }
                                }
                            }
                            Item { Layout.fillHeight: true }
                        }
                    }
                }
            }
        }
    }
}
