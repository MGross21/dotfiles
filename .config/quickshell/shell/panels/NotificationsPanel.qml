pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Notifications
import qs.overlays
import qs.services
import qs.ui

Popout {
    id: root

    contentWidth: 360

    Header {
        text: "Notifications"

        Label {
            text: "Do not disturb"
            color: Theme.dim
            font.pixelSize: Theme.fontSize.small
        }

        Toggle {
            checked: Notifs.dnd
            onToggled: Notifs.dnd = !Notifs.dnd
        }
    }

    Label {
        visible: Notifs.history.length === 0
        text: "Nothing new"
        color: Theme.dim
    }

    Flickable {
        width: parent.width
        height: Math.min(contentHeight, 440)
        contentHeight: list.implicitHeight
        clip: true

        Column {
            id: list
            width: parent.width
            spacing: 8

            Repeater {
                model: Notifs.history

                Rectangle {
                    id: entry
                    required property Notification modelData
                    width: list.width
                    height: card.implicitHeight + 20
                    radius: Theme.radius.medium
                    color: Theme.faint

                    NotificationCard {
                        id: card
                        x: 10
                        y: 10
                        width: parent.width - 20
                        notification: entry.modelData
                        onClose: entry.modelData.dismiss()
                    }
                }
            }
        }
    }

    Entry {
        visible: Notifs.history.length > 0
        glyph: "clear_all"
        text: "Clear all"
        onClicked: Notifs.clear()
    }
}
