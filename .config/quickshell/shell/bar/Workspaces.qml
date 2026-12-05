import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.services

Row {
    id: root

    required property ShellScreen screen
    readonly property HyprlandMonitor monitor: Hyprland.monitorFor(screen)

    spacing: 4

    Repeater {
        model: Hyprland.workspaces.values.filter(w => w.id > 0 && w.monitor === root.monitor)

        Rectangle {
            id: chip

            required property HyprlandWorkspace modelData

            implicitWidth: Math.max(label.implicitWidth + 14, implicitHeight)
            implicitHeight: 22
            radius: height / 2
            color: modelData.active ? Theme.colors.accent ?? "white" : "transparent"

            Behavior on color {
                ColorAnimation {
                    duration: 150
                }
            }

            Text {
                id: label
                anchors.centerIn: parent
                text: chip.modelData.id
                color: chip.modelData.active ? Theme.colors.bg ?? "black" : Theme.label
                opacity: chip.modelData.active || chip.modelData.toplevels.values.length > 0 ? 1 : 0.55
                font.family: Theme.sans
                font.pixelSize: 13
                font.weight: Font.DemiBold
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: Hyprland.dispatch(`hl.dsp.focus({ workspace = ${chip.modelData.id} })`)
            }
        }
    }
}
