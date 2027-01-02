import QtQuick
import qs.services

Rectangle {
    id: root

    property string glyph
    property string text
    property string detail
    property string trailing
    property string trailingGlyph
    property bool active
    // Solid urgent row.
    property bool alert
    readonly property color ink: alert ? Theme.onSolid : Theme.text

    signal clicked

    width: parent.width
    implicitHeight: 38
    radius: Theme.radius.small
    transform: Pressable {
        target: root
        pressed: mouse.pressed
    }

    Behavior on color {
        ColorAnimation {
            duration: Theme.quick
        }
    }
    color: alert ? Theme.urgent : active ? Qt.alpha(Theme.accent, 0.18) : mouse.containsMouse ? Theme.faint : "transparent"

    Glyph {
        id: icon
        anchors.left: parent.left
        anchors.leftMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        width: 20
        visible: root.glyph !== ""
        text: root.glyph
        filled: root.active || root.alert
        color: root.active ? Theme.accent : root.ink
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
            color: root.ink
        }

        Label {
            width: parent.width
            visible: root.detail !== ""
            text: root.detail
            color: Theme.dim
            font.pixelSize: Theme.fontSize.small
        }
    }

    Row {
        id: tail
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter

        Label {
            text: root.trailing
            color: Theme.dim
            font.pixelSize: Theme.fontSize.small
        }

        Glyph {
            visible: root.trailingGlyph !== ""
            text: root.trailingGlyph
            filled: true
            color: Theme.dim
            font.pixelSize: Theme.fontSize.title
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
