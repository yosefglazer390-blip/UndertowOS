// Bubble Burst: aim and shoot bubbles. Three or more of a colour touching pop, and any
// bubbles left hanging fall. The ceiling comes down every few shots.
GAMES.push({
    info: {
        name: "Bubble Burst", kind: "Puzzle shooter",
        icon: function (c, x, y, s) {
            var cols = ["#ff6f6f", "#ffcf3a", "#3fc8ff", "#5cff9a", "#b48cff"], r = s * 0.1;
            for (var row = 0; row < 3; row++) for (var k = 0; k < 4 - (row % 2); k++) gelBall(c, x - s * 0.33 + k * r * 2.1 + (row % 2) * r, y - s * 0.36 + row * r * 1.8, r, cols[(row * 2 + k) % 5]);
            gelBall(c, x, y + s * 0.34, r * 1.1, "#3fc8ff");
            c.strokeStyle = "rgba(255,255,255,0.5)"; c.lineWidth = 2; c.beginPath(); c.moveTo(x, y + s * 0.22); c.lineTo(x + s * 0.12, y - s * 0.02); c.stroke();
        }
    },
    make: function (app) { return new Bubbles(app) }
});

var BB_COLS = ["#ff6f6f", "#ffcf3a", "#3fc8ff", "#5cff9a", "#b48cff", "#ff9fd0"];
var BB_R = 20, BB_COLS_N = 16, BB_X0 = (DW - BB_COLS_N * BB_R * 2 - BB_R) / 2, BB_ROWH = BB_R * 1.74;

function Bubbles(app) {
    this.app = app; this.host = app.host;
    this.best = this.host.load("bubbles.best", 0);
    this.start();
}
Bubbles.prototype.start = function () {
    this.grid = {};           // "row,col" → colour index
    this.ceil = 0; this.score = 0; this.shots = 0; this.state = "playing"; this.flying = null; this.falling = []; this.popping = []; this.newBest = false;
    this.ncol = 5;
    for (var r = 0; r < 6; r++) for (var c = 0; c < this.rowLen(r); c++) this.grid[r + "," + c] = Math.floor(Math.random() * this.ncol);
    this.aim = -Math.PI / 2;
    this.cur = this.pick(); this.next = this.pick();
};
Bubbles.prototype.rowLen = function (r) { return (r % 2) ? BB_COLS_N - 1 : BB_COLS_N };
Bubbles.prototype.top = function () { return TOP + 14 + this.ceil * BB_ROWH };
Bubbles.prototype.pos = function (r, c) { return { x: BB_X0 + BB_R + c * BB_R * 2 + ((r % 2) ? BB_R : 0), y: this.top() + BB_R + r * BB_ROWH } };
Bubbles.prototype.colorsLeft = function () { var s = {}; for (var k in this.grid) s[this.grid[k]] = 1; return Object.keys(s).map(Number) };
Bubbles.prototype.pick = function () { var left = this.colorsLeft(); if (!left.length) return Math.floor(Math.random() * this.ncol); return left[Math.floor(Math.random() * left.length)] };
Bubbles.prototype.neighbours = function (r, c) {
    var odd = r % 2, d = odd ? [[0, -1], [0, 1], [-1, 0], [-1, 1], [1, 0], [1, 1]] : [[0, -1], [0, 1], [-1, -1], [-1, 0], [1, -1], [1, 0]];
    return d.map(function (x) { return [r + x[0], c + x[1]] });
};
Bubbles.prototype.shooter = function () { return { x: DW / 2, y: DH - 52 } };
Bubbles.prototype.deadLine = function () { return DH - 110 };
Bubbles.prototype.status = function () { return "Score " + this.score + "   ·   Best " + this.best + "   ·   Ceiling drops in " + (6 - this.shots % 6) };
Bubbles.prototype.bar = function () { return [{ id: "new", label: "New game" }] };
Bubbles.prototype.command = function (id) { if (id === "new") this.start() };
Bubbles.prototype.move = function (x, y) {
    var s = this.shooter(), a = Math.atan2(y - s.y, x - s.x);
    a = Math.max(-Math.PI + 0.12, Math.min(-0.12, a));
    if (Math.abs(a - this.aim) > 0.002) { this.aim = a; return true } return false;
};
Bubbles.prototype.key = function (k) {
    if (k === "Left") this.aim = Math.max(-Math.PI + 0.12, this.aim - 0.05);
    else if (k === "Right") this.aim = Math.min(-0.12, this.aim + 0.05);
    else if (k === "Space" || k === "Up") this.shoot();
};
Bubbles.prototype.press = function (x, y, b) { if (b === 0) { this.move(x, y); this.shoot() } };
Bubbles.prototype.shoot = function () {
    if (this.state !== "playing" || this.flying) return;
    var s = this.shooter();
    this.flying = { x: s.x, y: s.y, vx: Math.cos(this.aim) * 900, vy: Math.sin(this.aim) * 900, col: this.cur };
    this.cur = this.next; this.next = this.pick(); this.host.sound("move");
};
// find the free grid cell nearest to (x, y)
Bubbles.prototype.snap = function (x, y) {
    var r = Math.max(0, Math.round((y - this.top() - BB_R) / BB_ROWH)), best = null, bd = 1e9;
    for (var rr2 = Math.max(0, r - 1); rr2 <= r + 1; rr2++) for (var c = 0; c < this.rowLen(rr2); c++) {
        if (this.grid[rr2 + "," + c] !== undefined) continue;
        var p = this.pos(rr2, c), d = (p.x - x) * (p.x - x) + (p.y - y) * (p.y - y);
        if (d < bd) { bd = d; best = [rr2, c] }
    }
    return best;
};
Bubbles.prototype.land = function (f) {
    var cell = this.snap(f.x, f.y); this.flying = null; if (!cell) return;
    var key = cell[0] + "," + cell[1]; this.grid[key] = f.col;
    // flood the same colour
    var same = [key], seen = {}, stack = [cell]; seen[key] = 1;
    while (stack.length) {
        var cur = stack.pop(), nb = this.neighbours(cur[0], cur[1]);
        for (var i = 0; i < nb.length; i++) { var k = nb[i][0] + "," + nb[i][1]; if (!seen[k] && this.grid[k] === f.col) { seen[k] = 1; same.push(k); stack.push(nb[i]) } }
    }
    if (same.length >= 3) {
        var self = this;
        same.forEach(function (k) { var rc = k.split(",").map(Number), p = self.pos(rc[0], rc[1]); self.popping.push({ x: p.x, y: p.y, col: self.grid[k], t: 0 }); delete self.grid[k] });
        this.score += same.length * 10; this.host.sound("pop");
        this.dropLoose();
    } else this.host.sound("drop");
    this.shots++;
    if (this.shots % 6 === 0) { this.lowerCeiling() }
    if (!Object.keys(this.grid).length) { this.score += 500; this.host.sound("bigline"); this.refill() }
    this.check();
};
Bubbles.prototype.dropLoose = function () {
    var attached = {}, stack = [];
    for (var c = 0; c < BB_COLS_N; c++) if (this.grid["0," + c] !== undefined) { attached["0," + c] = 1; stack.push([0, c]) }
    while (stack.length) { var cur = stack.pop(), nb = this.neighbours(cur[0], cur[1]); for (var i = 0; i < nb.length; i++) { var k = nb[i][0] + "," + nb[i][1]; if (!attached[k] && this.grid[k] !== undefined) { attached[k] = 1; stack.push(nb[i]) } } }
    var n = 0;
    for (var key in this.grid) if (!attached[key]) {
        var rc = key.split(",").map(Number), p = this.pos(rc[0], rc[1]);
        this.falling.push({ x: p.x, y: p.y, vx: (Math.random() - 0.5) * 120, vy: -60 - Math.random() * 80, col: this.grid[key] }); delete this.grid[key]; n++;
    }
    if (n) { this.score += n * 20; this.host.sound("line") }
};
Bubbles.prototype.lowerCeiling = function () { this.ceil++; this.host.sound("slide") };  // the whole roof comes down a row
Bubbles.prototype.refill = function () { for (var r = 0; r < 5; r++) for (var c = 0; c < this.rowLen(r); c++) this.grid[r + "," + c] = Math.floor(Math.random() * this.ncol) };
Bubbles.prototype.check = function () {
    for (var k in this.grid) {
        var rc = k.split(",").map(Number);
        if (this.pos(rc[0], rc[1]).y + BB_R > this.deadLine()) {
            this.state = "over"; this.host.sound("lose");
            if (this.score > this.best) { this.best = this.score; this.newBest = true; this.host.save("bubbles.best", this.best) }
            return;
        }
    }
};
Bubbles.prototype.tick = function (dt) {
    var busy = false;
    if (this.flying) {
        busy = true;
        var f = this.flying, steps = 6;
        for (var s = 0; s < steps && this.flying; s++) {
            f.x += f.vx * dt / steps; f.y += f.vy * dt / steps;
            var minX = BB_X0 + BB_R, maxX = BB_X0 + BB_COLS_N * BB_R * 2 + BB_R - BB_R;
            if (f.x < minX) { f.x = minX; f.vx = Math.abs(f.vx); this.host.sound("tick") }
            if (f.x > maxX) { f.x = maxX; f.vx = -Math.abs(f.vx); this.host.sound("tick") }
            if (f.y < this.top() + BB_R) { this.land(f); break }
            for (var k in this.grid) {
                var rc = k.split(",").map(Number), p = this.pos(rc[0], rc[1]);
                if ((p.x - f.x) * (p.x - f.x) + (p.y - f.y) * (p.y - f.y) < (BB_R * 1.7) * (BB_R * 1.7)) { this.land(f); break }
            }
        }
    }
    if (this.falling.length) { busy = true; for (var i = 0; i < this.falling.length; i++) { var b = this.falling[i]; b.vy += 1400 * dt; b.x += b.vx * dt; b.y += b.vy * dt } this.falling = this.falling.filter(function (b) { return b.y < DH + 40 }) }
    if (this.popping.length) { busy = true; this.popping.forEach(function (p) { p.t += dt / 0.25 }); this.popping = this.popping.filter(function (p) { return p.t < 1 }) }
    return busy;
};
Bubbles.prototype.draw = function (c) {
    var x0 = BB_X0 - 10, w = BB_COLS_N * BB_R * 2 + BB_R + 20;
    glass(c, x0, TOP + 4, w, DH - TOP - 10, 16);
    c.fillStyle = "rgba(0,10,20,0.5)"; c.fillRect(x0 + 10, TOP + 14, w - 20, DH - TOP - 30);
    // the ceiling plate
    var g = c.createLinearGradient(0, TOP + 14, 0, this.top()); g.addColorStop(0, "#2a3a4a"); g.addColorStop(1, "#4a5a6a");
    if (this.top() > TOP + 14) { c.fillStyle = g; c.fillRect(x0 + 10, TOP + 14, w - 20, this.top() - TOP - 14) }
    c.strokeStyle = "rgba(255,110,110,0.45)"; c.lineWidth = 2; c.beginPath(); c.moveTo(x0 + 10, this.deadLine()); c.lineTo(x0 + w - 10, this.deadLine()); c.stroke();
    for (var k in this.grid) { var rc = k.split(",").map(Number), p = this.pos(rc[0], rc[1]); gelBall(c, p.x, p.y, BB_R - 1, BB_COLS[this.grid[k]]) }
    for (var i = 0; i < this.popping.length; i++) { var pp = this.popping[i]; c.save(); c.globalAlpha = 1 - pp.t; gelBall(c, pp.x, pp.y, (BB_R - 1) * (1 + pp.t * 0.6), BB_COLS[pp.col]); c.restore() }
    for (i = 0; i < this.falling.length; i++) gelBall(c, this.falling[i].x, this.falling[i].y, BB_R - 1, BB_COLS[this.falling[i].col]);
    // aim line (dots, bouncing off the walls once)
    var s = this.shooter();
    if (this.state === "playing") {
        var ax = s.x, ay = s.y, vx = Math.cos(this.aim), vy = Math.sin(this.aim), minX = BB_X0 + BB_R, maxX = BB_X0 + BB_COLS_N * BB_R * 2;
        c.fillStyle = "rgba(255,255,255,0.45)";
        for (var d = 0; d < 34; d++) {
            ax += vx * 16; ay += vy * 16;
            if (ax < minX) { ax = 2 * minX - ax; vx = -vx } if (ax > maxX) { ax = 2 * maxX - ax; vx = -vx }
            if (ay < this.top()) break;
            circle(c, ax, ay, 2.5); c.fill();
        }
    }
    if (this.flying) gelBall(c, this.flying.x, this.flying.y, BB_R - 1, BB_COLS[this.flying.col]);
    else if (this.state === "playing") gelBall(c, s.x, s.y, BB_R - 1, BB_COLS[this.cur]);
    gelBall(c, s.x + 70, s.y + 10, BB_R * 0.7, BB_COLS[this.next]);
    text(c, "next", s.x + 70, s.y + 34, 11, "#7f93a6", "center", "normal");
};
Bubbles.prototype.drawOver = function (c) { if (this.state === "over") this.app.overlay(c, "Too low!", "Score " + this.score + (this.newBest ? " · a new best!" : ""), [["new", "Play again"]], "#ff8a7a") };
