// Reef Chess: Undertow's chess game.
// Play the computer (Easy, Medium, Hard) or a friend on the same screen. Click or drag to move;
// Undo, Hint (an arrow), Flip; sounds; an advantage bar; look back through the game (click a move,
// or ← →); a Frutiger Aero glass board in four themes; on Easy, a coach tags your blunders, mistakes and misses. The game is saved and comes back next time.
// The rules and the computer player live in ../code/chess.mjs (shared with the browser version);
// the computer and the advantage bar think on background threads (../code/ai.mjs) so the board never freezes.
// Opened in its own window by `veil-chess` (plasmawindowed org.veil.chess).
import QtQuick
import QtQuick.Layouts
import QtQml.WorkerScript
import QtMultimedia
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami
import "../code/chess.mjs" as Chess

PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation
    Plasmoid.icon: "org.veil.chess"

    readonly property bool abyss: Kirigami.Theme.backgroundColor.hslLightness < 0.06
    function tone(g, a) { return abyss ? a : g }
    readonly property color glow: Kirigami.Theme.highlightColor
    readonly property color text1: "#e8edf2"
    readonly property color text2: "#a3b1c0"
    readonly property string hintColor: "#ffb84d"

    // ---------- the game ----------
    property var positions: []                // every position so far; the last one is the live game
    property var moves: []                    // the moves themselves (for highlights, sounds and replay)
    property var sans: []                     // the moves in notation (e4, Nf3, O-O)
    property var ucis: []                     // the same moves as e2e4… (for saving)
    property var keys: []                     // for the three-times-repeated rule
    readonly property var cur: positions.length ? positions[positions.length - 1] : null
    property var outcome: ({ over: false, result: "", reason: "" })
    property string mode: "computer"          // "computer" | "friend"
    property string level: "medium"           // "easy" | "medium" | "hard"
    property string human: "w"                // the side you play against the computer
    property bool flipped: false
    property string boardTheme: "aero"
    property bool sound: true
    property bool showEval: true
    property int viewIndex: -1                // -1 = the live game; otherwise the position being looked back at
    readonly property int shownIndex: viewIndex < 0 ? positions.length - 1 : viewIndex
    readonly property var shown: positions.length ? positions[shownIndex] : null
    readonly property var shownLast: shownIndex > 0 ? moves[shownIndex - 1] : null
    readonly property int checkSquare: shown && Chess.inCheck(shown, shown.turn) ? Chess.kingSquare(shown, shown.turn) : -1
    property int sel: -1                      // selected square
    property var targets: []                  // where the selected piece can go
    property var hintMove: null
    property bool thinking: false
    property int reqId: 0
    property var promo: null                  // {from, to} while choosing a promotion piece
    property bool showResult: true            // the game-over card (hidden by "Look at the board")
    property var slide: null                  // {piece, from, to}: a move to animate
    property int slideSeq: 0
    property var fadeInfo: null               // {piece, sq}: a captured piece to fade out
    property int fadeSeq: 0
    property int shakeSeq: 0                  // shake the king that's in check
    property var evals: []                    // the advantage-bar score of each position (White's view, centipawns)
    property var best: []                     // the best move in each position (for the coach's "better was …")
    property int gen: 0                       // which game the evals belong to
    property int evalBusy: -1

    readonly property var names: ({ w: "White", b: "Black" })
    readonly property var reasons: ({ checkmate: "Checkmate", stalemate: "Stalemate", insufficient: "Not enough pieces to mate",
                                      fifty: "Fifty moves without a capture or pawn move", repetition: "The same position three times" })
    // light square (top, bottom), dark square (top, bottom)
    readonly property var themes: ({ aero: ["#f6feff", "#cdeffb", "#5fcdec", "#1e8fc2"], grass: ["#f6fff0", "#d6f5c6", "#8bdc6c", "#3e9e3a"],
                                     midnight: ["#c2d3e3", "#a2b8cd", "#4a7aa3", "#2a537a"], coral: ["#fff4ec", "#f6d9c5", "#f39a7f", "#d0644c"] })
    readonly property var themeColors: themes[boardTheme] || themes.aero
    readonly property string lime: "#6fe03a"
    // ---------- the coach (Easy): blunders, mistakes and misses ----------
    readonly property bool coach: mode === "computer" && level === "easy"
    // symbol, word, colour (bottom, top)
    readonly property var tagInfo: ({ blunder: ["??", "Blunder", "#e8382b", "#ff8a7a"], mistake: ["?", "Mistake", "#f0901f", "#ffd08a"],
                                      miss: ["✕", "Miss", "#e0479a", "#ff9ed0"] })
    function tagFor(ply) {
        if (!coach || ply < 0 || ply >= moves.length || positions[ply].turn !== human) return ""
        return Chess.judgeMove(evals[ply], evals[ply + 1], ply > 0 ? evals[ply - 1] : undefined, human)
    }
    function betterFor(ply) {
        var u = best[ply]
        if (!u || u === ucis[ply]) return ""
        var m = Chess.findMove(positions[ply], u)
        return m ? Chess.san(positions[ply], m) : ""
    }
    function tagTitle(ply, t) { var b = betterFor(ply); return tagInfo[t][1] + (b ? ". Better was " + b : "") }
    readonly property string shownTag: tagFor(shownIndex - 1)
    readonly property var tagCounts: {
        var n = { blunder: 0, mistake: 0, miss: 0 }
        for (var j = 0; j < moves.length; j++) { var t = tagFor(j); if (t) n[t] += 1 }
        return n
    }

    function pieceUrl(p) { return Qt.resolvedUrl("../pieces/" + (p === p.toUpperCase() ? "w" : "b") + p.toLowerCase() + ".svg") }

    function newGame(fen) {
        reqId += 1; gen += 1; evalBusy = -1; thinking = false; thinkDelay.stop(); promo = null; sel = -1; targets = []
        hintMove = null; showResult = true; viewIndex = -1
        var s = Chess.fromFEN(fen || Chess.START)
        positions = [s]; moves = []; sans = []; ucis = []; keys = [Chess.positionKey(s)]; evals = []; best = []
        outcome = Chess.gameStatus(s, keys)
        flipped = mode === "computer" && human === "b"
        afterMove()
    }
    function play(m, animate) {
        var s = cur
        var n = Chess.makeMove(s, m)
        var watching = viewIndex < 0
        sans = sans.concat([Chess.san(s, m)]); ucis = ucis.concat([Chess.uci(m)]); moves = moves.concat([m])
        keys = keys.concat([Chess.positionKey(n)])
        sel = -1; targets = []; hintMove = null; showResult = true
        positions = positions.concat([n])
        outcome = Chess.gameStatus(n, keys)
        if (watching) effects(m, n, animate)
        if (outcome.over) sfx(endSound())
        else if (watching) sfx(moveSound(m, n))
        afterMove()
    }
    // the slide, the captured piece fading, and the shake for check
    function effects(m, after, animate) {
        if (animate) { slide = { piece: m.promo || m.p, from: m.from, to: m.to }; slideSeq += 1 }
        if (m.cap) { fadeInfo = { piece: m.cap, sq: m.flag === "ep" ? Math.floor(m.from / 8) * 8 + (m.to % 8) : m.to }; fadeSeq += 1 }
        if (Chess.inCheck(after, after.turn)) shakeSeq += 1
    }
    function moveSound(m, after) {
        if (Chess.inCheck(after, after.turn)) return "check"
        if (m.flag === "K" || m.flag === "Q") return "castle"
        return m.cap ? "capture" : "move"
    }
    function endSound() {
        if (outcome.reason !== "checkmate") return "draw"
        if (mode === "friend") return "win"
        return outcome.result === (human === "w" ? "1-0" : "0-1") ? "win" : "lose"
    }
    function computerTurn() { return mode === "computer" && cur && cur.turn !== human && !outcome.over }
    function afterMove() {
        saver.restart()
        wantEval()
        if (computerTurn()) { thinking = true; thinkDelay.restart() }
    }
    function undo() {
        if (positions.length < 2) return
        reqId += 1; thinking = false; promo = null; thinkDelay.stop(); viewIndex = -1
        var n = mode === "computer" ? (cur.turn === human ? 2 : 1) : 1
        n = Math.min(n, positions.length - 1)
        positions = positions.slice(0, positions.length - n)
        moves = moves.slice(0, moves.length - n); sans = sans.slice(0, sans.length - n)
        ucis = ucis.slice(0, ucis.length - n); keys = keys.slice(0, keys.length - n)
        evals = evals.slice(0, positions.length); best = best.slice(0, positions.length)
        outcome = Chess.gameStatus(cur, keys); sel = -1; targets = []; hintMove = null; showResult = true
        afterMove()
    }
    function canMove() { return cur !== null && viewIndex < 0 && !outcome.over && !thinking && promo === null && (mode === "friend" || cur.turn === human) }
    function tryMove(from, to) {
        if (viewIndex >= 0) return false                         // looking back: moves only happen in the live game
        var opts = Chess.legalMoves(cur).filter(function (m) { return m.from === from && m.to === to })
        if (!opts.length) return false
        if (opts.length > 1) { promo = { from: from, to: to }; sel = -1; targets = []; return true }   // a promotion: ask which piece
        play(opts[0], false)
        return true
    }
    function choosePromotion(piece) {
        var p = promo
        promo = null
        var m = Chess.legalMoves(cur).filter(function (x) { return x.from === p.from && x.to === p.to && x.promo === piece })[0]
        if (m) play(m, false)
    }
    function select(sq) {
        if (sq >= 0 && cur.b[sq] && Chess.colorOf(cur.b[sq]) === cur.turn) {
            sel = sq
            targets = Chess.legalMoves(cur).filter(function (m) { return m.from === sq }).map(function (m) { return m.to })
        } else { sel = -1; targets = [] }
    }
    // looking back through the game
    function goTo(i) {
        var last = positions.length - 1
        i = Math.max(0, Math.min(last, i))
        var before = shownIndex
        if (i === before) return
        viewIndex = i === last ? -1 : i
        sel = -1; targets = []; hintMove = null
        if (i === before + 1) { effects(moves[i - 1], positions[i], true); sfx(moveSound(moves[i - 1], positions[i])) }
        wantEval()
    }
    readonly property string reviewText: viewIndex < 0 ? "" : (viewIndex === 0 ? "The starting position"
        : "After " + (viewIndex % 2 ? "White's" : "Black's") + " move " + Math.ceil(viewIndex / 2)) + "  ·  Back to the game ⏭"

    // ---------- sound ----------
    SoundEffect { id: sMove; source: Qt.resolvedUrl("../sounds/move.wav"); volume: 0.9 }
    SoundEffect { id: sCapture; source: Qt.resolvedUrl("../sounds/capture.wav"); volume: 0.9 }
    SoundEffect { id: sCastle; source: Qt.resolvedUrl("../sounds/castle.wav"); volume: 0.9 }
    SoundEffect { id: sCheck; source: Qt.resolvedUrl("../sounds/check.wav"); volume: 0.9 }
    SoundEffect { id: sWin; source: Qt.resolvedUrl("../sounds/win.wav"); volume: 0.9 }
    SoundEffect { id: sLose; source: Qt.resolvedUrl("../sounds/lose.wav"); volume: 0.9 }
    SoundEffect { id: sDraw; source: Qt.resolvedUrl("../sounds/draw.wav"); volume: 0.9 }
    function sfx(name) {
        if (!sound) return
        var e = ({ move: sMove, capture: sCapture, castle: sCastle, check: sCheck, win: sWin, lose: sLose, draw: sDraw })[name]
        if (e) { e.stop(); e.play() }
    }

    // ---------- the computer (thinks on a background thread) ----------
    Timer { id: thinkDelay; interval: 260; onTriggered: root.ask(false) }
    property var pending: null
    function ask(hint) {
        reqId += 1
        var msg = { id: reqId, fen: Chess.toFEN(cur), level: hint ? "hard" : level, keys: keys, hint: hint }
        if (!hint) thinking = true
        if (brain.ready) brain.sendMessage(msg)
        else { pending = msg; fallback.restart() }               // no background thread: think here instead
    }
    Timer {
        id: fallback; interval: 30
        onTriggered: {
            var m = root.pending
            if (!m) return
            var r = Chess.bestMove(m.fen, m.level, m.keys)
            root.answer({ id: m.id, move: r.move, hint: m.hint })
        }
    }
    WorkerScript {
        id: brain
        source: Qt.resolvedUrl("../code/ai.mjs")
        onMessage: (msg) => root.answer(msg)
    }
    function answer(r) {
        if (r.id !== reqId) return                              // an old answer: the game moved on
        if (r.hint) {
            var h = Chess.findMove(cur, r.move)
            if (h) { hintMove = h; hintTimer.restart() }
            return
        }
        thinking = false
        var m = Chess.findMove(cur, r.move)
        if (m) play(m, true)
    }
    Timer { id: hintTimer; interval: 2600; onTriggered: root.hintMove = null }

    // ---------- the advantage bar (a second background thread) ----------
    WorkerScript {
        id: judge
        source: Qt.resolvedUrl("../code/ai.mjs")
        onMessage: (msg) => root.judged(msg)
    }
    Timer { id: judgeRetry; interval: 300; onTriggered: root.wantEval() }
    function wantEval() {
        if ((!showEval && !coach) || !positions.length || evalBusy >= 0) return
        var i = shownIndex
        if (evals[i] !== undefined) {
            i = -1
            if (coach) for (var k = 0; k < positions.length; k++) if (evals[k] === undefined) { i = k; break }
        }
        if (i < 0) return
        if (!judge.ready) { judgeRetry.restart(); return }
        evalBusy = i
        judge.sendMessage({ id: i, gen: gen, eval: true, fen: Chess.toFEN(positions[i]), keys: keys.slice(0, i + 1) })
    }
    function judged(r) {
        if (r.gen !== gen) return                               // from an earlier game
        var e = evals.slice(), bm = best.slice()
        e[r.id] = r.score; bm[r.id] = r.best || ""
        best = bm; evals = e
        if (evalBusy === r.id) evalBusy = -1
        wantEval()
    }
    readonly property var shownEval: evals[shownIndex]
    readonly property real evalPct: shownEval !== undefined ? Chess.scoreBar(shownEval)
                                  : (shownIndex > 0 && evals[shownIndex - 1] !== undefined ? Chess.scoreBar(evals[shownIndex - 1]) : 50)

    // captured pieces and the material difference, for the position shown
    readonly property var captured: {
        var none = { byW: [], byB: [], wPlus: 0, bPlus: 0 }
        if (!shown) return none
        var count = {}
        for (var i = 0; i < 64; i++) { var p = shown.b[i]; if (p) count[p] = (count[p] || 0) + 1 }
        var full = { p: 8, n: 2, b: 2, r: 2, q: 1 }, val = { p: 1, n: 3, b: 3, r: 5, q: 9 }
        var wm = 0, bm = 0, byW = [], byB = [], kinds = "qrbnp"
        for (var k = 0; k < kinds.length; k++) {
            var c = kinds[k], W = c.toUpperCase()
            var wl = Math.max(0, full[c] - (count[W] || 0)), bl = Math.max(0, full[c] - (count[c] || 0))
            for (var a = 0; a < bl; a++) byW.push(c)
            for (var b2 = 0; b2 < wl; b2++) byB.push(W)
            wm += (count[W] || 0) * val[c]; bm += (count[c] || 0) * val[c]
        }
        return { byW: byW, byB: byB, wPlus: wm - bm, bPlus: bm - wm }
    }
    readonly property string statusLine: {
        if (!cur) return ""
        if (outcome.over) return outcome.reason === "checkmate" ? "Checkmate. " + (outcome.result === "1-0" ? "White" : "Black") + " wins" : "Draw"
        if (thinking) return "Computer is thinking…"
        if (mode === "computer") return cur.turn === human ? "Your move" + (outcome.reason === "check" ? ": you're in check!" : "") : "Computer's move"
        return names[cur.turn] + " to move" + (outcome.reason === "check" ? ", in check!" : "")
    }
    readonly property string statusSub: {
        if (outcome.over) return outcome.reason === "checkmate" ? "" : reasons[outcome.reason]
        return mode === "computer" ? "Playing " + names[human] + " against the computer (" + level + ")" : "Two players, one screen"
    }
    readonly property string resultTitle: {
        if (!outcome.over) return ""
        if (outcome.reason !== "checkmate") return "It's a draw"
        if (mode === "computer") return outcome.result === (human === "w" ? "1-0" : "0-1") ? "You win!" : "The computer wins"
        return outcome.result === "1-0" ? "White wins!" : "Black wins!"
    }

    // ---------- saved between sessions ----------
    Timer {
        id: saver; interval: 400
        onTriggered: Plasmoid.configuration.game = JSON.stringify({ v: 2, mode: root.mode, level: root.level, human: root.human,
            flipped: root.flipped, theme: root.boardTheme, sound: root.sound, showEval: root.showEval,
            start: Chess.toFEN(root.positions[0]), moves: root.ucis })
    }
    Component.onCompleted: {
        var g = null
        try { g = JSON.parse(Plasmoid.configuration.game || "null") } catch (e) { g = null }
        if (!g) { newGame(); return }
        mode = g.mode === "friend" ? "friend" : "computer"
        level = ["easy", "medium", "hard"].indexOf(g.level) >= 0 ? g.level : "medium"
        human = g.human === "b" ? "b" : "w"
        boardTheme = themes[g.theme] ? g.theme : "aero"
        sound = g.sound !== false
        showEval = g.showEval !== false
        var s = Chess.fromFEN(g.start || Chess.START)
        var ps = [s], ms = [], ss = [], us = [], ks = [Chess.positionKey(s)]
        var list = g.moves || []
        for (var i = 0; i < list.length; i++) {
            var m = Chess.findMove(s, list[i])
            if (!m) break
            ss.push(Chess.san(s, m)); us.push(list[i]); ms.push(m)
            s = Chess.makeMove(s, m); ps.push(s); ks.push(Chess.positionKey(s))
        }
        gen += 1
        positions = ps; moves = ms; sans = ss; ucis = us; keys = ks; evals = []; best = []
        outcome = Chess.gameStatus(s, ks)
        flipped = !!g.flipped
        afterMove()
    }

    // ---------- pieces of the window ----------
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
        property var swatch: null                 // [light, dark]: a little board-colour chip before the label
        implicitWidth: pt.implicitWidth + (swatch ? 46 : 24); implicitHeight: 30
        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        opacity: enabled ? 1 : 0.45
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
        Row {
            anchors.centerIn: parent; spacing: 6
            Rectangle {
                visible: pl.swatch !== null; width: 16; height: 16; radius: 4; anchors.verticalCenter: parent.verticalCenter
                border.width: 1; border.color: "#66000000"; clip: true
                color: pl.swatch ? pl.swatch[0] : "transparent"
                Rectangle { width: 8; height: 16; x: 8; color: pl.swatch ? pl.swatch[1] : "transparent" }
            }
            PlasmaComponents.Label { id: pt; text: pl.label; color: pl.on ? "#03202c" : "white"; font.weight: Font.DemiBold }
        }
    }
    component PieceRow: Row {
        id: prow
        property var list: []
        property int plus: 0
        property string who
        spacing: -6
        PlasmaComponents.Label { text: prow.who; color: root.text2; width: 58; height: 24; verticalAlignment: Text.AlignVCenter }
        Repeater {
            model: prow.list
            delegate: Image {
                required property var modelData
                source: root.pieceUrl(modelData); width: 22; height: 22; sourceSize.width: 44; sourceSize.height: 44
            }
        }
        PlasmaComponents.Label {
            text: prow.plus > 0 ? "   +" + prow.plus : (prow.list.length ? "" : "—")
            color: root.text2; height: 24; verticalAlignment: Text.AlignVCenter
        }
    }
    component NavButton: MouseArea {
        id: nb
        property string label
        Layout.fillWidth: true; implicitHeight: 32
        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        opacity: enabled ? 1 : 0.35
        Accessible.role: Accessible.Button
        Rectangle {
            anchors.fill: parent; radius: 8; border.width: 1; border.color: "#aa70c8d2"
            gradient: Gradient {
                GradientStop { position: 0; color: nb.containsMouse && nb.enabled ? "#6b7886" : "#566270" }
                GradientStop { position: 1; color: "#2c343e" }
            }
        }
        PlasmaComponents.Label { anchors.centerIn: parent; text: nb.label; color: "white"; font.weight: Font.DemiBold }
    }

    // ---------- the window ----------
    fullRepresentation: Item {
        id: win
        Layout.preferredWidth: 1060; Layout.preferredHeight: 760
        Layout.minimumWidth: 800; Layout.minimumHeight: 600
        focus: true
        Keys.onPressed: (e) => {
            if (e.key === Qt.Key_Escape) { if (root.promo) root.promo = null; else root.select(-1); e.accepted = true }
            else if (e.key === Qt.Key_Z && (e.modifiers & Qt.ControlModifier)) { root.undo(); e.accepted = true }
            else if (e.key === Qt.Key_Left) { root.goTo(root.shownIndex - 1); e.accepted = true }
            else if (e.key === Qt.Key_Right) { root.goTo(root.shownIndex + 1); e.accepted = true }
            else if (e.key === Qt.Key_Home) { root.goTo(0); e.accepted = true }
            else if (e.key === Qt.Key_End) { root.goTo(root.positions.length - 1); e.accepted = true }
        }
        Component.onCompleted: forceActiveFocus()

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0; color: root.tone("#151d28", "#050607") }
                GradientStop { position: 1; color: root.tone("#0c1118", "#000000") }
            }
        }

        RowLayout {
            anchors.fill: parent; anchors.margins: 14; spacing: 14

            // ----- the board -----
            Glass {
                Layout.fillWidth: true; Layout.fillHeight: true
                Item {
                    id: frameArea
                    anchors.fill: parent; anchors.margins: 14
                    readonly property real barSpace: root.showEval ? 30 : 0
                    readonly property real size: Math.min(width - barSpace, height)

                    // the advantage bar: White's share, from White's end of the board
                    Rectangle {
                        id: evalBar
                        visible: root.showEval
                        width: 18; height: frame.height; radius: 9; clip: true
                        x: frame.x - 30; y: frame.y
                        color: "#11161c"; border.width: 1; border.color: "#5596b9e1"
                        Rectangle {
                            width: parent.width; height: parent.height * root.evalPct / 100
                            y: root.flipped ? 0 : parent.height - height
                            Behavior on height { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0; color: "#c9d6e3" }
                                GradientStop { position: 0.5; color: "#ffffff" }
                                GradientStop { position: 1; color: "#c9d6e3" }
                            }
                        }
                        Rectangle { width: parent.width; height: 1; y: parent.height / 2; color: "#883fc8ff" }
                        PlasmaComponents.Label {
                            readonly property bool whiteAhead: root.evalPct >= 50
                            readonly property bool atBottom: whiteAhead !== root.flipped
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: atBottom ? parent.height - height - 4 : 4
                            text: root.shownEval !== undefined ? Chess.scoreText(root.shownEval).replace("+", "") : "…"
                            font.pixelSize: 9; font.weight: Font.Bold
                            color: whiteAhead ? "#1d2834" : "#e8edf2"
                        }
                        MouseArea {
                            id: barTip
                            anchors.fill: parent; hoverEnabled: true
                            PlasmaComponents.ToolTip {
                                visible: barTip.containsMouse
                                text: root.shownEval === undefined ? "Working it out…"
                                    : Chess.scoreText(root.shownEval) === "0.0" ? "Who's ahead: nobody, it's even"
                                    : Math.abs(root.shownEval) >= Chess.MATE ? "Game over"
                                    : "Who's ahead: " + Chess.scoreText(root.shownEval) + (root.shownEval > 0 ? " for White" : " for Black")
                            }
                        }
                    }

                    Rectangle {
                        id: frame
                        width: frameArea.size; height: frameArea.size
                        x: frameArea.barSpace + (frameArea.width - frameArea.barSpace - width) / 2; y: (frameArea.height - height) / 2
                        radius: 22; border.width: 2; border.color: "#0f5f8a"
                        gradient: Gradient {                              // a glossy aqua bezel
                            GradientStop { position: 0; color: "#f2fdff" }
                            GradientStop { position: 0.45; color: "#8fdcf2" }
                            GradientStop { position: 0.55; color: "#3aa7d4" }
                            GradientStop { position: 1; color: "#1b77a6" }
                        }
                        Rectangle {                                       // its gleam
                            x: 8; y: 5; width: parent.width - 16; height: parent.height * 0.4; radius: 18
                            gradient: Gradient {
                                GradientStop { position: 0; color: "#70ffffff" }
                                GradientStop { position: 1; color: "#00ffffff" }
                            }
                        }
                        Item {
                            id: board
                            anchors.fill: parent; anchors.margins: 22
                            readonly property real unit: width / 8
                            property real shakeX: 0
                            function sqAt(i) { return root.flipped ? 63 - i : i }           // display index -> square
                            function posOf(sq) { var i = root.flipped ? 63 - sq : sq; return Qt.point((i % 8) * unit, Math.floor(i / 8) * unit) }
                            function indexAt(px, py) {
                                if (px < 0 || py < 0 || px >= width || py >= height) return -1
                                return sqAt(Math.floor(py / unit) * 8 + Math.floor(px / unit))
                            }

                            // the glass squares, with the last move, the selection and a king in check
                            Grid {
                                anchors.fill: parent; columns: 8
                                Repeater {
                                    model: 64
                                    delegate: Item {
                                        id: square
                                        required property int index
                                        readonly property int sq: board.sqAt(index)
                                        readonly property bool darkSq: ((sq % 8) + Math.floor(sq / 8)) % 2 === 1
                                        width: board.unit; height: board.unit
                                        Rectangle {
                                            anchors.fill: parent
                                            gradient: Gradient {
                                                GradientStop { position: 0; color: square.darkSq ? root.themeColors[2] : root.themeColors[0] }
                                                GradientStop { position: 1; color: square.darkSq ? root.themeColors[3] : root.themeColors[1] }
                                            }
                                        }
                                        Rectangle {   // the shine on top of each glass square
                                            width: parent.width; height: parent.height * 0.42
                                            gradient: Gradient {
                                                GradientStop { position: 0; color: square.darkSq ? "#4dffffff" : "#55ffffff" }
                                                GradientStop { position: 1; color: "#00ffffff" }
                                            }
                                        }
                                        Rectangle {   // red glow under a king in check
                                            visible: root.checkSquare === square.sq; anchors.fill: parent; anchors.margins: parent.width * 0.06; radius: width / 2
                                            gradient: Gradient {
                                                GradientStop { position: 0; color: "#ccff6b5a" }
                                                GradientStop { position: 1; color: "#00ff6b5a" }
                                            }
                                        }
                                        Rectangle {   // the last move (lime), and the selected piece (lime ring)
                                            anchors.fill: parent
                                            readonly property bool isLast: root.shownLast !== null && (square.sq === root.shownLast.from || square.sq === root.shownLast.to)
                                            visible: isLast || square.sq === root.sel
                                            color: square.sq === root.sel ? "#7aa6ff5c" : "#5ca6ff5c"
                                            border.width: square.sq === root.sel ? 3 : 0; border.color: root.lime
                                        }
                                    }
                                }
                            }
                            // a gleam across the top of the board, under the pieces
                            Rectangle {
                                width: parent.width; height: parent.height * 0.44
                                gradient: Gradient {
                                    GradientStop { position: 0; color: "#59ffffff" }
                                    GradientStop { position: 1; color: "#00ffffff" }
                                }
                            }
                            // the pieces, move dots and coordinates
                            Grid {
                                anchors.fill: parent; columns: 8
                                Repeater {
                                    model: 64
                                    delegate: Item {
                                        id: tile
                                        required property int index
                                        readonly property int sq: board.sqAt(index)
                                        readonly property string piece: root.shown ? root.shown.b[sq] : ""
                                        readonly property bool darkSq: ((sq % 8) + Math.floor(sq / 8)) % 2 === 1
                                        readonly property bool lifted: dragger.hoverSq === sq && piece !== "" && root.canMove()
                                                                       && Chess.colorOf(piece) === root.cur.turn && !dragger.pressed
                                        width: board.unit; height: board.unit
                                        Image {
                                            anchors.centerIn: parent
                                            anchors.horizontalCenterOffset: root.checkSquare === tile.sq ? board.shakeX : 0
                                            anchors.verticalCenterOffset: tile.lifted ? -board.unit * 0.04 : 0
                                            width: parent.width * 0.92; height: width
                                            scale: tile.lifted ? 1.07 : 1
                                            Behavior on scale { NumberAnimation { duration: 120 } }
                                            Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: 120 } }
                                            source: tile.piece ? root.pieceUrl(tile.piece) : ""
                                            sourceSize.width: width * 2; sourceSize.height: height * 2
                                            visible: tile.piece !== "" && !(dragger.dragging && dragger.from === tile.sq)
                                                     && !(slider.running && root.slide !== null && root.slide.to === tile.sq)
                                        }
                                        // where the selected piece can go: a glass bubble, or a lime ring around a capture
                                        Rectangle {
                                            visible: root.targets.indexOf(tile.sq) >= 0 && tile.piece === ""
                                            anchors.centerIn: parent; width: parent.width * 0.3; height: width; radius: width / 2
                                            border.width: 1; border.color: "#b0ffffff"
                                            gradient: Gradient {
                                                GradientStop { position: 0; color: "#ffffff" }
                                                GradientStop { position: 0.4; color: "#c8f6ff" }
                                                GradientStop { position: 1; color: "#d92aa6d6" }
                                            }
                                            Rectangle {   // the bubble's glint
                                                x: parent.width * 0.22; y: parent.height * 0.14; width: parent.width * 0.32; height: parent.height * 0.22
                                                radius: height / 2; color: "#ddffffff"; rotation: -25
                                            }
                                        }
                                        Rectangle {
                                            visible: root.targets.indexOf(tile.sq) >= 0 && tile.piece !== ""
                                            anchors.centerIn: parent; width: parent.width * 0.94; height: width; radius: width / 2
                                            color: "transparent"; border.width: 5; border.color: "#cc6fe03a"
                                        }
                                        PlasmaComponents.Label {
                                            visible: tile.index % 8 === 0
                                            x: 3; y: 1; text: String(8 - Math.floor(tile.sq / 8)); font.pixelSize: 11
                                            color: tile.darkSq ? root.themeColors[0] : root.themeColors[3]
                                        }
                                        PlasmaComponents.Label {
                                            visible: tile.index >= 56
                                            anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.rightMargin: 4
                                            text: "abcdefgh"[tile.sq % 8]; font.pixelSize: 11
                                            color: tile.darkSq ? root.themeColors[0] : root.themeColors[3]
                                        }
                                    }
                                }
                            }

                            // the piece that just moved slides from its old square
                            Image {
                                id: mover
                                visible: slider.running && root.slide !== null
                                width: board.unit * 0.92; height: width; z: 5
                                source: root.slide ? root.pieceUrl(root.slide.piece) : ""
                                sourceSize.width: width * 2; sourceSize.height: height * 2
                            }
                            ParallelAnimation {
                                id: slider
                                NumberAnimation { id: slideX; target: mover; property: "x"; duration: 170; easing.type: Easing.OutCubic }
                                NumberAnimation { id: slideY; target: mover; property: "y"; duration: 170; easing.type: Easing.OutCubic }
                            }
                            // a captured piece shrinks and fades where it stood
                            Image {
                                id: fader
                                visible: fadeAnim.running
                                width: board.unit * 0.92; height: width; z: 4
                                source: root.fadeInfo ? root.pieceUrl(root.fadeInfo.piece) : ""
                                sourceSize.width: width * 2; sourceSize.height: height * 2
                            }
                            ParallelAnimation {
                                id: fadeAnim
                                NumberAnimation { target: fader; property: "opacity"; from: 1; to: 0; duration: 320; easing.type: Easing.InQuad }
                                NumberAnimation { target: fader; property: "scale"; from: 1; to: 0.55; duration: 320; easing.type: Easing.InQuad }
                                NumberAnimation { target: fader; property: "rotation"; from: 0; to: -12; duration: 320 }
                            }
                            // the king in check shakes
                            SequentialAnimation {
                                id: shaker
                                PauseAnimation { id: shakeWait; duration: 0 }
                                NumberAnimation { target: board; property: "shakeX"; to: -board.unit * 0.07; duration: 70 }
                                NumberAnimation { target: board; property: "shakeX"; to: board.unit * 0.07; duration: 80 }
                                NumberAnimation { target: board; property: "shakeX"; to: -board.unit * 0.05; duration: 80 }
                                NumberAnimation { target: board; property: "shakeX"; to: board.unit * 0.05; duration: 80 }
                                NumberAnimation { target: board; property: "shakeX"; to: 0; duration: 90 }
                            }
                            Connections {
                                target: root
                                function onSlideSeqChanged() {
                                    if (!root.slide) return
                                    var a = board.posOf(root.slide.from), b = board.posOf(root.slide.to), off = board.unit * 0.04
                                    slider.stop()
                                    slideX.from = a.x + off; slideX.to = b.x + off
                                    slideY.from = a.y + off; slideY.to = b.y + off
                                    slider.start()
                                }
                                function onFadeSeqChanged() {
                                    if (!root.fadeInfo) return
                                    var p = board.posOf(root.fadeInfo.sq), off = board.unit * 0.04
                                    fadeAnim.stop()
                                    fader.x = p.x + off; fader.y = p.y + off
                                    fadeAnim.start()
                                }
                                function onShakeSeqChanged() {
                                    shaker.stop(); board.shakeX = 0
                                    shakeWait.duration = slider.running ? 170 : 0
                                    shaker.start()
                                }
                                function onHintMoveChanged() { arrow.requestPaint() }
                                function onFlippedChanged() { arrow.requestPaint() }
                                function onViewIndexChanged() { arrow.requestPaint() }
                            }

                            // Hint draws an arrow from the piece to its square
                            Canvas {
                                id: arrow
                                anchors.fill: parent; z: 8
                                opacity: root.hintMove !== null && root.viewIndex < 0 ? 1 : 0
                                Behavior on opacity { NumberAnimation { duration: 300 } }
                                onWidthChanged: requestPaint()
                                onPaint: {
                                    var c = getContext("2d")
                                    c.reset()
                                    var h = root.hintMove
                                    if (!h) return
                                    var u = board.unit
                                    var a = board.posOf(h.from), b = board.posOf(h.to)
                                    var x1 = a.x + u / 2, y1 = a.y + u / 2, x2 = b.x + u / 2, y2 = b.y + u / 2
                                    var ang = Math.atan2(y2 - y1, x2 - x1), len = Math.sqrt((x2 - x1) * (x2 - x1) + (y2 - y1) * (y2 - y1))
                                    var head = u * 0.36, ex = x1 + Math.cos(ang) * (len - head * 0.9), ey = y1 + Math.sin(ang) * (len - head * 0.9)
                                    c.globalAlpha = 0.55; c.fillStyle = root.hintColor
                                    c.beginPath(); c.arc(x1, y1, u * 0.18, 0, Math.PI * 2); c.fill()
                                    c.globalAlpha = 0.9; c.strokeStyle = root.hintColor; c.lineWidth = u * 0.2; c.lineCap = "round"
                                    c.shadowColor = root.hintColor; c.shadowBlur = 12
                                    c.beginPath(); c.moveTo(x1, y1); c.lineTo(ex, ey); c.stroke()
                                    c.beginPath()
                                    c.moveTo(x2 - Math.cos(ang) * u * 0.08, y2 - Math.sin(ang) * u * 0.08)
                                    c.lineTo(x2 - Math.cos(ang - 0.5) * head * 1.2, y2 - Math.sin(ang - 0.5) * head * 1.2)
                                    c.lineTo(x2 - Math.cos(ang + 0.5) * head * 1.2, y2 - Math.sin(ang + 0.5) * head * 1.2)
                                    c.closePath(); c.fill()
                                }
                            }

                            // the piece being dragged follows the pointer
                            Image {
                                id: ghost
                                visible: dragger.dragging
                                width: board.unit * 1.05; height: width; z: 10
                                x: dragger.mouseX - width / 2; y: dragger.mouseY - height * 0.55
                                source: dragger.from >= 0 && root.cur && root.cur.b[dragger.from] ? root.pieceUrl(root.cur.b[dragger.from]) : ""
                                sourceSize.width: width * 2; sourceSize.height: height * 2
                            }

                            // click a piece then a square, or drag it there
                            MouseArea {
                                id: dragger
                                anchors.fill: parent; z: 20; hoverEnabled: true
                                property int from: -1
                                property bool dragging: false
                                property real startX: 0
                                property real startY: 0
                                readonly property int hoverSq: containsMouse ? board.indexAt(mouseX, mouseY) : -1
                                onPressed: (e) => {
                                    win.forceActiveFocus()
                                    from = -1; dragging = false
                                    if (root.viewIndex >= 0) { root.goTo(root.positions.length - 1); return }   // looking back: return to the game
                                    if (!root.canMove()) return
                                    var sq = board.indexAt(e.x, e.y)
                                    if (sq < 0) return
                                    if (root.sel >= 0 && root.targets.indexOf(sq) >= 0) { root.tryMove(root.sel, sq); return }
                                    if (root.cur.b[sq] && Chess.colorOf(root.cur.b[sq]) === root.cur.turn) {
                                        root.select(sq); from = sq; startX = e.x; startY = e.y
                                    } else root.select(-1)
                                }
                                onPositionChanged: (e) => {
                                    if (from < 0 || !pressed) return
                                    if (!dragging && Math.abs(e.x - startX) + Math.abs(e.y - startY) > 6) dragging = true
                                }
                                onReleased: (e) => {
                                    if (dragging) {
                                        var to = board.indexAt(e.x, e.y)
                                        dragging = false
                                        if (to >= 0 && to !== from && root.targets.indexOf(to) >= 0) root.tryMove(from, to)
                                    }
                                    from = -1
                                }
                                onCanceled: { dragging = false; from = -1 }
                            }

                            // the coach's badge on the square your move landed on
                            Rectangle {
                                id: tagBadge
                                readonly property var mv: root.shownIndex > 0 ? root.moves[root.shownIndex - 1] : null
                                readonly property point at: mv ? board.posOf(mv.to) : Qt.point(0, 0)
                                visible: root.shownTag !== "" && mv !== null; z: 22
                                x: at.x + board.unit - width - board.unit * 0.03; y: at.y + board.unit * 0.03
                                width: badgeText.implicitWidth + 12; height: 17; radius: 8.5
                                border.width: 1; border.color: "#b0ffffff"
                                gradient: Gradient {
                                    GradientStop { position: 0; color: root.shownTag ? root.tagInfo[root.shownTag][3] : "transparent" }
                                    GradientStop { position: 1; color: root.shownTag ? root.tagInfo[root.shownTag][2] : "transparent" }
                                }
                                onVisibleChanged: if (visible) badgePop.restart()
                                Connections { target: root; function onShownTagChanged() { if (root.shownTag) badgePop.restart() } }
                                NumberAnimation { id: badgePop; target: tagBadge; property: "scale"; from: 0; to: 1; duration: 350; easing.type: Easing.OutBack }
                                PlasmaComponents.Label {
                                    id: badgeText; anchors.centerIn: parent
                                    text: root.shownTag ? root.tagInfo[root.shownTag][0] + (board.unit > 60 ? " " + root.tagInfo[root.shownTag][1] : "") : ""
                                    color: "white"; font.pixelSize: 10; font.weight: Font.Bold
                                }
                                MouseArea {
                                    id: badgeTip; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton
                                    PlasmaComponents.ToolTip { visible: badgeTip.containsMouse && root.shownTag !== ""; text: root.shownTag ? root.tagTitle(root.shownIndex - 1, root.shownTag) : "" }
                                }
                            }

                            // looking back: say where we are, and offer the way back
                            MouseArea {
                                id: backLive
                                visible: root.viewIndex >= 0; z: 25
                                anchors.horizontalCenter: parent.horizontalCenter; y: 8
                                width: backText.implicitWidth + 28; height: 30
                                hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                Accessible.role: Accessible.Button; Accessible.name: root.reviewText
                                onClicked: root.goTo(root.positions.length - 1)
                                Rectangle {
                                    anchors.fill: parent; radius: height / 2; border.width: 1; border.color: "#ffe2a8"
                                    gradient: Gradient {
                                        GradientStop { position: 0; color: "#ffe2a8" }
                                        GradientStop { position: 0.5; color: root.hintColor }
                                        GradientStop { position: 0.51; color: "#d9902c" }
                                        GradientStop { position: 1; color: "#f0a840" }
                                    }
                                }
                                PlasmaComponents.Label { id: backText; anchors.centerIn: parent; text: root.reviewText; color: "#03202c"; font.weight: Font.DemiBold }
                            }
                        }

                        // promotion choice and the game-over card
                        Rectangle {
                            anchors.fill: board; z: 30
                            visible: root.promo !== null || (root.outcome.over && root.showResult && root.viewIndex < 0)
                            color: "#aa0a0e13"
                            onVisibleChanged: if (visible) popIn.restart()
                            MouseArea { anchors.fill: parent }             // keeps clicks off the board
                            Glass {
                                id: card
                                anchors.centerIn: parent
                                width: Math.min(parent.width - 30, cardCol.implicitWidth + 48); height: cardCol.implicitHeight + 40
                                NumberAnimation { id: popIn; target: card; property: "scale"; from: 0.7; to: 1; duration: 350; easing.type: Easing.OutBack }
                                ColumnLayout {
                                    id: cardCol
                                    anchors.centerIn: parent; spacing: 10
                                    // the winner's king (both kings for a draw), glowing
                                    Item {
                                        visible: root.promo === null
                                        Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: 100; Layout.preferredHeight: 96
                                        Rectangle {
                                            anchors.centerIn: parent; width: 92; height: 92; radius: 46
                                            color: root.outcome.reason === "checkmate" ? "#443fc8ff" : "#22ffffff"
                                            SequentialAnimation on opacity {
                                                running: parent.visible; loops: Animation.Infinite
                                                NumberAnimation { to: 0.45; duration: 1000; easing.type: Easing.InOutSine }
                                                NumberAnimation { to: 1; duration: 1000; easing.type: Easing.InOutSine }
                                            }
                                        }
                                        Image {
                                            visible: root.outcome.reason === "checkmate"; anchors.centerIn: parent; width: 80; height: 80
                                            source: root.pieceUrl(root.outcome.result === "1-0" ? "K" : "k"); sourceSize.width: 160; sourceSize.height: 160
                                        }
                                        Row {
                                            visible: root.outcome.reason !== "checkmate"; anchors.centerIn: parent; spacing: -10
                                            Image { width: 56; height: 56; source: root.pieceUrl("K"); sourceSize.width: 112; sourceSize.height: 112 }
                                            Image { width: 56; height: 56; source: root.pieceUrl("k"); sourceSize.width: 112; sourceSize.height: 112 }
                                        }
                                    }
                                    PlasmaComponents.Label {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: root.promo ? "Promote to…" : root.resultTitle
                                        color: root.text1; font.pixelSize: 28; font.family: "Varela Round"
                                    }
                                    PlasmaComponents.Label {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: root.promo ? "Pick the piece your pawn becomes"
                                            : (root.reasons[root.outcome.reason] || "") + " after " + Math.ceil(root.sans.length / 2)
                                              + (Math.ceil(root.sans.length / 2) === 1 ? " move." : " moves.")
                                        color: root.text2
                                    }
                                    Row {
                                        visible: root.promo === null
                                        Layout.alignment: Qt.AlignHCenter; spacing: 22
                                        Repeater {
                                            model: [[Math.ceil(root.sans.length / 2), "moves"], [root.captured.byW.length, "taken by White"], [root.captured.byB.length, "taken by Black"]]
                                            delegate: Column {
                                                required property var modelData
                                                PlasmaComponents.Label { anchors.horizontalCenter: parent.horizontalCenter; text: String(modelData[0]); color: root.text1; font.pixelSize: 18 }
                                                PlasmaComponents.Label { anchors.horizontalCenter: parent.horizontalCenter; text: modelData[1]; color: root.text2; font.pixelSize: 12 }
                                            }
                                        }
                                    }
                                    Row {
                                        visible: root.promo !== null
                                        Layout.alignment: Qt.AlignHCenter; spacing: 8
                                        Repeater {
                                            model: ["q", "r", "b", "n"]
                                            delegate: MouseArea {
                                                id: pb
                                                required property string modelData
                                                readonly property string piece: root.cur && root.cur.turn === "w" ? modelData.toUpperCase() : modelData
                                                width: 68; height: 68; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                Accessible.role: Accessible.Button
                                                Accessible.name: ({ q: "Queen", r: "Rook", b: "Bishop", n: "Knight" })[modelData]
                                                onClicked: root.choosePromotion(piece)
                                                Rectangle {
                                                    anchors.fill: parent; radius: 12
                                                    border.width: pb.containsMouse ? 3 : 1; border.color: pb.containsMouse ? root.lime : "#9fe6ff"
                                                    gradient: Gradient {
                                                        GradientStop { position: 0; color: "#ffffff" }
                                                        GradientStop { position: 0.45; color: "#f6feff" }
                                                        GradientStop { position: 1; color: "#bfe9f8" }
                                                    }
                                                }
                                                Image {
                                                    anchors.fill: parent; anchors.margins: 4
                                                    source: root.pieceUrl(pb.piece); sourceSize.width: 120; sourceSize.height: 120
                                                }
                                            }
                                        }
                                    }
                                    Row {
                                        visible: root.promo === null
                                        Layout.alignment: Qt.AlignHCenter; spacing: 8
                                        Pill { label: "New game"; on: true; onClicked: root.newGame() }
                                        Pill { label: "Replay the game"; onClicked: { root.showResult = false; root.goTo(0) } }
                                        Pill { label: "Look at the board"; onClicked: root.showResult = false }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ----- the side panel -----
            ColumnLayout {
                Layout.preferredWidth: 340; Layout.maximumWidth: 340; Layout.fillHeight: true; spacing: 10

                Glass {
                    Layout.fillWidth: true; Layout.preferredHeight: statusCol.implicitHeight + 24
                    ColumnLayout {
                        id: statusCol
                        anchors.fill: parent; anchors.margins: 12; spacing: 2
                        RowLayout {
                            spacing: 8
                            Kirigami.Icon { source: "org.veil.chess"; Layout.preferredWidth: 28; Layout.preferredHeight: 28 }
                            Rectangle {
                                visible: root.thinking; width: 10; height: 10; radius: 5; color: root.glow
                                SequentialAnimation on opacity {
                                    running: root.thinking; loops: Animation.Infinite
                                    NumberAnimation { to: 0.25; duration: 500 }
                                    NumberAnimation { to: 1; duration: 500 }
                                }
                            }
                            PlasmaComponents.Label { text: root.statusLine; color: root.text1; font.pixelSize: 18; Layout.fillWidth: true; wrapMode: Text.Wrap }
                        }
                        PlasmaComponents.Label {
                            visible: text !== ""; text: root.statusSub; color: root.text2; Layout.fillWidth: true; wrapMode: Text.Wrap
                        }
                        Flow {
                            visible: root.coach; Layout.fillWidth: true; Layout.topMargin: 4; spacing: 5
                            PlasmaComponents.Label { text: "Coach is on (Easy):"; color: root.text2; font.pixelSize: 12; height: 18; verticalAlignment: Text.AlignVCenter }
                            Repeater {
                                model: ["blunder", "mistake", "miss"]
                                delegate: Row {
                                    required property string modelData
                                    spacing: 3
                                    Rectangle {
                                        width: chip.implicitWidth + 12; height: 17; radius: 8.5
                                        gradient: Gradient {
                                            GradientStop { position: 0; color: root.tagInfo[modelData][3] }
                                            GradientStop { position: 1; color: root.tagInfo[modelData][2] }
                                        }
                                        PlasmaComponents.Label { id: chip; anchors.centerIn: parent; text: root.tagInfo[modelData][0] + " " + root.tagInfo[modelData][1]; color: "white"; font.pixelSize: 11; font.weight: Font.Bold }
                                    }
                                    PlasmaComponents.Label {
                                        visible: root.tagCounts[modelData] > 0; text: "×" + root.tagCounts[modelData]
                                        color: root.text2; font.pixelSize: 12; height: 17; verticalAlignment: Text.AlignVCenter
                                    }
                                }
                            }
                        }
                    }
                }

                Glass {
                    Layout.fillWidth: true; Layout.preferredHeight: optCol.implicitHeight + 24
                    ColumnLayout {
                        id: optCol
                        anchors.fill: parent; anchors.margins: 12; spacing: 8
                        PlasmaComponents.Label { text: "Opponent"; color: root.text2; font.weight: Font.DemiBold }
                        Flow {
                            Layout.fillWidth: true; spacing: 6
                            Pill { label: "Computer"; on: root.mode === "computer"; onClicked: { if (root.mode !== "computer") { root.mode = "computer"; root.newGame() } } }
                            Pill { label: "A friend (same screen)"; on: root.mode === "friend"; onClicked: { if (root.mode !== "friend") { root.mode = "friend"; root.newGame() } } }
                        }
                        Flow {
                            visible: root.mode === "computer"; Layout.fillWidth: true; spacing: 6
                            Pill { label: "Easy"; on: root.level === "easy"; onClicked: { root.level = "easy"; saver.restart(); root.wantEval() } }
                            Pill { label: "Medium"; on: root.level === "medium"; onClicked: { root.level = "medium"; saver.restart() } }
                            Pill { label: "Hard"; on: root.level === "hard"; onClicked: { root.level = "hard"; saver.restart() } }
                        }
                        Flow {
                            visible: root.mode === "computer"; Layout.fillWidth: true; spacing: 6
                            PlasmaComponents.Label { text: "You play"; color: root.text2; height: 30; verticalAlignment: Text.AlignVCenter; rightPadding: 4 }
                            Pill { label: "White"; on: root.human === "w"; onClicked: { if (root.human !== "w") { root.human = "w"; root.newGame() } } }
                            Pill { label: "Black"; on: root.human === "b"; onClicked: { if (root.human !== "b") { root.human = "b"; root.newGame() } } }
                        }
                    }
                }

                Glass {
                    Layout.fillWidth: true; Layout.preferredHeight: btnCol.implicitHeight + 24
                    ColumnLayout {
                        id: btnCol
                        anchors.fill: parent; anchors.margins: 12; spacing: 8
                        Flow {
                            Layout.fillWidth: true; spacing: 6
                            Pill { label: "New game"; onClicked: root.newGame() }
                            Pill { label: "↶ Undo"; enabled: root.positions.length > 1; onClicked: root.undo() }
                            Pill { label: "Hint"; enabled: root.canMove(); onClicked: root.ask(true) }
                            Pill { label: "⇅ Flip"; onClicked: { root.flipped = !root.flipped; saver.restart() } }
                        }
                        Flow {
                            Layout.fillWidth: true; spacing: 6
                            Pill { label: root.sound ? "🔊 Sound" : "🔇 Sound off"; on: root.sound; onClicked: { root.sound = !root.sound; saver.restart(); root.sfx("move") } }
                            Pill { label: "Advantage bar"; on: root.showEval; onClicked: { root.showEval = !root.showEval; saver.restart(); root.wantEval() } }
                        }
                        PlasmaComponents.Label { text: "Board"; color: root.text2; font.weight: Font.DemiBold }
                        Flow {
                            Layout.fillWidth: true; spacing: 6
                            Repeater {
                                model: [["aero", "Aero"], ["grass", "Grass"], ["midnight", "Midnight"], ["coral", "Coral"]]
                                delegate: Pill {
                                    required property var modelData
                                    label: modelData[1]; on: root.boardTheme === modelData[0]
                                    swatch: [root.themes[modelData[0]][1], root.themes[modelData[0]][3]]
                                    onClicked: { root.boardTheme = modelData[0]; saver.restart() }
                                }
                            }
                        }
                    }
                }

                Glass {
                    Layout.fillWidth: true; Layout.preferredHeight: capCol.implicitHeight + 24
                    ColumnLayout {
                        id: capCol
                        anchors.fill: parent; anchors.margins: 12; spacing: 4
                        PlasmaComponents.Label { text: "Captured"; color: root.text2; font.weight: Font.DemiBold }
                        PieceRow { who: "White"; list: root.captured.byW; plus: root.captured.wPlus }
                        PieceRow { who: "Black"; list: root.captured.byB; plus: root.captured.bPlus }
                    }
                }

                Glass {
                    Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 150
                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 12; spacing: 6
                        PlasmaComponents.Label { text: "Moves"; color: root.text2; font.weight: Font.DemiBold }
                        ListView {
                            id: moveList
                            Layout.fillWidth: true; Layout.fillHeight: true; clip: true
                            model: Math.ceil(root.sans.length / 2)
                            readonly property int curRow: Math.floor((root.shownIndex - 1) / 2)
                            onCurRowChanged: if (curRow >= 0) positionViewAtIndex(curRow, ListView.Contain)
                            onCountChanged: if (root.viewIndex < 0) positionViewAtEnd()
                            delegate: RowLayout {
                                id: mrow
                                required property int index
                                width: moveList.width; spacing: 6
                                PlasmaComponents.Label { text: (mrow.index + 1) + "."; color: "#6b7c8f"; Layout.preferredWidth: 34; horizontalAlignment: Text.AlignRight }
                                Repeater {
                                    model: 2
                                    delegate: MouseArea {
                                        id: mv
                                        required property int index
                                        readonly property int ply: mrow.index * 2 + index
                                        readonly property bool exists: ply < root.sans.length
                                        Layout.fillWidth: true; Layout.preferredHeight: 24
                                        enabled: exists; hoverEnabled: true; cursorShape: exists ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        Accessible.role: Accessible.Button; Accessible.name: exists ? "Look at " + root.sans[ply] : ""
                                        onClicked: { root.goTo(ply + 1); win.forceActiveFocus() }
                                        Rectangle {
                                            anchors.fill: parent; radius: 5
                                            color: mv.ply === root.shownIndex - 1 ? "#403fc8ff" : (mv.containsMouse && mv.exists ? "#14ffffff" : "transparent")
                                        }
                                        readonly property string tag: exists ? root.tagFor(ply) : ""
                                        Row {
                                            anchors.verticalCenter: parent.verticalCenter; x: 6; spacing: 5
                                            PlasmaComponents.Label { text: mv.exists ? root.sans[mv.ply] : ""; color: root.text1 }
                                            Rectangle {
                                                visible: mv.tag !== ""; anchors.verticalCenter: parent.verticalCenter
                                                width: tagSym.implicitWidth + 12; height: 17; radius: 8.5
                                                gradient: Gradient {
                                                    GradientStop { position: 0; color: mv.tag ? root.tagInfo[mv.tag][3] : "transparent" }
                                                    GradientStop { position: 1; color: mv.tag ? root.tagInfo[mv.tag][2] : "transparent" }
                                                }
                                                PlasmaComponents.Label { id: tagSym; anchors.centerIn: parent; text: mv.tag ? root.tagInfo[mv.tag][0] : ""; color: "white"; font.pixelSize: 11; font.weight: Font.Bold }
                                            }
                                        }
                                        PlasmaComponents.ToolTip { visible: mv.containsMouse && mv.tag !== ""; text: mv.tag ? root.tagTitle(mv.ply, mv.tag) : "" }
                                    }
                                }
                            }
                            PlasmaComponents.Label {
                                visible: root.sans.length === 0; text: "No moves yet"; color: "#6b7c8f"
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 6
                            NavButton { label: "⏮"; Accessible.name: "Start of the game"; enabled: root.shownIndex > 0; onClicked: root.goTo(0) }
                            NavButton { label: "◀"; Accessible.name: "Previous move"; enabled: root.shownIndex > 0; onClicked: root.goTo(root.shownIndex - 1) }
                            NavButton { label: "▶"; Accessible.name: "Next move"; enabled: root.shownIndex < root.positions.length - 1; onClicked: root.goTo(root.shownIndex + 1) }
                            NavButton { label: "⏭"; Accessible.name: "Latest move"; enabled: root.shownIndex < root.positions.length - 1; onClicked: root.goTo(root.positions.length - 1) }
                        }
                    }
                }
            }
        }
    }
}
