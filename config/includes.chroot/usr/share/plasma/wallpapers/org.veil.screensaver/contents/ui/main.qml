// Undertow Scenes as a wallpaper: used behind the lock screen so it shows the same moving
// scene as the screensaver. (It works as a desktop wallpaper too, but uses more power.)
import QtQuick
import org.kde.plasma.plasmoid

WallpaperItem {
    id: root
    Rectangle { anchors.fill: parent; color: "black" }
    SceneView {
        anchors.fill: parent
        scene: root.configuration.Scene || "bubbles"
        amount: root.configuration.Amount || 55
        logo: root.configuration.Logo !== false
    }
}
