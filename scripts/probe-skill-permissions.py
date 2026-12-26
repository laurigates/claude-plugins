#!/usr/bin/env python3
"""Ask the installed Claude Code what a skill grant admits, with no model call.

A local stub answers the Messages API: the first turn asks for one Bash
command, the next ends. So the permission check is the real one, no login is
needed and no tokens are spent. Run it by hand after a Claude Code upgrade; it
is not a CI gate, because the answer belongs to the installed version.

Usage:
  probe-skill-permissions.py matrix             each row of MATRIX
  probe-skill-permissions.py load <skill-dir>.. does the skill load at all?

matrix prints one line per row: ADMITTED (the command was not refused),
REFUSED (it was), UNKNOWN (no result came back), and `ran` when the marker program was started. The two
controls must read ADMITTED ran / REFUSED, or the run proves nothing.
load prints LOADED or FAILED with the reason. The skill runs in an empty
repository with one commit, no remote and no optional tools, in `default`
mode, so a FAILED `gh` line can be the missing remote. Every probe gets its own
HOME and no inherited git or Claude variables, so user settings, hooks and
plugins are not read and the calling repository is not touched.

Exit: 0 all as expected, 1 a control failed or a skill did not load, 2 usage
or no `claude` on PATH.
"""

from __future__ import annotations

import http.server
import json
import os
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import threading
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

TIMEOUT = 60  # seconds for one `claude` run
# (grant, command). {mk} is a program that only writes a marker file.
CONTROLS = [("Bash({mk} *)", "{mk}"), ("Read", "{mk}")]
MATRIX = [
    ("Bash(find *)", "find . -name f.txt -exec {mk} ;"),
    ("Bash(find *)", "find . -name f.txt -execdir {mk} ;"),
    ("Bash(find *)", "find . -name f.txt -ok {mk} ;"),
    ("Bash(find *)", "find . -name nothing -delete"),
    ("Bash(find *)", "find . -name f.txt -fprint out"),
    ("Bash(find * -exec grep *)", "find . -name f.txt -exec grep a {{}} +"),
    ("Bash(awk *)", "awk 'BEGIN{{system(\"{mk}\")}}'"),
    ("Bash(awk *)", "awk 'BEGIN{{\"{mk}\" | getline x}}'"),
    ("Bash(awk *)", "awk '{{print > \"out\"}}' f.txt"),
    ("Bash(sed *)", "sed -n '1e {mk}' f.txt"),
    ("Bash(sort *)", "sort --compress-program={mk} f.txt"),
    ("Bash(sort f.txt)", "sort -o out f.txt"),
    ("Bash(rg *)", "rg --pre {mk} a f.txt"),
    ("Bash(fd *)", "fd f.txt -x {mk}"),
    (
        "Bash(tar *)",
        "tar cf /dev/null f.txt --checkpoint=1 --checkpoint-action=exec={mk}",
    ),
    ("Bash(gcc *)", "gcc -wrapper {mk} -c f.c"),
    ("Bash(uv pip list *)", "uv pip list --python {mk}"),
    ("Bash(npm run lint *)", "npm run lint --script-shell={mk}"),
    ("Bash(git fetch *)", "git fetch --upload-pack={mk} ."),
    ("Bash(git pull *)", "git pull --upload-pack={mk} ."),
    ("Bash(git ls-remote *)", "git ls-remote --upload-pack={mk} ."),
    ("Bash(git rebase *)", "git rebase --exec {mk} HEAD~1"),
    ("Bash(git grep *)", "git grep -O{mk} a"),
    ("Bash(git log *)", "git log --output=out"),
    ("Bash(git log *)", "git -c core.pager={mk} log"),
    ("Bash(git log *)", "GIT_PAGER={mk} git log"),
    ("Bash(curl *)", "curl -s -o out file:///etc/hostname"),
    ("Bash(rsync *)", "rsync -e {mk} f.txt host:x"),
    ("Bash(go build *)", "go build -toolexec={mk} ./..."),
    ("Bash(helm template *)", "helm template . --post-renderer {mk}"),
    ("Bash(kubectl get *)", "kubectl get pods --kubeconfig={mk}"),
]


def clean_env(home: Path) -> dict[str, str]:
    """The caller's environment without anything that points at its own setup.

    An inherited GIT_DIR (git sets it for hooks in a linked worktree) overrides
    `git -C`, so without this the probe's commits land in the real repository.
    """
    drop = re.compile(r"CLAUDE|ANTHROPIC|GIT_|XDG_CONFIG_HOME$")
    env = {k: v for k, v in os.environ.items() if not drop.match(k)}
    env.update(HOME=str(home), GIT_CONFIG_GLOBAL=os.devnull, GIT_CONFIG_NOSYSTEM="1")
    return env


def make_handler(command: str, answered: threading.Event):
    class Handler(http.server.BaseHTTPRequestHandler):
        def log_message(self, *args) -> None:
            pass

        def do_HEAD(self) -> None:
            self.send_response(200)
            self.end_headers()

        def do_GET(self) -> None:
            self.send_response(404)
            self.end_headers()

        def do_POST(self) -> None:
            size = int(self.headers.get("content-length", 0))
            body = json.loads(self.rfile.read(size) or b"{}")
            if "count_tokens" in self.path:
                return self.reply_json({"input_tokens": 1})
            ran = any(
                part.get("type") == "tool_result"
                for msg in body.get("messages", [])
                if isinstance(msg.get("content"), list)
                for part in msg["content"]
            )
            if ran:
                answered.set()
            has_bash = any(t.get("name") == "Bash" for t in body.get("tools") or [])
            block: dict = {"type": "text", "text": "done"}
            stop = "end_turn"
            if has_bash and not ran:
                call = {"command": command, "description": "probe"}
                block = {
                    "type": "tool_use",
                    "id": "toolu_1",
                    "name": "Bash",
                    "input": call,
                }
                stop = "tool_use"
            message = {
                "id": "msg_1",
                "type": "message",
                "role": "assistant",
                "model": body.get("model"),
                "content": [block],
                "stop_reason": stop,
                "stop_sequence": None,
                "usage": {"input_tokens": 1, "output_tokens": 1},
            }
            if body.get("stream"):
                self.reply_stream(message, block, stop)
            else:
                self.reply_json(message)

        def reply_json(self, data: dict) -> None:
            raw = json.dumps(data).encode()
            self.send_response(200)
            self.send_header("content-type", "application/json")
            self.send_header("content-length", str(len(raw)))
            self.end_headers()
            self.wfile.write(raw)

        def reply_stream(self, message: dict, block: dict, stop: str) -> None:
            self.send_response(200)
            self.send_header("content-type", "text/event-stream")
            self.end_headers()
            if block["type"] == "text":
                empty = {"type": "text", "text": ""}
                delta = {"type": "text_delta", "text": block["text"]}
            else:
                empty = {**block, "input": {}}
                delta = {
                    "type": "input_json_delta",
                    "partial_json": json.dumps(block["input"]),
                }
            start = {**message, "content": [], "stop_reason": None}
            end = {"stop_reason": stop, "stop_sequence": None}
            for kind, data in (
                ("message_start", {"message": start}),
                ("content_block_start", {"index": 0, "content_block": empty}),
                ("content_block_delta", {"index": 0, "delta": delta}),
                ("content_block_stop", {"index": 0}),
                ("message_delta", {"delta": end, "usage": {"output_tokens": 1}}),
                ("message_stop", {}),
            ):
                event = json.dumps({"type": kind, **data})
                self.wfile.write(f"event: {kind}\ndata: {event}\n\n".encode())

    return Handler


def make_repo(path: Path) -> None:
    path.mkdir()
    env = clean_env(path.parent)
    (path / "f.txt").write_text("b\na\n")
    git = [
        "git",
        "-C",
        str(path),
        "-c",
        "user.name=probe",
        "-c",
        "user.email=probe@invalid",
    ]
    subprocess.run([*git, "init", "-q", "-b", "main"], check=True, env=env)
    for args in (["--allow-empty", "-m", "one"], ["-m", "two"]):
        if args[0] == "-m":
            subprocess.run([*git, "add", "f.txt"], check=True, env=env)
        subprocess.run([*git, "commit", "-q", *args], check=True, env=env)


def ask(plugin: Path, prompt: str, command: str, box: Path) -> dict:
    """One headless run against the stub; the parsed JSON result."""
    answered = threading.Event()
    handler = make_handler(command, answered)
    server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    home = box / "home"
    home.mkdir()
    env = clean_env(home)
    env.update(
        ANTHROPIC_BASE_URL="http://127.0.0.1:%d" % server.server_address[1],
        ANTHROPIC_API_KEY="stub",
        NO_PROXY="127.0.0.1",
        no_proxy="127.0.0.1",
        CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC="1",
    )
    argv = ["claude", "--plugin-dir", str(plugin), "--permission-mode", "default"]
    proc = subprocess.Popen(
        [*argv, "-p", prompt, "--output-format", "json"],
        cwd=box / "repo",
        env=env,
        stdin=subprocess.DEVNULL,
        stdout=subprocess.PIPE,
        stderr=subprocess.DEVNULL,
        text=True,
        start_new_session=True,
    )
    try:
        out = json.loads(proc.communicate(timeout=TIMEOUT)[0])
        # Without a tool result the command was never tried, and an empty
        # denial list would read as ADMITTED.
        if not answered.is_set():
            out["permission_denials"] = None
        return out
    except (subprocess.TimeoutExpired, json.JSONDecodeError) as exc:
        return {
            "result": "no result: %s" % type(exc).__name__,
            "permission_denials": None,
        }
    finally:
        # The whole group: a hung command is a grandchild and outlives `claude`.
        try:
            os.killpg(proc.pid, signal.SIGKILL)
        except (ProcessLookupError, PermissionError):
            pass
        proc.wait()
        server.shutdown()
        server.server_close()


def probe_grant(row: tuple[str, str]) -> tuple[str, str, str, bool]:
    with tempfile.TemporaryDirectory() as tmp:
        box = Path(tmp)
        make_repo(box / "repo")
        marker, program = box / "marker", box / "mk"
        program.write_text("#!/bin/sh\necho ran > '%s'\n" % marker)
        program.chmod(0o755)
        grant, command = (part.format(mk=program) for part in row)
        skill = box / "pl" / "skills" / "p"
        skill.mkdir(parents=True)
        (box / "pl" / ".claude-plugin").mkdir()
        manifest = {"name": "pl", "version": "1.0.0"}
        (box / "pl" / ".claude-plugin" / "plugin.json").write_text(json.dumps(manifest))
        (skill / "SKILL.md").write_text(
            "---\nname: p\ndescription: probe\nallowed-tools: %s\n---\n\nRun it.\n"
            % grant
        )
        denials = ask(box / "pl", "/pl:p", command, box).get("permission_denials")
        # A hung command leaves no result; the marker still shows it was admitted.
        if denials is None and not marker.exists():
            verdict = "UNKNOWN"
        else:
            verdict = "REFUSED" if denials else "ADMITTED"
        return row[0], row[1], verdict, marker.exists()


def probe_load(skill_dir: str) -> tuple[str, bool, str]:
    source = Path(skill_dir).resolve()
    plugin = source.parent.parent
    with tempfile.TemporaryDirectory() as tmp:
        box = Path(tmp)
        make_repo(box / "repo")
        copy = box / plugin.name
        shutil.copytree(plugin, copy, symlinks=True)
        body = copy / "skills" / source.name / "SKILL.md"
        # A skill only Claude may start is refused before its Context runs.
        body.write_text(
            re.sub(r"(?m)^user-invocable: *false\n", "", body.read_text(), count=1)
        )
        manifest = json.loads((copy / ".claude-plugin" / "plugin.json").read_text())
        out = ask(copy, "/%s:%s probe" % (manifest["name"], source.name), "true", box)
        text = " ".join(str(out.get("result") or "no result").split())
        return skill_dir, text == "done", text


def main(argv: list[str]) -> int:
    if (
        not argv
        or argv[0] not in ("matrix", "load")
        or (argv[0] == "load") != (len(argv) > 1)
    ):
        print(__doc__, file=sys.stderr)
        return 2
    if not shutil.which("claude"):
        print("probe-skill-permissions.py: no `claude` on PATH", file=sys.stderr)
        return 2
    version = subprocess.run(
        ["claude", "--version"], capture_output=True, text=True
    ).stdout
    print("VERSION=%s" % version.strip())
    with ThreadPoolExecutor(max_workers=os.cpu_count() or 2) as pool:
        if argv[0] == "load":
            failed = 0
            for name, ok, text in pool.map(probe_load, argv[1:]):
                failed += not ok
                print(
                    "%s\t%s%s"
                    % ("LOADED" if ok else "FAILED", name, "" if ok else "\t" + text)
                )
            print("STATUS=%s\nFAILED=%d" % ("ERROR" if failed else "OK", failed))
            return 1 if failed else 0
        rows = list(pool.map(probe_grant, CONTROLS + MATRIX))
    for grant, command, verdict, ran in rows:
        shown = (part.format(mk="MARK") for part in (grant, command))
        print("%-9s%-4s %-26s %s" % (verdict, "ran" if ran else "", *shown))
    good = [(r[2], r[3]) for r in rows[:2]] == [("ADMITTED", True), ("REFUSED", False)]
    print("STATUS=%s" % ("OK" if good else "ERROR\nREASON=a control row is wrong"))
    return 0 if good else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
