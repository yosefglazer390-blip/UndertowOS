// Driftwood Solitaire: classic Klondike. Build the four suit piles up from Ace to King.
GAMES.push({
    info: {
        name: "Solitaire", kind: "Cards",
        icon: function (c, x, y, s) {
            c.save(); c.translate(x, y); c.rotate(-0.25); cardFace(c, -s * 0.38, -s * 0.36, s * 0.5, s * 0.7, { r: 12, s: 2 }); c.restore();
            c.save(); c.translate(x, y); c.rotate(0.18); cardFace(c, -s * 0.12, -s * 0.38, s * 0.5, s * 0.7, { r: 0, s: 0 }); c.restore();
        }
    },
    make: function (app) { return new Solitaire(app) }
});

var SUITS = ["♠", "♥", "♦", "♣"];
var RANKS = ["", "A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"];
var CW = 92, CH = 128;

function cardBack(c, x, y, w, h) {
    gelRect(c, x, y, w, h, 9, "#2b8fc4", "#0b3f5c");
    rr(c, x + 6, y + 6, w - 12, h - 12, 6); c.strokeStyle = "rgba(255,255,255,0.45)"; c.lineWidth = 1.5; c.stroke();
    // a little shell in the middle
    c.save(); c.translate(x + w / 2, y + h / 2 + 4);
    c.beginPath(); c.moveTo(0, w * 0.18);
    c.lineTo(-w * 0.22, -w * 0.05); c.quadraticCurveTo(0, -w * 0.32, w * 0.22, -w * 0.05); c.closePath();
    c.fillStyle = "rgba(255,255,255,0.35)"; c.fill();
    c.strokeStyle = "rgba(255,255,255,0.55)"; c.lineWidth = 1;
    for (var i = -2; i <= 2; i++) { c.beginPath(); c.moveTo(0, w * 0.18); c.lineTo(i * w * 0.09, -w * 0.15 + Math.abs(i) * w * 0.03); c.stroke() }
    c.restore();
}
function cardFace(c, x, y, w, h, card) {
    rr(c, x, y, w, h, 9);
    var g = c.createLinearGradient(0, y, 0, y + h); g.addColorStop(0, "#ffffff"); g.addColorStop(1, "#dfe9f0");
    c.fillStyle = g; c.fill(); c.lineWidth = 1; c.strokeStyle = "#7a8a98"; c.stroke();
    if (!card.r) {
        // the icon's blank card: show a big heart
        text(c, "♥", x + w / 2, y + h / 2, w * 0.6, "#d9304a"); return;
    }
    var red = card.s === 1 || card.s === 2, col = red ? "#d9304a" : "#1a2530";
    var k = w / CW;
    text(c, RANKS[card.r], x + 6 * k, y + 15 * k, 18 * k, col, "left");
    text(c, SUITS[card.s], x + 6 * k, y + 33 * k, 15 * k, col, "left");
    if (card.r > 10) {
        rr(c, x + 22 * k, y + 30 * k, w - 44 * k, h - 60 * k, 6 * k); c.fillStyle = red ? "rgba(217,48,74,0.10)" : "rgba(26,37,48,0.08)"; c.fill();
        text(c, RANKS[card.r], x + w / 2, y + h / 2 - 8 * k, 34 * k, col);
        text(c, SUITS[card.s], x + w / 2, y + h / 2 + 24 * k, 24 * k, col);
    } else text(c, SUITS[card.s], x + w / 2, y + h / 2 + 6 * k, 44 * k, col);
}

function Solitaire(app) {
    this.app = app; this.host = app.host;
    this.drawCount = this.host.load("sol.draw", 1);
    this.wins = this.host.load("sol.wins", 0);
    this.deal();
}
Solitaire.prototype.deal = function () {
    var deck = [];
    for (var s = 0; s < 4; s++) for (var r = 1; r <= 13; r++) deck.push({ s: s, r: r, up: false });
    shuffle(deck);
    this.tab = [[], [], [], [], [], [], []]; this.found = [[], [], [], []]; this.stock = []; this.waste = [];
    for (var i = 0; i < 7; i++) for (var j = 0; j <= i; j++) { var cd = deck.pop(); cd.up = j === i; this.tab[i].push(cd) }
    this.stock = deck;
    this.hist = []; this.drag = null; this.won = false; this.moves = 0; this.time = 0; this.started = false; this.flying = []; this.lastSec = -1;
    this.lastClick = { t: -9, key: "" };
};
Solitaire.prototype.snap = function () {
    function cp(p) { return p.map(function (c) { return { s: c.s, r: c.r, up: c.up } }) }
    return { tab: this.tab.map(cp), found: this.found.map(cp), stock: cp(this.stock), waste: cp(this.waste), moves: this.moves };
};
Solitaire.prototype.remember = function () { this.hist.push(this.snap()); if (this.hist.length > 200) this.hist.shift(); this.started = true };
Solitaire.prototype.undo = function () { var h = this.hist.pop(); if (!h) return; this.tab = h.tab; this.found = h.found; this.stock = h.stock; this.waste = h.waste; this.moves = h.moves; this.host.sound("slide") };

// ---- where things are ----
Solitaire.prototype.colX = function (i) { return 64 + i * (CW + 26) };
Solitaire.prototype.topY = function () { return TOP + 22 };
Solitaire.prototype.tabY = function () { return TOP + 22 + CH + 26 };
Solitaire.prototype.offsets = function (pile) {
    // how far apart cards sit in a column: closer when the column is long
    var down = 0, up = 0; for (var i = 0; i < pile.length; i++) { if (pile[i].up) up++; else down++ }
    var room = DH - this.tabY() - CH - 12, dd = 14, du = 30;
    var need = down * dd + Math.max(0, up - 1) * du;
    if (need > room) { var k = room / need; dd *= k; du *= k }
    var ys = [], y = 0;
    for (i = 0; i < pile.length; i++) { ys.push(y); y += pile[i].up ? du : dd }
    return ys;
};
Solitaire.prototype.hit = function (x, y) {
    var ty = this.topY();
    if (y >= ty && y <= ty + CH) {
        if (x >= this.colX(0) && x <= this.colX(0) + CW) return { pile: "stock" };
        var wx = this.colX(1), wn = this.drawCount === 3 ? Math.min(3, this.waste.length) : Math.min(1, this.waste.length);
        if (x >= wx && x <= wx + CW + (wn - 1) * 22 && this.waste.length) return { pile: "waste", i: this.waste.length - 1 };
        for (var f = 0; f < 4; f++) if (x >= this.colX(3 + f) && x <= this.colX(3 + f) + CW) return { pile: "found", n: f, i: this.found[f].length - 1 };
    }
    for (var t = 0; t < 7; t++) {
        var cx = this.colX(t); if (x < cx || x > cx + CW) continue;
        var pile = this.tab[t], ys = this.offsets(pile), y0 = this.tabY();
        for (var k = pile.length - 1; k >= 0; k--) if (y >= y0 + ys[k] && y <= y0 + ys[k] + CH) return { pile: "tab", n: t, i: k };
        if (!pile.length && y >= y0 && y <= y0 + CH) return { pile: "tab", n: t, i: -1 };
        return null;
    }
    return null;
};
Solitaire.prototype.cards = function (h) {
    if (!h) return [];
    if (h.pile === "waste") return this.waste.slice(-1);
    if (h.pile === "found") return this.found[h.n].slice(-1);
    if (h.pile === "tab") return h.i >= 0 ? this.tab[h.n].slice(h.i) : [];
    return [];
};
// ---- rules ----
Solitaire.prototype.canFound = function (card, f) {
    var p = this.found[f]; if (!p.length) return card.r === 1;
    var top = p[p.length - 1]; return top.s === card.s && card.r === top.r + 1;
};
Solitaire.prototype.canTab = function (card, t) {
    var p = this.tab[t]; if (!p.length) return card.r === 13;
    var top = p[p.length - 1]; if (!top.up) return false;
    var red = function (c) { return c.s === 1 || c.s === 2 };
    return red(top) !== red(card) && card.r === top.r - 1;
};
Solitaire.prototype.takeFrom = function (h, n) {
    if (h.pile === "waste") return this.waste.splice(this.waste.length - 1, 1);
    if (h.pile === "found") return this.found[h.n].splice(this.found[h.n].length - 1, 1);
    return this.tab[h.n].splice(h.i, n);
};
Solitaire.prototype.afterMove = function (from) {
    if (from && from.pile === "tab") { var p = this.tab[from.n]; if (p.length && !p[p.length - 1].up) p[p.length - 1].up = true }
    this.moves++;
    if (this.found.every(function (f) { return f.length === 13 })) this.win();
};
Solitaire.prototype.tryPlace = function (from, cards, x, y) {
    var to = this.hit(x, y); if (!to || !cards.length) return false;
    if (to.pile === "found" && cards.length === 1 && this.canFound(cards[0], to.n)) { this.remember(); this.found[to.n].push(this.takeFrom(from, 1)[0]); this.host.sound("drop"); this.afterMove(from); return true }
    if (to.pile === "tab" && !(from.pile === "tab" && from.n === to.n) && this.canTab(cards[0], to.n)) {
        this.remember(); var moved = this.takeFrom(from, cards.length); this.tab[to.n] = this.tab[to.n].concat(moved); this.host.sound("drop"); this.afterMove(from); return true;
    }
    return false;
};
// send a card where it fits best (double-click, or a click that isn't a drag)
Solitaire.prototype.autoMove = function (h) {
    var cards = this.cards(h); if (!cards.length || !cards[0].up) return false;
    if (cards.length === 1) for (var f = 0; f < 4; f++) if (this.canFound(cards[0], f)) { this.remember(); this.found[f].push(this.takeFrom(h, 1)[0]); this.host.sound("drop"); this.afterMove(h); return true }
    for (var t = 0; t < 7; t++) {
        if (h.pile === "tab" && h.n === t) continue;
        if (cards[0].r === 13 && !this.tab[t].length && h.pile === "tab" && h.i === 0) continue;   // a king already at the bottom
        if (this.canTab(cards[0], t)) { this.remember(); this.tab[t] = this.tab[t].concat(this.takeFrom(h, cards.length)); this.host.sound("drop"); this.afterMove(h); return true }
    }
    return false;
};
Solitaire.prototype.drawStock = function () {
    this.remember();
    if (!this.stock.length) {
        if (!this.waste.length) return;
        this.stock = this.waste.reverse().map(function (c) { c.up = false; return c }); this.waste = []; this.host.sound("slide"); return;
    }
    for (var i = 0; i < this.drawCount && this.stock.length; i++) { var c = this.stock.pop(); c.up = true; this.waste.push(c) }
    this.host.sound("tick");
};
Solitaire.prototype.allUp = function () { return !this.stock.length && !this.waste.length && this.tab.every(function (p) { return p.every(function (c) { return c.up }) }) };
Solitaire.prototype.finish = function () {
    // move everything home one card at a time
    var self = this;
    var step = function () {
        if (self.won) return;
        for (var t = 0; t < 7; t++) { var p = self.tab[t]; if (p.length && self.autoMove({ pile: "tab", n: t, i: p.length - 1 })) { self.app.later(0.07, step); return } }
    };
    step();
};
Solitaire.prototype.win = function () {
    this.won = true; this.wins++; this.host.save("sol.wins", this.wins);
    var self = this; this.app.later(0.2, function () { self.host.sound("win") });
    // cards bounce off the foundations
    this.flying = [];
    for (var f = 0; f < 4; f++) for (var k = 0; k < 13; k++) this.flying.push({ s: f, r: 13 - k, x: this.colX(3 + f), y: this.topY(), vx: -(Math.random() * 6 + 2) * (Math.random() < 0.5 ? 1 : -1), vy: -Math.random() * 6, delay: (f * 13 + k) * 0.08 });
};

Solitaire.prototype.status = function () { return this.moves + " moves  ·  " + clock(this.time) + "  ·  won " + this.wins };
Solitaire.prototype.bar = function () {
    return [{ id: "d1", label: "Draw 1", on: this.drawCount === 1 }, { id: "d3", label: "Draw 3", on: this.drawCount === 3 },
            { id: "finish", label: "Finish", disabled: !this.allUp() || this.won }, { id: "undo", label: "Undo", disabled: !this.hist.length },
            { id: "new", label: "New game" }];
};
Solitaire.prototype.command = function (id) {
    if (id === "new") this.deal();
    else if (id === "undo") this.undo();
    else if (id === "finish") this.finish();
    else if (id === "d1" || id === "d3") { var n = id === "d1" ? 1 : 3; if (n !== this.drawCount) { this.drawCount = n; this.host.save("sol.draw", n); this.deal() } }
};
Solitaire.prototype.key = function (k) { if (k === "u" || k === "Backspace") this.undo(); else if (k === "Space") this.drawStock(); else if (k === "n") this.deal() };
Solitaire.prototype.press = function (x, y) {
    if (this.won) return;
    var h = this.hit(x, y); if (!h) return;
    if (h.pile === "stock") { this.drawStock(); return }
    var cards = this.cards(h);
    if (h.pile === "tab" && h.i >= 0 && !cards[0].up) return;
    if (!cards.length) return;
    var key = h.pile + (h.n || 0) + ":" + h.i, dbl = this.app.t - this.lastClick.t < 0.35 && this.lastClick.key === key;
    this.lastClick = { t: this.app.t, key: key };
    if (dbl) { this.autoMove(h); this.drag = null; return }
    var ox, oy;
    if (h.pile === "tab") { ox = this.colX(h.n); oy = this.tabY() + this.offsets(this.tab[h.n])[h.i] }
    else if (h.pile === "waste") { var wn = this.drawCount === 3 ? Math.min(3, this.waste.length) : 1; ox = this.colX(1) + (wn - 1) * 22; oy = this.topY() }
    else { ox = this.colX(3 + h.n); oy = this.topY() }
    this.drag = { from: h, cards: cards, dx: x - ox, dy: y - oy, x: x, y: y, sx: x, sy: y, moved: false };
};
Solitaire.prototype.move = function (x, y) {
    if (!this.drag) return false;
    this.drag.x = x; this.drag.y = y;
    if (Math.abs(x - this.drag.sx) + Math.abs(y - this.drag.sy) > 6) this.drag.moved = true;
    return true;
};
Solitaire.prototype.release = function (x, y) {
    var d = this.drag; this.drag = null; if (!d) return;
    if (!d.moved) return;
    // drop where the card's middle is
    var cx = x - d.dx + CW / 2, cy = y - d.dy + 20;
    if (!this.tryPlace(d.from, d.cards, cx, cy)) this.host.sound("slide");
};
Solitaire.prototype.tick = function (dt) {
    if (this.started && !this.won) { this.time += dt; var s = Math.floor(this.time); if (s !== this.lastSec) { this.lastSec = s; return true } }
    if (this.flying.length) {
        for (var i = 0; i < this.flying.length; i++) {
            var f = this.flying[i]; if (f.delay > 0) { f.delay -= dt; continue }
            f.vy += 0.5; f.x += f.vx; f.y += f.vy;
            if (f.y > DH - CH) { f.y = DH - CH; f.vy = -f.vy * 0.75 }
        }
        this.flying = this.flying.filter(function (f) { return f.x > -CW && f.x < DW + CW });
        return true;
    }
    return !!this.drag;
};
Solitaire.prototype.slot = function (c, x, y, label) {
    rr(c, x, y, CW, CH, 9); c.fillStyle = "rgba(127,233,255,0.06)"; c.fill();
    c.strokeStyle = "rgba(127,233,255,0.3)"; c.lineWidth = 1.5; c.stroke();
    if (label) text(c, label, x + CW / 2, y + CH / 2, 30, "rgba(127,233,255,0.3)");
};
Solitaire.prototype.draw = function (c) {
    var ty = this.topY(), self = this, d = this.drag;
    var dragging = function (pile, n, i) { return d && d.moved && d.from.pile === pile && (d.from.n || 0) === (n || 0) && i >= d.from.i };
    // stock
    if (this.stock.length) { cardBack(c, this.colX(0), ty, CW, CH); if (this.stock.length > 1) text(c, this.stock.length, this.colX(0) + CW / 2, ty + CH + 12, 11, "#7f93a6", "center", "normal") }
    else this.slot(c, this.colX(0), ty, "↻");
    // waste
    var wn = this.drawCount === 3 ? Math.min(3, this.waste.length) : Math.min(1, this.waste.length);
    if (!this.waste.length) this.slot(c, this.colX(1), ty, "");
    for (var i = 0; i < wn; i++) {
        var wi = this.waste.length - wn + i;
        if (dragging("waste", 0, wi)) continue;
        cardFace(c, this.colX(1) + i * 22, ty, CW, CH, this.waste[wi]);
    }
    // foundations
    for (var f = 0; f < 4; f++) {
        var p = this.found[f];
        if (p.length - (dragging("found", f, p.length - 1) ? 1 : 0) > 0) cardFace(c, this.colX(3 + f), ty, CW, CH, p[p.length - 1 - (dragging("found", f, p.length - 1) ? 1 : 0)]);
        else this.slot(c, this.colX(3 + f), ty, "A");
    }
    // tableau
    for (var t = 0; t < 7; t++) {
        var pile = this.tab[t], ys = this.offsets(pile), y0 = this.tabY(), x0 = this.colX(t);
        if (!pile.length) this.slot(c, x0, y0, "K");
        for (var k = 0; k < pile.length; k++) {
            if (dragging("tab", t, k)) break;
            if (pile[k].up) cardFace(c, x0, y0 + ys[k], CW, CH, pile[k]); else cardBack(c, x0, y0 + ys[k], CW, CH);
        }
    }
    // the cards being dragged, on top
    if (d && d.moved) {
        c.save(); c.shadowColor = "rgba(0,0,0,0.5)"; c.shadowBlur = 16; c.shadowOffsetY = 6;
        for (i = 0; i < d.cards.length; i++) cardFace(c, d.x - d.dx, d.y - d.dy + i * 30, CW, CH, d.cards[i]);
        c.restore();
    }
    for (i = 0; i < this.flying.length; i++) if (this.flying[i].delay <= 0) cardFace(c, this.flying[i].x, this.flying[i].y, CW, CH, this.flying[i]);
    if (!this.started) text(c, "Drag cards, or double-click one to send it where it fits. Click the deck to turn cards over.", DW / 2, DH - 14, 12, "#7f93a6", "center", "normal");
};
Solitaire.prototype.drawOver = function (c) {
    if (this.won && !this.flying.length) this.app.overlay(c, "You won!", "Moves " + this.moves + "  ·  Time " + clock(this.time), [["new", "Deal again"]], "#ffe14a");
};
