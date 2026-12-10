// Deep Drift: a little submarine among drifting rocks. Turn, thrust and fire; big rocks
// break into smaller ones. The edges wrap around.
GAMES.push({
    info: {
        name: "Deep Drift", kind: "Arcade",
        icon: function (c, x, y, s) {
            ddRock(c, x - s * 0.22, y + s * 0.18, s * 0.2, [1, 0.8, 1.1, 0.9, 1, 0.75, 1.05, 0.9], 0.4);
            ddRock(c, x + s * 0.3, y - s * 0.25, s * 0.12, [1, 0.85, 1.1, 0.8, 1, 0.9, 1, 0.8], 1);
            ddShip(c, x + s * 0.12, y + s * 0.05, -0.9, s * 0.2, false);
        }
    },
    make: function (app) { return new Drift(app) }
});

function ddRock(c, x, y, r, shape, rot) {
    c.save(); c.translate(x, y); c.rotate(rot);
    c.beginPath();
    for (var i = 0; i < shape.length; i++) { var a = i / shape.length * Math.PI * 2; c.lineTo(Math.cos(a) * r * shape[i], Math.sin(a) * r * shape[i]) }
    c.closePath();
    var g = c.createRadialGradient(-r * 0.3, -r * 0.3, r * 0.1, 0, 0, r * 1.1);
    g.addColorStop(0, "#8a7a9a"); g.addColorStop(1, "#3a3248");
    c.fillStyle = g; c.fill(); c.lineWidth = 1.5; c.strokeStyle = "#c8b8e0"; c.stroke();
    c.restore();
}
function ddShip(c, x, y, a, s, flame) {
    c.save(); c.translate(x, y); c.rotate(a);
    if (flame) { c.beginPath(); c.moveTo(-s * 0.9, -s * 0.25); c.lineTo(-s * (1.4 + Math.random() * 0.4), 0); c.lineTo(-s * 0.9, s * 0.25); c.closePath(); c.fillStyle = "#7fe9ff"; c.fill() }
    // a rounded little sub, pointing right
    rr(c, -s * 0.9, -s * 0.42, s * 1.8, s * 0.84, s * 0.42);
    var g = c.createLinearGradient(0, -s * 0.42, 0, s * 0.42); g.addColorStop(0, "#fff2a8"); g.addColorStop(0.5, "#ffcf3a"); g.addColorStop(1, "#b47a00");
    c.fillStyle = g; c.fill(); c.lineWidth = 1.2; c.strokeStyle = "#6b4800"; c.stroke();
    rr(c, -s * 0.25, -s * 0.72, s * 0.6, s * 0.36, s * 0.12); c.fillStyle = "#ffcf3a"; c.fill(); c.stroke();
    circle(c, s * 0.35, 0, s * 0.2); c.fillStyle = "#bff0ff"; c.fill(); c.stroke();
    c.restore();
}

function Drift(app) {
    this.app = app; this.host = app.host;
    this.best = this.host.load("drift.best", 0);
    this.newGame(); this.state = "ready";
}
Drift.prototype.newGame = function () {
    this.score = 0; this.lives = 3; this.wave = 0; this.newBest = false; this.shots = []; this.bits = [];
    this.ship = { x: DW / 2, y: (TOP + DH) / 2, vx: 0, vy: 0, a: -Math.PI / 2, safe: 2 };
    this.held = {}; this.nextWave();
};
Drift.prototype.makeRock = function (x, y, size) {
    var shape = []; for (var i = 0; i < 10; i++) shape.push(0.75 + Math.random() * 0.4);
    var sp = (40 + Math.random() * 50) * (1 + this.wave * 0.08) * (size === 3 ? 1 : size === 2 ? 1.4 : 1.9), a = Math.random() * Math.PI * 2;
    return { x: x, y: y, vx: Math.cos(a) * sp, vy: Math.sin(a) * sp, size: size, r: [0, 16, 30, 52][size], shape: shape, rot: 0, spin: (Math.random() - 0.5) * 1.4 };
};
Drift.prototype.nextWave = function () {
    this.wave++; this.rocks = [];
    for (var i = 0; i < 2 + this.wave; i++) {
        var x, y; do { x = Math.random() * DW; y = TOP + Math.random() * (DH - TOP) } while (Math.hypot(x - this.ship.x, y - this.ship.y) < 200);
        this.rocks.push(this.makeRock(x, y, 3));
    }
    this.ship.safe = 2;
};
Drift.prototype.status = function () { return "Score " + this.score + "   ·   Wave " + this.wave + "   ·   Best " + this.best };
Drift.prototype.bar = function () { return [{ id: "pause", label: this.state === "paused" ? "Resume" : "Pause", disabled: this.state !== "playing" && this.state !== "paused" }, { id: "new", label: "New game" }] };
Drift.prototype.command = function (id) {
    if (id === "new" || id === "start") { this.newGame(); this.state = "playing" }
    else if (id === "pause") this.state = this.state === "paused" ? "playing" : (this.state === "playing" ? "paused" : this.state);
};
Drift.prototype.leave = function () { if (this.state === "playing") this.state = "paused" };
Drift.prototype.keyUp = function (k) {
    var map = { Left: "left", a: "left", Right: "right", d: "right", Up: "thrust", w: "thrust" };
    if (map[k]) delete this.held[map[k]];
    if (k === "Space") this.spaceDown = false;
};
Drift.prototype.key = function (k) {
    if (this.state === "ready" || this.state === "over") { if (k === "Space" || k === "Enter") this.command("start"); return }
    if (k === "p" || k === "Escape") { this.command("pause"); return }
    if (this.state !== "playing") return;
    var map = { Left: "left", a: "left", Right: "right", d: "right", Up: "thrust", w: "thrust" };
    if (map[k]) this.held[map[k]] = true;
    if (k === "Space" && !this.spaceDown) { this.spaceDown = true; this.fire() }
};
Drift.prototype.fire = function () {
    if (this.shots.length >= 6) return;
    var s = this.ship;
    this.shots.push({ x: s.x + Math.cos(s.a) * 18, y: s.y + Math.sin(s.a) * 18, vx: s.vx + Math.cos(s.a) * 520, vy: s.vy + Math.sin(s.a) * 520, life: 1.0 });
    this.host.sound("tick");
};
Drift.prototype.wrap = function (o, m) {
    m = m || 0;
    if (o.x < -m) o.x += DW + 2 * m; else if (o.x > DW + m) o.x -= DW + 2 * m;
    if (o.y < TOP - m) o.y += DH - TOP + 2 * m; else if (o.y > DH + m) o.y -= DH - TOP + 2 * m;
};
Drift.prototype.burst = function (x, y, col, n) { for (var i = 0; i < n; i++) { var a = Math.random() * 6.3, sp = 40 + Math.random() * 160; this.bits.push({ x: x, y: y, vx: Math.cos(a) * sp, vy: Math.sin(a) * sp, life: 0.6 + Math.random() * 0.4, col: col }) } };
Drift.prototype.tick = function (dt) {
    if (this.state !== "playing") return this.bits.length > 0;
    var s = this.ship;
    if (this.held.left) s.a -= 4.2 * dt;
    if (this.held.right) s.a += 4.2 * dt;
    if (this.held.thrust) { s.vx += Math.cos(s.a) * 340 * dt; s.vy += Math.sin(s.a) * 340 * dt }
    s.vx *= Math.pow(0.55, dt); s.vy *= Math.pow(0.55, dt);
    s.x += s.vx * dt; s.y += s.vy * dt; this.wrap(s);
    if (s.safe > 0) s.safe -= dt;
    for (var i = 0; i < this.shots.length; i++) { var sh = this.shots[i]; sh.x += sh.vx * dt; sh.y += sh.vy * dt; sh.life -= dt; this.wrap(sh) }
    this.shots = this.shots.filter(function (x) { return x.life > 0 });
    var born = [];
    for (i = 0; i < this.rocks.length; i++) {
        var r = this.rocks[i]; r.x += r.vx * dt; r.y += r.vy * dt; r.rot += r.spin * dt; this.wrap(r, r.r);
        for (var j = 0; j < this.shots.length; j++) {
            if (Math.hypot(this.shots[j].x - r.x, this.shots[j].y - r.y) < r.r) {
                this.shots[j].life = 0; r.dead = true; this.score += [0, 100, 50, 20][r.size];
                this.burst(r.x, r.y, "#c8b8e0", 10 + r.size * 4); this.host.sound(r.size === 3 ? "drop" : "pop");
                if (r.size > 1) { born.push(this.makeRock(r.x, r.y, r.size - 1)); born.push(this.makeRock(r.x, r.y, r.size - 1)) }
                break;
            }
        }
        if (!r.dead && s.safe <= 0 && Math.hypot(s.x - r.x, s.y - r.y) < r.r + 12) this.crash();
    }
    this.rocks = this.rocks.filter(function (r) { return !r.dead }).concat(born);
    this.shots = this.shots.filter(function (x) { return x.life > 0 });
    for (i = 0; i < this.bits.length; i++) { var b = this.bits[i]; b.x += b.vx * dt; b.y += b.vy * dt; b.life -= dt }
    this.bits = this.bits.filter(function (b) { return b.life > 0 });
    if (!this.rocks.length) { this.host.sound("levelup"); this.nextWave() }
    return true;
};
Drift.prototype.crash = function () {
    var s = this.ship; this.burst(s.x, s.y, "#ffcf3a", 30); this.host.sound("boom"); this.lives--;
    if (this.lives <= 0) { this.state = "over"; if (this.score > this.best) { this.best = this.score; this.newBest = true; this.host.save("drift.best", this.best) } return }
    s.x = DW / 2; s.y = (TOP + DH) / 2; s.vx = s.vy = 0; s.a = -Math.PI / 2; s.safe = 2.5;
};
Drift.prototype.draw = function (c) {
    for (var i = 0; i < this.rocks.length; i++) { var r = this.rocks[i]; ddRock(c, r.x, r.y, r.r, r.shape, r.rot) }
    for (i = 0; i < this.shots.length; i++) { gelBall(c, this.shots[i].x, this.shots[i].y, 4, "#7fe9ff") }
    for (i = 0; i < this.bits.length; i++) { var b = this.bits[i]; c.globalAlpha = Math.max(0, b.life); c.fillStyle = b.col; c.fillRect(b.x - 2, b.y - 2, 4, 4) }
    c.globalAlpha = 1;
    var s = this.ship;
    if (this.state !== "over" && (s.safe <= 0 || Math.floor(s.safe * 8) % 2 === 0)) ddShip(c, s.x, s.y, s.a, 14, !!this.held.thrust);
    for (i = 0; i < this.lives; i++) ddShip(c, 30 + i * 36, DH - 22, -Math.PI / 2 + Math.PI / 2, 9, false);
    text(c, "← →  turn    ↑  thrust    Space  fire", DW - 20, DH - 18, 12, "#7f93a6", "right", "normal");
};
Drift.prototype.drawOver = function (c) {
    if (this.state === "ready") this.app.overlay(c, "Deep Drift", "Break up the drifting rocks. Don't let them touch you.", [["start", "Start"]]);
    else if (this.state === "paused") this.app.overlay(c, "Paused", "Score " + this.score, [["pause", "Resume"], ["new", "New game"]]);
    else if (this.state === "over") this.app.overlay(c, "Game over", "Score " + this.score + (this.newBest ? " · a new best!" : "") + "  ·  Wave " + this.wave, [["new", "Play again"]], "#ff8a7a");
};
