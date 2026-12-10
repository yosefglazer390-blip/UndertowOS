// Eel: steer the eel to the pearls. It grows with each one; don't bump into walls or yourself.
GAMES.push({
    info: {
        name: "Eel", kind: "Arcade",
        icon: function (c, x, y, s) {
            var pts = [[-0.38, 0.3], [-0.2, 0.3], [-0.02, 0.3], [-0.02, 0.12], [-0.02, -0.06], [0.16, -0.06], [0.34, -0.06]];
            for (var i = 0; i < pts.length; i++) gelBall(c, x + pts[i][0] * s, y + pts[i][1] * s, s * (0.085 + i * 0.006), mix("#1fb58f", "#7fffd0", i / 6));
            gelBall(c, x + 0.3 * s, y - 0.32 * s, s * 0.07, "#f5f0ff");
        }
    },
    make: function (app) { return new Eel(app) }
});

var EEL_W = 28, EEL_H = 18;

function Eel(app) {
    this.app = app; this.host = app.host;
    this.best = this.host.load("eel.best", 0);
    this.speedPick = this.host.load("eel.speed", 1);
    this.reset(); this.state = "ready";
}
Eel.prototype.reset = function () {
    var mx = Math.floor(EEL_W / 2), my = Math.floor(EEL_H / 2);
    this.body = [[mx, my], [mx - 1, my], [mx - 2, my], [mx - 3, my]];
    this.dir = [1, 0]; this.turns = []; this.score = 0; this.t = 0; this.grow = 0; this.newBest = false; this.bonus = null; this.eaten = 0;
    this.placeFood();
};
Eel.prototype.free = function (x, y) { for (var i = 0; i < this.body.length; i++) if (this.body[i][0] === x && this.body[i][1] === y) return false; return true };
Eel.prototype.placeFood = function () {
    var x, y; do { x = Math.floor(Math.random() * EEL_W); y = Math.floor(Math.random() * EEL_H) } while (!this.free(x, y));
    this.food = [x, y];
};
Eel.prototype.step = function () { return [0.16, 0.11, 0.075][this.speedPick] * Math.max(0.55, 1 - this.eaten * 0.01) };
Eel.prototype.status = function () { return "Score " + this.score + "   ·   Best " + this.best };
Eel.prototype.bar = function () {
    var self = this;
    return ["Slow", "Normal", "Fast"].map(function (n, i) { return { id: "sp" + i, label: n, on: self.speedPick === i } })
        .concat([{ id: "pause", label: this.state === "paused" ? "Resume" : "Pause", disabled: this.state !== "playing" && this.state !== "paused" }, { id: "new", label: "New game" }]);
};
Eel.prototype.command = function (id) {
    if (id.indexOf("sp") === 0) { this.speedPick = Number(id.slice(2)); this.host.save("eel.speed", this.speedPick) }
    else if (id === "new" || id === "start") { this.reset(); this.state = "playing" }
    else if (id === "pause") this.state = this.state === "paused" ? "playing" : (this.state === "playing" ? "paused" : this.state);
};
Eel.prototype.leave = function () { if (this.state === "playing") this.state = "paused" };
Eel.prototype.key = function (k) {
    if (this.state !== "playing") { if (k === "Space" || k === "Enter") this.command(this.state === "paused" ? "pause" : "start"); else if (this.state === "paused" && (k === "p" || k === "Escape")) this.command("pause"); return }
    if (k === "p" || k === "Escape") { this.command("pause"); return }
    var d = { Left: [-1, 0], a: [-1, 0], Right: [1, 0], d: [1, 0], Up: [0, -1], w: [0, -1], Down: [0, 1], s: [0, 1] }[k];
    if (!d) return;
    var last = this.turns.length ? this.turns[this.turns.length - 1] : this.dir;
    if (d[0] === -last[0] && d[1] === -last[1]) return;     // can't turn straight back
    if (d[0] === last[0] && d[1] === last[1]) return;
    if (this.turns.length < 3) this.turns.push(d);
};
Eel.prototype.tick = function (dt) {
    if (this.state !== "playing") return false;
    this.t += dt;
    if (this.bonus) { this.bonus.life -= dt; if (this.bonus.life <= 0) this.bonus = null }
    while (this.t >= this.step()) {
        this.t -= this.step();
        if (this.turns.length) this.dir = this.turns.shift();
        var h = this.body[0], nx = h[0] + this.dir[0], ny = h[1] + this.dir[1];
        var tail = this.body[this.body.length - 1];
        var hitsSelf = !this.free(nx, ny) && !(this.grow === 0 && nx === tail[0] && ny === tail[1]);
        if (nx < 0 || ny < 0 || nx >= EEL_W || ny >= EEL_H || hitsSelf) { this.die(); return true }
        this.body.unshift([nx, ny]);
        if (this.grow > 0) this.grow--; else this.body.pop();
        if (nx === this.food[0] && ny === this.food[1]) {
            this.score += 10; this.grow += 2; this.eaten++; this.host.sound("pop"); this.placeFood();
            if (this.eaten % 5 === 0) { var bx, by; do { bx = Math.floor(Math.random() * EEL_W); by = Math.floor(Math.random() * EEL_H) } while (!this.free(bx, by) || (bx === this.food[0] && by === this.food[1])); this.bonus = { x: bx, y: by, life: 6 } }
        }
        if (this.bonus && nx === this.bonus.x && ny === this.bonus.y) { this.score += 50; this.grow += 3; this.bonus = null; this.host.sound("line") }
    }
    return true;
};
Eel.prototype.die = function () {
    this.state = "over"; this.host.sound("lose");
    if (this.score > this.best) { this.best = this.score; this.newBest = true; this.host.save("eel.best", this.best) }
};
Eel.prototype.geom = function () { var cell = 30, w = cell * EEL_W, h = cell * EEL_H; return { cell: cell, x: (DW - w) / 2, y: TOP + (DH - TOP - h) / 2 + 2, w: w, h: h } };
Eel.prototype.draw = function (c) {
    var g = this.geom(), cs = g.cell;
    glass(c, g.x - 10, g.y - 10, g.w + 20, g.h + 20, 14);
    var bg = c.createLinearGradient(0, g.y, 0, g.y + g.h); bg.addColorStop(0, "#0d3a4f"); bg.addColorStop(1, "#06202e");
    c.fillStyle = bg; c.fillRect(g.x, g.y, g.w, g.h);
    c.fillStyle = "rgba(127,233,255,0.05)";
    for (var y = 0; y < EEL_H; y++) for (var x = 0; x < EEL_W; x++) if ((x + y) % 2) c.fillRect(g.x + x * cs, g.y + y * cs, cs, cs);
    // sand and weeds along the bottom, just for looks
    c.fillStyle = "rgba(255,220,150,0.06)"; c.fillRect(g.x, g.y + g.h - 8, g.w, 8);
    // the pearl
    var pulse = 1 + Math.sin(this.app.t * 6) * 0.08;
    gelBall(c, g.x + this.food[0] * cs + cs / 2, g.y + this.food[1] * cs + cs / 2, cs * 0.33 * pulse, "#f2ecff");
    if (this.bonus) {
        c.save(); c.globalAlpha = Math.min(1, this.bonus.life);
        gelBall(c, g.x + this.bonus.x * cs + cs / 2, g.y + this.bonus.y * cs + cs / 2, cs * 0.4 * pulse, "#ffcf3a");
        c.restore();
    }
    // the eel, tail first
    var n = this.body.length;
    for (var i = n - 1; i >= 0; i--) {
        var b = this.body[i], k = i / Math.max(1, n - 1);
        var r = cs * (0.46 - k * 0.16);
        gelBall(c, g.x + b[0] * cs + cs / 2, g.y + b[1] * cs + cs / 2, r, mix("#7fffd0", "#127a6a", k));
    }
    // eyes
    var h = this.body[0], hx = g.x + h[0] * cs + cs / 2, hy = g.y + h[1] * cs + cs / 2, px = -this.dir[1], py = this.dir[0];
    for (var e = -1; e <= 1; e += 2) {
        circle(c, hx + px * e * cs * 0.18 + this.dir[0] * 4, hy + py * e * cs * 0.18 + this.dir[1] * 4, cs * 0.1); c.fillStyle = "#fff"; c.fill();
        circle(c, hx + px * e * cs * 0.18 + this.dir[0] * 6, hy + py * e * cs * 0.18 + this.dir[1] * 6, cs * 0.05); c.fillStyle = "#04121e"; c.fill();
    }
};
Eel.prototype.drawOver = function (c) {
    if (this.state === "ready") this.app.overlay(c, "Eel", "Arrow keys steer. Eat pearls, gold ones are worth more.", [["start", "Start"]]);
    else if (this.state === "paused") this.app.overlay(c, "Paused", "Score " + this.score, [["pause", "Resume"], ["new", "New game"]]);
    else if (this.state === "over") this.app.overlay(c, "Bonk!", "Score " + this.score + (this.newBest ? " · a new best!" : ""), [["new", "Play again"]], "#ff8a7a");
};
