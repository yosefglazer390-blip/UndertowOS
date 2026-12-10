// Word Reef: find the hidden words. Drag across the letters, in any of eight directions.
GAMES.push({
    info: {
        name: "Word Reef", kind: "Word search",
        icon: function (c, x, y, s) {
            glass(c, x - s * 0.45, y - s * 0.45, s * 0.9, s * 0.9, 10);
            var L = ["S", "E", "A", "K", "R", "W", "B", "O", "T"], u = s * 0.26;
            c.save(); c.translate(x, y); c.rotate(-0.785);
            rr(c, -u * 1.55, -u * 0.36, u * 3.1, u * 0.72, u * 0.36); c.fillStyle = "rgba(63,200,255,0.45)"; c.fill(); c.restore();
            for (var i = 0; i < 9; i++) text(c, L[i], x - u + (i % 3) * u, y - u + Math.floor(i / 3) * u + 1, u * 0.6, "#e8edf2");
        }
    },
    make: function (app) { return new WordReef(app) }
});

var WR_THEMES = {
    "Ocean": "WHALE SHARK CORAL REEF TIDE WAVE OCTOPUS SQUID CRAB LOBSTER DOLPHIN SEAHORSE KELP PEARL SHELL OYSTER STARFISH LAGOON ANCHOR HARBOR CURRENT JELLYFISH TURTLE SEAL",
    "Animals": "TIGER ZEBRA GIRAFFE MONKEY PANDA KOALA RABBIT BEAVER OTTER EAGLE PARROT PENGUIN LIZARD CAMEL HORSE BADGER MOOSE LLAMA WOMBAT FERRET HEDGEHOG FALCON",
    "Space": "PLANET COMET GALAXY NEBULA ORBIT ROCKET METEOR SATURN JUPITER MARS VENUS MERCURY NEPTUNE ASTEROID ECLIPSE STAR MOON COSMOS GRAVITY TELESCOPE LUNAR SOLAR",
    "Weather": "STORM THUNDER RAINBOW CLOUD BREEZE TORNADO DRIZZLE SLEET FROST SNOW HAIL FOGGY MONSOON CYCLONE SUNNY HUMID MISTY GUST LIGHTNING BLIZZARD DEW CLIMATE",
    "Food": "PIZZA PASTA BREAD CHEESE MANGO BANANA CARROT TOMATO PEPPER NOODLE COOKIE MUFFIN WAFFLE PANCAKE CELERY PICKLE ONION GARLIC LEMON CHERRY BURRITO TACO",
    "Computers": "SCREEN MOUSE KEYBOARD LAPTOP MEMORY PIXEL SERVER ROUTER FOLDER CURSOR BROWSER LINUX KERNEL PRIVACY DESKTOP WINDOW SCRIPT BACKUP CODE DATA NETWORK TERMINAL"
};
var WR_DIRS = [[1, 0], [0, 1], [1, 1], [1, -1], [-1, 0], [0, -1], [-1, -1], [-1, 1]];
var WR_HUES = ["#3fc8ff", "#5cff9a", "#ffcf3a", "#ff8a7a", "#b48cff", "#38e3d6", "#ff9fd0", "#9cff6a", "#ffb84a", "#7fa8ff", "#ff6f9a", "#6affd8"];

function WordReef(app) {
    this.app = app; this.host = app.host;
    this.theme = this.host.load("words.theme", "Ocean");
    if (!WR_THEMES[this.theme]) this.theme = "Ocean";
    this.size = this.host.load("words.size", 12);
    this.start();
}
WordReef.prototype.start = function () {
    var N = this.size, pool = shuffle(WR_THEMES[this.theme].split(" ").filter(function (w) { return w.length <= N }));
    var dirs = N >= 14 ? WR_DIRS : WR_DIRS.slice(0, 4).concat([[-1, 0], [0, -1]]);
    for (var tries = 0; tries < 20; tries++) {
        var g = []; for (var i = 0; i < N * N; i++) g.push("");
        var placed = [];
        for (var w = 0; w < pool.length && placed.length < (N >= 14 ? 14 : 11); w++) {
            var word = pool[w], ok = false;
            for (var t = 0; t < 200 && !ok; t++) {
                var d = dirs[Math.floor(Math.random() * dirs.length)], x = Math.floor(Math.random() * N), y = Math.floor(Math.random() * N);
                var ex = x + d[0] * (word.length - 1), ey = y + d[1] * (word.length - 1);
                if (ex < 0 || ex >= N || ey < 0 || ey >= N) continue;
                var fits = true;
                for (var k = 0; k < word.length; k++) { var ch = g[(y + d[1] * k) * N + x + d[0] * k]; if (ch && ch !== word[k]) { fits = false; break } }
                if (!fits) continue;
                var cells = [];
                for (k = 0; k < word.length; k++) { var idx = (y + d[1] * k) * N + x + d[0] * k; g[idx] = word[k]; cells.push(idx) }
                placed.push({ word: word, cells: cells, found: false, col: WR_HUES[placed.length % WR_HUES.length] }); ok = true;
            }
        }
        if (placed.length >= 8) break;
    }
    var abc = "ABCDEFGHIJKLMNOPRSTUVWY";
    for (i = 0; i < N * N; i++) if (!g[i]) g[i] = abc[Math.floor(Math.random() * abc.length)];
    this.grid = g; this.words = placed.sort(function (a, b) { return a.word < b.word ? -1 : 1 }); this.drag = null; this.time = 0; this.done = false; this.lastSec = -1; this.flash = null;
};
WordReef.prototype.geom = function () { var N = this.size, cell = Math.floor(Math.min(560 / N, 46)), size = cell * N; return { cell: cell, x: 70, y: TOP + (DH - TOP - size) / 2, size: size } };
WordReef.prototype.cellAt = function (x, y) { var g = this.geom(), c = Math.floor((x - g.x) / g.cell), r = Math.floor((y - g.y) / g.cell); return c >= 0 && c < this.size && r >= 0 && r < this.size ? [c, r] : null };
// the straight line of cells from a to b (snapped to the nearest of the eight directions)
WordReef.prototype.line = function (a, b) {
    var dx = b[0] - a[0], dy = b[1] - a[1], n = Math.max(Math.abs(dx), Math.abs(dy));
    if (!n) return [a[1] * this.size + a[0]];
    var ang = Math.round(Math.atan2(dy, dx) / (Math.PI / 4)) * (Math.PI / 4), sx = Math.round(Math.cos(ang)), sy = Math.round(Math.sin(ang)), out = [];
    for (var k = 0; k <= n; k++) { var x = a[0] + sx * k, y = a[1] + sy * k; if (x < 0 || y < 0 || x >= this.size || y >= this.size) break; out.push(y * this.size + x) }
    return out;
};
WordReef.prototype.status = function () { var f = this.words.filter(function (w) { return w.found }).length; return "Found " + f + " of " + this.words.length + "   ·   Time " + clock(this.time) };
WordReef.prototype.bar = function () {
    return [{ id: "theme", label: "Theme: " + this.theme, w: 170 }, { id: "size", label: this.size === 12 ? "Size: normal" : "Size: big", w: 120 }, { id: "new", label: "New puzzle" }];
};
WordReef.prototype.command = function (id) {
    var names = Object.keys(WR_THEMES);
    if (id === "theme") { this.theme = names[(names.indexOf(this.theme) + 1) % names.length]; this.host.save("words.theme", this.theme); this.start() }
    else if (id === "size") { this.size = this.size === 12 ? 15 : 12; this.host.save("words.size", this.size); this.start() }
    else if (id === "new") this.start();
};
WordReef.prototype.press = function (x, y) { if (this.done) return; var c = this.cellAt(x, y); if (c) this.drag = { a: c, b: c } };
WordReef.prototype.move = function (x, y) { if (!this.drag) return false; var c = this.cellAt(x, y); if (c && (c[0] !== this.drag.b[0] || c[1] !== this.drag.b[1])) { this.drag.b = c; return true } return false };
WordReef.prototype.release = function () {
    if (!this.drag) return;
    var cells = this.line(this.drag.a, this.drag.b); this.drag = null;
    var key = cells.join(","), rev = cells.slice().reverse().join(",");
    for (var i = 0; i < this.words.length; i++) {
        var w = this.words[i], wk = w.cells.join(",");
        if (!w.found && (wk === key || wk === rev)) {
            w.found = true; this.flash = { w: w, t: 0.6 }; this.host.sound("line");
            if (this.words.every(function (x) { return x.found })) { this.done = true; var self = this; this.app.later(0.3, function () { self.host.sound("win") }) }
            return;
        }
    }
    if (cells.length > 1) this.host.sound("slide");
};
WordReef.prototype.tick = function (dt) {
    var busy = !!this.drag;
    if (this.flash) { this.flash.t -= dt; busy = true; if (this.flash.t <= 0) this.flash = null }
    if (!this.done) { this.time += dt; var s = Math.floor(this.time); if (s !== this.lastSec) { this.lastSec = s; busy = true } }
    return busy;
};
WordReef.prototype.capsule = function (c, cells, col, alpha) {
    var g = this.geom(), N = this.size, a = cells[0], b = cells[cells.length - 1];
    var ax = g.x + (a % N) * g.cell + g.cell / 2, ay = g.y + Math.floor(a / N) * g.cell + g.cell / 2, bx = g.x + (b % N) * g.cell + g.cell / 2, by = g.y + Math.floor(b / N) * g.cell + g.cell / 2;
    c.save(); c.globalAlpha = alpha; c.strokeStyle = col; c.lineCap = "round"; c.lineWidth = g.cell * 0.78;
    c.beginPath(); c.moveTo(ax, ay); c.lineTo(bx + 0.01, by); c.stroke(); c.restore();
};
WordReef.prototype.draw = function (c) {
    var g = this.geom(), N = this.size, cs = g.cell;
    glass(c, g.x - 14, g.y - 14, g.size + 28, g.size + 28, 16);
    for (var i = 0; i < this.words.length; i++) if (this.words[i].found) this.capsule(c, this.words[i].cells, this.words[i].col, this.flash && this.flash.w === this.words[i] ? 0.85 : 0.42);
    if (this.drag) this.capsule(c, this.line(this.drag.a, this.drag.b), "#ffffff", 0.3);
    for (i = 0; i < N * N; i++) text(c, this.grid[i], g.x + (i % N) * cs + cs / 2, g.y + Math.floor(i / N) * cs + cs / 2 + 1, cs * 0.52, "#e8edf2");
    // the word list
    var lx = g.x + g.size + 50, ly = g.y + 6, w = DW - lx - 40;
    glass(c, lx, ly - 6, w, g.size + 12, 16);
    text(c, this.theme, lx + w / 2, ly + 26, 20, "#7fe9ff");
    var colW = w / 2;
    for (i = 0; i < this.words.length; i++) {
        var wd = this.words[i], x = lx + 26 + (i % 2) * colW, y = ly + 70 + Math.floor(i / 2) * 36;
        if (wd.found) { gelBall(c, x - 10, y, 6, wd.col); text(c, wd.word, x + 4, y, 16, "#7f93a6", "left", "normal"); c.fillStyle = "#7f93a6"; c.fillRect(x + 4, y, textW(c, wd.word, 16, "normal"), 1.5) }
        else text(c, wd.word, x + 4, y, 16, "#ffffff", "left");
    }
    text(c, "Drag across a word to circle it.", lx + w / 2, ly + g.size - 10, 12, "#7f93a6", "center", "normal");
};
WordReef.prototype.drawOver = function (c) { if (this.done) this.app.overlay(c, "All found!", "Time " + clock(this.time), [["new", "New puzzle"]], "#5cff9a") };
