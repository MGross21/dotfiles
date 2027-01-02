pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Polkit
import Quickshell.Wayland
import qs.services
import qs.ui

Scope {
    id: root

    PolkitAgent {
        id: agent
    }

    LazyLoader {
        active: agent.isActive && agent.flow !== null

        PolkitDialog {
            flow: agent.flow
        }
    }

    component PolkitDialog: PanelWindow {
        id: dialog

        required property AuthFlow flow
        readonly property bool failed: flow?.failed ?? false
        readonly property bool noticeIsError: flow?.supplementaryMessage ? flow.supplementaryIsError : failed
        readonly property string notice: flow?.supplementaryMessage || (failed ? "That didn't work. Try again." : "")

        function submit(): void {
            if (dialog.flow.isResponseRequired) {
                dialog.flow.submit(password.text);
                password.text = "";
            }
        }

        screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
        WlrLayershell.namespace: "quickshell:polkit"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        exclusionMode: ExclusionMode.Ignore
        implicitWidth: 400
        implicitHeight: column.implicitHeight + 48
        color: "transparent"

        Column {
            id: column
            x: 24
            y: 24
            width: parent.width - 48
            spacing: 12

            Row {
                spacing: 12

                Glyph {
                    text: "lock"
                    color: Theme.accent
                    font.pixelSize: Theme.fontSize.icon
                }

                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Authentication required"
                    font.pixelSize: Theme.fontSize.title
                    font.weight: Font.Bold
                }
            }

            Label {
                width: parent.width
                text: dialog.flow?.message ?? ""
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }

            Label {
                width: parent.width
                visible: !!dialog.flow?.selectedIdentity
                text: `as ${dialog.flow?.selectedIdentity?.displayName ?? ""}`
                color: Theme.dim
                font.pixelSize: Theme.fontSize.small
            }

            Rectangle {
                width: parent.width
                height: 38
                radius: Theme.radius.small
                color: Theme.faint
                border.color: dialog.failed ? Theme.urgent : Qt.alpha(Theme.text, 0.15)

                TextInput {
                    id: password
                    anchors.fill: parent
                    anchors.margins: 12
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.text
                    font.family: Theme.sans
                    font.pixelSize: Theme.fontSize.body
                    echoMode: dialog.flow?.responseVisible ? TextInput.Normal : TextInput.Password
                    focus: true
                    enabled: dialog.flow?.isResponseRequired ?? false
                    onAccepted: dialog.submit()
                    Keys.onEscapePressed: dialog.flow.cancelAuthenticationRequest()

                    Label {
                        anchors.fill: parent
                        visible: password.text === ""
                        text: dialog.flow?.inputPrompt.replace(/:\s*$/, "") || "Password"
                        color: Theme.dim
                    }
                }
            }

            Row {
                width: parent.width
                visible: dialog.notice !== ""
                spacing: 6

                Glyph {
                    id: errorMark
                    visible: dialog.noticeIsError
                    text: "error"
                    filled: true
                    color: Theme.urgent
                }

                Label {
                    width: parent.width - (errorMark.visible ? errorMark.width + parent.spacing : 0)
                    anchors.verticalCenter: parent.verticalCenter
                    text: dialog.notice
                    color: dialog.noticeIsError ? Theme.text : Theme.dim
                    wrapMode: Text.Wrap
                }
            }

            Row {
                anchors.right: parent.right
                spacing: 8

                BarButton {
                    tone: Theme.text
                    text: "Cancel"
                    onClicked: dialog.flow.cancelAuthenticationRequest()
                }

                BarButton {
                    tone: Theme.accent
                    active: true
                    text: "Authenticate"
                    onClicked: dialog.submit()
                }
            }
        }
    }
}
