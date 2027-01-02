import QtQuick
import qs.services

Item {
    id: root

    property string glyph
    property string text
    property bool active
    property bool filled: active
    // Solid urgent pill.
    property bool alert
    property color tone: Theme.label
    readonly property color ink: alert ? Theme.onSolid : tone

    signal clicked
    signal rightClicked
    signal scrolled(int delta)

    implicitHeight: 26
    implicitWidth: Math.max(implicitHeight, row.implicitWidth + 12)
    transform: Pressable {
        target: root
        pressed: mouse.pressed
    }

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: root.alert ? Theme.urgent : Qt.alpha(root.tone, root.active ? 0.22 : mouse.containsMouse ? 0.12 : 0)

        Behavior on color {
            ColorAnimation {
                duration: Theme.quick
            }
        }
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 4

        Glyph {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.glyph !== ""
            text: root.glyph
            filled: root.filled || root.alert
            color: root.ink
        }

        Label {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.text !== ""
            text: root.text
            color: root.ink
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
