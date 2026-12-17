import QtQuick 2.0
import Sailfish.Silica 1.0
import "."

// Horizontal hour-by-hour strip. Left/Right move when the page gives it the focus flag.
ListView {
    id: strip
    property var hours: []
    property bool focused: false
    property string units: ""
    property int cellWidth: Math.floor(width / 5.5)
    signal picked(int index)

    orientation: ListView.Horizontal
    height: Theme.iconSizeMedium + Theme.fontSizeMedium * 2.8 + Theme.paddingLarge
    clip: true
    model: hours.length
    boundsBehavior: Flickable.StopAtBounds
    highlightMoveDuration: 80
    highlightRangeMode: ListView.ApplyRange
    preferredHighlightBegin: cellWidth
    preferredHighlightEnd: width - cellWidth
    highlight: Rectangle {
        radius: Theme.paddingMedium
        color: Theme.highlightBackgroundColor
        opacity: strip.focused ? 0.5 : 0
    }

    delegate: BackgroundItem {
        id: cell
        readonly property var h: strip.hours[index]
        width: strip.cellWidth
        height: strip.height
        highlighted: down
        onClicked: { strip.currentIndex = index; strip.picked(index) }
        Column {
            anchors.centerIn: parent
            spacing: Theme.paddingSmall / 2
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: index === 0 ? qsTr("Now") : Util.hour(cell.h.t)
                font.pixelSize: Theme.fontSizeExtraSmall
                font.bold: index === 0
                color: strip.focused && strip.currentIndex === index ? Theme.highlightColor : Theme.secondaryColor
            }
            Image {
                anchors.horizontalCenter: parent.horizontalCenter
                source: Util.icon(cell.h.code, cell.h.isDay)
                width: Theme.iconSizeMedium; height: width
                sourceSize.width: width; sourceSize.height: height
            }
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Util.deg(cell.h.temp)
                font.pixelSize: Theme.fontSizeMedium
                color: strip.focused && strip.currentIndex === index ? Theme.highlightColor : Theme.primaryColor
            }
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: cell.h.pop >= 10 ? cell.h.pop + "%" : " "
                font.pixelSize: Theme.fontSizeTiny
                color: "#58acff"
            }
        }
    }
}
