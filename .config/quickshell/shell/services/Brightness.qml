pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property string device: ""
    property real max: 0
    property real value: -1

    Process {
        running: true
        command: ["sh", "-c", "for d in /sys/class/backlight/*; do [ -e \"$d/brightness\" ] && echo \"$d\" && exit; done"]
        stdout: StdioCollector {
            onStreamFinished: root.device = text.trim()
        }
    }

    FileView {
        path: root.device === "" ? "" : root.device + "/max_brightness"
        onLoaded: root.max = Number(text())
    }

    FileView {
        path: root.device === "" ? "" : root.device + "/actual_brightness"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: if (root.max > 0)
            root.value = Number(text()) / root.max
    }
}
