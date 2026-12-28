// Welcome to Undertow: the first-run setup. Opens once, the first time you log in to an
// installed Undertow (launcher: undertow-welcome), and stays in the Start menu as
// "Welcome to Undertow" for later. Every choice applies right away, through the same
// helpers Personalize uses (veil-settings, veil-privacy).
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation
    Plasmoid.icon: "veil-orb"

    readonly property bool abyss: Kirigami.Theme.backgroundColor.hslLightness < 0.06
    function tone(g, a) { return abyss ? a : g }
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
        if (s.theme === "abyss") return "#1fb4dc"
        for (var i = 0; i < accents.length; i++) if (accents[i].id === s.accent) return accents[i].c
        return "#4a90d9"
    }

    // ---- the steps ----
    readonly property var steps: [
        { id: "hello",   label: "Welcome" },
        { id: "you",     label: "About you" },
        { id: "look",    label: "Your look" },
        { id: "privacy", label: "Privacy" },
        { id: "extras",  label: "Extras" },
        { id: "done",    label: "All set" }
    ]
    property int page: 0
    function go(i) {
        if (page === 1 && i !== 1) saveName()
        page = Math.max(0, Math.min(steps.length - 1, i))
    }

    // ---- state ----
    property var s: ({})               // from veil-settings get
    property var wallpapers: []        // [{name, path, preview}]
    property var faces: []             // avatar pictures
    property string realName: ""
    property string savedName: ""
    property string face: ""
    property string privacy: "everyday"
    property bool live: false
    property bool miniOnDesktop: false
    property string note: ""

    // ---- running helpers ----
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
            if (cb) cb(data["stdout"] || "", (data["stderr"] || "").trim(), data["exit code"])
        }
    }
    function run(cmd, cb) {
        seq += 1
        var src = cmd + " #" + seq
        if (cb) callbacks[src] = cb
        exec.connectSource(src)
    }
    function q(v) { return "'" + String(v).replace(/'/g, "'\\''") + "'" }

    function loadSettings() {
        run("veil-settings get", function (out) {
            var m = {}
            out.split("\n").forEach(function (l) { var i = l.indexOf("="); if (i > 0) m[l.slice(0, i)] = l.slice(i + 1) })
            root.s = m
        })
    }
    function set(key, value) {
        var m = Object.assign({}, s); m[key] = value; s = m          // show it straight away
        run("veil-settings " + key + " " + q(value), function () { refreshSoon.restart() })
    }
    Timer { id: refreshSoon; interval: 600; onTriggered: root.loadSettings() }

    Component.onCompleted: {
        loadSettings()
        run("veil-settings wallpapers", function (out) {
            var list = []
            out.split("\n").forEach(function (l) {
                var f = l.split("\t"); if (f.length >= 2 && f[1]) list.push({ name: f[0], path: f[1], preview: f[2] || "" })
            })
            root.wallpapers = list
        })
        run("undertow-welcome info", function (out) {
            var m = {}
            out.split("\n").forEach(function (l) { var i = l.indexOf("="); if (i > 0) m[l.slice(0, i)] = l.slice(i + 1) })
            root.realName = m.name || ""; root.savedName = root.realName
            root.face = m.face || ""
            root.live = m.live === "1"
            root.faces = (m.faces || "").split("|").filter(function (x) { return x.length > 0 })
        })
        run("veil-privacy status", function (out) {
            var mm = out.match(/mode=(\w+)/); if (mm) root.privacy = mm[1]
        })
    }

    function saveName() {
        var n = realName.trim()
        if (!n.length || n === savedName) return
        savedName = n
        run("undertow-welcome set-name " + q(n), function (o, err) { if (err.length) root.note = err })
    }
    function setFace(path) {
        face = path
        run("undertow-welcome set-face " + q(path), function (o, err) { if (err.length) root.note = err })
    }
    function setPrivacy(mode) {
        privacy = mode
        run("veil-privacy set " + mode, function (o, err) { if (err.length) root.note = err })
    }
    function finish() {
        saveName()
        if (miniOnDesktop) run("lagoon-engine desktop-mini")
        run("undertow-welcome done")
    }

    // ---- reusable pieces ----
    component Glass: Rectangle {
        radius: 12
        border.width: 1
        border.color: "#66c8d2dc"
        gradient: Gradient {
            GradientStop { position: 0.0; color: root.tone("#cc3a4552", "#e6101214") }
            GradientStop { position: 0.07; color: root.tone("#cc252d37", "#e60b0c0d") }
            GradientStop { position: 1.0; color: root.tone("#cc141a21", "#e6060708") }
        }
        Rectangle {
            x: 1; y: 1; width: parent.width - 2; height: Math.min(40, parent.height / 3); radius: parent.radius - 1
            gradient: Gradient { GradientStop { position: 0.0; color: "#30ffffff" } GradientStop { position: 1.0; color: "#00ffffff" } }
        }
    }

    // a glossy pill button, like the installer's
    component GelButton: MouseArea {
        id: gb
        property string label
        property bool primary: false
        implicitWidth: gl.implicitWidth + 44
        implicitHeight: 36
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Accessible.role: Accessible.Button
        Accessible.name: label
        Rectangle {
            anchors.fill: parent; radius: height / 2
            scale: gb.pressed ? 0.97 : 1
            border.width: 1; border.color: gb.primary ? "#bff0ff" : "#5aa9cc"
            gradient: Gradient {
                GradientStop { position: 0.0; color: gb.primary ? (gb.containsMouse ? "#dff8ff" : "#c4f1ff") : (gb.containsMouse ? "#a3adb9" : "#8d98a6") }
                GradientStop { position: 0.5; color: gb.primary ? (gb.containsMouse ? "#5fd3ff" : "#3fc8ff") : (gb.containsMouse ? "#5f6b79" : "#566270") }
                GradientStop { position: 0.51; color: gb.primary ? "#2a90b8" : "#2c343e" }
                GradientStop { position: 1.0; color: gb.primary ? "#38b0de" : "#3f4955" }
            }
        }
        PlasmaComponents.Label {
            id: gl; anchors.centerIn: parent; text: gb.label
            color: gb.primary ? "#03202c" : "white"; font.weight: Font.DemiBold
        }
    }

    // a choice card (theme, privacy level)
    component Choice: MouseArea {
        id: ch
        property string heading
        property string body
        property string icon: ""
        property bool on: false
        property bool swatch: false
        property color swatchA: "transparent"
        property color swatchB: "transparent"
        implicitHeight: chCol.implicitHeight + 28
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Accessible.role: Accessible.RadioButton
        Accessible.name: heading
        Accessible.checked: on
        Rectangle {
            anchors.fill: parent; radius: 12
            border.width: ch.on ? 2 : 1
            border.color: ch.on ? root.accent : (ch.containsMouse ? "#90c8d2dc" : "#50c8d2dc")
            color: ch.on ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.18) : (ch.containsMouse ? "#14ffffff" : "#0affffff")
        }
        ColumnLayout {
            id: chCol
            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 14
            spacing: 6
            RowLayout {
                spacing: 10
                Kirigami.Icon { visible: ch.icon.length > 0; source: ch.icon; Layout.preferredWidth: 28; Layout.preferredHeight: 28 }
                Rectangle {   // a little two-tone preview (themes)
                    visible: ch.swatch
                    Layout.preferredWidth: 44; Layout.preferredHeight: 28; radius: 6
                    border.width: 1; border.color: "#80c8d2dc"
                    gradient: Gradient { GradientStop { position: 0; color: ch.swatchA } GradientStop { position: 1; color: ch.swatchB } }
                }
                PlasmaComponents.Label { text: ch.heading; color: root.text1; font.pixelSize: 16; font.weight: Font.DemiBold; Layout.fillWidth: true }
                PlasmaComponents.Label { text: ch.on ? "✓" : ""; color: root.accent; font.pixelSize: 18; font.bold: true }
            }
            PlasmaComponents.Label { text: ch.body; color: root.text2; wrapMode: Text.WordWrap; Layout.fillWidth: true }
        }
    }

    component ToggleRow: RowLayout {
        id: sw
        property string label
        property string hint
        property bool checked: false
        signal toggled(bool value)
        spacing: 12
        ColumnLayout {
            Layout.fillWidth: true; spacing: 2
            PlasmaComponents.Label { text: sw.label; color: root.text1; font.weight: Font.DemiBold }
            PlasmaComponents.Label { text: sw.hint; color: root.text2; wrapMode: Text.WordWrap; Layout.fillWidth: true; font.pixelSize: Kirigami.Theme.smallFont.pixelSize }
        }
        PlasmaComponents.Switch {
            checked: sw.checked
            onToggled: sw.toggled(checked)
            Accessible.name: sw.label
        }
    }

    component Heading: ColumnLayout {
        id: hd
        property string big
        property string small
        spacing: 4
        Layout.fillWidth: true
        PlasmaComponents.Label { text: hd.big; color: "white"; font.pixelSize: 26; font.weight: Font.DemiBold }
        PlasmaComponents.Label { text: hd.small; color: root.text2; wrapMode: Text.WordWrap; Layout.fillWidth: true }
    }

    // ---------------- window ----------------
    fullRepresentation: Item {
        id: win
        Layout.preferredWidth: 900
        Layout.preferredHeight: 600
        Layout.minimumWidth: 820
        Layout.minimumHeight: 560
        focus: true
        Keys.onReturnPressed: if (root.page < root.steps.length - 1) root.go(root.page + 1)

        // the background: the current wallpaper, softly shaded, with rising bubbles
        Rectangle { anchors.fill: parent; color: "#06121b" }
        Image {
            anchors.fill: parent
            source: "file:///usr/share/wallpapers/VeilSunlitDeep/contents/images/1920x1080.jpg"
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            opacity: 0.55
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "#e603101a" }
                GradientStop { position: 1.0; color: "#8803101a" }
            }
        }
        Repeater {
            model: 14
            Rectangle {
                id: bubble
                required property int index
                readonly property real seed: (index * 37 % 100) / 100
                width: 10 + seed * 26; height: width; radius: width / 2
                x: win.width * ((index * 53 % 100) / 100)
                color: "transparent"
                border.width: 1; border.color: "#70bff0ff"
                opacity: 0.5
                Rectangle { x: parent.width * 0.22; y: parent.height * 0.15; width: parent.width * 0.3; height: width; radius: width / 2; color: "#90ffffff" }
                NumberAnimation on y {
                    from: win.height + 40; to: -60
                    duration: 9000 + bubble.seed * 9000
                    loops: Animation.Infinite
                    running: win.visible
                }
            }
        }

        RowLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 18

            // ---- the steps, down the side ----
            Glass {
                Layout.preferredWidth: 210
                Layout.fillHeight: true
                ColumnLayout {
                    anchors.fill: parent; anchors.margins: 16; spacing: 6
                    Kirigami.Icon { source: "veil-orb"; Layout.preferredWidth: 72; Layout.preferredHeight: 72; Layout.alignment: Qt.AlignHCenter }
                    PlasmaComponents.Label { text: "Undertow"; color: "white"; font.pixelSize: 20; font.weight: Font.DemiBold; Layout.alignment: Qt.AlignHCenter }
                    Item { Layout.preferredHeight: 10 }
                    Repeater {
                        model: root.steps
                        MouseArea {
                            id: stepItem
                            required property var modelData
                            required property int index
                            Layout.fillWidth: true; Layout.preferredHeight: 34
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.go(index)
                            Accessible.role: Accessible.PageTab
                            Accessible.name: modelData.label
                            Rectangle {
                                anchors.fill: parent; radius: 8
                                color: stepItem.index === root.page ? root.accent : "transparent"
                                opacity: stepItem.index === root.page ? 0.85 : 1
                            }
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 10; spacing: 10
                                Rectangle {
                                    Layout.preferredWidth: 20; Layout.preferredHeight: 20; radius: 10
                                    color: stepItem.index < root.page ? "#5cffb0" : "transparent"
                                    border.width: 1; border.color: stepItem.index <= root.page ? "white" : "#80c8d2dc"
                                    PlasmaComponents.Label {
                                        anchors.centerIn: parent
                                        text: stepItem.index < root.page ? "✓" : String(stepItem.index + 1)
                                        color: stepItem.index < root.page ? "#06331f" : "white"; font.pixelSize: 11; font.bold: true
                                    }
                                }
                                PlasmaComponents.Label {
                                    text: stepItem.modelData.label
                                    color: stepItem.index === root.page ? "white" : root.text1
                                    font.weight: stepItem.index === root.page ? Font.DemiBold : Font.Normal
                                }
                            }
                        }
                    }
                    Item { Layout.fillHeight: true }
                    PlasmaComponents.Label { visible: root.live; text: "You're trying Undertow from the USB stick: choices here last until you shut down."
                        color: root.text2; wrapMode: Text.WordWrap; Layout.fillWidth: true; font.pixelSize: Kirigami.Theme.smallFont.pixelSize }
                }
            }

            // ---- the page ----
            Glass {
                Layout.fillWidth: true
                Layout.fillHeight: true
                ColumnLayout {
                    anchors.fill: parent; anchors.margins: 24; spacing: 16

                    StackLayout {
                        id: pages
                        Layout.fillWidth: true; Layout.fillHeight: true
                        currentIndex: root.page

                        // 0. Welcome
                        ColumnLayout {
                            spacing: 18
                            Item { Layout.fillHeight: true }
                            Kirigami.Icon {
                                id: bigOrb
                                source: "veil-orb"
                                Layout.preferredWidth: 150; Layout.preferredHeight: 150
                                Layout.alignment: Qt.AlignHCenter
                                SequentialAnimation on scale {
                                    loops: Animation.Infinite; running: root.page === 0 && win.visible
                                    NumberAnimation { from: 1; to: 1.05; duration: 1800; easing.type: Easing.InOutSine }
                                    NumberAnimation { from: 1.05; to: 1; duration: 1800; easing.type: Easing.InOutSine }
                                }
                            }
                            PlasmaComponents.Label { text: "Welcome to Undertow"; color: "white"; font.pixelSize: 34; font.weight: Font.DemiBold; Layout.alignment: Qt.AlignHCenter }
                            PlasmaComponents.Label {
                                text: "Your everyday computer, with privacy underneath.\nLet's make it yours. It takes about a minute, and you can change everything later in Personalize."
                                color: root.text2; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                                Layout.fillWidth: true; Layout.maximumWidth: 520; Layout.alignment: Qt.AlignHCenter
                            }
                            GelButton { label: "Let's go"; primary: true; Layout.alignment: Qt.AlignHCenter; onClicked: root.go(1) }
                            Item { Layout.fillHeight: true }
                        }

                        // 1. About you
                        ColumnLayout {
                            spacing: 16
                            Heading { big: "About you"; small: "This is the name on your login screen and in the Start menu." }
                            PlasmaComponents.TextField {
                                id: nameField
                                Layout.fillWidth: true; Layout.maximumWidth: 420
                                placeholderText: "Your name"
                                text: root.realName
                                onTextEdited: root.realName = text
                                onAccepted: root.go(2)
                                font.pixelSize: 16
                            }
                            PlasmaComponents.Label { visible: root.faces.length > 0; text: "Pick a picture"; color: root.text1; font.weight: Font.DemiBold; Layout.topMargin: 6 }
                            Flow {
                                visible: root.faces.length > 0
                                Layout.fillWidth: true
                                spacing: 10
                                Repeater {
                                    model: root.faces
                                    MouseArea {
                                        id: faceItem
                                        required property var modelData
                                        width: 64; height: 64
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.setFace(modelData)
                                        Accessible.role: Accessible.RadioButton
                                        Accessible.name: "Picture " + modelData.split("/").pop()
                                        Rectangle {
                                            anchors.fill: parent; radius: 32
                                            color: "transparent"
                                            border.width: root.face === faceItem.modelData ? 3 : 1
                                            border.color: root.face === faceItem.modelData ? root.accent : "#60c8d2dc"
                                        }
                                        Image {
                                            anchors.fill: parent; anchors.margins: 4
                                            source: "file://" + faceItem.modelData
                                            sourceSize.width: 112; sourceSize.height: 112
                                            fillMode: Image.PreserveAspectCrop
                                            asynchronous: true
                                        }
                                    }
                                }
                            }
                            Item { Layout.fillHeight: true }
                        }

                        // 2. Your look
                        ColumnLayout {
                            spacing: 12
                            Heading { big: "Your look"; small: "Pick a theme and a wallpaper. They change as you click." }
                            RowLayout {
                                Layout.fillWidth: true; spacing: 12
                                Choice {
                                    Layout.fillWidth: true; Layout.preferredWidth: 1
                                    heading: "Graphite"; body: "Smoked glass, glossy and calm."
                                    swatch: true; swatchA: "#8d98a6"; swatchB: "#252d37"
                                    on: root.s.theme !== "abyss"
                                    onClicked: root.set("theme", "graphite")
                                }
                                Choice {
                                    Layout.fillWidth: true; Layout.preferredWidth: 1
                                    heading: "Abyss"; body: "True black with cyan light. Easy on the eyes at night."
                                    swatch: true; swatchA: "#1fb4dc"; swatchB: "#000000"
                                    on: root.s.theme === "abyss"
                                    onClicked: root.set("theme", "abyss")
                                }
                            }
                            RowLayout {
                                visible: root.s.theme !== "abyss"
                                spacing: 8
                                PlasmaComponents.Label { text: "Accent"; color: root.text1; Layout.rightMargin: 6 }
                                Repeater {
                                    model: root.accents
                                    MouseArea {
                                        id: acc
                                        required property var modelData
                                        width: 28; height: 28
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.set("accent", modelData.id)
                                        Accessible.role: Accessible.RadioButton
                                        Accessible.name: modelData.name
                                        Rectangle {
                                            anchors.fill: parent; radius: 14; color: acc.modelData.c
                                            border.width: root.s.accent === acc.modelData.id ? 3 : 1
                                            border.color: root.s.accent === acc.modelData.id ? "white" : "#60000000"
                                        }
                                    }
                                }
                            }
                            PlasmaComponents.Label { text: "Wallpaper"; color: root.text1; font.weight: Font.DemiBold }
                            QQC2.ScrollView {
                                Layout.fillWidth: true; Layout.fillHeight: true
                                clip: true
                                Flow {
                                    width: pages.width - 16
                                    spacing: 10
                                    Repeater {
                                        model: root.wallpapers
                                        MouseArea {
                                            id: wp
                                            required property var modelData
                                            width: 150; height: 104
                                            cursorShape: Qt.PointingHandCursor
                                            hoverEnabled: true
                                            onClicked: root.set("wallpaper", modelData.path)
                                            Accessible.role: Accessible.RadioButton
                                            Accessible.name: modelData.name
                                            readonly property bool chosen: root.s.wallpaper === modelData.path
                                            Rectangle {
                                                anchors.fill: parent; radius: 8
                                                color: "#0c1118"
                                                border.width: wp.chosen ? 3 : 1
                                                border.color: wp.chosen ? root.accent : (wp.containsMouse ? "#a0c8d2dc" : "#50c8d2dc")
                                            }
                                            Image {
                                                x: 4; y: 4; width: parent.width - 8; height: 76
                                                source: wp.modelData.preview ? "file://" + wp.modelData.preview : ""
                                                sourceSize.width: 284; sourceSize.height: 152
                                                fillMode: Image.PreserveAspectCrop
                                                asynchronous: true
                                            }
                                            PlasmaComponents.Label {
                                                x: 6; y: 82; width: parent.width - 12
                                                text: wp.modelData.name; color: root.text1; elide: Text.ElideRight
                                                font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // 3. Privacy
                        ColumnLayout {
                            spacing: 12
                            Heading { big: "Privacy"; small: "How private should everyday browsing be? You can switch any time from the shield in the taskbar." }
                            Choice {
                                Layout.fillWidth: true
                                icon: "security-medium"
                                heading: "Everyday (recommended)"
                                body: "Fast and private: ads and trackers blocked everywhere, encrypted DNS, a firewall, and nothing sent back to us."
                                on: root.privacy === "everyday"
                                onClicked: root.setPrivacy("everyday")
                            }
                            Choice {
                                Layout.fillWidth: true
                                icon: "security-high"
                                heading: "Private"
                                body: "Everything above, and your browsing goes through Tor so sites can't see where you are. A little slower."
                                on: root.privacy === "private"
                                onClicked: root.setPrivacy("private")
                            }
                            Rectangle {
                                Layout.fillWidth: true; Layout.preferredHeight: tip.implicitHeight + 20; radius: 10
                                color: "#1ac9a2ff"; border.width: 1; border.color: "#60c9a2ff"
                                PlasmaComponents.Label {
                                    id: tip
                                    anchors.centerIn: parent; width: parent.width - 24
                                    wrapMode: Text.WordWrap; color: root.text1
                                    text: "Need to leave no trace at all? Start Undertow from its USB stick and choose \"Private Session\" in the boot menu: everything goes through Tor and is forgotten at shutdown."
                                }
                            }
                            Item { Layout.fillHeight: true }
                        }

                        // 4. Extras
                        ColumnLayout {
                            spacing: 16
                            Heading { big: "Extras"; small: "A few nice touches. Turn on whatever you like." }
                            ToggleRow {
                                Layout.fillWidth: true
                                label: "Lagoon mini player on the desktop"
                                hint: "A small music player that sits on your desktop and keeps playing when Lagoon is closed."
                                checked: root.miniOnDesktop
                                onToggled: (v) => root.miniOnDesktop = v
                            }
                            ToggleRow {
                                Layout.fillWidth: true
                                label: "Desktop widgets"
                                hint: "The clock, weather and photo frame on your desktop."
                                checked: root.s.widgets !== "off"
                                onToggled: (v) => root.set("widgets", v ? "on" : "off")
                            }
                            ToggleRow {
                                Layout.fillWidth: true
                                label: "Startup music"
                                hint: "A short chime when you log in."
                                checked: root.s.startup !== "off"
                                onToggled: (v) => root.set("startup", v ? "on" : "off")
                            }
                            ToggleRow {
                                Layout.fillWidth: true
                                label: "Sounds"
                                hint: "Undertow's soft clicks and chimes for notifications and messages."
                                checked: root.s.sounds !== "off"
                                onToggled: (v) => root.set("sounds", v ? "on" : "off")
                            }
                            ToggleRow {
                                Layout.fillWidth: true
                                label: "See-through glass"
                                hint: "Blur and translucency on windows and panels. Turn off on slower computers."
                                checked: root.s.glass !== "off"
                                onToggled: (v) => root.set("glass", v ? "on" : "off")
                            }
                            Item { Layout.fillHeight: true }
                        }

                        // 5. All set
                        ColumnLayout {
                            spacing: 14
                            Heading { big: "You're all set" + (root.realName.trim() ? ", " + root.realName.trim().split(" ")[0] : "") + "!"
                                      small: "Here's what's waiting for you. Open the Start menu to find everything." }
                            GridLayout {
                                Layout.fillWidth: true
                                columns: 2; columnSpacing: 14; rowSpacing: 12
                                Repeater {
                                    model: [
                                        { icon: "multimedia-audio-player", name: "Lagoon Player", what: "Music, live radio and a 10-band equaliser" },
                                        { icon: "org.veil.shoreline", name: "Shoreline", what: "Chat with friends directly, through Tor" },
                                        { icon: "org.veil.chess", name: "Reef Chess", what: "Chess with a coach that spots your blunders" },
                                        { icon: "org.veil.keys", name: "Coral Keys", what: "A piano with a sequencer for your own songs" },
                                        { icon: "org.veil.tidepool", name: "Tide Pool", what: "Sixteen games, from Solitaire to Pinball" },
                                        { icon: "org.veil.paint", name: "Seashell Paint", what: "Draw and paint, or try Tux Paint" },
                                        { icon: "org.veil.guard", name: "Undertow Guard", what: "Checks your computer is safe and up to date" },
                                        { icon: "org.veil.treasurechest", name: "Treasure Chest", what: "Keeps your passwords locked in an encrypted file" },
                                        { icon: "org.veil.tidenotes", name: "Tide Notes", what: "Encrypted notes, a journal and desktop sticky notes" },
                                        { icon: "org.veil.protonmail", name: "Proton Mail", what: "Encrypted email, in a private window of its own" },
                                        { icon: "org.veil.riptide", name: "Riptide Player", what: "Videos, with subtitles and a mini player" },
                                        { icon: "preferences-desktop", name: "Personalize", what: "Themes, wallpapers, sounds and updates" }
                                    ]
                                    RowLayout {
                                        id: appRow
                                        required property var modelData
                                        Layout.fillWidth: true; Layout.preferredWidth: 1
                                        spacing: 10
                                        Kirigami.Icon { source: appRow.modelData.icon; Layout.preferredWidth: 40; Layout.preferredHeight: 40 }
                                        ColumnLayout {
                                            spacing: 0; Layout.fillWidth: true
                                            PlasmaComponents.Label { text: appRow.modelData.name; color: root.text1; font.weight: Font.DemiBold }
                                            PlasmaComponents.Label { text: appRow.modelData.what; color: root.text2; wrapMode: Text.WordWrap; Layout.fillWidth: true
                                                                     font.pixelSize: Kirigami.Theme.smallFont.pixelSize }
                                        }
                                    }
                                }
                            }
                            Item { Layout.fillHeight: true }
                            GelButton { label: "Start using Undertow"; primary: true; Layout.alignment: Qt.AlignHCenter; onClicked: root.finish() }
                        }
                    }

                    // ---- Back / Next ----
                    RowLayout {
                        Layout.fillWidth: true
                        visible: root.page > 0 && root.page < root.steps.length - 1
                        PlasmaComponents.Label { text: root.note; color: "#ffd75a"; Layout.fillWidth: true; elide: Text.ElideRight }
                        GelButton { label: "Back"; onClicked: root.go(root.page - 1) }
                        GelButton { label: "Next"; primary: true; onClicked: root.go(root.page + 1) }
                    }
                }
            }
        }
    }
}
