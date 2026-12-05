// Undertow Graphite login splash (shown between login and the desktop).
import QtQuick

Rectangle {
    id: root
    color: "#0c1118"

    property int stage

    onStageChanged: {
        if (stage === 2) { intro.running = true }
        if (stage === 5) { outro.running = true }
    }

    Image {
        anchors.fill: parent
        source: "images/background.jpg"
        fillMode: Image.PreserveAspectCrop
    }

    Item {
        id: content
        anchors.centerIn: parent
        width: 320; height: 260
        opacity: 0

        Image {
            id: orb
            anchors.horizontalCenter: parent.horizontalCenter
            source: "images/orb.svg"
            sourceSize.width: 120
            sourceSize.height: 120
        }

        Text {
            id: title
            anchors.top: orb.bottom
            anchors.topMargin: 18
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Undertow"
            color: "#e8edf2"
            font.pixelSize: 40
            font.family: "Noto Sans"
            font.weight: Font.Light
        }

        Row {
            anchors.top: title.bottom
            anchors.topMargin: 22
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 10
            Repeater {
                model: 5
                Rectangle {
                    width: 10; height: 10; radius: 5
                    color: index < root.stage ? "#8fbbe8" : "#2c343e"
                    border.color: "#566270"
                    Behavior on color { ColorAnimation { duration: 250 } }
                }
            }
        }
    }

    NumberAnimation { id: intro; target: content; property: "opacity"; from: 0; to: 1; duration: 600; easing.type: Easing.OutCubic }
    NumberAnimation { id: outro; target: content; property: "opacity"; to: 0; duration: 400 }
}
