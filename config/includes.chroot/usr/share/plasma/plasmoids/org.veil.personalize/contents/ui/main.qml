// Undertow Personalize: change Undertow's look and sound without editing files.
// Runs as its own window via `plasmawindowed org.veil.personalize`
// (launcher: veil-personalize). All changes go through the veil-settings helper.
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
    Plasmoid.icon: "preferences-desktop"

    // ---- state from `veil-settings get` ------------------------------------
    property var s: ({})
    property var wallpapers: []      // [{name, path, preview}]
    property int page: 0
    property string status: ""
    property bool confirmReset: false

    readonly property color text1: "#e8edf2"
    readonly property color text2: "#a3b1c0"
    readonly property var accents: [
        { id: "steel",    name: "Steel",    c: "#4a90d9" },
        { id: "lagoon",   name: "Lagoon",   c: "#20a4c4" },
        { id: "aurora",   name: "Aurora",   c: "#22aa74" },
        { id: "amethyst", name: "Amethyst", c: "#8660d6" },
        { id: "ember",    name: "Ember",    c: "#d67430" },
        { id: "rose",     name: "Rose",     c: "#ce527c" }
    ]
    readonly property color accent: {
        if (abyss) return "#1fb4dc"                     // Abyss always glows cyan
        for (var i = 0; i < accents.length; i++) if (accents[i].id === s["accent"]) return accents[i].c
        return "#4a90d9"
    }

    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            var out = data["stdout"] || ""
            var err = (data["stderr"] || "").trim()
            if (source === "veil-settings get") {
                var m = {}
                out.split("\n").forEach(function (l) { var i = l.indexOf("="); if (i > 0) m[l.slice(0, i)] = l.slice(i + 1) })
                root.s = m
            } else if (source === "veil-settings wallpapers") {
                var list = []
                out.split("\n").forEach(function (l) {
                    var f = l.split("\t"); if (f.length >= 2 && f[1]) list.push({ name: f[0], path: f[1], preview: f[2] || "" })
                })
                root.wallpapers = list
            } else if (source === "undertow-update check" || source === "undertow-update install") {
                var u = {}
                out.split("\n").forEach(function (l) { var i = l.indexOf("="); if (i > 0) u[l.slice(0, i)] = l.slice(i + 1) })
                var steps = out.split("\n").filter(l => /^(STEP|DONE|FAILED) /.test(l))
                if (source === "undertow-update install") {
                    var last = steps.length ? steps[steps.length - 1] : (err || out.trim().split("\n").pop() || "")
                    u.status = /^DONE /.test(last) ? "installed" : (u.status === "uptodate" ? "uptodate" : "error")
                    u.message = last.replace(/^(STEP|DONE|FAILED) /, "")
                }
                root.upd = u
                root.updBusy = ""
            } else {
                root.status = err.length ? err : "Saved ✓"
                statusTimer.restart()
                refreshSoon.restart()
            }
            disconnectSource(source)
        }
        function run(cmd) { connectSource(cmd) }
    }

    property var upd: ({})          // what undertow-update said: current, latest, status, notes, message
    property string updBusy: ""     // "", "check" or "install"
    function updCheck() { updBusy = "check"; exec.run("undertow-update check") }
    function updInstall() { updBusy = "install"; exec.run("undertow-update install") }

    function q(v) { return "'" + String(v).replace(/'/g, "'\\''") + "'" }
    function set(key, value) { root.status = "Applying…"; exec.run("veil-settings " + key + " " + q(value)) }
    function refresh() { exec.run("veil-settings get"); exec.run("veil-settings wallpapers") }
    function urlToPath(u) { return decodeURIComponent(String(u).replace(/^file:\/\//, "")) }

    Component.onCompleted: refresh()
    Timer { id: refreshSoon; interval: 700; onTriggered: exec.run("veil-settings get") }
    Timer { id: statusTimer; interval: 2500; onTriggered: root.status = "" }

    FileDialog {
        id: pictureDialog
        title: "Choose a picture for your wallpaper"
        nameFilters: ["Pictures (*.jpg *.jpeg *.png *.webp *.bmp)"]
        onAccepted: root.set("wallpaper", root.urlToPath(selectedFile))
    }
    FileDialog {
        id: songDialog
        title: "Choose your startup song"
        nameFilters: ["Music (*.mp3 *.ogg *.oga *.opus *.flac *.m4a *.wav)"]
        onAccepted: root.set("startup-music", root.urlToPath(selectedFile))
    }

    // ---- small reusable pieces -------------------------------------------
    component Pill: MouseArea {
        id: pill
        property string label
        property bool on: false
        signal picked()
        implicitWidth: Math.max(84, txt.implicitWidth + 28)
        implicitHeight: 32
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: picked()
        Accessible.role: Accessible.RadioButton
        Accessible.name: label
        Accessible.checked: on
        Rectangle {
            anchors.fill: parent; radius: 16
            border.width: 1
            border.color: pill.on ? Qt.lighter(root.accent, 1.3) : "#40c8d2dc"
            gradient: Gradient {
                GradientStop { position: 0.0; color: pill.on ? Qt.lighter(root.accent, 1.45) : (pill.containsMouse ? root.tone("#3a4552", "#101214") : root.tone("#2c343e", "#0c0e0f")) }
                GradientStop { position: 0.48; color: pill.on ? root.accent : root.tone("#232b35", "#0a0b0d") }
                GradientStop { position: 0.52; color: pill.on ? Qt.darker(root.accent, 1.35) : root.tone("#1b222b", "#08090a") }
                GradientStop { position: 1.0; color: pill.on ? root.accent : root.tone("#202832", "#090b0c") }
            }
        }
        PlasmaComponents.Label {
            id: txt
            anchors.centerIn: parent
            text: pill.label
            color: "white"
            font.weight: pill.on ? Font.DemiBold : Font.Normal
        }
    }

    component Choice: RowLayout {
        id: choice
        property string title
        property string hint: ""
        property string key
        property var options: []        // [{v, label}]
        Layout.fillWidth: true
        spacing: 16
        ColumnLayout {
            Layout.preferredWidth: 210
            spacing: 0
            PlasmaComponents.Label { text: choice.title; color: root.text1; font.weight: Font.DemiBold }
            PlasmaComponents.Label { visible: choice.hint.length > 0; text: choice.hint; color: root.text2
                font.pixelSize: Kirigami.Theme.smallFont.pixelSize; wrapMode: Text.WordWrap; Layout.fillWidth: true }
        }
        Flow {
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: choice.options
                delegate: Pill {
                    required property var modelData
                    label: modelData.label
                    on: root.s[choice.key] === modelData.v
                    onPicked: root.set(choice.key, modelData.v)
                }
            }
        }
    }

    component SectionTitle: Kirigami.Heading {
        level: 2
        color: root.text1
        Layout.bottomMargin: 4
    }

    // ---- window ------------------------------------------------------------
    fullRepresentation: Item {
        Layout.preferredWidth: 860
        Layout.preferredHeight: 600
        Layout.minimumWidth: 760
        Layout.minimumHeight: 520

        Rectangle { // graphite glass body
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: root.tone("#232b35", "#0a0b0d") }
                GradientStop { position: 1.0; color: root.tone("#121820", "#050608") }
            }
        }

        RowLayout {
            anchors.fill: parent
            spacing: 0

            // Sidebar
            Rectangle {
                Layout.preferredWidth: 210
                Layout.fillHeight: true
                color: root.tone("#1a2028", "#08080a")
                Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: "#30c8d2dc" }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 4

                    RowLayout {
                        Layout.bottomMargin: 12
                        spacing: 8
                        Kirigami.Icon { source: "veil-orb"; Layout.preferredWidth: 36; Layout.preferredHeight: 36 }
                        ColumnLayout {
                            spacing: 0
                            PlasmaComponents.Label { text: "Personalize"; color: root.text1; font.weight: Font.DemiBold; font.pixelSize: 17 }
                            PlasmaComponents.Label { text: "Make Undertow yours"; color: root.text2; font.pixelSize: Kirigami.Theme.smallFont.pixelSize }
                        }
                    }

                    Repeater {
                        model: [
                            { label: "Look", icon: "preferences-desktop-color" },
                            { label: "Wallpaper", icon: "preferences-desktop-wallpaper" },
                            { label: "Taskbar & Desktop", icon: "preferences-desktop" },
                            { label: "Sounds & Music", icon: "preferences-desktop-sound" },
                            { label: "More", icon: "preferences-system" }
                        ]
                        delegate: MouseArea {
                            id: nav
                            required property var modelData
                            required property int index
                            Layout.fillWidth: true
                            Layout.preferredHeight: 40
                            hoverEnabled: true
                            onClicked: root.page = index
                            Rectangle {
                                anchors.fill: parent; radius: 8
                                visible: root.page === nav.index || nav.containsMouse
                                color: root.page === nav.index ? Qt.rgba(0.29, 0.56, 0.85, 0.35) : "#14ffffff"
                                border.width: root.page === nav.index ? 1 : 0
                                border.color: root.accent
                            }
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 10; spacing: 10
                                Kirigami.Icon { source: nav.modelData.icon; Layout.preferredWidth: 22; Layout.preferredHeight: 22 }
                                PlasmaComponents.Label { text: nav.modelData.label; color: root.text1; Layout.fillWidth: true }
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }
                    PlasmaComponents.Label {
                        Layout.fillWidth: true
                        text: root.status
                        color: root.status.indexOf("✓") >= 0 ? "#5cffb0" : (root.status === "Applying…" ? root.text2 : "#ff8a7a")
                        wrapMode: Text.WordWrap
                    }
                }
            }

            // Pages
            Flickable {
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentHeight: pages.implicitHeight + 48
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                ColumnLayout {
                    id: pages
                    x: 24; y: 24
                    width: parent.width - 48
                    spacing: 18

                    // ---------- Look ----------
                    ColumnLayout {
                        visible: root.page === 0
                        Layout.fillWidth: true
                        spacing: 18
                        SectionTitle { text: "Look" }

                        // Theme: Graphite or Abyss
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 16
                            ColumnLayout {
                                Layout.preferredWidth: 210; spacing: 0
                                PlasmaComponents.Label { text: "Theme"; color: root.text1; font.weight: Font.DemiBold }
                                PlasmaComponents.Label { text: "Panels, windows, menus, apps and terminal"; color: root.text2
                                    font.pixelSize: Kirigami.Theme.smallFont.pixelSize; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                            }
                            Flow {
                                Layout.fillWidth: true
                                spacing: 14
                                Repeater {
                                    model: [
                                        { id: "graphite", name: "Graphite", hint: "Smoked glass, steel-blue light", pic: "VeilSlate" },
                                        { id: "abyss", name: "Abyss", hint: "True black, cyan and violet light", pic: "VeilNeonCurrent" }
                                    ]
                                    delegate: MouseArea {
                                        id: th
                                        required property var modelData
                                        readonly property bool current: (root.s["theme"] || "graphite") === modelData.id
                                        width: 200; height: 150
                                        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: root.set("theme", modelData.id)
                                        Accessible.role: Accessible.RadioButton
                                        Accessible.name: modelData.name + " theme"
                                        Accessible.checked: current
                                        Rectangle {
                                            anchors.fill: parent; radius: 12; clip: true
                                            color: th.modelData.id === "abyss" ? "#000000" : "#1c242e"
                                            border.width: th.current ? 3 : 1
                                            border.color: th.current ? (th.modelData.id === "abyss" ? "#7fe9ff" : root.accent) : (th.containsMouse ? "#a0c8d2dc" : "#40c8d2dc")
                                            Image {
                                                x: 3; y: 3; width: parent.width - 6; height: 96
                                                source: "file:///usr/share/wallpapers/" + th.modelData.pic + "/contents/screenshot.png"
                                                fillMode: Image.PreserveAspectCrop
                                            }
                                            Rectangle { // a slice of that look's panel glass under the picture
                                                x: 3; y: 99; width: parent.width - 6; height: 8
                                                gradient: Gradient {
                                                    GradientStop { position: 0; color: th.modelData.id === "abyss" ? "#2e3641" : "#6a7684" }
                                                    GradientStop { position: 1; color: th.modelData.id === "abyss" ? "#000000" : "#151b22" }
                                                }
                                            }
                                            ColumnLayout {
                                                x: 10; y: 110; spacing: 0
                                                PlasmaComponents.Label { text: th.modelData.name; color: "white"; font.weight: Font.DemiBold }
                                                PlasmaComponents.Label { text: th.modelData.hint; color: root.text2; font.pixelSize: Kirigami.Theme.smallFont.pixelSize }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 16
                            opacity: (root.s["theme"] || "graphite") === "abyss" ? 0.45 : 1
                            ColumnLayout {
                                Layout.preferredWidth: 210; spacing: 0
                                PlasmaComponents.Label { text: "Accent colour"; color: root.text1; font.weight: Font.DemiBold }
                                PlasmaComponents.Label { text: (root.s["theme"] || "graphite") === "abyss" ? "For Graphite. Abyss always glows cyan and violet."
                                                                                                          : "Selections, highlights and buttons"
                                    color: root.text2; font.pixelSize: Kirigami.Theme.smallFont.pixelSize; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                            }
                            Flow {
                                Layout.fillWidth: true
                                spacing: 12
                                Repeater {
                                    model: root.accents
                                    delegate: MouseArea {
                                        id: sw
                                        required property var modelData
                                        width: 64; height: 62
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.set("accent", modelData.id)
                                        Accessible.role: Accessible.RadioButton
                                        Accessible.name: modelData.name
                                        Rectangle {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            width: 38; height: 38; radius: 19
                                            border.width: root.s["accent"] === sw.modelData.id ? 3 : 1
                                            border.color: root.s["accent"] === sw.modelData.id ? "white" : "#60c8d2dc"
                                            gradient: Gradient {
                                                GradientStop { position: 0.0; color: Qt.lighter(sw.modelData.c, 1.6) }
                                                GradientStop { position: 0.5; color: sw.modelData.c }
                                                GradientStop { position: 1.0; color: Qt.darker(sw.modelData.c, 1.4) }
                                            }
                                        }
                                        PlasmaComponents.Label {
                                            anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter
                                            text: sw.modelData.name; color: root.text2; font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                                        }
                                    }
                                }
                            }
                        }

                        Choice { title: "Glass"; hint: "See-through, blurred panels and menus"; key: "glass"
                            options: [{ v: "on", label: "On" }, { v: "off", label: "Off (faster)" }] }
                        Choice { title: "Animations"; hint: "How windows and menus move"; key: "animations"
                            options: [{ v: "normal", label: "Normal" }, { v: "fast", label: "Fast" }, { v: "off", label: "Off" }] }
                        Choice { title: "Text size"; key: "text-size"
                            options: [{ v: "small", label: "Small" }, { v: "normal", label: "Normal" }, { v: "large", label: "Large" }] }
                        Choice { title: "Icons"; hint: "Undertow's glass tiles or KDE's Breeze"; key: "icons"
                            options: [{ v: "veil", label: "Undertow" }, { v: "breeze", label: "Breeze" }] }
                        Choice { title: "Terminal"; hint: "Konsole: see-through glass or solid"; key: "terminal"
                            options: [{ v: "glass", label: "Glass" }, { v: "solid", label: "Solid" }] }
                        Choice { title: "Terminal welcome"; hint: "Ω banner with system and privacy info"; key: "terminal-banner"
                            options: [{ v: "on", label: "Show" }, { v: "off", label: "Hide" }] }
                    }

                    // ---------- Wallpaper ----------
                    ColumnLayout {
                        visible: root.page === 1
                        Layout.fillWidth: true
                        spacing: 14
                        SectionTitle { text: "Wallpaper" }

                        GridLayout {
                            Layout.fillWidth: true
                            columns: 3
                            columnSpacing: 14
                            rowSpacing: 14
                            Repeater {
                                model: root.wallpapers
                                delegate: MouseArea {
                                    id: wp
                                    required property var modelData
                                    Layout.preferredWidth: 180
                                    Layout.preferredHeight: 128
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.set("wallpaper", modelData.path)
                                    readonly property bool current: root.s["wallpaper"] === modelData.path
                                    Rectangle {
                                        anchors.fill: parent; radius: 10
                                        color: "#10ffffff"
                                        border.width: wp.current ? 3 : 1
                                        border.color: wp.current ? root.accent : (wp.containsMouse ? "#a0c8d2dc" : "#40c8d2dc")
                                    }
                                    Image {
                                        x: 6; y: 6; width: parent.width - 12; height: 96
                                        source: wp.modelData.preview ? "file://" + wp.modelData.preview : ""
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                    }
                                    PlasmaComponents.Label {
                                        anchors.bottom: parent.bottom; anchors.bottomMargin: 5
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: wp.modelData.name; color: root.text1
                                        font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                                    }
                                }
                            }
                        }
                        Pill { label: "Choose your own picture…"; onPicked: pictureDialog.open() }

                        SectionTitle { text: "Screensaver"; Layout.topMargin: 14 }
                        Choice { title: "Screensaver"; hint: "Starts when you leave the computer alone, and shows behind the lock screen"; key: "screensaver"
                            options: [{ v: "bubbles", label: "Bubbles" }, { v: "aurora", label: "Aurora" }, { v: "jelly", label: "Jellyfish" },
                                      { v: "ribbons", label: "Glass Ribbons" }, { v: "random", label: "Mix them up" }, { v: "off", label: "Off" }] }
                        Choice { title: "Start after"; key: "screensaver-wait"
                            options: [{ v: "1", label: "1 minute" }, { v: "3", label: "3 minutes" }, { v: "5", label: "5 minutes" }, { v: "10", label: "10 minutes" }, { v: "30", label: "30 minutes" }] }
                        Choice { title: "Clock"; hint: "The time and date in the corner"; key: "screensaver-clock"
                            options: [{ v: "on", label: "Show" }, { v: "off", label: "Hide" }] }
                        Choice { title: "Lock screen"; hint: "The same moving scene behind the password box"; key: "screensaver-lock"
                            options: [{ v: "on", label: "Moving scene" }, { v: "off", label: "Wallpaper picture" }] }
                        Pill { label: "▶ Try it now (move the mouse to stop)"; enabled: root.s["screensaver"] !== "off"; opacity: enabled ? 1 : 0.5
                               onPicked: exec.run("veil-settings screensaver-preview") }
                    }

                    // ---------- Taskbar & Desktop ----------
                    ColumnLayout {
                        visible: root.page === 2
                        Layout.fillWidth: true
                        spacing: 18
                        SectionTitle { text: "Taskbar & Desktop" }
                        Choice { title: "Taskbar position"; key: "panel-position"
                            options: [{ v: "bottom", label: "Bottom" }, { v: "top", label: "Top" }] }
                        Choice { title: "Taskbar size"; key: "panel-size"
                            options: [{ v: "small", label: "Small" }, { v: "medium", label: "Medium" }, { v: "large", label: "Large" }] }
                        Choice { title: "Desktop widgets"; hint: "Clock, weather and photo frame on the right"; key: "widgets"
                            options: [{ v: "on", label: "Show" }, { v: "off", label: "Hide" }] }
                        Choice { title: "Lagoon Player opens as"; hint: "Full library, or just the screen, controls and equaliser"; key: "lagoon-size"
                            options: [{ v: "library", label: "Library" }, { v: "mini", label: "Mini" }] }
                    }

                    // ---------- Sounds & Music ----------
                    ColumnLayout {
                        visible: root.page === 3
                        Layout.fillWidth: true
                        spacing: 18
                        SectionTitle { text: "Sounds & Music" }
                        Choice { title: "Sound effects"; hint: "Undertow's water-drop and chime sounds"; key: "sounds"
                            options: [{ v: "on", label: "On" }, { v: "off", label: "Off" }] }
                        Choice { title: "Startup music"; hint: "Plays when you log in"; key: "startup"
                            options: [{ v: "on", label: "On" }, { v: "off", label: "Off" }] }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 16
                            ColumnLayout {
                                Layout.preferredWidth: 210; spacing: 0
                                PlasmaComponents.Label { text: "Startup song"; color: root.text1; font.weight: Font.DemiBold }
                                PlasmaComponents.Label {
                                    Layout.fillWidth: true; elide: Text.ElideMiddle
                                    text: root.s["startup-music"] === "default" || !root.s["startup-music"] ? "Undertow default" : root.s["startup-music"]
                                    color: root.text2; font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                                }
                            }
                            Flow {
                                Layout.fillWidth: true
                                spacing: 8
                                Pill { label: "Choose song…"; onPicked: songDialog.open() }
                                Pill { label: "Use default"; onPicked: root.set("startup-music", "default") }
                                Pill { label: "▶ Play it"; onPicked: exec.run("/usr/lib/veil/startup-sound") }
                            }
                        }
                        PlasmaComponents.Label {
                            Layout.fillWidth: true; wrapMode: Text.WordWrap; color: root.text2
                            text: "To add songs to Lagoon Player, put them in your Music folder."
                        }
                    }

                    // ---------- More ----------
                    ColumnLayout {
                        visible: root.page === 4
                        Layout.fillWidth: true
                        spacing: 16
                        SectionTitle { text: "More" }

                        // ----- Updates -----
                        Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: updCol.implicitHeight + 28; radius: 12
                            color: root.tone("#141c25", "#05070a"); border.width: 1
                            border.color: root.upd.status === "available" ? root.accent : "#4096b9e1"
                            ColumnLayout {
                                id: updCol; anchors.fill: parent; anchors.margins: 14; spacing: 8
                                RowLayout {
                                    spacing: 12
                                    Kirigami.Icon { source: "veil-orb"; Layout.preferredWidth: 40; Layout.preferredHeight: 40 }
                                    ColumnLayout {
                                        spacing: 0; Layout.fillWidth: true
                                        PlasmaComponents.Label { text: "Updates"; color: root.text1; font.weight: Font.DemiBold; font.pixelSize: 16 }
                                        PlasmaComponents.Label {
                                            color: root.text2; wrapMode: Text.WordWrap; Layout.fillWidth: true
                                            text: root.updBusy === "check" ? "Checking for a new Undertow…"
                                                : root.updBusy === "install" ? "Installing… this can take a few minutes. Keep Undertow on."
                                                : root.upd.status === "available" ? "Undertow " + root.upd.latest + " is available (you have " + root.upd.current + ")."
                                                : root.upd.status === "uptodate" ? "You're up to date: Undertow " + root.upd.current + "."
                                                : root.upd.status === "installed" ? root.upd.message
                                                : root.upd.message ? root.upd.message
                                                : "Undertow checks once a day and lets you know when there's something new. Updates are signed: only real Undertow updates are accepted."
                                        }
                                    }
                                    PlasmaComponents.BusyIndicator { visible: root.updBusy.length > 0; Layout.preferredWidth: 28; Layout.preferredHeight: 28 }
                                }
                                PlasmaComponents.Label {
                                    visible: root.upd.status === "available" && !!root.upd.notes
                                    text: String(root.upd.notes || "").replace(/^- /, "• ").replace(/ - \*\*/g, "\n• **")
                                    textFormat: Text.MarkdownText; color: root.text1; wrapMode: Text.WordWrap; Layout.fillWidth: true
                                    font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                                }
                                RowLayout {
                                    spacing: 8
                                    Pill { label: "Check for updates"; visible: root.upd.status !== "available" && !root.updBusy; onPicked: root.updCheck() }
                                    Pill { label: "Install Undertow " + (root.upd.latest || ""); on: true; visible: root.upd.status === "available" && !root.updBusy; onPicked: root.updInstall() }
                                    Pill { label: "Restart now"; on: true; visible: root.upd.status === "installed"; onPicked: exec.run("qdbus6 org.kde.LogoutPrompt /LogoutPrompt promptReboot") }
                                }
                            }
                        }
                        PlasmaComponents.Label {
                            Layout.fillWidth: true; wrapMode: Text.WordWrap; color: root.text2
                            text: "Privacy levels live in the shield on the taskbar. For deeper changes, KDE's System Settings has everything:"
                        }
                        Flow {
                            Layout.fillWidth: true
                            spacing: 8
                            Pill { label: "Colours"; onPicked: exec.run("systemsettings kcm_colors") }
                            Pill { label: "Window effects"; onPicked: exec.run("systemsettings kcm_kwin_effects") }
                            Pill { label: "Keyboard shortcuts"; onPicked: exec.run("systemsettings kcm_keys") }
                            Pill { label: "Displays"; onPicked: exec.run("systemsettings kcm_kscreen") }
                            Pill { label: "All settings"; onPicked: exec.run("systemsettings") }
                        }
                        Item { Layout.preferredHeight: 12 }
                        RowLayout {
                            spacing: 12
                            Pill {
                                label: root.confirmReset ? "Click again to reset" : "Reset Undertow's look to default"
                                on: root.confirmReset
                                onPicked: {
                                    if (root.confirmReset) { root.confirmReset = false; exec.run("veil-settings reset") }
                                    else { root.confirmReset = true; resetTimer.restart() }
                                }
                                Timer { id: resetTimer; interval: 4000; onTriggered: root.confirmReset = false }
                            }
                            PlasmaComponents.Label { text: "Your files and apps aren't touched."; color: root.text2 }
                        }
                    }
                }
            }
        }
    }
}
