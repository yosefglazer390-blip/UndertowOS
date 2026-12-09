// Undertow Graphite login screen for SDDM (Qt 6 greeter).
import QtQuick
import QtQuick.Controls

Rectangle {
    id: root
    width: 1920; height: 1080
    color: "#0c1118"

    property int sessionIndex: sessionModel.lastIndex
    property string message: ""

    Connections {
        target: sddm
        function onLoginFailed() {
            root.message = "That password didn’t work. Try again."
            password.text = ""
            password.forceActiveFocus()
        }
        function onLoginSucceeded() { root.message = "" }
    }

    Image {
        anchors.fill: parent
        source: config.background
        fillMode: Image.PreserveAspectCrop
    }

    // Clock, top centre
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: parent.height * 0.08
        spacing: 2
        Text {
            id: clock
            anchors.horizontalCenter: parent.horizontalCenter
            color: "#e8edf2"; font.pixelSize: 64; font.weight: Font.Light; font.family: "Noto Sans"
            text: Qt.formatTime(new Date(), "h:mm")
        }
        Text {
            id: date
            anchors.horizontalCenter: parent.horizontalCenter
            color: "#a3b1c0"; font.pixelSize: 18; font.family: "Noto Sans"
            text: Qt.formatDate(new Date(), "dddd, MMMM d")
        }
        Timer {
            interval: 10000; running: true; repeat: true
            onTriggered: { clock.text = Qt.formatTime(new Date(), "h:mm"); date.text = Qt.formatDate(new Date(), "dddd, MMMM d") }
        }
    }

    // Glass card
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: 420; height: 360
        radius: 16
        border.color: "#80c8d2dc"
        border.width: 1
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#cc4a5563" }
            GradientStop { position: 0.12; color: "#cc2c343e" }
            GradientStop { position: 1.0; color: "#dd141a21" }
        }

        Rectangle { // top gloss
            x: 1; y: 1; width: parent.width - 2; height: 54; radius: 15
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#40ffffff" }
                GradientStop { position: 1.0; color: "#00ffffff" }
            }
        }

        Column {
            anchors.centerIn: parent
            width: parent.width - 64
            spacing: 14

            Image {
                anchors.horizontalCenter: parent.horizontalCenter
                source: "orb.svg"
                sourceSize.width: 84; sourceSize.height: 84
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Welcome to Undertow"
                color: "#e8edf2"; font.pixelSize: 24; font.family: "Noto Sans"
            }

            TextField {
                id: user
                width: parent.width
                text: userModel.lastUser
                placeholderText: "User name"
                color: "#e8edf2"
                placeholderTextColor: "#a3b1c0"
                font.pixelSize: 15
                leftPadding: 16
                background: Rectangle { radius: height / 2; color: "#b30a0e14"; border.color: "#8096b9e1"; border.width: 1 }
                KeyNavigation.tab: password
            }

            TextField {
                id: password
                width: parent.width
                echoMode: TextInput.Password
                placeholderText: "Password"
                color: "#e8edf2"
                placeholderTextColor: "#a3b1c0"
                font.pixelSize: 15
                leftPadding: 16
                focus: true
                background: Rectangle { radius: height / 2; color: "#b30a0e14"; border.color: "#8096b9e1"; border.width: 1 }
                Keys.onReturnPressed: sddm.login(user.text, password.text, root.sessionIndex)
                Keys.onEnterPressed: sddm.login(user.text, password.text, root.sessionIndex)
                KeyNavigation.tab: login
            }

            Button {
                id: login
                width: parent.width
                height: 42
                text: "Sign in"
                onClicked: sddm.login(user.text, password.text, root.sessionIndex)
                contentItem: Text {
                    text: login.text; color: "#ffffff"; font.pixelSize: 16; font.weight: Font.DemiBold
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle {
                    radius: height / 2
                    border.color: "#0c1118"
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: login.down ? "#3a4450" : "#8d98a6" }
                        GradientStop { position: 0.48; color: login.down ? "#2c343e" : "#566270" }
                        GradientStop { position: 0.52; color: "#2c343e" }
                        GradientStop { position: 1.0; color: login.hovered ? "#4a90d9" : "#3f4955" }
                    }
                }
            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: root.message
                color: "#ff8a7a"; font.pixelSize: 13
                visible: root.message !== ""
            }
        }
    }

    // Bottom bar: session picker and power
    Row {
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        anchors.margins: 24
        spacing: 12

        ComboBox {
            id: session
            width: 200
            model: sessionModel
            textRole: "name"
            currentIndex: root.sessionIndex
            onActivated: root.sessionIndex = currentIndex
        }
        Button { text: "Sleep"; visible: sddm.canSuspend; onClicked: sddm.suspend() }
        Button { text: "Restart"; visible: sddm.canReboot; onClicked: sddm.reboot() }
        Button { text: "Shut down"; visible: sddm.canPowerOff; onClicked: sddm.powerOff() }
    }

    Text {
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.margins: 28
        text: "Undertow 1.0.28"
        color: "#a3b1c0"; font.pixelSize: 13
    }
}
