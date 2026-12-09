// Mesocyclone Weather: the desktop card. Now, today's high and low, and the next hours,
// on glass tinted by the sky. Click it to open Mesocyclone. In a panel it's a small icon
// and temperature. Everything comes from the `mesocyclone` helper, over Tor.
// (WeatherIcon.qml is copied in from the Mesocyclone app by hook 0490.)
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: root
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    Plasmoid.icon: "org.veil.mesocyclone"
    readonly property bool desktopMode: Plasmoid.formFactor === PlasmaCore.Types.Planar || Plasmoid.formFactor === PlasmaCore.Types.MediaCenter
    preferredRepresentation: desktopMode ? fullRepresentation : compactRepresentation
    toolTipMainText: w && w.ok ? w.place.name + ": " + Math.round(w.current.temp) + w.units.temp : "Mesocyclone"
    toolTipSubText: w && w.ok ? w.current.cond : "Weather over Tor"

    property var w: null
    property string note: "Loading…"
    readonly property color text1: "#f2f7fb"
    readonly property color text2: "#c3d3e0"

    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            disconnectSource(source)
            if (source.indexOf("mesocyclone weather") !== 0) return
            var d; try { d = JSON.parse(data["stdout"] || "") } catch (e) { root.note = "Couldn't read the forecast."; return }
            if (d.ok) { root.w = d; root.note = d.stale ? "Out of date: " + d.error : "" }
            else root.note = d.needPlace ? "Choose a place: click here" : (d.error || "No forecast yet.")
        }
    }
    property int seq: 0
    function load() { seq += 1; exec.connectSource("mesocyclone weather #" + seq) }
    function openApp() { exec.connectSource("sh -c 'pgrep -u $(id -u) -f \"plasmawindowed org.veil.mesocyclone\" >/dev/null || setsid mesocyclone-app >/dev/null 2>&1 &' #o" + (++seq)) }
    Timer { interval: 10 * 60 * 1000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.load() }

    function hourLabel(iso) { var h = parseInt(iso.slice(11, 13)); return (h % 12 === 0 ? 12 : h % 12) + (h < 12 ? "a" : "p") }
    readonly property var sky: {
        if (!w || !w.ok) return ["#2a4c6e", "#0f1c2b"]
        var c = w.current.code, d = w.current.isDay
        if (c >= 95) return ["#4a3c72", "#171230"]
        if (c >= 51 && c <= 67 || c >= 80 && c <= 82) return d ? ["#56708c", "#1f2d3c"] : ["#24324a", "#0b111a"]
        if (c >= 71 && c <= 77 || c === 85 || c === 86) return d ? ["#9bb1c8", "#52667c"] : ["#2e3e58", "#111a28"]
        if (c === 3 || c === 45 || c === 48) return d ? ["#6a8199", "#2e3d4e"] : ["#202c3c", "#0c121b"]
        return d ? ["#3b9be0", "#12508f"] : ["#14285a", "#050c22"]
    }

    compactRepresentation: MouseArea {
        Layout.minimumWidth: row.implicitWidth
        onClicked: root.openApp()
        RowLayout {
            id: row
            anchors.centerIn: parent; spacing: 4
            WeatherIcon { Layout.preferredWidth: parent.parent.height * 0.8; Layout.preferredHeight: Layout.preferredWidth
                          code: root.w && root.w.ok ? root.w.current.code : 2; isDay: root.w && root.w.ok ? root.w.current.isDay : true }
            PlasmaComponents.Label { text: root.w && root.w.ok ? Math.round(root.w.current.temp) + "°" : "–" }
        }
    }

    fullRepresentation: MouseArea {
        id: card
        Layout.preferredWidth: 340
        Layout.preferredHeight: 210
        Layout.minimumWidth: 280
        Layout.minimumHeight: 170
        cursorShape: Qt.PointingHandCursor
        onClicked: root.openApp()
        Accessible.role: Accessible.Button
        Accessible.name: "Open Mesocyclone"

        Rectangle {
            anchors.fill: parent; radius: 18
            opacity: 0.92
            border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.35)
            gradient: Gradient {
                GradientStop { position: 0; color: root.sky[0] }
                GradientStop { position: 1; color: root.sky[1] }
            }
            Rectangle {   // gloss
                x: 1; y: 1; width: parent.width - 2; height: parent.height * 0.42; radius: 17
                gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0.26) } GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 0) } }
            }
        }
        Swirl { width: 180; height: 180; x: card.width - 110; y: -60; opacity: 0.12; running: false; clip: false }

        ColumnLayout {
            anchors.fill: parent; anchors.margins: 14; spacing: 6
            RowLayout {
                Layout.fillWidth: true; spacing: 10
                WeatherIcon {
                    Layout.preferredWidth: 78; Layout.preferredHeight: 78
                    code: root.w && root.w.ok ? root.w.current.code : 2
                    isDay: root.w && root.w.ok ? root.w.current.isDay : true
                }
                ColumnLayout {
                    spacing: 0; Layout.fillWidth: true
                    PlasmaComponents.Label { text: root.w && root.w.ok ? root.w.place.name : "Mesocyclone"; color: root.text2; font.pixelSize: 13; elide: Text.ElideRight; Layout.fillWidth: true }
                    PlasmaComponents.Label { text: root.w && root.w.ok ? Math.round(root.w.current.temp) + "°" : "–"; color: root.text1; font.pixelSize: 46; font.weight: Font.Light }
                }
                ColumnLayout {
                    spacing: 2
                    Layout.alignment: Qt.AlignTop
                    PlasmaComponents.Label { text: root.w && root.w.ok ? root.w.current.cond : ""; color: root.text1; font.weight: Font.DemiBold; Layout.alignment: Qt.AlignRight }
                    PlasmaComponents.Label {
                        text: root.w && root.w.ok && root.w.daily.length ? "H " + Math.round(root.w.daily[0].hi) + "°  L " + Math.round(root.w.daily[0].lo) + "°" : ""
                        color: root.text2; Layout.alignment: Qt.AlignRight
                    }
                    Kirigami.Icon {
                        visible: !!(root.w && root.w.ok && root.w.alerts && root.w.alerts.length)
                        source: "dialog-warning"; Layout.preferredWidth: 20; Layout.preferredHeight: 20; Layout.alignment: Qt.AlignRight
                        PlasmaComponents.ToolTip { text: root.w && root.w.alerts && root.w.alerts.length ? root.w.alerts[0].event : "" }
                    }
                }
            }
            // the next hours
            RowLayout {
                visible: !!(root.w && root.w.ok)
                Layout.fillWidth: true; Layout.fillHeight: true
                spacing: 0
                Repeater {
                    model: root.w && root.w.ok ? root.w.hourly.slice(1, 7) : []
                    ColumnLayout {
                        required property var modelData
                        Layout.fillWidth: true; spacing: 0
                        PlasmaComponents.Label { text: root.hourLabel(modelData.t); color: root.text2; font.pixelSize: 11; Layout.alignment: Qt.AlignHCenter }
                        WeatherIcon { code: modelData.code; isDay: modelData.isDay; Layout.preferredWidth: 28; Layout.preferredHeight: 28; Layout.alignment: Qt.AlignHCenter }
                        PlasmaComponents.Label { text: Math.round(modelData.temp) + "°"; color: root.text1; font.pixelSize: 13; Layout.alignment: Qt.AlignHCenter }
                    }
                }
            }
            PlasmaComponents.Label {
                visible: root.note.length > 0
                text: root.note; color: "#ffe08a"; font.pixelSize: 12
                wrapMode: Text.WordWrap; Layout.fillWidth: true
            }
            RowLayout {
                visible: !!(root.w && root.w.ok) && root.note.length === 0
                spacing: 4
                Kirigami.Icon { source: "security-high"; Layout.preferredWidth: 12; Layout.preferredHeight: 12 }
                PlasmaComponents.Label { text: "over Tor"; color: root.text2; font.pixelSize: 10 }
            }
        }
    }
}
