import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.services
import qs.ui

Item {
    id: root

    required property ShellScreen screen
    readonly property HyprlandMonitor monitor: Hyprland.monitorFor(screen)
    property Item current
    property real start
    property real end
    property bool forward
    property bool settled

    // Moves the pill to the active chip; the leading edge outruns the trailing one.
    function sync(): void {
        row.forceLayout();
        if (!current)
            return;
        forward = current.x > start;
        start = current.x;
        end = current.x + current.width;
        Qt.callLater(() => root.settled = true);
    }

    implicitWidth: row.implicitWidth
    implicitHeight: 22
    onCurrentChanged: Qt.callLater(sync)

    Behavior on start {
        enabled: root.settled

        NumberAnimation {
            duration: root.forward ? 420 : 220
            easing.type: Easing.OutBack
            easing.overshoot: 1.1
        }
    }

    Behavior on end {
        enabled: root.settled

        NumberAnimation {
            duration: root.forward ? 220 : 420
            easing.type: Easing.OutBack
            easing.overshoot: 1.1
        }
    }

    Rectangle {
        readonly property real stretch: Math.max(0, root.end - root.start - (root.current?.width ?? 0))

        visible: root.current !== null
        x: root.start
        anchors.verticalCenter: parent.verticalCenter
        width: root.end - root.start
        height: root.height - Math.min(6, stretch * 0.18)
        radius: height / 2
        color: Theme.accent
    }

    Row {
        id: row
        spacing: 4

        Repeater {
            model: ScriptModel {
                values: Hyprland.workspaces.values.filter(w => w.id > 0 && w.monitor === root.monitor)
            }

            Item {
                id: chip

                required property HyprlandWorkspace modelData
                readonly property bool active: modelData.active

                function claim(): void {
                    if (active)
                        root.current = chip;
                }

                implicitWidth: Math.max(label.implicitWidth + 14, implicitHeight)
                implicitHeight: 22
                transform: Pressable {
                    target: chip
                    pressed: mouse.pressed
                }
                onActiveChanged: claim()
                onXChanged: Qt.callLater(root.sync)
                onWidthChanged: Qt.callLater(root.sync)
                Component.onCompleted: claim()

                Rectangle {
                    anchors.fill: parent
                    radius: height / 2
                    color: Qt.alpha(Theme.label, mouse.containsMouse && !chip.active ? 0.12 : 0)

                    Behavior on color {
                        ColorAnimation {
                            duration: Theme.quick
                        }
                    }
                }

                Text {
                    id: label
                    anchors.centerIn: parent
                    text: chip.modelData.id
                    color: chip.active ? Theme.onSolid : Theme.label
                    opacity: chip.active || chip.modelData.toplevels.values.length > 0 ? 1 : 0.55
                    font.family: Theme.sans
                    font.pixelSize: Theme.fontSize.body
                    font.weight: Font.DemiBold
                    renderType: Text.CurveRendering

                    Behavior on color {
                        ColorAnimation {
                            duration: Theme.quick
                        }
                    }
                }

                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Hyprland.dispatch(`hl.dsp.focus({ workspace = ${chip.modelData.id} })`)
                }
            }
        }
    }
}
