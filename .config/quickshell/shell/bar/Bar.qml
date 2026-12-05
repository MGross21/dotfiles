import Quickshell
import Quickshell.Wayland
import qs.panels
import qs.services

Scope {
    id: root

    required property ShellScreen modelData

    // Reserves the exclusive zone; draws nothing and takes no input.
    PanelWindow {
        screen: root.modelData
        visible: Ui.barVisible
        WlrLayershell.namespace: "quickshell:bar"
        anchors {
            top: true
            left: true
            right: true
        }
        implicitHeight: Theme.bar.gap + Theme.bar.height
        exclusiveZone: implicitHeight
        color: "transparent"
        mask: Region {}
    }

    Island {
        screen: root.modelData
        anchors.left: true
        margins.left: Theme.bar.margin

        Workspaces {
            screen: root.modelData
        }
    }

    Island {
        screen: root.modelData

        Clock {
            screen: root.modelData
        }
    }

    Island {
        screen: root.modelData
        anchors.right: true
        margins.right: Theme.bar.margin

        Status {
            screen: root.modelData
        }
    }

    PanelHost {
        screen: root.modelData
    }
}
