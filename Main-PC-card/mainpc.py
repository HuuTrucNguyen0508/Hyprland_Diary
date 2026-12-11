"""Main PC card for the stats page: wake the desktop, put it to sleep, show its backup.

Wake: runs ~/bin/wake-mainpc (Wi-Fi WoWLAN; works from sleep, not from shutdown).
Sleep: the desktop runs pc-remote-agent, which long-polls GET /api/pc/command from its
Tailscale IP; a sleep request is handed to it there. The PC never needs an open port.
Awake: Sunshine's port answers, or the agent polled in the last 75 s.
Backup: newest snapshot file in the restic repo the desktop backs up to every night.
"""
import os
import socket
import subprocess
import threading
import time

PC_IP = "100.82.114.81"
SUNSHINE_PORT = 47989
WAKE_CMD = os.path.expanduser("~/bin/wake-mainpc")
REPO = os.path.expanduser("~/backups/restic/desktop")
AGENT_FRESH = 75          # s since the agent's last poll that still counts as "awake"
ACTION_TIMEOUT = 120      # s to wait for the PC to wake or fall asleep
COMMAND_TTL = 60          # s a sleep request waits for the agent before it is dropped
STALE_AFTER = 48 * 3600   # no snapshot for this long: warning (emailed)


def tcp_open(host, port, timeout=2.0):
    try:
        with socket.create_connection((host, port), timeout=timeout):
            return True
    except OSError:
        return False


def dir_size(path):
    total = 0
    for root, _, files in os.walk(path):
        for f in files:
            try:
                total += os.lstat(os.path.join(root, f)).st_size
            except OSError:
                pass
    return total


class MainPC:
    def __init__(self, store, alarm_cls, fmt_dur, fmt_time):
        self.store, self.fmt_dur, self.fmt_time = store, fmt_dur, fmt_time
        self.cond = threading.Condition()
        self.sunshine = None
        self.agent_seen = 0.0
        self.action = None        # {"kind", "state": running|done|failed, "msg", "t"}
        self.command, self.command_t = None, 0.0
        self.backup, self.backup_at, self.size_at = {}, 0.0, 0.0
        self.alarm = alarm_cls(store, "backup_stale", 0, 0)
        threading.Thread(target=self.loop, daemon=True).start()

    # ----- state -----

    def awake(self, now):
        return bool(self.sunshine) or now - self.agent_seen < AGENT_FRESH

    def status(self):
        now = time.time()
        with self.cond:
            return {"awake": self.awake(now) if self.sunshine is not None else None,
                    "sunshine": bool(self.sunshine),
                    "agent": now - self.agent_seen < AGENT_FRESH,
                    "action": dict(self.action) if self.action else None,
                    "backup": dict(self.backup), "now": now}

    # ----- actions (from the page) -----

    def wake(self):
        with self.cond:
            if self.action and self.action["state"] == "running":
                return False
            self.action = {"kind": "wake", "state": "running", "t": time.time(),
                           "msg": "Sending the wake signal. This usually takes under a minute."}
        threading.Thread(target=self._run_wake, daemon=True).start()
        self.store.add_event("info", "pc", "Wake requested for the main PC from the stats page.")
        return True

    def _run_wake(self):
        try:
            subprocess.run([WAKE_CMD], capture_output=True, timeout=ACTION_TIMEOUT)
        except (OSError, subprocess.TimeoutExpired):
            pass   # the loop decides success from what it can see, not from the script

    def sleep(self):
        with self.cond:
            if self.action and self.action["state"] == "running":
                return False
            now = time.time()
            self.command, self.command_t = "suspend", now
            self.action = {"kind": "sleep", "state": "running", "t": now,
                           "msg": "Asking the PC to go to sleep."}
            self.cond.notify_all()
        self.store.add_event("info", "pc", "Sleep requested for the main PC from the stats page.")
        return True

    # ----- the desktop agent's long poll -----

    def next_command(self, wait=50):
        deadline = time.time() + wait
        with self.cond:
            self.agent_seen = time.time()
            while True:
                if self.command and time.time() - self.command_t < COMMAND_TTL:
                    cmd, self.command = self.command, None
                    if self.action and self.action["kind"] == "sleep":
                        self.action["msg"] = "The PC got the request and is going to sleep."
                    return cmd
                left = deadline - time.time()
                if left <= 0:
                    return None
                self.cond.wait(left)
                self.agent_seen = time.time()

    # ----- background checks -----

    def loop(self):
        while True:
            now = time.time()
            sun = tcp_open(PC_IP, SUNSHINE_PORT)
            with self.cond:
                self.sunshine = sun
                self._settle(now)
            if now - self.backup_at > 300:
                self._check_backup(now)
            with self.cond:
                busy = bool(self.action and self.action["state"] == "running")
            time.sleep(3 if busy else 15)

    def _settle(self, now):
        a = self.action
        if not a or a["state"] != "running":
            return
        age = now - a["t"]
        if a["kind"] == "wake":
            if self.awake(now):
                a.update(state="done", msg="The PC is awake." +
                         (" Sunshine is ready for Moonlight." if self.sunshine else ""))
            elif age > ACTION_TIMEOUT:
                a.update(state="failed", msg="The PC didn't wake. Wi-Fi wake works from sleep only, "
                         "so it may be shut down. Press its power button.")
        else:
            if self.command and now - self.command_t >= COMMAND_TTL:
                self.command = None
                a.update(state="failed", msg="The PC didn't pick up the request. "
                         "Its pc-remote-agent service may not be running.")
            elif not self.command and not self.sunshine and now - self.agent_seen > 20:
                a.update(state="done", msg="The PC is asleep.")
            elif age > ACTION_TIMEOUT:
                a.update(state="failed", msg="The PC got the request but is still awake. "
                         "Something may be blocking sleep, such as a running backup.")

    def _check_backup(self, now):
        snaps = os.path.join(REPO, "snapshots")
        info = {"exists": os.path.isdir(snaps)}
        try:
            times = [e.stat().st_mtime for e in os.scandir(snaps) if e.is_file()]
        except OSError:
            times = []
        info["count"] = len(times)
        info["last"] = max(times) if times else None
        if info["exists"] and now - self.size_at > 1800:
            self.size_at = now
            info["size"] = dir_size(REPO)
        else:
            info["size"] = self.backup.get("size")
        try:
            created = os.stat(os.path.join(REPO, "config")).st_mtime
        except OSError:
            created = None
        ref = info["last"] or created
        stale = bool(ref and now - ref > STALE_AFTER)
        info["stale"] = stale
        with self.cond:
            self.backup, self.backup_at = info, now
        last = info["last"]
        self.alarm.update(now, stale, stale, lambda: (
            "warning",
            (f"No desktop backup for {self.fmt_dur(now - last)} (last one {self.fmt_time(last)}). "
             if last else "The desktop has never finished a backup. ") +
            "On the PC, check: journalctl --user -u restic-backup"),
            "Desktop backups are running again")
