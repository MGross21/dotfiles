pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets

Row {
    spacing: 2

    Repeater {
        model: SystemTray.items.values.filter(i => i.status !== Status.Passive)

        MouseArea {
            id: item

            required property SystemTrayItem modelData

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

            IconImage {
                anchors.centerIn: parent
                implicitSize: 16
                source: item.modelData.icon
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
