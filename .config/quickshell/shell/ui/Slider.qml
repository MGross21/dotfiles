import QtQuick
import qs.services

Item {
    id: root

    property real value
    property real to: 1

    signal moved(real value)

    implicitHeight: 22

    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 6
        radius: 3
        color: Theme.faint

        Rectangle {
            width: Math.min(1, root.value / root.to) * parent.width
            height: parent.height
            radius: parent.radius
            color: Theme.accent
        }
    }

    Rectangle {
        x: Math.min(1, root.value / root.to) * (root.width - width)
        anchors.verticalCenter: parent.verticalCenter
        width: 16
        height: 16
        radius: 8
        color: Theme.text
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        function set(x: real): void {
            root.moved(Math.max(0, Math.min(1, x / width)) * root.to);
        }
        onPressed: e => set(e.x)
        onPositionChanged: e => set(e.x)
        onWheel: e => root.moved(Math.max(0, Math.min(root.to, root.value + (e.angleDelta.y > 0 ? 0.05 : -0.05))))
    }
}
