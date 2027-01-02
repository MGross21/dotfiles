pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Singleton {
    id: root

    readonly property var modes: [
        {
            id: "extend",
            name: "Extend",
            glyph: "devices"
        },
        {
            id: "present",
            name: "Mirror",
            glyph: "cast"
        },
        {
            id: "internal",
            name: "Laptop",
            glyph: "computer"
        },
        {
            id: "external",
            name: "External",
            glyph: "desktop_windows"
        }
    ]

    // "single" while no external display is connected.
    property string mode: "single"
    readonly property var current: modes.find(m => m.id === mode) ?? modes[0]

    function refresh(): void {
        if (!status.running)
            status.running = true;
    }

    function apply(id: string): void {
        Quickshell.execDetached(["display-mode", id]);
        settle.restart();
    }

    Component.onCompleted: refresh()

    Connections {
        target: Hyprland

        function onRawEvent(event: HyprlandEvent): void {
            if (event.name.startsWith("monitor"))
                settle.restart();
        }
    }

    Timer {
        id: settle
        interval: 600
        onTriggered: root.refresh()
    }

    Process {
        id: status
        command: ["display-mode", "status"]
        stdout: StdioCollector {
            onStreamFinished: root.mode = text.trim() || "single"
        }
    }
}
