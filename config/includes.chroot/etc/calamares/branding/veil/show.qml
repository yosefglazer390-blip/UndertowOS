// The slideshow shown while Undertow installs: a tour of what's inside.
// Each slide: one of Undertow's wallpapers, the app's icons, a title and a few words.
// Artwork comes from tools/make-installer-art.py.
import QtQuick 2.15
import calamares.slideshow 1.0

Presentation {
    id: presentation

    readonly property var tour: [
        { title: "Welcome aboard", icons: ["undertow"],
          body: "Undertow is installing now. It takes about ten minutes, so here's a quick look around." },
        { title: "Private by default", icons: ["web-browser", "torbrowser", "org.veil.treasurechest", "org.veil.tidenotes"],
          body: "Ads and trackers are blocked everywhere, and nothing is sent back to us. Tor Browser is one click away, Treasure Chest keeps your passwords locked up, Tide Notes encrypts your notes and journal, and the shield in the taskbar turns privacy up whenever you like." },
        { title: "Chat like it's 2005", icons: ["org.veil.shoreline"],
          body: "Shoreline messages your friends directly, peer to peer over Tor: nudges, emoticons, file sharing and Tidepool group chats. No accounts, no servers." },
        { title: "Music and live radio", icons: ["multimedia-audio-player"],
          body: "Lagoon Player plays your music with a 10-band equaliser, and has a radio tuner for FM, AM, shortwave and the weather band." },
        { title: "Time to play", icons: ["org.veil.tidepool", "org.veil.chess", "org.veil.keys", "veil-flash"],
          body: "Tide Pool's sixteen games, Reef Chess with a coach that spots your blunders, the Coral Keys piano with a sequencer, and classic Flash games." },
        { title: "Make it yours", icons: ["preferences-desktop", "org.kde.discover"],
          body: "Choose Graphite or the true-black Abyss theme, swap wallpapers in Personalize, and get apps from the App Store. Updates arrive in one click." },
        { title: "Almost there", icons: ["undertow"],
          body: "When it's done, restart and take out the USB stick. Undertow will be waiting." }
    ]

    Timer {
        id: advance
        interval: 8000
        running: presentation.activatedInCalamares
        repeat: true
        onTriggered: presentation.goToNextSlide()
    }

    Repeater {
        model: presentation.tour
        Slide {
            id: slide
            required property var modelData
            required property int index

            // fade in each time a slide appears (the first one is simply there when the installer starts)
            onVisibleChanged: if (visible) fadeIn.restart()
            NumberAnimation { id: fadeIn; target: slide; property: "opacity"; from: 0; to: 1; duration: 600; easing.type: Easing.OutCubic }

            Rectangle { anchors.fill: parent; color: "#06121b" }
            Image {
                anchors.fill: parent
                source: "slides/" + (slide.index + 1) + ".jpg"
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
            // shade the left side so the words read clearly
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "#e603101a" }
                    GradientStop { position: 0.62; color: "#8803101a" }
                    GradientStop { position: 1.0; color: "#1003101a" }
                }
            }
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.65; color: "#0003101a" }
                    GradientStop { position: 1.0; color: "#b303101a" }
                }
            }

            Column {
                id: words
                anchors.left: parent.left
                anchors.leftMargin: parent.width * 0.08
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: -parent.height * 0.03
                width: parent.width * 0.62
                spacing: 16

                // the app icons, with a soft glow behind them
                Row {
                    spacing: 14
                    Repeater {
                        model: slide.modelData.icons
                        Item {
                            required property var modelData
                            width: 84; height: 84
                            Rectangle {
                                anchors.centerIn: parent; width: 110; height: 110; radius: 55
                                color: "#3fc8ff"; opacity: 0.16
                            }
                            Image {
                                anchors.fill: parent
                                source: "icons/" + modelData + ".png"
                                sourceSize.width: 168; sourceSize.height: 168
                                smooth: true
                            }
                        }
                    }
                }
                Text {
                    text: slide.modelData.title
                    color: "#ffffff"
                    font.family: "Noto Sans"; font.pixelSize: 32; font.weight: Font.DemiBold
                    style: Text.Raised; styleColor: "#66000000"
                }
                Rectangle { width: 64; height: 3; radius: 1.5; color: "#3fc8ff" }
                Text {
                    width: parent.width
                    text: slide.modelData.body
                    color: "#d6ecf7"
                    font.family: "Noto Sans"; font.pixelSize: 17
                    wrapMode: Text.WordWrap
                    lineHeight: 1.25
                }
            }

            // where we are in the tour
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 18
                spacing: 8
                Repeater {
                    model: presentation.tour.length
                    Rectangle {
                        required property int index
                        width: index === slide.index ? 22 : 8; height: 8; radius: 4
                        color: index === slide.index ? "#3fc8ff" : "#66ffffff"
                    }
                }
            }
        }
    }

    function onActivate() { advance.running = true }
    function onLeave() { advance.running = false }
}
