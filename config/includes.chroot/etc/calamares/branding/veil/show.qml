// Slideshow shown while Undertow installs.
import QtQuick 2.15
import calamares.slideshow 1.0

Presentation {
    id: presentation

    function nextSlide() { presentation.goToNextSlide() }

    Timer {
        id: advance
        interval: 7000
        running: presentation.activatedInCalamares
        repeat: true
        onTriggered: nextSlide()
    }

    Repeater {
        model: [
            { title: "Welcome to Undertow", body: "A friendly everyday computer, with privacy underneath." },
            { title: "Private by default", body: "Trackers and ads are blocked and nothing is sent back to us. Turn privacy up any time from the shield in the taskbar." },
            { title: "Get apps in one click", body: "Open the App Store to install apps. Everything updates together." },
            { title: "Almost there", body: "When installing finishes, restart and remove the USB stick." }
        ]
        Slide {
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#1a2430" }
                    GradientStop { position: 1.0; color: "#0c1118" }
                }
                Image {
                    id: orb
                    source: "veil-orb.png"
                    width: 96; height: 96
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: parent.height * 0.18
                }
                Text {
                    id: heading
                    text: modelData.title
                    color: "#e8edf2"
                    font.pixelSize: 28
                    anchors.top: orb.bottom
                    anchors.topMargin: 24
                    anchors.horizontalCenter: parent.horizontalCenter
                }
                Text {
                    text: modelData.body
                    color: "#a3b1c0"
                    font.pixelSize: 16
                    width: parent.width * 0.7
                    wrapMode: Text.WordWrap
                    horizontalAlignment: Text.AlignHCenter
                    anchors.top: heading.bottom
                    anchors.topMargin: 14
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }
        }
    }

    function onActivate() { advance.running = true }
    function onLeave() { advance.running = false }
}
