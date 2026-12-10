// Memory Shells: turn over two shells at a time and find the matching pairs.
GAMES.push({
    info: {
        name: "Memory Shells", kind: "Memory",
        icon: function (c, x, y, s) {
            msBack(c, x - s * 0.44, y - s * 0.4, s * 0.4, s * 0.4);
            msFace(c, x + s * 0.04, y - s * 0.4, s * 0.4, s * 0.4, 0);
            msFace(c, x - s * 0.44, y + s * 0.04, s * 0.4, s * 0.4, 0);
            msBack(c, x + s * 0.04, y + s * 0.04, s * 0.4, s * 0.4);
        }
    },
    make: function (app) { return new Memory(app) }
});

var MS_PICS = [["★", "#ffcf3a"], ["♥", "#ff5a7a"], ["♦", "#ff9f43"], ["♣", "#5cff9a"], ["♠", "#7fa8ff"], ["☀", "#ffb84a"], ["☾", "#c8b8ff"], ["✿", "#ff9fd0"],
               ["⚓", "#7fe9ff"], ["♪", "#b48cff"], ["☂", "#38e3d6"], ["✈", "#e8edf2"], ["♞", "#ffd9a0"], ["❄", "#bff0ff"], ["☘", "#9cff6a"], ["⚡", "#ffe14a"], ["☕", "#d9a37a"], ["✂", "#ff8a7a"]];
var MS_SIZES = [{ name: "Small", c: 4, r: 3 }, { name: "Medium", c: 4, r: 4 }, { name: "Big", c: 6, r: 5 }, { name: "Huge", c: 6, r: 6 }];

function msBack(c, x, y, w, h) {
    gelRect(c, x, y, w, h, Math.min(w, h) * 0.18, "#2b8fc4", "#0b3f5c");
    c.save(); c.translate(x + w / 2, y + h / 2 + h * 0.06); var s = Math.min(w, h);
    c.beginPath(); c.moveTo(0, s * 0.2); c.lineTo(-s * 0.24, -s * 0.04); c.quadraticCurveTo(0, -s * 0.34, s * 0.24, -s * 0.04); c.closePath();
    c.fillStyle = "rgba(255,255,255,0.32)"; c.fill(); c.strokeStyle = "rgba(255,255,255,0.5)"; c.lineWidth = 1;
    for (var i = -2; i <= 2; i++) { c.beginPath(); c.moveTo(0, s * 0.2); c.lineTo(i * s * 0.1, -s * 0.17 + Math.abs(i) * s * 0.04); c.stroke() }
    c.restore();
}
function msFace(c, x, y, w, h, pic, glow) {
    rr(c, x, y, w, h, Math.min(w, h) * 0.18);
    var g = c.createLinearGradient(0, y, 0, y + h); g.addColorStop(0, "#21303d"); g.addColorStop(1, "#0f1820");
    c.fillStyle = g; c.fill(); c.lineWidth = glow ? 3 : 1.5; c.strokeStyle = glow ? "#ffe14a" : MS_PICS[pic][1]; c.stroke();
    text(c, MS_PICS[pic][0], x + w / 2, y + h / 2 + 2, Math.min(w, h) * 0.55, MS_PICS[pic][1]);
}

function Memory(app) {
    this.app = app; this.host = app.host;
    this.sizeIx = this.host.load("mem.size", 1);
    this.bests = this.host.load("mem.bests", [0, 0, 0, 0]);
    this.start();
}
Memory.prototype.start = function () {
    var S = MS_SIZES[this.sizeIx], n = S.c * S.r, pairs = Math.floor(n / 2);
    var pics = shuffle(MS_PICS.map(function (_, i) { return i })).slice(0, pairs), deck = [];
    for (var i = 0; i < pairs; i++) { deck.push(pics[i]); deck.push(pics[i]) }
    shuffle(deck);
    this.cards = deck.map(function (p) { return { pic: p, up: false, done: false, flip: 0 } });
    this.cols = S.c; this.rows = S.r; this.open = []; this.moves = 0; this.time = 0; this.started = false; this.finished = false; this.lastSec = -1; this.wait = 0; this.newBest = false;
};
Memory.prototype.geom = function () {
    var gap = 12, cell = Math.floor(Math.min((DW - 120 - gap * (this.cols - 1)) / this.cols, (DH - TOP - 50 - gap * (this.rows - 1)) / this.rows, 140));
    var w = this.cols * cell + gap * (this.cols - 1), h = this.rows * cell + gap * (this.rows - 1);
    return { cell: cell, gap: gap, x: (DW - w) / 2, y: TOP + (DH - TOP - h) / 2 };
};
Memory.prototype.status = function () { var b = this.bests[this.sizeIx]; return "Moves " + this.moves + "   ·   Time " + clock(this.time) + (b ? "   ·   Best " + b + " moves" : "") };
Memory.prototype.bar = function () {
    var self = this; return MS_SIZES.map(function (S, i) { return { id: "sz" + i, label: S.name, on: self.sizeIx === i } }).concat([{ id: "new", label: "New game" }]);
};
Memory.prototype.command = function (id) {
    if (id.indexOf("sz") === 0) { this.sizeIx = Number(id.slice(2)); this.host.save("mem.size", this.sizeIx); this.start() }
    else if (id === "new") this.start();
};
Memory.prototype.press = function (x, y) {
    if (this.finished) return;
    if (this.wait > 0) { this.hideOpen(); }
    var g = this.geom(), c = Math.floor((x - g.x) / (g.cell + g.gap)), r = Math.floor((y - g.y) / (g.cell + g.gap));
    if (c < 0 || c >= this.cols || r < 0 || r >= this.rows) return;
    if (x - g.x - c * (g.cell + g.gap) > g.cell || y - g.y - r * (g.cell + g.gap) > g.cell) return;
    var card = this.cards[r * this.cols + c]; if (!card || card.up || card.done) return;
    card.up = true; this.started = true; this.open.push(card); this.host.sound("tick");
    if (this.open.length === 2) {
        this.moves++;
        if (this.open[0].pic === this.open[1].pic) {
            this.open.forEach(function (k) { k.done = true }); this.open = []; this.host.sound("pop");
            if (this.cards.every(function (k) { return k.done })) {
                this.finished = true;
                if (!this.bests[this.sizeIx] || this.moves < this.bests[this.sizeIx]) { this.bests[this.sizeIx] = this.moves; this.newBest = true; this.host.save("mem.bests", this.bests) }
                var self = this; this.app.later(0.4, function () { self.host.sound("win") });
            }
        } else this.wait = 0.9;
    }
};
Memory.prototype.hideOpen = function () { this.open.forEach(function (k) { k.up = false }); this.open = []; this.wait = 0 };
Memory.prototype.tick = function (dt) {
    var busy = false;
    if (this.started && !this.finished) { this.time += dt; var s = Math.floor(this.time); if (s !== this.lastSec) { this.lastSec = s; busy = true } }
    if (this.wait > 0) { this.wait -= dt; if (this.wait <= 0) this.hideOpen(); busy = true }
    for (var i = 0; i < this.cards.length; i++) {
        var k = this.cards[i], target = k.up || k.done ? 1 : 0;
        if (k.flip !== target) { k.flip = target > k.flip ? Math.min(1, k.flip + dt / 0.18) : Math.max(0, k.flip - dt / 0.18); busy = true }
    }
    return busy;
};
Memory.prototype.draw = function (c) {
    var g = this.geom();
    for (var i = 0; i < this.cards.length; i++) {
        var k = this.cards[i], x = g.x + (i % this.cols) * (g.cell + g.gap), y = g.y + Math.floor(i / this.cols) * (g.cell + g.gap);
        var sx = Math.abs(Math.cos(k.flip * Math.PI)), face = k.flip > 0.5;
        c.save(); c.translate(x + g.cell / 2, y + g.cell / 2); c.scale(Math.max(0.04, sx), 1);
        if (k.done && face) c.globalAlpha = 0.75;
        if (face) msFace(c, -g.cell / 2, -g.cell / 2, g.cell, g.cell, k.pic, k.done && this.finished); else msBack(c, -g.cell / 2, -g.cell / 2, g.cell, g.cell);
        c.restore();
    }
};
Memory.prototype.drawOver = function (c) { if (this.finished) this.app.overlay(c, "All pairs found!", this.moves + " moves  ·  " + clock(this.time) + (this.newBest ? " · a new best!" : ""), [["new", "Play again"]], "#5cff9a") };
