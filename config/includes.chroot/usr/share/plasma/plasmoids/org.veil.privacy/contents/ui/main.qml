// Undertow privacy shield: taskbar widget showing the current privacy level,
// with a popup to switch between Everyday, Private and Private Session.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: root

    // Graphite or Abyss? Abyss is the theme with a true black background; this follows it live.
    readonly property bool abyss: Kirigami.Theme.backgroundColor.hslLightness < 0.06
    function tone(g, a) { return abyss ? a : g }

    property string mode: "everyday"   // everyday | private | session
    property bool live: false
    property string tor: "off"         // off | starting | on
    property string message: ""
    property string camera: "on"       // on | off
    property string mic: "on"          // on | off | unknown
    property int torPct: 0
    property string bridges: "off"     // off | snowflake | obfs4 | custom
    property var builtinBridges: []    // which built-in kinds this copy of Undertow has
    property string vault: "unsupported" // unsupported | none | locked | unlocked
    property bool busy: false

    readonly property var bridgeChoices: {
        var c = [{ kind: "off", label: "Off: connect directly" }]
        if (builtinBridges.indexOf("snowflake") >= 0) c.push({ kind: "snowflake", label: "Snowflake" })
        if (builtinBridges.indexOf("obfs4") >= 0) c.push({ kind: "obfs4", label: "obfs4 (built-in)" })
        if (bridges === "custom") c.push({ kind: "custom", label: "Your own bridges" })
        c.push({ kind: "paste", label: "Paste your own…" })
        return c
    }
    function bridgeIndex() {
        for (var i = 0; i < bridgeChoices.length; i++) if (bridgeChoices[i].kind === bridges) return i
        return 0
    }

    readonly property var info: ({
        "everyday": { label: "Everyday", icon: "security-high",
                      text: "Trackers and ads blocked, encrypted lookups, no telemetry. Full speed." },
        "private":  { label: "Private", icon: "security-high",
                      text: "Everyday, plus the Browser opens Tor Browser so sites can't see where you are." },
        "session":  { label: "Private Session", icon: "security-high",
                      text: "Everything goes through Tor and is forgotten when you shut down." }
    })

    readonly property color good: "#5cffb0"
    readonly property color warn: "#ffd166"

    Plasmoid.icon: info[mode].icon
    Plasmoid.status: PlasmaCore.Types.ActiveStatus
    toolTipMainText: "Privacy: " + info[mode].label
    toolTipSubText: mode === "session"
        ? (tor === "on" ? "Connected to Tor" : "Connecting to Tor… " + torPct + "%")
        : info[mode].text
    preferredRepresentation: compactRepresentation

    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            var out = (data["stdout"] || "").trim()
            var err = (data["stderr"] || "").trim()
            if (source.indexOf("veil-privacy status") === 0) {
                var m = out.match(/mode=(\w+)/); if (m) root.mode = m[1]
                var l = out.match(/live=(\d)/); if (l) root.live = l[1] === "1"
                var t = out.match(/tor=(\w+)/); if (t) root.tor = t[1]
                var tp = out.match(/torpct=(\d+)/); if (tp) root.torPct = parseInt(tp[1])
                var b = out.match(/bridges=(\w+)/); if (b) root.bridges = b[1]
            } else if (source.indexOf("veil-privacy bridges status") === 0) {
                var bi = out.match(/builtin=([\w,]+)/)
                if (bi) root.builtinBridges = bi[1] === "none" ? [] : bi[1].split(",")
            } else if (source.indexOf("veil-vault status") === 0) {
                var v = out.match(/vault=(\w+)/); if (v) root.vault = v[1]
            } else if (source.indexOf("veil-privacy bridges ") === 0 || source.indexOf("veil-vault ") === 0) {
                root.busy = false
                if (err.length && data["exit code"] !== 0) root.message = err
            } else if (source.indexOf("veil-devices status") === 0) {
                var c = out.match(/camera=(\w+)/); if (c) root.camera = c[1]
                var mm = out.match(/mic=(\w+)/); if (mm) root.mic = mm[1]
            } else if (err.length) {
                root.message = err
            }
            disconnectSource(source)
        }
        function run(cmd) { connectSource(cmd) }
    }

    function refresh() {
        exec.run("veil-privacy status"); exec.run("veil-devices status"); exec.run("veil-vault status")
    }
    function setBridges(kind) {
        root.message = ""
        if (kind === root.bridges) return
        root.busy = true
        exec.run("veil-privacy bridges " + (kind === "paste" ? "paste" : kind))
        refreshSoon.restart()
    }
    function vaultDo(what) {
        root.message = ""
        root.busy = true
        exec.run("veil-vault " + what)
        if (what !== "lock") root.expanded = false
        refreshSoon.restart()
    }
    function setDevice(dev, on) {
        root.message = ""
        exec.run("veil-devices " + dev + " " + (on ? "on" : "off"))
        refreshSoon.restart()
    }
    function choose(newMode) {
        root.message = ""
        if (newMode === "session") {
            exec.run("veil-privacy session")
        } else {
            exec.run("veil-privacy set " + newMode)
        }
        refreshSoon.restart()
    }

    Timer { interval: 4000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.refresh() }
    Timer { id: refreshSoon; interval: 600; onTriggered: root.refresh() }
    Component.onCompleted: exec.run("veil-privacy bridges status")

    compactRepresentation: MouseArea {
        Layout.minimumWidth: row.implicitWidth
        Layout.preferredWidth: row.implicitWidth + Kirigami.Units.smallSpacing * 2
        hoverEnabled: true
        onClicked: root.expanded = !root.expanded

        Rectangle {
            anchors.fill: parent
            anchors.margins: 3
            radius: height / 2
            color: Qt.rgba(1, 1, 1, parent.containsMouse ? 0.12 : 0.06)
            border.width: 1
            border.color: root.mode === "session" && root.tor !== "on" ? root.warn : Qt.rgba(0.36, 1, 0.69, 0.45)
        }
        RowLayout {
            id: row
            anchors.centerIn: parent
            spacing: Kirigami.Units.smallSpacing
            Kirigami.Icon {
                source: root.info[root.mode].icon
                color: root.good
                isMask: true
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
            }
            PlasmaComponents.Label {
                text: root.info[root.mode].label
                color: root.mode === "session" && root.tor !== "on" ? root.warn : root.good
                font.pixelSize: Kirigami.Theme.smallFont.pixelSize
            }
        }
    }

    fullRepresentation: PlasmaExtras.Representation {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 20
        Layout.preferredHeight: column.implicitHeight + Kirigami.Units.largeSpacing * 2

        ColumnLayout {
            id: column
            anchors.fill: parent
            anchors.margins: Kirigami.Units.largeSpacing
            spacing: Kirigami.Units.largeSpacing

            RowLayout {
                spacing: Kirigami.Units.smallSpacing
                Kirigami.Icon { source: "security-high"; color: root.good; isMask: true
                    Layout.preferredWidth: Kirigami.Units.iconSizes.medium; Layout.preferredHeight: Kirigami.Units.iconSizes.medium }
                Kirigami.Heading { level: 3; text: root.mode === "session" && root.tor !== "on" ? "Connecting to Tor… " + root.torPct + "%" : "You’re protected" }
            }

            PlasmaComponents.Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                opacity: 0.8
                text: root.mode === "session"
                    ? "A Private Session is running. It ends, and everything is wiped, when you shut down."
                    : "Pick how private you want to be. You can change this any time."
            }

            Repeater {
                model: ["everyday", "private", "session"]
                delegate: PlasmaComponents.ItemDelegate {
                    required property string modelData
                    Layout.fillWidth: true
                    enabled: root.mode !== "session" && (modelData !== "session" || root.live)
                    highlighted: root.mode === modelData
                    onClicked: root.choose(modelData)
                    contentItem: ColumnLayout {
                        spacing: 2
                        PlasmaComponents.Label {
                            text: root.info[modelData].label + (root.mode === modelData ? "  ✓" : "")
                            font.weight: Font.DemiBold
                        }
                        PlasmaComponents.Label {
                            Layout.fillWidth: true
                            wrapMode: Text.WordWrap
                            opacity: 0.75
                            font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                            text: modelData === "session" && !root.live
                                  ? "Available when Undertow runs from the USB stick."
                                  : root.info[modelData].text
                        }
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; height: 1; color: Qt.rgba(1, 1, 1, 0.12) }

            Repeater {
                model: [
                    { id: "camera", label: "Camera", icon: "camera-web" },
                    { id: "mic", label: "Microphone", icon: "audio-input-microphone" }
                ]
                delegate: RowLayout {
                    required property var modelData
                    readonly property bool isOn: (modelData.id === "camera" ? root.camera : root.mic) !== "off"
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing
                    Kirigami.Icon { source: modelData.icon; Layout.preferredWidth: Kirigami.Units.iconSizes.small; Layout.preferredHeight: Kirigami.Units.iconSizes.small }
                    PlasmaComponents.Label {
                        Layout.fillWidth: true
                        text: modelData.label + (isOn ? "" : " · off")
                        color: isOn ? Kirigami.Theme.textColor : root.good
                    }
                    PlasmaComponents.Switch {
                        checked: isOn
                        onToggled: root.setDevice(modelData.id, checked)
                        Accessible.name: modelData.label
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; height: 1; color: Qt.rgba(1, 1, 1, 0.12) }

            // ---- Tor bridges: for networks that block Tor ----
            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                Kirigami.Icon { source: "network-vpn"; Layout.preferredWidth: Kirigami.Units.iconSizes.small; Layout.preferredHeight: Kirigami.Units.iconSizes.small }
                PlasmaComponents.Label { text: "Tor bridges"; Layout.fillWidth: true }
                PlasmaComponents.ComboBox {
                    id: bridgeBox
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 10
                    enabled: !root.busy
                    model: root.bridgeChoices
                    textRole: "label"
                    currentIndex: root.bridgeIndex()
                    onActivated: (index) => {
                        root.setBridges(root.bridgeChoices[index].kind)
                        // keep showing the real setting (e.g. if pasting was cancelled)
                        currentIndex = Qt.binding(() => root.bridgeIndex())
                    }
                    Accessible.name: "Tor bridges"
                }
            }
            PlasmaComponents.Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                opacity: 0.7
                font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                text: root.mode === "session"
                    ? (root.tor === "on" ? "Only needed if Tor won't connect, for example where Tor is blocked."
                                         : "Stuck connecting? Your network may block Tor: try Snowflake.")
                    : "Used by Private Session, if your network blocks Tor. (In Private mode, Tor Browser has its own bridge setting.)"
            }

            // ---- Unsafe Browser: sign in to hotel / café Wi-Fi during a Private Session ----
            PlasmaComponents.Button {
                Layout.fillWidth: true
                visible: root.mode === "session"
                icon.name: "org.veil.unsafe-browser"
                text: "Sign in to Wi-Fi (Unsafe Browser)"
                onClicked: { exec.run("veil-unsafe-browser"); root.expanded = false }
            }

            // ---- Encrypted Vault on the USB stick ----
            RowLayout {
                Layout.fillWidth: true
                visible: root.vault !== "unsupported"
                spacing: Kirigami.Units.smallSpacing
                Kirigami.Icon { source: root.vault === "unlocked" ? "folder-unlocked" : "folder-encrypted"
                    Layout.preferredWidth: Kirigami.Units.iconSizes.small; Layout.preferredHeight: Kirigami.Units.iconSizes.small }
                PlasmaComponents.Label {
                    Layout.fillWidth: true
                    text: "Vault" + (root.vault === "unlocked" ? " · open" : root.vault === "locked" ? " · locked" : "")
                    color: root.vault === "unlocked" ? root.good : Kirigami.Theme.textColor
                }
                PlasmaComponents.Button {
                    enabled: !root.busy
                    text: root.vault === "none" ? "Set up…" : root.vault === "locked" ? "Unlock…" : "Open"
                    onClicked: root.vaultDo(root.vault === "none" ? "create" : root.vault === "locked" ? "unlock" : "open")
                }
                PlasmaComponents.Button {
                    visible: root.vault === "unlocked"
                    enabled: !root.busy
                    icon.name: "object-locked"
                    text: "Lock"
                    onClicked: root.vaultDo("lock")
                }
            }

            Rectangle { Layout.fillWidth: true; height: 1; color: Qt.rgba(1, 1, 1, 0.12) }

            PlasmaComponents.Button {
                Layout.fillWidth: true
                icon.name: "security-high"
                text: "Undertow Guard: USB, downloads, sandboxes…"
                onClicked: { exec.run("veil-guard"); root.expanded = false }
            }

            PlasmaComponents.Label {
                Layout.fillWidth: true
                visible: root.message.length > 0
                wrapMode: Text.WordWrap
                color: "#ff8a7a"
                text: root.message
            }
        }
    }
}
