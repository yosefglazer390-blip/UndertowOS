// Riptide Player: Undertow's video player.
// Plays with Qt Multimedia (FFmpeg underneath, with hardware decoding where the graphics
// card has it). The `riptide` helper does the rest: the file to open, subtitles next to
// the video, recent videos and where you stopped, thumbnails, the next video in the folder,
// keeping the screen on, pausing Lagoon, and floating small in the corner (mini mode).
import QtQml
import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Dialogs
import QtQuick.Controls as QQC2
import QtMultimedia
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation
    Plasmoid.icon: "org.veil.riptide"

    readonly property color text1: "#e8edf2"
    readonly property color text2: "#a3b1c0"
    readonly property color glow: "#6fd3ff"
    readonly property color sea: "#3fc8ff"

    // ---- what's playing
    property string file: ""                 // local path of the video, "" on the start screen
    readonly property string title: file ? file.replace(/^.*\//, "").replace(/\.[^.]*$/, "") : ""
    property var near: ({ prev: "", next: "", index: 0, count: 0 })
    property var cues: []                    // subtitles from a file: [[start, end, text], …]
    property string cueLabel: ""             // which subtitle file is showing ("" = none from a file)
    property var subFiles: []                // subtitle files found next to the video
    property real resumeAt: 0                // seconds to jump to once the video has loaded
    property string notice: ""               // a short message over the video
    property bool failed: false
    property string failure: ""
    property bool ended: false
    property int countdown: 0                // "next video in N…"

    // ---- the start screen
    property var recent: []
    property var thumbs: ({})                // path → thumbnail path
    property bool privateSession: false

    // ---- the window
    property bool fullscreen: false
    property bool mini: false
    property bool controlsShown: true
    property bool overBar: false             // the pointer is over the control bar (set by the window)
    property var qwin: null                  // the window itself (set by the window, for full screen)
    property int seq: 0

    readonly property bool playing: player.playbackState === MediaPlayer.PlayingState

    function q(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'" }
    function run(cmd) { exec.connectSource(cmd + " #" + (++seq)) }
    function clock(ms) {
        var s = Math.max(0, Math.floor(ms / 1000)), h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60)
        s = s % 60
        return (h ? h + ":" + (m < 10 ? "0" : "") : "") + m + ":" + (s < 10 ? "0" : "") + s
    }
    function say(msg) { root.notice = msg; noticeTimer.restart() }

    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            disconnectSource(source)
            var o = (data["stdout"] || "").trim()
            if (source.indexOf("riptide --take") === 0) {
                if (o) root.open(o)
            } else if (source.indexOf("riptide history") === 0) {
                try { var h = JSON.parse(o) } catch (e) { return }
                root.privateSession = !!h.private
                root.recent = h.items.filter(function (i) { return i.exists }).slice(0, 12)
                for (var k = 0; k < root.recent.length; k++)
                    if (!root.thumbs[root.recent[k].path]) root.run("riptide thumb " + root.q(root.recent[k].path))
                if (root.resumeAt < 0) {                     // opening: look up where we stopped
                    root.resumeAt = 0
                    for (var j = 0; j < h.items.length; j++)
                        if (h.items[j].path === root.file && h.items[j].pos > 5) root.resumeAt = h.items[j].pos
                    root.applyResume()                       // in case the video loaded first
                }
            } else if (source.indexOf("riptide thumb ") === 0) {
                if (o) {
                    var p = source.slice(14, source.lastIndexOf(" #"))
                    p = p.replace(/^'|'$/g, "").replace(/'\\''/g, "'")
                    var t = Object.assign({}, root.thumbs); t[p] = "file://" + o; root.thumbs = t
                }
            } else if (source.indexOf("riptide near ") === 0) {
                try { root.near = JSON.parse(o) } catch (e2) {}
            } else if (source.indexOf("riptide subs ") === 0) {
                try { var s = JSON.parse(o) } catch (e3) { return }
                if (s.files !== undefined) root.subFiles = s.files
                else if (s.ok) { root.cues = s.cues; if (!s.cues.length) root.say("That subtitle file has nothing in it Riptide can read.") }
                else root.say(s.error || "Couldn't read that subtitle file.")
            }
        }
    }

    // ---- opening a video
    function open(path) {
        if (!path) return
        if (root.file) remember()
        root.file = path
        root.failed = false; root.ended = false; root.countdown = 0
        root.cues = []; root.cueLabel = ""; root.subFiles = []
        root.resumeAt = -1                               // filled in from the history below
        player.source = "file://" + encodeURI(path).replace(/#/g, "%23").replace(/\?/g, "%3F")
        player.play()
        run("riptide history")
        run("riptide near " + q(path))
        run("riptide subs " + q(path))
        run("riptide quiet-music")
        controlsShown = true; hideTimer.restart()
    }
    function close() {
        remember()
        player.stop(); player.source = ""
        root.file = ""; root.failed = false; root.ended = false; root.countdown = 0
        run("riptide asleep")
        if (root.mini) setMini(false)
        if (root.fullscreen) setFullscreen(false)
        run("riptide history")
    }
    function remember() {
        if (root.file && player.duration > 0)
            run("riptide remember " + q(root.file) + " " + (player.position / 1000).toFixed(1) + " " + (player.duration / 1000).toFixed(1))
    }
    function applyResume() {
        var st = player.mediaStatus
        if (root.resumeAt > 0 && player.seekable && (st === MediaPlayer.LoadedMedia || st === MediaPlayer.BufferedMedia
                                                     || st === MediaPlayer.BufferingMedia)) {
            player.position = root.resumeAt * 1000
            root.say("Picked up where you left off at " + root.clock(root.resumeAt * 1000) + "  ·  press Home to start over")
            root.resumeAt = 0
        }
    }
    function loadCues(path, label) {
        root.cueLabel = label
        player.activeSubtitleTrack = -1
        if (path) run("riptide subs " + q(path)); else root.cues = []
    }
    function seekBy(sec) {
        if (!player.seekable) return
        player.position = Math.max(0, Math.min(player.duration - 500, player.position + sec * 1000))
        say((sec > 0 ? "⏩ " : "⏪ ") + Math.abs(sec) + " s")
    }
    function setVolume(v) {
        audio.volume = Math.max(0, Math.min(1, v)); audio.muted = false
        Plasmoid.configuration.volume = audio.volume
        say("🔊 " + Math.round(audio.volume * 100) + "%")
    }
    function setFullscreen(on) {
        var w = root.qwin
        if (!w) return
        if (on && root.mini) setMini(false)
        w.visibility = on ? Window.FullScreen : Window.Windowed
        root.fullscreen = on
    }
    function setMini(on) {
        if (on && root.fullscreen) setFullscreen(false)
        root.mini = on
        run("riptide mini " + (on ? "on" : "off"))
    }
    function togglePlay() {
        if (!root.file) return
        if (root.ended) { root.ended = false; root.countdown = 0; player.position = 0; player.play(); return }
        root.playing ? player.pause() : player.play()
    }

    MediaPlayer {
        id: player
        audioOutput: AudioOutput { id: audio; volume: Plasmoid.configuration.volume }
        onMediaStatusChanged: {
            if (mediaStatus === MediaPlayer.LoadedMedia || mediaStatus === MediaPlayer.BufferedMedia) {
                root.applyResume()
            } else if (mediaStatus === MediaPlayer.EndOfMedia) {
                root.ended = true
                root.remember()
                root.run("riptide asleep")
                if (root.near.next && Plasmoid.configuration.autoNext) { root.countdown = 6; countdownTimer.restart() }
            } else if (mediaStatus === MediaPlayer.InvalidMedia) {
                root.failed = true
                if (!root.failure) root.failure = "Riptide can't play this file. It may be damaged, or in a format it doesn't know."
            }
        }
        onErrorOccurred: (error, errorString) => { root.failed = true; root.failure = errorString || "Something went wrong playing this video." }
        onPlaybackStateChanged: {
            if (playbackState === MediaPlayer.PlayingState) { root.failed = false; root.failure = ""; root.run("riptide awake 60"); awakeTimer.restart() }
            else { awakeTimer.stop(); root.run("riptide asleep"); root.remember(); root.controlsShown = true }
        }
    }
    // keep the screen on while playing (each hold lasts a minute; renewed before it runs out)
    Timer { id: awakeTimer; interval: 50000; repeat: true; onTriggered: root.run("riptide awake 60") }
    // note where we are now and then, so a crash or a power cut loses little
    Timer { interval: 15000; repeat: true; running: root.playing; onTriggered: root.remember() }
    // a file sent by `riptide FILE` while the window is open
    Timer { interval: 1200; repeat: true; running: true; triggeredOnStart: true; onTriggered: root.run("riptide --take") }
    Timer { id: noticeTimer; interval: 2600; onTriggered: root.notice = "" }
    Timer { id: hideTimer; interval: 2600; onTriggered: if (root.playing && !root.overBar) root.controlsShown = false }
    Timer {
        id: countdownTimer; interval: 1000; repeat: true
        onTriggered: { if (--root.countdown <= 0) { stop(); if (root.ended && root.near.next) root.open(root.near.next) } }
    }
    Component.onCompleted: run("riptide history")

    // the subtitle line showing now (from a file)
    readonly property string cueText: {
        var c = root.cues, t = player.position / 1000
        if (!c.length) return ""
        var lo = 0, hi = c.length - 1
        while (lo <= hi) {
            var mid = (lo + hi) >> 1
            if (c[mid][0] <= t) lo = mid + 1; else hi = mid - 1
        }
        for (var i = Math.max(0, hi - 3); i <= hi && i < c.length; i++)
            if (i >= 0 && c[i][0] <= t && t < c[i][1]) return c[i][2]
        return ""
    }

    // ---------------------------------------------------------------- bits
    component Glass: Rectangle {
        radius: 14
        border.width: 1; border.color: "#66c8d2dc"
        gradient: Gradient {
            GradientStop { position: 0; color: "#e0324456" }
            GradientStop { position: 0.5; color: "#e01c2735" }
            GradientStop { position: 0.51; color: "#e0121a24" }
            GradientStop { position: 1; color: "#e0182230" }
        }
    }
    // a round glossy button
    component Orb: MouseArea {
        id: orb
        property string icon
        property string tip: ""
        property int size: 36
        property bool lit: false
        width: size; height: size
        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        Accessible.role: Accessible.Button; Accessible.name: tip
        Rectangle {
            anchors.fill: parent; radius: width / 2
            border.width: 1; border.color: orb.containsMouse || orb.lit ? "#c06fd3ff" : "#70c8d2dc"
            gradient: Gradient {
                GradientStop { position: 0; color: orb.lit ? "#7fc4f0" : (orb.containsMouse ? "#5a7894" : "#46586c") }
                GradientStop { position: 0.5; color: orb.lit ? "#3f86d0" : (orb.containsMouse ? "#34485c" : "#28333f") }
                GradientStop { position: 0.51; color: orb.lit ? "#2d6bb0" : "#1a222c" }
                GradientStop { position: 1; color: orb.lit ? "#4a90d9" : "#26313d" }
            }
            scale: orb.pressed ? 0.94 : 1
            Behavior on scale { NumberAnimation { duration: 80 } }
        }
        Kirigami.Icon { anchors.centerIn: parent; width: orb.size * 0.52; height: width; source: orb.icon; color: "white"; isMask: true }
        PlasmaComponents.ToolTip { text: orb.tip; visible: orb.containsMouse && orb.tip.length > 0 }
    }

    FileDialog {
        id: openDialog
        title: "Open a video"
        nameFilters: ["Videos (*.mp4 *.m4v *.mkv *.webm *.avi *.mov *.wmv *.flv *.mpg *.mpeg *.ts *.m2ts *.mts *.3gp *.ogv *.vob)", "All files (*)"]
        onAccepted: root.open(decodeURIComponent(String(selectedFile).replace(/^file:\/\//, "")))
    }
    FileDialog {
        id: subDialog
        title: "Choose a subtitle file"
        nameFilters: ["Subtitles (*.srt *.vtt)"]
        onAccepted: {
            var p = decodeURIComponent(String(selectedFile).replace(/^file:\/\//, ""))
            root.loadCues(p, p.replace(/^.*\//, ""))
        }
    }

    fullRepresentation: Item {
        id: win
        Layout.preferredWidth: 1040
        Layout.preferredHeight: 640
        Layout.minimumWidth: 320
        Layout.minimumHeight: 180
        focus: true
        // hand the pieces the player needs up to it (it can't see in here by itself)
        readonly property var myWindow: Window.window
        onMyWindowChanged: root.qwin = myWindow
        Component.onCompleted: { player.videoOutput = videoOut; root.qwin = myWindow; forceActiveFocus() }

        Rectangle { anchors.fill: parent; color: "#05080c" }

        // ================================================= keyboard
        Keys.onPressed: (e) => {
            var k = e.key
            if (k === Qt.Key_Space || k === Qt.Key_K || k === Qt.Key_MediaTogglePlayPause) root.togglePlay()
            else if (k === Qt.Key_Left) root.seekBy(e.modifiers & Qt.ShiftModifier ? -30 : -5)
            else if (k === Qt.Key_Right) root.seekBy(e.modifiers & Qt.ShiftModifier ? 30 : 5)
            else if (k === Qt.Key_J) root.seekBy(-10)
            else if (k === Qt.Key_L) root.seekBy(10)
            else if (k === Qt.Key_Up) root.setVolume(audio.volume + 0.05)
            else if (k === Qt.Key_Down) root.setVolume(audio.volume - 0.05)
            else if (k === Qt.Key_M) { audio.muted = !audio.muted; root.say(audio.muted ? "🔇 Muted" : "🔊 Sound on") }
            else if (k === Qt.Key_F || (k === Qt.Key_Return && e.modifiers & Qt.AltModifier)) root.setFullscreen(!root.fullscreen)
            else if (k === Qt.Key_Escape) { if (root.fullscreen) root.setFullscreen(false); else if (root.mini) root.setMini(false) }
            else if (k === Qt.Key_N && root.near.next) root.open(root.near.next)
            else if (k === Qt.Key_P && root.near.prev) root.open(root.near.prev)
            else if (k === Qt.Key_Home) { player.position = 0; root.say("From the start") }
            else if (k === Qt.Key_BracketRight) { player.playbackRate = Math.min(3, player.playbackRate + 0.25); root.say("Speed " + player.playbackRate + "×") }
            else if (k === Qt.Key_BracketLeft) { player.playbackRate = Math.max(0.25, player.playbackRate - 0.25); root.say("Speed " + player.playbackRate + "×") }
            else if (k === Qt.Key_O && e.modifiers & Qt.ControlModifier) openDialog.open()
            else if (k === Qt.Key_I) root.setMini(!root.mini)
            else return
            e.accepted = true
            root.controlsShown = true; hideTimer.restart()
        }

        // drop videos (or a subtitle file) onto the window
        DropArea {
            anchors.fill: parent
            onDropped: (drop) => {
                if (!drop.hasUrls) return
                var p = decodeURIComponent(String(drop.urls[0]).replace(/^file:\/\//, ""))
                if (/\.(srt|vtt)$/i.test(p)) { if (root.file) root.loadCues(p, p.replace(/^.*\//, "")) }
                else root.open(p)
            }
        }

        // ================================================= the start screen
        Item {
            anchors.fill: parent
            visible: !root.file
            Rectangle {
                anchors.fill: parent
                gradient: Gradient { GradientStop { position: 0; color: "#16243a" } GradientStop { position: 1; color: "#05080c" } }
            }
            ColumnLayout {
                anchors.fill: parent; anchors.margins: 28; spacing: 16
                RowLayout {
                    spacing: 14
                    Kirigami.Icon { source: "org.veil.riptide"; Layout.preferredWidth: 56; Layout.preferredHeight: 56 }
                    ColumnLayout {
                        spacing: 0
                        PlasmaComponents.Label { text: "Riptide Player"; color: root.text1; font.pixelSize: 26; font.family: "Varela Round" }
                        PlasmaComponents.Label { text: "Drop a video here, or open one."; color: root.text2 }
                    }
                    Item { Layout.fillWidth: true }
                    PlasmaComponents.Button { text: "Open a video…"; icon.name: "document-open"; onClicked: openDialog.open() }
                }
                PlasmaComponents.Label {
                    visible: root.privateSession
                    text: "🕶  Private Session: Riptide won't remember what you watch."; color: root.glow
                }
                RowLayout {
                    visible: root.recent.length > 0
                    PlasmaComponents.Label { text: "Keep watching"; color: root.text1; font.pixelSize: 17; font.family: "Varela Round" }
                    Item { Layout.fillWidth: true }
                    PlasmaComponents.ToolButton { text: "Clear the list"; icon.name: "edit-clear-history"
                        onClicked: { root.run("riptide forget"); root.recent = []; root.thumbs = ({}) } }
                }
                GridView {
                    id: grid
                    Layout.fillWidth: true; Layout.fillHeight: true
                    visible: root.recent.length > 0
                    clip: true
                    cellWidth: Math.floor(width / Math.max(1, Math.floor(width / 236))); cellHeight: 188
                    model: root.recent
                    delegate: MouseArea {
                        id: card
                        required property var modelData
                        width: grid.cellWidth; height: grid.cellHeight
                        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: root.open(modelData.path)
                        Glass {
                            anchors.fill: parent; anchors.margins: 6
                            border.color: card.containsMouse ? "#c06fd3ff" : "#66c8d2dc"
                            ColumnLayout {
                                anchors.fill: parent; anchors.margins: 8; spacing: 6
                                Rectangle {
                                    Layout.fillWidth: true; Layout.preferredHeight: width * 9 / 16; radius: 8; color: "#000"; clip: true
                                    Image { anchors.fill: parent; source: root.thumbs[card.modelData.path] || ""; fillMode: Image.PreserveAspectCrop; asynchronous: true }
                                    Kirigami.Icon { anchors.centerIn: parent; width: 36; height: 36; source: "media-playback-start"
                                        visible: card.containsMouse; color: "white"; isMask: true }
                                    Rectangle {    // how far in
                                        visible: card.modelData.pos > 0 && card.modelData.dur > 0
                                        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 4; color: "#80000000"
                                        Rectangle { height: parent.height; width: parent.width * Math.min(1, card.modelData.pos / Math.max(1, card.modelData.dur)); color: root.sea }
                                    }
                                }
                                PlasmaComponents.Label { Layout.fillWidth: true; text: card.modelData.name; color: root.text1; elide: Text.ElideRight }
                                PlasmaComponents.Label {
                                    Layout.fillWidth: true; color: root.text2; font.pixelSize: 11; elide: Text.ElideRight
                                    text: card.modelData.pos > 0 ? root.clock(card.modelData.pos * 1000) + " of " + root.clock(card.modelData.dur * 1000) : "Watched"
                                }
                            }
                            PlasmaComponents.ToolButton {
                                anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 2
                                visible: card.containsMouse; icon.name: "window-close"; display: QQC2.AbstractButton.IconOnly; text: "Take off the list"
                                onClicked: { root.run("riptide forget " + root.q(card.modelData.path)); root.recent = root.recent.filter(function (i) { return i.path !== card.modelData.path }) }
                            }
                        }
                    }
                }
                Item {    // nothing watched yet
                    Layout.fillWidth: true; Layout.fillHeight: true
                    visible: root.recent.length === 0
                    Glass {
                        anchors.centerIn: parent; width: Math.min(parent.width, 460); height: 200
                        ColumnLayout {
                            anchors.centerIn: parent; spacing: 10
                            Kirigami.Icon { Layout.alignment: Qt.AlignHCenter; source: "folder-videos"; Layout.preferredWidth: 64; Layout.preferredHeight: 64 }
                            PlasmaComponents.Label { Layout.alignment: Qt.AlignHCenter; text: "Drop a video anywhere in this window"; color: root.text1; font.pixelSize: 16 }
                            PlasmaComponents.Label { Layout.alignment: Qt.AlignHCenter; text: "or double-click one in your files."; color: root.text2 }
                        }
                    }
                }
            }
        }

        // ================================================= the video
        VideoOutput {
            id: videoOut
            anchors.fill: parent
            visible: !!root.file
            fillMode: VideoOutput.PreserveAspectFit
        }
        // subtitles from a file
        Text {
            visible: root.cueText.length > 0 && !!root.file
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: (root.controlsShown && !root.mini ? 96 : 24) + parent.height * 0.02
            Behavior on anchors.bottomMargin { NumberAnimation { duration: 180 } }
            width: parent.width * 0.86
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: root.cueText
            color: "white"
            font.pixelSize: root.mini ? 15 : Math.max(16, Math.min(Plasmoid.configuration.subtitleSize, parent.height / 18))
            font.family: "Noto Sans"; font.weight: Font.DemiBold
            style: Text.Outline; styleColor: "#e0000000"
        }
        // click to play/pause, double-click for fullscreen, wheel for volume, move to show the controls
        MouseArea {
            anchors.fill: parent
            visible: !!root.file
            hoverEnabled: true
            cursorShape: root.controlsShown ? Qt.ArrowCursor : Qt.BlankCursor
            onPositionChanged: { root.controlsShown = true; hideTimer.restart() }
            onClicked: { win.forceActiveFocus(); clickTimer.restart() }
            onDoubleClicked: { clickTimer.stop(); root.setFullscreen(!root.fullscreen) }
            onWheel: (w) => root.setVolume(audio.volume + (w.angleDelta.y > 0 ? 0.05 : -0.05))
            Timer { id: clickTimer; interval: 260; onTriggered: root.togglePlay() }
        }

        // a quick message (volume, seeking, resumed…)
        Glass {
            visible: root.notice.length > 0 && !!root.file
            anchors.horizontalCenter: parent.horizontalCenter; anchors.top: parent.top; anchors.topMargin: root.mini ? 8 : 62
            width: noticeLabel.implicitWidth + 32; height: noticeLabel.implicitHeight + 16
            PlasmaComponents.Label { id: noticeLabel; anchors.centerIn: parent; text: root.notice; color: root.text1 }
        }

        // can't play it
        Glass {
            visible: root.failed && !!root.file
            anchors.centerIn: parent; width: Math.min(parent.width - 40, 460); height: failCol.implicitHeight + 32
            ColumnLayout {
                id: failCol; anchors.fill: parent; anchors.margins: 16; spacing: 10
                PlasmaComponents.Label { text: "Riptide can't play this one"; color: root.text1; font.pixelSize: 18; font.family: "Varela Round" }
                PlasmaComponents.Label { Layout.fillWidth: true; text: root.failure; color: root.text2; wrapMode: Text.WordWrap }
                RowLayout {
                    PlasmaComponents.Button { text: "Open another video…"; icon.name: "document-open"; onClicked: openDialog.open() }
                    PlasmaComponents.Button { visible: !!root.near.next; text: "Next in the folder"; onClicked: root.open(root.near.next) }
                    PlasmaComponents.Button { text: "Back"; onClicked: root.close() }
                }
            }
        }

        // the end: play again, or on to the next one
        Glass {
            visible: root.ended && !root.failed && !!root.file && !root.mini
            anchors.centerIn: parent; width: endCol.implicitWidth + 40; height: endCol.implicitHeight + 32
            ColumnLayout {
                id: endCol; anchors.centerIn: parent; spacing: 10
                PlasmaComponents.Label {
                    Layout.alignment: Qt.AlignHCenter
                    text: root.countdown > 0 ? "Next: " + root.near.next.replace(/^.*\//, "").replace(/\.[^.]*$/, "") + " in " + root.countdown + "…" : "That's the end"
                    color: root.text1; font.pixelSize: 17; font.family: "Varela Round"
                }
                RowLayout {
                    Layout.alignment: Qt.AlignHCenter; spacing: 8
                    PlasmaComponents.Button { text: "Watch again"; icon.name: "media-playlist-repeat"; onClicked: root.togglePlay() }
                    PlasmaComponents.Button { visible: !!root.near.next; text: root.countdown > 0 ? "Play it now" : "Next video"; icon.name: "media-skip-forward"
                        onClicked: { countdownTimer.stop(); root.open(root.near.next) } }
                    PlasmaComponents.Button { visible: root.countdown > 0; text: "Stay here"; onClicked: { countdownTimer.stop(); root.countdown = 0 } }
                    PlasmaComponents.Button { text: "Close"; onClicked: root.close() }
                }
            }
        }

        // ================================================= top bar
        Rectangle {
            visible: !!root.file && !root.mini
            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
            height: 52
            opacity: root.controlsShown ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 220 } }
            gradient: Gradient { GradientStop { position: 0; color: "#c0000000" } GradientStop { position: 1; color: "#00000000" } }
            RowLayout {
                anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 10; spacing: 10
                Orb { icon: "go-previous"; tip: "Back to your videos"; size: 30; onClicked: root.close() }
                PlasmaComponents.Label { Layout.fillWidth: true; text: root.title; color: "white"; font.pixelSize: 16; elide: Text.ElideMiddle }
                PlasmaComponents.Label { visible: root.near.count > 1; text: root.near.index + " of " + root.near.count + " in this folder"; color: root.text2 }
            }
        }

        // ================================================= the control bar
        MouseArea {
            id: overControls
            visible: !!root.file
            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
            anchors.margins: root.mini ? 6 : 14
            height: root.mini ? 46 : 78
            hoverEnabled: true
            onContainsMouseChanged: root.overBar = containsMouse
            opacity: root.controlsShown ? 1 : 0
            enabled: root.controlsShown
            Behavior on opacity { NumberAnimation { duration: 220 } }
            onPositionChanged: { root.controlsShown = true; hideTimer.restart() }

            Glass {
                anchors.fill: parent
                radius: root.mini ? 12 : 18
                // gloss
                Rectangle {
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 1
                    height: parent.height * 0.45; radius: parent.radius - 1
                    gradient: Gradient { GradientStop { position: 0; color: "#30ffffff" } GradientStop { position: 1; color: "#00ffffff" } }
                }

                // ---- the seek bar (the full width at the top of the bar)
                Item {
                    id: seek
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                    anchors.leftMargin: 16; anchors.rightMargin: 16; anchors.topMargin: root.mini ? 6 : 10
                    height: 16
                    property real hoverFrac: -1
                    property real dragFrac: -1
                    readonly property real frac: dragFrac >= 0 ? dragFrac : (player.duration > 0 ? player.position / player.duration : 0)
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: seekArea.containsMouse ? 8 : 5; radius: height / 2
                        color: "#40ffffff"; border.width: 1; border.color: "#30000000"
                        Behavior on height { NumberAnimation { duration: 120 } }
                        Rectangle {
                            height: parent.height; radius: parent.radius; width: parent.width * seek.frac
                            gradient: Gradient { orientation: Gradient.Horizontal
                                GradientStop { position: 0; color: "#2d6bb0" } GradientStop { position: 1; color: root.glow } }
                        }
                    }
                    Rectangle {    // knob
                        visible: player.duration > 0 && !root.mini
                        x: seek.width * seek.frac - width / 2; anchors.verticalCenter: parent.verticalCenter
                        width: 14; height: 14; radius: 7; border.width: 1; border.color: "#c06fd3ff"
                        gradient: Gradient { GradientStop { position: 0; color: "white" } GradientStop { position: 1; color: "#9fd8ff" } }
                    }
                    Glass {        // the time under the pointer
                        visible: seek.hoverFrac >= 0 && player.duration > 0
                        x: Math.max(-16, Math.min(seek.width - width + 16, seek.width * seek.hoverFrac - width / 2)); y: -height - 8
                        width: hoverTime.implicitWidth + 16; height: hoverTime.implicitHeight + 8; radius: 8
                        PlasmaComponents.Label { id: hoverTime; anchors.centerIn: parent; text: root.clock(player.duration * seek.hoverFrac); color: root.text1 }
                    }
                    MouseArea {
                        id: seekArea
                        anchors.fill: parent; anchors.topMargin: -6; anchors.bottomMargin: -6
                        hoverEnabled: true; enabled: player.seekable
                        cursorShape: Qt.PointingHandCursor
                        function f(x) { return Math.max(0, Math.min(1, x / seek.width)) }
                        onPositionChanged: (m) => { seek.hoverFrac = f(m.x); if (pressed) seek.dragFrac = f(m.x) }
                        onExited: seek.hoverFrac = -1
                        onPressed: (m) => seek.dragFrac = f(m.x)
                        onReleased: (m) => { player.position = f(m.x) * player.duration; seek.dragFrac = -1; root.ended = false }
                    }
                }

                // ---- the buttons
                RowLayout {
                    anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                    anchors.leftMargin: 12; anchors.rightMargin: 12; anchors.bottomMargin: root.mini ? 4 : 8
                    spacing: 8
                    Orb { visible: !root.mini; icon: "media-skip-backward"; tip: "Previous video (P)"; size: 30; enabled: !!root.near.prev; opacity: enabled ? 1 : 0.4
                          onClicked: root.open(root.near.prev) }
                    Orb { icon: root.playing ? "media-playback-pause" : "media-playback-start"; tip: root.playing ? "Pause (Space)" : "Play (Space)"
                          size: root.mini ? 28 : 40; lit: true; onClicked: { root.togglePlay(); win.forceActiveFocus() } }
                    Orb { visible: !root.mini; icon: "media-skip-forward"; tip: "Next video (N)"; size: 30; enabled: !!root.near.next; opacity: enabled ? 1 : 0.4
                          onClicked: root.open(root.near.next) }
                    PlasmaComponents.Label {
                        text: root.clock(seek.dragFrac >= 0 ? seek.dragFrac * player.duration : player.position) + " / " + root.clock(player.duration)
                        color: root.text1; font.family: "Noto Sans Mono"; font.pixelSize: root.mini ? 11 : 13
                    }
                    Item { Layout.fillWidth: true }
                    // volume
                    Orb { visible: !root.mini; icon: audio.muted || audio.volume === 0 ? "audio-volume-muted" : (audio.volume < 0.4 ? "audio-volume-low" : "audio-volume-high")
                          tip: audio.muted ? "Sound on (M)" : "Mute (M)"; size: 30; onClicked: audio.muted = !audio.muted }
                    PlasmaComponents.Slider {
                        visible: !root.mini && overControls.width > 640
                        Layout.preferredWidth: 96; from: 0; to: 1; value: audio.muted ? 0 : audio.volume
                        onMoved: { audio.muted = false; audio.volume = value; Plasmoid.configuration.volume = value }
                    }
                    // subtitles
                    Orb {
                        id: ccButton
                        visible: !root.mini
                        icon: "media-view-subtitles-symbolic"; tip: "Subtitles"; size: 30
                        lit: root.cues.length > 0 || player.activeSubtitleTrack >= 0
                        onClicked: ccMenu.popup(ccButton, 0, -ccMenu.implicitHeight - 6)
                        QQC2.Menu {
                            id: ccMenu
                            QQC2.MenuItem { text: "No subtitles"; checkable: true
                                checked: root.cues.length === 0 && player.activeSubtitleTrack < 0
                                onTriggered: { root.loadCues("", ""); player.activeSubtitleTrack = -1 } }
                            Instantiator {
                                model: player.subtitleTracks
                                delegate: QQC2.MenuItem {
                                    required property var modelData
                                    required property int index
                                    text: (modelData.stringValue(MediaMetaData.Title) || modelData.stringValue(MediaMetaData.Language) || ("Track " + (index + 1))) + " (in the video)"
                                    checkable: true; checked: player.activeSubtitleTrack === index
                                    onTriggered: { root.cues = []; root.cueLabel = ""; player.activeSubtitleTrack = index }
                                }
                                onObjectAdded: (i, o) => ccMenu.insertItem(1 + i, o)
                                onObjectRemoved: (i, o) => ccMenu.removeItem(o)
                            }
                            Instantiator {
                                model: root.subFiles
                                delegate: QQC2.MenuItem {
                                    required property var modelData
                                    text: modelData.label
                                    checkable: true; checked: root.cueLabel === modelData.label
                                    onTriggered: root.loadCues(modelData.path, modelData.label)
                                }
                                onObjectAdded: (i, o) => ccMenu.insertItem(1 + player.subtitleTracks.length + i, o)
                                onObjectRemoved: (i, o) => ccMenu.removeItem(o)
                            }
                            QQC2.MenuSeparator {}
                            QQC2.MenuItem { text: "Load a subtitle file…"; icon.name: "document-open"; onTriggered: subDialog.open() }
                            QQC2.MenuItem { text: "Bigger subtitles"; onTriggered: Plasmoid.configuration.subtitleSize = Math.min(56, Plasmoid.configuration.subtitleSize + 4) }
                            QQC2.MenuItem { text: "Smaller subtitles"; onTriggered: Plasmoid.configuration.subtitleSize = Math.max(16, Plasmoid.configuration.subtitleSize - 4) }
                        }
                    }
                    // more: sound track, speed, picture fit, auto-next
                    Orb {
                        id: moreButton
                        visible: !root.mini
                        icon: "configure"; tip: "Speed, sound and picture"; size: 30
                        onClicked: moreMenu.popup(moreButton, 0, -moreMenu.implicitHeight - 6)
                        QQC2.Menu {
                            id: moreMenu
                            QQC2.Menu {
                                title: "Speed (" + player.playbackRate + "×)"
                                id: speedMenu
                                Instantiator {
                                    model: [0.5, 0.75, 1, 1.25, 1.5, 2]
                                    delegate: QQC2.MenuItem {
                                        required property var modelData
                                        text: modelData + "×"; checkable: true; checked: player.playbackRate === modelData
                                        onTriggered: player.playbackRate = modelData
                                    }
                                    onObjectAdded: (i, o) => speedMenu.insertItem(i, o)
                                    onObjectRemoved: (i, o) => speedMenu.removeItem(o)
                                }
                            }
                            QQC2.Menu {
                                id: audioMenu
                                title: "Sound track"
                                enabled: player.audioTracks.length > 1
                                Instantiator {
                                    model: player.audioTracks
                                    delegate: QQC2.MenuItem {
                                        required property var modelData
                                        required property int index
                                        text: modelData.stringValue(MediaMetaData.Title) || modelData.stringValue(MediaMetaData.Language) || ("Track " + (index + 1))
                                        checkable: true; checked: player.activeAudioTrack === index
                                        onTriggered: player.activeAudioTrack = index
                                    }
                                    onObjectAdded: (i, o) => audioMenu.insertItem(i, o)
                                    onObjectRemoved: (i, o) => audioMenu.removeItem(o)
                                }
                            }
                            QQC2.MenuItem { text: "Fill the window (crop the edges)"; checkable: true
                                checked: videoOut.fillMode === VideoOutput.PreserveAspectCrop
                                onTriggered: videoOut.fillMode = checked ? VideoOutput.PreserveAspectCrop : VideoOutput.PreserveAspectFit }
                            QQC2.MenuItem { text: "Play the next video in the folder"; checkable: true
                                checked: Plasmoid.configuration.autoNext
                                onTriggered: Plasmoid.configuration.autoNext = checked }
                            QQC2.MenuSeparator {}
                            QQC2.MenuItem { text: "Open a video…"; icon.name: "document-open"; onTriggered: openDialog.open() }
                        }
                    }
                    Orb { icon: root.mini ? "window-restore" : "window-minimize-symbolic"; tip: root.mini ? "Back to full size (I)" : "Mini player in the corner (I)"
                          size: root.mini ? 26 : 30; lit: root.mini; onClicked: root.setMini(!root.mini) }
                    Orb { visible: !root.mini; icon: root.fullscreen ? "view-restore" : "view-fullscreen"; tip: root.fullscreen ? "Leave full screen (F)" : "Full screen (F)"
                          size: 30; onClicked: root.setFullscreen(!root.fullscreen) }
                }
            }
        }
    }
}
