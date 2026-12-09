// Lagoon Mini Player: Lagoon's desktop player (the glassy "Aero" skin, LagoonBlob.qml).
// Add it from "Add Widgets…", or with "Mini player on desktop" in Lagoon Player.
// (LagoonMini.qml, the slim bar, is the player inside Lagoon's window and Shoreline.)
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    Plasmoid.icon: "multimedia-audio-player"
    toolTipMainText: "Lagoon Mini Player"
    // on the desktop: the player itself; in a panel: an icon that opens it
    readonly property bool desktopMode: Plasmoid.formFactor === PlasmaCore.Types.Planar || Plasmoid.formFactor === PlasmaCore.Types.MediaCenter
    preferredRepresentation: desktopMode ? fullRepresentation : compactRepresentation

    fullRepresentation: Item {
        Layout.preferredWidth: player.implicitWidth
        Layout.preferredHeight: player.implicitHeight
        Layout.minimumWidth: 340
        Layout.minimumHeight: 312
        LagoonBlob {
            id: player
            anchors.fill: parent
            active: root.expanded || root.desktopMode
            // ✕: stop the music (unless Lagoon's window is open) and take the player off the desktop
            onCloseRequested: {
                player.run("sh -c " + player.q("pgrep -u $(id -u) -f 'plasmawindowed org.veil.lagoon' >/dev/null || lagoon-engine stop"))
                var remove = Plasmoid.internalAction("remove")
                if (remove) remove.trigger()
            }
        }
    }
}
