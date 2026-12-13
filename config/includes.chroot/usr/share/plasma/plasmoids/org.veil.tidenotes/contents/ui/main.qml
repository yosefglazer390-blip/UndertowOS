// Tide Notes: encrypted notes and a journal, with sticky notes for the desktop.
// Everything is kept by the `tide-notes` helper, which holds the key while unlocked and
// answers on 127.0.0.1 with a secret token (see /usr/bin/tide-notes).
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami
import "../code/tide.js" as Tide

PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation
    Plasmoid.icon: "org.veil.tidenotes"

    readonly property color text1: "#e8edf2"
    readonly property color text2: "#a3b1c0"
    readonly property color accent: Kirigami.Theme.highlightColor

    // ---- state ----
    property var conn: null                 // {port, token}
    property string lockState: "starting"   // starting | none | locked | unlocked | vault-closed | broken
    property string place: "home"           // home | vault
    property int idleLock: 30
    property var notes: []                  // summaries from /list
    property string mode: "note"            // note | journal
    property string query: ""
    property var current: null              // the note being edited
    property string saveState: ""           // "" | saving | saved | error
    property string message: ""
    property bool busy: false

    readonly property var shown: notes.filter(function (n) {
        if (n.kind !== root.mode) return false
        var q = root.query.trim().toLowerCase()
        return !q.length || (n.title || "").toLowerCase().indexOf(q) >= 0 || (n.preview || "").toLowerCase().indexOf(q) >= 0
    })

    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            disconnectSource(source)
            if (source === "tide-notes token") {
                var f = (data["stdout"] || "").trim().split(" ")
                if (f.length >= 2 && f[0]) { root.conn = { port: f[0], token: f[1] }; root.refresh() }
                else { root.lockState = "broken"; root.message = "Tide Notes couldn't start its helper." }
            }
        }
        function run(cmd) { connectSource(cmd) }
    }
    Component.onCompleted: exec.run("tide-notes token")

    // the list as a ListModel (so the journal can have month headings)
    ListModel { id: listModel }
    onShownChanged: {
        // same notes in the same order (e.g. after an autosave): just update them, so the list doesn't jump
        var same = listModel.count === shown.length
        for (var j = 0; same && j < shown.length; j++) same = listModel.get(j).nid === shown[j].id
        if (same) {
            for (var k = 0; k < shown.length; k++) {
                var m = shown[k]
                listModel.set(k, { title: m.title || "", preview: m.preview || "", tint: m.color || "sea", pinned: !!m.sticky, updated: m.updated || "" })
            }
            return
        }
        listModel.clear()
        for (var i = 0; i < shown.length; i++) {
            var n = shown[i]
            listModel.append({ nid: n.id, title: n.title || "", preview: n.preview || "", tint: n.color || "sea", pinned: !!n.sticky,
                               updated: n.updated || "", kind: n.kind || "note", month: Tide.monthOf(n.created) })
        }
    }
    // fill the editor only when a different note is opened (not while typing in it)
    readonly property string currentId: current ? current.id : ""
    onCurrentIdChanged: fillEditor()
    signal fillEditor()

    function api(path, body, cb, poll) {
        Tide.call(root.conn, path, body, function (ok, d, code) {
            if (code === 423) { root.lockState = "locked"; root.current = null; root.notes = []; return }
            if (code === 0 && !poll) { root.conn = null; exec.run("tide-notes token") }  // the helper went away: start it again
            if (cb) cb(ok, d)
        }, poll)
    }
    function refresh() {
        api("/status", {}, function (ok, d) {
            if (!ok) return
            root.lockState = d.state; root.place = d.where || "home"; root.idleLock = d.idleLock || 0
            if (d.state === "unlocked") loadList()
        })
    }
    function loadList(selectId) {
        api("/list", {}, function (ok, d) {
            if (!ok) return
            root.notes = d.notes || []
            var want = selectId || (root.current ? root.current.id : "")
            if (want) { open(want); return }
            if (!root.current && root.shown.length) open(root.shown[0].id)
        })
    }
    function open(id) {
        flush()
        api("/get", { id: id }, function (ok, d) { if (ok) { root.current = d; root.saveState = "" } })
    }
    function flush() { if (saveTimer.running) { saveTimer.stop(); save() } }
    function save() {
        if (!root.current) return
        root.saveState = "saving"
        var c = root.current
        api("/save", { note: { id: c.id, title: c.title, body: c.body, color: c.color, sticky: c.sticky } }, function (ok, d) {
            root.saveState = ok ? "saved" : "error"
            if (ok) {
                // update its row in place (the list re-sorts next time it loads)
                var list = root.notes.slice()
                var body = (d.body || "").trim()
                for (var i = 0; i < list.length; i++) if (list[i].id === d.id) {
                    list[i] = { id: d.id, kind: d.kind, title: (d.title || "").trim() ? d.title : body.split("\n")[0].slice(0, 60),
                                color: d.color, sticky: d.sticky, created: d.created, updated: d.updated,
                                preview: body.replace(/\s+/g, " ").slice(0, 120) }
                }
                root.notes = list
                if (root.current && root.current.id === d.id) { var c2 = Object.assign({}, root.current); c2.updated = d.updated; root.current = c2 }
            }
        })
    }
    function edit(field, value) {
        if (!root.current) return
        var c = Object.assign({}, root.current); c[field] = value; root.current = c
        root.saveState = "saving"; saveTimer.restart()
    }
    function newNote() {
        flush()
        if (root.mode === "journal") { api("/today", {}, function (ok, d) { if (ok) loadList(d.id) }); return }
        api("/save", { note: { kind: "note", title: "", body: "", color: "sea" } }, function (ok, d) {
            if (ok) { loadList(d.id); titleFocus.restart() }
        })
    }
    function remove() {
        if (!root.current) return
        var c = root.current
        api("/delete", { id: c.id }, function (ok, d) {
            if (!ok) return
            if (d.sticky) exec.run("tide-notes unpin " + c.id)
            root.current = null; loadList()
        })
    }
    function pin(on) {
        if (!root.current) return
        exec.run("tide-notes " + (on ? "pin " : "unpin ") + root.current.id)
        edit("sticky", on); flush()
    }

    Timer { id: saveTimer; interval: 700; onTriggered: root.save() }
    Timer { id: titleFocus; interval: 250; onTriggered: titleField.forceActiveFocus() }
    // notice when the helper locks by itself (screen lock, idle) or the Vault closes
    Timer { interval: 4000; repeat: true; running: root.conn !== null
            onTriggered: root.api("/status", {}, function (ok, d) {
                if (!ok) return
                if (d.state !== root.lockState) { root.lockState = d.state; root.place = d.where || root.place; if (d.state !== "unlocked") { root.current = null; root.notes = [] } else loadList() }
            }, true) }

    // ================================================================== the window
    fullRepresentation: Item {
        id: win
        Layout.preferredWidth: 1000
        Layout.preferredHeight: 680
        Layout.minimumWidth: 760
        Layout.minimumHeight: 520

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0; color: "#232b35" }
                GradientStop { position: 1; color: "#0f141a" }
            }
        }

        // ---------------- lock screens ----------------
        Item {
            anchors.fill: parent
            visible: root.lockState !== "unlocked"

            Rectangle {
                id: card
                anchors.centerIn: parent
                width: 420; height: cardCol.implicitHeight + 48
                radius: 16
                border.width: 1; border.color: "#38ffffff"
                gradient: Gradient {
                    GradientStop { position: 0; color: "#3a4552" }
                    GradientStop { position: 0.08; color: "#252d37" }
                    GradientStop { position: 1; color: "#151b22" }
                }
                ColumnLayout {
                    id: cardCol
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 24
                    spacing: 12
                    Kirigami.Icon { source: "org.veil.tidenotes"; Layout.preferredWidth: 88; Layout.preferredHeight: 88; Layout.alignment: Qt.AlignHCenter }
                    PlasmaComponents.Label {
                        Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter
                        text: root.lockState === "none" ? "Welcome to Tide Notes" : root.lockState === "vault-closed" ? "Your notes are in the Vault"
                              : root.lockState === "starting" ? "Opening Tide Notes…" : root.lockState === "broken" ? "Tide Notes can't start" : "Tide Notes is locked"
                        font.pixelSize: 20; font.weight: Font.DemiBold; color: root.text1
                    }
                    PlasmaComponents.Label {
                        Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; color: root.text2
                        text: root.lockState === "none" ? "Choose a password to keep your notes encrypted. " + (root.place === "vault" ? "They'll be kept in your Vault." : "When your Vault is open, they'll be kept inside it.")
                              : root.lockState === "vault-closed" ? "Open your Vault to read and write your notes."
                              : root.lockState === "broken" ? root.message
                              : root.lockState === "locked" ? "Enter your Tide Notes password." + (root.place === "vault" ? " (Kept in your Vault.)" : "") : ""
                    }
                    PlasmaComponents.TextField {
                        id: pw1
                        visible: root.lockState === "none" || root.lockState === "locked"
                        Layout.fillWidth: true
                        echoMode: TextInput.Password
                        placeholderText: root.lockState === "none" ? "New password (6 or more characters)" : "Password"
                        onAccepted: root.lockState === "none" ? pw2.forceActiveFocus() : unlockBtn.clicked()
                        Component.onCompleted: forceActiveFocus()
                    }
                    PlasmaComponents.TextField {
                        id: pw2
                        visible: root.lockState === "none"
                        Layout.fillWidth: true
                        echoMode: TextInput.Password
                        placeholderText: "The same password again"
                        onAccepted: unlockBtn.clicked()
                    }
                    PlasmaComponents.Label {
                        visible: root.lockState === "none"
                        Layout.fillWidth: true; wrapMode: Text.WordWrap; color: "#ffcf7a"
                        font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                        text: "Write it down somewhere safe. If you forget it, nobody can open your notes, not even Undertow."
                    }
                    PlasmaComponents.Label {
                        visible: root.message.length > 0 && root.lockState !== "broken"
                        Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                        color: "#ff8a7a"; text: root.message
                    }
                    PlasmaComponents.Button {
                        id: unlockBtn
                        visible: root.lockState === "none" || root.lockState === "locked"
                        Layout.fillWidth: true
                        enabled: !root.busy && pw1.text.length > 0
                        text: root.busy ? "One moment…" : (root.lockState === "none" ? "Create my notes" : "Unlock")
                        icon.name: root.lockState === "none" ? "document-new" : "unlock"
                        onClicked: {
                            root.message = ""
                            if (root.lockState === "none") {
                                if (pw1.text.length < 6) { root.message = "Choose a password of at least 6 characters."; return }
                                if (pw1.text !== pw2.text) { root.message = "The two passwords aren't the same."; return }
                            }
                            root.busy = true
                            root.api(root.lockState === "none" ? "/setup" : "/unlock", { password: pw1.text }, function (ok, d) {
                                root.busy = false
                                if (!ok) { root.message = d.error || "That didn't work."; pw1.selectAll(); pw1.forceActiveFocus(); return }
                                pw1.text = ""; pw2.text = ""
                                root.lockState = d.state; root.place = d.where; root.loadList()
                            })
                        }
                    }
                    PlasmaComponents.Button {
                        visible: root.lockState === "vault-closed"
                        Layout.fillWidth: true
                        text: "Open the Vault"; icon.name: "org.veil.vault"
                        onClicked: exec.run("veil-vault")
                    }
                }
            }
        }

        // ---------------- the notes ----------------
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 10
            visible: root.lockState === "unlocked"

            // top bar
            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Kirigami.Icon { source: "org.veil.tidenotes"; Layout.preferredWidth: 30; Layout.preferredHeight: 30 }
                PlasmaComponents.Label { text: "Tide Notes"; font.pixelSize: 18; font.weight: Font.DemiBold; color: root.text1 }
                Rectangle {   // where the notes are kept
                    radius: 10; color: "#2a3a4a"; border.width: 1; border.color: "#40ffffff"
                    Layout.preferredHeight: 22; Layout.preferredWidth: whereRow.implicitWidth + 16
                    RowLayout {
                        id: whereRow
                        anchors.centerIn: parent; spacing: 5
                        Kirigami.Icon { source: root.place === "vault" ? "org.veil.vault" : "lock"; Layout.preferredWidth: 14; Layout.preferredHeight: 14 }
                        PlasmaComponents.Label { text: root.place === "vault" ? "Encrypted · in your Vault" : "Encrypted · on this computer"; color: root.text2; font.pixelSize: Kirigami.Theme.smallFont.pixelSize }
                    }
                }
                Item { Layout.fillWidth: true }
                PlasmaComponents.ToolButton {
                    icon.name: "configure"; text: "Settings"; display: QQC2.AbstractButton.IconOnly
                    onClicked: settingsPop.open()
                    PlasmaComponents.ToolTip { text: "When Tide Notes locks itself, and your password" }
                }
                PlasmaComponents.Button {
                    icon.name: "lock"; text: "Lock"
                    onClicked: { root.flush(); root.api("/lock", {}, function (ok, d) { root.lockState = "locked"; root.current = null; root.notes = [] }) }
                }
            }

            RowLayout {
                Layout.fillWidth: true; Layout.fillHeight: true
                spacing: 12

                // ---- the list ----
                Rectangle {
                    Layout.preferredWidth: 290; Layout.fillHeight: true
                    radius: 12; color: "#14ffffff"; border.width: 1; border.color: "#26ffffff"
                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 10; spacing: 8
                        RowLayout {   // Notes | Journal
                            Layout.fillWidth: true; spacing: 6
                            Repeater {
                                model: [{ id: "note", label: "Notes", icon: "view-pim-notes" }, { id: "journal", label: "Journal", icon: "view-calendar-day" }]
                                delegate: PlasmaComponents.Button {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    text: modelData.label; icon.name: modelData.icon
                                    checkable: true; checked: root.mode === modelData.id
                                    onClicked: { root.flush(); root.mode = modelData.id; root.current = null; if (root.shown.length) root.open(root.shown[0].id) }
                                }
                            }
                        }
                        PlasmaComponents.TextField {
                            Layout.fillWidth: true
                            placeholderText: root.mode === "journal" ? "Search your journal" : "Search notes"
                            text: root.query; onTextChanged: root.query = text
                        }
                        ListView {
                            id: list
                            Layout.fillWidth: true; Layout.fillHeight: true
                            clip: true; spacing: 4
                            model: listModel
                            section.property: root.mode === "journal" ? "month" : ""
                            section.delegate: PlasmaComponents.Label {
                                required property string section
                                text: section.toUpperCase(); color: root.accent; topPadding: 8; bottomPadding: 2; leftPadding: 4
                                font.pixelSize: Kirigami.Theme.smallFont.pixelSize; font.letterSpacing: 1.2; font.weight: Font.DemiBold
                            }
                            delegate: MouseArea {
                                id: row
                                required property string nid
                                required property string title
                                required property string preview
                                required property string tint
                                required property bool pinned
                                required property string updated
                                required property string kind
                                readonly property bool sel: root.current && root.current.id === nid
                                width: list.width; height: 64
                                hoverEnabled: true
                                onClicked: root.open(nid)
                                Rectangle {
                                    anchors.fill: parent; radius: 8
                                    color: row.sel ? "#3a4a90d9" : (row.containsMouse ? "#18ffffff" : "transparent")
                                    border.width: row.sel ? 1 : 0; border.color: "#668fbbe8"
                                }
                                Rectangle {   // the note's colour
                                    anchors.left: parent.left; anchors.leftMargin: 6; anchors.verticalCenter: parent.verticalCenter
                                    width: 4; height: parent.height - 18; radius: 2
                                    color: (Tide.COLORS[row.tint] || Tide.COLORS.sea).c
                                }
                                ColumnLayout {
                                    anchors.fill: parent; anchors.leftMargin: 18; anchors.rightMargin: 8; anchors.topMargin: 7; anchors.bottomMargin: 7
                                    spacing: 1
                                    RowLayout {
                                        Layout.fillWidth: true; spacing: 6
                                        PlasmaComponents.Label { text: row.title || "Untitled note"; color: root.text1; font.weight: Font.DemiBold; elide: Text.ElideRight; Layout.fillWidth: true }
                                        Kirigami.Icon { visible: row.pinned; source: "window-pin"; Layout.preferredWidth: 14; Layout.preferredHeight: 14 }
                                        PlasmaComponents.Label { text: Tide.when(row.updated); color: root.text2; font.pixelSize: Kirigami.Theme.smallFont.pixelSize }
                                    }
                                    PlasmaComponents.Label {
                                        Layout.fillWidth: true; text: row.preview || (row.kind === "journal" ? "Nothing written yet" : "Empty note")
                                        color: root.text2; elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.WordWrap
                                        font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                                    }
                                }
                            }
                            PlasmaComponents.Label {
                                anchors.centerIn: parent; width: parent.width - 30
                                visible: list.count === 0
                                horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; color: root.text2
                                text: root.query.length ? "Nothing matches." : (root.mode === "journal" ? "No journal entries yet. Start today's below." : "No notes yet.")
                            }
                        }
                        PlasmaComponents.Button {
                            Layout.fillWidth: true
                            icon.name: root.mode === "journal" ? "view-calendar-day" : "document-new"
                            text: root.mode === "journal" ? "Write today's entry" : "New note"
                            onClicked: root.newNote()
                        }
                    }
                }

                // ---- the editor ----
                Rectangle {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    radius: 12; color: "#10ffffff"; border.width: 1; border.color: "#26ffffff"
                    PlasmaComponents.Label {
                        anchors.centerIn: parent
                        visible: !root.current
                        color: root.text2
                        text: root.mode === "journal" ? "Pick an entry, or write today's." : "Pick a note, or make a new one."
                    }
                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 14; spacing: 8
                        visible: !!root.current
                        PlasmaComponents.TextField {
                            id: titleField
                            Layout.fillWidth: true
                            readOnly: root.current && root.current.kind === "journal"
                            placeholderText: "Title"
                            font.pixelSize: 20; font.weight: Font.DemiBold
                            background: Item {}
                            onTextEdited: root.edit("title", text)
                            Connections { target: root; function onFillEditor() { titleField.text = root.current ? (root.current.title || "") : "" } }
                        }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 6
                            Repeater {
                                model: Tide.ORDER
                                delegate: MouseArea {
                                    id: chip
                                    required property string modelData
                                    Layout.preferredWidth: 22; Layout.preferredHeight: 22
                                    hoverEnabled: true
                                    onClicked: root.edit("color", modelData)
                                    Rectangle {
                                        anchors.fill: parent; radius: 11
                                        color: Tide.COLORS[chip.modelData].c
                                        border.width: root.current && root.current.color === chip.modelData ? 3 : 1
                                        border.color: root.current && root.current.color === chip.modelData ? "white" : "#80000000"
                                    }
                                    PlasmaComponents.ToolTip { text: Tide.COLORS[chip.modelData].label; visible: chip.containsMouse }
                                }
                            }
                            Item { Layout.fillWidth: true }
                            PlasmaComponents.Label {
                                color: root.saveState === "error" ? "#ff8a7a" : root.text2
                                font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                                text: root.saveState === "saving" ? "Saving…" : root.saveState === "error" ? "Couldn't save" : (root.current ? "Saved · " + Tide.when(root.current.updated) : "")
                            }
                            PlasmaComponents.Button {
                                icon.name: "window-pin"
                                text: root.current && root.current.sticky ? "On the desktop" : "Pin to desktop"
                                checkable: true; checked: !!(root.current && root.current.sticky)
                                onClicked: root.pin(checked)
                                PlasmaComponents.ToolTip { text: "Show this note as a sticky note on your desktop" }
                            }
                            PlasmaComponents.ToolButton {
                                icon.name: "edit-delete"; text: "Delete"; display: QQC2.AbstractButton.IconOnly
                                onClicked: confirmDelete.open()
                                PlasmaComponents.ToolTip { text: "Delete this note" }
                            }
                        }
                        Rectangle { Layout.fillWidth: true; height: 1; color: "#26ffffff" }
                        QQC2.ScrollView {
                            Layout.fillWidth: true; Layout.fillHeight: true
                            PlasmaComponents.TextArea {
                                id: bodyArea
                                wrapMode: TextEdit.Wrap
                                property bool filling: false
                                Connections { target: root; function onFillEditor() { bodyArea.filling = true; bodyArea.text = root.current ? (root.current.body || "") : ""; bodyArea.filling = false } }
                                placeholderText: root.current && root.current.kind === "journal" ? "How was today?" : "Write here…"
                                font.pixelSize: 15
                                background: Item {}
                                onTextChanged: if (!filling && root.current) root.edit("body", text)
                            }
                        }
                    }
                }
            }
        }

        // ---------------- delete? ----------------
        QQC2.Popup {
            id: confirmDelete
            anchors.centerIn: parent; modal: true; padding: 18
            background: Rectangle { radius: 12; color: "#232b35"; border.width: 1; border.color: "#40ffffff" }
            ColumnLayout {
                spacing: 12
                PlasmaComponents.Label { text: "Delete “" + (root.current ? (root.current.title || "Untitled note") : "") + "”?"; color: root.text1; font.weight: Font.DemiBold }
                PlasmaComponents.Label { text: "It can't be brought back."; color: root.text2 }
                RowLayout {
                    Layout.alignment: Qt.AlignRight
                    PlasmaComponents.Button { text: "Keep it"; onClicked: confirmDelete.close() }
                    PlasmaComponents.Button { text: "Delete"; icon.name: "edit-delete"; onClicked: { confirmDelete.close(); root.remove() } }
                }
            }
        }

        // ---------------- settings ----------------
        QQC2.Popup {
            id: settingsPop
            anchors.centerIn: parent; modal: true; padding: 18; width: 400
            background: Rectangle { radius: 12; color: "#232b35"; border.width: 1; border.color: "#40ffffff" }
            property string note: ""
            onOpened: { oldPw.text = ""; newPw.text = ""; note = "" }
            ColumnLayout {
                anchors.left: parent.left; anchors.right: parent.right
                spacing: 10
                PlasmaComponents.Label { text: "Lock Tide Notes"; color: root.text1; font.weight: Font.DemiBold }
                PlasmaComponents.Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; color: root.text2; font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                    text: "It always locks when your screen locks. It can also lock when you haven't used it for a while." }
                PlasmaComponents.ComboBox {
                    Layout.fillWidth: true
                    readonly property var mins: [15, 30, 60, 0]
                    model: ["After 15 minutes without use", "After 30 minutes without use", "After an hour without use", "Only when the screen locks"]
                    currentIndex: Math.max(0, mins.indexOf(root.idleLock))
                    onActivated: (i) => root.api("/settings", { idleLock: mins[i] }, function (ok, d) { if (ok) root.idleLock = d.idleLock })
                }
                Rectangle { Layout.fillWidth: true; height: 1; color: "#26ffffff" }
                PlasmaComponents.Label { text: "Change your password"; color: root.text1; font.weight: Font.DemiBold }
                PlasmaComponents.TextField { id: oldPw; Layout.fillWidth: true; echoMode: TextInput.Password; placeholderText: "Current password" }
                PlasmaComponents.TextField { id: newPw; Layout.fillWidth: true; echoMode: TextInput.Password; placeholderText: "New password (6 or more characters)" }
                PlasmaComponents.Label { visible: settingsPop.note.length > 0; Layout.fillWidth: true; wrapMode: Text.WordWrap; text: settingsPop.note; color: root.text2 }
                RowLayout {
                    Layout.alignment: Qt.AlignRight
                    PlasmaComponents.Button { text: "Close"; onClicked: settingsPop.close() }
                    PlasmaComponents.Button {
                        text: "Change password"; enabled: oldPw.text.length > 0 && newPw.text.length > 0
                        onClicked: root.api("/password", { old: oldPw.text, "new": newPw.text }, function (ok, d) {
                            settingsPop.note = ok ? "Done. Use your new password from now on." : (d.error || "That didn't work.")
                            if (ok) { oldPw.text = ""; newPw.text = "" }
                        })
                    }
                }
            }
        }
    }
}
