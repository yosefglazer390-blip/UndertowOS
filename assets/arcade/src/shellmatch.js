// Shell Match: mahjong solitaire. Take away matching pairs of free tiles (nothing on top,
// and open on the left or the right) until the pile is gone.
GAMES.push({
    info: {
        name: "Shell Match", kind: "Tile matching",
        icon: function (c, x, y, s) {
            smTile(c, x - s * 0.36, y - s * 0.24, s * 0.4, s * 0.52, 14, false);
            smTile(c, x - s * 0.02, y - s * 0.3, s * 0.4, s * 0.52, 14, true);
        }
    },
    make: function (app) { return new ShellMatch(app) }
});

// 36 kinds: three suits of 1–9 and nine symbols
var SM_SUIT = ["#2b8cff", "#e0405a", "#22a35a"];
var SM_SYM = ["★", "♥", "♦", "♣", "♠", "☀", "☾", "✿", "⚓"];
var SM_SYMC = ["#e0a800", "#e0405a", "#e06a20", "#22a35a", "#2a3a4a", "#ff9f1c", "#5a6ad8", "#d65fc0", "#1a6aa0"];

function smTile(c, x, y, w, h, kind, hot, dim) {
    // the tile's side, then its face
    rr(c, x + 5, y + 6, w, h, 7); c.fillStyle = "#6b5233"; c.fill();
    rr(c, x + 2.5, y + 3, w, h, 7); c.fillStyle = "#c9b48e"; c.fill();
    rr(c, x, y, w, h, 7);
    var g = c.createLinearGradient(x, y, x + w, y + h);
    g.addColorStop(0, hot ? "#fff6c4" : "#fffdf6"); g.addColorStop(1, hot ? "#ffd86a" : "#e9e1cf");
    c.fillStyle = g; c.fill(); c.lineWidth = hot ? 2.5 : 1; c.strokeStyle = hot ? "#ff9f1c" : "#8f7a58"; c.stroke();
    if (kind < 27) {
        var suit = Math.floor(kind / 9), n = kind % 9 + 1;
        text(c, n, x + w / 2, y + h * 0.38, h * 0.42, SM_SUIT[suit]);
        // little marks under the number tell the suits apart (dots, waves, shells)
        c.fillStyle = SM_SUIT[suit]; c.strokeStyle = SM_SUIT[suit]; c.lineWidth = 2;
        if (suit === 0) { for (var i = 0; i < 3; i++) { circle(c, x + w * (0.3 + i * 0.2), y + h * 0.76, w * 0.06); c.fill() } }
        else if (suit === 1) { c.beginPath(); for (var k = 0; k <= 12; k++) c.lineTo(x + w * (0.2 + k * 0.05), y + h * 0.76 + Math.sin(k * 1.2) * h * 0.04); c.stroke() }
        else { c.beginPath(); c.moveTo(x + w / 2, y + h * 0.86); c.lineTo(x + w * 0.32, y + h * 0.7); c.quadraticCurveTo(x + w / 2, y + h * 0.6, x + w * 0.68, y + h * 0.7); c.closePath(); c.fill() }
    } else {
        var s = kind - 27;
        text(c, SM_SYM[s], x + w / 2, y + h * 0.5, h * 0.52, SM_SYMC[s]);
    }
    if (dim) { rr(c, x, y, w, h, 7); c.fillStyle = "rgba(10,20,30,0.28)"; c.fill() }
}

// The layout: positions in half-tile units {x, y, z}
function smLayout() {
    var out = [], x, y;
    for (y = 0; y < 6; y++) for (x = 0; x < 8; x++) out.push({ x: x * 2, y: y * 2, z: 0 });          // 48: the bottom
    for (y = 1; y < 5; y++) for (x = 2; x < 6; x++) out.push({ x: x * 2, y: y * 2, z: 1 });          // 16 on top of the middle
    for (y = 1; y < 5; y++) for (x = 3; x < 5; x++) out.push({ x: x * 2, y: y * 2, z: 2 });          // 8 on top of that → 72
    return out;
}

function ShellMatch(app) {
    this.app = app; this.host = app.host;
    this.wins = this.host.load("shell.wins", 0);
    this.start();
}
ShellMatch.prototype.isFree = function (t, list) {
    list = list || this.tiles;
    var left = false, right = false;
    for (var i = 0; i < list.length; i++) {
        var o = list[i]; if (o === t || o.gone) continue;
        if (Math.abs(o.y - t.y) >= 2) continue;
        if (o.z === t.z + 1 && Math.abs(o.x - t.x) < 2) return false;
        if (o.z === t.z) { if (o.x === t.x - 2) left = true; if (o.x === t.x + 2) right = true }
    }
    return !(left && right);
};
// deal so that there is always a way to finish: fill the layout in pairs, backwards
ShellMatch.prototype.start = function () {
    for (var attempt = 0; attempt < 50; attempt++) {
        var spots = smLayout().map(function (p) { return { x: p.x, y: p.y, z: p.z, kind: -1, gone: false } });
        var kinds = []; for (var k = 0; k < 36; k++) kinds.push(k);
        shuffle(kinds);
        // pretend every spot is filled; take away free pairs, giving each pair a kind
        var ok = true, n = 0;
        while (n < 36) {
            var free = spots.filter(function (s) { return !s.gone && this.isFree(s, spots) }, this);
            if (free.length < 2) { ok = false; break }
            shuffle(free);
            free[0].gone = true; free[1].gone = true; free[0].kind = free[1].kind = kinds[n]; n++;
        }
        if (ok) { spots.forEach(function (s) { s.gone = false }); this.tiles = spots; break }
    }
    this.sel = null; this.hist = []; this.hintPair = null; this.hintT = 0; this.done = false; this.stuck = false; this.time = 0; this.lastSec = -1; this.shuffles = 0;
    this.fading = [];
    this.checkStuck();
};
ShellMatch.prototype.freePairs = function () {
    var free = this.tiles.filter(function (t) { return !t.gone && this.isFree(t) }, this);
    for (var i = 0; i < free.length; i++) for (var j = i + 1; j < free.length; j++) if (free[i].kind === free[j].kind) return [free[i], free[j]];
    return null;
};
ShellMatch.prototype.checkStuck = function () { this.stuck = !this.done && !this.freePairs() };
ShellMatch.prototype.left = function () { return this.tiles.filter(function (t) { return !t.gone }).length };
ShellMatch.prototype.mixUp = function () {
    var live = this.tiles.filter(function (t) { return !t.gone }), ks = shuffle(live.map(function (t) { return t.kind }));
    for (var i = 0; i < live.length; i++) live[i].kind = ks[i];
    this.shuffles++; this.sel = null; this.host.sound("slide"); this.checkStuck();
    if (this.stuck && this.shuffles < 50) this.mixUp();
};
ShellMatch.prototype.geom = function () {
    var tw = 64, th = 84;   // tile size; positions are in half tiles
    return { tw: tw, th: th, x: (DW - 8 * tw) / 2 - 10, y: TOP + (DH - TOP - 6 * th) / 2 + 6 };
};
ShellMatch.prototype.pos = function (t) { var g = this.geom(); return { x: g.x + t.x * g.tw / 2 - t.z * 5, y: g.y + t.y * g.th / 2 - t.z * 6 } };
ShellMatch.prototype.status = function () { return "Tiles left " + this.left() + "   ·   Time " + clock(this.time) + "   ·   Won " + this.wins };
ShellMatch.prototype.bar = function () { return [{ id: "hint", label: "Hint" }, { id: "mix", label: "Shuffle" }, { id: "undo", label: "Undo", disabled: !this.hist.length }, { id: "new", label: "New game" }] };
ShellMatch.prototype.command = function (id) {
    if (id === "new") this.start();
    else if (id === "mix") this.mixUp();
    else if (id === "undo") { var h = this.hist.pop(); if (h) { h[0].gone = false; h[1].gone = false; this.sel = null; this.host.sound("slide"); this.checkStuck() } }
    else if (id === "hint") { var p = this.freePairs(); if (p) { this.hintPair = p; this.hintT = 1.6 } }
};
ShellMatch.prototype.press = function (x, y) {
    if (this.done) return;
    var g = this.geom(), hit = null;
    // top-most tile under the pointer
    var order = this.tiles.filter(function (t) { return !t.gone }).sort(function (a, b) { return b.z - a.z || b.y - a.y || b.x - a.x });
    for (var i = 0; i < order.length; i++) { var p = this.pos(order[i]); if (x >= p.x && x <= p.x + g.tw && y >= p.y && y <= p.y + g.th) { hit = order[i]; break } }
    if (!hit) { this.sel = null; return }
    if (!this.isFree(hit)) { this.host.sound("flag"); return }
    if (this.sel === hit) { this.sel = null; return }
    if (this.sel && this.sel.kind === hit.kind) {
        this.sel.gone = true; hit.gone = true; this.hist.push([this.sel, hit]);
        this.fading.push({ a: this.pos(this.sel), b: this.pos(hit), kind: hit.kind, t: 0 });
        this.sel = null; this.hintPair = null; this.host.sound("pop");
        if (!this.left()) { this.done = true; this.wins++; this.host.save("shell.wins", this.wins); var self = this; this.app.later(0.3, function () { self.host.sound("win") }) }
        else this.checkStuck();
        return;
    }
    this.sel = hit; this.host.sound("tick");
};
ShellMatch.prototype.tick = function (dt) {
    var busy = false;
    if (!this.done) { this.time += dt; var s = Math.floor(this.time); if (s !== this.lastSec) { this.lastSec = s; busy = true } }
    if (this.hintT > 0) { this.hintT -= dt; busy = true; if (this.hintT <= 0) this.hintPair = null }
    if (this.fading.length) { this.fading.forEach(function (f) { f.t += dt / 0.35 }); this.fading = this.fading.filter(function (f) { return f.t < 1 }); busy = true }
    return busy;
};
ShellMatch.prototype.draw = function (c) {
    var g = this.geom();
    var order = this.tiles.filter(function (t) { return !t.gone }).sort(function (a, b) { return a.z - b.z || a.y - b.y || a.x - b.x });
    var blink = this.hintPair && Math.floor(this.hintT * 5) % 2 === 0;
    for (var i = 0; i < order.length; i++) {
        var t = order[i], p = this.pos(t);
        var hot = t === this.sel || (blink && (t === this.hintPair[0] || t === this.hintPair[1]));
        smTile(c, p.x, p.y, g.tw - 3, g.th - 3, t.kind, hot, !this.isFree(t));
    }
    for (i = 0; i < this.fading.length; i++) {
        var f = this.fading[i];
        c.save(); c.globalAlpha = 1 - f.t;
        smTile(c, f.a.x, f.a.y - f.t * 30, g.tw - 3, g.th - 3, f.kind, true); smTile(c, f.b.x, f.b.y - f.t * 30, g.tw - 3, g.th - 3, f.kind, true);
        c.restore();
    }
    if (!this.hist.length) text(c, "Click two matching tiles that are free: nothing on top, and open on the left or right.", DW / 2, DH - 14, 12, "#7f93a6", "center", "normal");
};
ShellMatch.prototype.drawOver = function (c) {
    if (this.done && !this.fading.length) this.app.overlay(c, "All matched!", "Time " + clock(this.time), [["new", "Play again"]], "#5cff9a");
    else if (this.stuck) this.app.overlay(c, "No more matches", "Shuffle the tiles that are left, or start over.", [["mix", "Shuffle"], ["undo", "Undo"]], "#ffb84a");
};
