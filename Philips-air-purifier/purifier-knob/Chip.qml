import QtQuick

// Choice chip or on/off toggle: 28 high, radius 14, state carried in words.
Rectangle {
    id: chip

    property alias text: label.text
    property bool on: false
    property color line
    property color dim
    property color sel
    property color selInk
    property string font: "Rubik"
    property int pad: 10

    signal clicked

    implicitWidth: label.implicitWidth + 2 * pad
    implicitHeight: 28
    radius: height / 2
    color: on ? sel : "transparent"
    border.width: 1
    border.color: on ? sel : line

    Text {
        id: label
        anchors.centerIn: parent
        color: chip.on ? chip.selInk : chip.dim
        font.family: chip.font
        font.pixelSize: 12
        font.weight: chip.on ? Font.Medium : Font.Normal
        font.features: ({ "tnum": 1 })
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: chip.clicked()
    }
}
