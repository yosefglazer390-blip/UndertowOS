// A Tide Notes note as a glass sticky note on the desktop. Pin one from Tide Notes (it puts
// this widget on the desktop with the note's id in its settings). Type straight into it;
// it saves as you go. When Tide Notes is locked it shows a lock and a password box instead.
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami
import "../code/tide.js" as Tide

PlasmoidItem {
    id: root
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation

    readonly property string noteId: Plasmoid.configuration.noteId || ""
    property var conn: null
    property string lockState: "starting"   // starting | locked | unlocked | vault-closed | gone | none
    property var note: null
    property string message: ""
    property bool busy: false
    readonly property color tint: (Tide.COLORS[note ? note.color : "sea"] || Tide.COLORS.sea).c

    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            disconnectSource(source)
            if (source === "tide-notes token") {
                var f = (data["stdout"] || "").trim().split(" ")
                if (f.length >= 2 && f[0]) { root.conn = { port: f[0], token: f[1] }; root.load(false) }
            }
        }
        function run(cmd) { connectSource(cmd) }
    }
    Component.onCompleted: exec.run("tide-notes token")

    function api(path, body, cb, poll) {
        Tide.call(root.conn, path, body, function (ok, d, code) {
            if (code === 0) { root.conn = null; exec.run("tide-notes token"); return }
            if (code === 423) { root.lockState = "locked"; root.note = null; return }
            if (cb) cb(ok, d, code)
        }, poll)
    }
    // fetch the note (poll = a background check, which doesn't count as using Tide Notes)
    function load(poll) {
        if (!root.noteId) { root.lockState = "gone"; return }
        api("/status", {}, function (ok, s) {
            if (!ok) return
            if (s.state !== "unlocked") { root.lockState = s.state; root.note = null; return }
            api("/get", { id: root.noteId }, function (ok2, d, code) {
                if (code === 404) { root.lockState = "gone"; root.note = null; return }
                if (!ok2) return
                root.lockState = "unlocked"
                // don't overwrite what's being typed
                if (!bodyArea.activeFocus && !saveTimer.running) { root.note = d; bodyArea.filling = true; bodyArea.text = d.body || ""; bodyArea.filling = false }
                else if (root.note) { var n = Object.assign({}, root.note); n.title = d.title; n.color = d.color; root.note = n }
            }, poll)
        }, poll)
    }
    function save() {
        if (!root.note) return
        api("/save", { note: { id: root.note.id, body: bodyArea.text } }, function (ok, d) { if (ok) root.note = d })
    }
    function unpin() {
        if (root.note && root.lockState === "unlocked") api("/save", { note: { id: root.note.id, sticky: false } })
        var remove = Plasmoid.internalAction("remove")
        if (remove) remove.trigger()
    }

    Timer { id: saveTimer; interval: 700; onTriggered: root.save() }
    Timer { interval: 4000; repeat: true; running: root.conn !== null; onTriggered: root.load(true) }

    fullRepresentation: Item {
        id: paper
        Layout.preferredWidth: 280; Layout.preferredHeight: 280
        Layout.minimumWidth: 180; Layout.minimumHeight: 150

        // the glass card, tinted with the note's colour
        Rectangle {
            id: cardBg
            anchors.fill: parent; anchors.margins: 6
            radius: 14
            border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.45)
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.rgba(root.tint.r, root.tint.g, root.tint.b, 0.55) }
                GradientStop { position: 0.12; color: Qt.rgba(root.tint.r * 0.45, root.tint.g * 0.45, root.tint.b * 0.45, 0.82) }
                GradientStop { position: 1; color: Qt.rgba(root.tint.r * 0.16, root.tint.g * 0.16, root.tint.b * 0.2, 0.9) }
            }
            // gloss on the top edge
            Rectangle {
                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 1
                height: 30; radius: 13
                gradient: Gradient { GradientStop { position: 0; color: "#55ffffff" } GradientStop { position: 1; color: "#00ffffff" } }
            }
            // a soft glow round the edge in the note's colour
            Rectangle {
                anchors.fill: parent; anchors.margins: -3; z: -1; radius: 17
                color: "transparent"; border.width: 3; border.color: Qt.rgba(root.tint.r, root.tint.g, root.tint.b, 0.35)
            }

            ColumnLayout {
                anchors.fill: parent; anchors.margins: 10; spacing: 4

                RowLayout {
                    Layout.fillWidth: true; spacing: 2
                    Kirigami.Icon { source: root.lockState === "unlocked" ? "window-pin" : "lock"; Layout.preferredWidth: 16; Layout.preferredHeight: 16; opacity: 0.85 }
                    PlasmaComponents.Label {
                        Layout.fillWidth: true; elide: Text.ElideRight
                        text: root.note ? (root.note.title || (root.note.body || "").trim().split("\n")[0] || "Untitled note") : "Tide Notes"
                        color: "white"; font.weight: Font.DemiBold
                    }
                    PlasmaComponents.ToolButton {
                        icon.name: "org.veil.tidenotes"; display: QQC2.AbstractButton.IconOnly; text: "Open in Tide Notes"
                        Layout.preferredWidth: 26; Layout.preferredHeight: 26
                        onClicked: exec.run("tide-notes-app")
                        PlasmaComponents.ToolTip { text: "Open in Tide Notes" }
                    }
                    PlasmaComponents.ToolButton {
                        icon.name: "window-close"; display: QQC2.AbstractButton.IconOnly; text: "Take off the desktop"
                        Layout.preferredWidth: 26; Layout.preferredHeight: 26
                        onClicked: root.unpin()
                        PlasmaComponents.ToolTip { text: "Take this note off the desktop (it stays in Tide Notes)" }
                    }
                }

                // the note
                QQC2.ScrollView {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    visible: root.lockState === "unlocked"
                    PlasmaComponents.TextArea {
                        id: bodyArea
                        property bool filling: false
                        wrapMode: TextEdit.Wrap
                        color: "white"
                        font.pixelSize: 14
                        placeholderText: "Write here…"
                        background: Item {}
                        onTextChanged: if (!filling && root.note) saveTimer.restart()
                        onActiveFocusChanged: if (!activeFocus && saveTimer.running) { saveTimer.stop(); root.save() }
                    }
                }

                // locked / not there
                ColumnLayout {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    visible: root.lockState !== "unlocked"
                    spacing: 6
                    Item { Layout.fillHeight: true }
                    Kirigami.Icon { source: root.lockState === "gone" ? "edit-delete" : "lock"; Layout.preferredWidth: 32; Layout.preferredHeight: 32; Layout.alignment: Qt.AlignHCenter }
                    PlasmaComponents.Label {
                        Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; color: "white"
                        text: root.lockState === "gone" ? "This note was deleted." : root.lockState === "vault-closed" ? "Open your Vault to see this note."
                              : root.lockState === "starting" ? "" : "Tide Notes is locked."
                    }
                    PlasmaComponents.TextField {
                        id: pw
                        visible: root.lockState === "locked"
                        Layout.fillWidth: true
                        echoMode: TextInput.Password; placeholderText: "Password"
                        onAccepted: unlockBtn.clicked()
                    }
                    PlasmaComponents.Label {
                        visible: root.message.length > 0 && root.lockState === "locked"
                        Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                        color: "#ffd0c8"; font.pixelSize: Kirigami.Theme.smallFont.pixelSize; text: root.message
                    }
                    PlasmaComponents.Button {
                        id: unlockBtn
                        visible: root.lockState === "locked"
                        Layout.alignment: Qt.AlignHCenter
                        enabled: pw.text.length > 0 && !root.busy
                        text: root.busy ? "One moment…" : "Unlock"; icon.name: "unlock"
                        onClicked: {
                            root.busy = true; root.message = ""
                            root.api("/unlock", { password: pw.text }, function (ok, d) {
                                root.busy = false
                                if (!ok) { root.message = d.error || "That didn't work."; pw.selectAll(); return }
                                pw.text = ""; root.load(false)
                            })
                        }
                    }
                    PlasmaComponents.Button {
                        visible: root.lockState === "gone"
                        Layout.alignment: Qt.AlignHCenter
                        text: "Remove from desktop"; onClicked: root.unpin()
                    }
                    Item { Layout.fillHeight: true }
                }
            }
        }
    }
}
