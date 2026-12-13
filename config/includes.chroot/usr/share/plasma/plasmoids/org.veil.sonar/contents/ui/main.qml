// Sonar: how hard your computer is working. Glass gauges and two minutes of sonar-trace
// graphs for the processor, memory, network and disk; a list of the programs using the
// most, where you can close one that's stuck; and what's inside this computer.
// Everything comes from `sonar-probe`, which only reads /proc and /sys.
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami
import "../code/sonar.js" as Sonar

PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation
    Plasmoid.icon: "org.veil.sonar"

    readonly property color text1: "#e8edf2"
    readonly property color text2: "#a3b1c0"
    readonly property color sea: "#3fc8ff"
    readonly property color kelp: "#5cff9a"
    readonly property color lilac: "#b48cff"
    readonly property color sand: "#ffd27a"
    readonly property color coral: "#ff8a7a"

    property var r: null                 // the latest reading
    property var info: null              // about this computer
    property var hist: ({ cpu: [], mem: [], down: [], up: [], read: [], write: [] })
    property string page: "overview"     // overview | programs | computer
    property string sortBy: "cpu"        // cpu | mem | name
    property bool mineOnly: true
    property string query: ""
    property int selPid: -1
    property string selName: ""
    property string notice: ""
    property int seq: 0

    readonly property var rows: {
        if (!r || !r.procs) return []
        var q = query.trim().toLowerCase()
        var list = r.procs.filter(function (p) { return (!mineOnly || p.mine) && (!q || p.name.toLowerCase().indexOf(q) >= 0) })
        if (sortBy === "mem") list.sort(function (a, b) { return b.mem - a.mem })
        else if (sortBy === "name") list.sort(function (a, b) { return a.name.toLowerCase() < b.name.toLowerCase() ? -1 : 1 })
        return list
    }

    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            disconnectSource(source)
            var d; try { d = JSON.parse(data["stdout"] || "") } catch (e) { return }
            if (source.indexOf("sonar-probe procs") === 0) {
                root.r = d
                var h = root.hist
                root.hist = { cpu: Sonar.push(h.cpu, d.cpu, 60), mem: Sonar.push(h.mem, d.mem.percent, 60),
                              down: Sonar.push(h.down, d.net.down, 60), up: Sonar.push(h.up, d.net.up, 60),
                              read: Sonar.push(h.read, d.disk.read, 60), write: Sonar.push(h.write, d.disk.write, 60) }
                if (root.selPid > 0 && !d.procs.some(function (p) { return p.pid === root.selPid })) {
                    if (root.notice.indexOf("Closing") === 0) root.notice = root.selName + " has closed."
                    root.selPid = -1; forceTimer.stop()
                }
            } else if (source.indexOf("sonar-probe info") === 0) {
                root.info = d
            } else if (source.indexOf("sonar-probe end") === 0 || source.indexOf("sonar-probe kill") === 0) {
                if (!d.ok) { root.notice = d.error; forceTimer.stop() }
            }
        }
    }
    function run(cmd) { exec.connectSource(cmd + " #" + (++seq)) }
    Timer { interval: 2000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.run("sonar-probe procs") }
    Component.onCompleted: run("sonar-probe info")

    function endTask(force) {
        if (root.selPid <= 0) return
        root.notice = force ? "Closing " + root.selName + " at once…" : "Closing " + root.selName + "…"
        root.run("sonar-probe " + (force ? "kill " : "end ") + root.selPid)
        if (!force) forceTimer.restart()
    }
    // still there after 4 s: offer to force it
    Timer { id: forceTimer; interval: 4000; onTriggered: if (root.selPid > 0) root.notice = "stuck" }

    // a glass panel with a heading
    component Card: Rectangle {
        id: cardBox
        default property alias body: inner.data
        property string title: ""
        property string sub: ""
        radius: 12; color: "#12ffffff"; border.width: 1; border.color: "#26ffffff"
        Rectangle {
            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 1
            height: 26; radius: 11
            gradient: Gradient { GradientStop { position: 0; color: "#22ffffff" } GradientStop { position: 1; color: "#00ffffff" } }
        }
        RowLayout {
            id: head
            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 10
            PlasmaComponents.Label { text: cardBox.title; color: root.text1; font.weight: Font.DemiBold }
            Item { Layout.fillWidth: true }
            PlasmaComponents.Label { text: cardBox.sub; color: root.text2; font.pixelSize: Kirigami.Theme.smallFont.pixelSize }
        }
        Item { id: inner; anchors.fill: parent; anchors.margins: 10; anchors.topMargin: 34 }
    }

    fullRepresentation: Item {
        Layout.preferredWidth: 1000
        Layout.preferredHeight: 660
        Layout.minimumWidth: 780
        Layout.minimumHeight: 520

        Rectangle {
            anchors.fill: parent
            gradient: Gradient { GradientStop { position: 0; color: "#1d2a38" } GradientStop { position: 1; color: "#0b1118" } }
        }

        ColumnLayout {
            anchors.fill: parent; anchors.margins: 12; spacing: 10

            // ---- top bar ----
            RowLayout {
                Layout.fillWidth: true; spacing: 10
                Kirigami.Icon { source: "org.veil.sonar"; Layout.preferredWidth: 30; Layout.preferredHeight: 30 }
                PlasmaComponents.Label { text: "Sonar"; font.pixelSize: 18; font.weight: Font.DemiBold; color: root.text1 }
                PlasmaComponents.Label {
                    visible: !!root.r; color: root.text2; font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                    text: root.r ? "On for " + Sonar.uptime(root.r.uptime) : ""
                }
                Item { Layout.fillWidth: true }
                Repeater {
                    model: [{ id: "overview", label: "Overview", icon: "view-statistics" },
                            { id: "programs", label: "Programs", icon: "view-list-details" },
                            { id: "computer", label: "This computer", icon: "computer" }]
                    delegate: PlasmaComponents.Button {
                        required property var modelData
                        text: modelData.label; icon.name: modelData.icon
                        checkable: true; checked: root.page === modelData.id
                        onClicked: root.page = modelData.id
                    }
                }
            }

            // ================= overview =================
            GridLayout {
                visible: root.page === "overview"
                Layout.fillWidth: true; Layout.fillHeight: true
                columns: 3; rowSpacing: 10; columnSpacing: 10

                // the gauges
                Card {
                    Layout.rowSpan: 2; Layout.preferredWidth: 250; Layout.fillHeight: true
                    title: "Right now"
                    ColumnLayout {
                        anchors.fill: parent; spacing: 4
                        Dial { Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: 200; Layout.preferredHeight: 200
                               value: root.r ? root.r.cpu : 0; label: "Processor" }
                        Dial { Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: 150; Layout.preferredHeight: 150
                               value: root.r ? root.r.mem.percent : 0; label: "Memory"; accent: root.lilac }
                        Item { Layout.fillHeight: true }
                        GridLayout {
                            Layout.fillWidth: true; columns: 2; columnSpacing: 8; rowSpacing: 2
                            PlasmaComponents.Label { text: "Temperature"; color: root.text2 }
                            PlasmaComponents.Label {
                                Layout.alignment: Qt.AlignRight
                                text: root.r && root.r.temp !== null ? root.r.temp + " °C" : "No sensor"
                                color: root.r && root.r.temp >= 85 ? root.coral : (root.r && root.r.temp >= 70 ? root.sand : root.text1)
                            }
                            PlasmaComponents.Label { visible: !!(root.r && root.r.battery); text: "Battery"; color: root.text2 }
                            PlasmaComponents.Label {
                                visible: !!(root.r && root.r.battery); Layout.alignment: Qt.AlignRight; color: root.text1
                                text: root.r && root.r.battery ? root.r.battery.percent + "%" + (root.r.battery.charging ? ", charging" : "") : ""
                            }
                            PlasmaComponents.Label { text: "Programs running"; color: root.text2 }
                            PlasmaComponents.Label { Layout.alignment: Qt.AlignRight; text: root.r ? root.r.count : "–"; color: root.text1 }
                        }
                    }
                }

                Card {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    title: "Processor"; sub: root.r ? Math.round(root.r.cpu) + "% · " + root.r.cores.length + " cores" : ""
                    ColumnLayout {
                        anchors.fill: parent; spacing: 6
                        Graph { Layout.fillWidth: true; Layout.fillHeight: true; series: [{ values: root.hist.cpu, color: root.sea }] }
                        RowLayout {   // one bar per core
                            Layout.fillWidth: true; Layout.preferredHeight: 14; spacing: 3
                            Repeater {
                                model: root.r ? root.r.cores : []
                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true; Layout.fillHeight: true; radius: 3
                                    color: "#20ffffff"
                                    Rectangle {
                                        anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom
                                        width: parent.width * Math.min(1, modelData / 100); radius: 3
                                        color: modelData > 80 ? root.coral : (modelData > 60 ? root.sand : root.sea)
                                    }
                                }
                            }
                        }
                    }
                }
                Card {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    title: "Memory"; sub: root.r ? Sonar.bytes(root.r.mem.used) + " of " + Sonar.bytes(root.r.mem.total) : ""
                    Graph { anchors.fill: parent; series: [{ values: root.hist.mem, color: root.lilac }] }
                }
                Card {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    title: "Network"; sub: root.r ? "↓ " + Sonar.rate(root.r.net.down) + "   ↑ " + Sonar.rate(root.r.net.up) : ""
                    Graph { anchors.fill: parent; max: 0; series: [{ values: root.hist.down, color: root.sea }, { values: root.hist.up, color: root.kelp }] }
                }
                Card {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    title: "Disk"; sub: root.r ? "Read " + Sonar.rate(root.r.disk.read) + "   Write " + Sonar.rate(root.r.disk.write) : ""
                    ColumnLayout {
                        anchors.fill: parent; spacing: 6
                        Graph { Layout.fillWidth: true; Layout.fillHeight: true; max: 0
                                series: [{ values: root.hist.read, color: root.sand }, { values: root.hist.write, color: root.coral }] }
                        RowLayout {
                            Layout.fillWidth: true; visible: !!(root.r && root.r.space)
                            readonly property real frac: root.r && root.r.space && root.r.space.total ? root.r.space.used / root.r.space.total : 0
                            PlasmaComponents.Label { text: "Space"; color: root.text2; font.pixelSize: Kirigami.Theme.smallFont.pixelSize }
                            Rectangle {
                                Layout.fillWidth: true; height: 10; radius: 5; color: "#20ffffff"
                                Rectangle {
                                    height: parent.height; radius: 5; width: parent.width * parent.parent.frac
                                    color: parent.parent.frac > 0.9 ? root.coral : (parent.parent.frac > 0.75 ? root.sand : root.kelp)
                                }
                            }
                            PlasmaComponents.Label {
                                color: root.text2; font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                                text: root.r && root.r.space ? Sonar.bytes(root.r.space.total - root.r.space.used) + " free" : ""
                            }
                        }
                    }
                }
            }

            // ================= programs =================
            ColumnLayout {
                visible: root.page === "programs"
                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 8

                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    PlasmaComponents.TextField {
                        Layout.preferredWidth: 260
                        placeholderText: "Find a program"
                        onTextChanged: root.query = text
                    }
                    PlasmaComponents.CheckBox { text: "Only my programs"; checked: root.mineOnly; onToggled: root.mineOnly = checked }
                    Item { Layout.fillWidth: true }
                    PlasmaComponents.Label { text: "Sort by"; color: root.text2 }
                    Repeater {
                        model: [{ id: "cpu", label: "Processor" }, { id: "mem", label: "Memory" }, { id: "name", label: "Name" }]
                        delegate: PlasmaComponents.Button {
                            required property var modelData
                            text: modelData.label; checkable: true; checked: root.sortBy === modelData.id
                            onClicked: root.sortBy = modelData.id
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    radius: 12; color: "#12ffffff"; border.width: 1; border.color: "#26ffffff"
                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 8; spacing: 4
                        RowLayout {   // column headings
                            Layout.fillWidth: true; Layout.leftMargin: 8; Layout.rightMargin: 14
                            PlasmaComponents.Label { text: "Program"; color: root.text2; Layout.fillWidth: true }
                            PlasmaComponents.Label { text: "Processor"; color: root.text2; Layout.preferredWidth: 150 }
                            PlasmaComponents.Label { text: "Memory"; color: root.text2; Layout.preferredWidth: 90; horizontalAlignment: Text.AlignRight }
                        }
                        ListView {
                            id: plist
                            Layout.fillWidth: true; Layout.fillHeight: true
                            clip: true; spacing: 2
                            model: root.rows
                            QQC2.ScrollBar.vertical: QQC2.ScrollBar {}
                            delegate: MouseArea {
                                id: prow
                                required property var modelData
                                readonly property bool sel: modelData.pid === root.selPid
                                width: plist.width - 10; height: 34
                                hoverEnabled: true
                                onClicked: { root.selPid = modelData.pid; root.selName = modelData.name; if (root.notice !== "stuck") root.notice = "" }
                                onDoubleClicked: if (modelData.mine) confirmEnd.open()
                                Rectangle {
                                    anchors.fill: parent; radius: 6
                                    color: prow.sel ? "#3a4a90d9" : (prow.containsMouse ? "#14ffffff" : "transparent")
                                    border.width: prow.sel ? 1 : 0; border.color: "#668fbbe8"
                                }
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 4; spacing: 8
                                    Kirigami.Icon {
                                        Layout.preferredWidth: 20; Layout.preferredHeight: 20
                                        source: prow.modelData.name.toLowerCase().replace(/-(esr|bin)$/, "")
                                        fallback: prow.modelData.mine ? "application-x-executable" : "system-run"
                                    }
                                    PlasmaComponents.Label {
                                        Layout.fillWidth: true; elide: Text.ElideRight
                                        text: prow.modelData.name + (prow.modelData.mine ? "" : "   (" + prow.modelData.user + ")")
                                        color: prow.modelData.mine ? root.text1 : root.text2
                                    }
                                    Item {
                                        Layout.preferredWidth: 150; Layout.fillHeight: true
                                        Rectangle {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 100; height: 8; radius: 4; color: "#18ffffff"
                                            Rectangle {
                                                height: parent.height; radius: 4
                                                width: Math.max(prow.modelData.cpu > 0 ? 2 : 0, parent.width * Math.min(1, prow.modelData.cpu / 100))
                                                color: prow.modelData.cpu > 50 ? root.coral : (prow.modelData.cpu > 20 ? root.sand : root.sea)
                                            }
                                        }
                                        PlasmaComponents.Label {
                                            x: 108; anchors.verticalCenter: parent.verticalCenter
                                            text: prow.modelData.cpu.toFixed(1) + "%"; color: root.text1
                                            font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                                        }
                                    }
                                    PlasmaComponents.Label {
                                        Layout.preferredWidth: 90; horizontalAlignment: Text.AlignRight
                                        text: Sonar.bytes(prow.modelData.mem); color: root.text1
                                    }
                                }
                            }
                            PlasmaComponents.Label {
                                anchors.centerIn: parent; visible: plist.count === 0; color: root.text2
                                text: root.r ? "Nothing matches." : "Listening…"
                            }
                        }
                    }
                }

                // what's selected, and End task
                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    PlasmaComponents.Label {
                        Layout.fillWidth: true; wrapMode: Text.WordWrap
                        color: root.notice === "stuck" ? root.sand : root.text2
                        text: root.notice === "stuck" ? root.selName + " isn't closing. You can force it to close, but anything unsaved in it will be lost."
                              : root.notice.length ? root.notice
                              : root.selPid > 0 ? root.selName + " is selected."
                              : "Pick a program to close it. Closing a program can lose work you haven't saved in it."
                    }
                    PlasmaComponents.Button {
                        visible: root.notice === "stuck"
                        text: "Force close"; icon.name: "process-stop"
                        onClicked: root.endTask(true)
                    }
                    PlasmaComponents.Button {
                        text: "End task"; icon.name: "window-close"
                        enabled: root.selPid > 0 && root.rows.some(function (p) { return p.pid === root.selPid && p.mine })
                        onClicked: confirmEnd.open()
                    }
                }
            }

            // ================= this computer =================
            Card {
                visible: root.page === "computer"
                Layout.fillWidth: true; Layout.fillHeight: true
                title: "This computer"
                GridLayout {
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 10
                    columns: 2; columnSpacing: 24; rowSpacing: 10
                    Repeater {
                        model: root.info ? [
                            ["Computer", root.info.computer || root.info.host],
                            ["Processor", root.info.cpu + " (" + root.info.cores + (root.info.cores === 1 ? " core)" : " cores)")],
                            ["Memory", Sonar.bytes(root.info.memory)],
                            ["Graphics", root.info.gpu || "Not known"],
                            ["Disk space (your files)", root.r && root.r.space ? Sonar.bytes(root.r.space.used) + " used of " + Sonar.bytes(root.r.space.total) : "–"],
                            ["Undertow", root.info.undertow],
                            ["Linux kernel", root.info.kernel],
                            ["On since", root.r ? Sonar.uptime(root.r.uptime) + " ago" : "–"]
                        ] : []
                        delegate: RowLayout {
                            required property var modelData
                            Layout.columnSpan: 2; Layout.fillWidth: true; spacing: 24
                            PlasmaComponents.Label { text: modelData[0]; color: root.text2; Layout.preferredWidth: 190 }
                            PlasmaComponents.Label { text: modelData[1]; color: root.text1; Layout.fillWidth: true; wrapMode: Text.WordWrap }
                        }
                    }
                }
            }
        }

        // ---- close a program? ----
        QQC2.Popup {
            id: confirmEnd
            anchors.centerIn: parent; modal: true; padding: 18; width: 420
            background: Rectangle { radius: 12; color: "#1d2a38"; border.width: 1; border.color: "#40ffffff" }
            ColumnLayout {
                anchors.left: parent.left; anchors.right: parent.right; spacing: 12
                PlasmaComponents.Label { text: "Close " + root.selName + "?"; color: root.text1; font.weight: Font.DemiBold }
                PlasmaComponents.Label {
                    Layout.fillWidth: true; wrapMode: Text.WordWrap; color: root.text2
                    text: "Sonar will ask it to close. Anything you haven't saved in it may be lost."
                }
                RowLayout {
                    Layout.alignment: Qt.AlignRight
                    PlasmaComponents.Button { text: "Keep it open"; onClicked: confirmEnd.close() }
                    PlasmaComponents.Button { text: "End task"; icon.name: "window-close"; onClicked: { confirmEnd.close(); root.endTask(false) } }
                }
            }
        }
    }
}
