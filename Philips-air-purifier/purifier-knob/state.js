.pragma library
// Philips AMF870 key map (see ~/.local/bin/purifier and the diary topic
// Philips-air-purifier). Shared by shell.qml and the offscreen preview.

var AIR = ["sleep", 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, "turbo"];
var TIMER = ["Off", "30m", "1h", "2h", "3h", "4h", "5h", "6h", "7h", "8h", "9h", "10h", "11h", "12h"];

// `dev` is the watcher's status dict; `ov` maps device keys to {v, ...}
// for writes the device has not echoed back yet.
function decode(dev, ov) {
    function raw(k, d) {
        if (ov && ov[k] !== undefined)
            return ov[k].v;
        const v = dev ? dev[k] : undefined;
        return v === undefined || v === null ? d : v;
    }
    const m = raw("D0310C", 0);
    return {
        power: !!raw("D03102", 0),
        fn: ({ 1: "fan", 2: "circulate", 3: "heat" })[raw("D0310A", 1)] || "fan",
        mode: m === 0 ? "auto" : m === 17 ? "sleep" : m === 18 ? "turbo" : m,
        target: raw("D0310E", 22),
        swing: raw("D0320F", 0),
        timer: raw("D03110", 0),
        light: !!raw("D0312D", 0),
        beep: !!raw("D03130", 0),
        lock: !!raw("D03103", 0),
        room: raw("D03224", 0) / 10,
        rh: raw("D03125", 0),
        pm: raw("D03221", 0),
        iai: raw("D03120", 0),
        gas: raw("D03122", 0),
        filterLeft: raw("D0540E", 0),
        preLeft: raw("D0520D", 0),
        rssi: raw("rssi", 0),
        err: raw("D03240", 0)
    };
}

// A UI patch such as {mode: 5} or {swing: 90} as device keys. Picking a mode
// or a function also powers the device on, the same as the CLI.
function toKeys(p) {
    const kv = {};
    if ("power" in p)
        kv.D03102 = p.power ? 1 : 0;
    if ("fn" in p) {
        kv.D0310A = ({ fan: 1, circulate: 2, heat: 3 })[p.fn];
        kv.D03102 = 1;
    }
    if ("mode" in p) {
        kv.D0310C = p.mode === "auto" ? 0 : p.mode === "sleep" ? 17 : p.mode === "turbo" ? 18 : p.mode;
        kv.D03102 = 1;
    }
    if ("target" in p)
        kv.D0310E = p.target;
    if ("swing" in p)
        kv.D0320F = p.swing;
    if ("timer" in p)
        kv.D03110 = p.timer;
    if ("light" in p)
        kv.D0312D = p.light ? 100 : 0;
    if ("beep" in p)
        kv.D03130 = p.beep ? 100 : 0;
    if ("lock" in p)
        kv.D03103 = p.lock ? 1 : 0;
    return kv;
}

function ageText(age) {
    return age < 2 ? "just now" : age < 60 ? age + " s ago" : age < 3600 ? Math.round(age / 60) + " min ago" : Math.floor(age / 3600) + " h ago";
}

// Worse of the allergen index and PM2.5 bands from the Philips AMF870 manual.
function quality(iai, pm) {
    const band = Math.max(iai <= 3 ? 0 : iai <= 6 ? 1 : iai <= 9 ? 2 : 3, pm <= 12 ? 0 : pm <= 35 ? 1 : pm <= 55 ? 2 : 3);
    return ["Good", "Fair", "Poor", "Very poor"][band];
}
