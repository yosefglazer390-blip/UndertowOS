// Sonar Gauges: the desktop gadget. A big glass dial for the processor, a smaller one for
// memory, and a sonar trace of the network underneath, like the old Vista sidebar meters.
// Click it to open Sonar. In a panel it's a small icon with the processor percentage.
// Readings come from `sonar-probe` every 2 seconds. (Dial.qml, Graph.qml and sonar.js
// are copied in from the Sonar app by hook 0496.)
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support
import "../code/sonar.js" as Sonar

PlasmoidItem {
    id: root
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    Plasmoid.icon: "org.veil.sonar"
    readonly property bool desktopMode: Plasmoid.formFactor === PlasmaCore.Types.Planar || Plasmoid.formFactor === PlasmaCore.Types.MediaCenter
    preferredRepresentation: desktopMode ? fullRepresentation : compactRepresentation
    toolTipMainText: "Sonar"
    toolTipSubText: r ? "Processor " + Math.round(r.cpu) + "% · Memory " + Math.round(r.mem.percent) + "%" : "How hard your computer is working"

    property var r: null
    property var down: []
    property var up: []
    property int seq: 0

    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            disconnectSource(source)
            if (source.indexOf("sonar-probe") !== 0) return
            var d; try { d = JSON.parse(data["stdout"] || "") } catch (e) { return }
            root.r = d
            root.down = Sonar.push(root.down, d.net.down, 40)
            root.up = Sonar.push(root.up, d.net.up, 40)
        }
    }
    function openApp() { exec.connectSource("sh -c 'pgrep -u $(id -u) -f \"plasmawindowed org.veil.sonar$\" >/dev/null || setsid sonar >/dev/null 2>&1 &' #o" + (++seq)) }
    Timer { interval: 2000; running: true; repeat: true; triggeredOnStart: true
            onTriggered: exec.connectSource("sonar-probe #" + (++root.seq)) }

    compactRepresentation: MouseArea {
        Layout.minimumWidth: row.implicitWidth
        onClicked: root.openApp()
        RowLayout {
            id: row
            anchors.centerIn: parent; spacing: 4
            Kirigami.Icon { source: "org.veil.sonar"; Layout.preferredWidth: parent.parent.height * 0.8; Layout.preferredHeight: Layout.preferredWidth }
            PlasmaComponents.Label { text: root.r ? Math.round(root.r.cpu) + "%" : "–" }
        }
    }

    fullRepresentation: MouseArea {
        id: card
        Layout.preferredWidth: 300
        Layout.preferredHeight: 190
        Layout.minimumWidth: 240
        Layout.minimumHeight: 160
        cursorShape: Qt.PointingHandCursor
        hoverEnabled: true
        onClicked: root.openApp()
        Accessible.role: Accessible.Button
        Accessible.name: "Open Sonar"

        // glass card
        Rectangle {
            anchors.fill: parent; radius: 18
            opacity: card.containsMouse ? 0.96 : 0.9
            border.width: 1; border.color: "#5affffff"
            gradient: Gradient {
                GradientStop { position: 0; color: "#2f5878" }
                GradientStop { position: 0.5; color: "#13283b" }
                GradientStop { position: 1; color: "#08121c" }
            }
        }
        Rectangle {   // gloss
            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 1
            height: parent.height * 0.42; radius: 17
            gradient: Gradient { GradientStop { position: 0; color: "#40ffffff" } GradientStop { position: 1; color: "#00ffffff" } }
        }

        Dial {
            id: cpuDial
            x: 8; y: 6
            width: 136; height: 136
            value: root.r ? root.r.cpu : 0
            label: "Processor"
        }
        Dial {
            x: 150; y: 4
            width: 92; height: 92
            value: root.r ? root.r.mem.percent : 0
            label: "Memory"
            accent: "#b48cff"
        }
        Column {
            x: 246; y: 14
            spacing: 6
            Text {
                visible: !!(root.r && root.r.temp !== null)
                text: root.r && root.r.temp !== null ? root.r.temp + "°" : ""
                color: root.r && root.r.temp >= 85 ? "#ff8a7a" : (root.r && root.r.temp >= 70 ? "#ffd27a" : "#e8f4ff")
                font.pixelSize: 18; font.bold: true
                style: Text.Outline; styleColor: "#60000000"
            }
            Text {
                visible: !!(root.r && root.r.battery)
                text: root.r && root.r.battery ? (root.r.battery.charging ? "⚡" : "") + root.r.battery.percent + "%" : ""
                color: "#c3d3e0"; font.pixelSize: 12
            }
        }
        Column {
            x: 154; y: 100
            spacing: 1
            Text { text: "↓ " + (root.r ? Sonar.rate(root.r.net.down) : "–"); color: "#5fd0ff"; font.pixelSize: 12; font.bold: true }
            Text { text: "↑ " + (root.r ? Sonar.rate(root.r.net.up) : "–"); color: "#5cff9a"; font.pixelSize: 12; font.bold: true }
        }

        // network trace
        Rectangle {
            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
            anchors.margins: 10; anchors.bottomMargin: 10
            height: 38; radius: 8
            color: "#80040a10"; border.width: 1; border.color: "#305fd0ff"
            clip: true
            Graph {
                anchors.fill: parent; anchors.margins: 2
                max: 0; points: 40; grid: false
                series: [{ values: root.down, color: "#5fd0ff" }, { values: root.up, color: "#5cff9a" }]
            }
            Text {
                anchors.left: parent.left; anchors.top: parent.top; anchors.margins: 4
                text: "Network"; color: "#90b9d4ec"; font.pixelSize: 9
            }
        }
    }
}
