.pragma library
// Seashell Paint: the drawing logic that isn't drawing (flood fill, colours, the spray can,
// and undo history). Plain JavaScript, so it can be tested outside Plasma.

// "#rrggbb" or "#aarrggbb" (Qt's order) → [r, g, b, a] (0-255)
function toRgba(hex) {
    var h = String(hex).replace("#", "")
    if (h.length === 3) h = h[0] + h[0] + h[1] + h[1] + h[2] + h[2]
    if (h.length === 6) return [parseInt(h.slice(0, 2), 16), parseInt(h.slice(2, 4), 16), parseInt(h.slice(4, 6), 16), 255]
    if (h.length === 8) return [parseInt(h.slice(2, 4), 16), parseInt(h.slice(4, 6), 16), parseInt(h.slice(6, 8), 16), parseInt(h.slice(0, 2), 16)]
    return [0, 0, 0, 255]
}

function toHex(r, g, b) {
    function two(v) { var s = Math.max(0, Math.min(255, Math.round(v))).toString(16); return s.length < 2 ? "0" + s : s }
    return "#" + two(r) + two(g) + two(b)
}

// Fill the area of similar colour around (x, y) with `rgba`, in place, in an ImageData-like
// {data, width, height}. `tolerance` 0-255: how different a pixel may be and still count.
// Scanline flood fill: fast and no recursion. Returns the number of pixels changed.
function floodFill(img, x, y, rgba, tolerance) {
    var w = img.width, h = img.height, d = img.data
    x = Math.floor(x); y = Math.floor(y)
    if (x < 0 || y < 0 || x >= w || y >= h) return 0
    var i0 = (y * w + x) * 4
    var tr = d[i0], tg = d[i0 + 1], tb = d[i0 + 2], ta = d[i0 + 3]
    var tol = tolerance === undefined ? 32 : tolerance
    if (Math.abs(tr - rgba[0]) <= 0 && Math.abs(tg - rgba[1]) <= 0 && Math.abs(tb - rgba[2]) <= 0 && Math.abs(ta - rgba[3]) <= 0) return 0
    var seen = new Uint8Array(w * h)
    function like(p) {
        var i = p * 4
        return Math.abs(d[i] - tr) <= tol && Math.abs(d[i + 1] - tg) <= tol && Math.abs(d[i + 2] - tb) <= tol && Math.abs(d[i + 3] - ta) <= tol
    }
    var stack = [x, y], changed = 0
    while (stack.length) {
        var sy = stack.pop(), sx = stack.pop()
        var p = sy * w + sx
        if (seen[p] || !like(p)) continue
        // run left and right along this row
        var lx = sx, rx = sx
        while (lx > 0 && !seen[p - (sx - lx) - 1] && like(p - (sx - lx) - 1)) lx--
        while (rx < w - 1 && !seen[p + (rx - sx) + 1] && like(p + (rx - sx) + 1)) rx++
        var upOpen = false, downOpen = false
        for (var cx = lx; cx <= rx; cx++) {
            var q = sy * w + cx, k = q * 4
            seen[q] = 1
            d[k] = rgba[0]; d[k + 1] = rgba[1]; d[k + 2] = rgba[2]; d[k + 3] = rgba[3]
            changed++
            if (sy > 0) {
                var up = q - w
                if (!seen[up] && like(up)) { if (!upOpen) { stack.push(cx, sy - 1); upOpen = true } } else upOpen = false
            }
            if (sy < h - 1) {
                var dn = q + w
                if (!seen[dn] && like(dn)) { if (!downOpen) { stack.push(cx, sy + 1); downOpen = true } } else downOpen = false
            }
        }
    }
    return changed
}

// The colour of one pixel, as "#rrggbb"
function pickColor(img, x, y) {
    x = Math.floor(x); y = Math.floor(y)
    if (x < 0 || y < 0 || x >= img.width || y >= img.height) return null
    var i = (y * img.width + x) * 4, d = img.data
    if (d[i + 3] === 0) return "#ffffff"
    return toHex(d[i], d[i + 1], d[i + 2])
}

// Dots for one puff of the spray can: `n` points spread evenly over a disc of radius r
function sprayPoints(cx, cy, r, n) {
    var pts = []
    for (var i = 0; i < n; i++) {
        var a = Math.random() * Math.PI * 2, rr = Math.sqrt(Math.random()) * r
        pts.push([cx + Math.cos(a) * rr, cy + Math.sin(a) * rr])
    }
    return pts
}

// Points to make a shape fit the drag box; with `even` (Shift held) it becomes a square/circle
function box(x0, y0, x1, y1, even) {
    var w = x1 - x0, h = y1 - y0
    if (even) { var s = Math.max(Math.abs(w), Math.abs(h)); w = w < 0 ? -s : s; h = h < 0 ? -s : s }
    return { x: Math.min(x0, x0 + w), y: Math.min(y0, y0 + h), w: Math.abs(w), h: Math.abs(h) }
}

// With Shift, a line snaps to the nearest 45°
function snapLine(x0, y0, x1, y1) {
    var dx = x1 - x0, dy = y1 - y0, len = Math.sqrt(dx * dx + dy * dy)
    var a = Math.round(Math.atan2(dy, dx) / (Math.PI / 4)) * (Math.PI / 4)
    return [x0 + Math.cos(a) * len, y0 + Math.sin(a) * len]
}

// Undo history: a list of snapshots with a cursor; at most `limit` kept
function History(limit) {
    this.limit = limit || 30
    this.items = []
    this.at = -1
}
History.prototype.push = function (snap) {
    this.items = this.items.slice(0, this.at + 1)
    this.items.push(snap)
    if (this.items.length > this.limit) this.items.shift()
    this.at = this.items.length - 1
}
History.prototype.canUndo = function () { return this.at > 0 }
History.prototype.canRedo = function () { return this.at < this.items.length - 1 }
History.prototype.undo = function () { if (this.canUndo()) this.at--; return this.items[this.at] }
History.prototype.redo = function () { if (this.canRedo()) this.at++; return this.items[this.at] }
History.prototype.reset = function (snap) { this.items = [snap]; this.at = 0 }

function newHistory(limit) { return new History(limit) }
