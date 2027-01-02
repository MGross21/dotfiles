import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.services
import qs.ui

Scope {
    id: root

    property string kind: ""
    property bool ready: false

    function show(k: string): void {
        if (!ready)
            return;
        kind = k;
        hide.restart();
    }

    Timer {
        running: true
        interval: 1500
        onTriggered: root.ready = true
    }

    Timer {
        id: hide
        interval: 1400
        onTriggered: root.kind = ""
    }

    Connections {
        target: Audio

        function onVolumeChanged(): void {
            root.show("volume");
        }

        function onMutedChanged(): void {
            root.show("volume");
        }
    }

    Connections {
        target: Brightness

        function onValueChanged(): void {
            root.show("brightness");
        }
    }

    LazyLoader {
        active: root.kind !== ""

        PanelWindow {
            screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
            WlrLayershell.namespace: "quickshell:osd"
            WlrLayershell.layer: WlrLayer.Overlay
            exclusionMode: ExclusionMode.Ignore
            anchors.bottom: true
            margins.bottom: 80
            implicitWidth: 280
            implicitHeight: 48
            color: "transparent"
            mask: Region {}

            Row {
                anchors.centerIn: parent
                spacing: 12

                Glyph {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 20
                    text: root.kind === "volume" ? Audio.glyph : "light_mode"
                    font.pixelSize: Theme.fontSize.icon
                }

                Slider {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 170
                    enabled: false
                    value: root.kind === "volume" ? (Audio.muted ? 0 : Audio.volume) : Brightness.value
                }

                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 34
                    horizontalAlignment: Text.AlignRight
                    text: `${Math.round((root.kind === "volume" ? (Audio.muted ? 0 : Audio.volume) : Brightness.value) * 100)}`
                    font.weight: Font.DemiBold
                }
            }
        }
    }
}
