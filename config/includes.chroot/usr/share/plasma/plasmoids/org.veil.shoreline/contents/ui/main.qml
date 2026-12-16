// Shoreline: Undertow's peer-to-peer messenger.
// Coves are one-on-one chats, Tidepools are group chats. Everything goes
// directly between people over Tor; the background part is shoreline-daemon,
// reached through `shoreline api JSON`.
// Opened in its own window by `shoreline` (plasmawindowed org.veil.shoreline).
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
    Plasmoid.icon: "org.veil.shoreline"

    readonly property string share: "file:///usr/share/veil/shoreline/"
    readonly property color text1: "#e8edf2"
    readonly property color text2: "#a3b1c0"
    readonly property var themes: [
        { name: "Steel",    light: "#8fbbe8", deep: "#2f6db0" },
        { name: "Lagoon",   light: "#7fe9ff", deep: "#1f7fa8" },
        { name: "Aurora",   light: "#5cffb0", deep: "#22aa74" },
        { name: "Amethyst", light: "#c9a2ff", deep: "#6a40b8" },
        { name: "Ember",    light: "#ffb36b", deep: "#c4642a" },
        { name: "Rose",     light: "#ff96b6", deep: "#c4527c" }
    ]
    readonly property int themeIndex: (st.settings && st.settings.theme !== undefined) ? st.settings.theme : 1
    readonly property color glow: themes[themeIndex].light
    readonly property color deep: themes[themeIndex].deep
    readonly property var statuses: [
        { id: "online",    label: "Online",         orb: "online" },
        { id: "away",      label: "Away",           orb: "away" },
        { id: "busy",      label: "Busy",           orb: "busy" },
        { id: "invisible", label: "Appear offline", orb: "appear-offline" }
    ]
    readonly property var emoticons: [
        { name: "smile", code: ":)" }, { name: "grin", code: ":D" }, { name: "wink", code: ";)" }, { name: "laugh", code: "XD" },
        { name: "tongue", code: ":P" }, { name: "wow", code: ":O" }, { name: "sad", code: ":(" }, { name: "cool", code: "(H)" },
        { name: "sleepy", code: "|)" }, { name: "inlove", code: "(inlove)" }, { name: "blush", code: ":$" }, { name: "grumpy", code: ":@" },
        { name: "wave", code: "(wave)" }, { name: "music", code: "(8)" }, { name: "shield", code: "(shield)" }, { name: "heart", code: "(L)" }
    ]

    // ---------- state from the daemon ----------
    property var st: ({ me: { name: "", status: "online", pm: "", np: "", id: "", pic: "", picTemp: "", mode: "everyday", tor: { ready: false, progress: 0 } },
                        contacts: [], pools: [], requests: [], settings: {}, locked: false, outbox: 0 })
    property int seq: 0
    property string curKey: ""          // "c:<onion>" or "p:<gid>"
    property var lines: []
    property string query: ""
    property string toast: ""
    property string overlay: ""         // "", "add", "verify", "pool", "remove", "settings", "picture"
    property string picSrc: ""          // the picture being framed in "Your picture"
    property var picPresets: []
    function openPicture() {
        root.picSrc = ""
        root.overlay = "picture"
        root.api({ cmd: "avatar-presets" }, function (r) { root.picPresets = r.ok ? r.presets : [] })
    }
    property var verifyWords: []
    property string qrPath: ""
    property bool picker: false
    property bool statusMenu: false
    property var poolPicks: ({})
    property string linkUrl: ""

    readonly property bool live: st.me.tor.ready
    // Tor's own warning, in plain words
    readonly property string torProblem: {
        var e = String(st.me.tor.error || "")
        if (!e.length || st.me.tor.progress > 0 && st.me.tor.progress < 100 && e.indexOf("clock") < 0) return ""
        if (/clock|skew|time/i.test(e)) return "Tor problem: this computer's clock is wrong. Fix the date and time (Settings › Date & Time), Shoreline retries by itself."
        if (/not installed/i.test(e)) return "Tor isn't installed, so Shoreline can't connect."
        if (/network|unreachable|resolve|connection refused|No route/i.test(e)) return "Tor problem: can't reach the internet. Check your connection; Shoreline retries by itself."
        return "Tor problem: " + e + "  · retrying…"
    }
    readonly property bool isPool: curKey.indexOf("p:") === 0
    readonly property var curContact: {
        if (isPool) return null
        for (var i = 0; i < st.contacts.length; i++) if ("c:" + st.contacts[i].onion === curKey) return st.contacts[i]
        return null
    }
    readonly property var curPool: {
        if (!isPool) return null
        for (var i = 0; i < st.pools.length; i++) if ("p:" + st.pools[i].gid === curKey) return st.pools[i]
        return null
    }
    readonly property var shownContacts: {
        var qq = query.trim().toLowerCase()
        return qq.length ? st.contacts.filter(c => (c.name + " " + c.pm).toLowerCase().indexOf(qq) >= 0) : st.contacts
    }

    // ---------- plumbing ----------
    property int nseq: 0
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
    function q(v) { return "'" + String(v).replace(/'/g, "'\\''") + "'" }
    function run(cmd, cb) { nseq += 1; var src = cmd + " #" + nseq; if (cb) callbacks[src] = cb; exec.connectSource(src) }
    function api(obj, cb) {
        run("shoreline api " + q(JSON.stringify(obj)), function (out) {
            var r = {}
            try { r = JSON.parse(out.trim().split("\n").pop()) } catch (e) { r = { ok: false, error: "Shoreline isn't answering." } }
            if (r.error) showToast(r.error)
            if (cb) cb(r)
        })
    }
    function showToast(t) { toast = t; toastTimer.restart() }

    function poll() {
        api({ cmd: "poll", since: seq }, function (r) {
            if (!r.state) return
            root.st = r.state
            var reload = false
            ;(r.events || []).forEach(function (e) {
                if (e.e === "line" && (!e.key || e.key === root.curKey)) reload = true
                if (e.e === "nudge") { root.curKey = e.key; reload = true; root.shakeNow() }
                if (e.e === "signin") showToast(e.name + " has just signed in")
            })
            root.seq = r.seq
            if (reload) loadConv()
        })
    }
    function loadConv() {
        if (!curKey) { lines = []; return }
        var k = curKey
        api({ cmd: "conv", key: k }, function (r) { if (k === root.curKey && r.lines) { root.lines = r.lines; Qt.callLater(function () { root.scrollToEnd() }) } })
    }
    function open(key) { curKey = key; picker = false; loadConv() }
    // The window owns the text box; it hands us the text and clears the box when we say it's sent.
    signal shakeNow()
    signal scrollToEnd()
    function send(text) {
        var t = String(text || "").trim()
        if (!t.length || !curKey) return false
        api({ cmd: "send", key: curKey, text: t }, function () { loadConv() })
        return true
    }
    function nudge() {
        if (!curContact) return
        api({ cmd: "nudge", onion: curContact.onion }, function (r) { if (r.ok) { root.shakeNow(); loadConv() } })
    }
    function setStatus(id) { statusMenu = false; api({ cmd: "set", status: id }, function () { poll() }) }
    function saveName(n) {
        n = String(n || "").trim()
        if (!n.length || n === st.me.name) return
        api({ cmd: "set", name: n }, function (r) { if (r.ok) { root.showToast("Your name is now " + n + "."); root.poll() } })
    }
    function setTheme(i) { api({ cmd: "set", theme: i }, function () { poll() }) }

    // Escape everything the other person typed, then turn emoticon codes into our own pictures.
    function esc(t) { return String(t).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;") }
    // Emoticon codes become our own pictures; everything the other person typed is escaped.
    function emo(t) {
        var codes = emoticons.slice().sort((x, y) => y.code.length - x.code.length)
        var parts = [String(t)]
        codes.forEach(function (e) {
            var out = []
            parts.forEach(function (p) {
                if (typeof p !== "string") { out.push(p); return }
                var bits = p.split(e.code)
                bits.forEach(function (b, i) { out.push(b); if (i < bits.length - 1) out.push({ img: e.name }) })
            })
            parts = out
        })
        return parts.map(p => typeof p === "string" ? esc(p) : '<img src="' + share + 'emoticons/' + p.img + '.svg" width="22" height="22" align="middle">').join("")
    }
    // Links become clickable (they still ask before opening anything).
    function render(t, linkColor) {
        var s = String(t), out = "", last = 0, m
        var re = /(https?:\/\/[^\s<>"]+|\b[a-z2-7]{56}\.onion[^\s<>"]*)/gi
        while ((m = re.exec(s)) !== null) {
            var u = m[0]
            while (/[.,!?:;\]]$/.test(u) || (/\)$/.test(u) && u.split("(").length < u.split(")").length)) u = u.slice(0, -1)
            out += emo(s.slice(last, m.index))
            var href = /^https?:/i.test(u) ? u : "http://" + u
            out += '<a href="' + esc(href) + '" style="color:' + (linkColor || glow) + '; text-decoration: underline">' + esc(u) + '</a>'
            last = m.index + u.length
            re.lastIndex = last
        }
        out += emo(s.slice(last))
        return out.replace(/\n/g, "<br>")
    }
    function askLink(url) { linkUrl = url; overlay = "link" }
    function isOnion(url) { return /^https?:\/\/[^\/]*\.onion(\/|:|$)/i.test(url) }
    function urlToPath(u) { return decodeURIComponent(String(u).replace(/^file:\/\//, "")) }
    function sendFiles(urls) {
        if (!curKey) return
        var n = urls.length
        showToast(n === 1 ? "Sending…" : "Sending " + n + " files…")
        for (var i = 0; i < n; i++)
            api({ cmd: "send-file", key: curKey, path: urlToPath(urls[i]) }, function (r) {
                if (r.ok) { root.showToast(r.cleaned ? "Sent. Location and camera info were removed first." : "Sent."); root.loadConv() }
            })
    }
    function openFile(path) { if (path) Qt.openUrlExternally("file://" + path) }
    function fmtSize(n) {
        n = Number(n || 0)
        return n < 1024 ? n + " B" : n < 1048576 ? Math.round(n / 1024) + " KB" : (n / 1048576).toFixed(n < 10485760 ? 1 : 0) + " MB"
    }
    function avatar(onion) {
        var g = [["#eef3f8", "#4a7fb5"], ["#f0e0ff", "#9a6ae0"], ["#d6fff0", "#3cc98a"], ["#fff3d6", "#ffb36b"],
                 ["#cfe6ff", "#2f6db0"], ["#ffe0ea", "#c4527c"], ["#e6e0ff", "#6a40b8"], ["#e0fbff", "#1f9fc4"]]
        var n = 0; for (var i = 0; i < (onion || "").length; i++) n = (n * 31 + onion.charCodeAt(i)) % 9973
        return g[n % g.length]
    }
    function orbFor(status, online) {
        if (!online) return share + "icons/offline.png"
        return share + "icons/" + (status === "away" ? "away" : status === "busy" ? "busy" : status === "offline" ? "offline" : "online") + ".png"
    }
    function fmtTime(ts) { var d = new Date(ts * 1000); return Qt.formatTime(d, "h:mm ap") }

    Component.onCompleted: { run("shoreline start", function () { api({ cmd: "unlock" }); poll() }) }
    Timer { interval: 1000; running: true; repeat: true; onTriggered: root.poll() }
    Timer { id: toastTimer; interval: 4500; onTriggered: root.toast = "" }

    // ---------- pieces ----------
    component Glass: Rectangle {
        radius: 12
        border.width: 1; border.color: "#66c8d2dc"
        gradient: Gradient {
            GradientStop { position: 0.0; color: root.tone("#3a4552", "#101214") }
            GradientStop { position: 0.06; color: root.tone("#252d37", "#0b0c0d") }
            GradientStop { position: 1.0; color: root.tone("#141a21", "#060708") }
        }
        Rectangle {
            x: 1; y: 1; width: parent.width - 2; height: Math.min(30, parent.height / 3); radius: parent.radius - 1
            gradient: Gradient { GradientStop { position: 0; color: "#2effffff" } GradientStop { position: 1; color: "#00ffffff" } }
        }
    }
    component Pill: MouseArea {
        id: pl
        property string label
        property string icon: ""
        property string kind: ""         // "", "go", "no"
        implicitWidth: row.implicitWidth + 22; implicitHeight: 30
        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        Accessible.role: Accessible.Button; Accessible.name: label
        Rectangle {
            anchors.fill: parent; radius: height / 2; scale: pl.pressed ? 0.96 : 1
            border.width: 1
            border.color: pl.kind === "go" ? "#a0ffd9" : pl.kind === "no" ? "#ffb3a9" : "#80c8d2dc"
            gradient: Gradient {
                GradientStop { position: 0.0; color: pl.kind === "go" ? "#d6fff0" : pl.kind === "no" ? "#ffb3a9" : (pl.containsMouse ? "#a3adb9" : "#8d98a6") }
                GradientStop { position: 0.5; color: pl.kind === "go" ? "#5cffb0" : pl.kind === "no" ? "#c4544a" : root.tone("#566270", "#181a1c") }
                GradientStop { position: 0.51; color: pl.kind === "go" ? "#2a8a63" : pl.kind === "no" ? "#8a2a22" : root.tone("#2c343e", "#0c0e0f") }
                GradientStop { position: 1.0; color: pl.kind === "go" ? "#45c48e" : pl.kind === "no" ? "#a8423a" : root.tone("#3f4955", "#121315") }
            }
        }
        RowLayout {
            // never wider than the pill: when a pill is squeezed, its label ends in "…"
            id: row; anchors.centerIn: parent; spacing: 6
            width: Math.min(implicitWidth, pl.width - 22)
            Image { visible: pl.icon.length > 0; source: pl.icon ? root.share + "icons/" + pl.icon + ".png" : ""
                    Layout.preferredWidth: 22; Layout.preferredHeight: 22; smooth: true }
            PlasmaComponents.Label { text: pl.label; color: pl.kind === "go" ? "#05301f" : "white"; font.weight: Font.DemiBold
                                     Layout.fillWidth: true; Layout.minimumWidth: 0; elide: Text.ElideRight }
        }
    }
    component ToolBtn: MouseArea {
        id: tbn
        property string label
        property string icon
        property bool on: false
        implicitWidth: Math.max(64, tl.implicitWidth + 14); implicitHeight: 56
        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        Accessible.role: Accessible.Button; Accessible.name: label
        Rectangle { anchors.fill: parent; radius: 10; visible: tbn.containsMouse || tbn.on
            border.width: 1; border.color: root.tone("#5996b9e1", "#599ddeed")
            gradient: Gradient { GradientStop { position: 0; color: "#24ffffff" } GradientStop { position: 1; color: "#05ffffff" } } }
        ColumnLayout {
            anchors.centerIn: parent; spacing: 2
            Image { source: root.share + "icons/" + tbn.icon + ".png"; Layout.preferredWidth: 30; Layout.preferredHeight: 30; Layout.alignment: Qt.AlignHCenter; smooth: true }
            PlasmaComponents.Label { id: tl; text: tbn.label; color: "#d6e4f2"; font.pixelSize: 11; Layout.alignment: Qt.AlignHCenter }
        }
    }
    component IconBtn: MouseArea {
        id: ib
        property string icon
        property string tip
        property bool on: false
        implicitWidth: 40; implicitHeight: 40
        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        Accessible.role: Accessible.Button; Accessible.name: tip
        PlasmaComponents.ToolTip { text: ib.tip; visible: ib.containsMouse && ib.tip.length > 0 }
        Rectangle { anchors.fill: parent; radius: 12; visible: ib.containsMouse || ib.on
            color: ib.on ? Qt.rgba(root.glow.r, root.glow.g, root.glow.b, 0.22) : "#1fffffff"; border.width: 1; border.color: "#4096b9e1" }
        Image { anchors.centerIn: parent; width: 28; height: 28; source: root.share + "icons/" + ib.icon + ".png"; smooth: true; scale: ib.pressed ? 0.92 : 1 }
    }
    component Avatar: Rectangle {
        id: av
        property string onion
        property string pic: ""             // file:// picture (theirs, or mine), else the coloured square
        property int size: 36
        width: size; height: size; radius: size * 0.22
        border.width: 1; border.color: "#80c8d2dc"
        gradient: Gradient {
            GradientStop { position: 0; color: root.avatar(av.onion)[0] }
            GradientStop { position: 0.45; color: root.avatar(av.onion)[1] }
            GradientStop { position: 1; color: root.tone("#141a21", "#060708") }
        }
        // the picture, with the same rounded corners (Canvas clips; plain Images can't round)
        Canvas {
            id: picCanvas
            anchors.fill: parent; anchors.margins: 1
            visible: av.pic.length > 0
            property string src: av.pic
            onSrcChanged: { if (src && !isImageLoaded(src)) loadImage(src); requestPaint() }
            onImageLoaded: requestPaint()
            onWidthChanged: requestPaint()
            onPaint: {
                var c = getContext("2d"); c.reset()
                if (!src || !isImageLoaded(src)) return
                var w = width, h = height, r = Math.max(0, av.radius - 1)
                c.beginPath(); c.moveTo(r, 0); c.lineTo(w - r, 0); c.arcTo(w, 0, w, r, r); c.lineTo(w, h - r); c.arcTo(w, h, w - r, h, r)
                c.lineTo(r, h); c.arcTo(0, h, 0, h - r, r); c.lineTo(0, r); c.arcTo(0, 0, r, 0, r); c.closePath(); c.clip()
                c.drawImage(src, 0, 0, w, h)
            }
        }
        Rectangle { x: 2; y: 2; width: parent.width - 4; height: parent.height * 0.38; radius: parent.radius
            opacity: av.pic.length > 0 ? 0.55 : 1
            gradient: Gradient { GradientStop { position: 0; color: "#70ffffff" } GradientStop { position: 1; color: "#00ffffff" } } }
    }
    component Field: PlasmaComponents.TextField {
        color: root.text1
        background: Rectangle { radius: 999; color: root.tone("#b30a0e14", "#b3030405"); border.width: 1; border.color: root.tone("#6696b9e1", "#669ddeed") }
    }

    // ---------- window ----------
    fullRepresentation: Item {
        id: win
        Layout.preferredWidth: 1100; Layout.preferredHeight: 720
        Layout.minimumWidth: 900; Layout.minimumHeight: 600

        Rectangle {
            anchors.fill: parent
            gradient: Gradient { GradientStop { position: 0; color: root.tone("#151d28", "#070809") } GradientStop { position: 1; color: root.tone("#0c1118", "#040506") } }
        }

        FileDialog {
            id: picDialog
            title: "Choose your picture"
            fileMode: FileDialog.OpenFile
            nameFilters: ["Pictures (*.png *.jpg *.jpeg *.webp *.bmp *.gif *.tif *.tiff)"]
            onAccepted: root.picSrc = String(selectedFile)
        }

        FileDialog {
            id: attachDialog
            title: "Send photos or files"
            fileMode: FileDialog.OpenFiles
            onAccepted: root.sendFiles(selectedFiles)
        }

        Connections {
            target: root
            function onShakeNow() { shake.restart() }
            function onScrollToEnd() { chatList.positionViewAtEnd() }
        }

        Item {
            id: content
            width: parent.width; height: parent.height
            SequentialAnimation {
                id: shake
                NumberAnimation { target: content; property: "x"; to: -14; duration: 50 }
                NumberAnimation { target: content; property: "x"; to: 12; duration: 60 }
                NumberAnimation { target: content; property: "x"; to: -10; duration: 60 }
                NumberAnimation { target: content; property: "x"; to: 8; duration: 60 }
                NumberAnimation { target: content; property: "x"; to: -4; duration: 60 }
                NumberAnimation { target: content; property: "x"; to: 0; duration: 60 }
            }

            RowLayout {
                anchors.fill: parent; anchors.margins: 14; spacing: 14

                // ================= CONTACT LIST =================
                Glass {
                    Layout.preferredWidth: 340; Layout.fillHeight: true
                    border.color: st.me.mode === "session" ? "#99c9a2ff" : "#66c8d2dc"
                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 12; spacing: 8

                        // my card
                        RowLayout {
                            spacing: 12
                            Rectangle {
                                Layout.preferredWidth: 70; Layout.preferredHeight: 70; radius: 14
                                color: { var s = st.me.status; return s === "away" ? "#ffd75a" : s === "busy" ? "#ff7a6b" : s === "invisible" ? "#7d8896" : "#5cffb0" }
                                Avatar { anchors.centerIn: parent; onion: st.me.onion || "me"; pic: st.me.pic || ""; size: 62 }
                                MouseArea {
                                    id: myPicArea
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor; hoverEnabled: true
                                    onClicked: root.openPicture()
                                    Accessible.role: Accessible.Button; Accessible.name: "Change your picture"
                                    PlasmaComponents.ToolTip { text: "Change your picture"; visible: myPicArea.containsMouse }
                                }
                            }
                            ColumnLayout {
                                Layout.fillWidth: true; spacing: 2
                                RowLayout {
                                    spacing: 6
                                    PlasmaComponents.Label { text: st.me.name; color: root.text1; font.pixelSize: 17; font.weight: Font.DemiBold; elide: Text.ElideRight; Layout.maximumWidth: 120 }
                                    MouseArea {
                                        implicitWidth: sr.implicitWidth + 16; implicitHeight: 24
                                        cursorShape: Qt.PointingHandCursor; onClicked: root.statusMenu = !root.statusMenu
                                        Accessible.role: Accessible.Button; Accessible.name: "Change status"
                                        Rectangle { anchors.fill: parent; radius: 12; color: "#22ffffff"; border.width: 1; border.color: "#60c8d2dc" }
                                        RowLayout { id: sr; anchors.centerIn: parent; spacing: 4
                                            Image { source: root.share + "icons/" + (root.statuses.find(x => x.id === st.me.status) || root.statuses[0]).orb + ".png"
                                                    Layout.preferredWidth: 16; Layout.preferredHeight: 16 }
                                            PlasmaComponents.Label { text: (root.statuses.find(x => x.id === st.me.status) || root.statuses[0]).label + " ▾"; color: root.text1; font.pixelSize: 12 } }
                                    }
                                }
                                PlasmaComponents.TextField {
                                    id: pmField; Layout.fillWidth: true
                                    placeholderText: "Share a quick message"
                                    property string src: st.me.pm
                                    onSrcChanged: if (!activeFocus) text = src
                                    Component.onCompleted: text = src
                                    font.italic: true; color: "#c3d0dd"
                                    background: Rectangle { color: pmField.activeFocus ? "#33000000" : "transparent"; radius: 6 }
                                    onEditingFinished: if (text !== st.me.pm) root.api({ cmd: "set", pm: text })
                                }
                                PlasmaComponents.Label { visible: st.me.np.length > 0; text: "♫ " + st.me.np; color: root.glow; font.pixelSize: 12
                                    elide: Text.ElideRight; Layout.fillWidth: true }
                            }
                        }

                        // connection banner
                        Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: bn.implicitHeight + 12; radius: 8
                            color: st.me.mode === "session" ? "#2ec9a2ff" : (root.live ? "#1a5cffb0" : "#26ffd75a")
                            border.width: 1; border.color: st.me.mode === "session" ? "#80c9a2ff" : (root.live ? "#605cffb0" : "#80ffd75a")
                            PlasmaComponents.Label {
                                id: bn; anchors.centerIn: parent; width: parent.width - 16; wrapMode: Text.WordWrap; font.pixelSize: 12
                                color: root.text1
                                text: st.me.mode === "session"
                                      ? (root.live ? "Private Session: you're " + st.me.name + ", a throwaway identity. Everything is forgotten at shutdown."
                                                   : "Private Session: waiting for Tor…")
                                      : (root.live ? "● Signed in through Tor · no servers" + (st.outbox ? " · " + st.outbox + " waiting to send" : "")
                                                   : root.torProblem.length ? root.torProblem
                                                   : "Connecting to Tor… " + st.me.tor.progress + "%  (the first time takes a minute)")
                            }
                        }

                        // search
                        Item {
                            Layout.fillWidth: true; Layout.preferredHeight: 32
                            Field { id: search; anchors.fill: parent; leftPadding: 34; placeholderText: "Search contacts"; onTextChanged: root.query = text }
                            Image { source: root.share + "icons/search.png"; width: 22; height: 22; x: 6; anchors.verticalCenter: parent.verticalCenter }
                        }

                        // friend requests
                        Repeater {
                            model: st.requests
                            delegate: Rectangle {
                                id: rq
                                required property var modelData
                                Layout.fillWidth: true; Layout.preferredHeight: rqc.implicitHeight + 16; radius: 10
                                color: root.tone("#1a8fbbe8", "#1a95e3f5"); border.width: 1; border.color: root.tone("#808fbbe8", "#8095e3f5")
                                ColumnLayout {
                                    id: rqc; anchors.fill: parent; anchors.margins: 8; spacing: 4
                                    PlasmaComponents.Label { text: rq.modelData.name + " wants to add you"; color: root.text1; font.weight: Font.DemiBold; Layout.fillWidth: true; elide: Text.ElideRight }
                                    PlasmaComponents.Label { visible: rq.modelData.msg.length > 0; text: "“" + rq.modelData.msg + "”"; color: root.text2; font.italic: true; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                                    RowLayout { spacing: 6
                                        Pill { label: "Accept"; kind: "go"; onClicked: root.api({ cmd: "accept", onion: rq.modelData.onion }, root.poll) }
                                        Pill { label: "Decline"; onClicked: root.api({ cmd: "decline", onion: rq.modelData.onion }, root.poll) }
                                        Pill { label: "Block"; kind: "no"; onClicked: root.api({ cmd: "block", onion: rq.modelData.onion }, root.poll) } }
                                }
                            }
                        }

                        // the lists
                        Flickable {
                            Layout.fillWidth: true; Layout.fillHeight: true
                            clip: true; contentHeight: lists.implicitHeight
                            ColumnLayout {
                                id: lists; width: parent.width; spacing: 2

                                RowLayout {
                                    Layout.fillWidth: true; Layout.topMargin: 4
                                    Image { source: root.share + "icons/group.png"; Layout.preferredWidth: 18; Layout.preferredHeight: 18 }
                                    PlasmaComponents.Label { text: "TIDEPOOLS · GROUPS (" + st.pools.length + ")"; color: root.text2; font.pixelSize: 11; font.letterSpacing: 1; Layout.fillWidth: true }
                                }
                                PlasmaComponents.Label { visible: st.pools.length === 0; text: "No Tidepools yet. Make one with New Tidepool below."; color: "#7d8896"
                                    font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true; Layout.leftMargin: 8 }
                                Repeater {
                                    model: st.pools
                                    delegate: MouseArea {
                                        id: pr
                                        required property var modelData
                                        Layout.fillWidth: true; Layout.preferredHeight: 46
                                        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: root.open("p:" + modelData.gid)
                                        Rectangle { anchors.fill: parent; radius: 8
                                            color: root.curKey === "p:" + pr.modelData.gid ? Qt.rgba(0.56, 0.73, 0.91, 0.3) : (pr.containsMouse ? "#1affffff" : "transparent") }
                                        RowLayout {
                                            anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; spacing: 10
                                            Item { Layout.preferredWidth: 36; Layout.preferredHeight: 36
                                                Repeater { model: Math.min(3, pr.modelData.members.length)
                                                    delegate: Avatar { required property int index; onion: pr.modelData.members[index].onion; pic: pr.modelData.members[index].pic || ""; size: 22
                                                        x: [0, 14, 6][index]; y: [0, 4, 14][index]; radius: 11 } } }
                                            ColumnLayout { Layout.fillWidth: true; spacing: 0
                                                PlasmaComponents.Label { text: pr.modelData.name; color: root.text1; elide: Text.ElideRight; Layout.fillWidth: true }
                                                PlasmaComponents.Label { text: pr.modelData.members.filter(m => m.online).length + " of " + pr.modelData.members.length + " here"
                                                    color: "#93a2b2"; font.pixelSize: 12 } }
                                            Rectangle { visible: pr.modelData.unread > 0; width: 22; height: 18; radius: 9; color: root.glow
                                                PlasmaComponents.Label { anchors.centerIn: parent; text: pr.modelData.unread; color: root.tone("#0c1118", "#040506"); font.pixelSize: 11; font.weight: Font.Bold } }
                                        }
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true; Layout.topMargin: 10
                                    Image { source: root.share + "icons/contacts.png"; Layout.preferredWidth: 18; Layout.preferredHeight: 18 }
                                    PlasmaComponents.Label { text: "COVES · " + st.contacts.filter(c => c.online).length + " ONLINE, " + st.contacts.filter(c => !c.online).length + " OFFLINE"
                                        color: root.text2; font.pixelSize: 11; font.letterSpacing: 1; Layout.fillWidth: true }
                                }
                                PlasmaComponents.Label { visible: st.contacts.length === 0; text: "No contacts yet. Swap Shoreline IDs with a friend using Add a contact."; color: "#7d8896"
                                    font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true; Layout.leftMargin: 8 }
                                Repeater {
                                    model: root.shownContacts
                                    delegate: MouseArea {
                                        id: cr
                                        required property var modelData
                                        Layout.fillWidth: true; Layout.preferredHeight: 46
                                        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        opacity: modelData.online ? 1 : 0.6
                                        onClicked: root.open("c:" + modelData.onion)
                                        Rectangle { anchors.fill: parent; radius: 8
                                            color: root.curKey === "c:" + cr.modelData.onion ? Qt.rgba(0.56, 0.73, 0.91, 0.3) : (cr.containsMouse ? "#1affffff" : "transparent") }
                                        RowLayout {
                                            anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; spacing: 10
                                            Item { Layout.preferredWidth: 36; Layout.preferredHeight: 36
                                                Avatar { onion: cr.modelData.onion; pic: cr.modelData.pic || "" }
                                                Image { source: root.orbFor(cr.modelData.status, cr.modelData.online); width: 16; height: 16; x: 25; y: 25 } }
                                            ColumnLayout { Layout.fillWidth: true; spacing: 0
                                                PlasmaComponents.Label {
                                                    text: cr.modelData.name + (cr.modelData.verified ? " ✓" : "")
                                                          + (cr.modelData.online && cr.modelData.status === "away" ? "  (Away)" : cr.modelData.online && cr.modelData.status === "busy" ? "  (Busy)" : "")
                                                    color: root.text1; elide: Text.ElideRight; Layout.fillWidth: true }
                                                PlasmaComponents.Label {
                                                    text: cr.modelData.waiting ? (cr.modelData.error ? "Trying to reach them…" : "Waiting for them to accept") : !cr.modelData.connected ? "Connecting…"
                                                          : cr.modelData.np ? "♫ " + cr.modelData.np : cr.modelData.pm
                                                    color: "#93a2b2"; font.pixelSize: 12; font.italic: !cr.modelData.np; elide: Text.ElideRight; Layout.fillWidth: true }
                                            }
                                            Rectangle { visible: cr.modelData.unread > 0; width: 22; height: 18; radius: 9; color: root.glow
                                                PlasmaComponents.Label { anchors.centerIn: parent; text: cr.modelData.unread; color: root.tone("#0c1118", "#040506"); font.pixelSize: 11; font.weight: Font.Bold } }
                                        }
                                    }
                                }
                            }
                        }

                        // Lagoon Player's mini player: music without leaving your chats
                        LagoonMini {
                            Layout.fillWidth: true; Layout.maximumWidth: parent.width; Layout.minimumWidth: 0
                            Layout.preferredHeight: implicitHeight
                            compact: true
                            active: win.visible
                        }

                        // these share the sidebar's width (together they're a little wider than it at
                        // full size, which used to push this row and the Lagoon player past the edge)
                        RowLayout {
                            Layout.fillWidth: true; Layout.maximumWidth: parent.width; spacing: 6
                            Pill { label: "Add a contact"; icon: "add-contact"; Layout.fillWidth: true; Layout.minimumWidth: 60
                                   Layout.maximumWidth: implicitWidth
                                   onClicked: { root.overlay = "add"; root.api({ cmd: "qr" }, function (r) { root.qrPath = r.ok ? r.path : "" }) } }
                            Pill { label: "New Tidepool"; icon: "group"; Layout.fillWidth: true; Layout.minimumWidth: 60
                                   Layout.maximumWidth: implicitWidth
                                   onClicked: { root.poolPicks = ({}); root.overlay = "pool" } }
                            Item { Layout.fillWidth: true; Layout.minimumWidth: 0 }
                            Pill { label: "⋯"; onClicked: root.overlay = "settings"; Accessible.name: "Shoreline settings" }
                        }
                    }

                    // status menu
                    Glass {
                        visible: root.statusMenu
                        x: 100; y: 46; width: 190; height: smc.implicitHeight + 16; z: 5
                        ColumnLayout {
                            id: smc; anchors.fill: parent; anchors.margins: 8; spacing: 2
                            Repeater {
                                model: root.statuses
                                delegate: MouseArea {
                                    id: sm
                                    required property var modelData
                                    Layout.fillWidth: true; Layout.preferredHeight: 30
                                    hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: root.setStatus(modelData.id)
                                    Rectangle { anchors.fill: parent; radius: 6; color: sm.containsMouse ? "#22ffffff" : "transparent" }
                                    RowLayout { anchors.fill: parent; anchors.leftMargin: 6; spacing: 8
                                        Image { source: root.share + "icons/" + sm.modelData.orb + ".png"; Layout.preferredWidth: 20; Layout.preferredHeight: 20 }
                                        PlasmaComponents.Label { text: sm.modelData.label; color: root.text1 } }
                                }
                            }
                        }
                    }
                }

                // ================= CHAT =================
                Glass {
                    Layout.fillWidth: true; Layout.fillHeight: true

                    // ----- nothing open yet: a friendly three-step start -----
                    ColumnLayout {
                        visible: !root.curKey
                        anchors.centerIn: parent; width: Math.min(parent.width - 60, 620); spacing: 16
                        Image { source: root.share + "icons/send-message.png"; Layout.preferredWidth: 88; Layout.preferredHeight: 88; Layout.alignment: Qt.AlignHCenter }
                        PlasmaComponents.Label { text: "Welcome to Shoreline"; color: root.text1; font.pixelSize: 26; font.family: "Varela Round"; Layout.alignment: Qt.AlignHCenter }
                        PlasmaComponents.Label {
                            text: "Chat, share photos and files, straight to your friends. No accounts, no phone number, no servers."
                            color: root.text2; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 12
                            Repeater {
                                model: [
                                    { n: "1", t: "Share your ID", d: "Click Add a contact and send your Shoreline ID to a friend." },
                                    { n: "2", t: "They accept", d: "Your friend adds you back, or accepts your request." },
                                    { n: "3", t: "Start chatting", d: "Pick them on the left. A Cove is for two, a Tidepool is a group." }
                                ]
                                delegate: Rectangle {
                                    id: step
                                    required property var modelData
                                    Layout.fillWidth: true; Layout.preferredHeight: 128; radius: 14
                                    color: root.tone("#1affffff", "#12ffffff"); border.width: 1; border.color: "#3396b9e1"
                                    ColumnLayout {
                                        anchors.fill: parent; anchors.margins: 12; spacing: 4
                                        Rectangle { Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: 14; color: root.glow
                                            PlasmaComponents.Label { anchors.centerIn: parent; text: step.modelData.n; color: "#03202c"; font.weight: Font.Bold } }
                                        PlasmaComponents.Label { text: step.modelData.t; color: root.text1; font.weight: Font.DemiBold }
                                        PlasmaComponents.Label { text: step.modelData.d; color: root.text2; wrapMode: Text.WordWrap; Layout.fillWidth: true
                                            font.pixelSize: Kirigami.Theme.smallFont.pixelSize }
                                    }
                                }
                            }
                        }
                        Pill { Layout.alignment: Qt.AlignHCenter; label: "Add a contact"; icon: "add-contact"; kind: "go"
                            onClicked: { root.overlay = "add"; root.api({ cmd: "qr" }, function (r) { root.qrPath = r.ok ? r.path : "" }) } }
                    }

                    ColumnLayout {
                        visible: root.curKey.length > 0
                        anchors.fill: parent; anchors.margins: 12; spacing: 10

                        // ----- header: who, their status, a few clear buttons -----
                        RowLayout {
                            Layout.fillWidth: true; spacing: 12
                            Item {
                                Layout.preferredWidth: 46; Layout.preferredHeight: 46
                                Avatar { visible: !root.isPool; onion: root.curContact ? root.curContact.onion : ""; pic: root.curContact ? (root.curContact.pic || "") : ""; size: 46 }
                                Image { visible: !root.isPool && !!root.curContact; width: 16; height: 16; x: 33; y: 33
                                    source: root.curContact ? root.orbFor(root.curContact.status, root.curContact.online) : "" }
                                Image { visible: root.isPool; anchors.fill: parent; source: root.share + "icons/group.png" }
                            }
                            ColumnLayout {
                                Layout.fillWidth: true; spacing: 0
                                PlasmaComponents.Label {
                                    text: root.isPool ? (root.curPool ? root.curPool.name : "")
                                                      : (root.curContact ? root.curContact.name + (root.curContact.verified ? "  ✓" : "") : "")
                                    color: root.text1; font.pixelSize: 18; font.weight: Font.DemiBold; elide: Text.ElideRight; Layout.fillWidth: true }
                                PlasmaComponents.Label {
                                    Layout.fillWidth: true; elide: Text.ElideRight; color: root.text2; font.pixelSize: 12
                                    text: root.isPool ? (root.curPool ? "Tidepool · " + root.curPool.members.map(m => m.name).join(", ") : "")
                                                      : (!root.curContact ? "" : !root.curContact.online ? "Offline · messages send when they're back"
                                                         : (root.curContact.status === "away" ? "Away" : root.curContact.status === "busy" ? "Busy" : "Online")
                                                           + (root.curContact.np ? "  ·  ♫ " + root.curContact.np : root.curContact.pm ? "  ·  " + root.curContact.pm : ""))
                                }
                            }
                            IconBtn { visible: !root.isPool; icon: "nudge"; tip: "Nudge (shakes their window)"; onClicked: root.nudge() }
                            IconBtn { visible: !root.isPool && !!root.curContact && !root.curContact.verified; icon: "contacts"; tip: "Verify it's really them"
                                onClicked: root.api({ cmd: "words", onion: root.curContact.onion }, function (r) { if (r.ok) { root.verifyWords = r.words; root.overlay = "verify" } }) }
                            IconBtn { icon: root.isPool ? "group" : "contacts"; tip: root.isPool ? "Leave this Tidepool" : "Remove or block"; onClicked: root.overlay = "remove" }
                            Pill { label: "Panic"; kind: "no"; onClicked: root.run("shoreline panic") }
                        }
                        Rectangle { Layout.fillWidth: true; height: 1; color: "#2696b9e1" }

                        // ----- messages -----
                        Rectangle {
                            Layout.fillWidth: true; Layout.fillHeight: true; radius: 12; clip: true
                            border.width: 1; border.color: "#2696b9e1"
                            gradient: Gradient {
                                GradientStop { position: 0; color: root.tone("#141b24", "#030405") }
                                GradientStop { position: 0.8; color: root.tone("#0e141b", "#000000") }
                                GradientStop { position: 1; color: Qt.rgba(root.glow.r, root.glow.g, root.glow.b, 0.10) }
                            }
                            PlasmaComponents.Label {
                                visible: root.lines.length === 0
                                anchors.centerIn: parent; width: parent.width * 0.7; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                                text: "No messages yet. Say hi, or drag a photo or file in here to send it."; color: "#7d8896" }
                            ListView {
                                id: chatList
                                anchors.fill: parent; anchors.margins: 10
                                spacing: 8; clip: true
                                model: root.lines
                                onCountChanged: Qt.callLater(positionViewAtEnd)
                                delegate: Item {
                                    id: ln
                                    required property var modelData
                                    readonly property bool mine: !!modelData.mine
                                    readonly property bool special: modelData.kind === "nudge" || modelData.kind === "sys"
                                    readonly property bool isFile: modelData.kind === "file" && !!modelData.file
                                    readonly property bool showName: !mine && root.isPool && !special
                                    readonly property var f: modelData.file || ({})
                                    readonly property bool isImage: isFile && String(f.mime || "").indexOf("image/") === 0 && String(f.path || "").length > 0
                                    width: ListView.view.width
                                    height: special ? pill.height + 4 : (showName ? who.implicitHeight + 2 : 0) + bubble.height + meta.implicitHeight + 4

                                    // nudges and notes: a small centred pill
                                    Rectangle {
                                        id: pill; visible: ln.special
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: Math.min(parent.width - 40, pillText.implicitWidth + 28); height: pillText.implicitHeight + 10; radius: height / 2
                                        color: ln.modelData.kind === "nudge" ? "#26ffd75a" : "#14ffffff"
                                        border.width: 1; border.color: ln.modelData.kind === "nudge" ? "#80ffd75a" : "#3396b9e1"
                                        PlasmaComponents.Label { id: pillText; anchors.centerIn: parent; width: Math.min(implicitWidth, parent.parent.width - 68)
                                            text: ln.modelData.text; elide: Text.ElideRight; font.pixelSize: 12
                                            color: ln.modelData.kind === "nudge" ? "#ffd75a" : root.text2 }
                                    }

                                    PlasmaComponents.Label { id: who; visible: ln.showName; x: 14; text: ln.modelData.name; color: root.glow; font.pixelSize: 11; font.weight: Font.DemiBold }

                                    Rectangle {
                                        id: bubble; visible: !ln.special
                                        readonly property real maxW: ln.width * 0.7
                                        y: ln.showName ? who.implicitHeight + 2 : 0
                                        width: ln.isFile ? Math.min(maxW, 320) : Math.min(maxW, measure.implicitWidth + 28)
                                        height: (ln.isFile ? card.implicitHeight : body.contentHeight) + 18
                                        x: ln.mine ? ln.width - width - 4 : 4
                                        radius: 16
                                        border.width: 1; border.color: ln.mine ? Qt.lighter(root.glow, 1.2) : "#4096b9e1"
                                        gradient: Gradient {
                                            GradientStop { position: 0; color: ln.mine ? Qt.lighter(root.glow, 1.15) : root.tone("#2c3642", "#151a21") }
                                            GradientStop { position: 0.5; color: ln.mine ? root.glow : root.tone("#222a34", "#0c1014") }
                                            GradientStop { position: 1; color: ln.mine ? Qt.darker(root.glow, 1.15) : root.tone("#1b222b", "#07090c") }
                                        }

                                        // unwrapped width, to size short messages snugly
                                        Text { id: measure; visible: false; textFormat: Text.RichText; font.pixelSize: 15; text: body.text }
                                        TextEdit {
                                            id: body; visible: !ln.isFile
                                            x: 14; y: 9; width: parent.width - 28
                                            readOnly: true; selectByMouse: true; wrapMode: TextEdit.Wrap
                                            textFormat: TextEdit.RichText; font.pixelSize: 15
                                            color: ln.mine ? "#03202c" : "white"
                                            selectionColor: ln.mine ? "#6603202c" : Qt.rgba(root.glow.r, root.glow.g, root.glow.b, 0.5)
                                            text: ln.isFile ? "" : root.render(ln.modelData.text, ln.mine ? "#02324a" : root.glow)
                                            onLinkActivated: (link) => root.askLink(link)
                                            HoverHandler { cursorShape: body.hoveredLink ? Qt.PointingHandCursor : Qt.IBeamCursor }
                                        }

                                        // a photo or file
                                        ColumnLayout {
                                            id: card; visible: ln.isFile
                                            x: 10; y: 9; width: parent.width - 20; spacing: 6
                                            Image {
                                                visible: ln.isImage
                                                Layout.fillWidth: true; Layout.preferredHeight: visible ? Math.min(220, Math.max(80, implicitHeight * width / Math.max(1, implicitWidth))) : 0
                                                source: ln.isImage ? "file://" + ln.f.path : ""
                                                fillMode: Image.PreserveAspectFit; asynchronous: true; sourceSize.width: 600
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.openFile(ln.f.path) }
                                            }
                                            RowLayout {
                                                Layout.fillWidth: true; spacing: 10
                                                Image { visible: !ln.isImage; source: root.share + "icons/file-transfer.png"; Layout.preferredWidth: 38; Layout.preferredHeight: 38 }
                                                ColumnLayout {
                                                    Layout.fillWidth: true; spacing: 0
                                                    PlasmaComponents.Label { text: ln.f.name || ""; elide: Text.ElideMiddle; Layout.fillWidth: true; font.weight: Font.DemiBold
                                                        color: ln.mine ? "#03202c" : "white" }
                                                    PlasmaComponents.Label {
                                                        font.pixelSize: 12; color: ln.mine ? "#0d4357" : root.text2
                                                        text: root.fmtSize(ln.f.size) + "  ·  " + (
                                                              ln.f.state === "offered" ? "Click Download to get it"
                                                            : ln.f.state === "downloading" ? "Downloading " + Math.floor(100 * (ln.f.got || 0) / Math.max(1, ln.f.size)) + "%"
                                                            : ln.f.state === "failed" ? "Couldn't download"
                                                            : ln.mine ? (ln.modelData.pending > 0 ? "Sending…" : "Sent") : "Saved in Downloads/Shoreline")
                                                    }
                                                }
                                            }
                                            Rectangle {
                                                visible: ln.f.state === "downloading"
                                                Layout.fillWidth: true; Layout.preferredHeight: 6; radius: 3; color: "#40000000"
                                                Rectangle { height: parent.height; radius: 3; color: root.glow; width: parent.width * (ln.f.got || 0) / Math.max(1, ln.f.size) }
                                            }
                                            PlasmaComponents.Label { visible: !!ln.f.cleaned; font.pixelSize: 11; color: ln.mine ? "#0d4357" : "#9fdcc0"
                                                text: "✓ Location and camera info removed" }
                                            RowLayout {
                                                spacing: 6
                                                Pill { visible: ln.f.state === "offered"; label: "Download"; kind: "go"; onClicked: root.api({ cmd: "file-accept", fid: ln.modelData.id }, root.loadConv) }
                                                Pill { visible: !!ln.f.path && (ln.f.state === "done" || ln.mine); label: "Open"; onClicked: root.openFile(ln.f.path) }
                                                Pill { visible: !!ln.f.path && ln.f.state === "done"; label: "Show in folder"; onClicked: root.run("dolphin --select " + root.q(ln.f.path)) }
                                            }
                                        }
                                    }
                                    PlasmaComponents.Label {
                                        id: meta; visible: !ln.special
                                        anchors.top: bubble.bottom; anchors.topMargin: 2
                                        x: ln.mine ? ln.width - width - 10 : 12
                                        font.pixelSize: 11; color: "#7d8896"
                                        text: root.fmtTime(ln.modelData.ts) + (ln.mine && !ln.isFile ? (ln.modelData.pending > 0 ? "  ·  Sending…" : "  ·  Delivered") : "")
                                    }
                                }
                            }

                            // drag & drop: files from My Files or the desktop
                            DropArea {
                                id: drop
                                anchors.fill: parent
                                onEntered: (d) => { d.accepted = d.hasUrls }
                                onDropped: (d) => { if (d.hasUrls) root.sendFiles(d.urls) }
                            }
                            Rectangle {
                                visible: drop.containsDrag
                                anchors.fill: parent; anchors.margins: 8; radius: 12
                                color: "#cc060a0f"; border.width: 3; border.color: root.glow
                                ColumnLayout {
                                    anchors.centerIn: parent; spacing: 8
                                    Image { source: root.share + "icons/send-files.png"; Layout.preferredWidth: 64; Layout.preferredHeight: 64; Layout.alignment: Qt.AlignHCenter }
                                    PlasmaComponents.Label { text: "Drop to send"; color: root.text1; font.pixelSize: 20; Layout.alignment: Qt.AlignHCenter }
                                    PlasmaComponents.Label { text: "Photos have their location and camera info removed first."; color: root.text2; Layout.alignment: Qt.AlignHCenter }
                                }
                            }
                        }

                        // emoticon picker
                        Glass {
                            visible: root.picker
                            Layout.preferredWidth: 420; Layout.preferredHeight: 128
                            GridLayout {
                                anchors.fill: parent; anchors.margins: 10; columns: 8; rowSpacing: 4; columnSpacing: 4
                                Repeater {
                                    model: root.emoticons
                                    delegate: MouseArea {
                                        id: em
                                        required property var modelData
                                        Layout.preferredWidth: 44; Layout.preferredHeight: 44
                                        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: { input.insert(input.cursorPosition, modelData.code); input.forceActiveFocus() }
                                        Accessible.role: Accessible.Button; Accessible.name: modelData.name
                                        PlasmaComponents.ToolTip { text: em.modelData.name + "   " + em.modelData.code; visible: em.containsMouse }
                                        Rectangle { anchors.fill: parent; radius: 8; color: em.containsMouse ? "#22ffffff" : "transparent" }
                                        Image { anchors.centerIn: parent; width: 32; height: 32; sourceSize.width: 64; sourceSize.height: 64
                                            source: root.share + "emoticons/" + em.modelData.name + ".svg" }
                                    }
                                }
                            }
                        }

                        // ----- composer: attach, emoticons, text, send -----
                        Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: Math.max(56, input.implicitHeight + 16); radius: 16
                            color: root.tone("#cc0a0e14", "#e6000000"); border.width: 1; border.color: input.activeFocus ? root.glow : "#4096b9e1"
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; spacing: 6
                                IconBtn { icon: "send-files"; tip: "Attach photos or files (or drag them in)"; onClicked: attachDialog.open() }
                                IconBtn { icon: "emoticons"; tip: "Emoticons"; on: root.picker; onClicked: root.picker = !root.picker }
                                PlasmaComponents.TextArea {
                                    id: input
                                    Layout.fillWidth: true; Layout.maximumHeight: 140
                                    wrapMode: TextEdit.Wrap; color: root.text1
                                    placeholderText: root.isPool ? "Message the Tidepool…   (Enter sends · Shift+Enter for a new line)"
                                                                 : "Type a message…   (Enter sends · Shift+Enter for a new line)"
                                    background: Item {}
                                    Keys.onReturnPressed: (e) => { if (e.modifiers & Qt.ShiftModifier) e.accepted = false; else if (root.send(input.text)) input.text = "" }
                                    Keys.onEnterPressed: { if (root.send(input.text)) input.text = "" }
                                }
                                MouseArea {
                                    Layout.preferredWidth: 96; Layout.preferredHeight: 40
                                    cursorShape: Qt.PointingHandCursor; onClicked: { if (root.send(input.text)) input.text = "" }
                                    Accessible.role: Accessible.Button; Accessible.name: "Send"
                                    Rectangle { anchors.fill: parent; radius: 20; border.width: 1; border.color: "#b3dcfaff"
                                        gradient: Gradient { GradientStop { position: 0; color: "white" } GradientStop { position: 0.45; color: root.glow } GradientStop { position: 1; color: root.deep } } }
                                    RowLayout { anchors.centerIn: parent; spacing: 6
                                        Image { source: root.share + "icons/send.png"; Layout.preferredWidth: 22; Layout.preferredHeight: 22 }
                                        PlasmaComponents.Label { text: "Send"; color: "#03202c"; font.weight: Font.DemiBold } }
                                }
                            }
                        }
                    }
                }
            }
        }

        // toast
        Glass {
            visible: root.toast.length > 0
            anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 22
            width: Math.min(420, tt.implicitWidth + 32); height: tt.implicitHeight + 24; z: 20
            PlasmaComponents.Label { id: tt; anchors.centerIn: parent; width: Math.min(388, implicitWidth); text: root.toast; color: root.text1; wrapMode: Text.WordWrap }
        }

        // ---------------- overlays ----------------
        Rectangle {
            anchors.fill: parent; visible: root.overlay.length > 0; color: root.tone("#b3060a0f", "#b3050f11"); z: 30
            MouseArea { anchors.fill: parent; onClicked: root.overlay = "" }

            // add a contact
            Glass {
                visible: root.overlay === "add"
                anchors.centerIn: parent; width: 620; height: addc.implicitHeight + 32
                MouseArea { anchors.fill: parent }
                ColumnLayout {
                    id: addc; anchors.fill: parent; anchors.margins: 16; spacing: 10
                    PlasmaComponents.Label { text: "Add a contact"; color: root.text1; font.pixelSize: 20; font.family: "Varela Round" }
                    RowLayout {
                        spacing: 14
                        Rectangle { visible: root.qrPath.length > 0; Layout.preferredWidth: 132; Layout.preferredHeight: 132; radius: 8; color: "#e8edf2"
                            Image { anchors.fill: parent; anchors.margins: 6; source: root.qrPath ? "file://" + root.qrPath : ""; sourceSize.width: 256; sourceSize.height: 256 } }
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 6
                            PlasmaComponents.Label { text: "Your Shoreline ID. Send it to a friend, or let them scan the code:"; color: root.text2; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                            TextEdit { id: myId; Layout.fillWidth: true; readOnly: true; selectByMouse: true; wrapMode: TextEdit.WrapAnywhere
                                text: st.me.id || "Still connecting to Tor…"; color: root.glow; font.family: "Noto Sans Mono"; font.pixelSize: 13 }
                            Pill { label: "Copy my ID"; onClicked: { myId.selectAll(); myId.copy(); myId.deselect(); root.showToast("Your Shoreline ID is copied.") } }
                        }
                    }
                    Rectangle { Layout.fillWidth: true; height: 1; color: "#40c8d2dc" }
                    PlasmaComponents.Label { text: "Your friend's Shoreline ID"; color: root.text1 }
                    Field { id: addId; Layout.fillWidth: true; placeholderText: "shoreline:…onion" }
                    RowLayout { spacing: 8
                        Field { id: addName; Layout.fillWidth: true; placeholderText: "Their name (just for you)" }
                        Field { id: addMsg; Layout.fillWidth: true; placeholderText: "Say hi (optional)" } }
                    PlasmaComponents.Label { text: "They'll get a request and have to accept. No phone number, no email."; color: root.text2; font.pixelSize: 12 }
                    RowLayout { spacing: 8
                        Pill { label: "Send request"; kind: "go"; icon: "add-contact"
                            onClicked: root.api({ cmd: "add", id: addId.text, name: addName.text, msg: addMsg.text }, function (r) {
                                if (r.ok) { root.overlay = ""; addId.text = ""; addName.text = ""; addMsg.text = ""; root.showToast("Request on its way. They'll show up once they accept."); root.poll() } }) }
                        Pill { label: "Close"; onClicked: root.overlay = "" } }
                }
            }

            // your picture
            Glass {
                visible: root.overlay === "picture"
                anchors.centerIn: parent; width: 600; height: picCol.implicitHeight + 32
                MouseArea { anchors.fill: parent }
                ColumnLayout {
                    id: picCol; anchors.fill: parent; anchors.margins: 16; spacing: 12
                    PlasmaComponents.Label { text: "Your picture"; color: root.text1; font.pixelSize: 20; font.family: "Varela Round" }
                    RowLayout {
                        spacing: 16
                        // the frame: drag to move the picture, scroll or slide to zoom
                        ColumnLayout {
                            spacing: 6
                            Rectangle {
                                Layout.preferredWidth: 204; Layout.preferredHeight: 204; radius: 16
                                color: "#0c1118"; border.width: 1; border.color: "#90c8d2dc"
                                Item {
                                    id: cropFrame
                                    anchors.centerIn: parent; width: 200; height: 200
                                    clip: true
                                    visible: root.picSrc.length > 0
                                    property real zoom: 1
                                    readonly property real cover: cropImg.implicitWidth > 0 ? Math.max(width / cropImg.implicitWidth, height / cropImg.implicitHeight) : 1
                                    function centre() { cropImg.x = (width - cropImg.width) / 2; cropImg.y = (height - cropImg.height) / 2 }
                                    function keepIn() {
                                        cropImg.x = Math.min(0, Math.max(width - cropImg.width, cropImg.x))
                                        cropImg.y = Math.min(0, Math.max(height - cropImg.height, cropImg.y))
                                    }
                                    onZoomChanged: {
                                        // zoom about the middle of the frame
                                        var cx = (width / 2 - cropImg.x) / cropImg.width, cy = (height / 2 - cropImg.y) / cropImg.height
                                        cropImg.width = cropImg.implicitWidth * cover * zoom; cropImg.height = cropImg.implicitHeight * cover * zoom
                                        cropImg.x = width / 2 - cx * cropImg.width; cropImg.y = height / 2 - cy * cropImg.height
                                        keepIn()
                                    }
                                    Image {
                                        id: cropImg
                                        source: root.picSrc
                                        autoTransform: true          // phone photos the right way up
                                        sourceSize.width: 1600; sourceSize.height: 1600
                                        asynchronous: true
                                        smooth: true; mipmap: true
                                        onStatusChanged: if (status === Image.Ready) {
                                            cropFrame.zoom = 1
                                            width = implicitWidth * cropFrame.cover; height = implicitHeight * cropFrame.cover
                                            cropFrame.centre()
                                        }
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                        drag.target: cropImg
                                        drag.minimumX: cropFrame.width - cropImg.width; drag.maximumX: 0
                                        drag.minimumY: cropFrame.height - cropImg.height; drag.maximumY: 0
                                        onWheel: (w) => { cropFrame.zoom = Math.max(1, Math.min(4, cropFrame.zoom * (w.angleDelta.y > 0 ? 1.1 : 1 / 1.1))) }
                                    }
                                }
                                // nothing being framed: the picture I have now (or the coloured square)
                                Avatar {
                                    anchors.centerIn: parent; visible: root.picSrc.length === 0
                                    onion: st.me.onion || "me"; pic: st.me.pic || ""; size: 180
                                }
                            }
                            PlasmaComponents.Slider {
                                Layout.preferredWidth: 204
                                visible: root.picSrc.length > 0
                                from: 1; to: 4; value: cropFrame.zoom
                                onMoved: cropFrame.zoom = value
                            }
                            PlasmaComponents.Label {
                                visible: root.picSrc.length > 0; Layout.preferredWidth: 204; horizontalAlignment: Text.AlignHCenter
                                text: "Drag to move · scroll to zoom"; color: root.text2; font.pixelSize: 11
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true; Layout.alignment: Qt.AlignTop; spacing: 8
                            Pill { label: "Choose a picture…"; icon: "send-files"; onClicked: picDialog.open() }
                            PlasmaComponents.Label { visible: root.picPresets.length > 0; text: "Or pick one of these:"; color: root.text2 }
                            Flow {
                                Layout.fillWidth: true; spacing: 6
                                Repeater {
                                    model: root.picPresets
                                    delegate: MouseArea {
                                        id: pz
                                        required property var modelData
                                        width: 52; height: 52; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: root.picSrc = "file://" + modelData.path
                                        Accessible.role: Accessible.Button; Accessible.name: modelData.label
                                        PlasmaComponents.ToolTip { text: pz.modelData.label; visible: pz.containsMouse }
                                        Rectangle {
                                            anchors.fill: parent; radius: 11; color: "#0c1118"
                                            border.width: pz.containsMouse || root.picSrc === "file://" + pz.modelData.path ? 2 : 1
                                            border.color: pz.containsMouse || root.picSrc === "file://" + pz.modelData.path ? root.glow : "#60c8d2dc"
                                            Image { anchors.fill: parent; anchors.margins: 3; source: "file://" + pz.modelData.path
                                                    sourceSize.width: 96; sourceSize.height: 96; fillMode: Image.PreserveAspectCrop; asynchronous: true }
                                        }
                                    }
                                }
                            }
                            PlasmaComponents.Label {
                                Layout.fillWidth: true; wrapMode: Text.WordWrap; color: root.text2; font.pixelSize: 12
                                text: "Your contacts and Tidepool members see this picture. It's made small and square first, "
                                      + "which also removes hidden photo info like where it was taken."
                                      + (st.me.mode === "session" ? " In a Private Session it's forgotten when the session ends." : "")
                            }
                        }
                    }
                    RowLayout { spacing: 8
                        Pill { label: "Use this picture"; kind: "go"; visible: root.picSrc.length > 0
                            onClicked: {
                                var out = st.me.picTemp
                                cropFrame.grabToImage(function (res) {
                                    if (!res.saveToFile(out)) { root.showToast("Couldn't save that picture. Try another one."); return }
                                    root.api({ cmd: "avatar", path: out }, function (r) {
                                        if (r.ok) { root.overlay = ""; root.picSrc = ""; root.showToast("Your new picture is on its way to your contacts."); root.poll() }
                                        else root.showToast(r.error || "That picture didn't work. Try another one.")
                                    })
                                }, Qt.size(128, 128))
                            } }
                        Pill { label: "Remove my picture"; kind: "no"; visible: root.picSrc.length === 0 && !!st.me.pic
                            onClicked: root.api({ cmd: "avatar", path: "" }, function () { root.overlay = ""; root.showToast("Picture removed."); root.poll() }) }
                        Item { Layout.fillWidth: true }
                        Pill { label: root.picSrc.length > 0 ? "Cancel" : "Close"; onClicked: { root.picSrc = ""; root.overlay = "" } } }
                }
            }

            // verify
            Glass {
                visible: root.overlay === "verify"
                anchors.centerIn: parent; width: 620; height: vc.implicitHeight + 32
                MouseArea { anchors.fill: parent }
                ColumnLayout {
                    id: vc; anchors.fill: parent; anchors.margins: 16; spacing: 12
                    PlasmaComponents.Label { text: "Verify " + (root.curContact ? root.curContact.name : ""); color: root.text1; font.pixelSize: 20; font.family: "Varela Round" }
                    PlasmaComponents.Label { text: "Meet up or call them. You'll both see four words. If they match, nobody is pretending to be them."
                        color: root.text2; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                    RowLayout { spacing: 10; Layout.fillWidth: true
                        Repeater { model: root.verifyWords
                            delegate: Rectangle { required property string modelData
                                Layout.fillWidth: true; Layout.preferredHeight: 54; radius: 12; border.width: 1; border.color: "#59c8d2dc"
                                gradient: Gradient { GradientStop { position: 0; color: "#2effffff" } GradientStop { position: 0.5; color: "#08ffffff" } GradientStop { position: 0.51; color: "#33000000" } GradientStop { position: 1; color: "#0affffff" } }
                                PlasmaComponents.Label { anchors.centerIn: parent; text: parent.modelData; color: "white"; font.pixelSize: 20; font.family: "Varela Round" } } } }
                    RowLayout { spacing: 8
                        Pill { label: "They match"; kind: "go"; onClicked: root.api({ cmd: "verify", onion: root.curContact.onion, yes: true }, function () { root.overlay = ""; root.showToast("Verified ✓"); root.poll() }) }
                        Pill { label: "They don't match"; kind: "no"; onClicked: { root.overlay = ""; root.showToast("Don't send anything private. Check the ID with them again.") } }
                        Pill { label: "Later"; onClicked: root.overlay = "" } }
                }
            }

            // new Tidepool
            Glass {
                visible: root.overlay === "pool"
                anchors.centerIn: parent; width: 520; height: Math.min(560, pc.implicitHeight + 32)
                MouseArea { anchors.fill: parent }
                ColumnLayout {
                    id: pc; anchors.fill: parent; anchors.margins: 16; spacing: 10
                    PlasmaComponents.Label { text: "New Tidepool"; color: root.text1; font.pixelSize: 20; font.family: "Varela Round" }
                    Field { id: poolName; Layout.fillWidth: true; placeholderText: "Name it (Lagoon crew, Study pool…)" }
                    PlasmaComponents.Label { text: "Who's in? (up to 11 friends)"; color: root.text2 }
                    Repeater {
                        model: st.contacts.filter(c => c.connected)
                        delegate: PlasmaComponents.CheckBox {
                            required property var modelData
                            text: modelData.name
                            checked: !!root.poolPicks[modelData.onion]
                            onToggled: { var p = Object.assign({}, root.poolPicks); if (checked) p[modelData.onion] = true; else delete p[modelData.onion]; root.poolPicks = p }
                        }
                    }
                    PlasmaComponents.Label { visible: st.contacts.filter(c => c.connected).length === 0; text: "Add a contact first. Tidepools are made from people in your Coves."
                        color: "#7d8896"; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                    RowLayout { spacing: 8
                        Pill { label: "Make Tidepool"; kind: "go"; icon: "group"
                            onClicked: root.api({ cmd: "pool-create", name: poolName.text, members: Object.keys(root.poolPicks) }, function (r) {
                                if (r.ok) { root.overlay = ""; poolName.text = ""; root.poll(); root.open(r.key) } }) }
                        Pill { label: "Cancel"; onClicked: root.overlay = "" } }
                }
            }

            // remove / leave
            Glass {
                visible: root.overlay === "remove"
                anchors.centerIn: parent; width: 460; height: rc.implicitHeight + 32
                MouseArea { anchors.fill: parent }
                ColumnLayout {
                    id: rc; anchors.fill: parent; anchors.margins: 16; spacing: 10
                    PlasmaComponents.Label { text: root.isPool ? "Leave this Tidepool?" : "Remove " + (root.curContact ? root.curContact.name : "") + "?"
                        color: root.text1; font.pixelSize: 18 }
                    PlasmaComponents.Label { text: root.isPool ? "The others will see that you left." : "Block also stops them from sending you new requests."
                        color: root.text2; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                    RowLayout { spacing: 8
                        Pill { label: root.isPool ? "Leave" : "Remove"; kind: "no"
                            onClicked: { if (root.isPool) root.api({ cmd: "pool-leave", gid: root.curKey.slice(2) }); else root.api({ cmd: "remove", onion: root.curKey.slice(2) })
                                         root.overlay = ""; root.curKey = ""; root.poll() } }
                        Pill { visible: !root.isPool; label: "Block"; kind: "no"
                            onClicked: { root.api({ cmd: "block", onion: root.curKey.slice(2) }); root.overlay = ""; root.curKey = ""; root.poll() } }
                        Pill { label: "Cancel"; onClicked: root.overlay = "" } }
                }
            }

            // a link: show where it really goes before opening it
            Glass {
                visible: root.overlay === "link"
                anchors.centerIn: parent; width: 560; height: lc.implicitHeight + 32
                MouseArea { anchors.fill: parent }
                ColumnLayout {
                    id: lc; anchors.fill: parent; anchors.margins: 16; spacing: 10
                    PlasmaComponents.Label { text: "Open this link?"; color: root.text1; font.pixelSize: 20; font.family: "Varela Round" }
                    PlasmaComponents.Label { text: "Check where it really goes. Links can look friendly and lead somewhere else."
                        color: root.text2; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                    TextEdit { id: linkText; Layout.fillWidth: true; readOnly: true; selectByMouse: true; wrapMode: TextEdit.WrapAnywhere
                        text: root.linkUrl; color: root.glow; font.family: "Noto Sans Mono"; font.pixelSize: 13 }
                    PlasmaComponents.Label { visible: root.isOnion(root.linkUrl); text: "This is a Tor site (.onion). It only opens in Tor Browser."
                        color: "#c9a2ff"; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                    RowLayout { spacing: 8
                        Pill { visible: !root.isOnion(root.linkUrl); label: "Open in Browser"; kind: "go"; onClicked: { Qt.openUrlExternally(root.linkUrl); root.overlay = "" } }
                        Pill { label: "Open in Tor Browser"; kind: root.isOnion(root.linkUrl) ? "go" : ""; onClicked: { root.run("veil-torbrowser " + root.q(root.linkUrl)); root.overlay = "" } }
                        Pill { label: "Copy link"; onClicked: { linkText.selectAll(); linkText.copy(); linkText.deselect(); root.showToast("Link copied."); root.overlay = "" } }
                        Pill { label: "Cancel"; onClicked: root.overlay = "" } }
                }
            }

            // settings
            Glass {
                visible: root.overlay === "settings"
                anchors.centerIn: parent; width: 480; height: sc.implicitHeight + 32
                MouseArea { anchors.fill: parent }
                ColumnLayout {
                    id: sc; anchors.fill: parent; anchors.margins: 16; spacing: 8
                    PlasmaComponents.Label { text: "Shoreline settings"; color: root.text1; font.pixelSize: 20; font.family: "Varela Round" }
                    RowLayout { PlasmaComponents.Label { text: "My name"; color: root.text1; Layout.preferredWidth: 110 }
                        Field { id: nameField; Layout.fillWidth: true; placeholderText: "Your name"
                            property string src: st.me.name
                            onSrcChanged: if (!activeFocus) text = src
                            Component.onCompleted: text = src
                            onEditingFinished: root.saveName(text) } }
                    RowLayout {
                        spacing: 8
                        PlasmaComponents.Label { text: "Chat colour"; color: root.text1; Layout.preferredWidth: 110 }
                        Repeater {
                            model: root.themes
                            delegate: MouseArea {
                                id: sw
                                required property var modelData
                                required property int index
                                implicitWidth: 28; implicitHeight: 28; cursorShape: Qt.PointingHandCursor
                                onClicked: root.setTheme(index)
                                Accessible.role: Accessible.RadioButton; Accessible.name: modelData.name; Accessible.checked: root.themeIndex === index
                                PlasmaComponents.ToolTip { text: sw.modelData.name; visible: sw.containsMouse }
                                hoverEnabled: true
                                Rectangle { anchors.fill: parent; radius: 14; border.width: 2; border.color: root.themeIndex === sw.index ? "white" : "#40ffffff"
                                    gradient: Gradient { GradientStop { position: 0; color: "white" } GradientStop { position: 0.45; color: sw.modelData.light } GradientStop { position: 1; color: sw.modelData.deep } } }
                            }
                        }
                    }
                    PlasmaComponents.CheckBox { text: "Save chat history on this computer"; checked: !!st.settings.history; enabled: st.me.mode !== "session"
                        onToggled: root.api({ cmd: "set", history: checked }) }
                    PlasmaComponents.CheckBox { text: "Show what I'm listening to in Lagoon"; checked: st.settings.nowplaying !== false
                        onToggled: root.api({ cmd: "set", nowplaying: checked }) }
                    PlasmaComponents.CheckBox { text: "Sign-in pop-ups and sounds"; checked: st.settings.signin_sounds !== false
                        onToggled: root.api({ cmd: "set", signin_sounds: checked }) }
                    PlasmaComponents.CheckBox { text: "Panic also wipes this session's messages"; checked: !!st.settings.wipe_on_panic
                        onToggled: root.api({ cmd: "set", wipe_on_panic: checked }) }
                    PlasmaComponents.Label { text: "Panic key: Ctrl+Shift+Space hides Shoreline and locks the screen."; color: root.text2; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                    RowLayout { spacing: 8
                        Pill { label: "Sign out"; onClicked: { root.run("shoreline stop"); root.overlay = "" } }
                        Pill { label: "Done"; kind: "go"; onClicked: { root.saveName(nameField.text); root.overlay = "" } } }
                }
            }
        }
    }
}
