import QtQuick
import "state.js" as St

// Direction B, "Sweep" (design/DESIGN.md). Only QtQuick, so the preview
// harness can render it offscreen. `ctl` provides: s (decoded state), age (s),
// col(name, fallback), set(patch), reconnect(), close().
Rectangle {
    id: card

    required property var ctl
    readonly property var s: ctl.s

    // View model
    readonly property bool noData: ctl.age === 1e9
    readonly property bool stale: ctl.age >= 600
    readonly property bool on: s.power && !stale
    readonly property bool heating: on && s.fn === "heat"
    readonly property bool quiet: !on
    readonly property int airIdx: St.AIR.indexOf(s.mode)
    readonly property string fnName: s.fn === "heat" ? "Heat" : s.fn === "fan" ? "Fan" : "Circulate"
    readonly property string hero: stale ? "No signal" : !s.power ? "Off" : s.fn === "heat" ? "Heat to " + s.target + "°" : fnName + " " + s.mode
    readonly property string modeHint: ({ auto: "follows the air sensors", sleep: "quiet, display dimmed", turbo: "full power" })[s.mode] || "of 10"
    readonly property real roomP: Math.max(0, Math.min(1, (s.room - 16) / 12))
    readonly property var timerPresets: [0, 1, 2, 3, 5, 9]

    // Tokens
    readonly property string font: "Rubik"
    readonly property color cardC: ctl.col("surfaceContainer", "#231e20")
    readonly property color well: ctl.col("surfaceContainerHigh", "#2d2729")
    readonly property color well2: ctl.col("surfaceContainerHighest", "#383234")
    readonly property color fg: ctl.col("onSurface", "#e9e0e2")
    readonly property color dim: ctl.col("onSurfaceVariant", "#d3c2c7")
    readonly property color accent: ctl.col("primary", "#ecb8cc")
    readonly property color accentInk: ctl.col("onPrimary", "#482535")
    readonly property color sel: ctl.col("primaryContainer", "#613b4c")
    readonly property color selInk: ctl.col("onPrimaryContainer", "#ffd8e6")
    readonly property color line: ctl.col("outlineVariant", "#4f4448")
    readonly property color err: ctl.col("error", "#f97386")
    readonly property color errC: ctl.col("errorContainer", "#871c34")
    readonly property color errInk: ctl.col("onErrorContainer", "#ff97a3")
    readonly property color heatInk: ctl.col("onError", "#490013")
    // Error hue turned 25° toward orange: warm in every scheme, never "fault".
    readonly property color heat: Qt.hsla((err.hslHue + 25 / 360) % 1, err.hslSaturation, err.hslLightness, 1)
    readonly property color live: heating ? heat : accent
    // Off and stale: controls keep working, so text steps down a tier instead of fading.
    readonly property color qFg: quiet ? dim : fg
    readonly property color qAccent: quiet ? sel : accent
    readonly property color qAccentInk: quiet ? selInk : accentInk
    readonly property color qHeat: quiet ? sel : heat
    readonly property color qHeatInk: quiet ? selInk : heatInk

    function stepAir(from, d) {
        const i = from < 0 ? (d > 0 ? 4 : 6) : from;
        return St.AIR[Math.max(0, Math.min(11, i + d))];
    }
    function stepSwing(d) {
        const n = s.swing + d;
        return n < 30 ? (d > 0 ? 30 : 0) : Math.min(350, n);
    }
    function stepTimer(d) {
        return Math.max(0, Math.min(St.TIMER.length - 1, s.timer + d));
    }

    width: 560
    height: body.implicitHeight + 44
    radius: 24
    color: cardC
    border.color: Qt.alpha(line, 0.6)
    border.width: 1

    focus: true
    Keys.onPressed: event => {
        const big = event.modifiers & Qt.ShiftModifier;
        const k = event.key;
        let p = null;
        if (k === Qt.Key_Escape || k === Qt.Key_Return || k === Qt.Key_Enter) {
            event.accepted = true;
            return;
        }
        if (k >= Qt.Key_1 && k <= Qt.Key_9)
            p = { mode: k - Qt.Key_0 };
        else if (k === Qt.Key_0)
            p = { mode: 10 };
        else
            switch (k) {
            case Qt.Key_Right: p = { mode: stepAir(airIdx, big ? 3 : 1) }; break;
            case Qt.Key_Left: p = { mode: stepAir(airIdx, big ? -3 : -1) }; break;
            case Qt.Key_Up: p = { target: Math.min(37, s.target + (big ? 5 : 1)) }; break;
            case Qt.Key_Down: p = { target: Math.max(1, s.target - (big ? 5 : 1)) }; break;
            case Qt.Key_PageUp: p = { swing: stepSwing(big ? 45 : 5) }; break;
            case Qt.Key_PageDown: p = { swing: stepSwing(big ? -45 : -5) }; break;
            case Qt.Key_Space:
            case Qt.Key_O: if (!event.isAutoRepeat) p = { power: !s.power }; break;
            case Qt.Key_F: p = { fn: "fan" }; break;
            case Qt.Key_C: p = { fn: "circulate" }; break;
            case Qt.Key_H: p = { fn: "heat" }; break;
            case Qt.Key_A: p = { mode: "auto" }; break;
            case Qt.Key_S: p = { mode: "sleep" }; break;
            case Qt.Key_T: p = { mode: "turbo" }; break;
            case Qt.Key_W: if (!event.isAutoRepeat) p = { swing: s.swing ? 0 : 90 }; break;
            case Qt.Key_Plus:
            case Qt.Key_Equal: p = { timer: stepTimer(1) }; break;
            case Qt.Key_Minus: p = { timer: stepTimer(-1) }; break;
            case Qt.Key_L: if (!event.isAutoRepeat) p = { light: !s.light }; break;
            case Qt.Key_B: if (!event.isAutoRepeat) p = { beep: !s.beep }; break;
            case Qt.Key_K: if (!event.isAutoRepeat) p = { lock: !s.lock }; break;
            case Qt.Key_R:
                if (stale && !event.isAutoRepeat)
                    ctl.reconnect();
                break;
            default: return;
            }
        if (p)
            ctl.set(p);
        event.accepted = true;
    }
    // Close on release: a still-held Esc would otherwise reach the window below.
    Keys.onReleased: event => {
        if (!event.isAutoRepeat && (event.key === Qt.Key_Escape || event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
            ctl.close();
            event.accepted = true;
        }
    }

    component Lbl: Text {
        color: card.qFg
        font.family: card.font
        font.pixelSize: 14
        font.features: ({ "tnum": 1 })
    }
    component Sub: Text {
        color: card.dim
        font.family: card.font
        font.pixelSize: 12
        font.features: ({ "tnum": 1 })
    }
    component Notice: Rectangle {
        id: notice
        property alias title: t.text
        property alias detail: d.text
        property bool error: false
        width: body.width
        height: col.implicitHeight + 20
        radius: 14
        color: error ? card.errC : card.well2
        Column {
            id: col
            x: 14
            y: 10
            width: parent.width - 28
            Text {
                id: t
                color: notice.error ? card.errInk : card.fg
                font.family: card.font
                font.pixelSize: 13
                font.weight: Font.Medium
            }
            Text {
                id: d
                width: parent.width
                wrapMode: Text.WordWrap
                color: notice.error ? card.errInk : card.dim
                font.family: card.font
                font.pixelSize: 12
            }
        }
    }
    // Clickable labels under a slider, centred on the spot they jump to.
    component Mark: Text {
        id: mark
        property real p: 0
        property var patch: null
        property bool current: false
        property Item track
        x: p * (track.width - 22) + 11 - implicitWidth / 2
        color: current ? card.qFg : card.dim
        font.family: card.font
        font.pixelSize: 12
        font.weight: current ? Font.Medium : Font.Normal
        font.underline: patch !== null && markArea.containsMouse
        font.features: ({ "tnum": 1 })
        MouseArea {
            id: markArea
            anchors.fill: parent
            anchors.margins: -6
            enabled: mark.patch !== null
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: card.ctl.set(mark.patch)
        }
    }

    Column {
        id: body
        x: 22
        y: 22
        width: parent.width - 44
        spacing: 18

        Notice {
            visible: card.stale
            title: card.noData ? "No update yet" : "No update for " + St.ageText(card.ctl.age).replace(" ago", "")
            detail: card.noData ? "The watcher has not written any state. Press Reconnect." : "These are the last values the purifier sent."
        }
        Notice {
            visible: !!card.s.err && !card.stale
            error: true
            title: "Error " + card.s.err
            detail: "The purifier reports a fault. Check its display."
        }

        Item {
            width: body.width
            height: rightCol.implicitHeight

            // Left: dial, swing presets, toggles at the bottom.
            Item {
                id: left
                width: 232
                height: parent.height

                Dial {
                    id: dial
                    on: card.on
                    stale: card.stale
                    mode: card.s.mode
                    swing: card.s.swing
                    room: card.noData ? NaN : card.s.room
                    heating: card.heating
                    target: card.s.target
                    live: card.live
                    line: card.line
                    dim: card.dim
                    fg: card.fg
                    card: card.cardC
                    well: card.well
                    heat: card.heat
                    onSwingPicked: d => {
                        if (d !== card.s.swing)
                            card.ctl.set({ swing: d });
                    }
                    onSpeedStep: d => card.ctl.set({ mode: card.stepAir(card.airIdx, d) })
                }

                Item {
                    y: dial.height + 12
                    width: parent.width
                    height: 19
                    WheelHandler {
                        target: null
                        onWheel: event => {
                            const direction = Math.sign(event.angleDelta.y);
                            if (!direction)
                                return;
                            const swing = card.stepSwing(direction * 5);
                            if (swing !== card.s.swing)
                                card.ctl.set({ swing });
                        }
                    }

                    Text {
                        id: swingLbl
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Swing"
                        color: card.fg
                        font.family: card.font
                        font.pixelSize: 14
                    }
                    Text {
                        anchors.left: swingLbl.right
                        anchors.leftMargin: 10
                        anchors.baseline: swingLbl.baseline
                        text: card.s.swing ? card.s.swing + "°" : "Off"
                        color: card.fg
                        font.family: card.font
                        font.pixelSize: 14
                        font.features: ({ "tnum": 1 })
                    }
                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 10
                        Repeater {
                            model: [0, 45, 90, 180, 350]
                            Text {
                                id: link
                                required property int modelData
                                readonly property bool current: card.s.swing === modelData
                                text: modelData || "Off"
                                color: current ? card.fg : card.dim
                                font.family: card.font
                                font.pixelSize: 12
                                font.weight: current ? Font.Medium : Font.Normal
                                font.underline: linkArea.containsMouse
                                MouseArea {
                                    id: linkArea
                                    anchors.fill: parent
                                    anchors.margins: -5
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: card.ctl.set({ swing: link.modelData })
                                }
                            }
                        }
                    }
                }

                Row {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    spacing: 4
                    Repeater {
                        model: [{ k: "light", t: "Light" }, { k: "beep", t: "Beep" }, { k: "lock", t: "Lock" }]
                        Chip {
                            required property var modelData
                            readonly property bool isOn: card.s[modelData.k]
                            width: (parent.width - 8) / 3
                            pad: 0
                            text: modelData.t + (isOn ? " on" : " off")
                            on: isOn
                            line: card.line
                            dim: card.dim
                            sel: card.sel
                            selInk: card.selInk
                            onClicked: {
                                const p = {};
                                p[modelData.k] = !isOn;
                                card.ctl.set(p);
                            }
                        }
                    }
                }
            }

            // Right: sentence + power, then the controls.
            Column {
                id: rightCol
                x: 232 + 24
                width: body.width - x
                spacing: 16

                Item {
                    width: parent.width
                    height: 40

                    Text {
                        anchors.left: parent.left
                        anchors.right: power.left
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        text: card.hero
                        color: card.stale || !card.s.power ? card.dim : card.heating ? card.heat : card.accent
                        font.family: card.font
                        font.weight: Font.Light
                        font.pixelSize: 30
                        font.features: ({ "tnum": 1 })
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: 22
                        Behavior on color {
                            ColorAnimation {
                                duration: 160
                            }
                        }
                    }

                    Rectangle {
                        id: power
                        readonly property bool filled: card.stale || !card.s.power
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: powerLbl.implicitWidth + 28
                        height: 34
                        radius: 17
                        color: filled ? card.accent : "transparent"
                        border.width: 1
                        border.color: filled ? card.accent : card.line
                        Text {
                            id: powerLbl
                            anchors.centerIn: parent
                            text: card.stale ? "Reconnect" : card.s.power ? "Turn off" : "Turn on"
                            color: power.filled ? card.accentInk : card.fg
                            font.family: card.font
                            font.pixelSize: 13
                            font.weight: Font.Medium
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: card.stale ? card.ctl.reconnect() : card.ctl.set({ power: !card.s.power })
                        }
                    }
                }

                // Function: fan / circulate / heat
                Rectangle {
                    width: parent.width
                    height: 34
                    radius: 17
                    color: "transparent"
                    border.width: 1
                    border.color: card.line
                    Row {
                        x: 3
                        y: 3
                        spacing: 2
                        Repeater {
                            model: [{ k: "fan", t: "Fan" }, { k: "circulate", t: "Circulate" }, { k: "heat", t: "Heat" }]
                            Rectangle {
                                id: seg
                                required property var modelData
                                readonly property bool current: card.s.fn === modelData.k
                                readonly property bool isHeat: modelData.k === "heat"
                                width: (rightCol.width - 6 - 4) / 3
                                height: 28
                                radius: 14
                                color: !current ? "transparent" : isHeat ? card.qHeat : card.qAccent
                                Text {
                                    anchors.centerIn: parent
                                    text: seg.modelData.t
                                    color: !seg.current ? card.qFg : seg.isHeat ? card.qHeatInk : card.qAccentInk
                                    font.family: card.font
                                    font.pixelSize: 13
                                    font.weight: seg.current ? Font.Medium : Font.Normal
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: card.ctl.set({ fn: seg.modelData.k })
                                }
                            }
                        }
                    }
                }

                // Speed: Sleep, 1 to 10, Turbo on one axis. Auto is its own chip.
                Column {
                    width: parent.width
                    spacing: 4

                    Item {
                        width: parent.width
                        height: 24
                        Lbl {
                            id: speedLbl
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Speed"
                        }
                        Sub {
                            anchors.left: speedLbl.right
                            anchors.leftMargin: 8
                            anchors.baseline: speedLbl.baseline
                            text: card.modeHint
                        }
                        Chip {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            implicitHeight: 24
                            pad: 12
                            text: "Auto"
                            on: card.s.mode === "auto"
                            line: card.line
                            dim: card.dim
                            sel: card.sel
                            selInk: card.selInk
                            onClicked: card.ctl.set({ mode: card.s.mode === "auto" ? 5 : "auto" })
                        }
                    }

                    KnobSlider {
                        id: air
                        width: parent.width
                        from: 0
                        to: 11
                        stepSize: 1
                        value: Math.max(0, card.airIdx)
                        showValue: card.airIdx >= 0
                        opacity: card.quiet ? 0.55 : 1
                        fillColor: card.accent
                        trackColor: Qt.alpha(card.line, 0.9)
                        thumbColor: card.quiet ? card.dim : card.fg
                        thumbRing: card.cardC
                        onMoved: v => card.ctl.set({ mode: St.AIR[v] })
                    }

                    Item {
                        width: parent.width
                        height: 18 + 2
                        Mark {
                            y: 2
                            track: air
                            p: 0
                            text: "Sleep"
                            current: card.airIdx === 0
                            patch: ({ mode: "sleep" })
                        }
                        Mark {
                            readonly property bool between: card.airIdx > 1 && card.airIdx < 10
                            y: 2
                            track: air
                            p: between ? card.airIdx / 11 : 5 / 11
                            text: between ? card.s.mode : "5"
                            current: between
                            patch: between ? null : { mode: 5 }
                        }
                        Mark {
                            y: 2
                            track: air
                            p: 1
                            text: "Turbo"
                            current: card.airIdx === 11
                            patch: ({ mode: "turbo" })
                        }
                    }
                }

                // Heat target, always shown; "when set to heat" while it is not.
                Column {
                    width: parent.width
                    spacing: 4

                    Item {
                        width: parent.width
                        height: 24
                        Lbl {
                            id: heatLbl
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Heat to"
                        }
                        Sub {
                            anchors.left: heatLbl.right
                            anchors.leftMargin: 8
                            anchors.baseline: heatLbl.baseline
                            text: card.s.fn === "heat" ? "" : "when set to heat"
                        }
                        Lbl {
                            anchors.right: parent.right
                            anchors.baseline: heatLbl.baseline
                            text: card.s.target + " °C"
                            color: card.heating ? card.heat : card.qFg
                        }
                    }

                    KnobSlider {
                        id: target
                        width: parent.width
                        from: 16
                        to: 28
                        stepSize: 1
                        value: card.s.target
                        opacity: card.quiet ? 0.55 : 1
                        thumbColor: card.quiet ? card.dim : card.heating ? card.heat : card.fg
                        thumbRing: card.cardC
                        trackGradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop {
                                position: 0
                                color: card.line
                            }
                            GradientStop {
                                position: 1
                                color: card.s.fn === "heat" ? card.qHeat : card.dim
                            }
                        }
                        onMoved: v => card.ctl.set({ target: v })
                    }

                    Item {
                        width: parent.width
                        height: 18 + 2
                        Mark {
                            y: 2
                            visible: card.noData || card.roomP > 0.18
                            track: target
                            p: 0
                            text: "16°"
                            patch: ({ target: 16 })
                        }
                        Mark {
                            id: roomMark
                            y: 2
                            visible: !card.noData
                            track: target
                            p: card.roomP
                            text: "room " + card.s.room.toFixed(1) + "°"
                            Rectangle {
                                x: parent.width / 2
                                y: -9
                                width: 1
                                height: 8
                                color: card.dim
                            }
                        }
                        Mark {
                            y: 2
                            visible: card.roomP < 0.72
                            track: target
                            p: 1
                            text: "28°"
                            patch: ({ target: 28 })
                        }
                    }
                }

                Row {
                    width: parent.width
                    spacing: 4
                    WheelHandler {
                        target: null
                        onWheel: event => {
                            const direction = Math.sign(event.angleDelta.y);
                            if (!direction)
                                return;
                            const timer = card.stepTimer(direction);
                            if (timer !== card.s.timer)
                                card.ctl.set({ timer });
                        }
                    }
                    Column {
                        width: 46
                        anchors.verticalCenter: parent.verticalCenter
                        Lbl { text: "Timer" }
                        Sub {
                            visible: !card.timerPresets.includes(card.s.timer)
                            text: St.TIMER[card.s.timer] || ""
                        }
                    }
                    Repeater {
                        model: card.timerPresets
                        Chip {
                            required property int modelData
                            width: (rightCol.width - 46 - 4 * 6) / 6
                            pad: 0
                            text: St.TIMER[modelData]
                            on: card.s.timer === modelData
                            line: card.line
                            dim: card.dim
                            sel: card.sel
                            selInk: card.selInk
                            onClicked: card.ctl.set({ timer: modelData })
                        }
                    }
                }
            }
        }

        Rectangle {
            width: body.width
            height: 1
            color: Qt.alpha(card.line, 0.7)
        }

        // Readings strip, spread edge to edge.
        Row {
            id: strip
            width: body.width
            spacing: (width - readings.reduce((a, r) => a + r, 0)) / 5
            property var readings: [0, 0, 0, 0, 0, 0]
            Repeater {
                model: [
                    { v: card.s.rh + " %", u: "", t: "humidity" },
                    { v: String(card.s.pm), u: "µg/m³", t: "PM2.5" },
                    { v: St.quality(card.s.iai, card.s.pm), u: "", t: card.noData ? "air quality" : "allergens " + card.s.iai + ", gas " + card.s.gas },
                    { v: card.s.filterLeft + " h", u: "", t: "filter left" },
                    { v: card.s.preLeft + " h", u: "", t: "to pre-filter clean" },
                    { v: "−" + Math.abs(card.s.rssi) + " dBm", u: "", t: "Wi-Fi" }
                ]
                Column {
                    id: reading
                    required property var modelData
                    required property int index
                    onImplicitWidthChanged: {
                        const r = strip.readings.slice();
                        r[index] = implicitWidth;
                        strip.readings = r;
                    }
                    Row {
                        spacing: 3
                        Text {
                            text: card.noData ? "—" : reading.modelData.v
                            color: card.stale ? card.dim : card.fg
                            font.family: card.font
                            font.pixelSize: 16
                            font.features: ({ "tnum": 1 })
                        }
                        Text {
                            visible: !card.noData && reading.modelData.u !== ""
                            anchors.baseline: parent.children[0].baseline
                            text: reading.modelData.u
                            color: card.dim
                            font.family: card.font
                            font.pixelSize: 11
                        }
                    }
                    Sub {
                        text: reading.modelData.t
                    }
                }
            }
        }

        Item {
            width: body.width
            height: 14
            Text {
                anchors.left: parent.left
                anchors.right: updated.left
                anchors.rightMargin: 16
                text: "Drag the wedge for swing   scroll speed   ← → speed   ↑ ↓ heat   Esc close"
                color: Qt.alpha(card.dim, 0.8)
                font.family: card.font
                font.pixelSize: 11
                elide: Text.ElideRight
            }
            Text {
                id: updated
                anchors.right: parent.right
                text: card.noData ? "no data" : "updated " + St.ageText(card.ctl.age)
                color: Qt.alpha(card.dim, 0.8)
                font.family: card.font
                font.pixelSize: 11
                font.features: ({ "tnum": 1 })
            }
        }
    }
}
