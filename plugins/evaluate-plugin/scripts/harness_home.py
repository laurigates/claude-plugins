#!/usr/bin/env python3
"""Write the config a clean pi or OpenCode child needs into a fake HOME.

``rollout_headless.sh --harness pi|opencode`` runs its child with a throwaway
HOME, so nothing from the user's own setup (extensions, MCP servers, agents,
rules) reaches it. What the child does need is put there by this script, and
nothing else:

  - the provider block of the model under test, from the user's own config, and
    that provider's stored credential when there is one. No other provider is
    copied: the child runs without permission prompts.
  - the skill adapter (``adapters/``), limited to the plugins of --plugin-dir.
    Without --plugin-dir (the baseline) the adapter is not configured at all.

Usage:
  harness_home.py --harness pi|opencode --home DIR --model PROVIDER/ID
    [--config FILE] [--adapter FILE] [--plugin NAME]... [--allow TOOL]...
    [--bypass]

  --config   provider config to read; default ~/.pi/agent/models.json for pi and
             $OPENCODE_CONFIG or ~/.config/opencode/opencode.json[c] for OpenCode.
             Comments and trailing commas are accepted.
  --allow    native tool the child may use (repeatable; OpenCode only, pi takes
             its list on the command line). Every other tool is denied.
  --bypass   OpenCode: allow everything (without --allow)

A provider that is not in the config is not an error: both harnesses have
built-in providers. It is named on stdout as PROVIDER_CONFIG=none.

Exit codes: 0 written; 2 bad arguments or an unreadable config.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys
from pathlib import Path

# A string, or a comment, or a comma before a closing bracket. Strings match
# first, so "//" inside a URL is never taken for a comment.
JSONC_RE = re.compile(
    r'"(?:\\.|[^"\\])*"|//[^\n]*|/\*.*?\*/|,(?=(?:\s|//[^\n]*|/\*.*?\*/)*[}\]])',
    re.DOTALL,
)


def load_jsonc(path: Path) -> dict:
    text = path.read_text(encoding="utf-8")
    text = JSONC_RE.sub(lambda m: m[0] if m[0].startswith('"') else " ", text)
    data = json.loads(text)
    if not isinstance(data, dict):
        raise ValueError("not a JSON object")
    return data


def write_private(path: Path, data: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w", encoding="utf-8") as fh:
        json.dump(data, fh, indent=2)


def copy_auth(source: Path, target: Path, provider: str) -> bool:
    if not source.is_file():
        return False
    entry = load_jsonc(source).get(provider)
    if entry is None:
        return False
    write_private(target, {provider: entry})
    return True


def default_config(harness: str, home: Path) -> Path | None:
    if harness == "pi":
        found = [home / ".pi/agent/models.json"]
    else:
        base = home / ".config/opencode"
        found = [base / "opencode.json", base / "opencode.jsonc"]
        if os.environ.get("OPENCODE_CONFIG"):
            found.insert(0, Path(os.environ["OPENCODE_CONFIG"]))
    return next((p for p in found if p.is_file()), None)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--harness", required=True, choices=["pi", "opencode"])
    ap.add_argument("--home", required=True, type=Path)
    ap.add_argument("--model", required=True)
    ap.add_argument("--config", type=Path)
    ap.add_argument("--adapter", type=Path)
    ap.add_argument("--plugin", action="append", default=[])
    ap.add_argument("--allow", action="append", default=[])
    ap.add_argument("--bypass", action="store_true")
    args = ap.parse_args()

    provider, sep, model = args.model.partition("/")
    if not (sep and provider and model):
        ap.error("--model must be PROVIDER/ID")
    user_home = Path(os.environ.get("HOME") or "/nonexistent")
    source = args.config or default_config(args.harness, user_home)
    try:
        config = load_jsonc(source) if source else {}
        key = "providers" if args.harness == "pi" else "provider"
        block = (config.get(key) or {}).get(provider)
        providers = {provider: block} if block is not None else {}

        if args.harness == "pi":
            agent = args.home / ".pi/agent"
            write_private(agent / "models.json", {"providers": providers})
            if args.adapter:
                write_private(
                    agent / "skill-discovery.json",
                    {"plugins": args.plugin, "sessionNudges": False},
                )
            auth = copy_auth(
                user_home / ".pi/agent/auth.json", agent / "auth.json", provider
            )
        else:
            out: dict = {
                "autoupdate": False,
                "share": "disabled",
                "small_model": args.model,
                # Naming the session is a model call no grader reads. A local
                # reasoning model spent five minutes on it before the task.
                "agent": {"title": {"disable": True}},
                "provider": providers,
            }
            if args.adapter:
                options = {"plugins": args.plugin, "sessionNudges": False}
                out["plugin"] = [[args.adapter.resolve().as_uri(), options]]
            # Skills are read from outside the workdir. OpenCode asks about that,
            # and a question ends a headless run; under `*: deny` it refuses.
            checkout = {}
            if args.adapter:
                root = args.adapter.resolve().parents[2]
                checkout = {"external_directory": {f"{root}/**": "allow"}}
            if args.allow:
                # Rules are read in order and the last match wins.
                allowed = dict.fromkeys(args.allow, "allow")
                out["permission"] = {"*": "deny"} | allowed | checkout
            elif args.bypass:
                out["permission"] = {"*": "allow"}
            elif args.adapter:
                out["permission"] = checkout
            if not args.allow:
                # `opencode run` does not report a subagent's tool calls, so a
                # commit made by one would grade as "git commit never ran".
                out.setdefault("permission", {})["task"] = "deny"
            if args.adapter:
                # As configure-opencode.sh sets it up: the adapter replaces the
                # native skill tool.
                out["permission"]["skill"] = "deny"
            write_private(args.home / ".config/opencode/opencode.json", out)
            share = ".local/share/opencode/auth.json"
            auth = copy_auth(user_home / share, args.home / share, provider)
    except (OSError, ValueError) as exc:
        print(f"harness_home.py: {source or args.home}: {exc}", file=sys.stderr)
        return 2
    print(f"PROVIDER_CONFIG={source if providers else 'none'}")
    print(f"PROVIDER_AUTH={'copied' if auth else 'none'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
