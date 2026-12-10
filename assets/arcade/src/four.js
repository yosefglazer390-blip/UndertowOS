// Four in a Row: drop pearls, get four in a line. Against the computer or a friend.
GAMES.push({
    info: {
        name: "Four in a Row", kind: "Board game",
        icon: function (c, x, y, s) {
            glass(c, x - s * 0.5, y - s * 0.42, s, s * 0.84, 12);
            var cols = [[0, 0, 0, 0], [0, 2, 0, 0], [1, 2, 0, 1], [2, 1, 1, 1]];
            for (var r = 0; r < 4; r++) for (var k = 0; k < 4; k++) {
                var px = x - s * 0.33 + k * s * 0.22, py = y - s * 0.3 + r * s * 0.2;
                if (cols[r][k]) gelBall(c, px, py, s * 0.085, cols[r][k] === 1 ? "#38e3d6" : "#ff6f6f");
                else { circle(c, px, py, s * 0.085); c.fillStyle = "rgba(0,0,0,0.5)"; c.fill() }
            }
        }
    },
    make: function (app) { return new Four(app) }
});

var F_COLS = 7, F_ROWS = 6;
var F_COL = ["", "#38e3d6", "#ff6f6f"];
var F_NAME = ["", "Aqua", "Coral"];

function Four(app) {
    this.app = app; this.host = app.host;
    this.mode = this.host.load("four.mode", "cpu");     // cpu | two
    this.level = this.host.load("four.level", 1);       // 0 easy 1 normal 2 hard
    this.tally = [0, 0, 0];                             // wins for 1 and 2, draws at 0
    this.first = 1;
    this.start();
}
Four.prototype.start = function () {
    this.b = []; for (var i = 0; i < F_COLS * F_ROWS; i++) this.b.push(0);   // row 0 = top
    this.turn = this.first; this.first = 3 - this.first;
    this.drop = null; this.win = null; this.done = false; this.hover = 3; this.thinking = false;
    if (this.mode === "cpu" && this.turn === 2) this.cpuSoon();
};
Four.prototype.at = function (b, c, r) { return b[r * F_COLS + c] };
Four.prototype.lowest = function (b, c) { for (var r = F_ROWS - 1; r >= 0; r--) if (!b[r * F_COLS + c]) return r; return -1 };
// four in a line through any cell? returns the cells, or null
Four.prototype.findWin = function (b) {
    var dirs = [[1, 0], [0, 1], [1, 1], [1, -1]];
    for (var r = 0; r < F_ROWS; r++) for (var c = 0; c < F_COLS; c++) {
        var p = b[r * F_COLS + c]; if (!p) continue;
        for (var d = 0; d < 4; d++) {
            var cells = [[c, r]], k;
            for (k = 1; k < 4; k++) {
                var cc = c + dirs[d][0] * k, rr2 = r + dirs[d][1] * k;
                if (cc < 0 || cc >= F_COLS || rr2 < 0 || rr2 >= F_ROWS || b[rr2 * F_COLS + cc] !== p) break;
                cells.push([cc, rr2]);
            }
            if (k === 4) return { who: p, cells: cells };
        }
    }
    return null;
};
Four.prototype.full = function (b) { for (var c = 0; c < F_COLS; c++) if (!b[c]) return false; return true };

// ---- the computer ----
Four.prototype.score = function (b, me) {
    var you = 3 - me, s = 0;
    for (var r = 0; r < F_ROWS; r++) if (b[r * F_COLS + 3] === me) s += 3;     // the middle column is worth more
    var dirs = [[1, 0], [0, 1], [1, 1], [1, -1]];
    for (r = 0; r < F_ROWS; r++) for (var c = 0; c < F_COLS; c++) for (var d = 0; d < 4; d++) {
        var ec = c + dirs[d][0] * 3, er = r + dirs[d][1] * 3;
        if (ec < 0 || ec >= F_COLS || er < 0 || er >= F_ROWS) continue;
        var m = 0, y = 0;
        for (var k = 0; k < 4; k++) { var v = b[(r + dirs[d][1] * k) * F_COLS + c + dirs[d][0] * k]; if (v === me) m++; else if (v === you) y++ }
        if (m && y) continue;
        if (m === 3) s += 5; else if (m === 2) s += 2;
        if (y === 3) s -= 4;
    }
    return s;
};
Four.prototype.negamax = function (b, depth, alpha, beta, me) {
    var w = this.findWin(b);
    if (w) return w.who === me ? 100000 + depth : -100000 - depth;
    if (this.full(b)) return 0;
    if (depth === 0) return this.score(b, me);
    var order = [3, 2, 4, 1, 5, 0, 6], best = -Infinity;
    for (var i = 0; i < 7; i++) {
        var c = order[i], r = this.lowest(b, c); if (r < 0) continue;
        b[r * F_COLS + c] = me;
        var v = -this.negamax(b, depth - 1, -beta, -alpha, 3 - me);
        b[r * F_COLS + c] = 0;
        if (v > best) best = v;
        if (v > alpha) alpha = v;
        if (alpha >= beta) break;
    }
    return best;
};
Four.prototype.cpuPick = function () {
    var b = this.b.slice(), me = 2, depth = [2, 4, 6][this.level];
    var order = [3, 2, 4, 1, 5, 0, 6], scores = [];
    for (var i = 0; i < 7; i++) {
        var c = order[i], r = this.lowest(b, c); if (r < 0) continue;
        b[r * F_COLS + c] = me;
        var v = -this.negamax(b, depth - 1, -Infinity, Infinity, 1);
        b[r * F_COLS + c] = 0;
        if (this.level === 0) v += Math.random() * 40 - 20;     // easy makes mistakes
        scores.push([v, c]);
    }
    scores.sort(function (p, q) { return q[0] - p[0] });
    return scores.length ? scores[0][1] : -1;
};
Four.prototype.cpuSoon = function () {
    var self = this; this.thinking = true;
    this.app.later(0.45, function () {
        if (self.done || self.turn !== 2 || self.mode !== "cpu") { self.thinking = false; return }
        var c = self.cpuPick(); self.thinking = false;
        if (c >= 0) self.play(c);
    });
};

Four.prototype.play = function (c) {
    if (this.done || this.drop) return;
    var r = this.lowest(this.b, c); if (r < 0) return;
    this.drop = { c: c, r: r, y: -1, v: 0, who: this.turn, bounced: false };
    this.host.sound("move");
};
Four.prototype.landed = function () {
    var d = this.drop; this.drop = null;
    this.b[d.r * F_COLS + d.c] = d.who;
    this.host.sound("drop");
    var w = this.findWin(this.b), self = this;
    if (w) {
        this.win = w; this.done = true; this.tally[w.who]++;
        this.app.later(0.2, function () { self.host.sound(self.mode === "cpu" && w.who === 2 ? "lose" : "win") });
    } else if (this.full(this.b)) { this.done = true; this.tally[0]++; this.app.later(0.2, function () { self.host.sound("lose") }) }
    else {
        this.turn = 3 - this.turn;
        if (this.mode === "cpu" && this.turn === 2) this.cpuSoon();
    }
};

Four.prototype.geom = function () {
    var cell = 74, w = cell * F_COLS, h = cell * F_ROWS, x = (DW - w) / 2, y = TOP + 112;
    return { cell: cell, x: x, y: y, w: w, h: h };
};
Four.prototype.colAt = function (px) { var g = this.geom(); var c = Math.floor((px - g.x) / g.cell); return c >= 0 && c < F_COLS ? c : -1 };

Four.prototype.status = function () {
    if (this.mode === "cpu") return "You " + this.tally[1] + "  ·  Computer " + this.tally[2] + (this.tally[0] ? "  ·  Draws " + this.tally[0] : "");
    return F_NAME[1] + " " + this.tally[1] + "  ·  " + F_NAME[2] + " " + this.tally[2] + (this.tally[0] ? "  ·  Draws " + this.tally[0] : "");
};
Four.prototype.bar = function () {
    var b = [{ id: "cpu", label: "Vs computer", on: this.mode === "cpu" }, { id: "two", label: "2 players", on: this.mode === "two" }];
    if (this.mode === "cpu") b.push({ id: "level", label: ["Easy", "Normal", "Hard"][this.level], w: 80 });
    b.push({ id: "new", label: "New game" });
    return b;
};
Four.prototype.command = function (id) {
    if (id === "cpu" || id === "two") { if (this.mode !== id) { this.mode = id; this.host.save("four.mode", id); this.tally = [0, 0, 0]; this.first = 1; this.start() } }
    else if (id === "level") { this.level = (this.level + 1) % 3; this.host.save("four.level", this.level) }
    else if (id === "new") this.start();
};
Four.prototype.move = function (x, y) { var c = this.colAt(x); if (c >= 0 && c !== this.hover) { this.hover = c; return true } return false };
Four.prototype.press = function (x, y) {
    if (this.done || this.drop || this.thinking) return;
    if (this.mode === "cpu" && this.turn === 2) return;
    var c = this.colAt(x); if (c >= 0) { this.hover = c; this.play(c) }
};
Four.prototype.key = function (k) {
    if (k === "Left") this.hover = Math.max(0, this.hover - 1);
    else if (k === "Right") this.hover = Math.min(F_COLS - 1, this.hover + 1);
    else if ((k === "Space" || k === "Enter" || k === "Down") && !(this.mode === "cpu" && this.turn === 2) && !this.thinking) this.play(this.hover);
    else if (k >= "1" && k <= "7") { var c = Number(k) - 1; this.hover = c; if (!(this.mode === "cpu" && this.turn === 2)) this.play(c) }
};
Four.prototype.tick = function (dt) {
    if (this.drop) {
        var d = this.drop, g = this.geom();
        d.v += dt * 3200; d.y += d.v * dt;
        var target = d.r * g.cell;
        if (d.y >= target) {
            if (!d.bounced && d.v > 900) { d.y = target; d.v = -d.v * 0.25; d.bounced = true }
            else { d.y = target; this.landed() }
        }
        return true;
    }
    return !!this.win || this.thinking;
};
Four.prototype.draw = function (c) {
    var g = this.geom(), self = this;
    // whose turn
    var who = this.done ? (this.win ? this.win.who : 0) : this.turn;
    var msg;
    if (this.done) msg = this.win ? (this.mode === "cpu" ? (this.win.who === 1 ? "You win!" : "The computer wins") : F_NAME[this.win.who] + " wins!") : "It's a draw";
    else if (this.mode === "cpu") msg = this.turn === 1 ? "Your turn" : "Computer is thinking…";
    else msg = F_NAME[this.turn] + "'s turn";
    if (who) gelBall(c, DW / 2 - textW(c, msg, 22) / 2 - 26, TOP + 28, 12, F_COL[who]);
    text(c, msg, DW / 2 + (who ? 10 : 0), TOP + 28, 22, this.done && this.win ? "#ffe14a" : "#ffffff");

    // the piece waiting above the board
    if (!this.done && !this.drop && !(this.mode === "cpu" && this.turn === 2)) {
        c.save(); c.globalAlpha = 0.9;
        gelBall(c, g.x + this.hover * g.cell + g.cell / 2, g.y - g.cell / 2 + 4, g.cell * 0.4, F_COL[this.turn]);
        c.restore();
    }
    // board back, pieces, then the front with holes is faked by rings
    glass(c, g.x - 14, g.y - 12, g.w + 28, g.h + 26, 20);
    rr(c, g.x - 4, g.y - 2, g.w + 8, g.h + 6, 14);
    var bg = c.createLinearGradient(0, g.y, 0, g.y + g.h);
    bg.addColorStop(0, "#1d5f9a"); bg.addColorStop(1, "#0c2f55");
    c.fillStyle = bg; c.fill();
    for (var r = 0; r < F_ROWS; r++) for (var k = 0; k < F_COLS; k++) {
        var cx = g.x + k * g.cell + g.cell / 2, cy = g.y + r * g.cell + g.cell / 2, v = this.b[r * F_COLS + k];
        circle(c, cx, cy, g.cell * 0.4); c.fillStyle = "#04121e"; c.fill();
        if (v) gelBall(c, cx, cy, g.cell * 0.4, F_COL[v]);
        circle(c, cx, cy, g.cell * 0.41); c.lineWidth = 3; c.strokeStyle = "rgba(120,200,255,0.25)"; c.stroke();
    }
    if (this.drop) {
        var d = this.drop;
        c.save(); c.beginPath(); c.rect(g.x - 4, g.y - g.cell, g.w + 8, g.h + g.cell + 4); c.clip();
        gelBall(c, g.x + d.c * g.cell + g.cell / 2, g.y + d.y + g.cell / 2, g.cell * 0.4, F_COL[d.who]);
        c.restore();
    }
    // the winning four glow
    if (this.win) {
        var pulse = 0.6 + Math.sin(this.app.t * 6) * 0.4;
        for (var i = 0; i < 4; i++) {
            var w = this.win.cells[i];
            circle(c, g.x + w[0] * g.cell + g.cell / 2, g.y + w[1] * g.cell + g.cell / 2, g.cell * 0.44);
            c.lineWidth = 5; c.strokeStyle = "rgba(255,225,74," + pulse + ")"; c.stroke();
        }
    }
    text(c, this.done ? "Press New game to play again" : "Click a column, or use ← → and Space", DW / 2, DH - 18, 12, "#7f93a6", "center", "normal");
};
