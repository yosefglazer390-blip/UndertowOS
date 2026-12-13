// Sonar: number formatting shared by the window and the gadget (copied by hook 0496).
.pragma library

function bytes(n) {
    n = n || 0
    if (n < 1024) return n + " B"
    var u = ["KB", "MB", "GB", "TB"], i = -1
    do { n /= 1024; i++ } while (n >= 1024 && i < u.length - 1)
    return (n >= 100 ? Math.round(n) : n.toFixed(1)) + " " + u[i]
}

function rate(n) { return bytes(n) + "/s" }

function uptime(s) {
    var d = Math.floor(s / 86400), h = Math.floor(s % 86400 / 3600), m = Math.floor(s % 3600 / 60)
    if (d) return d + (d === 1 ? " day, " : " days, ") + h + " h"
    if (h) return h + " h " + m + " min"
    return m + " min"
}

// keep the last `n` readings
function push(list, v, n) { var a = (list || []).slice(); a.push(v); while (a.length > n) a.shift(); return a }
