// Tide Pool: Undertow's games. All sixteen games are drawn on one canvas by
// ../code/arcade.js (made by tools/build-arcade.py from assets/arcade/src); this file only
// hands it the mouse, the keyboard, sounds and somewhere to keep scores.
import QtQuick
import QtQuick.Layouts
import QtCore
import QtMultimedia
import org.kde.plasma.plasmoid
import "../code/arcade.js" as Arcade

PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation
    Plasmoid.icon: "org.veil.tidepool"

    property var app: null
    property var store: ({})

    // scores and choices, kept between runs
    Settings {
        id: saved
        location: StandardPaths.writableLocation(StandardPaths.ConfigLocation) + "/undertow-tidepool.conf"
        property string scores: "{}"
    }

    // one sound player per sound name
    readonly property var soundNames: ["click", "tick", "slide", "pop", "move", "rotate", "drop", "flag", "line", "bigline", "levelup", "boom", "win", "lose"]
    property var sounds: ({})
    Instantiator {
        model: root.soundNames
        delegate: SoundEffect {
            required property string modelData
            source: Qt.resolvedUrl("../sounds/" + modelData + ".wav")
            volume: 0.85
        }
        onObjectAdded: (index, object) => { var s = root.sounds; s[root.soundNames[index]] = object; root.sounds = s }
    }

    function playSound(name) { var s = sounds[name]; if (s) { s.stop(); s.play() } }

    Component.onCompleted: {
        try { store = JSON.parse(saved.scores || "{}") } catch (e) { store = {} }
        app = Arcade.create({
            sound: function (n) { root.playSound(n) },
            load: function (k, d) { return root.store.hasOwnProperty(k) ? root.store[k] : d },
            save: function (k, v) { var s = root.store; s[k] = v; root.store = s; saved.scores = JSON.stringify(s) }
        })
    }

    fullRepresentation: Item {
        id: win
        Layout.preferredWidth: 1120
        Layout.preferredHeight: 793
        Layout.minimumWidth: 640
        Layout.minimumHeight: 453
        focus: true

        Canvas {
            id: board
            anchors.fill: parent
            renderStrategy: Canvas.Cooperative
            onPaint: {
                if (!root.app) return
                root.app.draw(getContext("2d"), width, height)
            }
            onWidthChanged: if (root.app) { root.app.dirty = true; requestPaint() }
            onHeightChanged: if (root.app) { root.app.dirty = true; requestPaint() }
        }

        // the game clock: about 60 times a second, drawing only when something changed
        property real last: 0
        Timer {
            interval: 16; repeat: true; running: win.visible
            onTriggered: {
                var now = Date.now(), dt = win.last ? (now - win.last) / 1000 : 0.016
                win.last = now
                if (root.app && root.app.tick(dt)) board.requestPaint()
            }
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            hoverEnabled: true
            function which(b) { return b === Qt.RightButton ? 2 : (b === Qt.MiddleButton ? 1 : 0) }
            onPressed: (m) => { win.forceActiveFocus(); if (root.app) { root.app.press(m.x, m.y, which(m.button)); board.requestPaint() } }
            onReleased: (m) => { if (root.app) { root.app.release(m.x, m.y, which(m.button)); board.requestPaint() } }
            onPositionChanged: (m) => { if (root.app) root.app.move(m.x, m.y) }
            onExited: if (root.app) root.app.move(-9999, -9999)
            onWheel: (w) => w.accepted = true
        }

        function keyName(e) {
            switch (e.key) {
            case Qt.Key_Left: return "Left"
            case Qt.Key_Right: return "Right"
            case Qt.Key_Up: return "Up"
            case Qt.Key_Down: return "Down"
            case Qt.Key_Space: return "Space"
            case Qt.Key_Return: case Qt.Key_Enter: return "Enter"
            case Qt.Key_Escape: return "Escape"
            case Qt.Key_Backspace: return "Backspace"
            case Qt.Key_Shift: return "Shift"
            case Qt.Key_Control: return "Ctrl"
            }
            if (e.modifiers & Qt.ControlModifier) return ""
            return e.text && e.text.length === 1 ? e.text.toLowerCase() : ""
        }
        Keys.onPressed: (e) => {
            var k = keyName(e)
            if (k && root.app) { root.app.key(k); board.requestPaint(); e.accepted = true }
        }
        Keys.onReleased: (e) => {
            if (e.isAutoRepeat) return
            var k = keyName(e)
            if (k && root.app) { root.app.keyUp(k); e.accepted = true }
        }
        onActiveFocusChanged: if (!activeFocus && root.app) ["Left", "Right", "Up", "Down", "Space", "Shift", "z", "m", "a", "d", "w", "s"].forEach(function (k) { root.app.keyUp(k) })
        Component.onCompleted: forceActiveFocus()
    }
}
