import json
import re
import subprocess
import sys
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path

CAMCTL, WWW = sys.argv[1], Path(sys.argv[2])
PAGES = {
    "/": ("index.html", "text/html; charset=utf-8"),
    "/video-stream.js": ("video-stream.js", "text/javascript"),
    "/video-rtc.js": ("video-rtc.js", "text/javascript"),
}
COMMANDS = {"rotate", "flip", "zoom", "exposure", "gain", "wb", "set", "reset"}
ARG = re.compile(r"^[A-Za-z0-9_.-]{1,32}$")


def camctl(*args):
    return subprocess.run([CAMCTL, *args], capture_output=True, text=True, timeout=60)


def parse(body):
    try:
        request = json.loads(body)
        cmd, args = request["cmd"], request.get("args", [])
    except (ValueError, TypeError, KeyError):
        return None
    if cmd not in COMMANDS or not isinstance(args, list) or len(args) > 3:
        return None
    if not all(isinstance(a, str) and ARG.match(a) for a in args):
        return None
    return [cmd, *args]


class Handler(BaseHTTPRequestHandler):
    def reply(self, code, body, content_type="application/json"):
        data = body if isinstance(body, bytes) else body.encode()
        self.send_response(code)
        self.send_header("Content-Type", content_type)
        self.send_header("Cache-Control", "no-cache")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def error(self, code, message):
        self.reply(code, json.dumps({"error": message}))

    def state(self):
        result = camctl("json")
        if result.returncode:
            self.error(500, result.stderr.strip())
        else:
            self.reply(200, result.stdout)

    def do_GET(self):
        path = self.path.split("?")[0]
        if path == "/control":
            return self.state()
        if path not in PAGES:
            return self.error(404, "not found")
        name, content_type = PAGES[path]
        self.reply(200, (WWW / name).read_bytes(), content_type)

    def do_POST(self):
        if self.path != "/control":
            return self.error(404, "not found")
        if self.headers.get("Content-Type") != "application/json":
            return self.error(415, "expected application/json")
        length = int(self.headers.get("Content-Length") or 0)
        argv = parse(self.rfile.read(min(length, 4096)))
        if argv is None:
            return self.error(400, "bad request")
        result = camctl(*argv)
        if result.returncode:
            return self.error(400, (result.stderr or result.stdout).strip())
        self.state()

    def log_message(self, format, *args):
        pass


HTTPServer(("127.0.0.1", 1985), Handler).serve_forever()
