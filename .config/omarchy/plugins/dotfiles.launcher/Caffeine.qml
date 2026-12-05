import QtQuick
import qs.Ui
import "services"

BarWidget {
    id: root
    moduleName: "dotfiles.launcher"

    readonly property bool revealed: !!bar && bar.centerSectionRevealHeld === true && bar.centerHoverRevealSuppressed !== true

    visible: IdleInhibit.enabled || revealed
    implicitWidth: button.implicitWidth
    implicitHeight: button.implicitHeight

    BarIconButton {
        id: button
        anchors.fill: parent
        bar: root.bar
        text: "󰅶"
        active: IdleInhibit.enabled
        dimmed: !IdleInhibit.enabled
        useActiveColor: false
        tooltipText: IdleInhibit.enabled ? "Caffeine on" : "Caffeine off"
        onPressed: IdleInhibit.enabled = !IdleInhibit.enabled
    }
}
