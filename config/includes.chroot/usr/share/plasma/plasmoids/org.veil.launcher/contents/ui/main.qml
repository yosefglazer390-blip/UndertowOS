// Undertow Start: a glass, two-column start menu in the mid-2000s style.
// Left: search, pinned apps, all apps. Right: user tile, places, power.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: root

    // Graphite or Abyss? Abyss is the theme with a true black background; this follows it live.
    readonly property bool abyss: Kirigami.Theme.backgroundColor.hslLightness < 0.06
    function tone(g, a) { return abyss ? a : g }

    // ---- data ------------------------------------------------------------
    property var apps: []            // [{path, name, icon, desc, id}]
    property string userName: ""
    property string home: ""
    property bool showAll: false
    property string query: ""

    readonly property var pinnedIds: [
        "org.veil.browser.desktop", "org.kde.dolphin.desktop", "org.veil.lagoon.desktop", "org.veil.shoreline.desktop",
        "org.kde.gwenview.desktop", "mpv.desktop", "org.kde.kwrite.desktop",
        "org.veil.flash.desktop", "org.kde.konsole.desktop", "org.kde.kcalc.desktop", "org.kde.discover.desktop"
    ]

    readonly property var pinned: apps.filter(a => pinnedIds.indexOf(a.id) >= 0)
        .sort((a, b) => pinnedIds.indexOf(a.id) - pinnedIds.indexOf(b.id))
    readonly property var results: {
        var q = query.trim().toLowerCase()
        if (!q.length) return showAll ? apps : pinned
        return apps.filter(a => a.name.toLowerCase().indexOf(q) >= 0 || a.desc.toLowerCase().indexOf(q) >= 0)
    }

    readonly property color accent: root.tone("#8fbbe8", "#7fe9ff")
    readonly property color textColor: "#e8edf2"
    readonly property color mist: "#a3b1c0"

    Plasmoid.icon: "veil-orb"
    toolTipMainText: "Start"
    toolTipSubText: "Apps, files and power"

    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            var out = data["stdout"] || ""
            if (source === "veil-apps list") {
                var list = []
                out.split("\n").forEach(function (line) {
                    var f = line.split("\t")
                    if (f.length < 2 || !f[1]) return
                    list.push({ path: f[0], name: f[1], icon: f[2] || "application-x-executable",
                                desc: f[3] || "", id: f[0].split("/").pop() })
                })
                root.apps = list
            } else if (source === "veil-apps user") {
                var u = out.trim().split("\t")
                root.userName = u[0] || ""
                root.home = u[1] || ""
            }
            disconnectSource(source)
        }
        function run(cmd) { connectSource(cmd) }
    }

    function shellQuote(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'" }
    function launch(app) { exec.run("veil-apps launch " + shellQuote(app.path)); root.expanded = false }
    function runCmd(cmd) { exec.run(cmd); root.expanded = false }
    function openPlace(sub) { Qt.openUrlExternally("file://" + root.home + (sub ? "/" + sub : "")); root.expanded = false }
    function reload() { exec.run("veil-apps list"); exec.run("veil-apps user") }

    Component.onCompleted: reload()
    onExpandedChanged: {
        if (expanded) { reload(); query = ""; showAll = false }
    }

    // ---- the orb in the taskbar -----------------------------------------
    compactRepresentation: MouseArea {
        id: orbArea
        Layout.minimumWidth: height
        Layout.preferredWidth: height
        hoverEnabled: true
        onClicked: root.expanded = !root.expanded

        Rectangle { // hover glow
            anchors.centerIn: parent
            width: parent.height * 1.05; height: width; radius: width / 2
            color: root.tone("#4a90d9", "#45ceec")
            opacity: orbArea.containsMouse || root.expanded ? 0.35 : 0
            Behavior on opacity { NumberAnimation { duration: 150 } }
        }
        Kirigami.Icon {
            anchors.fill: parent
            anchors.margins: 1
            source: "veil-orb"
            scale: orbArea.pressed ? 0.92 : 1
        }
    }

    // ---- the menu ---------------------------------------------------------
    fullRepresentation: Item {
        id: menu
        Layout.preferredWidth: 600
        Layout.preferredHeight: 560
        Layout.minimumWidth: 600
        Layout.minimumHeight: 560

        Keys.onEscapePressed: root.expanded = false

        // Glass body
        Rectangle {
            anchors.fill: parent
            radius: 12
            border.width: 1
            border.color: "#80c8d2dc"
            gradient: Gradient {
                GradientStop { position: 0.0; color: root.tone("#f23a4552", "#f2101214") }
                GradientStop { position: 0.07; color: root.tone("#f2232b35", "#f20a0b0d") }
                GradientStop { position: 1.0; color: root.tone("#f8121820", "#f8050608") }
            }
            Rectangle { // top sheen
                x: 1; y: 1; width: parent.width - 2; height: 46; radius: 11
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#38ffffff" }
                    GradientStop { position: 1.0; color: "#00ffffff" }
                }
            }
        }

        RowLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 12

            // ---------- left column: search + apps ----------
            ColumnLayout {
                Layout.preferredWidth: 340
                Layout.fillHeight: true
                spacing: 8

                PlasmaComponents.TextField {
                    id: search
                    Layout.fillWidth: true
                    placeholderText: "Search apps"
                    focus: true
                    text: root.query
                    onTextChanged: root.query = text
                    Keys.onReturnPressed: if (root.results.length) root.launch(root.results[0])
                    Keys.onDownPressed: list.forceActiveFocus()
                    Component.onCompleted: forceActiveFocus()
                }

                PlasmaComponents.Label {
                    text: root.query.length ? "Results" : (root.showAll ? "All apps" : "Pinned")
                    color: root.mist
                    font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                    font.letterSpacing: 1
                }

                ListView {
                    id: list
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    model: root.results
                    keyNavigationEnabled: true
                    highlightMoveDuration: 0
                    readonly property bool big: !root.showAll && !root.query.length
                    delegate: MouseArea {
                        id: row
                        required property var modelData
                        required property int index
                        width: list.width
                        height: list.big ? 48 : 34
                        hoverEnabled: true
                        onClicked: root.launch(modelData)
                        Keys.onReturnPressed: root.launch(modelData)

                        Rectangle {
                            anchors.fill: parent
                            radius: 6
                            visible: row.containsMouse || list.currentIndex === row.index && list.activeFocus
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: root.tone("#664a90d9", "#6645ceec") }
                                GradientStop { position: 1.0; color: root.tone("#333d6fa3", "#3333a0b9") }
                            }
                            border.width: 1; border.color: root.tone("#668fbbe8", "#6695e3f5")
                        }
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 10
                            Kirigami.Icon {
                                source: row.modelData.icon
                                Layout.preferredWidth: list.big ? 36 : 24
                                Layout.preferredHeight: list.big ? 36 : 24
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0
                                PlasmaComponents.Label {
                                    Layout.fillWidth: true
                                    text: row.modelData.name
                                    color: root.textColor
                                    elide: Text.ElideRight
                                }
                                PlasmaComponents.Label {
                                    Layout.fillWidth: true
                                    visible: list.big && row.modelData.desc.length > 0
                                    text: row.modelData.desc
                                    color: root.mist
                                    font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }
                    PlasmaComponents.Label {
                        anchors.centerIn: parent
                        visible: list.count === 0
                        text: root.apps.length ? "No apps match “" + root.query + "”" : "Loading apps…"
                        color: root.mist
                    }
                }

                // All apps toggle
                MouseArea {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34
                    visible: !root.query.length
                    hoverEnabled: true
                    onClicked: root.showAll = !root.showAll
                    Rectangle {
                        anchors.fill: parent; radius: 17
                        color: parent.containsMouse ? root.tone("#264a90d9", "#2645ceec") : "#14ffffff"
                        border.width: 1; border.color: "#40c8d2dc"
                    }
                    PlasmaComponents.Label {
                        anchors.centerIn: parent
                        text: root.showAll ? "◂  Back to pinned" : "All apps  ▸"
                        color: root.textColor
                    }
                }
            }

            // divider
            Rectangle {
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#00c8d2dc" }
                    GradientStop { position: 0.5; color: "#66c8d2dc" }
                    GradientStop { position: 1.0; color: "#00c8d2dc" }
                }
            }

            // ---------- right column: user, places, power ----------
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 4

                // User tile
                ColumnLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 4
                    Kirigami.Icon {
                        Layout.alignment: Qt.AlignHCenter
                        source: "user-identity"
                        Layout.preferredWidth: 72
                        Layout.preferredHeight: 72
                    }
                    PlasmaComponents.Label {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.userName
                        color: root.textColor
                        font.weight: Font.DemiBold
                    }
                }
                Item { Layout.preferredHeight: 6 }

                Repeater {
                    model: [
                        { label: "My Files",  icon: "system-file-manager",     place: "" },
                        { label: "Documents", icon: "folder-documents",        place: "Documents" },
                        { label: "Pictures",  icon: "folder-pictures",         place: "Pictures" },
                        { label: "Music",     icon: "folder-music",            place: "Music" },
                        { label: "Downloads", icon: "folder-download",         place: "Downloads" },
                        { label: "App Store", icon: "system-software-install", cmd: "plasma-discover" },
                        { label: "Personalize", icon: "preferences-desktop",     cmd: "veil-personalize" },
                        { label: "Undertow Guard", icon: "security-high",           cmd: "veil-guard" },
                        { label: "Settings",  icon: "preferences-system",      cmd: "systemsettings" }
                    ]
                    delegate: MouseArea {
                        id: place
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        hoverEnabled: true
                        onClicked: modelData.cmd ? root.runCmd(modelData.cmd) : root.openPlace(modelData.place)
                        Rectangle {
                            anchors.fill: parent; radius: 6
                            visible: place.containsMouse
                            color: root.tone("#264a90d9", "#2645ceec"); border.width: 1; border.color: root.tone("#558fbbe8", "#5595e3f5")
                        }
                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 8; spacing: 10
                            Kirigami.Icon { source: place.modelData.icon; Layout.preferredWidth: 24; Layout.preferredHeight: 24 }
                            PlasmaComponents.Label { text: place.modelData.label; color: root.textColor; Layout.fillWidth: true }
                        }
                    }
                }

                Item { Layout.fillHeight: true }

                // Power: glossy Shut down pill + small Restart / Log out / Lock
                MouseArea {
                    id: shutdown
                    Layout.fillWidth: true
                    Layout.preferredHeight: 38
                    hoverEnabled: true
                    onClicked: root.runCmd("veil-apps power shutdown")
                    Rectangle {
                        anchors.fill: parent; radius: 19
                        border.width: 1; border.color: root.tone("#0c1118", "#040506")
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: shutdown.containsMouse ? "#ffc2b8" : "#ffb3a6" }
                            GradientStop { position: 0.48; color: "#f0574a" }
                            GradientStop { position: 0.52; color: "#b8211a" }
                            GradientStop { position: 1.0; color: "#e8463a" }
                        }
                    }
                    PlasmaComponents.Label {
                        anchors.centerIn: parent
                        text: "Shut down"
                        color: "white"
                        font.weight: Font.DemiBold
                        style: Text.Raised; styleColor: "#60000000"
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Repeater {
                        model: [ { label: "Restart", a: "restart" }, { label: "Log out", a: "logout" }, { label: "Lock", a: "lock" } ]
                        delegate: MouseArea {
                            id: small
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredHeight: 30
                            hoverEnabled: true
                            onClicked: root.runCmd("veil-apps power " + modelData.a)
                            Rectangle {
                                anchors.fill: parent; radius: 15
                                border.width: 1; border.color: "#60c8d2dc"
                                gradient: Gradient {
                                    GradientStop { position: 0.0; color: small.containsMouse ? "#a3aebb" : "#8d98a6" }
                                    GradientStop { position: 0.48; color: root.tone("#566270", "#181a1c") }
                                    GradientStop { position: 0.52; color: root.tone("#2c343e", "#0c0e0f") }
                                    GradientStop { position: 1.0; color: root.tone("#3f4955", "#121315") }
                                }
                            }
                            PlasmaComponents.Label {
                                anchors.centerIn: parent
                                text: small.modelData.label
                                color: "white"
                                font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                            }
                        }
                    }
                }
            }
        }
    }
}
