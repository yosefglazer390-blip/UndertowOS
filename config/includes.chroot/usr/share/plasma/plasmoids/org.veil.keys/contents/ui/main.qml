// Coral Keys: Undertow's piano.
// Three octaves of glass keys; play with the mouse (slide across for a run),
// a touchscreen, or the computer keyboard. Two voices (Piano, Glass), octave
// shift, note labels, volume, record / play back, and a Sequencer: a grid
// where you place notes and press Play to hear the song (saved automatically).
// Sounds: /usr/share/veil/keys/<voice>/<midi>.wav (made by tools/make-keys-sounds.py).
// Opened in its own window by `veil-keys` (plasmawindowed org.veil.keys).
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import QtQuick.Dialogs
import QtCore
import QtMultimedia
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
    Plasmoid.icon: "org.veil.keys"

    // ---------- settings ----------
    readonly property int lowest: 36          // C2: lowest sound we have
    readonly property int highest: 84         // C6: highest sound we have
    property int base: 48                     // leftmost key: C3 (shifts by octaves)
    property string voice: "piano"
    property real volume: 0.8
    readonly property real headroom: 0.6      // room for chords: many notes at once mustn't distort
    property bool labels: true
    property bool hints: false                // show the computer-keyboard letters
    readonly property color glow: Kirigami.Theme.highlightColor
    readonly property color text1: "#e8edf2"
    readonly property color text2: "#a3b1c0"
    readonly property var names: ["C", "C♯", "D", "D♯", "E", "F", "F♯", "G", "G♯", "A", "A♯", "B"]

    // which keys are down right now (midi -> true), for the glow
    property var held: ({})

    // ---------- record & play back ----------
    property bool recording: false
    property bool playing: false
    property var take: []                     // [{t: ms, m: midi, d: how long it was held (ms)}]
    property real takeStart: 0
    property var takeEvents: []               // playback: [{t, m, on}]
    property int playIndex: 0
    property bool pedal: false                // sustain pedal: released keys keep ringing

    // ---------- the sounds: one SoundEffect per note per voice, loaded up front ----------
    // Each sample rings for up to 6 s; release() fades a note out early (a damper).
    component Note: SoundEffect {
        id: fx
        required property int index
        property string voiceName
        source: "file:///usr/share/veil/keys/" + voiceName + "/" + (root.lowest + index) + ".wav"
        volume: root.volume * root.headroom
        function strike() { fade.stop(); volume = Qt.binding(function () { return root.volume * root.headroom }); stop(); play() }
        function release(ms) {
            if (!playing || fade.running) return
            fade.duration = ms; fade.from = volume; fade.start()
        }
        property NumberAnimation fade: NumberAnimation {
            target: fx; property: "volume"; to: 0
            easing.type: Easing.OutCubic          // falls away quickly then tails off, like a damper on a string
            onFinished: { fx.stop(); fx.volume = Qt.binding(function () { return root.volume * root.headroom }) }
        }
    }
    Instantiator { id: pianoFx; model: root.highest - root.lowest + 1; delegate: Note { voiceName: "piano" } }
    Instantiator { id: glassFx; model: root.highest - root.lowest + 1; delegate: Note { voiceName: "glass" } }
    function fxFor(m) { return m < lowest || m > highest ? null : (voice === "glass" ? glassFx : pianoFx).objectAt(m - lowest) }

    function noteName(m) { return names[m % 12] + (Math.floor(m / 12) - 1) }
    function play(m, fromTake) {
        var fx = fxFor(m)
        if (!fx) return
        fx.strike()
        if (recording && !fromTake) take = take.concat([{ t: Date.now() - takeStart, m: m }])
        flash(m)
    }
    function noteOff(m, ms) { var fx = fxFor(m); if (fx) fx.release(ms || 400) }
    function down(m) { var h = Object.assign({}, held); h[m] = true; held = h }
    function up(m) { var h = Object.assign({}, held); delete h[m]; held = h }
    // a played note glows briefly even when it came from playback
    property var flashes: ({})
    function flash(m) { var f = Object.assign({}, flashes); f[m] = Date.now(); flashes = f; flashTimer.restart() }
    Timer { id: flashTimer; interval: 180; onTriggered: root.flashes = ({}) }
    // letting go of the pedal damps every note that isn't held
    onPedalChanged: if (!pedal) for (var m = lowest; m <= highest; m++) if (!held[m]) noteOff(m, 450)

    function shift(d) { base = Math.max(lowest, Math.min(highest - 36, base + 12 * d)) }
    function toggleRecord() {
        if (playing) stopPlayback()
        if (recording) { recording = false; return }
        take = []; takeStart = Date.now(); recording = true
    }
    function startPlayback() {
        if (!take.length) return
        if (seqPlaying) seqStop()
        var ev = []
        for (var i = 0; i < take.length; i++) {
            ev.push({ t: take[i].t, m: take[i].m, on: true })
            ev.push({ t: take[i].t + (take[i].d || 1500), m: take[i].m, on: false })
        }
        ev.sort(function (a, b) { return a.t - b.t || (a.on ? 1 : -1) })
        takeEvents = ev
        recording = false; playing = true; playIndex = 0; takeStart = Date.now() - take[0].t
        player.restart()
    }
    function stopPlayback() { playing = false; player.stop() }
    Timer {
        id: player
        interval: 5; repeat: true
        onTriggered: {
            var now = Date.now() - root.takeStart, ev = root.takeEvents
            while (root.playIndex < ev.length && ev[root.playIndex].t <= now) {
                var e = ev[root.playIndex++]
                if (e.on) root.play(e.m, true); else if (!root.pedal) root.noteOff(e.m, 400)
            }
            if (root.playIndex >= ev.length) root.stopPlayback()
        }
    }

    // ---------- the sequencer ----------
    // A grid of steps (each a 16th note) by notes. notes = [[step, midi, length in steps], ...]
    property bool seqOpen: false
    property int bpm: 110
    readonly property int maxSteps: 256       // 16 bars
    property int steps: 64                    // 16, 32, 64, 128 or 256 (1, 2, 4, 8 or 16 bars)
    property var notes: []
    property var undoNotes: null              // the song before Clear or Import ({notes, bpm, steps, voice}), until the next edit
    property bool loop: true
    property bool seqPlaying: false
    property int seqPos: 0                    // next step to play
    property int seqTicks: 0                  // steps played since Play (keeps counting through loops)
    property var endsAt: ({})                 // midi -> seqTicks when that note lets go
    property int playhead: -1                 // step being heard now
    property int cursor: 0                    // where Play starts and where "Write" puts notes
    property bool writeMode: false            // play keys to write notes at the cursor
    property int noteLen: 2                   // new notes' length, and how far Write moves: 1 = 1/16 … 16 = a bar
    property bool wrote: false
    property var byStep: []                   // step -> [[midi, length]...]
    onNotesChanged: {
        var by = []
        for (var i = 0; i < notes.length; i++)
            (by[notes[i][0]] = by[notes[i][0]] || []).push([notes[i][1], notes[i][2] || 1])
        byStep = by; saver.restart()
    }
    onBpmChanged: saver.restart()
    onStepsChanged: saver.restart()
    onVoiceChanged: saver.restart()
    function lenName(l) { return ({ 1: "1/16", 2: "1/8", 4: "1/4", 8: "1/2", 16: "1 bar" })[l] || (l + " steps") }

    // the note (index into notes) sounding at this step on this row, or -1
    function noteAt(st, m) {
        for (var i = notes.length - 1; i >= 0; i--)
            if (notes[i][1] === m && notes[i][0] <= st && st < notes[i][0] + (notes[i][2] || 1)) return i
        return -1
    }
    function hasNote(st, m) { for (var i = 0; i < notes.length; i++) if (notes[i][0] === st && notes[i][1] === m) return true; return false }
    function addNote(st, m, len) {
        if (st < 0 || st >= maxSteps || m < lowest || m > highest) return -1
        undoNotes = null
        var out = notes.filter(function (n) { return !(n[0] === st && n[1] === m) })
        out.push([st, m, Math.max(1, Math.min(maxSteps - st, len))]); notes = out
        return out.length - 1
    }
    function removeNote(i) { if (i < 0) return; undoNotes = null; var out = notes.slice(); out.splice(i, 1); notes = out }
    function resizeNote(i, len) {
        if (i < 0 || i >= notes.length) return
        len = Math.max(1, Math.min(maxSteps - notes[i][0], len))
        if (notes[i][2] === len) return
        var out = notes.slice(); out[i] = [out[i][0], out[i][1], len]; notes = out
    }
    function snapshot() { return { notes: notes, bpm: bpm, steps: steps, voice: voice } }
    function clearSong() { if (!notes.length) return; var keep = snapshot(); notes = []; undoNotes = keep }
    function undoClear() {
        if (!undoNotes) return
        var back = undoNotes; bpm = back.bpm; steps = back.steps; voice = back.voice; notes = back.notes; undoNotes = null
    }
    function seqStart() {
        if (playing) stopPlayback()
        seqPos = cursor >= steps ? 0 : cursor; seqTicks = 0; endsAt = ({}); seqPlaying = true
        nextStepAt = Date.now(); seqClock()
        seqTimer.start()
    }
    function seqStop() {
        seqTimer.stop(); seqPlaying = false; playhead = -1
        for (var m in endsAt) noteOff(Number(m), 350)
        endsAt = ({})
    }
    function seqTick() {
        if (seqPos >= steps) {
            if (!loop) { seqStop(); return }
            seqPos = 0
        }
        // notes whose length is up let go first…
        for (var k in endsAt) if (endsAt[k] <= seqTicks) { noteOff(Number(k), 350); delete endsAt[k] }
        // …then this step's notes start, each held for its length
        var here = byStep[seqPos] || []
        for (var i = 0; i < here.length; i++) { play(here[i][0], true); endsAt[here[i][0]] = seqTicks + here[i][1] }
        playhead = seqPos; seqPos++; seqTicks++
    }
    // the clock ticks every 4 ms and plays each step at its exact time, so timing doesn't drift or wobble
    property real nextStepAt: 0
    function seqClock() {
        var now = Date.now()
        if (now - nextStepAt > 500) nextStepAt = now              // woke from a long stall: don't rush to catch up
        while (seqPlaying && now >= nextStepAt) { seqTick(); nextStepAt += 15000 / bpm }
    }
    Timer { id: seqTimer; interval: 4; repeat: true; onTriggered: root.seqClock() }

    // turn the Record take into sequencer notes, snapped to the nearest step at this tempo;
    // how long you held each key becomes the note's length
    function takeToSong() {
        if (!take.length) return
        var stepMs = 15000 / bpm, t0 = take[0].t, out = notes.slice(), last = 0
        for (var i = 0; i < take.length; i++) {
            var st = cursor + Math.round((take[i].t - t0) / stepMs)
            if (st >= maxSteps) break
            var len = take[i].d ? Math.max(1, Math.round(take[i].d / stepMs)) : noteLen
            len = Math.min(maxSteps - st, len)
            var dup = false
            for (var j = 0; j < out.length; j++) if (out[j][0] === st && out[j][1] === take[i].m) dup = true
            if (!dup) out.push([st, take[i].m, len])
            last = Math.max(last, st + len - 1)
        }
        undoNotes = null; notes = out
        while (steps <= last && steps < maxSteps) steps *= 2
    }

    // the song is kept in the widget's settings, so it is there next time
    Timer {
        id: saver; interval: 600
        onTriggered: Plasmoid.configuration.song = JSON.stringify({ v: 2, bpm: root.bpm, steps: root.steps, voice: root.voice, notes: root.notes })
    }
    Component.onCompleted: {
        var song = null
        try { song = JSON.parse(Plasmoid.configuration.song || "null") } catch (e) { song = null }
        if (!song) song = { bpm: 120, steps: 64, voice: "piano", notes: demoSong() }
        bpm = song.bpm || 110; steps = song.steps || 32; voice = song.voice === "glass" ? "glass" : "piano"
        notes = (song.notes || []).map(function (n) { return [n[0], n[1], n[2] || 2] })    // older songs had no lengths
    }
    // a starter song so the grid isn't empty the first time: the "Ode to Joy" tune (Beethoven)
    function demoSong() {
        var tune = [[0,64,4],[4,64,4],[8,65,4],[12,67,4],[16,67,4],[20,65,4],[24,64,4],[28,62,4],
                    [32,60,4],[36,60,4],[40,62,4],[44,64,4],[48,64,6],[54,62,2],[56,62,8]]
        var bass = [[0,48,8],[8,55,8],[16,48,8],[24,55,8],[32,53,8],[40,55,8],[48,48,8],[56,55,8]]
        return tune.concat(bass)
    }

    // ---------- MIDI files: /usr/lib/veil/keys/coral-midi reads and writes them ----------
    property string notice: ""                // a short message in the tip line
    Timer { id: noticeTimer; interval: 7000; onTriggered: root.notice = "" }
    function say(t) { notice = t; noticeTimer.restart() }
    property int nseq: 0
    property var callbacks: ({})
    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            var cb = root.callbacks[source]
            delete root.callbacks[source]
            disconnectSource(source)
            if (cb) cb(data["stdout"] || "")
        }
    }
    function q(v) { return "'" + String(v).replace(/'/g, "'\\''") + "'" }
    function run(cmd, cb) { nseq += 1; var src = cmd + " #" + nseq; if (cb) callbacks[src] = cb; exec.connectSource(src) }
    function localPath(url) { return decodeURIComponent(String(url).replace(/^file:\/\//, "")) }
    function parse(out) { try { return JSON.parse(out) } catch (e) { return { ok: false, error: "Coral Keys couldn't run its MIDI helper." } } }

    function exportMidi(url) {
        var path = localPath(url)
        if (!/\.midi?$/i.test(path)) path += ".mid"
        var song = JSON.stringify({ bpm: bpm, voice: voice, notes: notes.filter(function (n) { return n[0] < steps }) })
        run("/usr/lib/veil/keys/coral-midi export " + q(path) + " " + q(Qt.btoa(song)), function (out) {
            var r = parse(out)
            say(r.ok ? "Saved " + path.split("/").pop() + " (" + r.notes + " notes). It opens in any music app." : "Couldn't save the MIDI file: " + r.error)
        })
    }
    function importMidi(url) {
        var path = localPath(url)
        run("/usr/lib/veil/keys/coral-midi import " + q(path), function (out) {
            var r = parse(out)
            if (!r.ok) { say("Couldn't open that MIDI file: " + r.error); return }
            if (seqPlaying) seqStop()
            var keep = notes.length ? snapshot() : null
            bpm = r.bpm; steps = r.steps; voice = r.voice; notes = r.notes; cursor = 0
            undoNotes = keep
            // show the octaves where most of the song is
            var best = base, bestCount = -1
            for (var b = lowest; b <= highest - 36; b += 12) {
                var c = 0
                for (var i = 0; i < r.notes.length; i++) if (r.notes[i][1] >= b && r.notes[i][1] <= b + 36) c++
                if (c > bestCount) { bestCount = c; best = b }
            }
            base = best
            var extra = []
            if (r.moved) extra.push(r.moved + " moved by an octave to fit")
            if (r.dropped) extra.push(r.dropped + " drum hits skipped")
            if (r.cut) extra.push(r.cut + " after bar 16 cut")
            say("Opened “" + r.name + "”: " + r.notes.length + " notes" + (extra.length ? " (" + extra.join(", ") + ")" : "") + ".")
        })
    }

    // every key press goes through here: sound, glow, and (in Write mode) a note in the grid
    function press(m) {
        down(m); play(m)
        if (recording) pressedAt[m] = Date.now()
        if (seqOpen && writeMode && !seqPlaying) { addNote(cursor, m, noteLen); wrote = true }
    }
    // a key held down keeps ringing; letting go damps it, unless the pedal is down
    property var pressedAt: ({})
    function release(m) {
        up(m)
        if (!pedal) noteOff(m, 450)
        if (recording && pressedAt[m] !== undefined) {
            for (var i = take.length - 1; i >= 0; i--)
                if (take[i].m === m && take[i].d === undefined) { take[i].d = Date.now() - pressedAt[m]; break }
            delete pressedAt[m]
        }
        if (wrote && Object.keys(held).length === 0) { wrote = false; cursor = Math.min(steps - 1, cursor + noteLen) }
    }

    // computer keyboard -> semitones above the leftmost key (like popular online pianos)
    readonly property var keymap: ({
        "z": 0, "s": 1, "x": 2, "d": 3, "c": 4, "v": 5, "g": 6, "b": 7, "h": 8, "n": 9, "j": 10, "m": 11,
        ",": 12, "l": 13, ".": 14, ";": 15, "/": 16,
        "q": 12, "2": 13, "w": 14, "3": 15, "e": 16, "r": 17, "5": 18, "t": 19, "6": 20, "y": 21, "7": 22, "u": 23,
        "i": 24, "9": 25, "o": 26, "0": 27, "p": 28, "[": 29, "=": 30, "]": 31
    })
    function hintFor(m) {
        var off = m - base
        var row = off < 12 ? "zsxdcvgbhnjm,l.;/" : "q2w3er5t6y7ui9o0p[=]"
        for (var i = 0; i < row.length; i++) if (keymap[row[i]] === off) return row[i].toUpperCase()
        return ""
    }

    // ---------- pieces ----------
    component Glass: Rectangle {
        radius: 12
        border.width: 1; border.color: "#66c8d2dc"
        gradient: Gradient {
            GradientStop { position: 0.0; color: root.tone("#3a4552", "#101214") }
            GradientStop { position: 0.08; color: root.tone("#252d37", "#0b0c0d") }
            GradientStop { position: 1.0; color: root.tone("#141a21", "#060708") }
        }
    }
    component Pill: MouseArea {
        id: pl
        property string label
        property bool on: false
        property color litColor: root.glow
        implicitWidth: pt.implicitWidth + 24; implicitHeight: 30
        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        Accessible.role: Accessible.Button; Accessible.name: label
        Rectangle {
            anchors.fill: parent; radius: height / 2; scale: pl.pressed ? 0.95 : 1
            border.width: 1; border.color: pl.on ? Qt.lighter(pl.litColor, 1.3) : "#70c8d2dc"
            gradient: Gradient {
                GradientStop { position: 0.0; color: pl.on ? Qt.lighter(pl.litColor, 1.35) : (pl.containsMouse ? "#a3adb9" : "#8d98a6") }
                GradientStop { position: 0.5; color: pl.on ? pl.litColor : root.tone("#566270", "#181a1c") }
                GradientStop { position: 0.51; color: pl.on ? Qt.darker(pl.litColor, 1.4) : root.tone("#2c343e", "#0c0e0f") }
                GradientStop { position: 1.0; color: pl.on ? Qt.darker(pl.litColor, 1.1) : root.tone("#3f4955", "#121315") }
            }
        }
        PlasmaComponents.Label { id: pt; anchors.centerIn: parent; text: pl.label; color: pl.on ? "#03202c" : "white"; font.weight: Font.DemiBold }
    }

    // ---------- window ----------
    fullRepresentation: Item {
        id: win
        Layout.preferredWidth: 1080; Layout.preferredHeight: root.seqOpen ? 720 : 440
        Layout.minimumWidth: 760; Layout.minimumHeight: 340
        focus: true

        FileDialog {
            id: importDialog
            title: "Open a MIDI file"
            nameFilters: ["MIDI files (*.mid *.midi)", "All files (*)"]
            currentFolder: StandardPaths.writableLocation(StandardPaths.MusicLocation)
            onAccepted: { root.importMidi(selectedFile); win.forceActiveFocus() }
        }
        FileDialog {
            id: exportDialog
            title: "Save as a MIDI file"
            fileMode: FileDialog.SaveFile
            defaultSuffix: "mid"
            nameFilters: ["MIDI files (*.mid)"]
            currentFolder: StandardPaths.writableLocation(StandardPaths.MusicLocation)
            selectedFile: currentFolder + "/Coral Keys song.mid"
            onAccepted: { root.exportMidi(selectedFile); win.forceActiveFocus() }
        }

        Rectangle {
            anchors.fill: parent
            gradient: Gradient { GradientStop { position: 0; color: root.tone("#151d28", "#070809") } GradientStop { position: 1; color: root.tone("#0c1118", "#040506") } }
        }

        // play with the computer keyboard
        Keys.onPressed: (e) => {
            if (e.isAutoRepeat) { e.accepted = true; return }
            var k = String(e.text || "").toLowerCase()
            if (e.key === Qt.Key_Left) { root.shift(-1); e.accepted = true; return }
            if (e.key === Qt.Key_Right) { root.shift(1); e.accepted = true; return }
            if (root.seqOpen && e.key === Qt.Key_Space) { if (root.seqPlaying) root.seqStop(); else root.seqStart(); e.accepted = true; return }
            if (root.seqOpen && root.writeMode && e.key === Qt.Key_Backspace) {
                root.cursor = Math.max(0, root.cursor - root.noteLen)
                root.notes = root.notes.filter(function (n) { return n[0] !== root.cursor })
                e.accepted = true; return
            }
            if (k in root.keymap) { root.press(root.base + root.keymap[k]); e.accepted = true }
        }
        Keys.onReleased: (e) => {
            if (e.isAutoRepeat) return
            var k = String(e.text || "").toLowerCase()
            if (k in root.keymap) root.release(root.base + root.keymap[k])
        }
        Component.onCompleted: forceActiveFocus()

        ColumnLayout {
            anchors.fill: parent; anchors.margins: 14; spacing: 12

            // ----- controls -----
            Glass {
                Layout.fillWidth: true; Layout.preferredHeight: 58
                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 10
                    Kirigami.Icon { source: "org.veil.keys"; Layout.preferredWidth: 32; Layout.preferredHeight: 32 }
                    PlasmaComponents.Label { text: "Coral Keys"; color: root.text1; font.pixelSize: 18; font.family: "Varela Round" }
                    Item { Layout.preferredWidth: 10 }

                    Pill { label: "Piano"; on: root.voice === "piano"; onClicked: { root.voice = "piano"; win.forceActiveFocus() } }
                    Pill { label: "Glass"; on: root.voice === "glass"; onClicked: { root.voice = "glass"; win.forceActiveFocus() } }
                    Pill { label: "Pedal"; on: root.pedal; litColor: "#ffb84d"; Accessible.name: "Sustain pedal: notes keep ringing after you let go"
                        onClicked: { root.pedal = !root.pedal; win.forceActiveFocus() } }
                    Item { Layout.preferredWidth: 8 }

                    Pill { label: "◀"; Accessible.name: "Octave down"; onClicked: { root.shift(-1); win.forceActiveFocus() } }
                    PlasmaComponents.Label { text: root.noteName(root.base) + " – " + root.noteName(root.base + 36); color: root.text1; Layout.preferredWidth: 72
                        horizontalAlignment: Text.AlignHCenter }
                    Pill { label: "▶"; Accessible.name: "Octave up"; onClicked: { root.shift(1); win.forceActiveFocus() } }
                    Item { Layout.preferredWidth: 8 }

                    Pill { label: "Names"; on: root.labels; onClicked: { root.labels = !root.labels; win.forceActiveFocus() } }
                    Pill { label: "Letters"; on: root.hints; onClicked: { root.hints = !root.hints; win.forceActiveFocus() } }

                    Item { Layout.preferredWidth: 8 }
                    Pill { label: "▦ Sequencer"; on: root.seqOpen; litColor: "#ff7a6b"
                        onClicked: { root.seqOpen = !root.seqOpen; if (!root.seqOpen) root.seqStop(); win.forceActiveFocus() } }

                    Item { Layout.fillWidth: true }

                    Pill { label: root.recording ? "● Recording" : "● Record"; on: root.recording; litColor: "#ff6b5a"
                        onClicked: { root.toggleRecord(); win.forceActiveFocus() } }
                    Pill { label: root.playing ? "■ Stop" : "▶ Play"; on: root.playing
                        visible: root.take.length > 0 && !root.recording
                        onClicked: { if (root.playing) root.stopPlayback(); else root.startPlayback(); win.forceActiveFocus() } }
                    Pill { label: "Clear"; visible: root.take.length > 0 && !root.recording && !root.playing
                        onClicked: { root.take = []; win.forceActiveFocus() } }

                    Item { Layout.preferredWidth: 6 }
                    Kirigami.Icon { source: "audio-volume-high"; Layout.preferredWidth: 18; Layout.preferredHeight: 18 }
                    PlasmaComponents.Slider { from: 0; to: 1; value: root.volume; Layout.preferredWidth: 80
                        onMoved: root.volume = value; onPressedChanged: if (!pressed) win.forceActiveFocus() }
                }
            }

            // ----- the sequencer -----
            Glass {
                visible: root.seqOpen
                Layout.fillWidth: true; Layout.fillHeight: true
                ColumnLayout {
                    anchors.fill: parent; anchors.margins: 10; spacing: 8

                    RowLayout {
                        Layout.fillWidth: true; spacing: 8
                        Pill { label: root.seqPlaying ? "■ Stop" : "▶ Play song"; on: root.seqPlaying; litColor: "#4fd08a"
                            onClicked: { if (root.seqPlaying) root.seqStop(); else root.seqStart(); win.forceActiveFocus() } }
                        Pill { label: "⏮"; Accessible.name: "Back to the start"
                            onClicked: { root.cursor = 0; if (root.seqPlaying) root.seqPos = 0; win.forceActiveFocus() } }
                        Pill { label: "Loop"; on: root.loop; onClicked: { root.loop = !root.loop; win.forceActiveFocus() } }
                        Item { Layout.preferredWidth: 6 }
                        PlasmaComponents.Label { text: "Tempo"; color: root.text2 }
                        Pill { label: "−"; Accessible.name: "Slower"; onClicked: { root.bpm = Math.max(40, root.bpm - 5); win.forceActiveFocus() } }
                        PlasmaComponents.Label { text: root.bpm + " bpm"; color: root.text1; Layout.preferredWidth: 58; horizontalAlignment: Text.AlignHCenter }
                        Pill { label: "+"; Accessible.name: "Faster"; onClicked: { root.bpm = Math.min(220, root.bpm + 5); win.forceActiveFocus() } }
                        Item { Layout.preferredWidth: 6 }
                        Pill { label: "Length: " + (root.steps / 16) + (root.steps === 16 ? " bar" : " bars")
                            onClicked: { root.steps = root.steps >= root.maxSteps ? 16 : root.steps * 2; root.cursor = Math.min(root.cursor, root.steps - 1); win.forceActiveFocus() } }
                        Item { Layout.preferredWidth: 6 }
                        Pill { label: "✎ Write with keys"; on: root.writeMode; litColor: "#ffb84d"
                            onClicked: { root.writeMode = !root.writeMode; win.forceActiveFocus() } }
                        Pill { label: "Note: " + root.lenName(root.noteLen); Accessible.name: "Length of new notes"
                            onClicked: { root.noteLen = root.noteLen === 16 ? 1 : root.noteLen * 2; win.forceActiveFocus() } }
                        Item { Layout.fillWidth: true }
                        Pill { visible: root.take.length > 0 && !root.recording; label: "⤓ Add my recording"
                            onClicked: { root.takeToSong(); win.forceActiveFocus() } }
                        Pill { visible: root.undoNotes !== null; label: "↶ Undo"; Accessible.name: "Bring back the song from before"
                            onClicked: { root.undoClear(); win.forceActiveFocus() } }
                        Pill {
                            id: songPill
                            label: "Song ▾"
                            onClicked: songMenu.popup(songPill, 0, songPill.height + 4)
                            QQC2.Menu {
                                id: songMenu
                                onClosed: win.forceActiveFocus()
                                QQC2.MenuItem { text: "Open a MIDI file…"; icon.name: "document-open"; onTriggered: importDialog.open() }
                                QQC2.MenuItem { text: "Save as a MIDI file…"; icon.name: "document-save-as"; enabled: root.notes.length > 0; onTriggered: exportDialog.open() }
                                QQC2.MenuSeparator {}
                                QQC2.MenuItem { text: "Clear song"; icon.name: "edit-clear-all"; enabled: root.notes.length > 0; onTriggered: root.clearSong() }
                            }
                        }
                    }

                    // the piano roll: note names down the left, steps across, a ruler on top
                    Item {
                        id: roll
                        Layout.fillWidth: true; Layout.fillHeight: true
                        clip: true
                        readonly property int labelW: 44
                        readonly property int rulerH: 20
                        readonly property int rowH: 16
                        readonly property int rows: 37                                  // the three octaves on the keyboard
                        readonly property int topNote: root.base + 36                       // highest note, first row
                        readonly property real cellW: Math.max(18, (width - labelW - 12) / root.steps)
                        function isBlack(m) { return [1, 3, 6, 8, 10].indexOf(m % 12) >= 0 }

                        // ruler: bar numbers; click it to move the start / write cursor
                        Flickable {
                            id: ruler
                            x: roll.labelW; width: roll.width - roll.labelW - 12; height: roll.rulerH
                            contentWidth: grid.width; contentHeight: roll.rulerH; interactive: false; contentX: gridFlick.contentX
                            Rectangle { width: grid.width; height: roll.rulerH; color: root.tone("#1d252f", "#08090a") }
                            Repeater {
                                model: root.steps / 4
                                delegate: PlasmaComponents.Label {
                                    required property int index
                                    x: index * 4 * roll.cellW + 3; y: 2
                                    text: index % 4 === 0 ? String(index / 4 + 1) : "·"
                                    color: index % 4 === 0 ? root.text1 : root.text2; font.pixelSize: 11 }
                            }
                            Rectangle { // the cursor flag
                                x: root.cursor * roll.cellW; width: roll.cellW; height: roll.rulerH; radius: 3
                                color: root.writeMode ? "#ffb84d" : root.glow; opacity: 0.75 }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onPressed: (e) => { root.cursor = Math.max(0, Math.min(root.steps - 1, Math.floor(e.x / roll.cellW))); win.forceActiveFocus() }
                                onPositionChanged: (e) => { if (pressed) root.cursor = Math.max(0, Math.min(root.steps - 1, Math.floor(e.x / roll.cellW))) }
                            }
                        }

                        QQC2.ScrollBar {
                            id: hbar
                            x: roll.labelW; y: roll.height - 12; width: roll.width - roll.labelW - 12; height: 12
                            orientation: Qt.Horizontal; policy: QQC2.ScrollBar.AsNeeded
                            size: gridFlick.visibleArea.widthRatio; position: gridFlick.visibleArea.xPosition
                            onPositionChanged: if (active) gridFlick.contentX = position * gridFlick.contentWidth
                        }
                        Flickable {
                            id: vflick
                            y: roll.rulerH; width: roll.width; height: roll.height - roll.rulerH - 12
                            contentHeight: roll.rows * roll.rowH; clip: true
                            flickableDirection: Flickable.VerticalFlick; interactive: false
                            QQC2.ScrollBar.vertical: QQC2.ScrollBar { policy: QQC2.ScrollBar.AsNeeded }
                            WheelHandler {
                                acceptedModifiers: Qt.NoModifier
                                onWheel: (e) => { vflick.contentY = Math.max(0, Math.min(vflick.contentHeight - vflick.height, vflick.contentY - e.angleDelta.y / 2)) }
                            }
                            Component.onCompleted: contentY = Math.max(0, (roll.topNote - 76) * roll.rowH)   // show around E5 down to middle C

                            // note names
                            Column {
                                width: roll.labelW
                                Repeater {
                                    model: roll.rows
                                    delegate: Rectangle {
                                        required property int index
                                        readonly property int m: roll.topNote - index
                                        width: roll.labelW - 2; height: roll.rowH
                                        color: roll.isBlack(m) ? root.tone("#0b0f14", "#030303") : root.tone("#dfe6ee", "#c9d4e0")
                                        border.width: m % 12 === 0 ? 1 : 0; border.color: root.glow
                                        PlasmaComponents.Label {
                                            anchors.verticalCenter: parent.verticalCenter; anchors.right: parent.right; anchors.rightMargin: 4
                                            text: root.noteName(parent.m); font.pixelSize: 10
                                            color: roll.isBlack(parent.m) ? root.text2 : root.tone("#2a3440", "#0c0e0f") }
                                        MouseArea { anchors.fill: parent; onPressed: { root.play(parent.m, true); win.forceActiveFocus() } }
                                    }
                                }
                            }

                            Flickable {
                                id: gridFlick
                                x: roll.labelW; width: roll.width - roll.labelW - 12; height: roll.rows * roll.rowH
                                contentWidth: grid.width; contentHeight: grid.height; clip: true
                                flickableDirection: Flickable.HorizontalFlick; interactive: false

                                Canvas {
                                    id: grid
                                    width: roll.cellW * root.steps; height: roll.rows * roll.rowH
                                    onPaint: {
                                        var c = getContext("2d"), cw = roll.cellW, rh = roll.rowH
                                        c.reset()
                                        for (var r = 0; r < roll.rows; r++) {
                                            var m = roll.topNote - r
                                            c.fillStyle = roll.isBlack(m) ? root.tone("#10161d", "#050506") : root.tone("#18202a", "#0a0b0c")
                                            c.fillRect(0, r * rh, width, rh)
                                            if (m % 12 === 0) { c.fillStyle = root.tone("#33404e", "#1a1d20"); c.fillRect(0, r * rh + rh - 1, width, 1) }
                                        }
                                        for (var s = 0; s <= root.steps; s++) {
                                            c.fillStyle = s % 16 === 0 ? root.tone("#6a7a8c", "#3b4147") : s % 4 === 0 ? root.tone("#38444f", "#1d2023") : root.tone("#222b35", "#111214")
                                            c.fillRect(Math.round(s * cw), 0, 1, height)
                                        }
                                        var glow = root.glow.toString()
                                        for (var i = 0; i < root.notes.length; i++) {
                                            var st = root.notes[i][0], row = roll.topNote - root.notes[i][1]
                                            var len = Math.min(root.notes[i][2] || 1, root.steps - st)
                                            if (st >= root.steps || row < 0 || row >= roll.rows) continue
                                            c.fillStyle = glow; c.strokeStyle = "#ffffff"; c.lineWidth = 1
                                            c.beginPath(); c.roundedRect(st * cw + 2, row * rh + 2, len * cw - 4, rh - 4, 3, 3); c.fill()
                                            c.globalAlpha = 0.45; c.stroke()
                                            // a brighter head marks where the note starts; a grip marks the end you can drag
                                            c.globalAlpha = 0.6; c.fillStyle = "#ffffff"; c.fillRect(st * cw + 3, row * rh + 3, 2, rh - 6)
                                            if (len > 1) c.fillRect((st + len) * cw - 6, row * rh + 5, 1, rh - 10)
                                            c.globalAlpha = 1
                                        }
                                    }
                                    Connections {
                                        target: root
                                        function onNotesChanged() { grid.requestPaint() }
                                        function onBaseChanged() { grid.requestPaint() }
                                        function onStepsChanged() { grid.requestPaint() }
                                        function onAbyssChanged() { grid.requestPaint() }
                                    }
                                    onWidthChanged: requestPaint()

                                    // the write cursor and the playhead
                                    Rectangle { x: root.cursor * roll.cellW; width: roll.cellW; height: parent.height
                                        color: root.writeMode ? "#ffb84d" : root.glow; opacity: root.writeMode ? 0.22 : 0.1 }
                                    Rectangle { visible: root.playhead >= 0; x: root.playhead * roll.cellW; width: roll.cellW; height: parent.height
                                        color: "#4fd08a"; opacity: 0.3 }

                                    // click to place a note (at the Note length); drag right while placing to make it longer;
                                    // drag a note's right end to stretch or shorten it; click a note to remove it; right-click/drag erases
                                    MouseArea {
                                        anchors.fill: parent; preventStealing: true; hoverEnabled: true
                                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                                        property string mode: ""       // draw | resize | erase
                                        property int idx: -1
                                        property int anchorStep: 0
                                        property bool moved: false
                                        function at(px, py) { return { st: Math.floor(px / roll.cellW), m: roll.topNote - Math.floor(py / roll.rowH) } }
                                        function onEnd(px, py) {
                                            var c = at(px, py), i = root.noteAt(c.st, c.m)
                                            if (i < 0) return -1
                                            var endX = (root.notes[i][0] + (root.notes[i][2] || 1)) * roll.cellW
                                            return endX - px <= Math.max(6, roll.cellW * 0.4) ? i : -1
                                        }
                                        onPressed: (e) => {
                                            win.forceActiveFocus()
                                            var c = at(e.x, e.y)
                                            if (c.st < 0 || c.st >= root.steps || c.m < roll.topNote - roll.rows + 1 || c.m > roll.topNote) { mode = ""; return }
                                            moved = false
                                            if (e.button === Qt.RightButton) { mode = "erase"; root.removeNote(root.noteAt(c.st, c.m)); return }
                                            var edge = onEnd(e.x, e.y)
                                            if (edge >= 0) { mode = "resize"; idx = edge; anchorStep = root.notes[edge][0]; return }
                                            var hitNote = root.noteAt(c.st, c.m)
                                            if (hitNote >= 0) { mode = ""; root.removeNote(hitNote); return }
                                            mode = "draw"; anchorStep = c.st; idx = root.addNote(c.st, c.m, root.noteLen); root.play(c.m, true)
                                        }
                                        onPositionChanged: (e) => {
                                            if (!pressed) { cursorShape = onEnd(e.x, e.y) >= 0 ? Qt.SizeHorCursor : Qt.ArrowCursor; return }
                                            var c = at(e.x, e.y)
                                            if (mode === "erase") { root.removeNote(root.noteAt(c.st, c.m)); return }
                                            if (mode !== "draw" && mode !== "resize") return
                                            if (c.st !== anchorStep) moved = true
                                            if (moved || mode === "resize") root.resizeNote(idx, Math.max(1, Math.min(root.steps, c.st + 1) - anchorStep))
                                        }
                                        onReleased: { mode = ""; idx = -1 }
                                        onWheel: (e) => {
                                            if (e.modifiers & Qt.ShiftModifier || Math.abs(e.angleDelta.x) > Math.abs(e.angleDelta.y))
                                                gridFlick.contentX = Math.max(0, Math.min(gridFlick.contentWidth - gridFlick.width, gridFlick.contentX - (e.angleDelta.x || e.angleDelta.y) / 2))
                                            else
                                                vflick.contentY = Math.max(0, Math.min(vflick.contentHeight - vflick.height, vflick.contentY - e.angleDelta.y / 2))
                                        }
                                    }
                                }
                                // keep the playhead in view while the song plays
                                Connections {
                                    target: root
                                    function onPlayheadChanged() {
                                        if (root.playhead < 0) return
                                        var x = root.playhead * roll.cellW
                                        if (x < gridFlick.contentX || x + roll.cellW > gridFlick.contentX + gridFlick.width)
                                            gridFlick.contentX = Math.max(0, Math.min(gridFlick.contentWidth - gridFlick.width, x - 20))
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ----- the keyboard -----
            Item {
                id: board
                Layout.fillWidth: true; Layout.fillHeight: !root.seqOpen
                Layout.preferredHeight: root.seqOpen ? 170 : -1

                readonly property int whites: 22                      // C .. C over three octaves
                readonly property real kw: width / whites
                readonly property real bw: kw * 0.62
                readonly property real bh: height * 0.62
                readonly property var whiteKeys: {
                    var a = [], deg = [0, 2, 4, 5, 7, 9, 11]
                    for (var i = 0; i < whites; i++) a.push(root.base + 12 * Math.floor(i / 7) + deg[i % 7])
                    return a
                }
                readonly property var blackKeys: {
                    var a = [], pat = [[0, 1], [1, 3], [3, 6], [4, 8], [5, 10]]
                    for (var o = 0; o < 3; o++)
                        for (var j = 0; j < pat.length; j++)
                            a.push({ x: (o * 7 + pat[j][0] + 1) * kw - bw / 2, m: root.base + 12 * o + pat[j][1] })
                    return a
                }
                function keyAt(px, py) {
                    if (py < bh)
                        for (var i = 0; i < blackKeys.length; i++)
                            if (px >= blackKeys[i].x && px < blackKeys[i].x + bw) return blackKeys[i].m
                    var w = Math.floor(px / kw)
                    return w >= 0 && w < whites ? whiteKeys[w] : -1
                }
                function lit(m) { return !!root.held[m] || !!root.flashes[m] }

                // glass base under the keys
                Rectangle {
                    anchors.fill: parent; anchors.margins: -6; radius: 14
                    color: root.tone("#0a0e13", "#030404"); border.width: 1; border.color: root.tone("#5596b9e1", "#559ddeed")
                }

                // white keys
                Repeater {
                    model: board.whiteKeys
                    delegate: Rectangle {
                        id: wk
                        required property int modelData
                        required property int index
                        readonly property bool on: board.lit(modelData)
                        x: index * board.kw + 1; width: board.kw - 2; height: board.height
                        radius: 6
                        border.width: 1; border.color: on ? root.glow : "#9fb0c2"
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: wk.on ? Qt.lighter(root.glow, 1.6) : "#ffffff" }
                            GradientStop { position: 0.55; color: wk.on ? Qt.lighter(root.glow, 1.25) : "#eef3f8" }
                            GradientStop { position: 1.0; color: wk.on ? root.glow : "#c9d4e0" }
                        }
                        Rectangle { // glossy top
                            x: 2; y: 2; width: parent.width - 4; height: parent.height * 0.18; radius: 4
                            gradient: Gradient { GradientStop { position: 0; color: "#b3ffffff" } GradientStop { position: 1; color: "#00ffffff" } }
                        }
                        Rectangle { // a soft glow when pressed
                            visible: wk.on; anchors.fill: parent; radius: 6; color: "transparent"
                            border.width: 3; border.color: Qt.rgba(root.glow.r, root.glow.g, root.glow.b, 0.6)
                        }
                        Column {
                            anchors.bottom: parent.bottom; anchors.bottomMargin: 8; anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 2
                            PlasmaComponents.Label {
                                visible: root.hints && root.hintFor(wk.modelData).length > 0
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: root.hintFor(wk.modelData); color: root.tone("#6b7c8f", "#1e2023"); font.pixelSize: 11 }
                            PlasmaComponents.Label {
                                visible: root.labels
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: root.noteName(wk.modelData)
                                color: wk.modelData === 60 ? root.tone("#1f7fa8", "#0fa1c2") : root.tone("#3a4552", "#101214")
                                font.pixelSize: 12; font.weight: wk.modelData === 60 ? Font.Bold : Font.Normal }
                        }
                    }
                }

                // black keys
                Repeater {
                    model: board.blackKeys
                    delegate: Rectangle {
                        id: bk
                        required property var modelData
                        readonly property bool on: board.lit(modelData.m)
                        x: modelData.x; width: board.bw; height: board.bh; z: 2
                        radius: 4
                        border.width: 1; border.color: on ? root.glow : "#000000"
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: bk.on ? Qt.darker(root.glow, 1.6) : root.tone("#3a4552", "#101214") }
                            GradientStop { position: 0.12; color: bk.on ? Qt.darker(root.glow, 2.4) : root.tone("#161c24", "#070709") }
                            GradientStop { position: 1.0; color: bk.on ? Qt.darker(root.glow, 3.2) : root.tone("#05070a", "#020202") }
                        }
                        Rectangle { // glass shine
                            x: 3; y: 3; width: parent.width - 6; height: parent.height * 0.35; radius: 3
                            gradient: Gradient { GradientStop { position: 0; color: "#59ffffff" } GradientStop { position: 1; color: "#00ffffff" } }
                        }
                        PlasmaComponents.Label {
                            visible: root.hints && root.hintFor(bk.modelData.m).length > 0
                            anchors.bottom: parent.bottom; anchors.bottomMargin: 6; anchors.horizontalCenter: parent.horizontalCenter
                            text: root.hintFor(bk.modelData.m); color: "#a3b1c0"; font.pixelSize: 10 }
                    }
                }

                // mouse & touch: press a key, or slide across them for a run
                MouseArea {
                    anchors.fill: parent; z: 5
                    property int current: -1
                    function hit(px, py) {
                        var m = board.keyAt(px, py)
                        if (m === current) return
                        if (current >= 0) root.release(current)
                        current = m
                        if (m >= 0) root.press(m)
                    }
                    onPressed: (e) => { win.forceActiveFocus(); hit(e.x, e.y) }
                    onPositionChanged: (e) => { if (pressed) hit(e.x, e.y) }
                    onReleased: { if (current >= 0) root.release(current); current = -1 }
                    onCanceled: { if (current >= 0) root.release(current); current = -1 }
                }
            }

            PlasmaComponents.Label {
                Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter
                color: root.text2; font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                text: root.notice !== "" ? root.notice
                    : root.recording ? "Recording… play something, then click ● Recording again to stop."
                    : root.seqOpen && root.writeMode ? "Write: play keys to put notes at the orange cursor, as long as the Note button says (hold several for a chord). Backspace steps back and erases."
                    : root.seqOpen ? "Sequencer: click to place a note, drag right to hold it longer, drag a note’s end to stretch it, click a note to remove it. Space plays and stops. Saved automatically."
                    : root.playing ? "Playing back your recording…"
                    : "Play with the mouse (slide across for a run) or your keyboard: Z S X D C… for the low keys, Q 2 W 3 E… for the high keys. ← → change octave."
            }
        }
    }
}
