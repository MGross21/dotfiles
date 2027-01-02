import QtQuick
import qs.services

Item {
    id: root

    property real value
    property real to: 1
    property real shown: Math.max(0, Math.min(1, value / to))

    signal moved(real value)

    implicitHeight: 22

    Behavior on shown {
        enabled: !area.pressed

        NumberAnimation {
            duration: 160
            easing.type: Easing.OutCubic
        }
    }

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 6
        radius: height / 2
        color: Theme.faint

        Rectangle {
            width: root.shown * parent.width
            height: parent.height
            radius: parent.radius
            color: Theme.accent
        }
    }

    Rectangle {
        id: knob
        visible: root.enabled
        x: root.shown * (root.width - width)
        anchors.verticalCenter: parent.verticalCenter
        width: 16
        height: 16
        radius: height / 2
        color: Theme.text
        transform: Pressable {
            target: knob
            pressed: area.pressed
        }
    }

    MouseArea {
        id: area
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
