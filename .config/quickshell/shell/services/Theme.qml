pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property var data: ({})
    readonly property var colors: data.colors ?? ({})
    readonly property var bar: data.bar ?? ({
            height: 36,
            gap: 6,
            margin: 8,
            fill: "none"
        })
    readonly property int panelRadius: data.panelRadius ?? 20
    readonly property color label: data.label ?? "white"
    readonly property color text: data.labelLight ?? "white"
    readonly property color dim: Qt.alpha(text, 0.6)
    readonly property color faint: Qt.alpha(text, 0.08)
    readonly property color accent: colors.accent ?? "white"
    readonly property color urgent: colors.urgent ?? "red"
    readonly property color warn: colors.warn ?? "orange"
    readonly property color good: colors.good ?? "green"
    // Ink on accent and urgent fills.
    readonly property color onSolid: colors.bg ?? "black"
    readonly property string sans: data.fonts?.sans ?? "sans-serif"
    readonly property string mono: data.fonts?.mono ?? "monospace"
    readonly property string icons: iconFont.name
    readonly property var fontSize: ({
            small: 11,
            body: 13,
            title: 15,
            icon: 18
        })
    readonly property var radius: ({
            small: 10,
            medium: 14
        })
    // Milliseconds.
    readonly property int quick: 120
    readonly property color islandFill: bar.fill === "dark" ? Qt.rgba(0.04, 0.06, 0.05, 0.22) : "transparent"

    FontLoader {
        id: iconFont
        source: root.data.icons ? `file://${root.data.icons}` : ""
    }

    FileView {
        path: Quickshell.env("SHELL_THEME") || "/etc/quickshell/theme.json"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.data = JSON.parse(text())
    }
}
