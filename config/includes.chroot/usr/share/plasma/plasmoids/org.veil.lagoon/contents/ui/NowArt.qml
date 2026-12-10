// The picture for what's playing, used on the Library and Now Playing tabs.
// It shows the album art when there is some (fading between songs). When a song has none,
// it makes a cover of its own: colours picked from the album or artist name, ripples that
// move while the music plays, and the song's name. With nothing playing it says so.
// The small version (compact) also shows the song, a progress line and a play/pause key.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

Item {
    id: na
    property string artPath: ""
    property string songTitle: ""
    property string songArtist: ""
    property string songAlbum: ""
    property bool playing: false          // sound is coming out
    property bool idle: true              // nothing loaded at all
    property bool live: false             // radio: no progress line
    property bool compact: false
    property real progress: 0             // 0..1
    property real corner: 10
    property color accent: "#7fe9ff"
    signal activated()
    signal toggled()

    // a steady colour for each album (or artist, or song) so covers stay the same
    function hueFor(s) {
        var h = 0
        for (var i = 0; i < s.length; i++) h = (h * 31 + s.charCodeAt(i)) % 3600
        return (h / 3600)
    }
    readonly property string seed: songAlbum || songArtist || songTitle
    readonly property real hue: idle ? 0.53 : hueFor(seed)
    // the image being shown has finished loading (the other one is fading out)
    readonly property bool hasArt: useA ? (artA.status === Image.Ready && String(artA.source) !== "") : (artB.status === Image.Ready && String(artB.source) !== "")

    // ---- crossfade between two images when the art changes ----
    property bool useA: true
    onArtPathChanged: {
        var u = artPath ? "file://" + artPath : ""
        var cur = useA ? artA : artB
        if (String(cur.source) === u) return
        if (useA) artB.source = u; else artA.source = u
        useA = !useA
    }

    Rectangle {
        id: frame
        anchors.fill: parent
        radius: na.corner; clip: true
        border.width: 1; border.color: "#80c8d2dc"
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.hsla(na.hue, na.idle ? 0.35 : 0.65, na.idle ? 0.36 : 0.52, 1) }
            GradientStop { position: 0.55; color: Qt.hsla((na.hue + 0.06) % 1, na.idle ? 0.4 : 0.7, na.idle ? 0.18 : 0.28, 1) }
            GradientStop { position: 1; color: Qt.hsla((na.hue + 0.12) % 1, 0.6, na.idle ? 0.07 : 0.1, 1) }
        }

        // ripples on the water (behind the art, seen when there is none)
        Item {
            id: water
            anchors.fill: parent
            visible: !na.hasArt
            Repeater {
                model: 3
                Rectangle {
                    id: ring
                    required property int index
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -parent.height * 0.08
                    width: parent.width * 0.9; height: width; radius: width / 2
                    color: "transparent"
                    border.width: Math.max(1.5, parent.width * 0.012)
                    border.color: Qt.hsla((na.hue + 0.5) % 1, 0.9, 0.85, 1)
                    property real k: (ring.index / 3)
                    scale: 0.15 + 0.85 * k; opacity: 0.55 * (1 - k)
                    SequentialAnimation on k {
                        running: na.playing && na.visible
                        loops: Animation.Infinite
                        NumberAnimation { from: ring.index / 3; to: 1; duration: 3600 * (1 - ring.index / 3) }
                        NumberAnimation { from: 0; to: ring.index / 3; duration: 3600 * ring.index / 3 }
                    }
                }
            }
            // a music note in the middle of the ripples
            Kirigami.Icon {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: -parent.height * 0.08
                width: parent.width * 0.3; height: width
                source: na.idle ? "media-playback-start" : "audio-x-generic"
                opacity: 0.85
                isMask: true; color: "white"
                SequentialAnimation on scale {
                    running: na.playing && na.visible
                    loops: Animation.Infinite
                    NumberAnimation { from: 1; to: 1.07; duration: 900; easing.type: Easing.InOutSine }
                    NumberAnimation { from: 1.07; to: 1; duration: 900; easing.type: Easing.InOutSine }
                }
            }
            // the song's name on the made-up cover
            PlasmaComponents.Label {
                visible: !na.compact
                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                anchors.margins: 14
                horizontalAlignment: Text.AlignHCenter
                text: na.idle ? "Nothing playing" : (na.songAlbum || na.songTitle)
                color: "white"; font.pixelSize: 17; font.weight: Font.DemiBold
                elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.WordWrap
            }
        }

        Image {
            id: artA
            anchors.fill: parent; anchors.margins: 1
            fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 600
            opacity: na.useA && status === Image.Ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 350 } }
        }
        Image {
            id: artB
            anchors.fill: parent; anchors.margins: 1
            fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 600
            opacity: !na.useA && status === Image.Ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 350 } }
        }

        // the small version: what's playing, along the bottom
        Rectangle {
            visible: na.compact
            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
            height: 50
            gradient: Gradient { GradientStop { position: 0; color: "#00000000" } GradientStop { position: 0.35; color: "#a0000000" } GradientStop { position: 1; color: "#d8000000" } }
            ColumnLayout {
                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                anchors.leftMargin: 9; anchors.rightMargin: 9; anchors.bottomMargin: 8
                spacing: 0
                PlasmaComponents.Label {
                    Layout.fillWidth: true
                    text: na.idle ? "Nothing playing" : na.songTitle
                    color: "white"; font.weight: Font.DemiBold; elide: Text.ElideRight
                }
                PlasmaComponents.Label {
                    Layout.fillWidth: true
                    text: na.idle ? "Double-click a song to play it" : na.songArtist
                    color: na.accent; font.pixelSize: Kirigami.Theme.smallFont.pixelSize; elide: Text.ElideRight
                }
            }
        }
        // progress along the very bottom
        Rectangle {
            visible: na.compact && !na.idle && !na.live
            anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.leftMargin: 1; anchors.bottomMargin: 1
            height: 3; radius: 1.5
            width: (parent.width - 2) * Math.max(0, Math.min(1, na.progress))
            color: na.accent
        }

        // gloss
        Rectangle {
            width: parent.width; height: parent.height * 0.4; radius: na.corner
            gradient: Gradient { GradientStop { position: 0; color: "#50ffffff" } GradientStop { position: 1; color: "#00ffffff" } }
        }

        // play / pause, shown when the mouse is over the picture
        MouseArea {
            id: hover
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: na.activated()
            Accessible.role: Accessible.Button
            Accessible.name: na.idle ? "Nothing playing" : "Now playing: " + na.songTitle
        }
        Rectangle {
            visible: hover.containsMouse && !na.idle
            anchors.centerIn: parent
            anchors.verticalCenterOffset: na.compact ? -14 : 0
            width: na.compact ? 46 : 64; height: width; radius: width / 2
            color: playKey.containsMouse ? "#c0000000" : "#90000000"
            border.width: 1; border.color: "#90ffffff"
            Kirigami.Icon {
                anchors.centerIn: parent
                width: parent.width * 0.5; height: width
                source: na.playing ? "media-playback-pause" : "media-playback-start"
                isMask: true; color: "white"
            }
            MouseArea {
                id: playKey
                anchors.fill: parent
                hoverEnabled: true
                onClicked: na.toggled()
                Accessible.role: Accessible.Button
                Accessible.name: na.playing ? "Pause" : "Play"
            }
        }
    }
}
