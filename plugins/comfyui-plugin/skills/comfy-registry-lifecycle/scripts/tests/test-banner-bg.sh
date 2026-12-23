#!/usr/bin/env bash
# test-banner-bg.sh — registry_banner_bg.py against a stub ComfyUI.
#
# The documented call passes `--host host:port`, which the script handed to
# urllib without a scheme ("unknown url type"). A rejected graph and a failed run
# ended in a traceback instead of naming the cause.
#
# Requires python3; SKIPs cleanly when it is unavailable.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if ! command -v python3 >/dev/null 2>&1; then
    echo "SKIP: python3 not available" >&2
    exit 0
fi

python3 - "$SCRIPT_DIR/../registry_banner_bg.py" <<'PY'
import json, subprocess, sys, tempfile, threading
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path

script, mode, failures = sys.argv[1], "ok", 0


class Stub(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def reply(self, code, body):
        self.send_response(code)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_POST(self):
        self.rfile.read(int(self.headers["Content-Length"]))
        if self.path != "/api/prompt":
            self.reply(404, b"{}")
        elif mode == "reject":
            self.reply(400, b'{"node_errors": "unet_name not in list"}')
        else:
            self.reply(200, b'{"prompt_id": "p"}')

    def do_GET(self):
        if self.path == "/api/history/p":
            out = {} if mode == "error" else {"save": {"images": [{"filename": "b.png"}]}}
            status = {"status_str": "error" if mode == "error" else "success"}
            self.reply(200, json.dumps({"p": {"outputs": out, "status": status}}).encode())
        elif self.path.startswith("/api/view?filename=b.png"):
            self.reply(200, b"PNGDATA")
        else:
            self.reply(404, b"{}")


def check(what, ok, detail=""):
    global failures
    failures += not ok
    print(("ok: " if ok else "FAIL: ") + what + ("" if ok else f"\n  {detail}"))


srv = HTTPServer(("127.0.0.1", 0), Stub)
threading.Thread(target=srv.serve_forever, daemon=True).start()
addr = f"127.0.0.1:{srv.server_port}"
with tempfile.TemporaryDirectory() as tmp:
    out = Path(tmp) / "bg.png"

    def run(host):
        out.unlink(missing_ok=True)
        cmd = [sys.executable, script, "--out", str(out), "--host", host]
        return subprocess.run(cmd, capture_output=True, text=True, timeout=30)

    for host in (addr, f"http://{addr}/"):
        r = run(host)
        got = out.exists() and out.read_bytes() == b"PNGDATA"
        check(f"--host {host.replace(addr, 'HOST:PORT')} saves the image", r.returncode == 0 and got, r.stderr)
    for mode, want in (("reject", "unet_name not in list"), ("error", "generation failed")):
        r = run(addr)
        check(f"{mode}: exits 1 naming the cause", r.returncode == 1 and want in r.stderr and "Traceback" not in r.stderr, r.stderr)
sys.exit(failures > 0)
PY
