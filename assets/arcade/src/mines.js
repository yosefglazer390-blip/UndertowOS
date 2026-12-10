// Sea Mines: open every safe square without touching a mine. Numbers say how many mines
// are next to a square. Right click puts a buoy on a square you think hides a mine.
GAMES.push({
    info: {
        name: "Sea Mines", kind: "Puzzle",
        icon: function (c, x, y, s) {
            for (var i = 0; i < 9; i++) {
                var tx = x - s * 0.45 + (i % 3) * s * 0.31, ty = y - s * 0.45 + Math.floor(i / 3) * s * 0.31;
                if (i === 4 || i === 1 || i === 7) { rr(c, tx, ty, s * 0.29, s * 0.29, 5); c.fillStyle = "#16324a"; c.fill() }
                else gelRect(c, tx, ty, s * 0.29, s * 0.29, 5, "#3fa9d6");
            }
            text(c, "2", x - s * 0.45 + s * 0.31 + s * 0.145, y - s * 0.45 + s * 0.15, s * 0.2, "#7fe9ff");
            seaMine(c, x, y, s * 0.12);
            text(c, "1", x - s * 0.45 + s * 0.31 + s * 0.145, y - s * 0.45 + 2 * s * 0.31 + s * 0.15, s * 0.2, "#5cff9a");
        }
    },
    make: function (app) { return new Mines(app) }
});

var M_LEVELS = [{ name: "Easy", w: 9, h: 9, n: 10 }, { name: "Medium", w: 16, h: 16, n: 40 }, { name: "Hard", w: 30, h: 16, n: 99 }];
var M_NUM = ["", "#7fe9ff", "#5cff9a", "#ff8a7a", "#b48cff", "#ffb84a", "#4ad9d9", "#ffffff", "#c3c3c3"];

function seaMine(c, x, y, r) {
    c.save();
    c.strokeStyle = "#1a1f25"; c.lineWidth = Math.max(1.5, r * 0.28); c.lineCap = "round";
    for (var i = 0; i < 8; i++) {
        var a = i * Math.PI / 4;
        c.beginPath(); c.moveTo(x + Math.cos(a) * r * 0.6, y + Math.sin(a) * r * 0.6); c.lineTo(x + Math.cos(a) * r * 1.45, y + Math.sin(a) * r * 1.45); c.stroke();
    }
    gelBall(c, x, y, r, "#3b434c");
    c.restore();
}
function buoy(c, x, y, s) {
    c.save();
    c.strokeStyle = "#d8dee6"; c.lineWidth = Math.max(1.5, s * 0.08);
    c.beginPath(); c.moveTo(x, y + s * 0.38); c.lineTo(x, y - s * 0.4); c.stroke();
    c.beginPath(); c.moveTo(x, y - s * 0.4); c.lineTo(x + s * 0.36, y - s * 0.26); c.lineTo(x, y - s * 0.1); c.closePath();
    c.fillStyle = "#ff5a4f"; c.fill();
    gelBall(c, x, y + s * 0.26, s * 0.2, "#ff6f4f");
    c.restore();
}

function Mines(app) {
    this.app = app; this.host = app.host;
    this.level = this.host.load("mines.level", 0);
    this.bests = this.host.load("mines.bests", [0, 0, 0]);
    this.start();
}
Mines.prototype.start = function () {
    var L = M_LEVELS[this.level];
    this.w = L.w; this.h = L.h; this.n = L.n;
    this.mine = []; this.open = []; this.flag = []; this.num = [];
    for (var i = 0; i < this.w * this.h; i++) { this.mine.push(false); this.open.push(false); this.flag.push(false); this.num.push(0) }
    this.placed = false; this.state = "ready"; this.time = 0; this.boom = -1; this.shown = 0; this.press_ = -1; this.newBest = false;
    this.lastSec = -1;
};
Mines.prototype.nb = function (i, fn) {
    var x = i % this.w, y = Math.floor(i / this.w);
    for (var dy = -1; dy <= 1; dy++) for (var dx = -1; dx <= 1; dx++) {
        if (!dx && !dy) continue;
        var nx = x + dx, ny = y + dy;
        if (nx >= 0 && ny >= 0 && nx < this.w && ny < this.h) fn(ny * this.w + nx);
    }
};
Mines.prototype.place = function (safe) {
    var keep = {}; keep[safe] = true; this.nb(safe, function (j) { keep[j] = true });
    var spots = []; for (var i = 0; i < this.w * this.h; i++) if (!keep[i]) spots.push(i);
    shuffle(spots);
    for (i = 0; i < this.n; i++) this.mine[spots[i]] = true;
    for (i = 0; i < this.w * this.h; i++) { var k = 0, self = this; this.nb(i, function (j) { if (self.mine[j]) k++ }); this.num[i] = k }
    this.placed = true;
};
Mines.prototype.reveal = function (i) {
    if (this.open[i] || this.flag[i]) return 0;
    if (this.mine[i]) { this.lose(i); return 0 }
    var stack = [i], count = 0, self = this;
    while (stack.length) {
        var j = stack.pop(); if (this.open[j] || this.flag[j]) continue;
        this.open[j] = true; count++;
        if (this.num[j] === 0) this.nb(j, function (k) { if (!self.open[k] && !self.flag[k]) stack.push(k) });
    }
    return count;
};
Mines.prototype.click = function (i) {
    if (this.state === "won" || this.state === "lost") return;
    if (!this.placed) { this.place(i); this.state = "playing" }
    if (this.open[i]) { this.chord(i); return }
    var n = this.reveal(i);
    if (this.state === "lost") return;
    if (n) this.host.sound(n > 1 ? "pop" : "tick");
    this.check();
};
Mines.prototype.chord = function (i) {
    var flags = 0, self = this; this.nb(i, function (j) { if (self.flag[j]) flags++ });
    if (flags !== this.num[i] || !this.num[i]) return;
    var n = 0; this.nb(i, function (j) { if (self.state !== "lost") n += self.reveal(j) });
    if (this.state === "lost") return;
    if (n) this.host.sound("pop");
    this.check();
};
Mines.prototype.toggleFlag = function (i) {
    if (this.open[i] || this.state === "won" || this.state === "lost") return;
    this.flag[i] = !this.flag[i]; this.host.sound("flag");
};
Mines.prototype.check = function () {
    for (var i = 0; i < this.w * this.h; i++) if (!this.mine[i] && !this.open[i]) return;
    this.state = "won";
    for (i = 0; i < this.w * this.h; i++) if (this.mine[i]) this.flag[i] = true;
    var t = Math.max(1, Math.floor(this.time));
    if (!this.bests[this.level] || t < this.bests[this.level]) { this.bests[this.level] = t; this.newBest = true; this.host.save("mines.bests", this.bests) }
    var self = this; this.app.later(0.1, function () { self.host.sound("win") });
};
Mines.prototype.lose = function (i) {
    this.state = "lost"; this.boom = i; this.host.sound("boom");
    var self = this; this.app.later(1.1, function () { if (self.state === "lost") self.shown = 1 });
};
Mines.prototype.flagsLeft = function () { var f = 0; for (var i = 0; i < this.flag.length; i++) if (this.flag[i]) f++; return this.n - f };

Mines.prototype.geom = function () {
    var areaW = DW - 60, areaH = DH - TOP - 70;
    var cell = Math.floor(Math.min(areaW / this.w, areaH / this.h, 46));
    var w = cell * this.w, h = cell * this.h;
    return { cell: cell, x: Math.round((DW - w) / 2), y: Math.round(TOP + 22 + (areaH - h) / 2), w: w, h: h };
};
Mines.prototype.cellAt = function (px, py) {
    var g = this.geom(), x = Math.floor((px - g.x) / g.cell), y = Math.floor((py - g.y) / g.cell);
    return x >= 0 && y >= 0 && x < this.w && y < this.h ? y * this.w + x : -1;
};

Mines.prototype.status = function () {
    var b = this.bests[this.level];
    return "Mines left " + this.flagsLeft() + "   ·   Time " + clock(this.time) + (b ? "   ·   Best " + clock(b) : "");
};
Mines.prototype.bar = function () {
    var self = this, b = M_LEVELS.map(function (L, i) { return { id: "lv" + i, label: L.name, on: self.level === i } });
    b.push({ id: "new", label: "New game" });
    return b;
};
Mines.prototype.command = function (id) {
    if (id.indexOf("lv") === 0) { this.level = Number(id.slice(2)); this.host.save("mines.level", this.level); this.start() }
    else if (id === "new") this.start();
};
Mines.prototype.press = function (x, y, button) {
    var i = this.cellAt(x, y); if (i < 0) return;
    if (button === 2) this.toggleFlag(i);
    else if (button === 1) { if (this.open[i]) this.chord(i) }
    else this.press_ = i;
};
Mines.prototype.release = function (x, y, button) {
    if (button !== 0) return;
    var i = this.cellAt(x, y), p = this.press_; this.press_ = -1;
    if (i >= 0 && i === p) this.click(i);
};
Mines.prototype.key = function (k) { if (k === "n" || k === "Enter" && this.state !== "playing") this.start() };
Mines.prototype.tick = function (dt) {
    if (this.state === "playing") {
        this.time += dt;
        var s = Math.floor(this.time); if (s !== this.lastSec) { this.lastSec = s; return true }
    }
    return this.state === "lost" && !this.shown;
};
Mines.prototype.draw = function (c) {
    var g = this.geom(), cs = g.cell;
    glass(c, g.x - 12, g.y - 12, g.w + 24, g.h + 24, 16);
    var boomAge = this.state === "lost" ? 1 : 0;
    for (var i = 0; i < this.w * this.h; i++) {
        var x = g.x + (i % this.w) * cs, y = g.y + Math.floor(i / this.w) * cs;
        var showMine = this.state === "lost" && this.mine[i] && !this.flag[i];
        if (this.open[i] || showMine) {
            c.fillStyle = i === this.boom ? "#a3202a" : ((i % this.w + Math.floor(i / this.w)) % 2 ? "#10283c" : "#132e44");
            c.fillRect(x, y, cs, cs);
            c.strokeStyle = "rgba(127,233,255,0.08)"; c.lineWidth = 1; c.strokeRect(x + 0.5, y + 0.5, cs - 1, cs - 1);
            if (showMine) seaMine(c, x + cs / 2, y + cs / 2, cs * 0.24);
            else if (this.num[i]) text(c, this.num[i], x + cs / 2, y + cs / 2 + 1, cs * 0.55, M_NUM[this.num[i]]);
        } else {
            var col = this.press_ === i ? "#2a7fae" : "#3fa9d6";
            gelRect(c, x + 1, y + 1, cs - 2, cs - 2, Math.max(3, cs * 0.16), col, "#0d4f73");
            if (this.flag[i]) {
                buoy(c, x + cs / 2, y + cs / 2, cs * 0.8);
                if (this.state === "lost" && !this.mine[i]) {
                    c.save(); c.strokeStyle = "#ffffff"; c.lineWidth = 2.5;
                    c.beginPath(); c.moveTo(x + cs * 0.22, y + cs * 0.22); c.lineTo(x + cs * 0.78, y + cs * 0.78); c.moveTo(x + cs * 0.78, y + cs * 0.22); c.lineTo(x + cs * 0.22, y + cs * 0.78); c.stroke(); c.restore();
                }
            }
        }
    }
    if (this.state === "ready") text(c, "Click any square to start. Right click to place a buoy on a mine.", DW / 2, DH - 18, 12, "#7f93a6", "center", "normal");
    else if (this.state === "playing") text(c, "Click a number whose mines are all marked to open around it", DW / 2, DH - 18, 12, "#7f93a6", "center", "normal");
};
Mines.prototype.drawOver = function (c) {
    if (this.state === "won") this.app.overlay(c, "All clear!", "Time " + clock(this.time) + (this.newBest ? " · a new best!" : ""), [["new", "Play again"]], "#5cff9a");
    else if (this.state === "lost" && this.shown) this.app.overlay(c, "Boom!", "You hit a mine.", [["new", "Try again"]], "#ff8a7a");
};
