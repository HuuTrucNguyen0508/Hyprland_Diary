import QtQuick

// Horizontal slider with a custom track. `from` may be larger than `to`,
// so the warmth slider can run from neutral (left) to warm (right).
Item {
    id: root

    property real from: 0
    property real to: 100
    property real stepSize: 1
    property real value: 0
    property real wheelStep: stepSize
    // False hides the thumb and fill, e.g. the speed slider in auto mode.
    property bool showValue: true

    property color trackColor: "#4f4448"
    property color fillColor: "#ecb8cc"
    property color thumbColor: "#e9e0e2"
    property color thumbRing: "#161214"
    // Leave unset for a plain two-tone track.
    property Gradient trackGradient: null

    readonly property real position: (value - from) / (to - from)

    signal moved(real value)

    implicitHeight: 28
    opacity: enabled ? 1 : 0.35

    function snap(v) {
        const lo = Math.min(from, to), hi = Math.max(from, to);
        const n = Math.round((v - from) / (stepSize * Math.sign(to - from)));
        return Math.max(lo, Math.min(hi, from + n * stepSize * Math.sign(to - from)));
    }

    function setFromX(x) {
        const p = Math.max(0, Math.min(1, (x - thumb.width / 2) / (width - thumb.width)));
        const v = snap(from + p * (to - from));
        if (!showValue || v !== value)
            moved(v);
    }

    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        x: thumb.width / 2 - height / 2
        width: parent.width - thumb.width + height
        height: root.trackGradient ? 10 : 6
        radius: height / 2
        color: root.trackColor
        gradient: root.trackGradient

        Rectangle {
            visible: !root.trackGradient && root.showValue
            height: parent.height
            radius: parent.radius
            width: thumb.x + thumb.width / 2 - track.x + radius
            color: root.fillColor
        }
    }

    Rectangle {
        id: thumb
        visible: root.showValue
        width: 22
        height: 22
        radius: 11
        anchors.verticalCenter: parent.verticalCenter
        x: Math.max(0, Math.min(1, root.position)) * (root.width - width)
        color: root.thumbColor
        border.color: root.thumbRing
        border.width: 3
        scale: drag.pressed ? 1.15 : 1

        Behavior on scale {
            NumberAnimation {
                duration: 120
                easing.type: Easing.OutCubic
            }
        }
    }

    MouseArea {
        id: drag
        anchors.fill: parent
        anchors.margins: -6
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
        onPressed: mouse => root.setFromX(mouse.x - 6)
        onPositionChanged: mouse => {
            if (pressed)
                root.setFromX(mouse.x - 6);
        }
        onWheel: wheel => {
            const dir = Math.sign(wheel.angleDelta.y || wheel.angleDelta.x);
            if (!dir)
                return;
            const v = root.snap(root.value + dir * root.wheelStep * Math.sign(root.to - root.from));
            if (!root.showValue || v !== root.value)
                root.moved(v);
        }
    }
}
