import QtQuick
import qs.services

Rectangle {
    id: root

    property string glyph
    property string text
    property string detail
    property string trailing
    property bool active
    property color tone: Theme.text

    signal clicked

    width: parent.width
    implicitHeight: 38
    radius: 10
    color: active ? Qt.alpha(Theme.accent, 0.18) : mouse.containsMouse ? Theme.faint : "transparent"

    Glyph {
        id: icon
        anchors.left: parent.left
        anchors.leftMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        width: 20
        visible: root.glyph !== ""
        text: root.glyph
        color: root.active ? Theme.accent : root.tone
    }

    Column {
        anchors.left: icon.visible ? icon.right : parent.left
        anchors.leftMargin: 10
        anchors.right: tail.left
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter

        Label {
            width: parent.width
            text: root.text
            color: root.tone
        }

        Label {
            width: parent.width
            visible: root.detail !== ""
            text: root.detail
            color: Theme.dim
            font.pixelSize: 11
        }
    }

    Label {
        id: tail
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        text: root.trailing
        color: Theme.dim
        font.pixelSize: 12
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
