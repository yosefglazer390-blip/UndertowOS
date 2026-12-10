// Sudoku: every row, column and 3×3 box holds 1 to 9 once.
GAMES.push({
    info: {
        name: "Sudoku", kind: "Number puzzle",
        icon: function (c, x, y, s) {
            glass(c, x - s * 0.45, y - s * 0.45, s * 0.9, s * 0.9, 10);
            var v = ["5", "", "3", "", "7", "", "9", "1", ""], u = s * 0.28;
            for (var i = 0; i < 9; i++) {
                var cx = x - u + (i % 3) * u, cy = y - u + Math.floor(i / 3) * u;
                rr(c, cx - u * 0.45, cy - u * 0.45, u * 0.9, u * 0.9, 5); c.fillStyle = i === 4 ? "rgba(63,200,255,0.35)" : "rgba(127,233,255,0.08)"; c.fill();
                if (v[i]) text(c, v[i], cx, cy + 1, u * 0.6, i === 4 ? "#ffffff" : "#7fe9ff");
            }
        }
    },
    make: function (app) { return new Sudoku(app) }
});

var SD_LEVELS = [{ name: "Easy", clues: 40 }, { name: "Medium", clues: 32 }, { name: "Hard", clues: 27 }];

function sdCandidates(g, i) {
    var r = Math.floor(i / 9), c = i % 9, used = {};
    for (var k = 0; k < 9; k++) { used[g[r * 9 + k]] = 1; used[g[k * 9 + c]] = 1 }
    var br = r - r % 3, bc = c - c % 3;
    for (var a = 0; a < 3; a++) for (var b = 0; b < 3; b++) used[g[(br + a) * 9 + bc + b]] = 1;
    var out = []; for (var n = 1; n <= 9; n++) if (!used[n]) out.push(n);
    return out;
}
// count solutions up to `limit` (fills g with the first one found if keep)
function sdSolve(g, limit) {
    var best = -1, bestC = null;
    for (var i = 0; i < 81; i++) if (!g[i]) { var cs = sdCandidates(g, i); if (best < 0 || cs.length < bestC.length) { best = i; bestC = cs; if (cs.length < 2) break } }
    if (best < 0) return 1;
    var count = 0;
    for (var k = 0; k < bestC.length; k++) {
        g[best] = bestC[k];
        count += sdSolve(g, limit - count);
        if (count >= limit) { g[best] = 0; return count }
    }
    g[best] = 0;
    return count;
}
function sdFill(g) {
    var i = g.indexOf(0); if (i < 0) return true;
    var cs = shuffle(sdCandidates(g, i));
    for (var k = 0; k < cs.length; k++) { g[i] = cs[k]; if (sdFill(g)) return true }
    g[i] = 0; return false;
}
function sdMake(clues) {
    var sol = []; for (var i = 0; i < 81; i++) sol.push(0);
    sdFill(sol);
    var puz = sol.slice(), order = shuffle(Array.apply(null, { length: 81 }).map(function (_, i) { return i })), left = 81;
    for (var k = 0; k < order.length && left > clues; k++) {
        var p = order[k], keep = puz[p]; puz[p] = 0;
        if (sdSolve(puz.slice(), 2) !== 1) puz[p] = keep; else left--;
    }
    return { puzzle: puz, solution: sol };
}

function Sudoku(app) {
    this.app = app; this.host = app.host;
    this.level = this.host.load("sudoku.level", 0);
    this.bests = this.host.load("sudoku.bests", [0, 0, 0]);
    this.start();
}
Sudoku.prototype.start = function () {
    var m = sdMake(SD_LEVELS[this.level].clues);
    this.given = m.puzzle.map(function (v) { return v > 0 });
    this.sol = m.solution; this.cur = m.puzzle.slice();
    this.notes = []; for (var i = 0; i < 81; i++) this.notes.push(0);       // bit n = pencil mark n
    this.sel = this.given.indexOf(false); this.noteMode = false; this.time = 0; this.done = false; this.mistakes = 0; this.lastSec = -1;
    this.hist = []; this.newBest = false;
};
Sudoku.prototype.set = function (n) {
    var i = this.sel; if (i < 0 || this.given[i] || this.done) return;
    this.hist.push({ i: i, v: this.cur[i], notes: this.notes[i] });
    if (this.noteMode && n) { if (!this.cur[i]) this.notes[i] ^= (1 << n); this.host.sound("tick"); return }
    this.cur[i] = this.cur[i] === n ? 0 : n; this.notes[i] = 0;
    if (n && this.cur[i]) {
        if (this.cur[i] !== this.sol[i]) { this.mistakes++; this.host.sound("flag") }
        else {
            this.host.sound("pop");
            // tidy pencil marks of this number in the same row, column and box
            var r = Math.floor(i / 9), c = i % 9;
            for (var k = 0; k < 81; k++) { var kr = Math.floor(k / 9), kc = k % 9; if (kr === r || kc === c || (Math.floor(kr / 3) === Math.floor(r / 3) && Math.floor(kc / 3) === Math.floor(c / 3))) this.notes[k] &= ~(1 << n) }
        }
    }
    if (this.cur.every(function (v, k) { return v === this.sol[k] }, this)) this.win();
};
Sudoku.prototype.win = function () {
    this.done = true; var t = Math.max(1, Math.floor(this.time));
    if (!this.bests[this.level] || t < this.bests[this.level]) { this.bests[this.level] = t; this.newBest = true; this.host.save("sudoku.bests", this.bests) }
    var self = this; this.app.later(0.1, function () { self.host.sound("win") });
};
Sudoku.prototype.undo = function () { var h = this.hist.pop(); if (!h) return; this.cur[h.i] = h.v; this.notes[h.i] = h.notes; this.sel = h.i; this.host.sound("slide") };
Sudoku.prototype.hint = function () {
    var empty = []; for (var i = 0; i < 81; i++) if (this.cur[i] !== this.sol[i]) empty.push(i);
    if (!empty.length) return;
    var i2 = this.sel >= 0 && this.cur[this.sel] !== this.sol[this.sel] ? this.sel : empty[Math.floor(Math.random() * empty.length)];
    this.sel = i2; var keep = this.noteMode; this.noteMode = false; this.set(this.sol[i2]); this.noteMode = keep;
};

Sudoku.prototype.geom = function () { var cell = 62, size = cell * 9; return { cell: cell, x: 90, y: TOP + (DH - TOP - size) / 2, size: size } };
Sudoku.prototype.status = function () { var b = this.bests[this.level]; return "Time " + clock(this.time) + "   ·   Mistakes " + this.mistakes + (b ? "   ·   Best " + clock(b) : "") };
Sudoku.prototype.bar = function () {
    var self = this, b = SD_LEVELS.map(function (L, i) { return { id: "lv" + i, label: L.name, on: self.level === i } });
    b.push({ id: "new", label: "New puzzle" }); return b;
};
Sudoku.prototype.command = function (id) {
    if (id.indexOf("lv") === 0) { this.level = Number(id.slice(2)); this.host.save("sudoku.level", this.level); this.start() }
    else if (id === "new") this.start();
    else if (id === "notes") this.noteMode = !this.noteMode;
    else if (id === "undo") this.undo();
    else if (id === "hint") this.hint();
    else if (id === "erase") this.set(0);
    else if (id.indexOf("n") === 0) this.set(Number(id.slice(1)));
};
Sudoku.prototype.key = function (k) {
    if (k >= "1" && k <= "9") { this.set(Number(k)); return }
    if (k === "0" || k === "Backspace") { this.set(0); return }
    if (k === "n") { this.noteMode = !this.noteMode; return }
    if (k === "u") { this.undo(); return }
    var d = { Left: -1, Right: 1, Up: -9, Down: 9 }[k];
    if (d !== undefined) { if (this.sel < 0) this.sel = 0; var r = Math.floor(this.sel / 9), c = this.sel % 9;
        if (k === "Left") c = (c + 8) % 9; else if (k === "Right") c = (c + 1) % 9; else if (k === "Up") r = (r + 8) % 9; else r = (r + 1) % 9;
        this.sel = r * 9 + c }
};
Sudoku.prototype.press = function (x, y) {
    var g = this.geom(), c = Math.floor((x - g.x) / g.cell), r = Math.floor((y - g.y) / g.cell);
    if (c >= 0 && c < 9 && r >= 0 && r < 9) { this.sel = r * 9 + c; this.host.sound("tick") }
};
Sudoku.prototype.tick = function (dt) {
    if (this.done) return false;
    this.time += dt; var s = Math.floor(this.time); if (s !== this.lastSec) { this.lastSec = s; return true }
    return false;
};
Sudoku.prototype.draw = function (c) {
    var g = this.geom(), cs = g.cell, sel = this.sel, sv = sel >= 0 ? this.cur[sel] : 0;
    glass(c, g.x - 12, g.y - 12, g.size + 24, g.size + 24, 16);
    c.fillStyle = "rgba(0,10,20,0.6)"; c.fillRect(g.x, g.y, g.size, g.size);
    var sr = Math.floor(sel / 9), sc = sel % 9;
    for (var i = 0; i < 81; i++) {
        var r = Math.floor(i / 9), col = i % 9, x = g.x + col * cs, y = g.y + r * cs, v = this.cur[i];
        var same = sel >= 0 && (r === sr || col === sc || (Math.floor(r / 3) === Math.floor(sr / 3) && Math.floor(col / 3) === Math.floor(sc / 3)));
        if (i === sel) { c.fillStyle = "rgba(63,200,255,0.42)"; c.fillRect(x, y, cs, cs) }
        else if (sv && v === sv) { c.fillStyle = "rgba(63,200,255,0.22)"; c.fillRect(x, y, cs, cs) }
        else if (same) { c.fillStyle = "rgba(127,233,255,0.07)"; c.fillRect(x, y, cs, cs) }
        if (v) {
            var wrong = !this.given[i] && v !== this.sol[i];
            text(c, v, x + cs / 2, y + cs / 2 + 2, 32, this.given[i] ? "#e8edf2" : (wrong ? "#ff7a7a" : "#7fe9ff"), "center", this.given[i] ? "bold" : "normal");
        } else if (this.notes[i]) {
            for (var n = 1; n <= 9; n++) if (this.notes[i] & (1 << n)) text(c, n, x + 11 + ((n - 1) % 3) * 20, y + 12 + Math.floor((n - 1) / 3) * 19, 12, "#a3b1c0", "center", "normal");
        }
    }
    for (var k = 0; k <= 9; k++) {
        c.strokeStyle = k % 3 === 0 ? "rgba(200,230,255,0.75)" : "rgba(127,233,255,0.18)"; c.lineWidth = k % 3 === 0 ? 2.5 : 1;
        c.beginPath(); c.moveTo(g.x + k * cs, g.y); c.lineTo(g.x + k * cs, g.y + g.size); c.stroke();
        c.beginPath(); c.moveTo(g.x, g.y + k * cs); c.lineTo(g.x + g.size, g.y + k * cs); c.stroke();
    }
    // number pad
    var px = g.x + g.size + 50, py = g.y + 10, bs = 74;
    for (n = 1; n <= 9; n++) {
        var left = 9; for (i = 0; i < 81; i++) if (this.cur[i] === n && this.cur[i] === this.sol[i]) left--;
        this.app.button(c, "g:n" + n, px + ((n - 1) % 3) * (bs + 10), py + Math.floor((n - 1) / 3) * (bs + 10), bs, bs, String(n), { size: 30, disabled: left === 0, on: sv === n });
    }
    var by = py + 3 * (bs + 10) + 10, bw = (bs * 3 + 20 - 10) / 2;
    this.app.button(c, "g:notes", px, by, bw, 46, this.noteMode ? "Pencil: on" : "Pencil: off", { on: this.noteMode });
    this.app.button(c, "g:erase", px + bw + 10, by, bw, 46, "Erase");
    this.app.button(c, "g:undo", px, by + 56, bw, 46, "Undo", { disabled: !this.hist.length });
    this.app.button(c, "g:hint", px + bw + 10, by + 56, bw, 46, "Hint");
    text(c, "Click a square, then a number (or type 1–9).", px + (bs * 3 + 20) / 2, by + 132, 12, "#7f93a6", "center", "normal");
    text(c, "Pencil puts small notes instead.", px + (bs * 3 + 20) / 2, by + 150, 12, "#7f93a6", "center", "normal");
};
Sudoku.prototype.drawOver = function (c) {
    if (this.done) this.app.overlay(c, "Solved!", "Time " + clock(this.time) + (this.newBest ? " · a new best!" : "") + "  ·  Mistakes " + this.mistakes, [["new", "New puzzle"]], "#5cff9a");
};
