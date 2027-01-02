import QtQuick
import qs.services

Rectangle {
    id: root

    property bool checked

    signal toggled

    implicitWidth: 38
    implicitHeight: 22
    radius: height / 2
    color: checked ? Theme.accent : Theme.faint
    border.color: Qt.alpha(Theme.text, 0.15)

    Behavior on color {
        ColorAnimation {
            duration: Theme.quick
        }
    }

    Rectangle {
        width: parent.height - 6
        height: width
        radius: width / 2
        y: 3
        x: root.checked ? root.width - width - 3 : 3
        color: Theme.text

        Behavior on x {
            NumberAnimation {
                duration: 260
                easing.type: Easing.OutBack
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled()
    }
}
