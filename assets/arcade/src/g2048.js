// 2048: slide the tiles, join matching numbers.
GAMES.push({
    info: {
        name: "2048", kind: "Slide and join",
        icon: function (c, x, y, s) {
            var cols = ["#38e3d6", "#4a90d9", "#ff9f43", "#ffcf3a"], v = ["2", "4", "8", "16"];
            for (var i = 0; i < 4; i++) {
                var tx = x - s * 0.42 + (i % 2) * s * 0.44, ty = y - s * 0.42 + Math.floor(i / 2) * s * 0.44;
                gelRect(c, tx, ty, s * 0.4, s * 0.4, 9, cols[i]);
                text(c, v[i], tx + s * 0.2, ty + s * 0.21, s * 0.17, "#06202c");
            }
        }
    },
    make: function (app) { return new Game2048(app) }
});

var T2048 = {
    2: "#5fd6e8", 4: "#38b6e3", 8: "#4a90d9", 16: "#6a6fe0", 32: "#9a5fe0", 64: "#d65fc0",
    128: "#ff7a8a", 256: "#ff8f5a", 512: "#ffa33a", 1024: "#ffc23a", 2048: "#ffe14a"
};

function Game2048(app) {
    this.app = app; this.host = app.host;
    this.best = this.host.load("2048.best", 0);
    this.start();
}
Game2048.prototype.start = function () {
    this.tiles = []; this.nextId = 1; this.score = 0; this.won = false; this.keepGoing = false; this.over = false;
    this.anim = 1; this.undoState = null;
    this.add(); this.add();
    for (var i = 0; i < this.tiles.length; i++) this.tiles[i].born = 0.6;
};
Game2048.prototype.grid = function () {
    var g = [[null, null, null, null], [null, null, null, null], [null, null, null, null], [null, null, null, null]];
    for (var i = 0; i < this.tiles.length; i++) { var t = this.tiles[i]; if (!t.dying) g[t.y][t.x] = t }
    return g;
};
Game2048.prototype.add = function () {
    var g = this.grid(), free = [];
    for (var y = 0; y < 4; y++) for (var x = 0; x < 4; x++) if (!g[y][x]) free.push([x, y]);
    if (!free.length) return;
    var f = free[Math.floor(Math.random() * free.length)];
    this.tiles.push({ id: this.nextId++, v: Math.random() < 0.9 ? 2 : 4, x: f[0], y: f[1], px: f[0], py: f[1], born: 0, pop: 1 });
};
Game2048.prototype.save = function () {
    return { score: this.score, tiles: this.tiles.filter(function (t) { return !t.dying }).map(function (t) { return { v: t.v, x: t.x, y: t.y } }) };
};
// Slide everything one way. dx,dy is the direction. Returns true if anything moved.
Game2048.prototype.slide = function (dx, dy) {
    if (this.over || (this.won && !this.keepGoing)) return false;
    var before = this.save();
    this.tiles = this.tiles.filter(function (t) { return !t.dying });
    for (var i = 0; i < this.tiles.length; i++) { var t = this.tiles[i]; t.px = t.x; t.py = t.y; t.pop = 1; t.born = 1 }
    var g = this.grid(), moved = false, gained = 0;
    for (var line = 0; line < 4; line++) {
        // the cells of this line, front (the side we slide towards) first
        var cells = [];
        for (var k = 0; k < 4; k++) {
            var idx = (dx > 0 || dy > 0) ? 3 - k : k;
            cells.push(dx !== 0 ? [idx, line] : [line, idx]);
        }
        var row = [];
        for (k = 0; k < 4; k++) { var tt = g[cells[k][1]][cells[k][0]]; if (tt) row.push(tt) }
        var pos = 0, last = null;
        for (k = 0; k < row.length; k++) {
            var tile = row[k];
            if (last && last.v === tile.v && !last.joined) {
                // join into `last`
                tile.x = last.x; tile.y = last.y; tile.dying = true;
                last.v *= 2; last.joined = true; last.pop = 0; gained += last.v;
                moved = true;
            } else {
                var c = cells[pos++];
                if (tile.x !== c[0] || tile.y !== c[1]) moved = true;
                tile.x = c[0]; tile.y = c[1]; last = tile;
            }
        }
    }
    for (i = 0; i < this.tiles.length; i++) delete this.tiles[i].joined;
    if (!moved) return false;
    this.undoState = before;
    this.score += gained;
    if (this.score > this.best) { this.best = this.score; this.host.save("2048.best", this.best) }
    this.anim = 0;
    this.add();
    this.host.sound(gained ? "pop" : "slide");
    var self = this;
    if (!this.won && this.tiles.some(function (t) { return !t.dying && t.v >= 2048 })) { this.won = true; self.app.later(0.15, function () { self.host.sound("win") }) }
    if (!this.canMove()) { this.over = true; self.app.later(0.25, function () { self.host.sound("lose") }) }
    return true;
};
Game2048.prototype.canMove = function () {
    var g = this.grid();
    for (var y = 0; y < 4; y++) for (var x = 0; x < 4; x++) {
        if (!g[y][x]) return true;
        if (x < 3 && g[y][x + 1] && g[y][x + 1].v === g[y][x].v) return true;
        if (y < 3 && g[y + 1][x] && g[y + 1][x].v === g[y][x].v) return true;
    }
    return false;
};
Game2048.prototype.undo = function () {
    if (!this.undoState) return;
    var s = this.undoState, self = this;
    this.score = s.score; this.over = false;
    this.tiles = s.tiles.map(function (t) { return { id: self.nextId++, v: t.v, x: t.x, y: t.y, px: t.x, py: t.y, born: 1, pop: 1 } });
    this.undoState = null; this.anim = 1;
    this.host.sound("slide");
};

Game2048.prototype.status = function () { return "Score " + this.score + "   ·   Best " + this.best };
Game2048.prototype.bar = function () { return [{ id: "undo", label: "Undo", disabled: !this.undoState }, { id: "new", label: "New game" }] };
Game2048.prototype.command = function (id) {
    if (id === "new") this.start();
    else if (id === "undo") this.undo();
    else if (id === "keep") this.keepGoing = true;
};
Game2048.prototype.key = function (k) {
    var d = { Left: [-1, 0], a: [-1, 0], Right: [1, 0], d: [1, 0], Up: [0, -1], w: [0, -1], Down: [0, 1], s: [0, 1] }[k];
    if (d) this.slide(d[0], d[1]);
    else if (k === "u" || k === "Backspace") this.undo();
};
Game2048.prototype.press = function (x, y) { this.drag = { x: x, y: y } };
Game2048.prototype.release = function (x, y) {
    if (!this.drag) return;
    var dx = x - this.drag.x, dy = y - this.drag.y; this.drag = null;
    if (Math.max(Math.abs(dx), Math.abs(dy)) < 30) return;
    if (Math.abs(dx) > Math.abs(dy)) this.slide(dx > 0 ? 1 : -1, 0); else this.slide(0, dy > 0 ? 1 : -1);
};
Game2048.prototype.tick = function (dt) {
    var busy = false;
    if (this.anim < 1) { this.anim = Math.min(1, this.anim + dt / 0.11); busy = true }
    for (var i = 0; i < this.tiles.length; i++) {
        var t = this.tiles[i];
        if (this.anim >= 1) {
            if (t.born < 1) { t.born = Math.min(1, t.born + dt / 0.16); busy = true }
            if (t.pop < 1) { t.pop = Math.min(1, t.pop + dt / 0.18); busy = true }
        }
    }
    if (this.anim >= 1 && this.tiles.some(function (t) { return t.dying })) this.tiles = this.tiles.filter(function (t) { return !t.dying });
    return busy;
};
Game2048.prototype.draw = function (c) {
    var size = 520, cell = 112, gap = (size - cell * 4) / 5, bx = (DW - size) / 2, by = TOP + (DH - TOP - size) / 2;
    glass(c, bx - 10, by - 10, size + 20, size + 20, 22);
    rr(c, bx, by, size, size, 16); c.fillStyle = "rgba(0,10,20,0.55)"; c.fill();
    for (var y = 0; y < 4; y++) for (var x = 0; x < 4; x++) {
        rr(c, bx + gap + x * (cell + gap), by + gap + y * (cell + gap), cell, cell, 12);
        c.fillStyle = "rgba(127,233,255,0.07)"; c.fill();
        c.strokeStyle = "rgba(127,233,255,0.12)"; c.lineWidth = 1; c.stroke();
    }
    var a = ease(this.anim);
    var order = this.tiles.slice().sort(function (p, q) { return (p.dying ? 0 : 1) - (q.dying ? 0 : 1) });
    for (var i = 0; i < order.length; i++) {
        var t = order[i];
        var tx = lerp(t.px, t.x, a), ty = lerp(t.py, t.y, a);
        var px = bx + gap + tx * (cell + gap), py = by + gap + ty * (cell + gap);
        var sc = 1;
        if (this.anim >= 1 && t.born < 1) sc = ease(t.born);
        if (this.anim >= 1 && t.pop < 1) sc = 1 + Math.sin(t.pop * Math.PI) * 0.14;
        if (this.anim < 1 && t.born < 1) continue;
        var col = T2048[t.v] || "#ffffff";
        c.save();
        c.translate(px + cell / 2, py + cell / 2); c.scale(sc, sc);
        gelRect(c, -cell / 2, -cell / 2, cell, cell, 14, col);
        var digits = String(t.v).length;
        text(c, t.v, 0, 3, digits <= 2 ? 50 : digits === 3 ? 42 : 34, t.v >= 128 ? "#3a1500" : "#04212e");
        c.restore();
    }
    this.box = { x: bx, y: by, w: size, h: size };
    if (!this.over && !(this.won && !this.keepGoing)) text(c, "Arrow keys or swipe with the mouse", DW / 2, DH - 18, 12, "#7f93a6", "center", "normal");
};
Game2048.prototype.drawOver = function (c) {
    if (this.won && !this.keepGoing && this.anim >= 1) this.app.overlay(c, "You made 2048!", "Score " + this.score, [["keep", "Keep going"], ["new", "New game"]], "#ffe14a");
    else if (this.over && this.anim >= 1) this.app.overlay(c, "No more moves", "Score " + this.score + (this.score >= this.best && this.score > 0 ? " · a new best!" : ""), [["new", "New game"], ["undo", "Undo"]]);
};
