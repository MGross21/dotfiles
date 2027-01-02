import QtQuick

// Shrinks while `pressed`, then springs back.
Scale {
    id: root

    required property Item target
    property bool pressed
    property real factor: pressed ? 0.92 : 1

    origin.x: target.width / 2
    origin.y: target.height / 2
    xScale: factor
    yScale: factor

    Behavior on factor {
        SpringAnimation {
            spring: 6
            damping: 0.3
            epsilon: 0.002
        }
    }
}
