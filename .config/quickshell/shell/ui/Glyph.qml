import QtQuick
import qs.services

// `text` is a name from modules/nixos/desktop/shell/icons.txt.
Text {
    property bool filled
    property real fill: filled ? 1 : 0

    color: Theme.text
    font.family: Theme.icons
    font.pixelSize: Theme.fontSize.icon
    // Stepped, since every distinct axis value caches its own glyphs.
    font.variableAxes: ({
            FILL: Math.round(fill * 4) / 4
        })
    renderType: Text.CurveRendering
    verticalAlignment: Text.AlignVCenter
    horizontalAlignment: Text.AlignHCenter

    Behavior on fill {
        NumberAnimation {
            duration: Theme.quick
        }
    }
}
