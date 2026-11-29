import QtQuick

// The tower seen from above. Wedge angle is the swing, wedge length is the
// fan speed, wedge colour says fan or heat. Geometry follows design/src/b.js.
Item {
    id: dial

    property bool on: true
    property bool stale: false
    property var mode: 5
    property int swing: 0
    property real room: 0
    property bool heating: false
    property int target: 22

    property color live
    property color line
    property color dim
    property color fg
    property color card
    property color well
    property color heat
    property string font: "Rubik"

    signal swingPicked(int deg)
    signal speedStep(int dir)

    readonly property real c: 116
    readonly property real rHub: 49
    readonly property real rMax: 100
    readonly property real rRing: 108
    readonly property real half: (swing || 24) / 2
    readonly property real reach: mode === "auto" ? 0.64 : mode === "sleep" ? 0.22 : mode === "turbo" ? 1 : 0.28 + (mode - 1) * 0.08
    readonly property real ro: rHub + reach * (rMax - rHub)

    width: 232
    height: 232

    readonly property var paintKey: [on, mode, half, ro, live, line, dim, fg, card]
    onPaintKeyChanged: canvas.requestPaint()

    Canvas {
        id: canvas
        anchors.fill: parent
        antialiasing: true

        function rgba(col, a) {
            return "rgba(" + Math.round(col.r * 255) + "," + Math.round(col.g * 255) + "," + Math.round(col.b * 255) + "," + a + ")";
        }
        // Angles in degrees from straight ahead (up), clockwise.
        function rad(deg) {
            return (deg - 90) * Math.PI / 180;
        }
        function pt(deg, r) {
            const t = deg * Math.PI / 180;
            return [dial.c + r * Math.sin(t), dial.c - r * Math.cos(t)];
        }
        function dashed(ctx, pts, dash, gap) {
            let draw = true, left = dash;
            ctx.beginPath();
            ctx.moveTo(pts[0][0], pts[0][1]);
            for (let i = 1; i < pts.length; i++) {
                let [x0, y0] = pts[i - 1];
                const [x1, y1] = pts[i];
                let seg = Math.hypot(x1 - x0, y1 - y0);
                while (seg > 0) {
                    const step = Math.min(seg, left);
                    const f = step / Math.hypot(x1 - x0, y1 - y0);
                    x0 += (x1 - x0) * f;
                    y0 += (y1 - y0) * f;
                    draw ? ctx.lineTo(x0, y0) : ctx.moveTo(x0, y0);
                    seg -= step;
                    left -= step;
                    if (left <= 0) {
                        draw = !draw;
                        left = draw ? dash : gap;
                    }
                }
            }
            ctx.stroke();
        }
        function arcPts(h, r, back) {
            const pts = [];
            const n = Math.max(2, Math.ceil(h * 2 * r * Math.PI / 180 / 2));
            for (let i = 0; i <= n; i++) {
                const a = -h + 2 * h * i / n;
                pts.push(pt(back ? -a : a, r));
            }
            return pts;
        }

        onPaint: {
            const ctx = getContext("2d");
            const c = dial.c, h = dial.half;
            ctx.reset();
            ctx.lineCap = "round";

            ctx.strokeStyle = rgba(dial.line, 1);
            ctx.lineWidth = 1.5;
            ctx.beginPath();
            ctx.arc(c, c, dial.rRing, 0, 2 * Math.PI);
            ctx.stroke();
            ctx.lineCap = "butt";
            for (let a = 0; a < 360; a += 30) {
                const p0 = pt(a, dial.rRing - (a ? 5 : 9)), p1 = pt(a, dial.rRing);
                ctx.beginPath();
                ctx.moveTo(p0[0], p0[1]);
                ctx.lineTo(p1[0], p1[1]);
                ctx.stroke();
            }

            if (dial.on) {
                ctx.fillStyle = rgba(dial.live, dial.mode === "turbo" ? 0.32 : 0.2);
                ctx.beginPath();
                ctx.arc(c, c, dial.ro, rad(-h), rad(h), false);
                ctx.arc(c, c, dial.rHub, rad(h), rad(-h), true);
                ctx.closePath();
                ctx.fill();

                ctx.strokeStyle = rgba(dial.live, 0.7);
                ctx.lineWidth = 1.5;
                ctx.lineCap = "round";
                const step = dial.mode === "turbo" ? 6 : 9, hh = Math.max(5, h - 6);
                for (let r = dial.rHub + step; r < dial.ro - 1; r += step) {
                    ctx.beginPath();
                    ctx.arc(c, c, r, rad(-hh), rad(hh), false);
                    ctx.stroke();
                }
                if (dial.mode === "auto")
                    dashed(ctx, arcPts(h, dial.ro, false), 2, 5);
            } else {
                // No air: a dashed outline of where the wedge would be.
                const ro = dial.rHub + 0.5 * (dial.rMax - dial.rHub);
                const pts = arcPts(h, ro, false).concat(arcPts(h, dial.rHub, true));
                pts.push(pts[0]);
                ctx.strokeStyle = rgba(dial.line, 1);
                ctx.lineWidth = 1.5;
                ctx.lineCap = "butt";
                dashed(ctx, pts, 3, 4);
            }

            ctx.strokeStyle = rgba(dial.on ? dial.live : dial.dim, 1);
            ctx.lineWidth = 3;
            ctx.lineCap = "round";
            ctx.beginPath();
            ctx.arc(c, c, dial.rRing, rad(-h), rad(h), false);
            ctx.stroke();

            for (const a of [-h, h]) {
                const p = pt(a, dial.rRing);
                ctx.beginPath();
                ctx.arc(p[0], p[1], 7, 0, 2 * Math.PI);
                ctx.fillStyle = rgba(dial.fg, 1);
                ctx.fill();
                ctx.strokeStyle = rgba(dial.card, 1);
                ctx.lineWidth = 3;
                ctx.stroke();
            }
        }
    }

    Rectangle {
        x: 72
        y: 72
        width: 88
        height: 88
        radius: 44
        color: dial.well
        border.width: 2
        border.color: dial.on ? dial.live : dial.line

        Column {
            anchors.centerIn: parent
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: isNaN(dial.room) ? "—" : dial.room.toFixed(1) + "°"
                color: dial.stale ? dial.dim : dial.fg
                font.family: dial.font
                font.weight: Font.Light
                font.pixelSize: 26
                font.features: ({ "tnum": 1 })
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: dial.heating ? "to " + dial.target + "°" : "room"
                color: dial.heating ? dial.heat : dial.dim
                font.family: dial.font
                font.pixelSize: 11
            }
        }
    }

    // Drag anywhere: the pointer's angle from straight ahead, doubled, in 5° steps.
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        function pick(m) {
            const dx = m.x - dial.c, dy = dial.c - m.y;
            if (dx === 0 && dy === 0)
                return;
            const a = Math.abs(Math.atan2(dx, dy)) * 180 / Math.PI;
            const d = Math.round(a * 2 / 5) * 5;
            dial.swingPicked(d < 20 ? 0 : Math.max(30, Math.min(350, d)));
        }
        onPressed: m => pick(m)
        onPositionChanged: m => {
            if (pressed)
                pick(m);
        }
        onWheel: w => {
            const direction = Math.sign(w.angleDelta.y || w.angleDelta.x);
            if (direction)
                dial.speedStep(direction);
        }
    }
}
