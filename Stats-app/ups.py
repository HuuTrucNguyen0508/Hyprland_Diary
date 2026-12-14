"""The Green Cell UPS powers both trucserver and the main PC.

Only the desktop has the USB cable. It sends readings and queued power events
over Tailscale while awake. The server stays on battery during a cut.
"""
import threading
import time

FRESH = 45          # s: an older reading is shown as stale (PC asleep, off, or agent stopped)
KEEP = ("ups.status", "battery.charge", "battery.runtime", "battery.voltage", "ups.load",
        "input.voltage", "output.voltage", "input.frequency", "device.mfr")
LEVELS = {"info", "ok", "warning", "critical"}
MAX_BODY = 64 * 1024


def _num(v):
    try:
        return float(v) if v not in (None, "") else None
    except (TypeError, ValueError):
        return None


class UPS:
    def __init__(self, store):
        self.store = store
        self.lock = threading.Lock()
        self.vars, self.at, self.error = {}, 0.0, None
        self.on_battery_since, self.last_cut = None, None

    def ingest(self, data):
        """Takes one push from the desktop; returns the ids of the events it accepted."""
        raw = data.get("vars") or {}
        clean = {k: str(raw[k])[:40] for k in KEEP if k in raw} if isinstance(raw, dict) else {}
        accepted = []
        for ev in (data.get("events") or [])[:100]:
            try:
                eid, t, level, msg = str(ev["id"])[:64], int(ev["t"]), ev["level"], str(ev["msg"])[:400]
            except (KeyError, TypeError, ValueError):
                continue
            if level not in LEVELS:
                continue
            if not self._logged(t, msg):
                self.store.add_event(level, "power", msg, t)
            accepted.append(eid)
        cut = data.get("last_cut")
        with self.lock:
            self.vars, self.at = clean, time.time()
            self.error = str(data["error"])[:200] if data.get("error") else None
            self.on_battery_since = _num(data.get("on_battery_since"))
            self.last_cut = ({"start": _num(cut.get("start")), "end": _num(cut.get("end"))}
                             if isinstance(cut, dict) else None)
        return accepted

    def _logged(self, t, msg):
        # A push whose reply got lost is sent again; don't log its events twice.
        with self.store.lock:
            return any(e["t"] == t and e["kind"] == "power" and e["msg"] == msg
                       for e in self.store.events[-300:])

    def status(self):
        now = time.time()
        with self.lock:
            if not self.at:
                return {"seen": False}
            v = self.vars
            return {"seen": True, "age": now - self.at, "fresh": now - self.at < FRESH,
                    "error": self.error, "status": v.get("ups.status", "").split(),
                    "charge": _num(v.get("battery.charge")), "runtime": _num(v.get("battery.runtime")),
                    "load": _num(v.get("ups.load")), "input_v": _num(v.get("input.voltage")),
                    "output_v": _num(v.get("output.voltage")), "battery_v": _num(v.get("battery.voltage")),
                    "on_battery_since": self.on_battery_since, "last_cut": self.last_cut}
