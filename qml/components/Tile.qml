import QtQuick 2.0
import Sailfish.Silica 1.0

// A small labelled value for the details grid.
Rectangle {
    id: tile
    property string label
    property string value
    property string note
    property color accent: Theme.primaryColor
    property int valueSize: Theme.fontSizeMedium

    height: Theme.itemSizeMedium + (noteLbl.visible ? noteLbl.height : 0) - Theme.paddingSmall
    radius: Theme.paddingMedium
    color: Theme.rgba(Theme.primaryColor, 0.06)

    Column {
        anchors { left: parent.left; right: parent.right; margins: Theme.paddingMedium; verticalCenter: parent.verticalCenter }
        Label {
            width: parent.width
            text: tile.label
            font.pixelSize: Theme.fontSizeExtraSmall
            color: Theme.secondaryColor
            truncationMode: TruncationMode.Fade
        }
        Label {
            width: parent.width
            text: tile.value
            font.pixelSize: tile.valueSize
            color: tile.accent
            truncationMode: TruncationMode.Fade
        }
        Label {
            id: noteLbl
            width: parent.width
            visible: text.length > 0
            text: tile.note
            font.pixelSize: Theme.fontSizeTiny
            color: Theme.secondaryColor
            wrapMode: Text.Wrap
            maximumLineCount: 2
        }
    }
}
