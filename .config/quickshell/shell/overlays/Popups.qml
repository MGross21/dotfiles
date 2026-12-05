pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Notifications
import Quickshell.Wayland
import qs.services

// One layer per popup, stacked by summing the heights above.
Scope {
    id: root

    readonly property ShellScreen screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    property var heights: ({})

    function offset(index: int): int {
        let y = 0;
        for (let i = 0; i < index; i++)
            y += (heights[Notifs.popups[i]?.id] ?? 0) + 8;
        return y;
    }

    Variants {
        model: Notifs.popups

        PanelWindow {
            id: popup

            required property Notification modelData
            readonly property int index: Notifs.popups.indexOf(modelData)

            screen: root.screen
            WlrLayershell.namespace: "quickshell:notification"
            WlrLayershell.layer: WlrLayer.Overlay
            exclusionMode: ExclusionMode.Ignore
            anchors {
                top: true
                right: true
            }
            margins {
                top: Theme.bar.gap * 2 + Theme.bar.height + root.offset(index)
                right: Theme.bar.margin
            }
            implicitWidth: 360
            implicitHeight: card.implicitHeight + 28
            color: "transparent"

            onImplicitHeightChanged: root.heights = Object.assign({}, root.heights, {
                [modelData.id]: implicitHeight
            })
            Component.onCompleted: onImplicitHeightChanged()

            Timer {
                running: !hover.containsMouse && popup.modelData.urgency !== NotificationUrgency.Critical
                interval: popup.modelData.expireTimeout > 0 ? popup.modelData.expireTimeout : 6000
                onTriggered: Notifs.hidePopup(popup.modelData)
            }

            MouseArea {
                id: hover
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton
                onClicked: {
                    const def = popup.modelData.actions.find(a => a.identifier === "default");
                    if (def)
                        def.invoke();
                    Notifs.hidePopup(popup.modelData);
                }
            }

            NotificationCard {
                id: card
                x: 14
                y: 14
                width: parent.width - 28
                notification: popup.modelData
                onClose: popup.modelData.dismiss()
            }
        }
    }
}
