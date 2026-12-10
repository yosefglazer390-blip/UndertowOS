// One of Undertow's moving scenes, filling its parent. Used by the screensaver window and
// by the lock screen. The drawing is in ../code/scenes.js (shared with the web preview).
// To stay smooth on modest computers it draws at most 1280 pixels wide and scales up.
import QtQuick
import "../code/scenes.js" as Scenes

Item {
    id: view
    property string scene: "bubbles"
    property int amount: 55
    property bool logo: true
    property bool running: true

    readonly property string logoUrl: Qt.resolvedUrl("../images/logo.png")
    property var saver: null
    readonly property real quality: width > 0 ? Math.min(1, 1280 / width) : 1

    onSceneChanged: if (saver) saver.setScene(scene)
    onAmountChanged: if (saver) saver.setAmount(amount)
    onLogoChanged: if (saver) saver.setLogo(logo)

    Canvas {
        id: canvas
        width: Math.max(1, Math.round(view.width * view.quality))
        height: Math.max(1, Math.round(view.height * view.quality))
        scale: 1 / view.quality
        transformOrigin: Item.TopLeft
        smooth: true
        renderStrategy: Canvas.Cooperative
        property real last: 0
        Component.onCompleted: {
            loadImage(view.logoUrl)
            view.saver = Scenes.createSaver(function (ctx, x, y, s) {
                if (canvas.isImageLoaded(view.logoUrl)) ctx.drawImage(view.logoUrl, x, y, s, s)
            })
            view.saver.setScene(view.scene); view.saver.setAmount(view.amount); view.saver.setLogo(view.logo)
        }
        onPaint: {
            if (!view.saver) return
            var now = Date.now(), dt = last ? (now - last) / 1000 : 0.033
            last = now
            view.saver.draw(getContext("2d"), width, height, dt)
        }
    }
    // about 30 frames a second, only while it can be seen
    Timer {
        interval: 33; repeat: true
        running: view.running && view.visible && view.width > 0
        onTriggered: canvas.requestPaint()
        onRunningChanged: canvas.last = 0
    }
}
