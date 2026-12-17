import QtQuick 2.0
import Sailfish.Silica 1.0

// Short message at the bottom of the screen.
Rectangle {
    id: toastItem
    function show(t) { toastLabel.text = t; opacity = 1; toastTimer.restart() }
    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Theme.paddingLarge * 2 }
    width: toastLabel.width + Theme.paddingLarge * 2
    height: toastLabel.height + Theme.paddingMedium * 2
    radius: Theme.paddingSmall
    color: Theme.rgba(Theme.highlightDimmerColor, 0.95)
    opacity: 0
    visible: opacity > 0
    z: 50
    Behavior on opacity { FadeAnimation {} }
    Label {
        id: toastLabel
        anchors.centerIn: parent
        width: Math.min(implicitWidth, toastItem.parent.width - Theme.paddingLarge * 4)
        wrapMode: Text.Wrap
        horizontalAlignment: Text.AlignHCenter
        color: Theme.highlightColor
        font.pixelSize: Theme.fontSizeSmall
    }
    Timer { id: toastTimer; interval: 2600; onTriggered: toastItem.opacity = 0 }
}
