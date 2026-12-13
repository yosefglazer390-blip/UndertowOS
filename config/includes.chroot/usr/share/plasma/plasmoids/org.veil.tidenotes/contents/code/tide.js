// Talking to the Tide Notes helper (`tide-notes serve`) over 127.0.0.1 with its secret token.
// Shared by the Tide Notes window and the desktop sticky notes (copied by hook 0495).
.pragma library

var COLORS = {
    sea:   { c: "#3fc8ff", label: "Sea" },
    sand:  { c: "#ffd27a", label: "Sand" },
    coral: { c: "#ff8a7a", label: "Coral" },
    kelp:  { c: "#5cff9a", label: "Kelp" },
    lilac: { c: "#b48cff", label: "Lilac" },
    sky:   { c: "#9fd8ff", label: "Sky" }
}
var ORDER = ["sea", "sky", "kelp", "sand", "coral", "lilac"]

// call(conn, "/path", {..}, function (ok, data, httpCode) {}, poll)
function call(conn, path, body, cb, poll) {
    if (!conn || !conn.port) { if (cb) cb(false, { error: "not connected" }, 0); return }
    var x = new XMLHttpRequest()
    x.onreadystatechange = function () {
        if (x.readyState !== XMLHttpRequest.DONE) return
        var data = {}
        try { data = JSON.parse(x.responseText || "{}") } catch (e) { data = { error: "No answer from Tide Notes." } }
        if (cb) cb(x.status === 200, data, x.status)
    }
    x.open("POST", "http://127.0.0.1:" + conn.port + path)
    x.setRequestHeader("Content-Type", "application/json")
    x.setRequestHeader("X-Tide-Token", conn.token)
    if (poll) x.setRequestHeader("X-Tide-Poll", "1")
    x.send(JSON.stringify(body || {}))
}

function when(iso) {
    if (!iso) return ""
    var d = new Date(iso), now = new Date()
    var sameDay = d.toDateString() === now.toDateString()
    var y = new Date(now.getTime() - 86400000)
    if (sameDay) return "Today, " + Qt.formatTime(d, "h:mm ap")
    if (d.toDateString() === y.toDateString()) return "Yesterday"
    if (d.getFullYear() === now.getFullYear()) return Qt.formatDate(d, "d MMM")
    return Qt.formatDate(d, "d MMM yyyy")
}

function monthOf(iso) { return iso ? Qt.formatDate(new Date(iso), "MMMM yyyy") : "" }
