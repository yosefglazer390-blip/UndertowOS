// Seashell Paint: Undertow's paint program, in the spirit of the classic Paint, with an
// Aero glass toolbar. Pencil, brush, spray can, eraser, fill, colour picker, text, lines and
// shapes; two colours (left and right mouse button); undo; zoom; open and save PNG, JPEG,
// BMP and more. Launcher: seashell-paint [FILE]. The drawing logic is in ../code/paint.js.
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import QtQuick.Dialogs
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support
import "../code/paint.js" as P

PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation
    Plasmoid.icon: "org.veil.paint"

    // ---- what you're drawing with ----
    property string tool: "brush"      // pencil brush spray eraser fill picker text line rect round ellipse
    property string lastTool: "brush"
    property color primary: "#000000"
    property color secondary: "#ffffff"
    property int brushSize: 6
    property string shapeFill: "outline" // outline | filled | both
    property real zoom: 1
    property int imgW: 1024
    property int imgH: 720
    property string filePath: ""
    property bool modified: false
    property point cursorAt: Qt.point(-1, -1)
    property var history: P.newHistory(30)
    property string note: ""

    readonly property color ink1: "#e8edf2"
    readonly property color ink2: "#a3b1c0"
    readonly property color accent: "#4a90d9"
    readonly property string fileName: filePath ? filePath.split("/").pop() : "Untitled"
    readonly property var swatches: ["#000000", "#7f7f7f", "#880015", "#ed1c24", "#ff7f27", "#fff200", "#22b14c", "#00a2e8", "#3f48cc", "#a349a4",
                                    "#ffffff", "#c3c3c3", "#b97a57", "#ffaec9", "#ffc90e", "#efe4b0", "#b5e61d", "#99d9ea", "#7092be", "#c8bfe7",
                                    "#0b2a3c", "#20a4c4", "#38e3d6", "#5cff9a", "#8660d6", "#ce527c", "#d67430", "#4a90d9"]
    readonly property var tools: [
        { id: "pencil", icon: "draw-freehand", label: "Pencil", key: "P" },
        { id: "brush", icon: "draw-brush", label: "Brush", key: "B" },
        { id: "spray", icon: "draw-watercolor", label: "Spray", key: "A" },
        { id: "eraser", icon: "draw-eraser", label: "Eraser", key: "E" },
        { id: "fill", icon: "fill-color", label: "Fill", key: "F" },
        { id: "picker", icon: "color-picker", label: "Picker", key: "I" },
        { id: "text", icon: "draw-text", label: "Text", key: "T" }
    ]
    readonly property var shapes: [
        { id: "line", icon: "draw-line", label: "Line", key: "L" },
        { id: "rect", icon: "draw-rectangle", label: "Rectangle", key: "R" },
        { id: "round", icon: "draw-rectangle", label: "Rounded", key: "U" },
        { id: "ellipse", icon: "draw-ellipse", label: "Ellipse", key: "O" }
    ]

    function flash(t) { note = t; noteTimer.restart() }
    Timer { id: noteTimer; interval: 3500; onTriggered: root.note = "" }

    // ---- running commands (opening a file passed to the launcher) ----
    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            disconnectSource(source)
            var f = (data["stdout"] || "").trim()
            if (source.indexOf("seashell-paint --take") === 0 && f.length) root.openPath(f)
        }
    }

    // ---- files ----
    function openPath(path) {
        filePath = path
        loader.source = ""
        loader.source = "file://" + path
    }
    function save(asNew) {
        if (!filePath || asNew) { saveDialog.open(); return }
        if (paperRef && paperRef.save(filePath)) { modified = false; flash("Saved " + fileName) }
        else flash("Couldn't save " + fileName)
    }
    property var paperRef: null
    property var pendingAfterSave: null
    function guard(action) {          // ask about unsaved changes first
        if (!modified) { action(); return }
        pendingAfterSave = action
        unsaved.open()
    }

    Image { id: loader; visible: false; asynchronous: true
        onStatusChanged: {
            if (status === Image.Ready && root.paperRef) {
                root.imgW = Math.max(1, sourceSize.width); root.imgH = Math.max(1, sourceSize.height)
                root.paperRef.startImage(source)
            } else if (status === Image.Error) root.flash("Couldn't open that picture.")
        }
    }

    FileDialog {
        id: openDialog
        title: "Open a picture"
        nameFilters: ["Pictures (*.png *.jpg *.jpeg *.bmp *.gif *.webp *.tif *.tiff)", "All files (*)"]
        onAccepted: root.openPath(decodeURIComponent(String(selectedFile).replace("file://", "")))
    }
    FileDialog {
        id: saveDialog
        title: "Save the picture"
        fileMode: FileDialog.SaveFile
        defaultSuffix: "png"
        nameFilters: ["PNG picture (*.png)", "JPEG picture (*.jpg *.jpeg)", "Bitmap (*.bmp)", "WebP picture (*.webp)"]
        onAccepted: {
            var p = decodeURIComponent(String(selectedFile).replace("file://", ""))
            if (!/\.(png|jpe?g|bmp|webp|tiff?)$/i.test(p)) p += ".png"
            root.filePath = p
            root.save(false)
            if (root.pendingAfterSave && !root.modified) { var a = root.pendingAfterSave; root.pendingAfterSave = null; a() }
        }
    }
    ColorDialog {
        id: colorDialog
        property bool forSecondary: false
        title: forSecondary ? "Choose colour 2" : "Choose colour 1"
        onAccepted: { if (forSecondary) root.secondary = selectedColor; else root.primary = selectedColor }
    }

    // ---------------- pieces ----------------
    component Glass: Rectangle {
        radius: 10
        border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.22)
        gradient: Gradient {
            GradientStop { position: 0; color: "#3a4552" }
            GradientStop { position: 0.08; color: "#252d37" }
            GradientStop { position: 1; color: "#141a21" }
        }
        Rectangle {
            x: 1; y: 1; width: parent.width - 2; height: Math.min(30, parent.height / 3); radius: parent.radius - 1
            gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0.16) } GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 0) } }
        }
    }
    component ToolKey: MouseArea {
        id: tk
        property string icon
        property string label
        property bool on: false
        property string tip: label
        implicitWidth: 46; implicitHeight: 52
        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        Accessible.role: Accessible.Button; Accessible.name: label; Accessible.checked: on
        PlasmaComponents.ToolTip { text: tk.tip; visible: tk.containsMouse }
        Rectangle {
            anchors.fill: parent; radius: 9
            scale: tk.pressed ? 0.95 : 1
            border.width: 1; border.color: tk.on ? "#bff0ff" : (tk.containsMouse ? Qt.rgba(1, 1, 1, 0.4) : "transparent")
            gradient: Gradient {
                GradientStop { position: 0; color: tk.on ? "#c4f1ff" : (tk.containsMouse ? Qt.rgba(1, 1, 1, 0.25) : "transparent") }
                GradientStop { position: 0.5; color: tk.on ? "#3fc8ff" : (tk.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent") }
                GradientStop { position: 0.51; color: tk.on ? "#2a90b8" : "transparent" }
                GradientStop { position: 1; color: tk.on ? "#38b0de" : "transparent" }
            }
        }
        ColumnLayout {
            anchors.centerIn: parent; spacing: 1
            Kirigami.Icon { source: tk.icon; Layout.preferredWidth: 24; Layout.preferredHeight: 24; Layout.alignment: Qt.AlignHCenter }
            PlasmaComponents.Label { text: tk.label; font.pixelSize: 10; color: tk.on ? "#03202c" : root.ink1; Layout.alignment: Qt.AlignHCenter
                                     elide: Text.ElideRight; Layout.maximumWidth: 44 }
        }
    }
    component GroupLabel: PlasmaComponents.Label { color: root.ink2; font.pixelSize: 10; Layout.alignment: Qt.AlignHCenter }
    component Divider: Rectangle { Layout.fillHeight: true; Layout.topMargin: 6; Layout.bottomMargin: 6; width: 1; color: Qt.rgba(1, 1, 1, 0.12) }

    // ---------------- the window ----------------
    fullRepresentation: Item {
        id: win
        Layout.preferredWidth: 1180
        Layout.preferredHeight: 800
        Layout.minimumWidth: 900
        Layout.minimumHeight: 600
        focus: true

        Rectangle { anchors.fill: parent; gradient: Gradient { GradientStop { position: 0; color: "#1b232d" } GradientStop { position: 1; color: "#0c1016" } } }

        // keyboard
        Shortcut { sequence: StandardKey.Undo; onActivated: paper.undo() }
        Shortcut { sequences: [StandardKey.Redo, "Ctrl+Y"]; onActivated: paper.redo() }
        Shortcut { sequence: StandardKey.Save; onActivated: root.save(false) }
        Shortcut { sequence: "Ctrl+Shift+S"; onActivated: root.save(true) }
        Shortcut { sequence: StandardKey.Open; onActivated: root.guard(() => openDialog.open()) }
        Shortcut { sequence: StandardKey.New; onActivated: root.guard(() => newDialog.open()) }
        Shortcut { sequences: [StandardKey.ZoomIn, "Ctrl+="]; onActivated: root.zoom = Math.min(8, root.zoom * 1.25) }
        Shortcut { sequence: StandardKey.ZoomOut; onActivated: root.zoom = Math.max(0.1, root.zoom / 1.25) }
        Shortcut { sequence: "Ctrl+0"; onActivated: root.zoom = 1 }
        Shortcut { sequence: "X"; enabled: !textBox.visible; onActivated: { var c = root.primary; root.primary = root.secondary; root.secondary = c } }
        Repeater {
            model: root.tools.concat(root.shapes)
            Item { required property var modelData
                Shortcut { sequence: modelData.key; enabled: !textBox.visible; onActivated: root.tool = modelData.id } }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 8

            // ---- the glass toolbar ----
            Glass {
                Layout.fillWidth: true
                Layout.preferredHeight: 90
                RowLayout {
                    anchors.fill: parent; anchors.margins: 6; spacing: 8

                    // file
                    ColumnLayout {
                        spacing: 2
                        RowLayout {
                            spacing: 2
                            ToolKey { icon: "document-new"; label: "New"; onClicked: root.guard(() => newDialog.open()) }
                            ToolKey { icon: "document-open"; label: "Open"; onClicked: root.guard(() => openDialog.open()) }
                            ToolKey { icon: "document-save"; label: "Save"; tip: "Save (Ctrl+S). Ctrl+Shift+S: save as"; onClicked: root.save(false) }
                        }
                        GroupLabel { text: "Picture" }
                    }
                    Divider {}
                    ColumnLayout {
                        spacing: 2
                        RowLayout {
                            spacing: 2
                            ToolKey { icon: "edit-undo"; label: "Undo"; enabled: paper.canUndo; opacity: enabled ? 1 : 0.4; onClicked: paper.undo() }
                            ToolKey { icon: "edit-redo"; label: "Redo"; enabled: paper.canRedo; opacity: enabled ? 1 : 0.4; onClicked: paper.redo() }
                        }
                        GroupLabel { text: "Edit" }
                    }
                    Divider {}
                    // tools
                    ColumnLayout {
                        spacing: 2
                        RowLayout {
                            spacing: 2
                            Repeater {
                                model: root.tools
                                ToolKey { required property var modelData
                                    icon: modelData.icon; label: modelData.label; tip: modelData.label + " (" + modelData.key + ")"
                                    on: root.tool === modelData.id; onClicked: root.tool = modelData.id }
                            }
                        }
                        GroupLabel { text: "Tools" }
                    }
                    Divider {}
                    // shapes
                    ColumnLayout {
                        spacing: 2
                        RowLayout {
                            spacing: 2
                            Repeater {
                                model: root.shapes
                                ToolKey { required property var modelData
                                    icon: modelData.icon; label: modelData.label; tip: modelData.label + " (" + modelData.key + "). Hold Shift for straight lines, squares and circles"
                                    on: root.tool === modelData.id; onClicked: root.tool = modelData.id }
                            }
                            ColumnLayout {
                                spacing: 2
                                Repeater {
                                    model: [["outline", "Outline"], ["filled", "Filled"], ["both", "Both"]]
                                    PlasmaComponents.RadioButton {
                                        required property var modelData
                                        text: modelData[1]; checked: root.shapeFill === modelData[0]
                                        font.pixelSize: 10; onClicked: root.shapeFill = modelData[0]
                                    }
                                }
                            }
                        }
                        GroupLabel { text: "Shapes" }
                    }
                    Divider {}
                    // size
                    ColumnLayout {
                        spacing: 2
                        RowLayout {
                            Rectangle {   // a preview dot of the size
                                Layout.preferredWidth: 44; Layout.preferredHeight: 44; radius: 8; color: "#ffffff"
                                Rectangle { anchors.centerIn: parent; width: Math.min(40, Math.max(2, root.brushSize)); height: width; radius: width / 2; color: root.primary }
                            }
                            PlasmaComponents.Slider {
                                Layout.preferredWidth: 110
                                from: 1; to: 60; stepSize: 1; value: root.brushSize
                                onMoved: root.brushSize = value
                            }
                            PlasmaComponents.Label { text: root.brushSize + " px"; color: root.ink1; Layout.preferredWidth: 40 }
                        }
                        GroupLabel { text: "Size" }
                    }
                    Item { Layout.fillWidth: true }
                }
            }

            // ---- the picture ----
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 8
                color: "#2b333d"
                border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.5)
                clip: true

                Flickable {
                    id: view
                    anchors.fill: parent; anchors.margins: 1
                    contentWidth: Math.max(width, root.imgW * root.zoom + 60)
                    contentHeight: Math.max(height, root.imgH * root.zoom + 60)
                    boundsBehavior: Flickable.StopAtBounds
                    interactive: false          // the mouse draws; scroll bars and the wheel move
                    QQC2.ScrollBar.vertical: QQC2.ScrollBar { policy: QQC2.ScrollBar.AsNeeded }
                    QQC2.ScrollBar.horizontal: QQC2.ScrollBar { policy: QQC2.ScrollBar.AsNeeded }

                    WheelHandler {
                        acceptedModifiers: Qt.ControlModifier
                        onWheel: (w) => root.zoom = Math.max(0.1, Math.min(8, root.zoom * (w.angleDelta.y > 0 ? 1.15 : 1 / 1.15)))
                    }

                    Item {
                        id: sheetBox
                        width: root.imgW * root.zoom; height: root.imgH * root.zoom
                        x: Math.max(30, (view.width - width) / 2); y: Math.max(30, (view.height - height) / 2)
                        // the paper's shadow
                        Rectangle { anchors.fill: parent; anchors.margins: -1; anchors.topMargin: 3; anchors.leftMargin: 3; anchors.rightMargin: -5; anchors.bottomMargin: -7
                                    color: Qt.rgba(0, 0, 0, 0.45); radius: 2; z: -1 }
                        Item {
                            id: sheet
                            width: root.imgW; height: root.imgH
                            scale: root.zoom
                            transformOrigin: Item.TopLeft

                            Canvas {
                                id: paper
                                anchors.fill: parent
                                renderStrategy: Canvas.Immediate
                                renderTarget: Canvas.Image
                                property var ops: []
                                property bool canUndo: false
                                property bool canRedo: false
                                property string pendingImage: ""
                                Component.onCompleted: { root.paperRef = paper; clearTo(root.secondary, true); exec.connectSource("seashell-paint --take #1") }
                                function run(fn) { ops.push(fn); requestPaint() }
                                onPaint: {
                                    var c = getContext("2d")
                                    while (ops.length) ops.shift()(c)
                                }
                                function snapshot() {
                                    run(function (c) {
                                        root.history.push(c.getImageData(0, 0, root.imgW, root.imgH))
                                        paper.canUndo = root.history.canUndo(); paper.canRedo = root.history.canRedo()
                                    })
                                }
                                function restore(img) {
                                    if (!img) return
                                    run(function (c) { c.putImageData(img, 0, 0) })
                                    canUndo = root.history.canUndo(); canRedo = root.history.canRedo()
                                    root.modified = true
                                }
                                function undo() { restore(root.history.undo()) }
                                function redo() { restore(root.history.redo()) }
                                function clearTo(col, fresh) {
                                    run(function (c) {
                                        c.save(); c.globalCompositeOperation = "source-over"; c.fillStyle = col; c.fillRect(0, 0, root.imgW, root.imgH); c.restore()
                                        if (fresh) { root.history.reset(c.getImageData(0, 0, root.imgW, root.imgH)); paper.canUndo = false; paper.canRedo = false }
                                    })
                                }
                                function startImage(url) { pendingImage = url; loadImage(url) }
                                onImageLoaded: {
                                    if (!pendingImage || !isImageLoaded(pendingImage)) return
                                    var u = pendingImage; pendingImage = ""
                                    run(function (c) {
                                        c.fillStyle = "#ffffff"; c.fillRect(0, 0, root.imgW, root.imgH)
                                        c.drawImage(u, 0, 0)
                                        root.history.reset(c.getImageData(0, 0, root.imgW, root.imgH))
                                        paper.canUndo = false; paper.canRedo = false
                                    })
                                    root.modified = false
                                    root.zoom = Math.min(1, (view.width - 60) / root.imgW, (view.height - 60) / root.imgH)
                                    root.flash("Opened " + root.fileName)
                                }
                            }

                            // shape previews while dragging
                            Canvas {
                                id: preview
                                anchors.fill: parent
                                property var shape: null
                                onPaint: {
                                    var c = getContext("2d"); c.reset()
                                    if (shape) draw.shape(c, shape)
                                }
                            }

                            // the text tool's box
                            PlasmaComponents.TextField {
                                id: textBox
                                visible: false
                                property point at: Qt.point(0, 0)
                                x: at.x; y: at.y - height / 2
                                width: 280
                                font.pixelSize: Math.max(12, root.brushSize * 3)
                                placeholderText: "Type, then press Enter"
                                color: root.primary
                                onAccepted: {
                                    var t = text, p = at, sz = Math.max(12, root.brushSize * 3), col = root.primary
                                    if (t.length) {
                                        paper.run(function (c) { c.fillStyle = col; c.font = sz + "px 'Noto Sans'"; c.textBaseline = "middle"; c.fillText(t, p.x + 6, p.y) })
                                        paper.snapshot(); root.modified = true
                                    }
                                    text = ""; visible = false; win.forceActiveFocus()
                                }
                                Keys.onEscapePressed: { text = ""; visible = false; win.forceActiveFocus() }
                            }

                            // ---- drawing ----
                            QtObject {
                                id: draw
                                property var last: null
                                property var start: null
                                property color col: "#000000"
                                property color fillCol: "#ffffff"
                                property bool shift: false
                                function shape(c, s) {
                                    c.save()
                                    c.lineWidth = s.size; c.lineCap = "round"; c.lineJoin = "round"
                                    c.strokeStyle = s.col; c.fillStyle = s.fill === "filled" ? s.col : s.fillCol
                                    c.beginPath()
                                    if (s.kind === "line") {
                                        var e = s.shift ? P.snapLine(s.x0, s.y0, s.x1, s.y1) : [s.x1, s.y1]
                                        c.moveTo(s.x0, s.y0); c.lineTo(e[0], e[1]); c.stroke()
                                    } else {
                                        var b = P.box(s.x0, s.y0, s.x1, s.y1, s.shift)
                                        if (s.kind === "rect") c.rect(b.x, b.y, b.w, b.h)
                                        else if (s.kind === "round") c.roundedRect(b.x, b.y, b.w, b.h, Math.min(b.w, b.h) * 0.2, Math.min(b.w, b.h) * 0.2)
                                        else c.ellipse(b.x, b.y, b.w, b.h)
                                        if (s.fill !== "outline") c.fill()
                                        if (s.fill !== "filled") c.stroke()
                                    }
                                    c.restore()
                                }
                            }
                            Timer {   // the spray can keeps spraying while held
                                id: sprayTimer
                                interval: 30; repeat: true
                                onTriggered: {
                                    if (!draw.last) return
                                    var pts = P.sprayPoints(draw.last.x, draw.last.y, Math.max(4, root.brushSize * 2), Math.max(6, root.brushSize * 2)), col = draw.col
                                    paper.run(function (c) { c.fillStyle = col; for (var i = 0; i < pts.length; i++) c.fillRect(pts[i][0], pts[i][1], 1.3, 1.3) })
                                }
                            }
                            MouseArea {
                                id: pad
                                anchors.fill: parent
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                hoverEnabled: true
                                cursorShape: root.tool === "text" ? Qt.IBeamCursor : root.tool === "picker" || root.tool === "fill" ? Qt.PointingHandCursor : Qt.CrossCursor
                                onExited: root.cursorAt = Qt.point(-1, -1)
                                onPressed: (m) => {
                                    if (textBox.visible) { textBox.accepted(); return }
                                    var right = m.button === Qt.RightButton
                                    draw.col = root.tool === "eraser" ? (right ? root.primary : root.secondary) : (right ? root.secondary : root.primary)
                                    draw.fillCol = right ? root.primary : root.secondary
                                    draw.last = Qt.point(m.x, m.y); draw.start = Qt.point(m.x, m.y)
                                    draw.shift = (m.modifiers & Qt.ShiftModifier) !== 0
                                    var x = m.x, y = m.y, col = draw.col
                                    switch (root.tool) {
                                    case "fill":
                                        var rgba = P.toRgba(String(col))
                                        paper.run(function (c) {
                                            var img = c.getImageData(0, 0, root.imgW, root.imgH)
                                            if (P.floodFill(img, x, y, rgba, 32)) c.putImageData(img, 0, 0)
                                        })
                                        paper.snapshot(); root.modified = true
                                        break
                                    case "picker":
                                        paper.run(function (c) {
                                            var hex = P.pickColor(c.getImageData(0, 0, root.imgW, root.imgH), x, y)
                                            if (hex) { if (right) root.secondary = hex; else root.primary = hex }
                                            root.tool = root.lastTool
                                        })
                                        break
                                    case "text":
                                        textBox.at = Qt.point(x, y); textBox.visible = true; textBox.forceActiveFocus()
                                        break
                                    case "spray":
                                        sprayTimer.start(); sprayTimer.triggered()
                                        break
                                    case "pencil": case "brush": case "eraser":
                                        var w = root.tool === "pencil" ? Math.max(1, Math.round(root.brushSize / 3)) : root.tool === "eraser" ? root.brushSize * 2 : root.brushSize
                                        paper.run(function (c) { c.fillStyle = col; c.beginPath(); c.arc(x, y, w / 2, 0, Math.PI * 2); c.fill() })
                                        break
                                    }
                                }
                                onPositionChanged: (m) => {
                                    root.cursorAt = Qt.point(Math.floor(m.x), Math.floor(m.y))
                                    if (!pressed || !draw.last) return
                                    var x0 = draw.last.x, y0 = draw.last.y, x1 = m.x, y1 = m.y, col = draw.col
                                    switch (root.tool) {
                                    case "pencil": case "brush": case "eraser":
                                        var w = root.tool === "pencil" ? Math.max(1, Math.round(root.brushSize / 3)) : root.tool === "eraser" ? root.brushSize * 2 : root.brushSize
                                        var cap = root.tool === "eraser" ? "square" : "round"
                                        paper.run(function (c) {
                                            c.save(); c.strokeStyle = col; c.lineWidth = w; c.lineCap = cap; c.lineJoin = "round"
                                            c.beginPath(); c.moveTo(x0, y0); c.lineTo(x1, y1); c.stroke(); c.restore()
                                        })
                                        draw.last = Qt.point(x1, y1)
                                        break
                                    case "spray":
                                        draw.last = Qt.point(x1, y1)
                                        break
                                    case "line": case "rect": case "round": case "ellipse":
                                        preview.shape = { kind: root.tool, x0: draw.start.x, y0: draw.start.y, x1: x1, y1: y1, size: root.brushSize,
                                                          col: String(col), fillCol: String(draw.fillCol), fill: root.shapeFill, shift: (m.modifiers & Qt.ShiftModifier) !== 0 }
                                        preview.requestPaint()
                                        break
                                    }
                                }
                                onReleased: (m) => {
                                    sprayTimer.stop()
                                    if (["line", "rect", "round", "ellipse"].indexOf(root.tool) >= 0 && preview.shape) {
                                        var s = preview.shape
                                        paper.run(function (c) { draw.shape(c, s) })
                                        preview.shape = null; preview.requestPaint()
                                    }
                                    if (["pencil", "brush", "eraser", "spray", "line", "rect", "round", "ellipse"].indexOf(root.tool) >= 0) {
                                        paper.snapshot(); root.modified = true
                                    }
                                    draw.last = null
                                }
                            }
                        }
                    }
                }
            }

            // ---- colours, along the bottom like the classic ----
            Glass {
                Layout.fillWidth: true
                Layout.preferredHeight: 64
                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                    // colours
                    RowLayout {
                        spacing: 8
                        RowLayout {
                            spacing: 8
                            // colour 1 over colour 2, like the classic
                            Item {
                                Layout.preferredWidth: 50; Layout.preferredHeight: 50
                                Rectangle { x: 18; y: 18; width: 30; height: 30; radius: 5; color: root.secondary; border.width: 1; border.color: "#c8d2dc"
                                    MouseArea { anchors.fill: parent; onClicked: { colorDialog.forSecondary = true; colorDialog.selectedColor = root.secondary; colorDialog.open() }
                                        Accessible.role: Accessible.Button; Accessible.name: "Colour 2 (right mouse button)"; cursorShape: Qt.PointingHandCursor } }
                                Rectangle { x: 0; y: 0; width: 32; height: 32; radius: 5; color: root.primary; border.width: 2; border.color: "#ffffff"
                                    MouseArea { anchors.fill: parent; onClicked: { colorDialog.forSecondary = false; colorDialog.selectedColor = root.primary; colorDialog.open() }
                                        Accessible.role: Accessible.Button; Accessible.name: "Colour 1 (left mouse button)"; cursorShape: Qt.PointingHandCursor } }
                            }
                            Grid {
                                columns: 14; spacing: 3
                                Repeater {
                                    model: root.swatches
                                    MouseArea {
                                        id: chip
                                        required property var modelData
                                        width: 19; height: 19
                                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                                        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: (m) => { if (m.button === Qt.RightButton) root.secondary = modelData; else root.primary = modelData }
                                        Accessible.role: Accessible.Button; Accessible.name: "Colour " + modelData
                                        Rectangle {
                                            anchors.fill: parent; radius: 4; color: chip.modelData
                                            border.width: 1; border.color: chip.containsMouse ? "#ffffff" : Qt.rgba(0, 0, 0, 0.5)
                                            Rectangle { x: 2; y: 1; width: parent.width - 4; height: parent.height * 0.45; radius: 3
                                                gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0.45) } GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 0) } } }
                                        }
                                    }
                                }
                            }
                            ToolKey { icon: "color-management"; label: "More…"; tip: "Choose any colour"; onClicked: { colorDialog.forSecondary = false; colorDialog.selectedColor = root.primary; colorDialog.open() } }
                        }
                        PlasmaComponents.Label { text: "Left click: colour 1 · right click: colour 2 · X swaps them"; color: root.ink2; font.pixelSize: 11; Layout.leftMargin: 8 }
                    }
                    Item { Layout.fillWidth: true }
                }
            }

            // ---- status bar ----
            RowLayout {
                Layout.fillWidth: true
                spacing: 16
                PlasmaComponents.Label { text: root.fileName + (root.modified ? " •" : ""); color: root.ink1; font.weight: Font.DemiBold }
                PlasmaComponents.Label { text: root.imgW + " × " + root.imgH + " px"; color: root.ink2 }
                PlasmaComponents.Label { text: root.cursorAt.x >= 0 ? root.cursorAt.x + ", " + root.cursorAt.y : ""; color: root.ink2; Layout.preferredWidth: 80 }
                PlasmaComponents.Label { text: root.note; color: "#7fe9ff"; Layout.fillWidth: true; elide: Text.ElideRight }
                PlasmaComponents.ToolButton { icon.name: "zoom-out"; onClicked: root.zoom = Math.max(0.1, root.zoom / 1.25); PlasmaComponents.ToolTip { text: "Zoom out (Ctrl+−)" } }
                PlasmaComponents.Slider { from: 0.1; to: 8; value: root.zoom; Layout.preferredWidth: 140; onMoved: root.zoom = value }
                PlasmaComponents.ToolButton { icon.name: "zoom-in"; onClicked: root.zoom = Math.min(8, root.zoom * 1.25); PlasmaComponents.ToolTip { text: "Zoom in (Ctrl++, or Ctrl + scroll)" } }
                PlasmaComponents.Label { text: Math.round(root.zoom * 100) + "%"; color: root.ink1; Layout.preferredWidth: 44 }
            }
        }

        // ---- new picture ----
        QQC2.Popup {
            id: newDialog
            anchors.centerIn: parent
            modal: true
            padding: 18
            background: Glass {}
            contentItem: ColumnLayout {
                spacing: 10
                PlasmaComponents.Label { text: "New picture"; color: "white"; font.pixelSize: 18; font.weight: Font.DemiBold }
                Flow {
                    Layout.preferredWidth: 420; spacing: 6
                    Repeater {
                        model: [[800, 600], [1024, 720], [1280, 720], [1920, 1080], [1080, 1080], [600, 800]]
                        PlasmaComponents.Button { required property var modelData
                            text: modelData[0] + " × " + modelData[1]; onClicked: { wBox.value = modelData[0]; hBox.value = modelData[1] } }
                    }
                }
                RowLayout {
                    PlasmaComponents.Label { text: "Width"; color: root.ink1 }
                    QQC2.SpinBox { id: wBox; from: 16; to: 8000; value: 1024; editable: true }
                    PlasmaComponents.Label { text: "Height"; color: root.ink1 }
                    QQC2.SpinBox { id: hBox; from: 16; to: 8000; value: 720; editable: true }
                }
                RowLayout {
                    Layout.alignment: Qt.AlignRight
                    PlasmaComponents.Button { text: "Cancel"; onClicked: newDialog.close() }
                    PlasmaComponents.Button {
                        text: "Create"; highlighted: true
                        onClicked: {
                            root.imgW = wBox.value; root.imgH = hBox.value; root.filePath = ""; root.modified = false
                            paper.clearTo("#ffffff", true)
                            root.zoom = Math.min(1, (view.width - 60) / root.imgW, (view.height - 60) / root.imgH)
                            newDialog.close()
                        }
                    }
                }
            }
        }

        // ---- unsaved changes ----
        QQC2.Popup {
            id: unsaved
            anchors.centerIn: parent
            modal: true
            padding: 18
            background: Glass {}
            contentItem: ColumnLayout {
                spacing: 12
                PlasmaComponents.Label { text: "Save your changes to " + root.fileName + "?"; color: "white"; font.pixelSize: 16; font.weight: Font.DemiBold }
                RowLayout {
                    Layout.alignment: Qt.AlignRight
                    PlasmaComponents.Button { text: "Cancel"; onClicked: { root.pendingAfterSave = null; unsaved.close() } }
                    PlasmaComponents.Button { text: "Don't save"; onClicked: { unsaved.close(); var a = root.pendingAfterSave; root.pendingAfterSave = null; root.modified = false; if (a) a() } }
                    PlasmaComponents.Button {
                        text: "Save"; highlighted: true
                        onClicked: {
                            unsaved.close()
                            if (root.filePath) { root.save(false); var a = root.pendingAfterSave; root.pendingAfterSave = null; if (a && !root.modified) a() }
                            else saveDialog.open()      // continues after saving
                        }
                    }
                }
            }
        }
    }

    onToolChanged: if (tool !== "picker") lastTool = tool
}
