// Undertow Screensaver: fills the screen with a moving scene (and a clock) until the mouse
// moves or a key is pressed. Started by `undertow-screensaver start` when the computer has
// been idle; the window rule makes it full screen and keeps it on top.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation
    Plasmoid.icon: "preferences-desktop-screensaver"

    property var cfg: ({ scene: "bubbles", clock: "on", logo: "on", amount: "55" })

    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            disconnectSource(source)
            if (source !== "undertow-screensaver get") return
            var m = {}
            ;(data["stdout"] || "").split("\n").forEach(function (l) { var i = l.indexOf("="); if (i > 0) m[l.slice(0, i).replace("screensaver-", "").replace("screensaver", "scene")] = l.slice(i + 1) })
            if (m.scene === "off") m.scene = "random"
            root.cfg = m
        }
    }
    Component.onCompleted: exec.connectSource("undertow-screensaver get")
    // when the lock screen comes on it shows the same scene, so this window can go
    Timer { interval: 2000; running: true; repeat: true; onTriggered: exec.connectSource("undertow-screensaver if-locked-stop") }

    function leave() {
        exec.connectSource("undertow-screensaver stop")
        Qt.quit()
    }

    fullRepresentation: Item {
        id: win
        Layout.preferredWidth: 1280
        Layout.preferredHeight: 800
        focus: true
        Rectangle { anchors.fill: parent; color: "black" }

        SceneView {
            id: sv
            anchors.fill: parent
            scene: root.cfg.scene || "bubbles"
            amount: parseInt(root.cfg.amount) || 55
            logo: root.cfg.logo !== "off"
        }

        // the clock, bottom left, gently glowing
        Column {
            visible: root.cfg.clock !== "off"
            anchors.left: parent.left; anchors.bottom: parent.bottom
            anchors.margins: Math.max(28, parent.height * 0.05)
            spacing: 2
            Text {
                id: timeText
                color: "white"; opacity: 0.92
                font.pixelSize: Math.max(48, win.height * 0.09); font.weight: Font.Light
                style: Text.Raised; styleColor: "#4000a0d0"
            }
            Text {
                id: dateText
                color: "#bfeaff"; opacity: 0.85
                font.pixelSize: Math.max(18, win.height * 0.028)
            }
            Timer {
                interval: 1000; running: true; repeat: true; triggeredOnStart: true
                onTriggered: {
                    var d = new Date()
                    timeText.text = d.toLocaleTimeString(Qt.locale(), Locale.ShortFormat)
                    dateText.text = d.toLocaleDateString(Qt.locale(), "dddd d MMMM")
                }
            }
        }

        // any key, click or real mouse movement ends it (after a moment, so the
        // movement that happens as the window opens doesn't)
        property bool armed: false
        Timer { interval: 1200; running: true; onTriggered: win.armed = true }
        property point first: Qt.point(-1, -1)
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.BlankCursor
            acceptedButtons: Qt.AllButtons
            onPressed: if (win.armed) root.leave()
            onWheel: if (win.armed) root.leave()
            onPositionChanged: (m) => {
                if (!win.armed) return
                if (win.first.x < 0) { win.first = Qt.point(m.x, m.y); return }
                if (Math.abs(m.x - win.first.x) + Math.abs(m.y - win.first.y) > 12) root.leave()
            }
        }
        Keys.onPressed: (e) => { if (win.armed) root.leave(); e.accepted = true }
        Component.onCompleted: forceActiveFocus()
    }
}
