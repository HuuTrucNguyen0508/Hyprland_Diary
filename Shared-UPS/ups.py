"""The shared Green Cell UPS: it powers trucserver and the main PC.

The USB cable is on this server (since 2026-12-14). NUT runs here as the primary
(nut-driver@greencell, nut-server, nut-monitor); the main PC's upsmon is a secondary
over Tailscale. This module reads upsd on 127.0.0.1 every 5 s, logs power events
into the page's event list (kind "power", emailed), and keeps the state needed to
word them across restarts in ups_state.json.
"""
import json
import os
import socket
import threading
import time

NUT = ("127.0.0.1", 3493)
NAME = "greencell"
POLL = 5            # s between reads
FRESH = 45          # s: an older reading is shown as stale
NO_DATA_AFTER = 30  # s of failed reads before logging that the UPS is unreachable
KEEP = ("ups.status", "battery.charge", "battery.runtime", "battery.voltage", "ups.load",
        "input.voltage", "output.voltage", "input.frequency", "device.mfr")


def _num(v):
    try:
        return float(v) if v not in (None, "") else None
    except (TypeError, ValueError):
        return None


def fmt_dur(s):
    s = int(s)
    if s < 60:
        return f"{s} s"
    if s < 3600:
        return f"{s // 60} min {s % 60} s" if s < 600 else f"{s // 60} min"
    return f"{s // 3600} h {s % 3600 // 60} min"


def clock(t):
    return time.strftime("%H:%M", time.localtime(t))


def read_nut():
    """Returns (vars, None) or (None, error text) from upsd's LIST VAR."""
    try:
        with socket.create_connection(NUT, timeout=5) as s:
            s.sendall(f"LIST VAR {NAME}\n".encode())
            buf = b""
            while b"END LIST VAR" not in buf and not buf.startswith(b"ERR"):
                chunk = s.recv(4096)
                if not chunk:
                    break
                buf += chunk
                if len(buf) > 65536:
                    return None, "reply too long"
    except OSError as e:
        return None, f"upsd not answering ({e.strerror or e})"
    text = buf.decode(errors="replace")
    if text.startswith("ERR"):
        return None, {"ERR DATA-STALE": "data stale", "ERR DRIVER-NOT-CONNECTED": "driver not connected"}.get(
            text.split("\n")[0].strip(), text.split("\n")[0].strip())
    out = {}
    for line in text.splitlines():
        parts = line.split(" ", 3)
        if len(parts) == 4 and parts[0] == "VAR" and parts[2] in KEEP:
            out[parts[2]] = parts[3].strip().strip('"')[:40]
    return out, None


class UPS:
    def __init__(self, store, data_dir):
        self.store = store
        self.path = os.path.join(data_dir, "ups_state.json")
        self.lock = threading.Lock()
        self.vars, self.at, self.error = {}, 0.0, None
        s = self._load()
        self.flags = set(s.get("flags", []))
        self.on_battery_since = s.get("ob_since")
        self.last_cut = s.get("last_cut")
        self.fail_since, self.unreachable, self.starting = None, False, True

    def _load(self):
        try:
            with open(self.path) as f:
                return json.load(f)
        except (OSError, ValueError):
            return {}

    def _save(self):
        tmp = self.path + ".tmp"
        with open(tmp, "w") as f:
            json.dump({"flags": sorted(self.flags), "ob_since": self.on_battery_since,
                       "last_cut": self.last_cut}, f)
        os.replace(tmp, self.path)

    def _event(self, level, msg, t=None):
        self.store.add_event(level, "power", msg, t or time.time())

    def _pct(self, key):
        v = _num(self.vars.get(key))
        return f"{v:.0f}%" if v is not None else "?"

    def run(self):
        while True:
            try:
                self.step(time.time())
            except Exception as e:      # never let a bad reading kill the thread
                print(f"ups: {e!r}", flush=True)
            time.sleep(POLL)

    def step(self, now):
        vars_, err = read_nut()
        if vars_ is None:
            with self.lock:
                self.error = err
            self.fail_since = self.fail_since or now
            if not self.unreachable and now - self.fail_since >= NO_DATA_AFTER:
                self.unreachable = True
                self._event("warning", f"The server can't read the UPS ({err}). Check its USB cable, "
                                       "then: systemctl status nut-driver@greencell")
            return
        if self.unreachable:
            self._event("ok", f"The server can read the UPS again (lost for {fmt_dur(now - self.fail_since)}).")
        self.fail_since, self.unreachable = None, False
        flags = set(vars_.get("ups.status", "").split())
        with self.lock:
            self.vars, self.at, self.error = vars_, now, None
        if flags != self.flags:
            self.transition(self.flags, flags, now)
            self.flags = flags
            self._save()
        self.starting = False

    def transition(self, old, new, now):
        if "OB" in new and "OB" not in old:
            self.on_battery_since = now
            self._event("warning", f"Power cut. The server and the main PC are on the UPS "
                                   f"(battery {self._pct('battery.charge')}, load {self._pct('ups.load')}). "
                                   "Both shut down when the battery runs low.")
        elif "OL" in new and "OB" in old:
            start = self.on_battery_since or now
            if self.starting:
                msg = (f"Power is back and the server is up again. The UPS went on battery at {clock(start)} "
                       "and the server shut down before power returned.")
            else:
                msg = (f"Power is back after {fmt_dur(now - start)} on battery "
                       f"(battery now {self._pct('battery.charge')}).")
            self.last_cut = {"start": start, "end": now}
            self.on_battery_since = None
            self._event("ok", msg)
        if "LB" in new and "LB" not in old and "OB" in new:
            self._event("critical", f"UPS battery low ({self._pct('battery.charge')}). "
                                    "The main PC shuts down now, then the server.")
        if "RB" in new and "RB" not in old:
            self._event("warning", "The UPS reports that its battery needs replacing.")
        if "OVER" in new and "OVER" not in old:
            self._event("warning", f"The UPS is overloaded (load {self._pct('ups.load')}). "
                                   "Unplug something from its battery outlets.")

    def on_stop(self):
        """Called from statsd's SIGTERM handler: note a shutdown that happens on battery."""
        if "OB" in self.flags:
            self._event("critical", f"The server is shutting down on battery "
                                    f"(battery {self._pct('battery.charge')}, "
                                    f"on battery since {clock(self.on_battery_since or time.time())}).")

    def status(self):
        now = time.time()
        with self.lock:
            if not self.at:
                return {"seen": False, "error": self.error}
            v = self.vars
            # One failed read is noise; show the error once two in a row have failed.
            return {"seen": True, "age": now - self.at, "fresh": now - self.at < FRESH,
                    "error": self.error if now - self.at > 2 * POLL else None, "status": v.get("ups.status", "").split(),
                    "charge": _num(v.get("battery.charge")), "runtime": _num(v.get("battery.runtime")),
                    "load": _num(v.get("ups.load")), "input_v": _num(v.get("input.voltage")),
                    "output_v": _num(v.get("output.voltage")), "battery_v": _num(v.get("battery.voltage")),
                    "on_battery_since": self.on_battery_since, "last_cut": self.last_cut}
