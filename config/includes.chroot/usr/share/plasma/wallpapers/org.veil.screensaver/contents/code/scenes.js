.pragma library
// Copied by tools/build-screensaver.py from assets/screensaver/scenes.js. Edit that, not this.
// Undertow's screensavers: Bubbles, Aurora, Jellyfish and Glass Ribbons, drawn on a canvas.
// The same code runs in the screensaver window and the lock screen (QML canvases) and in a
// web page, so it keeps to what QML's canvas can do (no ellipse(), no copying the canvas
// onto itself).
//
//   var s = createSaver(drawLogo)      drawLogo(ctx, x, y, size) draws the Undertow logo, or null
//   s.setScene("bubbles" | "aurora" | "jelly" | "ribbons" | "random")
//   s.setAmount(10..100); s.setLogo(true/false)
//   s.draw(ctx, width, height, secondsSinceLastFrame)

var SAVER_NAMES = { bubbles: "Bubbles", aurora: "Aurora", jelly: "Jellyfish", ribbons: "Glass Ribbons" };

function createSaver(drawLogoFn) {
    var ctx = null, W = 0, H = 0, T = 0;
    var amount = 55, showLogo = true, scene = "bubbles";
    function rnd(a, b) { return a + Math.random() * (b - a) }
    // an ellipse, made from a scaled circle (QML's canvas has no ellipse())
    function oval(x, y, rx, ry, rot) {
        ctx.save(); ctx.translate(x, y); if (rot) ctx.rotate(rot); ctx.scale(1, ry / rx);
        ctx.beginPath(); ctx.arc(0, 0, rx, 0, 6.283); ctx.restore();
    }

    // ---------- 1. Bubbles ----------
    function bubble(start) {
        var r = Math.random() < 0.12 ? rnd(26, 58) : rnd(5, 22);       // a few big ones
        return { x: rnd(0, W), y: start ? rnd(0, H) : H + r + rnd(0, 120), r: r,
                 v: 18 + 900 / (r + 18) * rnd(0.6, 1.2),                  // small ones rise faster
                 ph: rnd(0, 6.28), wob: rnd(0.6, 1.6), sway: rnd(6, 22), hue: rnd(-12, 18) };
    }
    var bubbles = [];
    var specks = []; for (var i = 0; i < 90; i++) specks.push({ x: Math.random(), y: Math.random(), s: rnd(0.4, 1.6), v: rnd(2, 9), ph: rnd(0, 6.28) });
    var rays = []; for (i = 0; i < 7; i++) rays.push({ x: (i + 0.5) / 7 + rnd(-0.05, 0.05), w: rnd(0.05, 0.12), ph: rnd(0, 6.28), sp: rnd(0.08, 0.2) });
    function drawSea(t) {
        var g = ctx.createLinearGradient(0, 0, 0, H);
        g.addColorStop(0, "#0b4f86"); g.addColorStop(0.35, "#073560"); g.addColorStop(0.75, "#041d3a"); g.addColorStop(1, "#020c18");
        ctx.fillStyle = g; ctx.fillRect(0, 0, W, H);
        var s = ctx.createRadialGradient(W * 0.5, -H * 0.15, 0, W * 0.5, -H * 0.15, H * 0.9);
        s.addColorStop(0, "rgba(90,230,255,0.35)"); s.addColorStop(1, "rgba(90,230,255,0)");
        ctx.fillStyle = s; ctx.fillRect(0, 0, W, H);
        ctx.save(); ctx.globalCompositeOperation = "lighter";
        for (var k = 0; k < rays.length; k++) {
            var r = rays[k], sway = Math.sin(t * r.sp + r.ph) * 0.04, x0 = (r.x + sway) * W, w0 = r.w * W;
            var lg = ctx.createLinearGradient(0, 0, 0, H * 0.95), a = 0.05 + 0.04 * Math.sin(t * r.sp * 1.7 + r.ph);
            lg.addColorStop(0, "rgba(150,240,255," + (a + 0.05) + ")"); lg.addColorStop(1, "rgba(150,240,255,0)");
            ctx.fillStyle = lg;
            ctx.beginPath(); ctx.moveTo(x0 - w0 * 0.3, 0); ctx.lineTo(x0 + w0 * 0.3, 0);
            ctx.lineTo(x0 + w0 * 1.6 + W * 0.08, H * 0.95); ctx.lineTo(x0 - w0 * 0.6 + W * 0.08, H * 0.95); ctx.closePath(); ctx.fill();
        }
        for (k = 0; k < 26; k++) {
            var x = ((k / 26) + Math.sin(t * 0.3 + k) * 0.02) * W, y = H * (0.03 + 0.05 * Math.abs(Math.sin(k * 1.7)));
            var rr = W * 0.05 * (0.6 + 0.4 * Math.sin(t * 0.9 + k * 2.1)), cg = ctx.createRadialGradient(x, y, 0, x, y, rr * 1.6);
            cg.addColorStop(0, "rgba(160,250,255,0.10)"); cg.addColorStop(1, "rgba(160,250,255,0)");
            ctx.fillStyle = cg; oval(x, y, rr * 1.6, rr * 0.5, 0); ctx.fill();
        }
        ctx.restore();
    }
    function drawSpecks(t, dt, col) {
        ctx.fillStyle = col || "rgba(200,240,255,0.5)";
        for (var k = 0; k < specks.length; k++) {
            var p = specks[k];
            p.y -= p.v * dt / H; if (p.y < -0.02) { p.y = 1.02; p.x = Math.random() }
            ctx.globalAlpha = 0.25 + 0.35 * Math.abs(Math.sin(t * 0.7 + p.ph));
            ctx.beginPath(); ctx.arc(p.x * W + Math.sin(t * 0.4 + p.ph) * 8, p.y * H, p.s, 0, 6.283); ctx.fill();
        }
        ctx.globalAlpha = 1;
    }
    function drawBubble(b, t) {
        var x = b.x + Math.sin(t * b.wob + b.ph) * b.sway, y = b.y, r = b.r;
        var sx = 1 + Math.sin(t * 3 * b.wob + b.ph) * 0.04, sy = 2 - sx;
        ctx.save(); ctx.translate(x, y); ctx.scale(sx, sy);
        var body = ctx.createRadialGradient(0, 0, r * 0.55, 0, 0, r);
        body.addColorStop(0, "rgba(120,220,255,0.03)"); body.addColorStop(0.82, "hsla(" + (190 + b.hue) + ",90%,75%,0.16)");
        body.addColorStop(0.95, "hsla(" + (200 + b.hue * 3) + ",95%,85%,0.55)"); body.addColorStop(1, "rgba(255,255,255,0.0)");
        ctx.fillStyle = body; ctx.beginPath(); ctx.arc(0, 0, r, 0, 6.283); ctx.fill();
        ctx.lineWidth = Math.max(0.8, r * 0.05);
        var rim = ctx.createLinearGradient(-r, -r, r, r);
        rim.addColorStop(0, "rgba(255,255,255,0.85)"); rim.addColorStop(0.5, "hsla(" + (280 + b.hue * 4) + ",90%,80%,0.35)"); rim.addColorStop(1, "rgba(120,255,230,0.6)");
        ctx.strokeStyle = rim; ctx.stroke();
        var hl = ctx.createLinearGradient(0, -r, 0, -r * 0.1);
        hl.addColorStop(0, "rgba(255,255,255,0.9)"); hl.addColorStop(1, "rgba(255,255,255,0)");
        ctx.fillStyle = hl; oval(-r * 0.25, -r * 0.5, r * 0.5, r * 0.32, -0.5); ctx.fill();
        ctx.fillStyle = "rgba(255,255,255,0.55)"; ctx.beginPath(); ctx.arc(r * 0.45, r * 0.42, r * 0.09, 0, 6.283); ctx.fill();
        ctx.restore();
    }
    var Bubbles = {
        halo: "90,230,255", logoY: 0.42,
        start: function () { bubbles = []; this.amount() },
        amount: function () { var n = Math.round(amount); while (bubbles.length < n) bubbles.push(bubble(true)); bubbles.length = Math.min(bubbles.length, n) },
        draw: function (t, dt) {
            drawSea(t); drawSpecks(t, dt);
            var behind = [], front = [];
            for (var k = 0; k < bubbles.length; k++) {
                var b = bubbles[k]; b.y -= b.v * dt;
                if (b.y < -b.r * 2) { var nb = bubble(false); for (var key in nb) b[key] = nb[key] }
                (b.r > 24 ? front : behind).push(b);
            }
            for (k = 0; k < behind.length; k++) drawBubble(behind[k], t);
            drawLogo(t, this);
            for (k = 0; k < front.length; k++) drawBubble(front[k], t);
        }
    };

    // ---------- 2. Aurora ----------
    var stars = [], shoot = null, peaks = [];
    var Aurora = {
        halo: "120,255,200", logoY: 0.36,
        start: function () {
            stars = []; for (var k = 0; k < 260; k++) stars.push({ x: Math.random(), y: Math.random() * 0.62, s: rnd(0.3, 1.5), ph: rnd(0, 6.28), sp: rnd(0.5, 2) });
            // ridgelines by midpoint displacement: natural peaks and saddles
            function ridge(n, lo, hi, rough) {
                var p = []; for (var q = 0; q <= n; q++) p.push(0);
                p[0] = rnd(lo, hi); p[n] = rnd(lo, hi);
                (function split(a, b, d) { if (b - a < 2) return; var m = (a + b) >> 1; p[m] = (p[a] + p[b]) / 2 + rnd(-d, d); split(a, m, d * rough); split(m, b, d * rough) })(0, n, (hi - lo) * 1.3);
                return p.map(function (v) { return Math.max(0.26, Math.min(0.615, v)) });
            }
            peaks = [ridge(128, 0.34, 0.5, 0.6), ridge(128, 0.5, 0.6, 0.55)];
        },
        amount: function () {},
        curtain: function (t, base, hueA, hueB, amp, speed, alpha, strips) {
            // many thin vertical strokes along a slowly rolling curve
            var step = W / strips, horizon = H * 0.62;
            for (var x = -20; x < W + 20; x += step) {
                var u = x / W;
                var y = H * base + Math.sin(u * 5 + t * speed) * H * amp + Math.sin(u * 13 - t * speed * 1.6) * H * amp * 0.35;
                var len = H * (0.16 + 0.10 * Math.sin(u * 7 + t * speed * 0.8)) * (amount / 60 + 0.4);
                var fl = 0.55 + 0.45 * Math.sin(u * 40 + t * 2.3) * Math.sin(u * 9 - t * 0.7);
                var g = ctx.createLinearGradient(0, y - len, 0, y + 6);
                g.addColorStop(0, "hsla(" + hueB + ",100%,65%,0)"); g.addColorStop(0.55, "hsla(" + hueB + ",100%,65%," + (alpha * 0.35 * fl) + ")");
                g.addColorStop(0.92, "hsla(" + hueA + ",100%,62%," + (alpha * fl) + ")"); g.addColorStop(1, "hsla(" + hueA + ",100%,70%,0)");
                ctx.fillStyle = g; ctx.fillRect(x, y - len, step + 1, Math.min(len + 6, horizon - (y - len)));
            }
        },
        sky: function (t, mirror) {
            var g = ctx.createLinearGradient(0, 0, 0, H * 0.62);
            g.addColorStop(0, "#020615"); g.addColorStop(0.6, "#06172c"); g.addColorStop(1, "#0b2a3c");
            ctx.fillStyle = g; ctx.fillRect(0, 0, W, H * 0.62);
            ctx.fillStyle = "#eaf6ff";
            for (var k = 0; k < stars.length; k += mirror ? 3 : 1) { var s = stars[k]; ctx.globalAlpha = 0.3 + 0.7 * Math.abs(Math.sin(t * s.sp + s.ph)); ctx.beginPath(); ctx.arc(s.x * W, s.y * H, s.s, 0, 6.283); ctx.fill() }
            ctx.globalAlpha = 1;
            if (!mirror) {
                // a shooting star now and then
                if (!shoot && Math.random() < 0.004) shoot = { x: rnd(0.1, 0.8) * W, y: rnd(0.05, 0.25) * H, life: 0 };
                if (shoot) {
                    shoot.life += 0.02; var L = shoot.life, x = shoot.x + L * W * 0.25, y = shoot.y + L * H * 0.1;
                    var g2 = ctx.createLinearGradient(x, y, x - W * 0.08, y - H * 0.03);
                    g2.addColorStop(0, "rgba(255,255,255," + Math.max(0, 1 - L) + ")"); g2.addColorStop(1, "rgba(255,255,255,0)");
                    ctx.strokeStyle = g2; ctx.lineWidth = 2; ctx.beginPath(); ctx.moveTo(x, y); ctx.lineTo(x - W * 0.08, y - H * 0.03); ctx.stroke();
                    if (L >= 1) shoot = null;
                }
            }
            ctx.save(); ctx.globalCompositeOperation = "lighter";
            this.curtain(t, 0.40, 145, 175, 0.05, 0.12, 0.55, mirror ? 70 : 170);
            this.curtain(t + 40, 0.30, 165, 285, 0.06, 0.09, 0.32, mirror ? 50 : 120);
            ctx.restore();
        },
        mountains: function () {
            var n = peaks[0].length - 1, horizon = H * 0.62;
            for (var k = 0; k < peaks.length; k++) {
                var p = peaks[k];
                var path = function () { ctx.beginPath(); ctx.moveTo(0, horizon); for (var q = 0; q < p.length; q++) ctx.lineTo(q / n * W, p[q] * H); ctx.lineTo(W, horizon); ctx.closePath() };
                // the slopes, lit faintly green by the aurora from above
                var g = ctx.createLinearGradient(0, H * 0.28, 0, horizon);
                if (k === 0) { g.addColorStop(0, "#2a5560"); g.addColorStop(0.35, "#13293a"); g.addColorStop(1, "#0a1826") }
                else { g.addColorStop(0, "#16303c"); g.addColorStop(0.4, "#0a1622"); g.addColorStop(1, "#050c15") }
                path(); ctx.fillStyle = g; ctx.fill();
                // snow on the high ground of the far range
                if (k === 0) {
                    ctx.save(); path(); ctx.clip();
                    var snow = ctx.createLinearGradient(0, H * 0.27, 0, H * 0.4);
                    snow.addColorStop(0, "rgba(215,240,248,0.55)"); snow.addColorStop(0.5, "rgba(200,235,245,0.22)"); snow.addColorStop(1, "rgba(200,235,245,0)");
                    ctx.fillStyle = snow; ctx.fillRect(0, H * 0.24, W, H * 0.24);
                    ctx.restore();
                }
                // a soft lit edge along the ridge
                ctx.strokeStyle = k ? "rgba(150,230,210,0.12)" : "rgba(200,255,235,0.35)"; ctx.lineWidth = 1.2;
                ctx.beginPath(); for (var q = 0; q < p.length; q++) { if (q) ctx.lineTo(q / n * W, p[q] * H); else ctx.moveTo(0, p[0] * H) } ctx.stroke();
            }
        },
        draw: function (t) {
            this.sky(t, false); this.mountains(); drawLogo(t, this);
            // the lake: the sky above drawn again upside down, squashed, darker, with ripples
            var horizon = Math.round(H * 0.62), lake = H - horizon, k = lake / (horizon * 0.9);
            ctx.save();
            ctx.beginPath(); ctx.rect(0, horizon, W, lake); ctx.clip();
            ctx.translate(0, horizon * (1 + k)); ctx.scale(1, -k);
            this.sky(t, true); this.mountains();
            ctx.restore();
            ctx.save();
            var dk = ctx.createLinearGradient(0, horizon, 0, H);
            dk.addColorStop(0, "rgba(2,8,18,0.45)"); dk.addColorStop(1, "rgba(2,8,18,0.92)");
            ctx.fillStyle = dk; ctx.fillRect(0, horizon, W, lake);
            // light ripples across the water
            ctx.globalCompositeOperation = "lighter";
            for (var r = 0; r < 22; r++) {
                var f = (r + 0.5) / 22, y = horizon + Math.pow(f, 1.6) * lake;
                var x = ((r * 0.37 + t * 0.02 * (1 + r % 3)) % 1.4 - 0.2) * W, w = W * (0.08 + 0.2 * f);
                ctx.strokeStyle = "rgba(140,255,215," + (0.10 * (1 - f) + 0.02) + ")"; ctx.lineWidth = 1 + f;
                ctx.beginPath(); ctx.moveTo(x, y); ctx.lineTo(x + w, y + Math.sin(t + r) * 1.5); ctx.stroke();
            }
            ctx.restore();
        }
    };

    // ---------- 3. Jellyfish ----------
    var jellies = [], snowFlakes = [];
    function jelly(start) {
        var r = Math.random() < 0.2 ? rnd(46, 80) : rnd(16, 40);
        return { x: rnd(0.05, 0.95) * W, y: start ? rnd(0, H) : H + r * 4, r: r, hue: [190, 200, 280, 320, 170][Math.floor(Math.random() * 5)],
                 ph: rnd(0, 6.28), pulse: rnd(0.5, 0.9), v: rnd(10, 22), drift: rnd(-6, 6), tent: Math.floor(rnd(5, 9)) };
    }
    var Jelly = {
        halo: "200,140,255", logoY: 0.4,
        start: function () { jellies = []; snowFlakes = []; for (var k = 0; k < 140; k++) snowFlakes.push({ x: Math.random(), y: Math.random(), s: rnd(0.4, 1.4), v: rnd(3, 10) }); this.amount() },
        amount: function () { var n = Math.max(3, Math.round(amount / 6)); while (jellies.length < n) jellies.push(jelly(true)); jellies.length = Math.min(jellies.length, n) },
        one: function (j, t, dt) {
            var p = 0.5 + 0.5 * Math.sin(t * j.pulse * 2 + j.ph);           // 0 = relaxed, 1 = squeezed
            var bw = j.r * (1.15 - 0.18 * p), bh = j.r * (0.75 + 0.15 * p), x = j.x + Math.sin(t * 0.3 + j.ph) * 12, y = j.y;
            ctx.save(); ctx.globalCompositeOperation = "lighter";
            // tentacles, trailing and waving
            for (var k = 0; k < j.tent; k++) {
                var tx = x - bw * 0.7 + (k + 0.5) / j.tent * bw * 1.4, len = j.r * (2.2 + (k % 3) * 0.6);
                ctx.strokeStyle = "hsla(" + j.hue + ",100%,75%,0.22)"; ctx.lineWidth = k % 2 ? 1 : 2;
                ctx.beginPath(); ctx.moveTo(tx, y + bh * 0.25);
                for (var s = 1; s <= 12; s++) { var f = s / 12; ctx.lineTo(tx + Math.sin(t * 1.6 + k + f * 5 + j.ph) * j.r * 0.25 * f, y + bh * 0.25 + len * f) }
                ctx.stroke();
            }
            // the glowing bell
            var g = ctx.createRadialGradient(x, y - bh * 0.2, 0, x, y, bw * 1.6);
            g.addColorStop(0, "hsla(" + j.hue + ",100%,80%,0.30)"); g.addColorStop(1, "hsla(" + j.hue + ",100%,60%,0)");
            ctx.fillStyle = g; ctx.beginPath(); ctx.arc(x, y, bw * 1.6, 0, 6.283); ctx.fill();
            var b = ctx.createLinearGradient(0, y - bh, 0, y + bh * 0.3);
            b.addColorStop(0, "hsla(" + j.hue + ",100%,88%,0.55)"); b.addColorStop(1, "hsla(" + j.hue + ",100%,60%,0.12)");
            ctx.fillStyle = b; ctx.beginPath(); ctx.moveTo(x - bw, y + bh * 0.25);
            ctx.bezierCurveTo(x - bw, y - bh * 1.2, x + bw, y - bh * 1.2, x + bw, y + bh * 0.25);
            for (s = 6; s >= 0; s--) ctx.lineTo(x - bw + s / 6 * 2 * bw, y + bh * 0.25 + (s % 2 ? bh * 0.12 : 0));   // a frilled hem
            ctx.closePath(); ctx.fill();
            ctx.strokeStyle = "hsla(" + j.hue + ",100%,90%,0.6)"; ctx.lineWidth = 1.2; ctx.stroke();
            ctx.fillStyle = "rgba(255,255,255,0.25)"; oval(x - bw * 0.3, y - bh * 0.55, bw * 0.35, bh * 0.22, -0.4); ctx.fill();
            ctx.restore();
            j.y -= j.v * (0.4 + p) * dt; j.x += j.drift * dt;
            if (j.y < -j.r * 4 || j.x < -200 || j.x > W + 200) { var nj = jelly(false); for (var key in nj) j[key] = nj[key] }
        },
        draw: function (t, dt) {
            var g = ctx.createLinearGradient(0, 0, 0, H);
            g.addColorStop(0, "#04122a"); g.addColorStop(0.5, "#030a1c"); g.addColorStop(1, "#010409");
            ctx.fillStyle = g; ctx.fillRect(0, 0, W, H);
            ctx.fillStyle = "rgba(160,190,255,0.35)";
            for (var k = 0; k < snowFlakes.length; k++) { var s = snowFlakes[k]; s.y += s.v * dt / H; if (s.y > 1.02) { s.y = -0.02; s.x = Math.random() } ctx.beginPath(); ctx.arc(s.x * W, s.y * H, s.s, 0, 6.283); ctx.fill() }
            for (k = 0; k < jellies.length; k++) if (jellies[k].r < 45) this.one(jellies[k], t, dt);
            drawLogo(t, this);
            for (k = 0; k < jellies.length; k++) if (jellies[k].r >= 45) this.one(jellies[k], t, dt);
        }
    };

    // ---------- 4. Glass Ribbons ----------
    var ribbons = [];
    var Ribbons = {
        halo: "140,170,255", logoY: 0.42,
        start: function () { this.amount() },
        amount: function () {
            var n = Math.max(3, Math.round(amount / 12)), hues = [190, 210, 265, 175, 230, 290, 160, 200];
            ribbons = []; for (var k = 0; k < n; k++) ribbons.push({ hue: hues[k % hues.length], ph: rnd(0, 6.28), sp: rnd(0.08, 0.18), y: rnd(0.3, 0.7), amp: rnd(0.08, 0.2), w: rnd(0.025, 0.07), tw: rnd(1.5, 3.5) });
        },
        draw: function (t) {
            var g = ctx.createRadialGradient(W * 0.5, H * 0.5, 0, W * 0.5, H * 0.5, Math.max(W, H) * 0.75);
            g.addColorStop(0, "#0b1730"); g.addColorStop(1, "#02040b");
            ctx.fillStyle = g; ctx.fillRect(0, 0, W, H);
            // a faint perspective grid, like the wallpapers
            ctx.strokeStyle = "rgba(90,140,220,0.07)"; ctx.lineWidth = 1;
            for (var k = 0; k <= 24; k++) { var x = k / 24 * W; ctx.beginPath(); ctx.moveTo(x, H * 0.55); ctx.lineTo(W / 2 + (x - W / 2) * 3, H); ctx.stroke() }
            for (k = 1; k < 8; k++) { var y = H * 0.55 + Math.pow(k / 8, 1.8) * H * 0.45; ctx.beginPath(); ctx.moveTo(0, y); ctx.lineTo(W, y); ctx.stroke() }
            drawLogo(t, this);
            ctx.save(); ctx.globalCompositeOperation = "lighter";
            for (var q = 0; q < ribbons.length; q++) {
                var r = ribbons[q], N = 90, top = [], bot = [];
                for (var i2 = 0; i2 <= N; i2++) {
                    var u = i2 / N, px = -W * 0.1 + u * W * 1.2;
                    var c = H * (r.y + Math.sin(u * 3 + t * r.sp + r.ph) * r.amp + Math.sin(u * 7 - t * r.sp * 1.3) * r.amp * 0.3);
                    var half = H * r.w * Math.sin(u * r.tw * Math.PI + t * r.sp * 2 + r.ph);    // the twist: width goes through zero
                    top.push([px, c - half]); bot.push([px, c + half]);
                }
                var lg = ctx.createLinearGradient(0, 0, W, 0);
                lg.addColorStop(0, "hsla(" + r.hue + ",90%,65%,0)"); lg.addColorStop(0.3, "hsla(" + r.hue + ",90%,65%,0.16)");
                lg.addColorStop(0.7, "hsla(" + (r.hue + 30) + ",90%,70%,0.16)"); lg.addColorStop(1, "hsla(" + (r.hue + 30) + ",90%,70%,0)");
                ctx.fillStyle = lg; ctx.beginPath(); ctx.moveTo(top[0][0], top[0][1]);
                for (i2 = 0; i2 <= N; i2++) ctx.lineTo(top[i2][0], top[i2][1]);
                for (i2 = N; i2 >= 0; i2--) ctx.lineTo(bot[i2][0], bot[i2][1]);
                ctx.closePath(); ctx.fill();
                // the bright glass edges
                var edges = [top, bot];
                for (var e = 0; e < 2; e++) {
                    ctx.strokeStyle = e ? "hsla(" + (r.hue + 30) + ",100%,80%,0.45)" : "rgba(255,255,255,0.55)"; ctx.lineWidth = e ? 1 : 1.6;
                    ctx.beginPath(); for (i2 = 0; i2 <= N; i2++) { if (i2) ctx.lineTo(edges[e][i2][0], edges[e][i2][1]); else ctx.moveTo(edges[e][0][0], edges[e][0][1]) } ctx.stroke();
                }
                // a neon thread through the middle
                ctx.strokeStyle = "hsla(" + r.hue + ",100%,70%,0.35)"; ctx.lineWidth = 2.5; ctx.shadowColor = "hsl(" + r.hue + ",100%,65%)"; ctx.shadowBlur = 12;
                ctx.beginPath(); for (i2 = 0; i2 <= N; i2++) { var my = (top[i2][1] + bot[i2][1]) / 2; if (i2) ctx.lineTo(top[i2][0], my); else ctx.moveTo(top[0][0], my) } ctx.stroke();
                ctx.shadowBlur = 0;
            }
            ctx.restore();
        }
    };

    var SCENES = { bubbles: Bubbles, aurora: Aurora, jelly: Jelly, ribbons: Ribbons };

    function drawLogo(t, sc) {
        if (!showLogo || !drawLogoFn) return;
        var s = Math.min(W, H) * 0.22;
        var x = W / 2 + Math.sin(t * 0.13) * W * 0.06, y = H * sc.logoY + Math.sin(t * 0.21) * H * 0.03;
        var g = ctx.createRadialGradient(x, y, 0, x, y, s * 1.1);
        g.addColorStop(0, "rgba(" + sc.halo + ",0.30)"); g.addColorStop(1, "rgba(" + sc.halo + ",0)");
        ctx.fillStyle = g; ctx.beginPath(); ctx.arc(x, y, s * 1.1, 0, 6.283); ctx.fill();
        ctx.save(); ctx.globalAlpha = 0.92; ctx.translate(x, y); ctx.rotate(Math.sin(t * 0.17) * 0.06);
        drawLogoFn(ctx, -s / 2, -s / 2, s); ctx.restore();
    }

    return {
        setScene: function (name) {
            if (name === "random") { var all = Object.keys(SCENES); name = all[Math.floor(Math.random() * all.length)] }
            if (!SCENES[name]) name = "bubbles";
            scene = name; if (W) SCENES[name].start();
            return name;
        },
        scene: function () { return scene },
        setAmount: function (n) { amount = Math.max(10, Math.min(100, n)); if (W) SCENES[scene].amount() },
        setLogo: function (on) { showLogo = !!on },
        draw: function (c, w, h, dt) {
            ctx = c; dt = Math.min(0.1, Math.max(0, dt || 0));
            if (w !== W || h !== H) { W = w; H = h; SCENES[scene].start() }
            T += dt;
            ctx.save(); ctx.globalAlpha = 1; ctx.globalCompositeOperation = "source-over";
            SCENES[scene].draw(T, dt);
            ctx.restore();
        }
    };
}
