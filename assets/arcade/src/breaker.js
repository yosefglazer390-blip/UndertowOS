// Reef Breaker: bounce the pearl off your paddle and break all the coral.
GAMES.push({
    info: {
        name: "Reef Breaker", kind: "Arcade",
        icon: function (c, x, y, s) {
            var cols = ["#ff6f6f", "#ff9f43", "#ffcf3a", "#5cff9a"];
            for (var r = 0; r < 3; r++) for (var k = 0; k < 4; k++) gelRect(c, x - s * 0.46 + k * s * 0.235, y - s * 0.42 + r * s * 0.14, s * 0.22, s * 0.12, 4, cols[(r + k) % 4]);
            gelBall(c, x + s * 0.05, y + s * 0.12, s * 0.07, "#f2ecff");
            gelRect(c, x - s * 0.2, y + s * 0.32, s * 0.4, s * 0.09, 6, "#3fc8ff");
        }
    },
    make: function (app) { return new Breaker(app) }
});

var BR_COLS = ["#ff6f6f", "#ff8f5a", "#ffb84a", "#ffe14a", "#9cff6a", "#5cff9a", "#38e3d6", "#4a90ff"];
var BR_X0 = 60, BR_X1 = 900, BR_Y0 = TOP + 20, BR_Y1 = DH - 8;
var BR_MAPS = [
    ["........", "########", "########", "########", "########", "########", "........"],
    ["#.#.#.#.#.", ".#.#.#.#.#", "#.#.#.#.#.", ".#.#.#.#.#", "#.#.#.#.#."],
    ["....##....", "...####...", "..######..", ".##SSSS##.", "..######..", "...####...", "....##...."],
    ["SSSSSSSSSS", "#........#", "#.######.#", "#.#....#.#", "#.######.#", "#........#"],
    ["##########", "#S#S#S#S#S", "##########", "S#S#S#S#S#", "##########", "#S#S#S#S#S"]
];

function Breaker(app) {
    this.app = app; this.host = app.host;
    this.best = this.host.load("breaker.best", 0);
    this.newGame(); this.state = "ready";
}
Breaker.prototype.newGame = function () { this.score = 0; this.lives = 3; this.level = 0; this.newBest = false; this.buildLevel() };
Breaker.prototype.buildLevel = function () {
    var map = BR_MAPS[this.level % BR_MAPS.length], cols = map[0].length, rows = map.length;
    var gap = 6, bw = (BR_X1 - BR_X0 - 40 - gap * (cols - 1)) / cols, bh = 26;
    this.bricks = [];
    for (var r = 0; r < rows; r++) for (var k = 0; k < cols; k++) {
        var ch = map[r][k]; if (ch === ".") continue;
        this.bricks.push({ x: BR_X0 + 20 + k * (bw + gap), y: BR_Y0 + 40 + r * (bh + gap), w: bw, h: bh, col: BR_COLS[r % BR_COLS.length], hp: ch === "S" ? 2 : 1, hit: 0 });
    }
    this.paddle = { x: (BR_X0 + BR_X1) / 2, w: 120, wide: 0 };
    this.balls = []; this.drops = []; this.slow = 0; this.serve();
};
Breaker.prototype.serve = function () { this.balls = [{ x: this.paddle.x, y: BR_Y1 - 60, vx: 0, vy: 0, stuck: true }] };
Breaker.prototype.speed = function () { return (380 + this.level * 30) * (this.slow > 0 ? 0.7 : 1) };
Breaker.prototype.launch = function () {
    for (var i = 0; i < this.balls.length; i++) { var b = this.balls[i]; if (b.stuck) { b.stuck = false; var a = -Math.PI / 2 + (Math.random() - 0.5) * 0.6; b.vx = Math.cos(a); b.vy = Math.sin(a); this.host.sound("move") } }
};
Breaker.prototype.status = function () { return "Score " + this.score + "   ·   Level " + (this.level + 1) + "   ·   Lives " + this.lives + "   ·   Best " + this.best };
Breaker.prototype.bar = function () { return [{ id: "pause", label: this.state === "paused" ? "Resume" : "Pause", disabled: this.state !== "playing" && this.state !== "paused" }, { id: "new", label: "New game" }] };
Breaker.prototype.command = function (id) {
    if (id === "new" || id === "start") { this.newGame(); this.state = "playing" }
    else if (id === "pause") this.state = this.state === "paused" ? "playing" : (this.state === "playing" ? "paused" : this.state);
    else if (id === "next") { this.state = "playing" }
};
Breaker.prototype.leave = function () { if (this.state === "playing") this.state = "paused" };
Breaker.prototype.key = function (k) {
    if (this.state === "ready" || this.state === "over") { if (k === "Space" || k === "Enter") this.command("start"); return }
    if (k === "p" || k === "Escape") { this.command("pause"); return }
    if (this.state !== "playing") return;
    if (k === "Space" || k === "Up") this.launch();
    if (k === "Left" || k === "a") this.hold = -1;
    if (k === "Right" || k === "d") this.hold = 1;
};
Breaker.prototype.keyUp = function (k) { if ((k === "Left" || k === "a") && this.hold < 0 || (k === "Right" || k === "d") && this.hold > 0) this.hold = 0 };
Breaker.prototype.clampPaddle = function () { var hw = this.paddle.w / 2; this.paddle.x = Math.max(BR_X0 + hw, Math.min(BR_X1 - hw, this.paddle.x)) };
Breaker.prototype.move = function (x) { if (this.state === "playing") { this.paddle.x = x; this.clampPaddle(); return true } return false };
Breaker.prototype.press = function (x) { if (this.state === "playing") { this.paddle.x = x; this.clampPaddle(); this.launch() } };
Breaker.prototype.tick = function (dt) {
    if (this.state !== "playing") return false;
    var p = this.paddle, py = BR_Y1 - 40;
    if (this.hold) { p.x += this.hold * 620 * dt; this.clampPaddle() }
    if (p.wide > 0) { p.wide -= dt; p.w = Math.min(180, p.w + dt * 300); if (p.wide <= 0) p.w = 120 }
    if (this.slow > 0) this.slow -= dt;
    var steps = 4, sp = this.speed() * dt / steps;
    for (var s = 0; s < steps; s++) {
        for (var i = 0; i < this.balls.length; i++) {
            var b = this.balls[i], r = 9;
            if (b.stuck) { b.x = p.x; b.y = py - r - 1; continue }
            b.x += b.vx * sp; b.y += b.vy * sp;
            if (b.x < BR_X0 + r) { b.x = BR_X0 + r; b.vx = Math.abs(b.vx); this.host.sound("tick") }
            if (b.x > BR_X1 - r) { b.x = BR_X1 - r; b.vx = -Math.abs(b.vx); this.host.sound("tick") }
            if (b.y < BR_Y0 + r) { b.y = BR_Y0 + r; b.vy = Math.abs(b.vy); this.host.sound("tick") }
            // paddle: where it hits decides the angle
            if (b.vy > 0 && b.y + r >= py && b.y + r <= py + 18 && b.x >= p.x - p.w / 2 - r && b.x <= p.x + p.w / 2 + r) {
                var off = (b.x - p.x) / (p.w / 2), a = -Math.PI / 2 + off * 1.05;
                b.vx = Math.cos(a); b.vy = Math.sin(a); b.y = py - r; this.host.sound("move");
            }
            // bricks
            for (var k = 0; k < this.bricks.length; k++) {
                var br = this.bricks[k];
                if (b.x + r < br.x || b.x - r > br.x + br.w || b.y + r < br.y || b.y - r > br.y + br.h) continue;
                var ox = Math.min(b.x + r - br.x, br.x + br.w - (b.x - r)), oy = Math.min(b.y + r - br.y, br.y + br.h - (b.y - r));
                if (ox < oy) b.vx = -b.vx; else b.vy = -b.vy;
                br.hp--; br.hit = 0.15;
                if (br.hp <= 0) {
                    this.bricks.splice(k, 1); this.score += 10 * (this.level + 1); this.host.sound("pop");
                    if (Math.random() < 0.12) this.drops.push({ x: br.x + br.w / 2, y: br.y + br.h / 2, kind: ["wide", "multi", "slow"][Math.floor(Math.random() * 3)] });
                } else this.host.sound("drop");
                break;
            }
        }
    }
    this.balls = this.balls.filter(function (b) { return b.y < BR_Y1 + 20 });
    if (!this.balls.length) {
        this.lives--; this.host.sound("lose");
        if (this.lives <= 0) { this.state = "over"; if (this.score > this.best) { this.best = this.score; this.newBest = true; this.host.save("breaker.best", this.best) } }
        else this.serve();
    }
    for (i = 0; i < this.drops.length; i++) {
        var d = this.drops[i]; d.y += 160 * dt;
        if (d.y >= py - 8 && d.y <= py + 18 && Math.abs(d.x - p.x) < p.w / 2 + 14) {
            d.y = 9999; this.host.sound("levelup");
            if (d.kind === "wide") p.wide = 12;
            else if (d.kind === "slow") this.slow = 10;
            else { var src = this.balls[0]; if (src && !src.stuck) for (var m = 0; m < 2; m++) { var an = Math.atan2(src.vy, src.vx) + (m ? 0.5 : -0.5); this.balls.push({ x: src.x, y: src.y, vx: Math.cos(an), vy: Math.sin(an) }) } }
        }
    }
    this.drops = this.drops.filter(function (d) { return d.y < BR_Y1 });
    for (k = 0; k < this.bricks.length; k++) if (this.bricks[k].hit > 0) this.bricks[k].hit -= dt;
    if (!this.bricks.length) { this.level++; this.score += 100; this.host.sound("bigline"); this.buildLevel(); this.state = "cleared" }
    return true;
};
Breaker.prototype.draw = function (c) {
    glass(c, BR_X0 - 10, BR_Y0 - 10, BR_X1 - BR_X0 + 20, BR_Y1 - BR_Y0 + 4, 14);
    var bg = c.createLinearGradient(0, BR_Y0, 0, BR_Y1); bg.addColorStop(0, "#0c3550"); bg.addColorStop(1, "#04121e");
    c.fillStyle = bg; c.fillRect(BR_X0, BR_Y0, BR_X1 - BR_X0, BR_Y1 - BR_Y0 - 6);
    for (var i = 0; i < this.bricks.length; i++) {
        var b = this.bricks[i];
        gelRect(c, b.x, b.y, b.w, b.h, 7, b.hit > 0 ? "#ffffff" : (b.hp > 1 ? "#c3d3e0" : b.col), b.hp > 1 ? "#5a6a7a" : null);
        if (b.hp > 1) { c.strokeStyle = "rgba(255,255,255,0.7)"; c.lineWidth = 1.5; rr(c, b.x + 4, b.y + 4, b.w - 8, b.h - 8, 5); c.stroke() }
    }
    for (i = 0; i < this.drops.length; i++) {
        var d = this.drops[i], col = { wide: "#3fc8ff", multi: "#ffcf3a", slow: "#b48cff" }[d.kind];
        gelRect(c, d.x - 20, d.y - 10, 40, 20, 10, col);
        text(c, { wide: "↔", multi: "•••", slow: "◷" }[d.kind], d.x, d.y + 1, 12, "#04121e");
    }
    var p = this.paddle, py = BR_Y1 - 40;
    gelRect(c, p.x - p.w / 2, py, p.w, 16, 8, this.slow > 0 ? "#b48cff" : "#3fc8ff", "#0d4f73");
    for (i = 0; i < this.balls.length; i++) gelBall(c, this.balls[i].x, this.balls[i].y, 9, "#f2ecff");
    for (i = 0; i < this.lives - 1; i++) gelBall(c, BR_X0 + 16 + i * 22, BR_Y1 - 14, 6, "#f2ecff");
    if (this.state === "playing" && this.balls.length && this.balls[0].stuck) text(c, "Click or press Space to launch", DW / 2, BR_Y1 - 90, 14, "#a3b1c0", "center", "normal");
};
Breaker.prototype.drawOver = function (c) {
    if (this.state === "ready") this.app.overlay(c, "Reef Breaker", "Move with the mouse or ← →. Catch the falling capsules.", [["start", "Start"]]);
    else if (this.state === "paused") this.app.overlay(c, "Paused", "Score " + this.score, [["pause", "Resume"], ["new", "New game"]]);
    else if (this.state === "cleared") this.app.overlay(c, "Level " + this.level + " cleared!", "Score " + this.score, [["next", "Next level"]], "#5cff9a");
    else if (this.state === "over") this.app.overlay(c, "Game over", "Score " + this.score + (this.newBest ? " · a new best!" : ""), [["new", "Play again"]], "#ff8a7a");
};
