// Purifier Knob: Philips AMF870 purifier, fan and heater popup (Alt+F3).
// State comes from purifier-watch.service's cache; writes go through
// `purifier raw`, one process at a time, latest values win.

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import "state.js" as St

ShellRoot {
    id: shell

    readonly property string home: Quickshell.env("HOME")
    readonly property string stateDir: Quickshell.env("XDG_STATE_HOME") || home + "/.local/state"
    readonly property string purifier: home + "/.local/bin/purifier"

    property var scheme: ({})
    function col(name, fallback) {
        return scheme[name] ? "#" + scheme[name] : fallback;
    }

    property var dev: ({})
    property real ts: 0
    property real now: Date.now() / 1000
    // Each key points to its newest request. The queue and active batch keep
    // the same request objects so an older result cannot retire a newer edit.
    property var overrides: ({})
    property var pending: ({})
    property var inFlight: ({})
    property real sentAt: 0
    property bool closing: false

    readonly property int age: ts > 0 ? Math.max(0, Math.floor(now - ts)) : 1e9
    readonly property var s: St.decode(dev, overrides)

    function set(patch) {
        const kv = St.toKeys(patch);
        const keys = Object.keys(kv);
        if (keys.every(k => overrides[k]?.v === kv[k]))
            return;
        const ov = Object.assign({}, overrides), pend = Object.assign({}, pending);
        for (const k of keys)
            ov[k] = pend[k] = { v: kv[k] };
        overrides = ov;
        pending = pend;
        flush.restart();
    }
    function finishWrite(ok) {
        const ov = Object.assign({}, overrides);
        const expires = Date.now() + 5000;
        for (const k in inFlight) {
            if (ov[k] !== inFlight[k])
                continue;
            if (ok)
                ov[k] = { v: ov[k].v, sentAt, expires };
            else
                delete ov[k];
        }
        inFlight = {};
        overrides = ov;
        prune();
        if (Object.keys(pending).length) {
            if (!flush.running)
                flush.start();
        } else if (closing) {
            Qt.quit();
        }
    }
    function prune() {
        const ov = {}, t = Date.now();
        let changed = false;
        for (const k in overrides) {
            const o = overrides[k];
            if (o.expires && (t >= o.expires || (ts > o.sentAt && dev[k] === o.v)))
                changed = true;
            else
                ov[k] = o;
        }
        if (changed)
            overrides = ov;
    }
    function reconnect() {
        Quickshell.execDetached(["systemctl", "--user", "restart", "purifier-watch.service"]);
    }
    function close() {
        closing = true;
        if (!Object.keys(pending).length && !Object.keys(inFlight).length)
            Qt.quit();
    }

    IpcHandler {
        target: "purifier"
        function toggle(): void {
            if (shell.closing)
                shell.closing = false;
            else
                shell.close();
        }
    }

    FileView {
        path: shell.home + "/.local/state/caelestia/scheme.json"
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                shell.scheme = JSON.parse(text()).colours || {};
            } catch (e) {}
        }
    }

    // The watcher replaces the file by rename, so poll as well as watch.
    FileView {
        id: status
        path: shell.stateDir + "/philips-air/status.json"
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const d = JSON.parse(text());
                if (!d.status || typeof d.status !== "object" || Array.isArray(d.status)
                        || typeof d.ts !== "number" || d.ts <= shell.ts)
                    return;
                shell.dev = d.status;
                shell.ts = d.ts;
                shell.prune();
            } catch (e) {}
        }
    }
    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: {
            shell.now = Date.now() / 1000;
            status.reload();
            shell.prune();
        }
    }

    // Debounce so a drag sends one write when it settles, not one per step.
    Process {
        id: writer
        onExited: (code, status) => shell.finishWrite(code === 0 && status === 0)
        // A missing executable reports running=false without emitting exited.
        onRunningChanged: {
            if (!running && Object.keys(shell.inFlight).length)
                shell.finishWrite(false);
        }
    }
    Timer {
        id: flush
        interval: 300
        onTriggered: {
            const keys = Object.keys(shell.pending);
            if (!keys.length)
                return;
            if (writer.running)
                return;
            shell.inFlight = shell.pending;
            shell.pending = {};
            shell.sentAt = Date.now() / 1000;
            writer.command = [shell.purifier, "raw"].concat(keys.map(k => k + "=" + shell.inFlight[k].v));
            writer.running = true;
        }
    }

    PanelWindow {
        id: win

        visible: !shell.closing
        screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
        anchors.top: true
        margins.top: 64
        exclusionMode: ExclusionMode.Ignore
        implicitWidth: dash.width
        implicitHeight: dash.height
        color: "transparent"

        WlrLayershell.namespace: "purifier-knob"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        // Close on click outside, armed after the surface maps (see Light Knob).
        HyprlandFocusGrab {
            id: grab
            windows: [win]
            onCleared: shell.close()
        }
        Timer {
            interval: 150
            running: win.backingWindowVisible
            onTriggered: grab.active = true
        }

        Dashboard {
            id: dash
            ctl: shell
        }
    }
}
