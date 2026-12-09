// Mesocyclone: Undertow's weather app (launcher: mesocyclone-app). Everything it shows comes
// from the `mesocyclone` helper, which fetches it over Tor. The small desktop card is the
// separate "Mesocyclone" widget (org.veil.mesocyclone.widget).
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation
    Plasmoid.icon: "org.veil.mesocyclone"

    readonly property color text1: "#f2f7fb"
    readonly property color text2: "#b9cad8"
    readonly property color aqua: "#38e3d6"

    // ---- state ----
    property var w: null            // the forecast (JSON from `mesocyclone weather`)
    property var places: []
    property int current: 0
    property string units: "f"
    property bool loading: false
    property string error: ""
    property bool needPlace: false
    property int torPct: 0
    property string torState: ""
    property bool adding: false     // the place search is open
    property var results: []
    property bool searching: false
    property bool alertOpen: false
    property real nowSecs: Date.now() / 1000

    readonly property var cur: w && w.current ? w.current : null
    readonly property var today: w && w.daily && w.daily.length ? w.daily[0] : null
    readonly property string tu: w && w.units ? w.units.temp : (units === "f" ? "°F" : "°C")

    // ---- helpers ----
    property int seq: 0
    property var callbacks: ({})
    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            var cb = root.callbacks[source]
            delete root.callbacks[source]
            disconnectSource(source)
            if (cb) cb(data["stdout"] || "")
        }
    }
    function run(cmd, cb) {
        seq += 1
        var src = cmd + " #" + seq
        if (cb) callbacks[src] = cb
        exec.connectSource(src)
    }
    function q(v) { return "'" + String(v).replace(/'/g, "'\\''") + "'" }
    function parse(out) { try { return JSON.parse(out) } catch (e) { return null } }

    function deg(v) { return v === null || v === undefined ? "–" : Math.round(v) + "°" }
    function hourLabel(iso) {          // "2026-12-09T15:00" → "3 PM" (the place's own time)
        var h = parseInt(iso.slice(11, 13))
        return (h % 12 === 0 ? 12 : h % 12) + (h < 12 ? " AM" : " PM")
    }
    function clockLabel(iso) {
        if (!iso) return "–"
        var h = parseInt(iso.slice(11, 13)), m = iso.slice(14, 16)
        return (h % 12 === 0 ? 12 : h % 12) + ":" + m + (h < 12 ? " AM" : " PM")
    }
    function dayLabel(iso, i) {
        if (i === 0) return "Today"
        var d = new Date(parseInt(iso.slice(0, 4)), parseInt(iso.slice(5, 7)) - 1, parseInt(iso.slice(8, 10)))
        return ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][d.getDay()]
    }
    function compass(d) {
        if (d === null || d === undefined) return ""
        return ["N", "NNE", "NE", "ENE", "E", "ESE", "SE", "SSE", "S", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW"][Math.round(d / 22.5) % 16]
    }
    function ago(t) {
        var m = Math.round((nowSecs - t) / 60)
        return m < 1 ? "just now" : m === 1 ? "1 minute ago" : m < 60 ? m + " minutes ago" : Math.round(m / 60) + " h ago"
    }
    function placeName(p) { return p ? p.name + (p.admin ? ", " + p.admin : (p.country ? ", " + p.country : "")) : "" }

    // the sky behind everything, from the weather
    readonly property var sky: {
        if (!cur) return ["#16324f", "#0a1a2b"]
        var c = cur.code, d = cur.isDay
        if (c >= 95) return ["#3a2f5c", "#120f24"]
        if (c >= 51 && c <= 67 || c >= 80 && c <= 82) return d ? ["#4a6078", "#1d2a38"] : ["#1e2a3a", "#0a1018"]
        if (c >= 71 && c <= 77 || c === 85 || c === 86) return d ? ["#8fa6bf", "#4a5d72"] : ["#2a3a52", "#101826"]
        if (c === 45 || c === 48) return d ? ["#7b8b9b", "#3c4856"] : ["#273240", "#10161e"]
        if (c === 3) return d ? ["#5d7690", "#2b3a4b"] : ["#1c2838", "#0b111a"]
        return d ? ["#2f8fd8", "#0f4a86"] : ["#0e1f45", "#040a1c"]
    }
    readonly property string weather: {
        if (!cur) return "clear"
        var c = cur.code
        if (c >= 95) return "storm"
        if (c >= 51 && c <= 67 || c >= 80 && c <= 82) return "rain"
        if (c >= 71 && c <= 77 || c === 85 || c === 86) return "snow"
        if (c === 45 || c === 48) return "fog"
        if (c === 2 || c === 3) return "clouds"
        return cur.isDay ? "clear" : "night"
    }

    // ---- talking to the helper ----
    function loadPlaces() {
        run("mesocyclone places", function (out) {
            var d = parse(out); if (!d) return
            root.places = d.places; root.current = d.current; root.units = d.units
        })
    }
    function load(refresh) {
        loading = true
        torWatch.start()
        run("mesocyclone weather" + (refresh ? " --refresh" : ""), function (out) {
            root.loading = false
            torWatch.stop()
            var d = parse(out)
            if (!d) { root.error = "Couldn't read the forecast."; return }
            root.needPlace = !!d.needPlace
            if (d.ok) { root.w = d; root.error = d.stale ? d.error : "" }
            else { root.error = d.error || ""; if (d.needPlace) root.adding = true }
        })
    }
    function search(text) {
        if (!text.trim().length) return
        searching = true; results = []
        torWatch.start()
        run("mesocyclone search " + q(text.trim()), function (out) {
            root.searching = false
            if (!root.loading) torWatch.stop()
            var d = parse(out)
            if (!d || !d.ok) { root.error = d ? d.error : "Couldn't search."; return }
            root.error = ""
            root.results = d.results
        })
    }
    function choose(p) {
        run("mesocyclone place-add " + q(JSON.stringify(p)), function () {
            root.adding = false; root.results = []; root.w = null
            root.loadPlaces(); root.load(false)
        })
    }
    function usePlace(i) { run("mesocyclone place-use " + i, function () { root.w = null; root.loadPlaces(); root.load(false) }) }
    function removePlace(i) { run("mesocyclone place-remove " + i, function () { root.loadPlaces(); root.load(false) }) }
    function setUnits(u) { units = u; run("mesocyclone units " + u, function () { root.load(false) }) }

    Timer {   // while waiting, show how far Tor has got
        id: torWatch
        interval: 1000; repeat: true; triggeredOnStart: true
        onTriggered: root.run("mesocyclone status", function (out) {
            var d = root.parse(out); if (!d) return
            root.torState = d.tor; root.torPct = d.progress || 0
        })
    }
    Timer { interval: 5 * 60 * 1000; running: true; repeat: true; onTriggered: root.load(false) }
    Timer { interval: 30000; running: true; repeat: true; onTriggered: root.nowSecs = Date.now() / 1000 }
    Component.onCompleted: { loadPlaces(); load(false) }

    // ---------------- pieces ----------------
    component Glass: Rectangle {
        radius: 14
        color: Qt.rgba(0.04, 0.08, 0.13, 0.42)
        border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.22)
        Rectangle {
            x: 1; y: 1; width: parent.width - 2; height: Math.min(36, parent.height / 3); radius: parent.radius - 1
            gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0.16) } GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 0) } }
        }
    }
    component Pill: MouseArea {
        id: pl
        property string label
        property bool on: false
        implicitWidth: plt.implicitWidth + 26; implicitHeight: 30
        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        Accessible.role: Accessible.Button; Accessible.name: label
        Rectangle {
            anchors.fill: parent; radius: height / 2
            border.width: 1; border.color: pl.on ? "#bff6ff" : Qt.rgba(1, 1, 1, pl.containsMouse ? 0.45 : 0.25)
            gradient: Gradient {
                GradientStop { position: 0; color: pl.on ? "#7fe9ff" : Qt.rgba(1, 1, 1, pl.containsMouse ? 0.28 : 0.16) }
                GradientStop { position: 0.5; color: pl.on ? "#2aa9c4" : Qt.rgba(1, 1, 1, 0.08) }
                GradientStop { position: 1; color: pl.on ? "#1c7f98" : Qt.rgba(0, 0, 0, 0.12) }
            }
        }
        PlasmaComponents.Label { id: plt; anchors.centerIn: parent; text: pl.label; color: pl.on ? "#03202c" : root.text1; font.weight: Font.DemiBold }
    }
    component Detail: Glass {
        id: dt
        property string label
        property string value
        property string sub: ""
        property string icon: ""
        implicitHeight: 92
        ColumnLayout {
            anchors.fill: parent; anchors.margins: 12; spacing: 2
            RowLayout {
                spacing: 6
                Kirigami.Icon { visible: dt.icon.length > 0; source: dt.icon; isMask: true; color: root.text2; Layout.preferredWidth: 16; Layout.preferredHeight: 16 }
                PlasmaComponents.Label { text: dt.label.toUpperCase(); color: root.text2; font.pixelSize: 11; font.letterSpacing: 1 }
            }
            PlasmaComponents.Label { text: dt.value; color: root.text1; font.pixelSize: 24; font.weight: Font.DemiBold }
            PlasmaComponents.Label { visible: dt.sub.length > 0; text: dt.sub; color: root.text2; font.pixelSize: 12; elide: Text.ElideRight; Layout.fillWidth: true }
        }
    }

    // ---------------- window ----------------
    fullRepresentation: Item {
        id: win
        Layout.preferredWidth: 1000
        Layout.preferredHeight: 780
        Layout.minimumWidth: 860
        Layout.minimumHeight: 700

        // the sky
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0; color: root.sky[0]; Behavior on color { ColorAnimation { duration: 800 } } }
                GradientStop { position: 1; color: root.sky[1]; Behavior on color { ColorAnimation { duration: 800 } } }
            }
        }
        SkyLayer { anchors.fill: parent; weather: root.weather; running: win.visible }
        // the mesocyclone itself: a slow, faint swirl in the corner
        Swirl { width: 520; height: 520; x: parent.width - 330; y: -230; opacity: 0.16; running: win.visible }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 14

            // ---- top bar: place, units, refresh ----
            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Swirl { Layout.preferredWidth: 34; Layout.preferredHeight: 34; running: root.loading || root.searching; opacity: 0.95 }
                PlasmaComponents.Label { text: "Mesocyclone"; color: root.text1; font.pixelSize: 20; font.weight: Font.DemiBold }
                Item { Layout.preferredWidth: 10 }
                Repeater {
                    model: root.places
                    Pill {
                        id: placePill
                        required property var modelData
                        required property int index
                        label: modelData.name
                        on: index === root.current
                        onClicked: root.usePlace(index)
                        PlasmaComponents.ToolTip { text: root.placeName(placePill.modelData); visible: placePill.containsMouse }
                    }
                }
                Pill { label: root.places.length ? "Places…" : "Add a place"; onClicked: root.adding = !root.adding }
                Item { Layout.fillWidth: true }
                Pill { label: "°F"; on: root.units === "f"; onClicked: root.setUnits("f") }
                Pill { label: "°C"; on: root.units === "c"; onClicked: root.setUnits("c") }
                PlasmaComponents.ToolButton {
                    icon.name: "view-refresh"
                    enabled: !root.loading && root.places.length > 0
                    onClicked: root.load(true)
                    PlasmaComponents.ToolTip { text: "Get the latest forecast" }
                }
            }

            // ---- adding a place ----
            Glass {
                visible: root.adding
                Layout.fillWidth: true
                Layout.preferredHeight: addCol.implicitHeight + 24
                ColumnLayout {
                    id: addCol
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 12
                    spacing: 8
                    PlasmaComponents.Label {
                        visible: root.places.length === 0
                        text: "Welcome to Mesocyclone. Which place's weather would you like? (Mesocyclone never looks up where you are: you choose.)"
                        color: root.text1; wrapMode: Text.WordWrap; Layout.fillWidth: true
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        PlasmaComponents.TextField {
                            id: findField
                            Layout.fillWidth: true
                            placeholderText: "Type a city or town, then press Enter"
                            onAccepted: root.search(text)
                            Component.onCompleted: forceActiveFocus()
                        }
                        PlasmaComponents.Button { text: "Search"; enabled: !root.searching; onClicked: root.search(findField.text) }
                    }
                    // your saved places, with a way to forget each
                    Flow {
                        visible: root.places.length > 0
                        Layout.fillWidth: true
                        spacing: 6
                        Repeater {
                            model: root.places
                            Rectangle {
                                id: saved
                                required property var modelData
                                required property int index
                                width: sRow.implicitWidth + 16; height: 30; radius: 15
                                color: Qt.rgba(1, 1, 1, 0.12); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.25)
                                Row {
                                    id: sRow
                                    anchors.centerIn: parent; spacing: 6
                                    PlasmaComponents.Label { text: root.placeName(saved.modelData); color: root.text1; anchors.verticalCenter: parent.verticalCenter }
                                    PlasmaComponents.ToolButton {
                                        icon.name: "edit-delete-remove"; width: 24; height: 24
                                        anchors.verticalCenter: parent.verticalCenter
                                        onClicked: root.removePlace(saved.index)
                                        PlasmaComponents.ToolTip { text: "Forget this place" }
                                    }
                                }
                            }
                        }
                    }
                    Repeater {
                        model: root.results
                        MouseArea {
                            id: res
                            required property var modelData
                            Layout.fillWidth: true; Layout.preferredHeight: 34
                            hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: root.choose(modelData)
                            Rectangle { anchors.fill: parent; radius: 8; color: res.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : "transparent" }
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 10; spacing: 8
                                Kirigami.Icon { source: "mark-location"; isMask: true; color: root.aqua; Layout.preferredWidth: 16; Layout.preferredHeight: 16 }
                                PlasmaComponents.Label { text: res.modelData.name; color: root.text1; font.weight: Font.DemiBold }
                                PlasmaComponents.Label { text: [res.modelData.admin, res.modelData.country].filter(x => x).join(", "); color: root.text2; Layout.fillWidth: true; elide: Text.ElideRight }
                            }
                        }
                    }
                    PlasmaComponents.Label {
                        visible: root.searching
                        text: root.torState === "starting" ? "Connecting through Tor… " + root.torPct + "%" : "Searching through Tor…"
                        color: root.text2
                    }
                }
            }

            // ---- status: connecting, problems ----
            PlasmaComponents.Label {
                visible: (root.loading && !root.w) || root.error.length > 0
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                color: root.error.length ? "#ffd75a" : root.text2
                text: root.error.length ? root.error
                      : (root.torState === "starting" ? "Connecting through Tor… " + root.torPct + "%  (the first time takes up to a minute)" : "Getting the forecast through Tor…")
            }

            // ---- alerts (US: National Weather Service) ----
            Repeater {
                model: root.w && root.w.alerts ? root.w.alerts : []
                MouseArea {
                    id: al
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredHeight: alCol.implicitHeight + 20
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.alertOpen = !root.alertOpen
                    readonly property bool severe: modelData.severity === "Extreme" || modelData.severity === "Severe"
                    Rectangle {
                        anchors.fill: parent; radius: 12
                        border.width: 1; border.color: al.severe ? "#ff8a7a" : "#ffd27a"
                        gradient: Gradient {
                            GradientStop { position: 0; color: al.severe ? "#cc3a2a" : "#b8861f" }
                            GradientStop { position: 1; color: al.severe ? "#7a1a12" : "#6e4c0c" }
                        }
                    }
                    ColumnLayout {
                        id: alCol
                        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 10
                        spacing: 4
                        RowLayout {
                            Kirigami.Icon { source: "dialog-warning"; Layout.preferredWidth: 22; Layout.preferredHeight: 22 }
                            PlasmaComponents.Label { text: al.modelData.event; color: "white"; font.weight: Font.Bold; font.pixelSize: 15 }
                            PlasmaComponents.Label { text: al.modelData.headline; color: "#ffe8e0"; elide: Text.ElideRight; Layout.fillWidth: true }
                            PlasmaComponents.Label { text: root.alertOpen ? "▴" : "▾"; color: "white" }
                        }
                        PlasmaComponents.Label {
                            visible: root.alertOpen
                            text: al.modelData.desc + (al.modelData.instruction ? "\n\n" + al.modelData.instruction : "")
                            color: "#fff3ee"; wrapMode: Text.WordWrap; Layout.fillWidth: true
                        }
                    }
                }
            }

            // ---- now ----
            RowLayout {
                visible: !!root.cur
                Layout.fillWidth: true
                spacing: 24
                WeatherIcon {
                    Layout.preferredWidth: 150; Layout.preferredHeight: 150
                    code: root.cur ? root.cur.code : 0; isDay: root.cur ? root.cur.isDay : true
                }
                ColumnLayout {
                    spacing: 0
                    PlasmaComponents.Label { text: root.placeName(root.w ? root.w.place : null); color: root.text2; font.pixelSize: 16 }
                    RowLayout {
                        spacing: 4
                        PlasmaComponents.Label { text: root.cur ? Math.round(root.cur.temp) : ""; color: root.text1; font.pixelSize: 96; font.weight: Font.Light }
                        PlasmaComponents.Label { text: root.tu; color: root.text2; font.pixelSize: 32; Layout.alignment: Qt.AlignTop; Layout.topMargin: 18 }
                    }
                    PlasmaComponents.Label { text: root.cur ? root.cur.cond : ""; color: root.text1; font.pixelSize: 24 }
                    PlasmaComponents.Label {
                        text: root.cur && root.today ? "Feels like " + root.deg(root.cur.feels) + "  ·  High " + root.deg(root.today.hi) + "  ·  Low " + root.deg(root.today.lo) : ""
                        color: root.text2; font.pixelSize: 15
                    }
                }
                Item { Layout.fillWidth: true }
                // details, two columns
                GridLayout {
                    columns: 3; columnSpacing: 10; rowSpacing: 10
                    Layout.preferredWidth: 420
                    Detail { Layout.fillWidth: true; icon: "weather-windy"; label: "Wind"; value: root.cur ? Math.round(root.cur.wind) + " " + root.w.units.wind : "–"
                             sub: root.cur ? root.compass(root.cur.windDir) + (root.cur.gusts ? ", gusts " + Math.round(root.cur.gusts) : "") : "" }
                    Detail { Layout.fillWidth: true; icon: "weather-showers"; label: "Humidity"; value: root.cur ? Math.round(root.cur.humidity) + "%" : "–"
                             sub: root.cur && root.cur.dew !== null ? "Dew point " + root.deg(root.cur.dew) : "" }
                    Detail { Layout.fillWidth: true; icon: "weather-clear"; label: "UV index"; value: root.cur && root.cur.uv !== null ? Math.round(root.cur.uv) : "–"
                             sub: !root.cur || root.cur.uv === null ? "" : root.cur.uv < 3 ? "Low" : root.cur.uv < 6 ? "Moderate" : root.cur.uv < 8 ? "High" : "Very high" }
                    Detail { Layout.fillWidth: true; icon: "weather-few-clouds"; label: "Pressure"; value: root.cur ? (root.units === "f" ? (root.cur.pressure * 0.02953).toFixed(2) + " in" : Math.round(root.cur.pressure) + " hPa") : "–" }
                    Detail { Layout.fillWidth: true; icon: "view-visible"; label: "Visibility"; value: root.cur && root.cur.visibility !== null ? (root.units === "f" ? Math.round(root.cur.visibility / 1609) + " mi" : Math.round(root.cur.visibility / 1000) + " km") : "–" }
                    Detail { Layout.fillWidth: true; icon: "weather-clear"; label: "Sun"; value: root.today ? root.clockLabel(root.today.sunrise) : "–"; sub: root.today ? "sets " + root.clockLabel(root.today.sunset) : "" }
                }
            }

            // ---- the next 24 hours ----
            Glass {
                visible: !!root.cur
                Layout.fillWidth: true
                Layout.preferredHeight: 132
                ListView {
                    id: hours
                    anchors.fill: parent; anchors.margins: 10
                    orientation: ListView.Horizontal
                    spacing: 6
                    clip: true
                    model: root.w ? root.w.hourly : []
                    QQC2.ScrollBar.horizontal: QQC2.ScrollBar { policy: QQC2.ScrollBar.AsNeeded }
                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        width: 66; height: hours.height - 8
                        radius: 10
                        color: index === 0 ? Qt.rgba(1, 1, 1, 0.14) : "transparent"
                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 4; spacing: 2
                            PlasmaComponents.Label { text: index === 0 ? "Now" : root.hourLabel(modelData.t); color: root.text2; font.pixelSize: 12; Layout.alignment: Qt.AlignHCenter }
                            WeatherIcon { code: modelData.code; isDay: modelData.isDay; Layout.preferredWidth: 42; Layout.preferredHeight: 42; Layout.alignment: Qt.AlignHCenter }
                            PlasmaComponents.Label { text: root.deg(modelData.temp); color: root.text1; font.pixelSize: 16; font.weight: Font.DemiBold; Layout.alignment: Qt.AlignHCenter }
                            PlasmaComponents.Label { text: modelData.pop ? modelData.pop + "%" : " "; color: "#8fd8ff"; font.pixelSize: 11; Layout.alignment: Qt.AlignHCenter }
                        }
                    }
                }
            }

            // ---- the week ----
            Glass {
                visible: !!root.cur
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 7 * 30 + 24
                readonly property real weekLo: root.w ? Math.min.apply(null, root.w.daily.map(d => d.lo)) : 0
                readonly property real weekHi: root.w ? Math.max.apply(null, root.w.daily.map(d => d.hi)) : 1
                id: week
                ColumnLayout {
                    anchors.fill: parent; anchors.margins: 12; spacing: 0
                    Repeater {
                        model: root.w ? root.w.daily : []
                        RowLayout {
                            id: dayRow
                            required property var modelData
                            required property int index
                            Layout.fillWidth: true; Layout.fillHeight: true
                            spacing: 12
                            PlasmaComponents.Label { text: root.dayLabel(dayRow.modelData.date, dayRow.index); color: root.text1; font.pixelSize: 15; font.weight: Font.DemiBold; Layout.preferredWidth: 70 }
                            WeatherIcon { code: dayRow.modelData.code; isDay: true; Layout.preferredWidth: 26; Layout.preferredHeight: 26 }
                            PlasmaComponents.Label { text: dayRow.modelData.cond; color: root.text2; Layout.preferredWidth: 190; elide: Text.ElideRight }
                            PlasmaComponents.Label { text: dayRow.modelData.pop ? dayRow.modelData.pop + "% rain" : ""; color: "#8fd8ff"; font.pixelSize: 12; Layout.preferredWidth: 64 }
                            PlasmaComponents.Label { text: root.deg(dayRow.modelData.lo); color: root.text2; font.pixelSize: 15; horizontalAlignment: Text.AlignRight; Layout.preferredWidth: 40 }
                            // the day's range on the week's scale
                            Item {
                                Layout.fillWidth: true; Layout.preferredHeight: 8
                                Rectangle { anchors.fill: parent; radius: 4; color: Qt.rgba(0, 0, 0, 0.3) }
                                Rectangle {
                                    readonly property real span: Math.max(1, week.weekHi - week.weekLo)
                                    x: parent.width * (dayRow.modelData.lo - week.weekLo) / span
                                    width: Math.max(8, parent.width * (dayRow.modelData.hi - dayRow.modelData.lo) / span)
                                    height: parent.height; radius: 4
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0; color: "#5ec8ff" }
                                        GradientStop { position: 0.6; color: "#ffd84a" }
                                        GradientStop { position: 1; color: "#ff8a3d" }
                                    }
                                }
                            }
                            PlasmaComponents.Label { text: root.deg(dayRow.modelData.hi); color: root.text1; font.pixelSize: 15; font.weight: Font.DemiBold; Layout.preferredWidth: 40 }
                        }
                    }
                }
            }

            // ---- footer ----
            RowLayout {
                visible: !!root.w
                Layout.fillWidth: true
                Kirigami.Icon { source: "security-high"; Layout.preferredWidth: 14; Layout.preferredHeight: 14 }
                PlasmaComponents.Label {
                    text: root.w ? "Fetched over Tor (" + root.w.via + ") " + root.ago(root.w.updated) + "  ·  " + root.w.source : ""
                    color: root.text2; font.pixelSize: 12; Layout.fillWidth: true; elide: Text.ElideRight
                }
            }
            Item { visible: !root.w; Layout.fillHeight: true }
        }
    }
}
