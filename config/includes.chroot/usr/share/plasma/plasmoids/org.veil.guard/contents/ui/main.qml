// Undertow Guard: Undertow's protection centre.
// Runs as its own window via `veil-guard` (plasmawindowed org.veil.guard).
// Everything goes through the veil-guard command.
import QtQuick
import QtQuick.Layouts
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
    Plasmoid.icon: "org.veil.guard"

    readonly property color text1: "#e8edf2"
    readonly property color text2: "#a3b1c0"
    readonly property color good: "#5cffb0"
    readonly property color warn: "#ffd75a"
    readonly property color bad: "#ff7a6b"
    readonly property color accent: root.tone("#8fbbe8", "#7fe9ff")

    property var checks: []          // [{status,key,title,detail,fix}]
    property int score: -1
    property var st: ({ downloads: "off", usb: "off", sandbox: "off" })
    property string status: ""
    property string busy: ""         // "", "score", "integrity", "audit", or a key being switched
    property string toolTitle: "Tools"
    property var results: []         // [{kind,text,sub}]

    // ---------- plumbing ----------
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
            if (cb) cb(data["stdout"] || "", data["stderr"] || "", data["exit code"])
        }
    }
    function run(cmd, cb) { seq += 1; var src = cmd + " #" + seq; if (cb) callbacks[src] = cb; exec.connectSource(src) }
    function tabs(l) { return l.split("\t") }

    function refresh() {
        busy = busy || "score"
        run("veil-guard state", function (out) {
            var m = {}
            out.split("\n").forEach(function (l) { var i = l.indexOf("="); if (i > 0) m[l.slice(0, i)] = l.slice(i + 1) })
            root.st = m
        })
        run("veil-guard score", function (out) {
            var list = []
            out.split("\n").forEach(function (l) {
                var f = root.tabs(l)
                if (f[0] === "SCORE") root.score = parseInt(f[1])
                else if (f.length >= 4) list.push({ status: f[0], key: f[1], title: f[2], detail: f[3], fix: f[4] || "" })
            })
            root.checks = list
            if (root.busy === "score") root.busy = ""
        })
    }
    function switchTo(key, on) {
        busy = key
        status = (on ? "Turning on " : "Turning off ") + key + "…"
        run("veil-guard " + (on ? "on " : "off ") + key, function (out, err) {
            root.status = (out + err).trim().split("\n").pop() || "Done."
            root.busy = ""; statusTimer.restart(); root.refresh()
        })
    }
    function checkFiles() {
        busy = "integrity"; toolTitle = "System files"; results = [{ kind: "INFO", text: "Checking every system file… this takes a minute or two.", sub: "" }]
        run("veil-guard integrity", function (out) {
            var r = [], n = 0
            out.split("\n").forEach(function (l) {
                var f = root.tabs(l)
                if (f[0] === "SUMMARY") n = parseInt(f[1])
                else if (f[0] === "OK") r.push({ kind: "OK", text: f[2], sub: "" })
                else if (f[0] === "BAD") r.push({ kind: "BAD", text: f[1], sub: f[2] })
                else if (f[0] === "INFO") r.push({ kind: "INFO", text: f[2], sub: "" })
            })
            if (n > 0) r.unshift({ kind: "WARN", text: n + " file" + (n === 1 ? "" : "s") + " differ from what was shipped",
                sub: "Usually this is an update or a setting you changed. If you didn't expect it, run veil-doctor or ask for help." })
            root.results = r; root.busy = ""
        })
    }
    function audit() {
        busy = "audit"; toolTitle = "Deep audit"; results = [{ kind: "INFO", text: "Auditing the system with Lynis… about a minute.", sub: "" }]
        run("veil-guard audit", function (out, err) {
            var r = [], idx = ""
            out.split("\n").forEach(function (l) {
                var f = root.tabs(l)
                if (f[0] === "INDEX") idx = f[1]
                else if (f[0] === "TESTS") r.push({ kind: "INFO", text: f[1] + " tests run", sub: "" })
                else if (f[0] === "WARN") r.push({ kind: "BAD", text: f[2], sub: f[1] })
                else if (f[0] === "TIP") r.push({ kind: "WARN", text: f[2], sub: f[1] })
            })
            if (idx) r.unshift({ kind: "OK", text: "Hardening score: " + idx + " / 100",
                sub: "Lynis is strict and built for servers: 65+ is good for a desktop. Tips below are optional." })
            else r.unshift({ kind: "INFO", text: (out + err).trim() || "The audit didn't run.", sub: "" })
            root.results = r; root.busy = ""
        })
    }

    Component.onCompleted: refresh()
    Timer { id: statusTimer; interval: 5000; onTriggered: root.status = "" }
    Timer { interval: 15000; running: true; repeat: true; onTriggered: if (!root.busy) root.refresh() }

    // ---------- pieces ----------
    component Glass: Rectangle {
        radius: 12
        border.width: 1; border.color: "#66c8d2dc"
        gradient: Gradient {
            GradientStop { position: 0.0; color: root.tone("#3a4552", "#101214") }
            GradientStop { position: 0.07; color: root.tone("#252d37", "#0b0c0d") }
            GradientStop { position: 1.0; color: root.tone("#141a21", "#060708") }
        }
        Rectangle {
            x: 1; y: 1; width: parent.width - 2; height: Math.min(30, parent.height / 3); radius: parent.radius - 1
            gradient: Gradient { GradientStop { position: 0; color: "#2effffff" } GradientStop { position: 1; color: "#00ffffff" } }
        }
    }
    component GlassButton: MouseArea {
        id: gb
        property string label
        property bool hot: false
        property bool enabledLook: true
        implicitWidth: gl.implicitWidth + 28; implicitHeight: 30
        hoverEnabled: true; cursorShape: enabledLook ? Qt.PointingHandCursor : Qt.ArrowCursor
        Accessible.role: Accessible.Button; Accessible.name: label
        opacity: enabledLook ? 1 : 0.5
        Rectangle {
            anchors.fill: parent; radius: height / 2; scale: gb.pressed ? 0.96 : 1
            border.width: 1; border.color: gb.hot ? root.tone("#cfe6ff", "#ccf6ff") : "#60c8d2dc"
            gradient: Gradient {
                GradientStop { position: 0.0; color: gb.hot ? root.tone("#b9d6f2", "#c6f1fb") : (gb.containsMouse ? root.tone("#56616f", "#18191b") : root.tone("#46515e", "#141517")) }
                GradientStop { position: 0.49; color: gb.hot ? root.tone("#4a90d9", "#45ceec") : root.tone("#2c343e", "#0c0e0f") }
                GradientStop { position: 0.51; color: gb.hot ? root.tone("#2f6db0", "#20abca") : root.tone("#1e252e", "#090a0b") }
                GradientStop { position: 1.0; color: gb.hot ? root.tone("#4a90d9", "#45ceec") : root.tone("#2a323c", "#0c0d0f") }
            }
        }
        PlasmaComponents.Label { id: gl; anchors.centerIn: parent; text: gb.label; color: "white" }
    }
    component Toggle: MouseArea {
        id: tg
        property bool on: false
        property bool working: false
        implicitWidth: 64; implicitHeight: 28
        cursorShape: Qt.PointingHandCursor
        Accessible.role: Accessible.CheckBox; Accessible.checked: on
        Rectangle {
            anchors.fill: parent; radius: height / 2
            border.width: 1; border.color: tg.on ? "#a0ffd9" : "#60c8d2dc"
            gradient: Gradient {
                GradientStop { position: 0; color: tg.on ? "#2a8a63" : root.tone("#1a2028", "#08080a") }
                GradientStop { position: 1; color: tg.on ? "#5cffb0" : root.tone("#2c343e", "#0c0e0f") }
            }
            Rectangle {
                width: parent.height - 6; height: width; radius: width / 2; y: 3
                x: tg.on ? parent.width - width - 3 : 3
                Behavior on x { NumberAnimation { duration: 140 } }
                gradient: Gradient { GradientStop { position: 0; color: "white" } GradientStop { position: 0.6; color: "#a3b1c0" } GradientStop { position: 1; color: root.tone("#3a4552", "#101214") } }
            }
            PlasmaComponents.Label {
                anchors.verticalCenter: parent.verticalCenter
                x: tg.on ? 9 : parent.width - width - 9
                text: tg.working ? "…" : (tg.on ? "ON" : "OFF"); font.pixelSize: 10; font.weight: Font.DemiBold
                color: tg.on ? "#05301f" : root.text2
            }
        }
    }
    component Dot: Rectangle {
        property string s
        width: 12; height: 12; radius: 6
        color: s === "PASS" || s === "OK" ? root.good : (s === "WARN" ? root.warn : (s === "INFO" ? root.accent : root.bad))
        border.width: 2; border.color: Qt.rgba(color.r, color.g, color.b, 0.35)
    }

    // ---------- window ----------
    fullRepresentation: Item {
        Layout.preferredWidth: 940; Layout.preferredHeight: 680
        Layout.minimumWidth: 820; Layout.minimumHeight: 600

        Rectangle {
            anchors.fill: parent
            gradient: Gradient { GradientStop { position: 0; color: root.tone("#151d28", "#070809") } GradientStop { position: 1; color: root.tone("#0c1118", "#040506") } }
        }

        ColumnLayout {
            anchors.fill: parent; anchors.margins: 16; spacing: 12

            // ----- header -----
            RowLayout {
                Layout.fillWidth: true; spacing: 14
                Kirigami.Icon { source: "org.veil.guard"; Layout.preferredWidth: 52; Layout.preferredHeight: 52 }
                ColumnLayout {
                    spacing: 0; Layout.fillWidth: true
                    PlasmaComponents.Label { text: "Undertow Guard"; color: root.text1; font.pixelSize: 26; font.family: "Varela Round" }
                    PlasmaComponents.Label { text: "Your protection at a glance. Green is good; anything else has a Fix button."; color: root.text2 }
                }
                Item {
                    Layout.preferredWidth: 96; Layout.preferredHeight: 96
                    Canvas {
                        id: ring; anchors.fill: parent
                        property int v: root.score
                        onVChanged: requestPaint()
                        onPaint: {
                            var c = getContext("2d"); c.reset()
                            var r = width / 2 - 7
                            c.lineWidth = 9; c.lineCap = "round"
                            c.strokeStyle = "rgba(0,0,0,0.55)"; c.beginPath(); c.arc(width / 2, height / 2, r, 0, Math.PI * 2); c.stroke()
                            if (v < 0) return
                            c.strokeStyle = v >= 85 ? "#5cffb0" : (v >= 60 ? "#ffd75a" : "#ff7a6b")
                            c.beginPath(); c.arc(width / 2, height / 2, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * v / 100); c.stroke()
                        }
                    }
                    ColumnLayout {
                        anchors.centerIn: parent; spacing: -4
                        PlasmaComponents.Label { Layout.alignment: Qt.AlignHCenter; text: root.score < 0 ? "…" : root.score; color: root.text1; font.pixelSize: 26; font.weight: Font.DemiBold }
                        PlasmaComponents.Label { Layout.alignment: Qt.AlignHCenter; color: root.text2; font.pixelSize: 10
                            text: root.score < 0 ? "checking" : (root.score >= 85 ? "great" : (root.score >= 60 ? "good" : "needs care")) }
                    }
                }
            }

            // ----- the three switches -----
            RowLayout {
                Layout.fillWidth: true; spacing: 12
                Repeater {
                    model: [
                        { key: "downloads", title: "Downloads guard", desc: "Programs in Downloads and on USB sticks can't start by themselves. Right-click one → Run anyway if you trust it." },
                        { key: "usb", title: "USB guard", desc: "New USB devices are blocked until you click Allow. Stops fake keyboards (BadUSB)." },
                        { key: "sandbox", title: "App sandboxes", desc: "Firefox, Lagoon and Flash games are walled off from the rest of your files." }
                    ]
                    delegate: Glass {
                        id: card
                        required property var modelData
                        readonly property bool isOn: root.st[modelData.key] === "on"
                        Layout.fillWidth: true; Layout.preferredHeight: 112
                        border.color: isOn ? "#805cffb0" : "#66c8d2dc"
                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 12; spacing: 4
                            RowLayout {
                                Layout.fillWidth: true
                                PlasmaComponents.Label { text: card.modelData.title; color: root.text1; font.weight: Font.DemiBold; Layout.fillWidth: true }
                                Toggle { on: card.isOn; working: root.busy === card.modelData.key
                                    onClicked: if (!root.busy) root.switchTo(card.modelData.key, !card.isOn) }
                            }
                            PlasmaComponents.Label { text: card.modelData.desc; color: root.text2; wrapMode: Text.WordWrap
                                Layout.fillWidth: true; Layout.fillHeight: true; font.pixelSize: Kirigami.Theme.smallFont.pixelSize }
                        }
                    }
                }
            }

            // ----- checkup + tools -----
            RowLayout {
                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 12

                Glass {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 12; spacing: 6
                        RowLayout {
                            Layout.fillWidth: true
                            PlasmaComponents.Label { text: "Checkup"; color: root.text1; font.pixelSize: 16; Layout.fillWidth: true }
                            PlasmaComponents.BusyIndicator { visible: root.busy === "score"; Layout.preferredWidth: 22; Layout.preferredHeight: 22 }
                            GlassButton { label: "Check again"; onClicked: root.refresh() }
                        }
                        ListView {
                            Layout.fillWidth: true; Layout.fillHeight: true
                            clip: true; spacing: 2
                            model: root.checks
                            delegate: Rectangle {
                                id: chk
                                required property var modelData
                                required property int index
                                width: ListView.view.width; height: Math.max(46, col.implicitHeight + 12)
                                radius: 8; color: index % 2 ? "#08ffffff" : "transparent"
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; spacing: 10
                                    Dot { s: chk.modelData.status }
                                    ColumnLayout {
                                        id: col; Layout.fillWidth: true; spacing: 0
                                        PlasmaComponents.Label { text: chk.modelData.title; color: root.text1; font.weight: Font.DemiBold }
                                        PlasmaComponents.Label { text: chk.modelData.detail; color: root.text2; wrapMode: Text.WordWrap; Layout.fillWidth: true
                                            font.pixelSize: Kirigami.Theme.smallFont.pixelSize }
                                    }
                                    GlassButton { visible: chk.modelData.fix.length > 0 && chk.modelData.status !== "PASS"; label: "Fix"; hot: true
                                        onClicked: if (!root.busy) root.switchTo(chk.modelData.fix, true) }
                                }
                            }
                        }
                    }
                }

                Glass {
                    Layout.preferredWidth: 340; Layout.fillHeight: true
                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 12; spacing: 8
                        PlasmaComponents.Label { text: root.toolTitle; color: root.text1; font.pixelSize: 16 }
                        RowLayout {
                            spacing: 8
                            GlassButton { label: "Check system files"; enabledLook: !root.busy; onClicked: if (!root.busy) root.checkFiles() }
                            GlassButton { label: "Deep audit"; enabledLook: !root.busy; onClicked: if (!root.busy) root.audit() }
                        }
                        PlasmaComponents.Label {
                            visible: root.results.length === 0
                            Layout.fillWidth: true; wrapMode: Text.WordWrap; color: root.text2
                            font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                            text: "Check system files: makes sure no program or setting has been secretly changed since Undertow was built.\n\nDeep audit: a thorough security inspection with Lynis, scored out of 100.\n\nNeither one sends anything over the internet."
                        }
                        RowLayout {
                            visible: root.busy === "integrity" || root.busy === "audit"
                            PlasmaComponents.BusyIndicator { Layout.preferredWidth: 22; Layout.preferredHeight: 22 }
                            PlasmaComponents.Label { text: "Working…"; color: root.text2 }
                        }
                        ListView {
                            Layout.fillWidth: true; Layout.fillHeight: true
                            clip: true; spacing: 6
                            model: root.results
                            delegate: RowLayout {
                                id: res
                                required property var modelData
                                width: ListView.view.width; spacing: 8
                                Dot { s: res.modelData.kind; Layout.alignment: Qt.AlignTop; Layout.topMargin: 4 }
                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 0
                                    PlasmaComponents.Label { text: res.modelData.text; color: root.text1; wrapMode: Text.WrapAnywhere; Layout.fillWidth: true }
                                    PlasmaComponents.Label { visible: res.modelData.sub.length > 0; text: res.modelData.sub; color: root.text2
                                        wrapMode: Text.WordWrap; Layout.fillWidth: true; font.pixelSize: Kirigami.Theme.smallFont.pixelSize }
                                }
                            }
                        }
                    }
                }
            }

            PlasmaComponents.Label {
                Layout.fillWidth: true; elide: Text.ElideRight
                text: root.status.length ? root.status : "Turning a protection off asks for your password (on the live USB it's: live)."
                color: root.status.length ? root.accent : root.text2
                font.pixelSize: Kirigami.Theme.smallFont.pixelSize
            }
        }
    }
}
