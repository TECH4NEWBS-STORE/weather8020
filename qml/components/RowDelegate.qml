import QtQuick 2.0
import Sailfish.Silica 1.0
import "."

// One row in a FocusList. Model roles: kind, itemId, title, subtitle, chip (short text on
// the right), chipColor, art (a picture file shown as is), icon (theme icon, tinted), dim.
ListItem {
    id: row

    property bool showThumb: true
    readonly property bool isCurrent: ListView.isCurrentItem
    readonly property bool isAction: model.kind === "action" || model.kind === "nav"

    width: ListView.view ? ListView.view.width : 0
    contentHeight: Theme.itemSizeSmall

    onClicked: {
        ListView.view.currentIndex = index
        ListView.view.forceActiveFocus()
        ListView.view.activated(index)
    }

    Rectangle {
        width: Theme.paddingSmall
        height: parent.height
        color: Theme.highlightColor
        visible: row.isCurrent
    }

    Item {
        id: thumb
        visible: row.showThumb && (model.art || model.icon)
        x: Theme.paddingLarge
        width: visible ? Theme.itemSizeSmall - Theme.paddingSmall * 2 : 0
        height: width
        anchors.verticalCenter: parent.verticalCenter
        Image {
            anchors.centerIn: parent
            visible: !model.art
            source: model.icon ? model.icon + "?" + (row.isCurrent ? Theme.highlightColor : Theme.primaryColor) : ""
            sourceSize.width: Theme.iconSizeMedium
            sourceSize.height: Theme.iconSizeMedium
        }
        Image {
            anchors.fill: parent
            anchors.margins: Theme.paddingSmall / 2
            visible: !!model.art
            source: model.art || ""
            fillMode: Image.PreserveAspectFit
            sourceSize.width: width
            sourceSize.height: height
            smooth: true
        }
    }

    Column {
        anchors {
            left: thumb.right
            leftMargin: thumb.visible ? Theme.paddingMedium : Theme.horizontalPageMargin - Theme.paddingLarge
            right: chipLabel.left
            rightMargin: Theme.paddingSmall
            verticalCenter: parent.verticalCenter
        }
        opacity: model.dim && !row.isCurrent ? 0.6 : 1
        Label {
            width: parent.width
            text: model.title
            truncationMode: TruncationMode.Fade
            font.pixelSize: Theme.fontSizeMedium
            font.bold: row.isCurrent || row.isAction
            color: (row.isCurrent || row.highlighted) ? Theme.highlightColor : Theme.primaryColor
        }
        Label {
            width: parent.width
            text: model.subtitle
            visible: text.length > 0
            truncationMode: TruncationMode.Fade
            font.pixelSize: Theme.fontSizeExtraSmall
            color: (row.isCurrent || row.highlighted) ? Theme.secondaryHighlightColor : Theme.secondaryColor
        }
    }

    Label {
        id: chipLabel
        anchors { right: parent.right; rightMargin: Theme.horizontalPageMargin; verticalCenter: parent.verticalCenter }
        text: model.chip || ""
        width: text.length > 0 ? implicitWidth : 0
        font.pixelSize: Theme.fontSizeMedium
        color: model.chipColor ? model.chipColor : (row.isCurrent ? Theme.highlightColor : Theme.primaryColor)
    }
}
