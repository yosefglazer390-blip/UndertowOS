// Deep Pinball: flippers on Z / M (or ← / →, or the left and right mouse buttons),
// hold Space to pull the plunger and let go to launch. Three balls.
GAMES.push({
    info: {
        name: "Pinball", kind: "Arcade",
        icon: function (c, x, y, s) {
            rr(c, x - s * 0.32, y - s * 0.46, s * 0.64, s * 0.92, s * 0.3); c.fillStyle = "#0d3550"; c.fill(); c.strokeStyle = "#7fe9ff"; c.lineWidth = 2; c.stroke();
            gelBall(c, x - s * 0.1, y - s * 0.18, s * 0.09, "#ff6f9a"); gelBall(c, x + s * 0.12, y - s * 0.24, s * 0.09, "#ffcf3a"); gelBall(c, x + s * 0.02, y - s * 0.02, s * 0.09, "#38e3d6");
            c.lineCap = "round"; c.strokeStyle = "#ffcf3a"; c.lineWidth = s * 0.05;
            c.beginPath(); c.moveTo(x - s * 0.22, y + s * 0.26); c.lineTo(x - s * 0.05, y + s * 0.34); c.stroke();
            c.beginPath(); c.moveTo(x + s * 0.22, y + s * 0.26); c.lineTo(x + s * 0.05, y + s * 0.34); c.stroke();
            gelBall(c, x + s * 0.08, y + s * 0.14, s * 0.05, "#e8edf2");
        }
    },
    make: function (app) { return new Pinball(app) }
});

// the table, in design pixels. It sits in the middle; x 300..660
var PB = { L: 300, R: 660, T: TOP + 16, B: DH - 6, lane: 620 };
var PB_BR = 9;      // ball radius

function Pinball(app) {
    this.app = app; this.host = app.host;
    this.best = this.host.load("pinball.best", 0);
    this.build(); this.newGame(); this.state = "ready";
}
Pinball.prototype.build = function () {
    var L = PB.L, R = PB.R, T = PB.T, B = PB.B, lane = PB.lane;
    var S = function (x1, y1, x2, y2, kick) { return { a: { x: x1, y: y1 }, b: { x: x2, y: y2 }, kick: kick || 0 } };
    this.walls = [
        S(L, T + 80, L, B - 170),                              // left side
        S(R, T + 80, R, B),                                    // right side (outside the launch lane)
        S(lane, T + 150, lane, B),                             // launch lane's inner wall
        S(L, B - 170, L + 95, B - 95), S(lane, B - 170, lane - 95, B - 95),   // the slopes down to the flippers
        S(L + 50, B - 250, L + 50, B - 190), S(L + 50, B - 190, L + 105, B - 160),   // left slingshot frame
        S(lane - 50, B - 250, lane - 50, B - 190), S(lane - 50, B - 190, lane - 105, B - 160),
        S(L + 50, B - 250, L + 105, B - 160, 380), S(lane - 50, B - 250, lane - 105, B - 160, 380)  // slingshot faces (kick)
    ];
    // the curved top, as short segments
    var cx = (L + R) / 2, r = (R - L) / 2;
    for (var i = 0; i < 12; i++) {
        var a1 = Math.PI + i / 12 * Math.PI, a2 = Math.PI + (i + 1) / 12 * Math.PI;
        this.walls.push(S(cx + Math.cos(a1) * r, T + 80 + Math.sin(a1) * 80, cx + Math.cos(a2) * r, T + 80 + Math.sin(a2) * 80));
    }
    this.bumpers = [
        { x: cx - 60, y: T + 190, r: 24, col: "#ff6f9a", lit: 0, pts: 100 },
        { x: cx + 50, y: T + 170, r: 24, col: "#ffcf3a", lit: 0, pts: 100 },
        { x: cx - 5, y: T + 260, r: 24, col: "#38e3d6", lit: 0, pts: 100 },
        { x: cx + 95, y: T + 300, r: 16, col: "#b48cff", lit: 0, pts: 250 },
        { x: cx - 105, y: T + 310, r: 16, col: "#5cff9a", lit: 0, pts: 250 }
    ];
    // drop targets along the top: light all three for a bonus
    this.targets = [0, 1, 2].map(function (k) { return { x: cx - 60 + k * 60, y: T + 95, on: false } });
    this.flippers = [
        { px: L + 95, py: B - 95, len: 56, side: 1, rest: 0.5, up: -0.45, a: 0.5, w: 0, held: false },
        { px: lane - 95, py: B - 95, len: 56, side: -1, rest: 0.5, up: -0.45, a: 0.5, w: 0, held: false }
    ];
};
Pinball.prototype.newGame = function () { this.score = 0; this.balls = 3; this.newBest = false; this.mult = 1; this.serve() };
Pinball.prototype.serve = function () { this.ball = { x: (PB.lane + PB.R) / 2, y: PB.B - 40, vx: 0, vy: 0, inLane: true }; this.plunge = 0; this.targets.forEach(function (t) { t.on = false }) };
Pinball.prototype.flipTip = function (f) { var ang = f.side > 0 ? f.a : Math.PI - f.a; return { x: f.px + Math.cos(ang) * f.len, y: f.py + Math.sin(ang) * f.len } };
Pinball.prototype.status = function () { return "Score " + this.score + "   ·   Balls " + this.balls + "   ·   Best " + this.best + (this.mult > 1 ? "   ·   ×" + this.mult : "") };
Pinball.prototype.bar = function () { return [{ id: "pause", label: this.state === "paused" ? "Resume" : "Pause", disabled: this.state !== "playing" && this.state !== "paused" }, { id: "new", label: "New game" }] };
Pinball.prototype.command = function (id) {
    if (id === "new" || id === "start") { this.newGame(); this.state = "playing" }
    else if (id === "pause") this.state = this.state === "paused" ? "playing" : (this.state === "playing" ? "paused" : this.state);
};
Pinball.prototype.leave = function () { if (this.state === "playing") this.state = "paused" };
Pinball.prototype.setFlip = function (i, on) { var f = this.flippers[i]; if (on && !f.held) this.host.sound("tick"); f.held = on };
Pinball.prototype.key = function (k) {
    if (this.state === "ready" || this.state === "over") { if (k === "Enter" || k === "Space") this.command("start"); return }
    if (k === "p" || k === "Escape") { this.command("pause"); return }
    if (this.state !== "playing") return;
    if (k === "z" || k === "Left" || k === "Shift") this.setFlip(0, true);
    if (k === "m" || k === "Right" || k === "/") this.setFlip(1, true);
    if (k === "Space" || k === "Down") this.pulling = true;
};
Pinball.prototype.keyUp = function (k) {
    if (k === "z" || k === "Left" || k === "Shift") this.setFlip(0, false);
    if (k === "m" || k === "Right" || k === "/") this.setFlip(1, false);
    if ((k === "Space" || k === "Down") && this.pulling) { this.pulling = false; this.launch() }
};
Pinball.prototype.press = function (x, y, b) { if (this.state !== "playing") return; if (this.ball.inLane && x > PB.lane) { this.pulling = true; return } this.setFlip(x < (PB.L + PB.lane) / 2 || b === 2 ? (b === 2 ? 1 : 0) : 1, true) };
Pinball.prototype.release = function (x, y, b) { if (this.pulling) { this.pulling = false; this.launch() } this.setFlip(0, false); this.setFlip(1, false) };
Pinball.prototype.launch = function () {
    var b = this.ball;
    if (b.inLane && b.y > PB.B - 80) { b.vy = -(650 + this.plunge * 900); this.host.sound("move") }
    this.plunge = 0;
};
// push the ball out of a segment and bounce it
Pinball.prototype.collideSeg = function (b, a, c, bounce, kick, surfaceV) {
    var dx = c.x - a.x, dy = c.y - a.y, len2 = dx * dx + dy * dy;
    var t = Math.max(0, Math.min(1, ((b.x - a.x) * dx + (b.y - a.y) * dy) / len2));
    var px = a.x + dx * t, py = a.y + dy * t, ox = b.x - px, oy = b.y - py, d = Math.sqrt(ox * ox + oy * oy);
    if (d >= PB_BR || d === 0) return false;
    var nx = ox / d, ny = oy / d;
    b.x = px + nx * PB_BR; b.y = py + ny * PB_BR;
    var sv = surfaceV ? surfaceV(px, py) : { x: 0, y: 0 };
    var rvx = b.vx - sv.x, rvy = b.vy - sv.y, vn = rvx * nx + rvy * ny;
    if (vn < 0) { rvx -= (1 + bounce) * vn * nx; rvy -= (1 + bounce) * vn * ny; b.vx = rvx + sv.x; b.vy = rvy + sv.y }
    if (kick) { b.vx += nx * kick; b.vy += ny * kick }
    return true;
};
Pinball.prototype.tick = function (dt) {
    for (var i = 0; i < this.bumpers.length; i++) if (this.bumpers[i].lit > 0) this.bumpers[i].lit -= dt;
    if (this.state !== "playing") return false;
    var b = this.ball, steps = 10, h = dt / steps, self = this;
    if (this.pulling) this.plunge = Math.min(1, this.plunge + dt * 1.2);
    for (var s = 0; s < steps; s++) {
        // flippers turn
        for (i = 0; i < 2; i++) {
            var f = this.flippers[i], target = f.held ? f.up : f.rest, old = f.a;
            var sp = 22 * h;
            f.a = target < f.a ? Math.max(target, f.a - sp) : Math.min(target, f.a + sp);
            f.w = (f.a - old) / h;
        }
        b.vy += 900 * h;                                  // gravity (the table leans)
        b.x += b.vx * h; b.y += b.vy * h;
        if (b.inLane) {
            if (b.x < PB.lane + PB_BR) b.x = PB.lane + PB_BR; if (b.x > PB.R - PB_BR) b.x = PB.R - PB_BR;
            if (b.y > PB.B - 40) { b.y = PB.B - 40; b.vy = 0 }
            if (b.y < PB.T + 150) { b.inLane = false; b.vx = -120 }
            continue;
        }
        if (b.x > PB.lane && b.y > PB.T + 160) { b.inLane = true; b.vx = 0; continue }   // fell back into the launch lane
        for (i = 0; i < this.walls.length; i++) {
            var w = this.walls[i];
            if (w.a.x === PB.lane && w.b.x === PB.lane && b.y < PB.T + 150) continue;
            if (this.collideSeg(b, w.a, w.b, w.kick ? 0.6 : 0.45, w.kick)) { if (w.kick) { this.add(10); this.host.sound("pop") } }
        }
        for (i = 0; i < this.bumpers.length; i++) {
            var bp = this.bumpers[i], dx = b.x - bp.x, dy = b.y - bp.y, d = Math.sqrt(dx * dx + dy * dy);
            if (d < bp.r + PB_BR) {
                var nx = dx / d, ny = dy / d; b.x = bp.x + nx * (bp.r + PB_BR); b.y = bp.y + ny * (bp.r + PB_BR);
                var vn = b.vx * nx + b.vy * ny; if (vn < 0) { b.vx -= 2 * vn * nx; b.vy -= 2 * vn * ny }
                b.vx += nx * 260; b.vy += ny * 260;
                if (bp.lit <= 0) { this.add(bp.pts); this.host.sound("pop") } bp.lit = 0.15;
            }
        }
        for (i = 0; i < this.targets.length; i++) {
            var tg = this.targets[i];
            if (!tg.on && Math.abs(b.x - tg.x) < 20 + PB_BR && Math.abs(b.y - tg.y) < 6 + PB_BR) {
                tg.on = true; b.vy = Math.abs(b.vy) * 0.7 + 40; this.add(150); this.host.sound("flag");
                if (this.targets.every(function (t) { return t.on })) { this.mult = Math.min(5, this.mult + 1); this.add(1000); this.host.sound("levelup"); this.app.later(0.8, function () { self.targets.forEach(function (t) { t.on = false }) }) }
            }
        }
        for (i = 0; i < 2; i++) {
            var fl = this.flippers[i], tip = this.flipTip(fl);
            this.collideSeg(b, { x: fl.px, y: fl.py }, tip, 0.25, 0, function (px, py) {
                // the flipper's surface speed where it touches
                var rx = px - fl.px, ry = py - fl.py, ww = fl.w * fl.side;
                return { x: -ry * ww, y: rx * ww };
            });
        }
        var v = Math.sqrt(b.vx * b.vx + b.vy * b.vy); if (v > 1700) { b.vx *= 1700 / v; b.vy *= 1700 / v }
    }
    if (b.y > PB.B + 20 || b.x < PB.L - 30 || b.x > PB.R + 30) {
        this.balls--; this.mult = 1; this.host.sound("lose");
        if (this.balls <= 0) { this.state = "over"; if (this.score > this.best) { this.best = this.score; this.newBest = true; this.host.save("pinball.best", this.best) } }
        else this.serve();
    }
    return true;
};
Pinball.prototype.add = function (n) { this.score += n * this.mult };
Pinball.prototype.draw = function (c) {
    var L = PB.L, R = PB.R, T = PB.T, B = PB.B, cx = (L + R) / 2;
    glass(c, L - 24, T - 10, R - L + 48, B - T + 16, 26);
    // playfield
    c.save();
    c.beginPath(); c.moveTo(L, B); c.lineTo(L, T + 80); c.arc(cx, T + 80, (R - L) / 2, Math.PI, 0, false); c.lineTo(R, B); c.closePath();
    var g = c.createLinearGradient(0, T, 0, B); g.addColorStop(0, "#124a6e"); g.addColorStop(1, "#061a28"); c.fillStyle = g; c.fill();
    c.clip();
    for (var k = 0; k < 6; k++) { circle(c, cx, T + 260, 60 + k * 70); c.strokeStyle = "rgba(127,233,255,0.05)"; c.lineWidth = 2; c.stroke() }
    c.restore();
    // walls
    c.lineCap = "round";
    for (var i = 0; i < this.walls.length; i++) {
        var w = this.walls[i];
        c.strokeStyle = w.kick ? "#ff9f43" : "#7fe9ff"; c.lineWidth = w.kick ? 6 : 4;
        c.beginPath(); c.moveTo(w.a.x, w.a.y); c.lineTo(w.b.x, w.b.y); c.stroke();
    }
    // targets
    for (i = 0; i < this.targets.length; i++) { var t = this.targets[i]; gelRect(c, t.x - 20, t.y - 6, 40, 12, 5, t.on ? "#ffe14a" : "#3a4a5a") }
    // bumpers
    for (i = 0; i < this.bumpers.length; i++) {
        var bp = this.bumpers[i];
        circle(c, bp.x, bp.y, bp.r + 5); c.fillStyle = bp.lit > 0 ? "rgba(255,255,255,0.6)" : "rgba(0,0,0,0.35)"; c.fill();
        gelBall(c, bp.x, bp.y, bp.r, bp.lit > 0 ? "#ffffff" : bp.col);
        text(c, bp.pts, bp.x, bp.y + 1, 11, "#04121e");
    }
    // flippers
    for (i = 0; i < 2; i++) {
        var f = this.flippers[i], tip = this.flipTip(f);
        c.strokeStyle = "#8a6a00"; c.lineWidth = 16; c.beginPath(); c.moveTo(f.px, f.py); c.lineTo(tip.x, tip.y); c.stroke();
        c.strokeStyle = "#ffcf3a"; c.lineWidth = 12; c.beginPath(); c.moveTo(f.px, f.py); c.lineTo(tip.x, tip.y); c.stroke();
        gelBall(c, f.px, f.py, 7, "#ffe14a");
    }
    // plunger
    var py = B - 30 + this.plunge * 26;
    gelRect(c, (PB.lane + R) / 2 - 12, py, 24, B - py, 4, "#c3d3e0");
    gelBall(c, this.ball.x, this.ball.y, PB_BR, "#e8edf2");
    if (this.ball.inLane && this.state === "playing") text(c, "Hold Space, let go to launch", R + 40, B - 60, 12, "#a3b1c0", "left", "normal");
    // help on the left
    var hx = 60, hy = T + 40;
    glass(c, hx - 20, hy - 20, 200, 190, 14);
    var lines = [["Z  or  ←", "left flipper"], ["M  or  →", "right flipper"], ["Space", "launch (hold)"], ["Mouse", "click left / right"]];
    for (i = 0; i < lines.length; i++) { text(c, lines[i][0], hx, hy + i * 40, 15, "#ffffff", "left"); text(c, lines[i][1], hx, hy + i * 40 + 18, 12, "#a3b1c0", "left", "normal") }
    var sx = R + 50, sy = T + 40;
    glass(c, sx - 20, sy - 20, 200, 150, 14);
    text(c, "Score", sx + 80, sy, 13, "#a3b1c0", "center", "normal"); text(c, this.score, sx + 80, sy + 30, 28, "#ffffff");
    for (i = 0; i < 3; i++) gelBall(c, sx + 50 + i * 30, sy + 80, 8, i < this.balls ? "#e8edf2" : "#2a3a4a");
    if (this.mult > 1) text(c, "×" + this.mult, sx + 80, sy + 110, 18, "#ffe14a");
};
Pinball.prototype.drawOver = function (c) {
    if (this.state === "ready") this.app.overlay(c, "Pinball", "Light all three targets at the top to raise your multiplier.", [["start", "Start"]]);
    else if (this.state === "paused") this.app.overlay(c, "Paused", "Score " + this.score, [["pause", "Resume"], ["new", "New game"]]);
    else if (this.state === "over") this.app.overlay(c, "Game over", "Score " + this.score + (this.newBest ? " · a new best!" : ""), [["new", "Play again"]], "#ff8a7a");
};
