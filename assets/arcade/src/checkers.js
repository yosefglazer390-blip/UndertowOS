// Checkers: move diagonally, jump to capture (you must when you can), reach the far side
// to crown a king. Against the computer or a friend.
GAMES.push({
    info: {
        name: "Checkers", kind: "Board game",
        icon: function (c, x, y, s) {
            var u = s * 0.22;
            for (var r = 0; r < 4; r++) for (var k = 0; k < 4; k++) { c.fillStyle = (r + k) % 2 ? "#1d4f75" : "#d8e6ee"; c.fillRect(x - 2 * u + k * u, y - 2 * u + r * u, u, u) }
            ckPiece(c, x - u * 0.5, y - u * 1.5, u * 0.4, 1, false);
            ckPiece(c, x + u * 0.5, y + u * 0.5, u * 0.4, 2, true);
            ckPiece(c, x - u * 1.5, y + u * 1.5, u * 0.4, 2, false);
        }
    },
    make: function (app) { return new Checkers(app) }
});

var CK_COL = ["", "#ff6f6f", "#e8edf2"];
function ckPiece(c, x, y, r, side, king) {
    c.save(); c.translate(x, y + r * 0.12); c.scale(1, 0.92);
    circle(c, 0, r * 0.18, r); c.fillStyle = side === 1 ? "#7a1f2a" : "#7f8a94"; c.fill();
    c.restore();
    gelBall(c, x, y, r, CK_COL[side]);
    circle(c, x, y, r * 0.66); c.lineWidth = Math.max(1, r * 0.08); c.strokeStyle = side === 1 ? "rgba(120,20,30,0.5)" : "rgba(80,90,100,0.45)"; c.stroke();
    if (king) text(c, "♛", x, y + 1, r * 1.0, "#ffcf3a");
}

function Checkers(app) {
    this.app = app; this.host = app.host;
    this.mode = this.host.load("ck.mode", "cpu"); this.level = this.host.load("ck.level", 1);
    this.tally = [0, 0, 0];
    this.start();
}
// board: 64 cells; 0 empty, 1 red (you, moving up), 2 white (moving down); +2 for kings → 3 red king, 4 white king
Checkers.prototype.start = function () {
    this.b = [];
    for (var i = 0; i < 64; i++) { var r = Math.floor(i / 8), c = i % 8, dark = (r + c) % 2 === 1; this.b.push(dark && r < 3 ? 2 : dark && r > 4 ? 1 : 0) }
    this.turn = 1; this.sel = -1; this.chain = -1; this.done = false; this.winner = 0; this.thinking = false; this.anim = null; this.last = null;
    this.legal = this.moves(this.b, 1);
};
function ckSide(v) { return v === 0 ? 0 : (v % 2 === 1 ? 1 : 2) }
function ckKing(v) { return v > 2 }
// all legal moves for `side`: [{from, path:[cells], caps:[cells]}]; captures are compulsory
Checkers.prototype.moves = function (b, side, onlyFrom) {
    var jumps = [], steps = [], self = this;
    for (var i = 0; i < 64; i++) {
        if (ckSide(b[i]) !== side) continue;
        if (onlyFrom !== undefined && onlyFrom >= 0 && i !== onlyFrom) continue;
        this.jumpsFrom(b, i, b[i], [], [], jumps);
        var dirs = ckKing(b[i]) ? [-1, 1] : [side === 1 ? -1 : 1];
        for (var d = 0; d < dirs.length; d++) for (var dc = -1; dc <= 1; dc += 2) {
            var r = Math.floor(i / 8) + dirs[d], c = i % 8 + dc;
            if (r >= 0 && r < 8 && c >= 0 && c < 8 && !b[r * 8 + c]) steps.push({ from: i, path: [r * 8 + c], caps: [] });
        }
    }
    return jumps.length ? jumps : (onlyFrom !== undefined && onlyFrom >= 0 ? [] : steps);
};
Checkers.prototype.jumpsFrom = function (b, at, piece, path, caps, out) {
    var side = ckSide(piece), found = false, dirs = ckKing(piece) ? [-1, 1] : [side === 1 ? -1 : 1];
    for (var d = 0; d < dirs.length; d++) for (var dc = -1; dc <= 1; dc += 2) {
        var r = Math.floor(at / 8), c = at % 8, mr = r + dirs[d], mc = c + dc, lr = r + 2 * dirs[d], lc = c + 2 * dc;
        if (lr < 0 || lr > 7 || lc < 0 || lc > 7) continue;
        var mid = mr * 8 + mc, land = lr * 8 + lc;
        if (ckSide(b[mid]) !== 3 - side || b[land] || caps.indexOf(mid) >= 0) continue;
        found = true;
        var crowned = !ckKing(piece) && ((side === 1 && lr === 0) || (side === 2 && lr === 7));
        var nb = b.slice(); nb[at] = 0; nb[land] = piece;
        if (crowned) out.push({ from: path.length ? path[0].from : at, path: path.map(function (p) { return p.to }).concat([land]), caps: caps.concat([mid]) });
        else this.jumpsFrom(nb, land, piece, path.concat([{ from: path.length ? path[0].from : at, to: land }]), caps.concat([mid]), out);
    }
    if (!found && path.length) out.push({ from: path[0].from, path: path.map(function (p) { return p.to }), caps: caps });
};
Checkers.prototype.apply = function (b, m) {
    var nb = b.slice(), piece = nb[m.from]; nb[m.from] = 0;
    for (var i = 0; i < m.caps.length; i++) nb[m.caps[i]] = 0;
    var to = m.path[m.path.length - 1], r = Math.floor(to / 8);
    if (!ckKing(piece) && ((ckSide(piece) === 1 && r === 0) || (ckSide(piece) === 2 && r === 7))) piece += 2;
    nb[to] = piece; return nb;
};
// ---- the computer ----
Checkers.prototype.evaluate = function (b) {
    var s = 0;
    for (var i = 0; i < 64; i++) {
        var v = b[i]; if (!v) continue;
        var val = ckKing(v) ? 3 : 1, r = Math.floor(i / 8);
        if (!ckKing(v)) val += (ckSide(v) === 2 ? r : 7 - r) * 0.06;
        s += ckSide(v) === 2 ? val : -val;
    }
    return s;
};
Checkers.prototype.search = function (b, depth, alpha, beta, side) {
    var ms = this.moves(b, side);
    if (!ms.length) return side === 2 ? -1000 - depth : 1000 + depth;
    if (depth === 0) return this.evaluate(b);
    if (side === 2) { var best = -Infinity; for (var i = 0; i < ms.length; i++) { best = Math.max(best, this.search(this.apply(b, ms[i]), depth - 1, alpha, beta, 1)); alpha = Math.max(alpha, best); if (alpha >= beta) break } return best }
    var worst = Infinity; for (i = 0; i < ms.length; i++) { worst = Math.min(worst, this.search(this.apply(b, ms[i]), depth - 1, alpha, beta, 2)); beta = Math.min(beta, worst); if (alpha >= beta) break } return worst;
};
Checkers.prototype.cpuMove = function () {
    var ms = this.moves(this.b, 2); if (!ms.length) return null;
    var depth = [2, 4, 6][this.level], best = null, bv = -Infinity;
    shuffle(ms);
    for (var i = 0; i < ms.length; i++) {
        var v = this.search(this.apply(this.b, ms[i]), depth - 1, -Infinity, Infinity, 1) + (this.level === 0 ? Math.random() * 1.5 : 0);
        if (v > bv) { bv = v; best = ms[i] }
    }
    return best;
};
Checkers.prototype.play = function (m) {
    var piece = this.b[m.from];
    this.anim = { m: m, piece: piece, t: 0 };
    this.host.sound(m.caps.length ? "pop" : "move");
};
Checkers.prototype.finishMove = function () {
    var m = this.anim.m; this.anim = null;
    this.b = this.apply(this.b, m); this.last = m;
    this.turn = 3 - this.turn; this.sel = -1;
    this.legal = this.moves(this.b, this.turn);
    if (!this.legal.length) {
        this.done = true; this.winner = 3 - this.turn; this.tally[this.winner]++;
        var self = this; this.app.later(0.2, function () { self.host.sound(self.mode === "cpu" && self.winner === 2 ? "lose" : "win") });
        return;
    }
    if (this.mode === "cpu" && this.turn === 2) {
        var self2 = this; this.thinking = true;
        this.app.later(0.35, function () { var mv = self2.cpuMove(); self2.thinking = false; if (mv) self2.play(mv) });
    }
};
Checkers.prototype.geom = function () { var cell = 70, size = cell * 8; return { cell: cell, x: (DW - size) / 2 - 100, y: TOP + (DH - TOP - size) / 2, size: size } };
Checkers.prototype.status = function () {
    return this.mode === "cpu" ? "You " + this.tally[1] + "  ·  Computer " + this.tally[2] : "Red " + this.tally[1] + "  ·  White " + this.tally[2];
};
Checkers.prototype.bar = function () {
    var b = [{ id: "cpu", label: "Vs computer", on: this.mode === "cpu" }, { id: "two", label: "2 players", on: this.mode === "two" }];
    if (this.mode === "cpu") b.push({ id: "level", label: ["Easy", "Normal", "Hard"][this.level], w: 80 });
    b.push({ id: "new", label: "New game" }); return b;
};
Checkers.prototype.command = function (id) {
    if (id === "cpu" || id === "two") { if (id !== this.mode) { this.mode = id; this.host.save("ck.mode", id); this.tally = [0, 0, 0]; this.start() } }
    else if (id === "level") { this.level = (this.level + 1) % 3; this.host.save("ck.level", this.level) }
    else if (id === "new") this.start();
};
Checkers.prototype.press = function (x, y) {
    if (this.done || this.anim || this.thinking || (this.mode === "cpu" && this.turn === 2)) return;
    var g = this.geom(), c = Math.floor((x - g.x) / g.cell), r = Math.floor((y - g.y) / g.cell);
    if (c < 0 || c > 7 || r < 0 || r > 7) return;
    var i = r * 8 + c;
    if (ckSide(this.b[i]) === this.turn) {
        if (this.legal.some(function (m) { return m.from === i })) { this.sel = i; this.host.sound("tick") } else this.host.sound("flag");
        return;
    }
    if (this.sel >= 0) {
        var sel = this.sel, opts = this.legal.filter(function (m) { return m.from === sel && m.path[m.path.length - 1] === i });
        if (!opts.length) opts = this.legal.filter(function (m) { return m.from === sel && m.path[0] === i });
        if (opts.length) this.play(opts[0]);
    }
};
Checkers.prototype.tick = function (dt) {
    if (this.anim) { this.anim.t += dt / (0.22 * this.anim.m.path.length); if (this.anim.t >= 1) this.finishMove(); return true }
    return this.thinking;
};
Checkers.prototype.cellXY = function (i) { var g = this.geom(); return { x: g.x + (i % 8) * g.cell + g.cell / 2, y: g.y + Math.floor(i / 8) * g.cell + g.cell / 2 } };
Checkers.prototype.draw = function (c) {
    var g = this.geom(), cs = g.cell, self = this;
    glass(c, g.x - 14, g.y - 14, g.size + 28, g.size + 28, 16);
    for (var i = 0; i < 64; i++) {
        var r = Math.floor(i / 8), col = i % 8, x = g.x + col * cs, y = g.y + r * cs;
        c.fillStyle = (r + col) % 2 ? "#1d4f75" : "#cfe0ea"; c.fillRect(x, y, cs, cs);
        if (this.last && (this.last.from === i || this.last.path[this.last.path.length - 1] === i)) { c.fillStyle = "rgba(255,225,74,0.25)"; c.fillRect(x, y, cs, cs) }
    }
    var mustJump = this.legal.length && this.legal[0].caps.length;
    // pieces that can move (when you have to jump, only those)
    var movable = {}; if (!this.done && !(this.mode === "cpu" && this.turn === 2)) this.legal.forEach(function (m) { movable[m.from] = true });
    var animFrom = this.anim ? this.anim.m.from : -1, animCaps = this.anim ? this.anim.m.caps : [];
    for (i = 0; i < 64; i++) {
        if (!this.b[i] || i === animFrom) continue;
        var p = this.cellXY(i);
        c.save(); if (animCaps.indexOf(i) >= 0) c.globalAlpha = Math.max(0, 1 - this.anim.t * 1.5);
        ckPiece(c, p.x, p.y, cs * 0.36, ckSide(this.b[i]), ckKing(this.b[i]));
        c.restore();
        if (i === this.sel) { circle(c, p.x, p.y, cs * 0.42); c.lineWidth = 4; c.strokeStyle = "#ffe14a"; c.stroke() }
        else if (movable[i] && mustJump) { circle(c, p.x, p.y, cs * 0.42); c.lineWidth = 2; c.strokeStyle = "rgba(255,225,74,0.6)"; c.stroke() }
    }
    if (this.sel >= 0) this.legal.forEach(function (m) {
        if (m.from !== self.sel) return;
        var to = self.cellXY(m.path[m.path.length - 1]); circle(c, to.x, to.y, cs * 0.16); c.fillStyle = "rgba(255,225,74,0.75)"; c.fill();
    });
    if (this.anim) {
        var path = [this.anim.m.from].concat(this.anim.m.path), seg = Math.min(path.length - 2, Math.floor(this.anim.t * (path.length - 1))), lt = this.anim.t * (path.length - 1) - seg;
        var a = this.cellXY(path[seg]), b = this.cellXY(path[seg + 1]), hop = Math.sin(lt * Math.PI) * 14;
        ckPiece(c, lerp(a.x, b.x, ease(lt)), lerp(a.y, b.y, ease(lt)) - hop, cs * 0.36, ckSide(this.anim.piece), ckKing(this.anim.piece));
    }
    // side panel
    var px = g.x + g.size + 40, py = g.y + 20;
    glass(c, px, py, 220, 170, 16);
    var msg = this.done ? (this.mode === "cpu" ? (this.winner === 1 ? "You win!" : "Computer wins") : (this.winner === 1 ? "Red wins!" : "White wins!"))
        : (this.mode === "cpu" ? (this.turn === 1 ? "Your move" : "Thinking…") : (this.turn === 1 ? "Red's move" : "White's move"));
    ckPiece(c, px + 110, py + 54, 24, this.done ? this.winner : this.turn, false);
    text(c, msg, px + 110, py + 108, 20, this.done ? "#ffe14a" : "#ffffff");
    if (mustJump && !this.done) text(c, "You have to jump!", px + 110, py + 140, 13, "#ffcf3a", "center", "normal");
    var counts = [0, 0, 0]; for (i = 0; i < 64; i++) counts[ckSide(this.b[i])]++;
    text(c, (this.mode === "cpu" ? "Yours " : "Red ") + counts[1] + "   ·   " + (this.mode === "cpu" ? "Computer's " : "White ") + counts[2], px + 110, py + 200, 13, "#a3b1c0", "center", "normal");
    text(c, "Click a piece, then where it goes.", px + 110, py + 228, 12, "#7f93a6", "center", "normal");
};
