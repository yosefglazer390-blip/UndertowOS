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
