.pragma library
// Made by tools/build-arcade.py from assets/arcade/src. Edit those, not this.
// Tide Pool: Undertow's games. Everything is drawn on one canvas, so the same code runs in
// the OS (a QML Canvas) and in a web page. Avoid things QML's canvas lacks: offscreen
// canvases, setLineDash, ellipse(), roundRect(), filters, optional chaining.
//
// The host (QML or web page) provides:
//   host.sound(name)         play a short sound
//   host.load(key, fallback) read a saved value (JSON-able)
//   host.save(key, value)    keep a value between runs
// and calls app.draw(ctx, w, h), app.tick(seconds) → true if it needs drawing again,
// app.press(x, y, button), app.release(x, y, button), app.move(x, y), app.key(name) on a key
// press (repeats are fine), app.keyUp(name) when the key is let go.
// Key names: Left Right Up Down Space Enter Escape Backspace Shift Ctrl, or a single
// lower-case letter/digit.

var DW = 960, DH = 680, TOP = 58;          // design size; the top bar's height
var GAMES = [];                             // each game file adds itself here

// ---------------- drawing helpers ----------------
function rr(c, x, y, w, h, r) {
    r = Math.max(0, Math.min(r, w / 2, h / 2));
    c.beginPath();
    c.moveTo(x + r, y);
    c.arcTo(x + w, y, x + w, y + h, r);
    c.arcTo(x + w, y + h, x, y + h, r);
    c.arcTo(x, y + h, x, y, r);
    c.arcTo(x, y, x + w, y, r);
    c.closePath();
}
function font(size, weight) { return (weight || "bold") + " " + Math.round(size) + "px 'Noto Sans', 'DejaVu Sans', sans-serif" }
function text(c, s, x, y, size, col, align, weight) {
    c.font = font(size, weight); c.fillStyle = col || "#e8edf2";
    c.textAlign = align || "center"; c.textBaseline = "middle";
    c.fillText(String(s), x, y);
}
function textW(c, s, size, weight) { c.font = font(size, weight); return c.measureText(String(s)).width }
function circle(c, x, y, r) { c.beginPath(); c.arc(x, y, r, 0, Math.PI * 2) }
function inside(p, b) { return p.x >= b.x && p.x <= b.x + b.w && p.y >= b.y && p.y <= b.y + b.h }
function pad2(n) { n = String(n); return n.length < 2 ? "0" + n : n }
function clock(sec) { sec = Math.floor(sec); return Math.floor(sec / 60) + ":" + pad2(sec % 60) }
function shuffle(a) { for (var i = a.length - 1; i > 0; i--) { var j = Math.floor(Math.random() * (i + 1)); var t = a[i]; a[i] = a[j]; a[j] = t } return a }
function lerp(a, b, t) { return a + (b - a) * t }
function ease(t) { t = Math.max(0, Math.min(1, t)); return 1 - Math.pow(1 - t, 3) }
function mix(hexA, hexB, t) {
    function p(h) { h = h.replace("#", ""); return [parseInt(h.slice(0, 2), 16), parseInt(h.slice(2, 4), 16), parseInt(h.slice(4, 6), 16)] }
    var a = p(hexA), b = p(hexB), o = "#";
    for (var i = 0; i < 3; i++) { var v = Math.round(lerp(a[i], b[i], t)).toString(16); o += v.length < 2 ? "0" + v : v }
    return o;
}

// The dark glass panel used everywhere in Undertow
function glass(c, x, y, w, h, r, alpha) {
    r = r === undefined ? 14 : r;
    c.save();
    c.globalAlpha = alpha === undefined ? 1 : alpha;
    rr(c, x, y, w, h, r);
    var g = c.createLinearGradient(0, y, 0, y + h);
    g.addColorStop(0, "#34414f"); g.addColorStop(0.07, "#222b35"); g.addColorStop(1, "#11161d");
    c.fillStyle = g; c.fill();
    c.lineWidth = 1; c.strokeStyle = "rgba(255,255,255,0.22)"; c.stroke();
    rr(c, x + 1.5, y + 1.5, w - 3, Math.min(34, h / 3), Math.max(0, r - 1.5));
    var s = c.createLinearGradient(0, y, 0, y + Math.min(34, h / 3));
    s.addColorStop(0, "rgba(255,255,255,0.14)"); s.addColorStop(1, "rgba(255,255,255,0)");
    c.fillStyle = s; c.fill();
    c.restore();
}

// A glossy "gel" shape filled with a colour: bubbles, tiles, pieces
function gelRect(c, x, y, w, h, r, col, edge) {
    rr(c, x, y, w, h, r);
    var g = c.createLinearGradient(0, y, 0, y + h);
    g.addColorStop(0, mix(col, "#ffffff", 0.45)); g.addColorStop(0.5, col); g.addColorStop(1, mix(col, "#000000", 0.35));
    c.fillStyle = g; c.fill();
    c.lineWidth = 1; c.strokeStyle = edge || mix(col, "#000000", 0.5); c.stroke();
    rr(c, x + w * 0.08, y + h * 0.05, w * 0.84, h * 0.42, Math.max(0, r * 0.8));
    var s = c.createLinearGradient(0, y, 0, y + h * 0.47);
    s.addColorStop(0, "rgba(255,255,255,0.75)"); s.addColorStop(1, "rgba(255,255,255,0.05)");
    c.fillStyle = s; c.fill();
}
function gelBall(c, x, y, r, col) {
    circle(c, x, y, r);
    var g = c.createRadialGradient(x - r * 0.3, y - r * 0.35, r * 0.1, x, y, r);
    g.addColorStop(0, mix(col, "#ffffff", 0.55)); g.addColorStop(0.55, col); g.addColorStop(1, mix(col, "#000000", 0.45));
    c.fillStyle = g; c.fill();
    c.lineWidth = 1; c.strokeStyle = mix(col, "#000000", 0.55); c.stroke();
    c.save(); c.translate(x - r * 0.12, y - r * 0.42); c.scale(1, 0.55);
    circle(c, 0, 0, r * 0.62);
    var s = c.createLinearGradient(0, -r * 0.62, 0, r * 0.62);
    s.addColorStop(0, "rgba(255,255,255,0.85)"); s.addColorStop(1, "rgba(255,255,255,0)");
    c.fillStyle = s; c.fill(); c.restore();
}

// The ocean behind everything. `t` moves the bubbles (pass 0 to keep them still)
function ocean(c, t) {
    var g = c.createLinearGradient(0, 0, 0, DH);
    g.addColorStop(0, "#0b3550"); g.addColorStop(0.45, "#072236"); g.addColorStop(1, "#030c14");
    c.fillStyle = g; c.fillRect(0, 0, DW, DH);
    // light from above
    c.save();
    for (var i = 0; i < 5; i++) {
        var x = 120 + i * 190 + Math.sin(t * 0.2 + i) * 20;
        var rg = c.createLinearGradient(0, 0, 0, DH * 0.8);
        rg.addColorStop(0, "rgba(140,230,255,0.10)"); rg.addColorStop(1, "rgba(140,230,255,0)");
        c.fillStyle = rg;
        c.beginPath(); c.moveTo(x - 30, 0); c.lineTo(x + 40, 0); c.lineTo(x + 160, DH * 0.8); c.lineTo(x + 20, DH * 0.8); c.closePath(); c.fill();
    }
    // bubbles
    for (var b = 0; b < 22; b++) {
        var sp = 14 + (b % 5) * 7, r = 2 + (b * 7 % 9) * 0.7;
        var by = DH + 20 - ((t * sp + b * 131) % (DH + 60));
        var bx = (b * 173) % DW + Math.sin(t * 0.8 + b) * 8;
        circle(c, bx, by, r);
        c.strokeStyle = "rgba(190,240,255,0.28)"; c.lineWidth = 1; c.stroke();
        circle(c, bx - r * 0.35, by - r * 0.35, r * 0.3); c.fillStyle = "rgba(255,255,255,0.35)"; c.fill();
    }
    c.restore();
}

// ---------------- the app ----------------
function Arcade(host) {
    this.host = host;
    this.t = 0;
    this.cur = null;          // the game being played, or null for the hub
    this.curInfo = null;
    this.ui = [];             // buttons drawn this frame: {id, x, y, w, h, disabled}
    this.mouse = { x: -1, y: -1 };
    this.view = { s: 1, ox: 0, oy: 0 };
    this.dirty = true;
    this.timers = [];         // [{at, fn}] — QML has no setTimeout, so games use app.later()
}
Arcade.prototype.later = function (sec, fn) { this.timers.push({ at: this.t + sec, fn: fn }) };
Arcade.prototype.toDesign = function (x, y) { var v = this.view; return { x: (x - v.ox) / v.s, y: (y - v.oy) / v.s } };

// A button: draws it and remembers where it is for clicks
Arcade.prototype.button = function (c, id, x, y, w, h, label, o) {
    o = o || {};
    var hot = !o.disabled && inside(this.mouse, { x: x, y: y, w: w, h: h });
    c.save();
    if (o.disabled) c.globalAlpha = 0.4;
    rr(c, x, y, w, h, o.r === undefined ? Math.min(12, h / 2) : o.r);
    var g = c.createLinearGradient(0, y, 0, y + h);
    if (o.on) { g.addColorStop(0, "#c4f1ff"); g.addColorStop(0.5, "#3fc8ff"); g.addColorStop(0.51, "#2a90b8"); g.addColorStop(1, "#38b0de") }
    else if (hot) { g.addColorStop(0, "#5a6a7a"); g.addColorStop(0.5, "#3a4856"); g.addColorStop(0.51, "#2a3540"); g.addColorStop(1, "#33414e") }
    else { g.addColorStop(0, "#46525f"); g.addColorStop(0.5, "#2c3641"); g.addColorStop(0.51, "#1f2730"); g.addColorStop(1, "#28323c") }
    c.fillStyle = g; c.fill();
    c.lineWidth = 1; c.strokeStyle = o.on ? "#bff0ff" : (hot ? "rgba(255,255,255,0.5)" : "rgba(255,255,255,0.25)"); c.stroke();
    text(c, label, x + w / 2, y + h / 2 + 1, o.size || 14, o.on ? "#03202c" : "#e8edf2");
    c.restore();
    this.ui.push({ id: id, x: x, y: y, w: w, h: h, disabled: !!o.disabled });
};

// A box in the middle with a title, a line of text and some buttons (game over, paused…)
Arcade.prototype.overlay = function (c, title, sub, buttons, col) {
    c.save();
    c.fillStyle = "rgba(2,10,18,0.55)"; c.fillRect(0, TOP, DW, DH - TOP);
    var w = 440, h = 200, x = (DW - w) / 2, y = TOP + (DH - TOP - h) / 2;
    glass(c, x, y, w, h, 18);
    text(c, title, DW / 2, y + 58, 34, col || "#7fe9ff");
    if (sub) text(c, sub, DW / 2, y + 102, 16, "#a3b1c0", "center", "normal");
    var bw = 150, gap = 14, total = buttons.length * bw + (buttons.length - 1) * gap, bx = (DW - total) / 2;
    for (var i = 0; i < buttons.length; i++) this.button(c, "g:" + buttons[i][0], bx + i * (bw + gap), y + 132, bw, 42, buttons[i][1], { on: i === 0, size: 15 });
    c.restore();
};

Arcade.prototype.open = function (i) {
    var G = GAMES[i];
    this.curInfo = G.info;
    this.cur = G.make(this);
    this.host.sound("click");
    this.dirty = true;
};
Arcade.prototype.back = function () {
    if (this.cur && this.cur.leave) this.cur.leave();
    this.cur = null; this.curInfo = null; this.timers = []; this.host.sound("click"); this.dirty = true;
};

Arcade.prototype.draw = function (c, w, h) {
    var s = Math.min(w / DW, h / DH), ox = (w - DW * s) / 2, oy = (h - DH * s) / 2;
    this.view = { s: s, ox: ox, oy: oy };
    this.ui = [];
    c.save();
    c.fillStyle = "#030c14"; c.fillRect(0, 0, w, h);
    c.translate(ox, oy); c.scale(s, s);
    c.beginPath(); c.rect(0, 0, DW, DH); c.clip();
    if (this.cur) {
        ocean(c, 0);
        this.cur.draw(c);
        this.drawBar(c);
        if (this.cur.drawOver) this.cur.drawOver(c);
    } else this.drawHub(c);
    c.restore();
    this.dirty = false;
};

Arcade.prototype.drawBar = function (c) {
    glass(c, 8, 8, DW - 16, TOP - 14, 12);
    this.button(c, "back", 16, 14, 92, TOP - 26, "◀ Games", { size: 13 });
    text(c, this.curInfo.name, 122, TOP / 2 - 2, 20, "#ffffff", "left");
    var tw = textW(c, this.curInfo.name, 20);
    var st = this.cur.status ? this.cur.status() : "";
    if (st) text(c, st, 122 + tw + 18, TOP / 2 - 2, 14, "#a3b1c0", "left", "normal");
    var bar = this.cur.bar ? this.cur.bar() : [];
    var x = DW - 16;
    for (var i = bar.length - 1; i >= 0; i--) {
        var b = bar[i], bw = b.w || Math.max(70, textW(c, b.label, 13) + 26);
        x -= bw;
        this.button(c, "bar:" + b.id, x, 14, bw, TOP - 26, b.label, { on: b.on, disabled: b.disabled, size: 13 });
        x -= 6;
    }
};

Arcade.prototype.drawHub = function (c) {
    ocean(c, this.t);
    // title
    c.save();
    text(c, "Tide Pool", DW / 2, 70, 52, "#ffffff");
    c.globalAlpha = 0.9;
    text(c, "Games for Undertow", DW / 2, 112, 16, "#7fe9ff", "center", "normal");
    c.restore();
    var n = GAMES.length, cols = 4, gx = 14, gy = 14, rows = Math.ceil(n / cols);
    var top = 146, room = DH - top - 18;
    var cw = 214, ch = Math.min(150, (room - (rows - 1) * gy) / rows);
    var wide = ch < 130;                     // lots of games: icon on the left, words on the right
    this.hubCards = [];
    for (var i = 0; i < n; i++) {
        var r = Math.floor(i / cols), k = i % cols, inRow = Math.min(cols, n - r * cols);
        var x0 = (DW - (inRow * cw + (inRow - 1) * gx)) / 2;
        var x = x0 + k * (cw + gx), y = top + r * (ch + gy);
        var box = { x: x, y: y, w: cw, h: ch };
        var hot = inside(this.mouse, box);
        c.save();
        if (hot) { c.translate(x + cw / 2, y + ch / 2); c.scale(1.04, 1.04); c.translate(-(x + cw / 2), -(y + ch / 2)) }
        glass(c, x, y, cw, ch, 16);
        if (hot) { rr(c, x, y, cw, ch, 16); c.lineWidth = 2; c.strokeStyle = "#7fe9ff"; c.stroke() }
        var info = GAMES[i].info;
        if (wide) {
            var is = Math.min(70, ch - 30);
            c.save(); info.icon(c, x + 14 + is / 2, y + ch / 2, is); c.restore();
            var tx = x + 26 + is, nameSize = textW(c, info.name, 16) > cw - (tx - x) - 16 ? 14 : 16;
            text(c, info.name, tx, y + ch / 2 - 10, nameSize, "#ffffff", "left");
            text(c, info.kind, tx, y + ch / 2 + 13, 12, "#7f93a6", "left", "normal");
        } else {
            c.save(); info.icon(c, x + cw / 2, y + ch * 0.4, ch * 0.5); c.restore();
            text(c, info.name, x + cw / 2, y + ch - 38, 17, "#ffffff");
            text(c, info.kind, x + cw / 2, y + ch - 17, 12, "#7f93a6", "center", "normal");
        }
        c.restore();
        this.hubCards.push(box);
    }
};

Arcade.prototype.tick = function (dt) {
    dt = Math.min(dt, 0.1);
    this.t += dt;
    if (this.timers.length) {
        var due = this.timers.filter(function (x) { return x.at <= this.t }, this);
        this.timers = this.timers.filter(function (x) { return x.at > this.t }, this);
        for (var i = 0; i < due.length; i++) { due[i].fn(); this.dirty = true }
    }
    var again = this.cur ? !!(this.cur.tick && this.cur.tick(dt)) : true;
    var d = this.dirty;
    return again || d || this.timers.length > 0;
};

Arcade.prototype.press = function (x, y, button) {
    var p = this.toDesign(x, y); this.mouse = p; this.dirty = true;
    for (var i = this.ui.length - 1; i >= 0; i--) {
        var b = this.ui[i];
        if (!inside(p, b)) continue;
        if (b.disabled) return;
        if (b.id === "back") { this.back(); return }
        if (b.id.indexOf("bar:") === 0) { this.host.sound("click"); this.cur.command(b.id.slice(4)); return }
        if (b.id.indexOf("g:") === 0) { this.host.sound("click"); this.cur.command(b.id.slice(2)); return }
    }
    if (!this.cur) {
        if (this.hubCards) for (var k = 0; k < this.hubCards.length; k++) if (inside(p, this.hubCards[k])) { this.open(k); return }
        return;
    }
    if (this.cur.press) this.cur.press(p.x, p.y, button || 0);
};
Arcade.prototype.release = function (x, y, button) {
    var p = this.toDesign(x, y); this.dirty = true;
    if (this.cur && this.cur.release) this.cur.release(p.x, p.y, button || 0);
};
Arcade.prototype.move = function (x, y) {
    var p = this.toDesign(x, y), was = this.mouse; this.mouse = p;
    // redraw when the pointer crosses a button or card edge
    var test = this.ui.concat(this.cur ? [] : (this.hubCards || []));
    for (var i = 0; i < test.length; i++) if (inside(p, test[i]) !== inside(was, test[i])) { this.dirty = true; break }
    if (this.cur && this.cur.move && this.cur.move(p.x, p.y)) this.dirty = true;
};
Arcade.prototype.keyUp = function (k) { if (this.cur && this.cur.keyUp) this.cur.keyUp(k) };
Arcade.prototype.key = function (k) {
    this.dirty = true;
    if (!this.cur) return;
    if (this.cur.key) this.cur.key(k);
};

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

// Sea Mines: open every safe square without touching a mine. Numbers say how many mines
// are next to a square. Right click puts a buoy on a square you think hides a mine.
GAMES.push({
    info: {
        name: "Sea Mines", kind: "Puzzle",
        icon: function (c, x, y, s) {
            for (var i = 0; i < 9; i++) {
                var tx = x - s * 0.45 + (i % 3) * s * 0.31, ty = y - s * 0.45 + Math.floor(i / 3) * s * 0.31;
                if (i === 4 || i === 1 || i === 7) { rr(c, tx, ty, s * 0.29, s * 0.29, 5); c.fillStyle = "#16324a"; c.fill() }
                else gelRect(c, tx, ty, s * 0.29, s * 0.29, 5, "#3fa9d6");
            }
            text(c, "2", x - s * 0.45 + s * 0.31 + s * 0.145, y - s * 0.45 + s * 0.15, s * 0.2, "#7fe9ff");
            seaMine(c, x, y, s * 0.12);
            text(c, "1", x - s * 0.45 + s * 0.31 + s * 0.145, y - s * 0.45 + 2 * s * 0.31 + s * 0.15, s * 0.2, "#5cff9a");
        }
    },
    make: function (app) { return new Mines(app) }
});

var M_LEVELS = [{ name: "Easy", w: 9, h: 9, n: 10 }, { name: "Medium", w: 16, h: 16, n: 40 }, { name: "Hard", w: 30, h: 16, n: 99 }];
var M_NUM = ["", "#7fe9ff", "#5cff9a", "#ff8a7a", "#b48cff", "#ffb84a", "#4ad9d9", "#ffffff", "#c3c3c3"];

function seaMine(c, x, y, r) {
    c.save();
    c.strokeStyle = "#1a1f25"; c.lineWidth = Math.max(1.5, r * 0.28); c.lineCap = "round";
    for (var i = 0; i < 8; i++) {
        var a = i * Math.PI / 4;
        c.beginPath(); c.moveTo(x + Math.cos(a) * r * 0.6, y + Math.sin(a) * r * 0.6); c.lineTo(x + Math.cos(a) * r * 1.45, y + Math.sin(a) * r * 1.45); c.stroke();
    }
    gelBall(c, x, y, r, "#3b434c");
    c.restore();
}
function buoy(c, x, y, s) {
    c.save();
    c.strokeStyle = "#d8dee6"; c.lineWidth = Math.max(1.5, s * 0.08);
    c.beginPath(); c.moveTo(x, y + s * 0.38); c.lineTo(x, y - s * 0.4); c.stroke();
    c.beginPath(); c.moveTo(x, y - s * 0.4); c.lineTo(x + s * 0.36, y - s * 0.26); c.lineTo(x, y - s * 0.1); c.closePath();
    c.fillStyle = "#ff5a4f"; c.fill();
    gelBall(c, x, y + s * 0.26, s * 0.2, "#ff6f4f");
    c.restore();
}

function Mines(app) {
    this.app = app; this.host = app.host;
    this.level = this.host.load("mines.level", 0);
    this.bests = this.host.load("mines.bests", [0, 0, 0]);
    this.start();
}
Mines.prototype.start = function () {
    var L = M_LEVELS[this.level];
    this.w = L.w; this.h = L.h; this.n = L.n;
    this.mine = []; this.open = []; this.flag = []; this.num = [];
    for (var i = 0; i < this.w * this.h; i++) { this.mine.push(false); this.open.push(false); this.flag.push(false); this.num.push(0) }
    this.placed = false; this.state = "ready"; this.time = 0; this.boom = -1; this.shown = 0; this.press_ = -1; this.newBest = false;
    this.lastSec = -1;
};
Mines.prototype.nb = function (i, fn) {
    var x = i % this.w, y = Math.floor(i / this.w);
    for (var dy = -1; dy <= 1; dy++) for (var dx = -1; dx <= 1; dx++) {
        if (!dx && !dy) continue;
        var nx = x + dx, ny = y + dy;
        if (nx >= 0 && ny >= 0 && nx < this.w && ny < this.h) fn(ny * this.w + nx);
    }
};
Mines.prototype.place = function (safe) {
    var keep = {}; keep[safe] = true; this.nb(safe, function (j) { keep[j] = true });
    var spots = []; for (var i = 0; i < this.w * this.h; i++) if (!keep[i]) spots.push(i);
    shuffle(spots);
    for (i = 0; i < this.n; i++) this.mine[spots[i]] = true;
    for (i = 0; i < this.w * this.h; i++) { var k = 0, self = this; this.nb(i, function (j) { if (self.mine[j]) k++ }); this.num[i] = k }
    this.placed = true;
};
Mines.prototype.reveal = function (i) {
    if (this.open[i] || this.flag[i]) return 0;
    if (this.mine[i]) { this.lose(i); return 0 }
    var stack = [i], count = 0, self = this;
    while (stack.length) {
        var j = stack.pop(); if (this.open[j] || this.flag[j]) continue;
        this.open[j] = true; count++;
        if (this.num[j] === 0) this.nb(j, function (k) { if (!self.open[k] && !self.flag[k]) stack.push(k) });
    }
    return count;
};
Mines.prototype.click = function (i) {
    if (this.state === "won" || this.state === "lost") return;
    if (!this.placed) { this.place(i); this.state = "playing" }
    if (this.open[i]) { this.chord(i); return }
    var n = this.reveal(i);
    if (this.state === "lost") return;
    if (n) this.host.sound(n > 1 ? "pop" : "tick");
    this.check();
};
Mines.prototype.chord = function (i) {
    var flags = 0, self = this; this.nb(i, function (j) { if (self.flag[j]) flags++ });
    if (flags !== this.num[i] || !this.num[i]) return;
    var n = 0; this.nb(i, function (j) { if (self.state !== "lost") n += self.reveal(j) });
    if (this.state === "lost") return;
    if (n) this.host.sound("pop");
    this.check();
};
Mines.prototype.toggleFlag = function (i) {
    if (this.open[i] || this.state === "won" || this.state === "lost") return;
    this.flag[i] = !this.flag[i]; this.host.sound("flag");
};
Mines.prototype.check = function () {
    for (var i = 0; i < this.w * this.h; i++) if (!this.mine[i] && !this.open[i]) return;
    this.state = "won";
    for (i = 0; i < this.w * this.h; i++) if (this.mine[i]) this.flag[i] = true;
    var t = Math.max(1, Math.floor(this.time));
    if (!this.bests[this.level] || t < this.bests[this.level]) { this.bests[this.level] = t; this.newBest = true; this.host.save("mines.bests", this.bests) }
    var self = this; this.app.later(0.1, function () { self.host.sound("win") });
};
Mines.prototype.lose = function (i) {
    this.state = "lost"; this.boom = i; this.host.sound("boom");
    var self = this; this.app.later(1.1, function () { if (self.state === "lost") self.shown = 1 });
};
Mines.prototype.flagsLeft = function () { var f = 0; for (var i = 0; i < this.flag.length; i++) if (this.flag[i]) f++; return this.n - f };

Mines.prototype.geom = function () {
    var areaW = DW - 60, areaH = DH - TOP - 70;
    var cell = Math.floor(Math.min(areaW / this.w, areaH / this.h, 46));
    var w = cell * this.w, h = cell * this.h;
    return { cell: cell, x: Math.round((DW - w) / 2), y: Math.round(TOP + 22 + (areaH - h) / 2), w: w, h: h };
};
Mines.prototype.cellAt = function (px, py) {
    var g = this.geom(), x = Math.floor((px - g.x) / g.cell), y = Math.floor((py - g.y) / g.cell);
    return x >= 0 && y >= 0 && x < this.w && y < this.h ? y * this.w + x : -1;
};

Mines.prototype.status = function () {
    var b = this.bests[this.level];
    return "Mines left " + this.flagsLeft() + "   ·   Time " + clock(this.time) + (b ? "   ·   Best " + clock(b) : "");
};
Mines.prototype.bar = function () {
    var self = this, b = M_LEVELS.map(function (L, i) { return { id: "lv" + i, label: L.name, on: self.level === i } });
    b.push({ id: "new", label: "New game" });
    return b;
};
Mines.prototype.command = function (id) {
    if (id.indexOf("lv") === 0) { this.level = Number(id.slice(2)); this.host.save("mines.level", this.level); this.start() }
    else if (id === "new") this.start();
};
Mines.prototype.press = function (x, y, button) {
    var i = this.cellAt(x, y); if (i < 0) return;
    if (button === 2) this.toggleFlag(i);
    else if (button === 1) { if (this.open[i]) this.chord(i) }
    else this.press_ = i;
};
Mines.prototype.release = function (x, y, button) {
    if (button !== 0) return;
    var i = this.cellAt(x, y), p = this.press_; this.press_ = -1;
    if (i >= 0 && i === p) this.click(i);
};
Mines.prototype.key = function (k) { if (k === "n" || k === "Enter" && this.state !== "playing") this.start() };
Mines.prototype.tick = function (dt) {
    if (this.state === "playing") {
        this.time += dt;
        var s = Math.floor(this.time); if (s !== this.lastSec) { this.lastSec = s; return true }
    }
    return this.state === "lost" && !this.shown;
};
Mines.prototype.draw = function (c) {
    var g = this.geom(), cs = g.cell;
    glass(c, g.x - 12, g.y - 12, g.w + 24, g.h + 24, 16);
    var boomAge = this.state === "lost" ? 1 : 0;
    for (var i = 0; i < this.w * this.h; i++) {
        var x = g.x + (i % this.w) * cs, y = g.y + Math.floor(i / this.w) * cs;
        var showMine = this.state === "lost" && this.mine[i] && !this.flag[i];
        if (this.open[i] || showMine) {
            c.fillStyle = i === this.boom ? "#a3202a" : ((i % this.w + Math.floor(i / this.w)) % 2 ? "#10283c" : "#132e44");
            c.fillRect(x, y, cs, cs);
            c.strokeStyle = "rgba(127,233,255,0.08)"; c.lineWidth = 1; c.strokeRect(x + 0.5, y + 0.5, cs - 1, cs - 1);
            if (showMine) seaMine(c, x + cs / 2, y + cs / 2, cs * 0.24);
            else if (this.num[i]) text(c, this.num[i], x + cs / 2, y + cs / 2 + 1, cs * 0.55, M_NUM[this.num[i]]);
        } else {
            var col = this.press_ === i ? "#2a7fae" : "#3fa9d6";
            gelRect(c, x + 1, y + 1, cs - 2, cs - 2, Math.max(3, cs * 0.16), col, "#0d4f73");
            if (this.flag[i]) {
                buoy(c, x + cs / 2, y + cs / 2, cs * 0.8);
                if (this.state === "lost" && !this.mine[i]) {
                    c.save(); c.strokeStyle = "#ffffff"; c.lineWidth = 2.5;
                    c.beginPath(); c.moveTo(x + cs * 0.22, y + cs * 0.22); c.lineTo(x + cs * 0.78, y + cs * 0.78); c.moveTo(x + cs * 0.78, y + cs * 0.22); c.lineTo(x + cs * 0.22, y + cs * 0.78); c.stroke(); c.restore();
                }
            }
        }
    }
    if (this.state === "ready") text(c, "Click any square to start. Right click to place a buoy on a mine.", DW / 2, DH - 18, 12, "#7f93a6", "center", "normal");
    else if (this.state === "playing") text(c, "Click a number whose mines are all marked to open around it", DW / 2, DH - 18, 12, "#7f93a6", "center", "normal");
};
Mines.prototype.drawOver = function (c) {
    if (this.state === "won") this.app.overlay(c, "All clear!", "Time " + clock(this.time) + (this.newBest ? " · a new best!" : ""), [["new", "Play again"]], "#5cff9a");
    else if (this.state === "lost" && this.shown) this.app.overlay(c, "Boom!", "You hit a mine.", [["new", "Try again"]], "#ff8a7a");
};

// Sudoku: every row, column and 3×3 box holds 1 to 9 once.
GAMES.push({
    info: {
        name: "Sudoku", kind: "Number puzzle",
        icon: function (c, x, y, s) {
            glass(c, x - s * 0.45, y - s * 0.45, s * 0.9, s * 0.9, 10);
            var v = ["5", "", "3", "", "7", "", "9", "1", ""], u = s * 0.28;
            for (var i = 0; i < 9; i++) {
                var cx = x - u + (i % 3) * u, cy = y - u + Math.floor(i / 3) * u;
                rr(c, cx - u * 0.45, cy - u * 0.45, u * 0.9, u * 0.9, 5); c.fillStyle = i === 4 ? "rgba(63,200,255,0.35)" : "rgba(127,233,255,0.08)"; c.fill();
                if (v[i]) text(c, v[i], cx, cy + 1, u * 0.6, i === 4 ? "#ffffff" : "#7fe9ff");
            }
        }
    },
    make: function (app) { return new Sudoku(app) }
});

var SD_LEVELS = [{ name: "Easy", clues: 40 }, { name: "Medium", clues: 32 }, { name: "Hard", clues: 27 }];

function sdCandidates(g, i) {
    var r = Math.floor(i / 9), c = i % 9, used = {};
    for (var k = 0; k < 9; k++) { used[g[r * 9 + k]] = 1; used[g[k * 9 + c]] = 1 }
    var br = r - r % 3, bc = c - c % 3;
    for (var a = 0; a < 3; a++) for (var b = 0; b < 3; b++) used[g[(br + a) * 9 + bc + b]] = 1;
    var out = []; for (var n = 1; n <= 9; n++) if (!used[n]) out.push(n);
    return out;
}
// count solutions up to `limit` (fills g with the first one found if keep)
function sdSolve(g, limit) {
    var best = -1, bestC = null;
    for (var i = 0; i < 81; i++) if (!g[i]) { var cs = sdCandidates(g, i); if (best < 0 || cs.length < bestC.length) { best = i; bestC = cs; if (cs.length < 2) break } }
    if (best < 0) return 1;
    var count = 0;
    for (var k = 0; k < bestC.length; k++) {
        g[best] = bestC[k];
        count += sdSolve(g, limit - count);
        if (count >= limit) { g[best] = 0; return count }
    }
    g[best] = 0;
    return count;
}
function sdFill(g) {
    var i = g.indexOf(0); if (i < 0) return true;
    var cs = shuffle(sdCandidates(g, i));
    for (var k = 0; k < cs.length; k++) { g[i] = cs[k]; if (sdFill(g)) return true }
    g[i] = 0; return false;
}
function sdMake(clues) {
    var sol = []; for (var i = 0; i < 81; i++) sol.push(0);
    sdFill(sol);
    var puz = sol.slice(), order = shuffle(Array.apply(null, { length: 81 }).map(function (_, i) { return i })), left = 81;
    for (var k = 0; k < order.length && left > clues; k++) {
        var p = order[k], keep = puz[p]; puz[p] = 0;
        if (sdSolve(puz.slice(), 2) !== 1) puz[p] = keep; else left--;
    }
    return { puzzle: puz, solution: sol };
}

function Sudoku(app) {
    this.app = app; this.host = app.host;
    this.level = this.host.load("sudoku.level", 0);
    this.bests = this.host.load("sudoku.bests", [0, 0, 0]);
    this.start();
}
Sudoku.prototype.start = function () {
    var m = sdMake(SD_LEVELS[this.level].clues);
    this.given = m.puzzle.map(function (v) { return v > 0 });
    this.sol = m.solution; this.cur = m.puzzle.slice();
    this.notes = []; for (var i = 0; i < 81; i++) this.notes.push(0);       // bit n = pencil mark n
    this.sel = this.given.indexOf(false); this.noteMode = false; this.time = 0; this.done = false; this.mistakes = 0; this.lastSec = -1;
    this.hist = []; this.newBest = false;
};
Sudoku.prototype.set = function (n) {
    var i = this.sel; if (i < 0 || this.given[i] || this.done) return;
    this.hist.push({ i: i, v: this.cur[i], notes: this.notes[i] });
    if (this.noteMode && n) { if (!this.cur[i]) this.notes[i] ^= (1 << n); this.host.sound("tick"); return }
    this.cur[i] = this.cur[i] === n ? 0 : n; this.notes[i] = 0;
    if (n && this.cur[i]) {
        if (this.cur[i] !== this.sol[i]) { this.mistakes++; this.host.sound("flag") }
        else {
            this.host.sound("pop");
            // tidy pencil marks of this number in the same row, column and box
            var r = Math.floor(i / 9), c = i % 9;
            for (var k = 0; k < 81; k++) { var kr = Math.floor(k / 9), kc = k % 9; if (kr === r || kc === c || (Math.floor(kr / 3) === Math.floor(r / 3) && Math.floor(kc / 3) === Math.floor(c / 3))) this.notes[k] &= ~(1 << n) }
        }
    }
    if (this.cur.every(function (v, k) { return v === this.sol[k] }, this)) this.win();
};
Sudoku.prototype.win = function () {
    this.done = true; var t = Math.max(1, Math.floor(this.time));
    if (!this.bests[this.level] || t < this.bests[this.level]) { this.bests[this.level] = t; this.newBest = true; this.host.save("sudoku.bests", this.bests) }
    var self = this; this.app.later(0.1, function () { self.host.sound("win") });
};
Sudoku.prototype.undo = function () { var h = this.hist.pop(); if (!h) return; this.cur[h.i] = h.v; this.notes[h.i] = h.notes; this.sel = h.i; this.host.sound("slide") };
Sudoku.prototype.hint = function () {
    var empty = []; for (var i = 0; i < 81; i++) if (this.cur[i] !== this.sol[i]) empty.push(i);
    if (!empty.length) return;
    var i2 = this.sel >= 0 && this.cur[this.sel] !== this.sol[this.sel] ? this.sel : empty[Math.floor(Math.random() * empty.length)];
    this.sel = i2; var keep = this.noteMode; this.noteMode = false; this.set(this.sol[i2]); this.noteMode = keep;
};

Sudoku.prototype.geom = function () { var cell = 62, size = cell * 9; return { cell: cell, x: 90, y: TOP + (DH - TOP - size) / 2, size: size } };
Sudoku.prototype.status = function () { var b = this.bests[this.level]; return "Time " + clock(this.time) + "   ·   Mistakes " + this.mistakes + (b ? "   ·   Best " + clock(b) : "") };
Sudoku.prototype.bar = function () {
    var self = this, b = SD_LEVELS.map(function (L, i) { return { id: "lv" + i, label: L.name, on: self.level === i } });
    b.push({ id: "new", label: "New puzzle" }); return b;
};
Sudoku.prototype.command = function (id) {
    if (id.indexOf("lv") === 0) { this.level = Number(id.slice(2)); this.host.save("sudoku.level", this.level); this.start() }
    else if (id === "new") this.start();
    else if (id === "notes") this.noteMode = !this.noteMode;
    else if (id === "undo") this.undo();
    else if (id === "hint") this.hint();
    else if (id === "erase") this.set(0);
    else if (id.indexOf("n") === 0) this.set(Number(id.slice(1)));
};
Sudoku.prototype.key = function (k) {
    if (k >= "1" && k <= "9") { this.set(Number(k)); return }
    if (k === "0" || k === "Backspace") { this.set(0); return }
    if (k === "n") { this.noteMode = !this.noteMode; return }
    if (k === "u") { this.undo(); return }
    var d = { Left: -1, Right: 1, Up: -9, Down: 9 }[k];
    if (d !== undefined) { if (this.sel < 0) this.sel = 0; var r = Math.floor(this.sel / 9), c = this.sel % 9;
        if (k === "Left") c = (c + 8) % 9; else if (k === "Right") c = (c + 1) % 9; else if (k === "Up") r = (r + 8) % 9; else r = (r + 1) % 9;
        this.sel = r * 9 + c }
};
Sudoku.prototype.press = function (x, y) {
    var g = this.geom(), c = Math.floor((x - g.x) / g.cell), r = Math.floor((y - g.y) / g.cell);
    if (c >= 0 && c < 9 && r >= 0 && r < 9) { this.sel = r * 9 + c; this.host.sound("tick") }
};
Sudoku.prototype.tick = function (dt) {
    if (this.done) return false;
    this.time += dt; var s = Math.floor(this.time); if (s !== this.lastSec) { this.lastSec = s; return true }
    return false;
};
Sudoku.prototype.draw = function (c) {
    var g = this.geom(), cs = g.cell, sel = this.sel, sv = sel >= 0 ? this.cur[sel] : 0;
    glass(c, g.x - 12, g.y - 12, g.size + 24, g.size + 24, 16);
    c.fillStyle = "rgba(0,10,20,0.6)"; c.fillRect(g.x, g.y, g.size, g.size);
    var sr = Math.floor(sel / 9), sc = sel % 9;
    for (var i = 0; i < 81; i++) {
        var r = Math.floor(i / 9), col = i % 9, x = g.x + col * cs, y = g.y + r * cs, v = this.cur[i];
        var same = sel >= 0 && (r === sr || col === sc || (Math.floor(r / 3) === Math.floor(sr / 3) && Math.floor(col / 3) === Math.floor(sc / 3)));
        if (i === sel) { c.fillStyle = "rgba(63,200,255,0.42)"; c.fillRect(x, y, cs, cs) }
        else if (sv && v === sv) { c.fillStyle = "rgba(63,200,255,0.22)"; c.fillRect(x, y, cs, cs) }
        else if (same) { c.fillStyle = "rgba(127,233,255,0.07)"; c.fillRect(x, y, cs, cs) }
        if (v) {
            var wrong = !this.given[i] && v !== this.sol[i];
            text(c, v, x + cs / 2, y + cs / 2 + 2, 32, this.given[i] ? "#e8edf2" : (wrong ? "#ff7a7a" : "#7fe9ff"), "center", this.given[i] ? "bold" : "normal");
        } else if (this.notes[i]) {
            for (var n = 1; n <= 9; n++) if (this.notes[i] & (1 << n)) text(c, n, x + 11 + ((n - 1) % 3) * 20, y + 12 + Math.floor((n - 1) / 3) * 19, 12, "#a3b1c0", "center", "normal");
        }
    }
    for (var k = 0; k <= 9; k++) {
        c.strokeStyle = k % 3 === 0 ? "rgba(200,230,255,0.75)" : "rgba(127,233,255,0.18)"; c.lineWidth = k % 3 === 0 ? 2.5 : 1;
        c.beginPath(); c.moveTo(g.x + k * cs, g.y); c.lineTo(g.x + k * cs, g.y + g.size); c.stroke();
        c.beginPath(); c.moveTo(g.x, g.y + k * cs); c.lineTo(g.x + g.size, g.y + k * cs); c.stroke();
    }
    // number pad
    var px = g.x + g.size + 50, py = g.y + 10, bs = 74;
    for (n = 1; n <= 9; n++) {
        var left = 9; for (i = 0; i < 81; i++) if (this.cur[i] === n && this.cur[i] === this.sol[i]) left--;
        this.app.button(c, "g:n" + n, px + ((n - 1) % 3) * (bs + 10), py + Math.floor((n - 1) / 3) * (bs + 10), bs, bs, String(n), { size: 30, disabled: left === 0, on: sv === n });
    }
    var by = py + 3 * (bs + 10) + 10, bw = (bs * 3 + 20 - 10) / 2;
    this.app.button(c, "g:notes", px, by, bw, 46, this.noteMode ? "Pencil: on" : "Pencil: off", { on: this.noteMode });
    this.app.button(c, "g:erase", px + bw + 10, by, bw, 46, "Erase");
    this.app.button(c, "g:undo", px, by + 56, bw, 46, "Undo", { disabled: !this.hist.length });
    this.app.button(c, "g:hint", px + bw + 10, by + 56, bw, 46, "Hint");
    text(c, "Click a square, then a number (or type 1–9).", px + (bs * 3 + 20) / 2, by + 132, 12, "#7f93a6", "center", "normal");
    text(c, "Pencil puts small notes instead.", px + (bs * 3 + 20) / 2, by + 150, 12, "#7f93a6", "center", "normal");
};
Sudoku.prototype.drawOver = function (c) {
    if (this.done) this.app.overlay(c, "Solved!", "Time " + clock(this.time) + (this.newBest ? " · a new best!" : "") + "  ·  Mistakes " + this.mistakes, [["new", "New puzzle"]], "#5cff9a");
};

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

// Four in a Row: drop pearls, get four in a line. Against the computer or a friend.
GAMES.push({
    info: {
        name: "Four in a Row", kind: "Board game",
        icon: function (c, x, y, s) {
            glass(c, x - s * 0.5, y - s * 0.42, s, s * 0.84, 12);
            var cols = [[0, 0, 0, 0], [0, 2, 0, 0], [1, 2, 0, 1], [2, 1, 1, 1]];
            for (var r = 0; r < 4; r++) for (var k = 0; k < 4; k++) {
                var px = x - s * 0.33 + k * s * 0.22, py = y - s * 0.3 + r * s * 0.2;
                if (cols[r][k]) gelBall(c, px, py, s * 0.085, cols[r][k] === 1 ? "#38e3d6" : "#ff6f6f");
                else { circle(c, px, py, s * 0.085); c.fillStyle = "rgba(0,0,0,0.5)"; c.fill() }
            }
        }
    },
    make: function (app) { return new Four(app) }
});

var F_COLS = 7, F_ROWS = 6;
var F_COL = ["", "#38e3d6", "#ff6f6f"];
var F_NAME = ["", "Aqua", "Coral"];

function Four(app) {
    this.app = app; this.host = app.host;
    this.mode = this.host.load("four.mode", "cpu");     // cpu | two
    this.level = this.host.load("four.level", 1);       // 0 easy 1 normal 2 hard
    this.tally = [0, 0, 0];                             // wins for 1 and 2, draws at 0
    this.first = 1;
    this.start();
}
Four.prototype.start = function () {
    this.b = []; for (var i = 0; i < F_COLS * F_ROWS; i++) this.b.push(0);   // row 0 = top
    this.turn = this.first; this.first = 3 - this.first;
    this.drop = null; this.win = null; this.done = false; this.hover = 3; this.thinking = false;
    if (this.mode === "cpu" && this.turn === 2) this.cpuSoon();
};
Four.prototype.at = function (b, c, r) { return b[r * F_COLS + c] };
Four.prototype.lowest = function (b, c) { for (var r = F_ROWS - 1; r >= 0; r--) if (!b[r * F_COLS + c]) return r; return -1 };
// four in a line through any cell? returns the cells, or null
Four.prototype.findWin = function (b) {
    var dirs = [[1, 0], [0, 1], [1, 1], [1, -1]];
    for (var r = 0; r < F_ROWS; r++) for (var c = 0; c < F_COLS; c++) {
        var p = b[r * F_COLS + c]; if (!p) continue;
        for (var d = 0; d < 4; d++) {
            var cells = [[c, r]], k;
            for (k = 1; k < 4; k++) {
                var cc = c + dirs[d][0] * k, rr2 = r + dirs[d][1] * k;
                if (cc < 0 || cc >= F_COLS || rr2 < 0 || rr2 >= F_ROWS || b[rr2 * F_COLS + cc] !== p) break;
                cells.push([cc, rr2]);
            }
            if (k === 4) return { who: p, cells: cells };
        }
    }
    return null;
};
Four.prototype.full = function (b) { for (var c = 0; c < F_COLS; c++) if (!b[c]) return false; return true };

// ---- the computer ----
Four.prototype.score = function (b, me) {
    var you = 3 - me, s = 0;
    for (var r = 0; r < F_ROWS; r++) if (b[r * F_COLS + 3] === me) s += 3;     // the middle column is worth more
    var dirs = [[1, 0], [0, 1], [1, 1], [1, -1]];
    for (r = 0; r < F_ROWS; r++) for (var c = 0; c < F_COLS; c++) for (var d = 0; d < 4; d++) {
        var ec = c + dirs[d][0] * 3, er = r + dirs[d][1] * 3;
        if (ec < 0 || ec >= F_COLS || er < 0 || er >= F_ROWS) continue;
        var m = 0, y = 0;
        for (var k = 0; k < 4; k++) { var v = b[(r + dirs[d][1] * k) * F_COLS + c + dirs[d][0] * k]; if (v === me) m++; else if (v === you) y++ }
        if (m && y) continue;
        if (m === 3) s += 5; else if (m === 2) s += 2;
        if (y === 3) s -= 4;
    }
    return s;
};
Four.prototype.negamax = function (b, depth, alpha, beta, me) {
    var w = this.findWin(b);
    if (w) return w.who === me ? 100000 + depth : -100000 - depth;
    if (this.full(b)) return 0;
    if (depth === 0) return this.score(b, me);
    var order = [3, 2, 4, 1, 5, 0, 6], best = -Infinity;
    for (var i = 0; i < 7; i++) {
        var c = order[i], r = this.lowest(b, c); if (r < 0) continue;
        b[r * F_COLS + c] = me;
        var v = -this.negamax(b, depth - 1, -beta, -alpha, 3 - me);
        b[r * F_COLS + c] = 0;
        if (v > best) best = v;
        if (v > alpha) alpha = v;
        if (alpha >= beta) break;
    }
    return best;
};
Four.prototype.cpuPick = function () {
    var b = this.b.slice(), me = 2, depth = [2, 4, 6][this.level];
    var order = [3, 2, 4, 1, 5, 0, 6], scores = [];
    for (var i = 0; i < 7; i++) {
        var c = order[i], r = this.lowest(b, c); if (r < 0) continue;
        b[r * F_COLS + c] = me;
        var v = -this.negamax(b, depth - 1, -Infinity, Infinity, 1);
        b[r * F_COLS + c] = 0;
        if (this.level === 0) v += Math.random() * 40 - 20;     // easy makes mistakes
        scores.push([v, c]);
    }
    scores.sort(function (p, q) { return q[0] - p[0] });
    return scores.length ? scores[0][1] : -1;
};
Four.prototype.cpuSoon = function () {
    var self = this; this.thinking = true;
    this.app.later(0.45, function () {
        if (self.done || self.turn !== 2 || self.mode !== "cpu") { self.thinking = false; return }
        var c = self.cpuPick(); self.thinking = false;
        if (c >= 0) self.play(c);
    });
};

Four.prototype.play = function (c) {
    if (this.done || this.drop) return;
    var r = this.lowest(this.b, c); if (r < 0) return;
    this.drop = { c: c, r: r, y: -1, v: 0, who: this.turn, bounced: false };
    this.host.sound("move");
};
Four.prototype.landed = function () {
    var d = this.drop; this.drop = null;
    this.b[d.r * F_COLS + d.c] = d.who;
    this.host.sound("drop");
    var w = this.findWin(this.b), self = this;
    if (w) {
        this.win = w; this.done = true; this.tally[w.who]++;
        this.app.later(0.2, function () { self.host.sound(self.mode === "cpu" && w.who === 2 ? "lose" : "win") });
    } else if (this.full(this.b)) { this.done = true; this.tally[0]++; this.app.later(0.2, function () { self.host.sound("lose") }) }
    else {
        this.turn = 3 - this.turn;
        if (this.mode === "cpu" && this.turn === 2) this.cpuSoon();
    }
};

Four.prototype.geom = function () {
    var cell = 74, w = cell * F_COLS, h = cell * F_ROWS, x = (DW - w) / 2, y = TOP + 112;
    return { cell: cell, x: x, y: y, w: w, h: h };
};
Four.prototype.colAt = function (px) { var g = this.geom(); var c = Math.floor((px - g.x) / g.cell); return c >= 0 && c < F_COLS ? c : -1 };

Four.prototype.status = function () {
    if (this.mode === "cpu") return "You " + this.tally[1] + "  ·  Computer " + this.tally[2] + (this.tally[0] ? "  ·  Draws " + this.tally[0] : "");
    return F_NAME[1] + " " + this.tally[1] + "  ·  " + F_NAME[2] + " " + this.tally[2] + (this.tally[0] ? "  ·  Draws " + this.tally[0] : "");
};
Four.prototype.bar = function () {
    var b = [{ id: "cpu", label: "Vs computer", on: this.mode === "cpu" }, { id: "two", label: "2 players", on: this.mode === "two" }];
    if (this.mode === "cpu") b.push({ id: "level", label: ["Easy", "Normal", "Hard"][this.level], w: 80 });
    b.push({ id: "new", label: "New game" });
    return b;
};
Four.prototype.command = function (id) {
    if (id === "cpu" || id === "two") { if (this.mode !== id) { this.mode = id; this.host.save("four.mode", id); this.tally = [0, 0, 0]; this.first = 1; this.start() } }
    else if (id === "level") { this.level = (this.level + 1) % 3; this.host.save("four.level", this.level) }
    else if (id === "new") this.start();
};
Four.prototype.move = function (x, y) { var c = this.colAt(x); if (c >= 0 && c !== this.hover) { this.hover = c; return true } return false };
Four.prototype.press = function (x, y) {
    if (this.done || this.drop || this.thinking) return;
    if (this.mode === "cpu" && this.turn === 2) return;
    var c = this.colAt(x); if (c >= 0) { this.hover = c; this.play(c) }
};
Four.prototype.key = function (k) {
    if (k === "Left") this.hover = Math.max(0, this.hover - 1);
    else if (k === "Right") this.hover = Math.min(F_COLS - 1, this.hover + 1);
    else if ((k === "Space" || k === "Enter" || k === "Down") && !(this.mode === "cpu" && this.turn === 2) && !this.thinking) this.play(this.hover);
    else if (k >= "1" && k <= "7") { var c = Number(k) - 1; this.hover = c; if (!(this.mode === "cpu" && this.turn === 2)) this.play(c) }
};
Four.prototype.tick = function (dt) {
    if (this.drop) {
        var d = this.drop, g = this.geom();
        d.v += dt * 3200; d.y += d.v * dt;
        var target = d.r * g.cell;
        if (d.y >= target) {
            if (!d.bounced && d.v > 900) { d.y = target; d.v = -d.v * 0.25; d.bounced = true }
            else { d.y = target; this.landed() }
        }
        return true;
    }
    return !!this.win || this.thinking;
};
Four.prototype.draw = function (c) {
    var g = this.geom(), self = this;
    // whose turn
    var who = this.done ? (this.win ? this.win.who : 0) : this.turn;
    var msg;
    if (this.done) msg = this.win ? (this.mode === "cpu" ? (this.win.who === 1 ? "You win!" : "The computer wins") : F_NAME[this.win.who] + " wins!") : "It's a draw";
    else if (this.mode === "cpu") msg = this.turn === 1 ? "Your turn" : "Computer is thinking…";
    else msg = F_NAME[this.turn] + "'s turn";
    if (who) gelBall(c, DW / 2 - textW(c, msg, 22) / 2 - 26, TOP + 28, 12, F_COL[who]);
    text(c, msg, DW / 2 + (who ? 10 : 0), TOP + 28, 22, this.done && this.win ? "#ffe14a" : "#ffffff");

    // the piece waiting above the board
    if (!this.done && !this.drop && !(this.mode === "cpu" && this.turn === 2)) {
        c.save(); c.globalAlpha = 0.9;
        gelBall(c, g.x + this.hover * g.cell + g.cell / 2, g.y - g.cell / 2 + 4, g.cell * 0.4, F_COL[this.turn]);
        c.restore();
    }
    // board back, pieces, then the front with holes is faked by rings
    glass(c, g.x - 14, g.y - 12, g.w + 28, g.h + 26, 20);
    rr(c, g.x - 4, g.y - 2, g.w + 8, g.h + 6, 14);
    var bg = c.createLinearGradient(0, g.y, 0, g.y + g.h);
    bg.addColorStop(0, "#1d5f9a"); bg.addColorStop(1, "#0c2f55");
    c.fillStyle = bg; c.fill();
    for (var r = 0; r < F_ROWS; r++) for (var k = 0; k < F_COLS; k++) {
        var cx = g.x + k * g.cell + g.cell / 2, cy = g.y + r * g.cell + g.cell / 2, v = this.b[r * F_COLS + k];
        circle(c, cx, cy, g.cell * 0.4); c.fillStyle = "#04121e"; c.fill();
        if (v) gelBall(c, cx, cy, g.cell * 0.4, F_COL[v]);
        circle(c, cx, cy, g.cell * 0.41); c.lineWidth = 3; c.strokeStyle = "rgba(120,200,255,0.25)"; c.stroke();
    }
    if (this.drop) {
        var d = this.drop;
        c.save(); c.beginPath(); c.rect(g.x - 4, g.y - g.cell, g.w + 8, g.h + g.cell + 4); c.clip();
        gelBall(c, g.x + d.c * g.cell + g.cell / 2, g.y + d.y + g.cell / 2, g.cell * 0.4, F_COL[d.who]);
        c.restore();
    }
    // the winning four glow
    if (this.win) {
        var pulse = 0.6 + Math.sin(this.app.t * 6) * 0.4;
        for (var i = 0; i < 4; i++) {
            var w = this.win.cells[i];
            circle(c, g.x + w[0] * g.cell + g.cell / 2, g.y + w[1] * g.cell + g.cell / 2, g.cell * 0.44);
            c.lineWidth = 5; c.strokeStyle = "rgba(255,225,74," + pulse + ")"; c.stroke();
        }
    }
    text(c, this.done ? "Press New game to play again" : "Click a column, or use ← → and Space", DW / 2, DH - 18, 12, "#7f93a6", "center", "normal");
};

// Checkers: move diagonally, jump to capture (you must when you can), reach the far side
// to crown a king. Against the computer or a friend.
GAMES.push({
    info: {
        name: "Checkers", kind: "Board game",
        icon: function (c, x, y, s) {
            var u = s * 0.22;
            for (var r = 0; r < 4; r++) for (var k = 0; k < 4; k++) { c.fillStyle = (r + k) % 2 ? "#1d4f75" : "#d8e6ee"; c.fillRect(x - 2 * u + k * u, y - 2 * u + r * u, u, u) }
            ckPiece(c, x - u * 0.5, y - u * 1.5, u * 0.4, 1, false);
            ckPiece(c, x + u * 0.5, y + u * 0.5, u * 0.4, 2, true);
            ckPiece(c, x - u * 1.5, y + u * 1.5, u * 0.4, 2, false);
        }
    },
    make: function (app) { return new Checkers(app) }
});

var CK_COL = ["", "#ff6f6f", "#e8edf2"];
function ckPiece(c, x, y, r, side, king) {
    c.save(); c.translate(x, y + r * 0.12); c.scale(1, 0.92);
    circle(c, 0, r * 0.18, r); c.fillStyle = side === 1 ? "#7a1f2a" : "#7f8a94"; c.fill();
    c.restore();
    gelBall(c, x, y, r, CK_COL[side]);
    circle(c, x, y, r * 0.66); c.lineWidth = Math.max(1, r * 0.08); c.strokeStyle = side === 1 ? "rgba(120,20,30,0.5)" : "rgba(80,90,100,0.45)"; c.stroke();
    if (king) text(c, "♛", x, y + 1, r * 1.0, "#ffcf3a");
}

function Checkers(app) {
    this.app = app; this.host = app.host;
    this.mode = this.host.load("ck.mode", "cpu"); this.level = this.host.load("ck.level", 1);
    this.tally = [0, 0, 0];
    this.start();
}
// board: 64 cells; 0 empty, 1 red (you, moving up), 2 white (moving down); +2 for kings → 3 red king, 4 white king
Checkers.prototype.start = function () {
    this.b = [];
    for (var i = 0; i < 64; i++) { var r = Math.floor(i / 8), c = i % 8, dark = (r + c) % 2 === 1; this.b.push(dark && r < 3 ? 2 : dark && r > 4 ? 1 : 0) }
    this.turn = 1; this.sel = -1; this.chain = -1; this.done = false; this.winner = 0; this.thinking = false; this.anim = null; this.last = null;
    this.legal = this.moves(this.b, 1);
};
function ckSide(v) { return v === 0 ? 0 : (v % 2 === 1 ? 1 : 2) }
function ckKing(v) { return v > 2 }
// all legal moves for `side`: [{from, path:[cells], caps:[cells]}]; captures are compulsory
Checkers.prototype.moves = function (b, side, onlyFrom) {
    var jumps = [], steps = [], self = this;
    for (var i = 0; i < 64; i++) {
        if (ckSide(b[i]) !== side) continue;
        if (onlyFrom !== undefined && onlyFrom >= 0 && i !== onlyFrom) continue;
        this.jumpsFrom(b, i, b[i], [], [], jumps);
        var dirs = ckKing(b[i]) ? [-1, 1] : [side === 1 ? -1 : 1];
        for (var d = 0; d < dirs.length; d++) for (var dc = -1; dc <= 1; dc += 2) {
            var r = Math.floor(i / 8) + dirs[d], c = i % 8 + dc;
            if (r >= 0 && r < 8 && c >= 0 && c < 8 && !b[r * 8 + c]) steps.push({ from: i, path: [r * 8 + c], caps: [] });
        }
    }
    return jumps.length ? jumps : (onlyFrom !== undefined && onlyFrom >= 0 ? [] : steps);
};
Checkers.prototype.jumpsFrom = function (b, at, piece, path, caps, out) {
    var side = ckSide(piece), found = false, dirs = ckKing(piece) ? [-1, 1] : [side === 1 ? -1 : 1];
    for (var d = 0; d < dirs.length; d++) for (var dc = -1; dc <= 1; dc += 2) {
        var r = Math.floor(at / 8), c = at % 8, mr = r + dirs[d], mc = c + dc, lr = r + 2 * dirs[d], lc = c + 2 * dc;
        if (lr < 0 || lr > 7 || lc < 0 || lc > 7) continue;
        var mid = mr * 8 + mc, land = lr * 8 + lc;
        if (ckSide(b[mid]) !== 3 - side || b[land] || caps.indexOf(mid) >= 0) continue;
        found = true;
        var crowned = !ckKing(piece) && ((side === 1 && lr === 0) || (side === 2 && lr === 7));
        var nb = b.slice(); nb[at] = 0; nb[land] = piece;
        if (crowned) out.push({ from: path.length ? path[0].from : at, path: path.map(function (p) { return p.to }).concat([land]), caps: caps.concat([mid]) });
        else this.jumpsFrom(nb, land, piece, path.concat([{ from: path.length ? path[0].from : at, to: land }]), caps.concat([mid]), out);
    }
    if (!found && path.length) out.push({ from: path[0].from, path: path.map(function (p) { return p.to }), caps: caps });
};
Checkers.prototype.apply = function (b, m) {
    var nb = b.slice(), piece = nb[m.from]; nb[m.from] = 0;
    for (var i = 0; i < m.caps.length; i++) nb[m.caps[i]] = 0;
    var to = m.path[m.path.length - 1], r = Math.floor(to / 8);
    if (!ckKing(piece) && ((ckSide(piece) === 1 && r === 0) || (ckSide(piece) === 2 && r === 7))) piece += 2;
    nb[to] = piece; return nb;
};
// ---- the computer ----
Checkers.prototype.evaluate = function (b) {
    var s = 0;
    for (var i = 0; i < 64; i++) {
        var v = b[i]; if (!v) continue;
        var val = ckKing(v) ? 3 : 1, r = Math.floor(i / 8);
        if (!ckKing(v)) val += (ckSide(v) === 2 ? r : 7 - r) * 0.06;
        s += ckSide(v) === 2 ? val : -val;
    }
    return s;
};
Checkers.prototype.search = function (b, depth, alpha, beta, side) {
    var ms = this.moves(b, side);
    if (!ms.length) return side === 2 ? -1000 - depth : 1000 + depth;
    if (depth === 0) return this.evaluate(b);
    if (side === 2) { var best = -Infinity; for (var i = 0; i < ms.length; i++) { best = Math.max(best, this.search(this.apply(b, ms[i]), depth - 1, alpha, beta, 1)); alpha = Math.max(alpha, best); if (alpha >= beta) break } return best }
    var worst = Infinity; for (i = 0; i < ms.length; i++) { worst = Math.min(worst, this.search(this.apply(b, ms[i]), depth - 1, alpha, beta, 2)); beta = Math.min(beta, worst); if (alpha >= beta) break } return worst;
};
Checkers.prototype.cpuMove = function () {
    var ms = this.moves(this.b, 2); if (!ms.length) return null;
    var depth = [2, 4, 6][this.level], best = null, bv = -Infinity;
    shuffle(ms);
    for (var i = 0; i < ms.length; i++) {
        var v = this.search(this.apply(this.b, ms[i]), depth - 1, -Infinity, Infinity, 1) + (this.level === 0 ? Math.random() * 1.5 : 0);
        if (v > bv) { bv = v; best = ms[i] }
    }
    return best;
};
Checkers.prototype.play = function (m) {
    var piece = this.b[m.from];
    this.anim = { m: m, piece: piece, t: 0 };
    this.host.sound(m.caps.length ? "pop" : "move");
};
Checkers.prototype.finishMove = function () {
    var m = this.anim.m; this.anim = null;
    this.b = this.apply(this.b, m); this.last = m;
    this.turn = 3 - this.turn; this.sel = -1;
    this.legal = this.moves(this.b, this.turn);
    if (!this.legal.length) {
        this.done = true; this.winner = 3 - this.turn; this.tally[this.winner]++;
        var self = this; this.app.later(0.2, function () { self.host.sound(self.mode === "cpu" && self.winner === 2 ? "lose" : "win") });
        return;
    }
    if (this.mode === "cpu" && this.turn === 2) {
        var self2 = this; this.thinking = true;
        this.app.later(0.35, function () { var mv = self2.cpuMove(); self2.thinking = false; if (mv) self2.play(mv) });
    }
};
Checkers.prototype.geom = function () { var cell = 70, size = cell * 8; return { cell: cell, x: (DW - size) / 2 - 100, y: TOP + (DH - TOP - size) / 2, size: size } };
Checkers.prototype.status = function () {
    return this.mode === "cpu" ? "You " + this.tally[1] + "  ·  Computer " + this.tally[2] : "Red " + this.tally[1] + "  ·  White " + this.tally[2];
};
Checkers.prototype.bar = function () {
    var b = [{ id: "cpu", label: "Vs computer", on: this.mode === "cpu" }, { id: "two", label: "2 players", on: this.mode === "two" }];
    if (this.mode === "cpu") b.push({ id: "level", label: ["Easy", "Normal", "Hard"][this.level], w: 80 });
    b.push({ id: "new", label: "New game" }); return b;
};
Checkers.prototype.command = function (id) {
    if (id === "cpu" || id === "two") { if (id !== this.mode) { this.mode = id; this.host.save("ck.mode", id); this.tally = [0, 0, 0]; this.start() } }
    else if (id === "level") { this.level = (this.level + 1) % 3; this.host.save("ck.level", this.level) }
    else if (id === "new") this.start();
};
Checkers.prototype.press = function (x, y) {
    if (this.done || this.anim || this.thinking || (this.mode === "cpu" && this.turn === 2)) return;
    var g = this.geom(), c = Math.floor((x - g.x) / g.cell), r = Math.floor((y - g.y) / g.cell);
    if (c < 0 || c > 7 || r < 0 || r > 7) return;
    var i = r * 8 + c;
    if (ckSide(this.b[i]) === this.turn) {
        if (this.legal.some(function (m) { return m.from === i })) { this.sel = i; this.host.sound("tick") } else this.host.sound("flag");
        return;
    }
    if (this.sel >= 0) {
        var sel = this.sel, opts = this.legal.filter(function (m) { return m.from === sel && m.path[m.path.length - 1] === i });
        if (!opts.length) opts = this.legal.filter(function (m) { return m.from === sel && m.path[0] === i });
        if (opts.length) this.play(opts[0]);
    }
};
Checkers.prototype.tick = function (dt) {
    if (this.anim) { this.anim.t += dt / (0.22 * this.anim.m.path.length); if (this.anim.t >= 1) this.finishMove(); return true }
    return this.thinking;
};
Checkers.prototype.cellXY = function (i) { var g = this.geom(); return { x: g.x + (i % 8) * g.cell + g.cell / 2, y: g.y + Math.floor(i / 8) * g.cell + g.cell / 2 } };
Checkers.prototype.draw = function (c) {
    var g = this.geom(), cs = g.cell, self = this;
    glass(c, g.x - 14, g.y - 14, g.size + 28, g.size + 28, 16);
    for (var i = 0; i < 64; i++) {
        var r = Math.floor(i / 8), col = i % 8, x = g.x + col * cs, y = g.y + r * cs;
        c.fillStyle = (r + col) % 2 ? "#1d4f75" : "#cfe0ea"; c.fillRect(x, y, cs, cs);
        if (this.last && (this.last.from === i || this.last.path[this.last.path.length - 1] === i)) { c.fillStyle = "rgba(255,225,74,0.25)"; c.fillRect(x, y, cs, cs) }
    }
    var mustJump = this.legal.length && this.legal[0].caps.length;
    // pieces that can move (when you have to jump, only those)
    var movable = {}; if (!this.done && !(this.mode === "cpu" && this.turn === 2)) this.legal.forEach(function (m) { movable[m.from] = true });
    var animFrom = this.anim ? this.anim.m.from : -1, animCaps = this.anim ? this.anim.m.caps : [];
    for (i = 0; i < 64; i++) {
        if (!this.b[i] || i === animFrom) continue;
        var p = this.cellXY(i);
        c.save(); if (animCaps.indexOf(i) >= 0) c.globalAlpha = Math.max(0, 1 - this.anim.t * 1.5);
        ckPiece(c, p.x, p.y, cs * 0.36, ckSide(this.b[i]), ckKing(this.b[i]));
        c.restore();
        if (i === this.sel) { circle(c, p.x, p.y, cs * 0.42); c.lineWidth = 4; c.strokeStyle = "#ffe14a"; c.stroke() }
        else if (movable[i] && mustJump) { circle(c, p.x, p.y, cs * 0.42); c.lineWidth = 2; c.strokeStyle = "rgba(255,225,74,0.6)"; c.stroke() }
    }
    if (this.sel >= 0) this.legal.forEach(function (m) {
        if (m.from !== self.sel) return;
        var to = self.cellXY(m.path[m.path.length - 1]); circle(c, to.x, to.y, cs * 0.16); c.fillStyle = "rgba(255,225,74,0.75)"; c.fill();
    });
    if (this.anim) {
        var path = [this.anim.m.from].concat(this.anim.m.path), seg = Math.min(path.length - 2, Math.floor(this.anim.t * (path.length - 1))), lt = this.anim.t * (path.length - 1) - seg;
        var a = this.cellXY(path[seg]), b = this.cellXY(path[seg + 1]), hop = Math.sin(lt * Math.PI) * 14;
        ckPiece(c, lerp(a.x, b.x, ease(lt)), lerp(a.y, b.y, ease(lt)) - hop, cs * 0.36, ckSide(this.anim.piece), ckKing(this.anim.piece));
    }
    // side panel
    var px = g.x + g.size + 40, py = g.y + 20;
    glass(c, px, py, 220, 170, 16);
    var msg = this.done ? (this.mode === "cpu" ? (this.winner === 1 ? "You win!" : "Computer wins") : (this.winner === 1 ? "Red wins!" : "White wins!"))
        : (this.mode === "cpu" ? (this.turn === 1 ? "Your move" : "Thinking…") : (this.turn === 1 ? "Red's move" : "White's move"));
    ckPiece(c, px + 110, py + 54, 24, this.done ? this.winner : this.turn, false);
    text(c, msg, px + 110, py + 108, 20, this.done ? "#ffe14a" : "#ffffff");
    if (mustJump && !this.done) text(c, "You have to jump!", px + 110, py + 140, 13, "#ffcf3a", "center", "normal");
    var counts = [0, 0, 0]; for (i = 0; i < 64; i++) counts[ckSide(this.b[i])]++;
    text(c, (this.mode === "cpu" ? "Yours " : "Red ") + counts[1] + "   ·   " + (this.mode === "cpu" ? "Computer's " : "White ") + counts[2], px + 110, py + 200, 13, "#a3b1c0", "center", "normal");
    text(c, "Click a piece, then where it goes.", px + 110, py + 228, 12, "#7f93a6", "center", "normal");
};

// Pearls: Reversi. Place a pearl so it traps a line of the other colour between two of
// yours, and they all turn. Most pearls at the end wins.
GAMES.push({
    info: {
        name: "Pearls", kind: "Board game",
        icon: function (c, x, y, s) {
            rr(c, x - s * 0.45, y - s * 0.45, s * 0.9, s * 0.9, 10); c.fillStyle = "#15684f"; c.fill();
            var u = s * 0.22;
            gelBall(c, x - u / 2, y - u / 2, u * 0.42, "#f2f6fa"); gelBall(c, x + u / 2, y + u / 2, u * 0.42, "#f2f6fa");
            gelBall(c, x + u / 2, y - u / 2, u * 0.42, "#2a2f3a"); gelBall(c, x - u / 2, y + u / 2, u * 0.42, "#2a2f3a");
            gelBall(c, x + u * 1.5, y - u / 2, u * 0.42, "#2a2f3a");
        }
    },
    make: function (app) { return new Pearls(app) }
});

var PR_COL = ["", "#2a2f3a", "#f2f6fa"];            // 1 black pearls (you, first), 2 white
var PR_NAME = ["", "Black", "White"];
var PR_W = [100, -20, 10, 5, 5, 10, -20, 100, -20, -50, -2, -2, -2, -2, -50, -20, 10, -2, 1, 1, 1, 1, -2, 10, 5, -2, 1, 0, 0, 1, -2, 5,
            5, -2, 1, 0, 0, 1, -2, 5, 10, -2, 1, 1, 1, 1, -2, 10, -20, -50, -2, -2, -2, -2, -50, -20, 100, -20, 10, 5, 5, 10, -20, 100];

function Pearls(app) {
    this.app = app; this.host = app.host;
    this.mode = this.host.load("pr.mode", "cpu"); this.level = this.host.load("pr.level", 1);
    this.tally = [0, 0, 0];
    this.start();
}
Pearls.prototype.start = function () {
    this.b = []; for (var i = 0; i < 64; i++) this.b.push(0);
    this.b[27] = 2; this.b[36] = 2; this.b[28] = 1; this.b[35] = 1;
    this.turn = 1; this.done = false; this.flips = []; this.flipT = 1; this.lastMove = -1; this.passMsg = ""; this.thinking = false; this.hover = -1;
};
Pearls.prototype.flipsFor = function (b, i, side) {
    if (b[i]) return [];
    var out = [], r0 = Math.floor(i / 8), c0 = i % 8;
    for (var dr = -1; dr <= 1; dr++) for (var dc = -1; dc <= 1; dc++) {
        if (!dr && !dc) continue;
        var line = [], r = r0 + dr, c = c0 + dc;
        while (r >= 0 && r < 8 && c >= 0 && c < 8 && b[r * 8 + c] === 3 - side) { line.push(r * 8 + c); r += dr; c += dc }
        if (line.length && r >= 0 && r < 8 && c >= 0 && c < 8 && b[r * 8 + c] === side) out = out.concat(line);
    }
    return out;
};
Pearls.prototype.legal = function (b, side) { var m = []; for (var i = 0; i < 64; i++) if (this.flipsFor(b, i, side).length) m.push(i); return m };
Pearls.prototype.count = function (b, side) { var n = 0; for (var i = 0; i < 64; i++) if (b[i] === side) n++; return n };
// ---- the computer (plays white) ----
Pearls.prototype.score = function (b) {
    var s = 0; for (var i = 0; i < 64; i++) if (b[i]) s += (b[i] === 2 ? 1 : -1) * PR_W[i];
    s += (this.legal(b, 2).length - this.legal(b, 1).length) * 4;
    return s;
};
Pearls.prototype.search = function (b, depth, alpha, beta, side) {
    var ms = this.legal(b, side);
    if (depth === 0) return this.score(b);
    if (!ms.length) {
        if (!this.legal(b, 3 - side).length) { var d = this.count(b, 2) - this.count(b, 1); return d * 1000 }
        return this.search(b, depth - 1, alpha, beta, 3 - side);
    }
    if (side === 2) { var best = -Infinity; for (var i = 0; i < ms.length; i++) { var nb = b.slice(); nb[ms[i]] = 2; this.flipsFor(b, ms[i], 2).forEach(function (f) { nb[f] = 2 }); best = Math.max(best, this.search(nb, depth - 1, alpha, beta, 1)); alpha = Math.max(alpha, best); if (alpha >= beta) break } return best }
    var worst = Infinity; for (i = 0; i < ms.length; i++) { var nb2 = b.slice(); nb2[ms[i]] = 1; this.flipsFor(b, ms[i], 1).forEach(function (f) { nb2[f] = 1 }); worst = Math.min(worst, this.search(nb2, depth - 1, alpha, beta, 2)); beta = Math.min(beta, worst); if (alpha >= beta) break } return worst;
};
Pearls.prototype.cpuPick = function () {
    var ms = shuffle(this.legal(this.b, 2)), depth = [1, 3, 5][this.level], best = -1, bv = -Infinity;
    for (var i = 0; i < ms.length; i++) {
        var nb = this.b.slice(); nb[ms[i]] = 2; this.flipsFor(this.b, ms[i], 2).forEach(function (f) { nb[f] = 2 });
        var v = this.search(nb, depth - 1, -Infinity, Infinity, 1) + (this.level === 0 ? Math.random() * 30 : 0);
        if (v > bv) { bv = v; best = ms[i] }
    }
    return best;
};
Pearls.prototype.place = function (i) {
    var f = this.flipsFor(this.b, i, this.turn); if (!f.length) return false;
    this.b[i] = this.turn; for (var k = 0; k < f.length; k++) this.b[f[k]] = this.turn;
    this.flips = f; this.flipT = 0; this.lastMove = i; this.passMsg = "";
    this.host.sound("drop");
    this.nextTurn();
    return true;
};
Pearls.prototype.nextTurn = function () {
    var other = 3 - this.turn;
    if (this.legal(this.b, other).length) this.turn = other;
    else if (this.legal(this.b, this.turn).length) this.passMsg = (this.mode === "cpu" ? (other === 1 ? "You have" : "The computer has") : PR_NAME[other] + " has") + " no move, so " + (this.mode === "cpu" ? (this.turn === 1 ? "you go" : "the computer goes") : PR_NAME[this.turn] + " goes") + " again.";
    else {
        this.done = true;
        var a = this.count(this.b, 1), w = this.count(this.b, 2), win = a > w ? 1 : w > a ? 2 : 0; this.tally[win]++; this.winner = win;
        var self = this; this.app.later(0.4, function () { self.host.sound(win === 0 ? "lose" : (self.mode === "cpu" && win === 2 ? "lose" : "win")) });
        return;
    }
    if (this.mode === "cpu" && this.turn === 2) {
        var self2 = this; this.thinking = true;
        this.app.later(0.55, function () { var m = self2.cpuPick(); self2.thinking = false; if (m >= 0) self2.place(m) });
    }
};
Pearls.prototype.geom = function () { var cell = 70, size = cell * 8; return { cell: cell, x: (DW - size) / 2 - 100, y: TOP + (DH - TOP - size) / 2, size: size } };
Pearls.prototype.status = function () { return this.mode === "cpu" ? "You " + this.tally[1] + "  ·  Computer " + this.tally[2] : "Black " + this.tally[1] + "  ·  White " + this.tally[2] };
Pearls.prototype.bar = function () {
    var b = [{ id: "cpu", label: "Vs computer", on: this.mode === "cpu" }, { id: "two", label: "2 players", on: this.mode === "two" }];
    if (this.mode === "cpu") b.push({ id: "level", label: ["Easy", "Normal", "Hard"][this.level], w: 80 });
    b.push({ id: "new", label: "New game" }); return b;
};
Pearls.prototype.command = function (id) {
    if (id === "cpu" || id === "two") { if (id !== this.mode) { this.mode = id; this.host.save("pr.mode", id); this.tally = [0, 0, 0]; this.start() } }
    else if (id === "level") { this.level = (this.level + 1) % 3; this.host.save("pr.level", this.level) }
    else if (id === "new") this.start();
};
Pearls.prototype.cellAt = function (x, y) { var g = this.geom(), c = Math.floor((x - g.x) / g.cell), r = Math.floor((y - g.y) / g.cell); return c >= 0 && c < 8 && r >= 0 && r < 8 ? r * 8 + c : -1 };
Pearls.prototype.move = function (x, y) { var i = this.cellAt(x, y); if (i !== this.hover) { this.hover = i; return true } return false };
Pearls.prototype.press = function (x, y) {
    if (this.done || this.thinking || this.flipT < 1 || (this.mode === "cpu" && this.turn === 2)) return;
    var i = this.cellAt(x, y); if (i < 0) return;
    if (!this.place(i)) this.host.sound("flag");
};
Pearls.prototype.tick = function (dt) {
    if (this.flipT < 1) { this.flipT = Math.min(1, this.flipT + dt / 0.35); return true }
    return this.thinking;
};
Pearls.prototype.draw = function (c) {
    var g = this.geom(), cs = g.cell;
    glass(c, g.x - 14, g.y - 14, g.size + 28, g.size + 28, 16);
    var bg = c.createLinearGradient(0, g.y, 0, g.y + g.size); bg.addColorStop(0, "#1b8a68"); bg.addColorStop(1, "#0d4a3a");
    c.fillStyle = bg; c.fillRect(g.x, g.y, g.size, g.size);
    c.strokeStyle = "rgba(0,0,0,0.35)"; c.lineWidth = 1.5;
    for (var k = 0; k <= 8; k++) { c.beginPath(); c.moveTo(g.x + k * cs, g.y); c.lineTo(g.x + k * cs, g.y + g.size); c.stroke(); c.beginPath(); c.moveTo(g.x, g.y + k * cs); c.lineTo(g.x + g.size, g.y + k * cs); c.stroke() }
    var showHints = !this.done && !this.thinking && this.flipT >= 1 && !(this.mode === "cpu" && this.turn === 2);
    var legal = showHints ? this.legal(this.b, this.turn) : [];
    for (var i = 0; i < 64; i++) {
        var x = g.x + (i % 8) * cs + cs / 2, y = g.y + Math.floor(i / 8) * cs + cs / 2, v = this.b[i];
        if (v) {
            var flipping = this.flipT < 1 && this.flips.indexOf(i) >= 0;
            if (flipping) {
                var t = this.flipT, sx = Math.abs(Math.cos(t * Math.PI));
                c.save(); c.translate(x, y); c.scale(Math.max(0.05, sx), 1);
                gelBall(c, 0, 0, cs * 0.38, t < 0.5 ? PR_COL[3 - v] : PR_COL[v]); c.restore();
            } else gelBall(c, x, y, cs * 0.38, PR_COL[v]);
            if (i === this.lastMove) { circle(c, x, y, cs * 0.08); c.fillStyle = "#ff6f6f"; c.fill() }
        } else if (legal.indexOf(i) >= 0) {
            if (i === this.hover) { c.save(); c.globalAlpha = 0.55; gelBall(c, x, y, cs * 0.38, PR_COL[this.turn]); c.restore() }
            else { circle(c, x, y, cs * 0.1); c.fillStyle = "rgba(255,255,255,0.28)"; c.fill() }
        }
    }
    var px = g.x + g.size + 40, py = g.y + 20;
    glass(c, px, py, 220, 250, 16);
    var a = this.count(this.b, 1), w = this.count(this.b, 2);
    gelBall(c, px + 60, py + 50, 22, PR_COL[1]); text(c, a, px + 60, py + 96, 26, "#ffffff");
    gelBall(c, px + 160, py + 50, 22, PR_COL[2]); text(c, w, px + 160, py + 96, 26, "#ffffff");
    text(c, this.mode === "cpu" ? "You" : "Black", px + 60, py + 122, 12, "#a3b1c0", "center", "normal");
    text(c, this.mode === "cpu" ? "Computer" : "White", px + 160, py + 122, 12, "#a3b1c0", "center", "normal");
    var msg = this.done ? (this.winner === 0 ? "A tie!" : this.mode === "cpu" ? (this.winner === 1 ? "You win!" : "Computer wins") : PR_NAME[this.winner] + " wins!")
        : (this.mode === "cpu" ? (this.turn === 1 ? "Your turn" : "Thinking…") : PR_NAME[this.turn] + "'s turn");
    text(c, msg, px + 110, py + 170, 20, this.done ? "#ffe14a" : "#ffffff");
    if (this.passMsg && !this.done) {
        var words = this.passMsg.split(" "), line = "", ly = py + 204;
        for (k = 0; k < words.length; k++) { var tl = line + (line ? " " : "") + words[k]; if (textW(c, tl, 12, "normal") > 196) { text(c, line, px + 110, ly, 12, "#ffcf3a", "center", "normal"); ly += 16; line = words[k] } else line = tl }
        text(c, line, px + 110, ly, 12, "#ffcf3a", "center", "normal");
    }
    text(c, "The dots show where you can play.", px + 110, py + 280, 12, "#7f93a6", "center", "normal");
};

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

// Bubble Burst: aim and shoot bubbles. Three or more of a colour touching pop, and any
// bubbles left hanging fall. The ceiling comes down every few shots.
GAMES.push({
    info: {
        name: "Bubble Burst", kind: "Puzzle shooter",
        icon: function (c, x, y, s) {
            var cols = ["#ff6f6f", "#ffcf3a", "#3fc8ff", "#5cff9a", "#b48cff"], r = s * 0.1;
            for (var row = 0; row < 3; row++) for (var k = 0; k < 4 - (row % 2); k++) gelBall(c, x - s * 0.33 + k * r * 2.1 + (row % 2) * r, y - s * 0.36 + row * r * 1.8, r, cols[(row * 2 + k) % 5]);
            gelBall(c, x, y + s * 0.34, r * 1.1, "#3fc8ff");
            c.strokeStyle = "rgba(255,255,255,0.5)"; c.lineWidth = 2; c.beginPath(); c.moveTo(x, y + s * 0.22); c.lineTo(x + s * 0.12, y - s * 0.02); c.stroke();
        }
    },
    make: function (app) { return new Bubbles(app) }
});

var BB_COLS = ["#ff6f6f", "#ffcf3a", "#3fc8ff", "#5cff9a", "#b48cff", "#ff9fd0"];
var BB_R = 20, BB_COLS_N = 16, BB_X0 = (DW - BB_COLS_N * BB_R * 2 - BB_R) / 2, BB_ROWH = BB_R * 1.74;

function Bubbles(app) {
    this.app = app; this.host = app.host;
    this.best = this.host.load("bubbles.best", 0);
    this.start();
}
Bubbles.prototype.start = function () {
    this.grid = {};           // "row,col" → colour index
    this.ceil = 0; this.score = 0; this.shots = 0; this.state = "playing"; this.flying = null; this.falling = []; this.popping = []; this.newBest = false;
    this.ncol = 5;
    for (var r = 0; r < 6; r++) for (var c = 0; c < this.rowLen(r); c++) this.grid[r + "," + c] = Math.floor(Math.random() * this.ncol);
    this.aim = -Math.PI / 2;
    this.cur = this.pick(); this.next = this.pick();
};
Bubbles.prototype.rowLen = function (r) { return (r % 2) ? BB_COLS_N - 1 : BB_COLS_N };
Bubbles.prototype.top = function () { return TOP + 14 + this.ceil * BB_ROWH };
Bubbles.prototype.pos = function (r, c) { return { x: BB_X0 + BB_R + c * BB_R * 2 + ((r % 2) ? BB_R : 0), y: this.top() + BB_R + r * BB_ROWH } };
Bubbles.prototype.colorsLeft = function () { var s = {}; for (var k in this.grid) s[this.grid[k]] = 1; return Object.keys(s).map(Number) };
Bubbles.prototype.pick = function () { var left = this.colorsLeft(); if (!left.length) return Math.floor(Math.random() * this.ncol); return left[Math.floor(Math.random() * left.length)] };
Bubbles.prototype.neighbours = function (r, c) {
    var odd = r % 2, d = odd ? [[0, -1], [0, 1], [-1, 0], [-1, 1], [1, 0], [1, 1]] : [[0, -1], [0, 1], [-1, -1], [-1, 0], [1, -1], [1, 0]];
    return d.map(function (x) { return [r + x[0], c + x[1]] });
};
Bubbles.prototype.shooter = function () { return { x: DW / 2, y: DH - 52 } };
Bubbles.prototype.deadLine = function () { return DH - 110 };
Bubbles.prototype.status = function () { return "Score " + this.score + "   ·   Best " + this.best + "   ·   Ceiling drops in " + (6 - this.shots % 6) };
Bubbles.prototype.bar = function () { return [{ id: "new", label: "New game" }] };
Bubbles.prototype.command = function (id) { if (id === "new") this.start() };
Bubbles.prototype.move = function (x, y) {
    var s = this.shooter(), a = Math.atan2(y - s.y, x - s.x);
    a = Math.max(-Math.PI + 0.12, Math.min(-0.12, a));
    if (Math.abs(a - this.aim) > 0.002) { this.aim = a; return true } return false;
};
Bubbles.prototype.key = function (k) {
    if (k === "Left") this.aim = Math.max(-Math.PI + 0.12, this.aim - 0.05);
    else if (k === "Right") this.aim = Math.min(-0.12, this.aim + 0.05);
    else if (k === "Space" || k === "Up") this.shoot();
};
Bubbles.prototype.press = function (x, y, b) { if (b === 0) { this.move(x, y); this.shoot() } };
Bubbles.prototype.shoot = function () {
    if (this.state !== "playing" || this.flying) return;
    var s = this.shooter();
    this.flying = { x: s.x, y: s.y, vx: Math.cos(this.aim) * 900, vy: Math.sin(this.aim) * 900, col: this.cur };
    this.cur = this.next; this.next = this.pick(); this.host.sound("move");
};
// find the free grid cell nearest to (x, y)
Bubbles.prototype.snap = function (x, y) {
    var r = Math.max(0, Math.round((y - this.top() - BB_R) / BB_ROWH)), best = null, bd = 1e9;
    for (var rr2 = Math.max(0, r - 1); rr2 <= r + 1; rr2++) for (var c = 0; c < this.rowLen(rr2); c++) {
        if (this.grid[rr2 + "," + c] !== undefined) continue;
        var p = this.pos(rr2, c), d = (p.x - x) * (p.x - x) + (p.y - y) * (p.y - y);
        if (d < bd) { bd = d; best = [rr2, c] }
    }
    return best;
};
Bubbles.prototype.land = function (f) {
    var cell = this.snap(f.x, f.y); this.flying = null; if (!cell) return;
    var key = cell[0] + "," + cell[1]; this.grid[key] = f.col;
    // flood the same colour
    var same = [key], seen = {}, stack = [cell]; seen[key] = 1;
    while (stack.length) {
        var cur = stack.pop(), nb = this.neighbours(cur[0], cur[1]);
        for (var i = 0; i < nb.length; i++) { var k = nb[i][0] + "," + nb[i][1]; if (!seen[k] && this.grid[k] === f.col) { seen[k] = 1; same.push(k); stack.push(nb[i]) } }
    }
    if (same.length >= 3) {
        var self = this;
        same.forEach(function (k) { var rc = k.split(",").map(Number), p = self.pos(rc[0], rc[1]); self.popping.push({ x: p.x, y: p.y, col: self.grid[k], t: 0 }); delete self.grid[k] });
        this.score += same.length * 10; this.host.sound("pop");
        this.dropLoose();
    } else this.host.sound("drop");
    this.shots++;
    if (this.shots % 6 === 0) { this.lowerCeiling() }
    if (!Object.keys(this.grid).length) { this.score += 500; this.host.sound("bigline"); this.refill() }
    this.check();
};
Bubbles.prototype.dropLoose = function () {
    var attached = {}, stack = [];
    for (var c = 0; c < BB_COLS_N; c++) if (this.grid["0," + c] !== undefined) { attached["0," + c] = 1; stack.push([0, c]) }
    while (stack.length) { var cur = stack.pop(), nb = this.neighbours(cur[0], cur[1]); for (var i = 0; i < nb.length; i++) { var k = nb[i][0] + "," + nb[i][1]; if (!attached[k] && this.grid[k] !== undefined) { attached[k] = 1; stack.push(nb[i]) } } }
    var n = 0;
    for (var key in this.grid) if (!attached[key]) {
        var rc = key.split(",").map(Number), p = this.pos(rc[0], rc[1]);
        this.falling.push({ x: p.x, y: p.y, vx: (Math.random() - 0.5) * 120, vy: -60 - Math.random() * 80, col: this.grid[key] }); delete this.grid[key]; n++;
    }
    if (n) { this.score += n * 20; this.host.sound("line") }
};
Bubbles.prototype.lowerCeiling = function () { this.ceil++; this.host.sound("slide") };  // the whole roof comes down a row
Bubbles.prototype.refill = function () { for (var r = 0; r < 5; r++) for (var c = 0; c < this.rowLen(r); c++) this.grid[r + "," + c] = Math.floor(Math.random() * this.ncol) };
Bubbles.prototype.check = function () {
    for (var k in this.grid) {
        var rc = k.split(",").map(Number);
        if (this.pos(rc[0], rc[1]).y + BB_R > this.deadLine()) {
            this.state = "over"; this.host.sound("lose");
            if (this.score > this.best) { this.best = this.score; this.newBest = true; this.host.save("bubbles.best", this.best) }
            return;
        }
    }
};
Bubbles.prototype.tick = function (dt) {
    var busy = false;
    if (this.flying) {
        busy = true;
        var f = this.flying, steps = 6;
        for (var s = 0; s < steps && this.flying; s++) {
            f.x += f.vx * dt / steps; f.y += f.vy * dt / steps;
            var minX = BB_X0 + BB_R, maxX = BB_X0 + BB_COLS_N * BB_R * 2 + BB_R - BB_R;
            if (f.x < minX) { f.x = minX; f.vx = Math.abs(f.vx); this.host.sound("tick") }
            if (f.x > maxX) { f.x = maxX; f.vx = -Math.abs(f.vx); this.host.sound("tick") }
            if (f.y < this.top() + BB_R) { this.land(f); break }
            for (var k in this.grid) {
                var rc = k.split(",").map(Number), p = this.pos(rc[0], rc[1]);
                if ((p.x - f.x) * (p.x - f.x) + (p.y - f.y) * (p.y - f.y) < (BB_R * 1.7) * (BB_R * 1.7)) { this.land(f); break }
            }
        }
    }
    if (this.falling.length) { busy = true; for (var i = 0; i < this.falling.length; i++) { var b = this.falling[i]; b.vy += 1400 * dt; b.x += b.vx * dt; b.y += b.vy * dt } this.falling = this.falling.filter(function (b) { return b.y < DH + 40 }) }
    if (this.popping.length) { busy = true; this.popping.forEach(function (p) { p.t += dt / 0.25 }); this.popping = this.popping.filter(function (p) { return p.t < 1 }) }
    return busy;
};
Bubbles.prototype.draw = function (c) {
    var x0 = BB_X0 - 10, w = BB_COLS_N * BB_R * 2 + BB_R + 20;
    glass(c, x0, TOP + 4, w, DH - TOP - 10, 16);
    c.fillStyle = "rgba(0,10,20,0.5)"; c.fillRect(x0 + 10, TOP + 14, w - 20, DH - TOP - 30);
    // the ceiling plate
    var g = c.createLinearGradient(0, TOP + 14, 0, this.top()); g.addColorStop(0, "#2a3a4a"); g.addColorStop(1, "#4a5a6a");
    if (this.top() > TOP + 14) { c.fillStyle = g; c.fillRect(x0 + 10, TOP + 14, w - 20, this.top() - TOP - 14) }
    c.strokeStyle = "rgba(255,110,110,0.45)"; c.lineWidth = 2; c.beginPath(); c.moveTo(x0 + 10, this.deadLine()); c.lineTo(x0 + w - 10, this.deadLine()); c.stroke();
    for (var k in this.grid) { var rc = k.split(",").map(Number), p = this.pos(rc[0], rc[1]); gelBall(c, p.x, p.y, BB_R - 1, BB_COLS[this.grid[k]]) }
    for (var i = 0; i < this.popping.length; i++) { var pp = this.popping[i]; c.save(); c.globalAlpha = 1 - pp.t; gelBall(c, pp.x, pp.y, (BB_R - 1) * (1 + pp.t * 0.6), BB_COLS[pp.col]); c.restore() }
    for (i = 0; i < this.falling.length; i++) gelBall(c, this.falling[i].x, this.falling[i].y, BB_R - 1, BB_COLS[this.falling[i].col]);
    // aim line (dots, bouncing off the walls once)
    var s = this.shooter();
    if (this.state === "playing") {
        var ax = s.x, ay = s.y, vx = Math.cos(this.aim), vy = Math.sin(this.aim), minX = BB_X0 + BB_R, maxX = BB_X0 + BB_COLS_N * BB_R * 2;
        c.fillStyle = "rgba(255,255,255,0.45)";
        for (var d = 0; d < 34; d++) {
            ax += vx * 16; ay += vy * 16;
            if (ax < minX) { ax = 2 * minX - ax; vx = -vx } if (ax > maxX) { ax = 2 * maxX - ax; vx = -vx }
            if (ay < this.top()) break;
            circle(c, ax, ay, 2.5); c.fill();
        }
    }
    if (this.flying) gelBall(c, this.flying.x, this.flying.y, BB_R - 1, BB_COLS[this.flying.col]);
    else if (this.state === "playing") gelBall(c, s.x, s.y, BB_R - 1, BB_COLS[this.cur]);
    gelBall(c, s.x + 70, s.y + 10, BB_R * 0.7, BB_COLS[this.next]);
    text(c, "next", s.x + 70, s.y + 34, 11, "#7f93a6", "center", "normal");
};
Bubbles.prototype.drawOver = function (c) { if (this.state === "over") this.app.overlay(c, "Too low!", "Score " + this.score + (this.newBest ? " · a new best!" : ""), [["new", "Play again"]], "#ff8a7a") };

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

function create(host) { return new Arcade(host) }
