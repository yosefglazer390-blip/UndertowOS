// Settings for Undertow Scenes when it's chosen as a wallpaper.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Kirigami.FormLayout {
    id: page
    property string cfg_Scene: "bubbles"
    property int cfg_Amount: 55
    property bool cfg_Logo: true
    readonly property var scenes: [["bubbles", "Bubbles"], ["aurora", "Aurora"], ["jelly", "Jellyfish"], ["ribbons", "Glass Ribbons"], ["random", "A different one each time"]]

    QQC2.ComboBox {
        Kirigami.FormData.label: "Scene:"
        model: page.scenes.map(function (s) { return s[1] })
        currentIndex: Math.max(0, page.scenes.findIndex(function (s) { return s[0] === page.cfg_Scene }))
        onActivated: page.cfg_Scene = page.scenes[currentIndex][0]
    }
    QQC2.Slider {
        Kirigami.FormData.label: "How busy:"
        from: 10; to: 100; stepSize: 5
        value: page.cfg_Amount
        onMoved: page.cfg_Amount = value
    }
    QQC2.CheckBox {
        Kirigami.FormData.label: "Logo:"
        text: "Show the Undertow logo"
        checked: page.cfg_Logo
        onToggled: page.cfg_Logo = checked
    }
}
