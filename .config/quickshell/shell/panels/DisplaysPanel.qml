pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.services
import qs.ui

Popout {
    id: root

    Component.onCompleted: Displays.refresh()

    Header {
        text: "Displays"
    }

    Row {
        id: modes
        width: parent.width
        spacing: 6

        Repeater {
            model: Displays.modes

            Rectangle {
                id: mode

                required property var modelData
                readonly property bool active: Displays.mode === modelData.id

                width: (modes.width - modes.spacing * (Displays.modes.length - 1)) / Displays.modes.length
                height: 62
                radius: Theme.radius.small
                color: active ? Qt.alpha(Theme.accent, 0.18) : area.containsMouse ? Theme.faint : "transparent"
                border.color: active ? Qt.alpha(Theme.accent, 0.6) : Qt.alpha(Theme.text, 0.12)

                Column {
                    anchors.centerIn: parent
                    spacing: 4

                    Glyph {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: mode.modelData.glyph
                        color: mode.active ? Theme.accent : Theme.text
                        font.pixelSize: Theme.fontSize.icon
                    }

                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: mode.modelData.name
                        font.pixelSize: Theme.fontSize.small
                    }
                }

                MouseArea {
                    id: area
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Displays.apply(mode.modelData.id)
                }
            }
        }
    }

    Entry {
        glyph: "display_settings"
        text: "Arrange displays"
        onClicked: {
            Ui.close();
            Quickshell.execDetached(["uwsm", "app", "--", "wdisplays"]);
        }
    }
}
