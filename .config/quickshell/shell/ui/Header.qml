import QtQuick
import qs.services

Item {
    id: root

    property string text
    default property alias trailing: tail.data

    width: parent.width
    implicitHeight: Math.max(title.implicitHeight, tail.implicitHeight, 24)

    Label {
        id: title
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        text: root.text
        font.pixelSize: Theme.fontSize.title
        font.weight: Font.Bold
    }

    Row {
        id: tail
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8
    }
}
