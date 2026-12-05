pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Widgets
import qs.services
import qs.ui

Item {
    id: root

    required property Notification notification
    readonly property bool critical: notification.urgency === NotificationUrgency.Critical
    readonly property string icon: notification.image || Quickshell.iconPath(notification.appIcon || notification.desktopEntry, true)

    signal close

    implicitHeight: Math.max(icon.visible ? 40 : 0, column.implicitHeight)

    IconImage {
        id: icon
        x: 0
        y: 2
        implicitSize: 36
        visible: root.icon !== ""
        source: root.icon
    }

    Column {
        id: column
        anchors.left: icon.visible ? icon.right : parent.left
        anchors.leftMargin: icon.visible ? 12 : 0
        anchors.right: parent.right
        spacing: 2

        Item {
            width: parent.width
            height: summary.implicitHeight

            Label {
                id: summary
                anchors.left: parent.left
                anchors.right: closeButton.left
                text: root.notification.summary || root.notification.appName
                color: root.critical ? Theme.urgent : Theme.text
                font.weight: Font.DemiBold
            }

            Glyph {
                id: closeButton
                anchors.right: parent.right
                text: "󰅖"
                color: Theme.dim
                font.pixelSize: 13

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -6
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.close()
                }
            }
        }

        Label {
            width: parent.width
            text: root.notification.body
            textFormat: Text.StyledText
            color: Theme.dim
            wrapMode: Text.Wrap
            maximumLineCount: 2
        }

        Row {
            visible: root.notification.actions.length > 0
            topPadding: 6
            spacing: 6

            Repeater {
                model: root.notification.actions

                Rectangle {
                    id: action
                    required property NotificationAction modelData
                    width: actionLabel.implicitWidth + 20
                    height: 26
                    radius: 13
                    color: actionArea.containsMouse ? Qt.alpha(Theme.accent, 0.3) : Theme.faint

                    Label {
                        id: actionLabel
                        anchors.centerIn: parent
                        text: action.modelData.text
                        font.pixelSize: 12
                    }

                    MouseArea {
                        id: actionArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: action.modelData.invoke()
                    }
                }
            }
        }
    }
}
