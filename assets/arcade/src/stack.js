// Coral Stack: falling blocks. Fill a whole row to clear it.
GAMES.push({
    info: {
        name: "Coral Stack", kind: "Arcade",
        icon: function (c, x, y, s) {
            var u = s * 0.2, cells = [[0, 3, "#ff6f6f"], [1, 3, "#ff6f6f"], [1, 2, "#ff6f6f"], [2, 2, "#ff6f6f"], [2, 3, "#ffcf3a"], [3, 3, "#ffcf3a"],
                [3, 2, "#ffcf3a"], [3, 1, "#ffcf3a"], [1, 0, "#b48cff"], [1, 1, "#b48cff"], [0, 1, "#b48cff"], [2, 1, "#b48cff"]];
            for (var i = 0; i < cells.length; i++) gelRect(c, x - 2 * u + cells[i][0] * u, y - 2 * u + cells[i][1] * u, u - 1, u - 1, 4, cells[i][2]);
        }
    },
    make: function (app) { return new Stack(app) }
});

var S_W = 10, S_H = 20;
var S_PIECES = {
    I: { col: "#38e3d6", cells: [[0, 1], [1, 1], [2, 1], [3, 1]], size: 4 },
    O: { col: "#ffcf3a", cells: [[1, 0], [2, 0], [1, 1], [2, 1]], size: 4 },
    T: { col: "#b48cff", cells: [[1, 0], [0, 1], [1, 1], [2, 1]], size: 3 },
    S: { col: "#5cff9a", cells: [[1, 0], [2, 0], [0, 1], [1, 1]], size: 3 },
    Z: { col: "#ff6f6f", cells: [[0, 0], [1, 0], [1, 1], [2, 1]], size: 3 },
    J: { col: "#4a90ff", cells: [[0, 0], [0, 1], [1, 1], [2, 1]], size: 3 },
    L: { col: "#ff9f43", cells: [[2, 0], [0, 1], [1, 1], [2, 1]], size: 3 }
};
var S_KICKS = [[0, 0], [-1, 0], [1, 0], [0, -1], [-2, 0], [2, 0], [-1, -1], [1, -1]];

function Stack(app) {
    this.app = app; this.host = app.host;
    this.best = this.host.load("stack.best", 0);
    this.reset(); this.state = "ready";
}
Stack.prototype.reset = function () {
    this.board = []; for (var i = 0; i < S_W * S_H; i++) this.board.push(null);
    this.bag = []; this.queue = []; this.hold = null; this.canHold = true;
    this.score = 0; this.lines = 0; this.level = 1; this.fallT = 0; this.lockT = 0; this.lockMoves = 0;
    this.clearing = null; this.piece = null; this.newBest = false; this.flashT = 0;
    for (var k = 0; k < 4; k++) this.queue.push(this.fromBag());
};
Stack.prototype.fromBag = function () { if (!this.bag.length) this.bag = shuffle(["I", "O", "T", "S", "Z", "J", "L"]); return this.bag.pop() };
Stack.prototype.cellsOf = function (p) {
    var P = S_PIECES[p.k], out = [];
    for (var i = 0; i < 4; i++) {
        var x = P.cells[i][0], y = P.cells[i][1], n = P.size - 1;
        for (var r = 0; r < p.rot; r++) { var t = x; x = n - y; y = t }      // turn clockwise
        out.push([p.x + x, p.y + y]);
    }
    return out;
};
Stack.prototype.fits = function (p) {
    var cs = this.cellsOf(p);
    for (var i = 0; i < 4; i++) {
        var x = cs[i][0], y = cs[i][1];
        if (x < 0 || x >= S_W || y >= S_H) return false;
        if (y >= 0 && this.board[y * S_W + x]) return false;
    }
    return true;
};
Stack.prototype.spawn = function (k) {
    k = k || this.queue.shift(); if (this.queue.length < 4) this.queue.push(this.fromBag());
    this.piece = { k: k, rot: 0, x: k === "O" ? 3 : 3, y: k === "I" ? -1 : 0 };
    this.fallT = 0; this.lockT = 0; this.lockMoves = 0;
    if (!this.fits(this.piece)) { this.piece.y--; if (!this.fits(this.piece)) this.gameOver() }
};
Stack.prototype.speed = function () { return Math.max(0.05, 0.8 * Math.pow(0.84, this.level - 1)) };
Stack.prototype.tryMove = function (dx, dy) {
    var p = { k: this.piece.k, rot: this.piece.rot, x: this.piece.x + dx, y: this.piece.y + dy };
    if (!this.fits(p)) return false;
    this.piece = p;
    if (this.onGround() && this.lockMoves < 15) { this.lockT = 0; this.lockMoves++ }
    return true;
};
Stack.prototype.rotate = function (dir) {
    for (var i = 0; i < S_KICKS.length; i++) {
        var p = { k: this.piece.k, rot: (this.piece.rot + dir + 4) % 4, x: this.piece.x + S_KICKS[i][0] * (dir > 0 ? 1 : -1), y: this.piece.y + S_KICKS[i][1] };
        if (this.fits(p)) { this.piece = p; if (this.lockMoves < 15) { this.lockT = 0; this.lockMoves++ } this.host.sound("rotate"); return true }
    }
    return false;
};
Stack.prototype.onGround = function () { return !this.fits({ k: this.piece.k, rot: this.piece.rot, x: this.piece.x, y: this.piece.y + 1 }) };
Stack.prototype.ghostY = function () { var p = { k: this.piece.k, rot: this.piece.rot, x: this.piece.x, y: this.piece.y }; while (this.fits({ k: p.k, rot: p.rot, x: p.x, y: p.y + 1 })) p.y++; return p.y };
Stack.prototype.hardDrop = function () { var d = this.ghostY() - this.piece.y; this.piece.y += d; this.score += d * 2; this.lock() };
Stack.prototype.lock = function () {
    var cs = this.cellsOf(this.piece), col = S_PIECES[this.piece.k].col, above = false;
    for (var i = 0; i < 4; i++) { if (cs[i][1] < 0) above = true; else this.board[cs[i][1] * S_W + cs[i][0]] = col }
    this.piece = null; this.canHold = true;
    if (above) { this.gameOver(); return }
    var full = [];
    for (var y = 0; y < S_H; y++) { var f = true; for (var x = 0; x < S_W; x++) if (!this.board[y * S_W + x]) { f = false; break } if (f) full.push(y) }
    if (full.length) {
        this.clearing = { rows: full, t: 0 };
        this.host.sound(full.length === 4 ? "bigline" : "line");
    } else { this.host.sound("drop"); this.spawn() }
};
Stack.prototype.finishClear = function () {
    var rows = this.clearing.rows; this.clearing = null;
    for (var i = 0; i < rows.length; i++) { this.board.splice(rows[i] * S_W, S_W); for (var x = 0; x < S_W; x++) this.board.unshift(null) }
    this.score += [0, 100, 300, 500, 800][rows.length] * this.level;
    var oldLevel = this.level;
    this.lines += rows.length; this.level = 1 + Math.floor(this.lines / 10);
    if (this.level > oldLevel) { this.host.sound("levelup"); this.flashT = 1 }
    this.spawn();
};
Stack.prototype.doHold = function () {
    if (!this.canHold || !this.piece) return;
    var k = this.piece.k; this.canHold = false;
    if (this.hold) { var h = this.hold; this.hold = k; this.spawn(h) } else { this.hold = k; this.spawn() }
    this.canHold = false; this.host.sound("move");
};
Stack.prototype.gameOver = function () {
    this.state = "over"; this.piece = null;
    if (this.score > this.best) { this.best = this.score; this.newBest = true; this.host.save("stack.best", this.best) }
    this.host.sound("lose");
};
Stack.prototype.begin = function () { this.reset(); this.state = "playing"; this.spawn() };

Stack.prototype.status = function () { return "Best " + this.best };
Stack.prototype.bar = function () {
    return [{ id: "pause", label: this.state === "paused" ? "Resume" : "Pause", disabled: this.state !== "playing" && this.state !== "paused" }, { id: "new", label: "New game" }];
};
Stack.prototype.command = function (id) {
    if (id === "new" || id === "start") this.begin();
    else if (id === "pause") this.state = this.state === "paused" ? "playing" : (this.state === "playing" ? "paused" : this.state);
};
Stack.prototype.leave = function () { if (this.state === "playing") this.state = "paused" };
Stack.prototype.key = function (k) {
    if (this.state === "ready" || this.state === "over") { if (k === "Space" || k === "Enter") this.begin(); return }
    if (k === "p" || k === "Escape") { this.command("pause"); return }
    if (this.state !== "playing" || !this.piece || this.clearing) return;
    if (k === "Left" || k === "a") { if (this.tryMove(-1, 0)) this.host.sound("tick") }
    else if (k === "Right" || k === "d") { if (this.tryMove(1, 0)) this.host.sound("tick") }
    else if (k === "Down" || k === "s") { if (this.tryMove(0, 1)) { this.score += 1; this.fallT = 0 } }
    else if (k === "Up" || k === "x" || k === "w") this.rotate(1);
    else if (k === "z" || k === "Ctrl") this.rotate(-1);
    else if (k === "Space") this.hardDrop();
    else if (k === "c" || k === "Shift") this.doHold();
};
Stack.prototype.tick = function (dt) {
    if (this.flashT > 0) this.flashT = Math.max(0, this.flashT - dt);
    if (this.state !== "playing") return this.flashT > 0;
    if (this.clearing) { this.clearing.t += dt; if (this.clearing.t >= 0.3) this.finishClear(); return true }
    if (!this.piece) return true;
    if (this.onGround()) {
        this.lockT += dt;
        if (this.lockT >= 0.5) this.lock();
    } else {
        this.fallT += dt;
        while (this.piece && this.fallT >= this.speed()) { this.fallT -= this.speed(); if (!this.tryMove(0, 1)) break }
    }
    return true;
};
Stack.prototype.mini = function (c, k, cx, cy, u) {
    if (!k) return;
    var P = S_PIECES[k], minx = 9, maxx = -9, miny = 9, maxy = -9;
    for (var i = 0; i < 4; i++) { minx = Math.min(minx, P.cells[i][0]); maxx = Math.max(maxx, P.cells[i][0]); miny = Math.min(miny, P.cells[i][1]); maxy = Math.max(maxy, P.cells[i][1]) }
    var w = (maxx - minx + 1) * u, h = (maxy - miny + 1) * u;
    for (i = 0; i < 4; i++) gelRect(c, cx - w / 2 + (P.cells[i][0] - minx) * u, cy - h / 2 + (P.cells[i][1] - miny) * u, u - 1, u - 1, 4, P.col);
};
Stack.prototype.draw = function (c) {
    var u = 29, bw = S_W * u, bh = S_H * u, bx = (DW - bw) / 2, by = TOP + (DH - TOP - bh) / 2 + 2;
    glass(c, bx - 10, by - 10, bw + 20, bh + 20, 14);
    c.fillStyle = "rgba(0,8,16,0.7)"; c.fillRect(bx, by, bw, bh);
    c.strokeStyle = "rgba(127,233,255,0.06)"; c.lineWidth = 1;
    for (var gx = 1; gx < S_W; gx++) { c.beginPath(); c.moveTo(bx + gx * u + 0.5, by); c.lineTo(bx + gx * u + 0.5, by + bh); c.stroke() }
    for (var gy = 1; gy < S_H; gy++) { c.beginPath(); c.moveTo(bx, by + gy * u + 0.5); c.lineTo(bx + bw, by + gy * u + 0.5); c.stroke() }
    var clearRows = {}; if (this.clearing) for (var r = 0; r < this.clearing.rows.length; r++) clearRows[this.clearing.rows[r]] = true;
    for (var i = 0; i < S_W * S_H; i++) {
        var col = this.board[i]; if (!col) continue;
        var y = Math.floor(i / S_W);
        if (clearRows[y]) {
            var t = this.clearing.t / 0.3;
            c.save(); c.globalAlpha = 1 - t * 0.8;
            gelRect(c, bx + (i % S_W) * u + 1, by + y * u + 1, u - 2, u - 2, 5, mix(col, "#ffffff", Math.min(1, t * 2)));
            c.restore();
        } else gelRect(c, bx + (i % S_W) * u + 1, by + y * u + 1, u - 2, u - 2, 5, col);
    }
    if (this.piece && this.state !== "ready") {
        var gyy = this.ghostY(), P = S_PIECES[this.piece.k];
        var ghost = this.cellsOf({ k: this.piece.k, rot: this.piece.rot, x: this.piece.x, y: gyy });
        for (i = 0; i < 4; i++) if (ghost[i][1] >= 0) {
            rr(c, bx + ghost[i][0] * u + 2, by + ghost[i][1] * u + 2, u - 4, u - 4, 5);
            c.strokeStyle = P.col; c.globalAlpha = 0.45; c.lineWidth = 2; c.stroke(); c.globalAlpha = 1;
        }
        var cs = this.cellsOf(this.piece);
        for (i = 0; i < 4; i++) if (cs[i][1] >= 0) gelRect(c, bx + cs[i][0] * u + 1, by + cs[i][1] * u + 1, u - 2, u - 2, 5, P.col);
    }
    // side panels
    var lx = bx - 190, rx = bx + bw + 30;
    glass(c, lx, by, 160, 120, 14); text(c, "Hold", lx + 80, by + 22, 14, "#a3b1c0");
    c.save(); if (!this.canHold) c.globalAlpha = 0.4; this.mini(c, this.hold, lx + 80, by + 72, 24); c.restore();
    glass(c, lx, by + 140, 160, 200, 14);
    var rows = [["Score", this.score], ["Lines", this.lines], ["Level", this.level]];
    for (i = 0; i < 3; i++) { text(c, rows[i][0], lx + 80, by + 166 + i * 60, 13, "#a3b1c0", "center", "normal"); text(c, rows[i][1], lx + 80, by + 190 + i * 60, 24, i === 2 && this.flashT > 0 ? "#ffe14a" : "#ffffff") }
    glass(c, rx, by, 160, 330, 14); text(c, "Next", rx + 80, by + 22, 14, "#a3b1c0");
    for (i = 0; i < 3; i++) { c.save(); if (i) c.globalAlpha = 0.75; this.mini(c, this.queue[i], rx + 80, by + 80 + i * 90, i ? 20 : 26); c.restore() }
    var keys = ["← →  move", "↑  turn", "↓  faster", "Space  drop", "C  hold", "P  pause"];
    for (i = 0; i < keys.length; i++) text(c, keys[i], rx + 14, by + 360 + i * 22, 12, "#7f93a6", "left", "normal");
    this.geomBoard = { x: bx, y: by, w: bw, h: bh };
};
Stack.prototype.drawOver = function (c) {
    if (this.state === "ready") this.app.overlay(c, "Coral Stack", "Fill a row to clear it. Press Space to start.", [["start", "Start"]]);
    else if (this.state === "paused") this.app.overlay(c, "Paused", "Score " + this.score, [["pause", "Resume"], ["new", "New game"]]);
    else if (this.state === "over") this.app.overlay(c, "Game over", "Score " + this.score + (this.newBest ? " · a new best!" : "") + "  ·  Lines " + this.lines, [["new", "Play again"]], "#ff8a7a");
};
