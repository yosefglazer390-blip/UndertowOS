// Pearls: Reversi. Place a pearl so it traps a line of the other colour between two of
// yours, and they all turn. Most pearls at the end wins.
GAMES.push({
    info: {
        name: "Pearls", kind: "Board game",
        icon: function (c, x, y, s) {
            rr(c, x - s * 0.45, y - s * 0.45, s * 0.9, s * 0.9, 10); c.fillStyle = "#15684f"; c.fill();
            var u = s * 0.22;
            gelBall(c, x - u / 2, y - u / 2, u * 0.42, "#f2f6fa"); gelBall(c, x + u / 2, y + u / 2, u * 0.42, "#f2f6fa");
            gelBall(c, x + u / 2, y - u / 2, u * 0.42, "#2a2f3a"); gelBall(c, x - u / 2, y + u / 2, u * 0.42, "#2a2f3a");
            gelBall(c, x + u * 1.5, y - u / 2, u * 0.42, "#2a2f3a");
        }
    },
    make: function (app) { return new Pearls(app) }
});

var PR_COL = ["", "#2a2f3a", "#f2f6fa"];            // 1 black pearls (you, first), 2 white
var PR_NAME = ["", "Black", "White"];
var PR_W = [100, -20, 10, 5, 5, 10, -20, 100, -20, -50, -2, -2, -2, -2, -50, -20, 10, -2, 1, 1, 1, 1, -2, 10, 5, -2, 1, 0, 0, 1, -2, 5,
            5, -2, 1, 0, 0, 1, -2, 5, 10, -2, 1, 1, 1, 1, -2, 10, -20, -50, -2, -2, -2, -2, -50, -20, 100, -20, 10, 5, 5, 10, -20, 100];

function Pearls(app) {
    this.app = app; this.host = app.host;
    this.mode = this.host.load("pr.mode", "cpu"); this.level = this.host.load("pr.level", 1);
    this.tally = [0, 0, 0];
    this.start();
}
Pearls.prototype.start = function () {
    this.b = []; for (var i = 0; i < 64; i++) this.b.push(0);
    this.b[27] = 2; this.b[36] = 2; this.b[28] = 1; this.b[35] = 1;
    this.turn = 1; this.done = false; this.flips = []; this.flipT = 1; this.lastMove = -1; this.passMsg = ""; this.thinking = false; this.hover = -1;
};
Pearls.prototype.flipsFor = function (b, i, side) {
    if (b[i]) return [];
    var out = [], r0 = Math.floor(i / 8), c0 = i % 8;
    for (var dr = -1; dr <= 1; dr++) for (var dc = -1; dc <= 1; dc++) {
        if (!dr && !dc) continue;
        var line = [], r = r0 + dr, c = c0 + dc;
        while (r >= 0 && r < 8 && c >= 0 && c < 8 && b[r * 8 + c] === 3 - side) { line.push(r * 8 + c); r += dr; c += dc }
        if (line.length && r >= 0 && r < 8 && c >= 0 && c < 8 && b[r * 8 + c] === side) out = out.concat(line);
    }
    return out;
};
Pearls.prototype.legal = function (b, side) { var m = []; for (var i = 0; i < 64; i++) if (this.flipsFor(b, i, side).length) m.push(i); return m };
Pearls.prototype.count = function (b, side) { var n = 0; for (var i = 0; i < 64; i++) if (b[i] === side) n++; return n };
// ---- the computer (plays white) ----
Pearls.prototype.score = function (b) {
    var s = 0; for (var i = 0; i < 64; i++) if (b[i]) s += (b[i] === 2 ? 1 : -1) * PR_W[i];
    s += (this.legal(b, 2).length - this.legal(b, 1).length) * 4;
    return s;
};
Pearls.prototype.search = function (b, depth, alpha, beta, side) {
    var ms = this.legal(b, side);
    if (depth === 0) return this.score(b);
    if (!ms.length) {
        if (!this.legal(b, 3 - side).length) { var d = this.count(b, 2) - this.count(b, 1); return d * 1000 }
        return this.search(b, depth - 1, alpha, beta, 3 - side);
    }
    if (side === 2) { var best = -Infinity; for (var i = 0; i < ms.length; i++) { var nb = b.slice(); nb[ms[i]] = 2; this.flipsFor(b, ms[i], 2).forEach(function (f) { nb[f] = 2 }); best = Math.max(best, this.search(nb, depth - 1, alpha, beta, 1)); alpha = Math.max(alpha, best); if (alpha >= beta) break } return best }
    var worst = Infinity; for (i = 0; i < ms.length; i++) { var nb2 = b.slice(); nb2[ms[i]] = 1; this.flipsFor(b, ms[i], 1).forEach(function (f) { nb2[f] = 1 }); worst = Math.min(worst, this.search(nb2, depth - 1, alpha, beta, 2)); beta = Math.min(beta, worst); if (alpha >= beta) break } return worst;
};
Pearls.prototype.cpuPick = function () {
    var ms = shuffle(this.legal(this.b, 2)), depth = [1, 3, 5][this.level], best = -1, bv = -Infinity;
    for (var i = 0; i < ms.length; i++) {
        var nb = this.b.slice(); nb[ms[i]] = 2; this.flipsFor(this.b, ms[i], 2).forEach(function (f) { nb[f] = 2 });
        var v = this.search(nb, depth - 1, -Infinity, Infinity, 1) + (this.level === 0 ? Math.random() * 30 : 0);
        if (v > bv) { bv = v; best = ms[i] }
    }
    return best;
};
Pearls.prototype.place = function (i) {
    var f = this.flipsFor(this.b, i, this.turn); if (!f.length) return false;
    this.b[i] = this.turn; for (var k = 0; k < f.length; k++) this.b[f[k]] = this.turn;
    this.flips = f; this.flipT = 0; this.lastMove = i; this.passMsg = "";
    this.host.sound("drop");
    this.nextTurn();
    return true;
};
Pearls.prototype.nextTurn = function () {
    var other = 3 - this.turn;
    if (this.legal(this.b, other).length) this.turn = other;
    else if (this.legal(this.b, this.turn).length) this.passMsg = (this.mode === "cpu" ? (other === 1 ? "You have" : "The computer has") : PR_NAME[other] + " has") + " no move, so " + (this.mode === "cpu" ? (this.turn === 1 ? "you go" : "the computer goes") : PR_NAME[this.turn] + " goes") + " again.";
    else {
        this.done = true;
        var a = this.count(this.b, 1), w = this.count(this.b, 2), win = a > w ? 1 : w > a ? 2 : 0; this.tally[win]++; this.winner = win;
        var self = this; this.app.later(0.4, function () { self.host.sound(win === 0 ? "lose" : (self.mode === "cpu" && win === 2 ? "lose" : "win")) });
        return;
    }
    if (this.mode === "cpu" && this.turn === 2) {
        var self2 = this; this.thinking = true;
        this.app.later(0.55, function () { var m = self2.cpuPick(); self2.thinking = false; if (m >= 0) self2.place(m) });
    }
};
Pearls.prototype.geom = function () { var cell = 70, size = cell * 8; return { cell: cell, x: (DW - size) / 2 - 100, y: TOP + (DH - TOP - size) / 2, size: size } };
Pearls.prototype.status = function () { return this.mode === "cpu" ? "You " + this.tally[1] + "  ·  Computer " + this.tally[2] : "Black " + this.tally[1] + "  ·  White " + this.tally[2] };
Pearls.prototype.bar = function () {
    var b = [{ id: "cpu", label: "Vs computer", on: this.mode === "cpu" }, { id: "two", label: "2 players", on: this.mode === "two" }];
    if (this.mode === "cpu") b.push({ id: "level", label: ["Easy", "Normal", "Hard"][this.level], w: 80 });
    b.push({ id: "new", label: "New game" }); return b;
};
Pearls.prototype.command = function (id) {
    if (id === "cpu" || id === "two") { if (id !== this.mode) { this.mode = id; this.host.save("pr.mode", id); this.tally = [0, 0, 0]; this.start() } }
    else if (id === "level") { this.level = (this.level + 1) % 3; this.host.save("pr.level", this.level) }
    else if (id === "new") this.start();
};
Pearls.prototype.cellAt = function (x, y) { var g = this.geom(), c = Math.floor((x - g.x) / g.cell), r = Math.floor((y - g.y) / g.cell); return c >= 0 && c < 8 && r >= 0 && r < 8 ? r * 8 + c : -1 };
Pearls.prototype.move = function (x, y) { var i = this.cellAt(x, y); if (i !== this.hover) { this.hover = i; return true } return false };
Pearls.prototype.press = function (x, y) {
    if (this.done || this.thinking || this.flipT < 1 || (this.mode === "cpu" && this.turn === 2)) return;
    var i = this.cellAt(x, y); if (i < 0) return;
    if (!this.place(i)) this.host.sound("flag");
};
Pearls.prototype.tick = function (dt) {
    if (this.flipT < 1) { this.flipT = Math.min(1, this.flipT + dt / 0.35); return true }
    return this.thinking;
};
Pearls.prototype.draw = function (c) {
    var g = this.geom(), cs = g.cell;
    glass(c, g.x - 14, g.y - 14, g.size + 28, g.size + 28, 16);
    var bg = c.createLinearGradient(0, g.y, 0, g.y + g.size); bg.addColorStop(0, "#1b8a68"); bg.addColorStop(1, "#0d4a3a");
    c.fillStyle = bg; c.fillRect(g.x, g.y, g.size, g.size);
    c.strokeStyle = "rgba(0,0,0,0.35)"; c.lineWidth = 1.5;
    for (var k = 0; k <= 8; k++) { c.beginPath(); c.moveTo(g.x + k * cs, g.y); c.lineTo(g.x + k * cs, g.y + g.size); c.stroke(); c.beginPath(); c.moveTo(g.x, g.y + k * cs); c.lineTo(g.x + g.size, g.y + k * cs); c.stroke() }
    var showHints = !this.done && !this.thinking && this.flipT >= 1 && !(this.mode === "cpu" && this.turn === 2);
    var legal = showHints ? this.legal(this.b, this.turn) : [];
    for (var i = 0; i < 64; i++) {
        var x = g.x + (i % 8) * cs + cs / 2, y = g.y + Math.floor(i / 8) * cs + cs / 2, v = this.b[i];
        if (v) {
            var flipping = this.flipT < 1 && this.flips.indexOf(i) >= 0;
            if (flipping) {
                var t = this.flipT, sx = Math.abs(Math.cos(t * Math.PI));
                c.save(); c.translate(x, y); c.scale(Math.max(0.05, sx), 1);
                gelBall(c, 0, 0, cs * 0.38, t < 0.5 ? PR_COL[3 - v] : PR_COL[v]); c.restore();
            } else gelBall(c, x, y, cs * 0.38, PR_COL[v]);
            if (i === this.lastMove) { circle(c, x, y, cs * 0.08); c.fillStyle = "#ff6f6f"; c.fill() }
        } else if (legal.indexOf(i) >= 0) {
            if (i === this.hover) { c.save(); c.globalAlpha = 0.55; gelBall(c, x, y, cs * 0.38, PR_COL[this.turn]); c.restore() }
            else { circle(c, x, y, cs * 0.1); c.fillStyle = "rgba(255,255,255,0.28)"; c.fill() }
        }
    }
    var px = g.x + g.size + 40, py = g.y + 20;
    glass(c, px, py, 220, 250, 16);
    var a = this.count(this.b, 1), w = this.count(this.b, 2);
    gelBall(c, px + 60, py + 50, 22, PR_COL[1]); text(c, a, px + 60, py + 96, 26, "#ffffff");
    gelBall(c, px + 160, py + 50, 22, PR_COL[2]); text(c, w, px + 160, py + 96, 26, "#ffffff");
    text(c, this.mode === "cpu" ? "You" : "Black", px + 60, py + 122, 12, "#a3b1c0", "center", "normal");
    text(c, this.mode === "cpu" ? "Computer" : "White", px + 160, py + 122, 12, "#a3b1c0", "center", "normal");
    var msg = this.done ? (this.winner === 0 ? "A tie!" : this.mode === "cpu" ? (this.winner === 1 ? "You win!" : "Computer wins") : PR_NAME[this.winner] + " wins!")
        : (this.mode === "cpu" ? (this.turn === 1 ? "Your turn" : "Thinking…") : PR_NAME[this.turn] + "'s turn");
    text(c, msg, px + 110, py + 170, 20, this.done ? "#ffe14a" : "#ffffff");
    if (this.passMsg && !this.done) {
        var words = this.passMsg.split(" "), line = "", ly = py + 204;
        for (k = 0; k < words.length; k++) { var tl = line + (line ? " " : "") + words[k]; if (textW(c, tl, 12, "normal") > 196) { text(c, line, px + 110, ly, 12, "#ffcf3a", "center", "normal"); ly += 16; line = words[k] } else line = tl }
        text(c, line, px + 110, ly, 12, "#ffcf3a", "center", "normal");
    }
    text(c, "The dots show where you can play.", px + 110, py + 280, 12, "#7f93a6", "center", "normal");
};
