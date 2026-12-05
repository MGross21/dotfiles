import QtQuick
import qs.services

Item {
    id: root

    property string glyph
    property string text
    property bool active
    property color tone: Theme.label

    signal clicked
    signal rightClicked
    signal scrolled(int delta)

    implicitHeight: 26
    implicitWidth: Math.max(implicitHeight, row.implicitWidth + 12)

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Qt.alpha(root.tone, root.active ? 0.22 : mouse.containsMouse ? 0.12 : 0)

        Behavior on color {
            ColorAnimation {
                duration: 120
            }
        }
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 5

        Glyph {
            visible: root.glyph !== ""
            text: root.glyph
            color: root.tone
            font.pixelSize: 15
        }

        Label {
            visible: root.text !== ""
            text: root.text
            color: root.tone
            font.weight: Font.DemiBold
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: e => e.button === Qt.RightButton ? root.rightClicked() : root.clicked()
        onWheel: e => root.scrolled(e.angleDelta.y)
    }
}
