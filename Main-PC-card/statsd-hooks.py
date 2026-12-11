p = "statsd.py"
s = open(p).read()


def rep(a, b):
    global s
    assert s.count(a) == 1, a
    s = s.replace(a, b)


rep("from urllib.parse import parse_qs, urlparse\n", "from urllib.parse import parse_qs, urlparse\n\nimport mainpc\n")
rep('MAIL_WARN_KINDS = {"hot",', 'MAIL_WARN_KINDS = {"backup_stale", "hot",')
rep("COLLECTOR = None   # created in main\n",
    "COLLECTOR = None   # created in main\nMAINPC = None      # main PC card (mainpc.py), created in main\n")
rep('''        elif path == "/healthz":''', '''        elif path == "/api/pc":
            self.send_json(MAINPC.status())
        elif path == "/api/pc/command":
            # Long poll from the desktop's pc-remote-agent; nobody else may take its commands.
            if self.client_address[0] != mainpc.PC_IP:
                self.send(403, b"forbidden\\n", "text/plain")
                return
            self.send_json({"command": MAINPC.next_command()})
        elif path == "/healthz":''')
rep('''class Server(ThreadingHTTPServer):''', '''    def do_POST(self):
        # The custom header forces a CORS preflight, which this server never answers,
        # so other web pages open on a tailnet device can't press these buttons.
        if self.headers.get("X-Stats-Page") != "1":
            self.send(403, b"forbidden\\n", "text/plain")
            return
        path = urlparse(self.path).path
        if path == "/api/pc/wake":
            ok = MAINPC.wake()
        elif path == "/api/pc/sleep":
            ok = MAINPC.sleep()
        else:
            self.send(404, b"not found\\n", "text/plain")
            return
        self.send(202 if ok else 409, json.dumps(MAINPC.status()).encode(), "application/json")


class Server(ThreadingHTTPServer):''')
rep('''    threading.Thread(target=COLLECTOR.run, daemon=True).start()
''', '''    threading.Thread(target=COLLECTOR.run, daemon=True).start()
    MAINPC = mainpc.MainPC(COLLECTOR.store, Alarm, fmt_dur, fmt_time)
''')
open(p, "w").write(s)
