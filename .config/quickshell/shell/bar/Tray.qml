pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs.services
import qs.ui

Row {
    spacing: 2

    Repeater {
        model: SystemTray.items.values.filter(i => i.status !== Status.Passive)

        MouseArea {
            id: item

            required property SystemTrayItem modelData

            hoverEnabled: true
            width: 26
            height: 26
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            cursorShape: Qt.PointingHandCursor
            onClicked: e => {
                if (e.button === Qt.MiddleButton || (e.button === Qt.LeftButton && !modelData.onlyMenu))
                    e.button === Qt.MiddleButton ? modelData.secondaryActivate() : modelData.activate();
                else if (modelData.hasMenu)
                    menu.open();
            }
            onWheel: e => modelData.scroll(e.angleDelta.y, false)

            transform: Pressable {
                target: item
                pressed: item.pressed
            }

            Rectangle {
                anchors.fill: parent
                radius: height / 2
                color: Qt.alpha(Theme.label, item.containsMouse ? 0.12 : 0)

                Behavior on color {
                    ColorAnimation {
                        duration: Theme.quick
                    }
                }
            }

            IconImage {
                anchors.centerIn: parent
                implicitSize: 16
                source: item.modelData.icon
                layer.enabled: true
                layer.effect: MultiEffect {
                    saturation: -1
                    colorization: 1
                    colorizationColor: Theme.label
                }
            }

            QsMenuAnchor {
                id: menu
                menu: item.modelData.menu
                anchor.item: item
                anchor.edges: Edges.Bottom
                anchor.gravity: Edges.Bottom
            }
        }
    }
}
