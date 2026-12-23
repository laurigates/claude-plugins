#!/usr/bin/env python3
"""Project this marketplace's subagents into pi-subagents' agent format.

Why this exists when pi needs no *skill* export: pi reads Claude Code
`SKILL.md` in place through the ADR-0022 adapter (`adapters/pi/`), but it does
**not** read `.claude/agents/` — so all 21 marketplace subagents are invisible
in pi until they are projected into one of pi-subagents' three discovery
locations (`<cwd>/.pi/agents/`, `<cwd>/.agents/agents/`, or
`$PI_CODING_AGENT_DIR/agents/`, default `~/.pi/agent/agents/`).

Unlike the OpenCode projection (#2094), pi's agent schema is *rich*: `model`,
`tools`, `color`, `thinking`, `max_turns`, and nested delegation all have real
fields, so almost everything survives. The two edges that do not are lossy, and
both are reported rather than adjusted silently:

  1. **`Bash(<cmd> *)` scope is dropped.** pi's `tools:` is a name-only
     allowlist — there is no per-command scoping in the schema — so a scoped
     Claude Code grant becomes an unscoped `bash`. That is a *privilege
     widening* (142 entries across the corpus today), counted as
     `WIDENED_BASH=`. Nothing in this repo can narrow it; it is a property of
     the target schema. Where it changes an agent's posture — a scoped `Bash`
     grant on an agent with no `Write`/`Edit`, so the shell becomes its only
     and now unrestricted write path — the agent is named in
     `READONLY_WIDENED=` (#2645). That cohort is accepted and listed in
     docs/pi-export.md § Subagents; the test suite fails when they diverge.
  2. **Claude-Code-only tools are dropped**, because no pi built-in exists for
     them: `TodoWrite`, `WebFetch`, `WebSearch`, `NotebookEdit`.
     They are reported as `DROPPED_TOOLS=` per agent.
     `WebFetch`/`WebSearch` *could* be reached as `ext:` selectors (the tool is
     provided by the optional `pi-web-search` extension), but a single `ext:`
     entry flips pi's extension tools into explicit-allowlist mode — the agent
     would silently lose everything else the adapter exposes (`search_skills`
     among it) — so that is left as an explicit opt-in for a human, not applied
     here.

Tool mapping (`pi` 0.84.1: `BUILTIN_TOOL_NAMES` = `createCodingTools` +
`createReadOnlyTools` = read, bash, edit, write, grep, find, ls):

    Read  -> read      Write -> write    Edit -> edit
    Glob  -> find      Grep  -> grep     Bash(...) -> bash
    Agent(a, b) -> allowed_subagents: a, b   (nesting, not a built-in grant)
    Agent       -> allowed_subagents: all
    skills: [a, b] -> skills: a, b           (both preload into the agent's prompt)
    "*" / all -> "*"   none / "" -> none

Any source field outside the mapped set is deliberately **not** mapped and
lands in `DROPPED_KEYS=` rather than vanishing. `context:` is the case this was
built for (#2646): it is a SKILL frontmatter field, absent from Claude Code's
subagent frontmatter table, and Claude Code ignores it on an agent without an
error — a live probe measured it inert (agents with and without it returned
bit-identical subagent_tokens, both blind to the parent turn). #2722 removed it
from every marketplace agent, so the corpus reports no `DROPPED_KEYS=` today;
an agent that regains it is reported, never projected. A Claude Code named
agent always starts without the parent's conversation, which is also what a pi
subagent does by default. Mapping `context:` to pi's `inherit_context: true`
would give the exported agent the parent's conversation — the behaviour of
Claude Code's runtime `fork` subagent type, which the key never had.

The `model:` pin is a Claude Code decision (every marketplace agent pins
`opus`), and pi can honour it only when a provider that resolves the alias is
configured. On a local-model-only pi setup nothing resolves it, so pi reports
`(unavailable, fallback: inherit)` on every dispatch (#2649). `--model` chooses:

  preserve   (default) emit the source pin verbatim — no behaviour change
  inherit    emit NO `model:` key at all, which is how pi spells "run on the
             session's model"; an empty `model:` would read as a null value
  <model>    replace the pin on every exported agent with this pi model id
             (an alias such as `sonnet`, or `<provider>/<id>`)

`--model-map <tier>=<target>,...` translates by tier instead: an agent whose
source pin is a mapped tier (`opus`, `haiku`, ...) gets that tier's target, a
model id or `inherit`. Every other agent, unpinned ones included, falls through
to `--model`. So `--model-map opus=prov/large,haiku=prov/small` keeps the
cost split the source pins encode, which a single `--model` id would erase. A
tier no agent pins is reported in `MODEL_MAP_UNUSED=`, not treated as an error,
because the map is written for the corpus the user expects to export.

`--plugin NAME` (repeatable) limits the export to those plugins' agents; none
means every plugin. A name that is not a plugin directory of the repo exits 2
before anything is written. A selection whose plugins ship no agents exports
zero and reports STATUS=OK.

Usage: export-pi-agents.py [--model=preserve|inherit|<model>]
                           [--model-map <tier>=<target>,...] [--plugin NAME ...]
                           <repo-root> <out-dir>
Emits <out-dir>/agents/<name>.md plus a KEY=VALUE report.
"""

import argparse
import re
import sys
from pathlib import Path

try:
    import yaml
except ImportError:  # pragma: no cover - PyYAML is a hard dependency of the repo
    print("ERROR=PyYAML not available (pip install pyyaml)", file=sys.stderr)
    sys.exit(1)

# pi's built-in tool names, from `createCodingTools()` + `createReadOnlyTools()`
# in @earendil-works/pi-coding-agent (dist/core/tools/index.js). A `tools:`
# entry outside this set is an error in pi ("tools-error:…"), so the exporter
# validates against it rather than trusting the map.
PI_ALL_SUBAGENTS = "all"
PI_BUILTIN_TOOLS = ("read", "bash", "edit", "write", "grep", "find", "ls")

# Claude Code tool name -> pi built-in. Absent names are handled explicitly
# below (Bash/Agent are transformed; the rest are reported as dropped).
TOOL_MAP = {
    "Read": "read",
    "Write": "write",
    "Edit": "edit",
    "Glob": "find",
    "Grep": "grep",
}

# No pi built-in equivalent. Kept as a named tuple so the report can say which
# one went missing rather than just how many.
DROPPED_TOOLS = ("TodoWrite", "WebFetch", "WebSearch", "NotebookEdit")

# Source frontmatter keys this projection owns; anything else is reported as a
# dropped key so a new field cannot be added to an agent and vanish silently.
# `context` is intentionally absent from both tuples: it is a skill field that
# Claude Code ignores on an agent (see the module docstring, #2646), so there is
# no behaviour to project and it is reported alongside genuinely unknown keys.
MAPPED_KEYS = (
    "name",
    "description",
    "model",
    "color",
    "thinking",
    "maxTurns",
    "tools",
    "skills",
)
IGNORED_KEYS = ("created", "modified", "reviewed")

# `--model` modes; any other value is a model id that replaces the pin. The id
# pattern admits aliases (`sonnet`) and pi's `<provider>/<id>` form, and refuses
# whitespace, quotes, and YAML flow characters, so the emitted header stays a
# plain scalar and a typo such as `--model ''` fails instead of exporting
# twenty-one agents with an empty pin.
MODEL_PRESERVE = "preserve"
MODEL_INHERIT = "inherit"
MODEL_ID_RE = re.compile(r"[A-Za-z0-9][A-Za-z0-9._:/@+-]*")


def split_frontmatter(text: str) -> tuple[dict, str]:
    """Return (frontmatter, body). Raises ValueError on a missing/broken block."""
    if not text.startswith("---\n"):
        raise ValueError("no frontmatter block at line 1")
    end = text.find("\n---\n", 3)
    if end == -1:
        raise ValueError("unterminated frontmatter block")
    front = yaml.safe_load(text[4:end]) or {}
    if not isinstance(front, dict):
        raise ValueError("frontmatter is not a mapping")
    return front, text[end + 5 :]


def split_tools(raw: object) -> list[str]:
    """Split a Claude Code `tools:` value, respecting parentheses.

    Claude Code writes `tools: Read, Grep, Bash(git diff *), Agent(a, b)`, so a
    naive comma split turns `Agent(a, b)` into two bogus entries — and would
    turn a nested-agent list into tool names. Depth 0 is the only place a comma
    separates two entries.
    """
    if raw is None:
        return []
    if isinstance(raw, (list, tuple)):
        return [str(item).strip() for item in raw if str(item).strip()]
    text = str(raw)
    if text.strip() in ("", "none"):
        return []
    entries, depth, current = [], 0, []
    for ch in text:
        if ch == "(":
            depth += 1
        elif ch == ")":
            depth = max(0, depth - 1)
        if ch == "," and depth == 0:
            entries.append("".join(current).strip())
            current = []
        else:
            current.append(ch)
    entries.append("".join(current).strip())
    return [entry for entry in entries if entry]


def translate_tools(raw: object) -> tuple[list[str], list[str], list[str], int]:
    """Return (built-ins, allowed_subagents, dropped, widened_bash_count).

    `Agent(...)` is not a tool grant in pi — it is the nested-delegation
    allowlist (`allowed_subagents`), which is default-off and deliberately
    separate from `tools:`. Mapping it to a tool name would be a silent no-op.
    """
    builtins: list[str] = []
    nested: list[str] = []
    dropped: list[str] = []
    widened = 0

    for entry in split_tools(raw):
        if entry in ("*", "all"):
            return list(PI_BUILTIN_TOOLS), nested, dropped, widened
        if entry.lower() == "none":
            continue
        name, _, args = entry.partition("(")
        name = name.strip()
        args = args.rstrip(")").strip()
        if name == "Bash":
            # Scoped or not, pi only understands the name.
            if args:
                widened += 1
            if "bash" not in builtins:
                builtins.append("bash")
        elif name in ("Agent", "Task"):
            # `Task` is Claude Code's pre-rename spelling. A bare name allows
            # every agent type, which pi spells `all`; an empty list would
            # leave the exported agent unable to delegate.
            types = [a.strip() for a in args.split(",") if a.strip()]
            nested.extend(types or [PI_ALL_SUBAGENTS])
        elif name in TOOL_MAP:
            mapped = TOOL_MAP[name]
            if mapped not in builtins:
                builtins.append(mapped)
        elif name in DROPPED_TOOLS:
            if name not in dropped:
                dropped.append(name)
        else:
            # Unknown name: report it as dropped rather than emit it, because
            # an unknown `tools:` entry is a hard error in pi.
            if name not in dropped:
                dropped.append(name)

    return builtins, nested, dropped, widened


def model_mode(value: str) -> str:
    """argparse type for `--model`: a mode name, or a model id that replaces the pin."""
    if value.lower() in (MODEL_PRESERVE, MODEL_INHERIT) and value not in (
        MODEL_PRESERVE,
        MODEL_INHERIT,
    ):
        # A wrong-case mode name would otherwise fullmatch MODEL_ID_RE and be
        # written as a literal `model: PRESERVE` pin on every agent.
        raise argparse.ArgumentTypeError(
            f"invalid --model {value!r}: mode names are lowercase; "
            f"did you mean {value.lower()!r}?"
        )
    if value in (MODEL_PRESERVE, MODEL_INHERIT) or MODEL_ID_RE.fullmatch(value):
        return value
    raise argparse.ArgumentTypeError(
        f"invalid --model {value!r}: expected {MODEL_PRESERVE}, {MODEL_INHERIT}, "
        "or a model id such as sonnet or <provider>/<id>"
    )


def model_map_arg(value: str) -> dict[str, str]:
    """argparse type for `--model-map`: `<tier>=<target>,...` -> {tier: target}.

    A target is `inherit` or a model id. `preserve` is refused: mapping a tier
    to itself is what leaving it out of the map already does.
    """
    mapping: dict[str, str] = {}
    for entry in value.split(","):
        tier, sep, target = entry.partition("=")
        if not sep or not MODEL_ID_RE.fullmatch(tier):
            raise argparse.ArgumentTypeError(
                f"invalid --model-map entry {entry!r}: expected <tier>=<target>"
            )
        if tier in mapping:
            raise argparse.ArgumentTypeError(
                f"invalid --model-map: tier {tier!r} is mapped twice"
            )
        if target != MODEL_INHERIT and (
            target.lower() in (MODEL_PRESERVE, MODEL_INHERIT)
            or not MODEL_ID_RE.fullmatch(target)
        ):
            raise argparse.ArgumentTypeError(
                f"invalid --model-map target {target!r} for {tier!r}: "
                f"expected {MODEL_INHERIT} or a model id"
            )
        mapping[tier] = target
    return mapping


def emitted_model(
    source_pin: object, model: str, model_map: dict[str, str]
) -> str | None:
    """The `model:` value to emit, or None to omit the key.

    A mapped source pin takes the map's target; everything else takes `--model`.
    """
    pin = str(source_pin) if source_pin else None
    target = model_map.get(pin, model) if pin else model
    if target == MODEL_PRESERVE:
        return pin
    if target == MODEL_INHERIT:
        return None
    return target


def render(
    front: dict,
    body: str,
    fallback_name: str,
    model: str = MODEL_PRESERVE,
    model_map: dict[str, str] | None = None,
) -> tuple[str, int, list[str], list[str], bool]:
    """Return (file text, widened_bash count, dropped tools, builtins, has_nesting)."""
    out: dict = {}
    out["name"] = front.get("name") or fallback_name
    # A source `description: |` block folds to one logical line here. Whitespace
    # only differs, and a folded multi-line YAML scalar would make the emitted
    # header depend on the reader's folding support — pi shows this string in its
    # agent listing, so one line is both cleaner and safer.
    out["description"] = " ".join(str(front["description"]).split())
    if front.get("color"):
        out["color"] = front["color"]
    # `inherit` omits the key outright: pi reads an absent `model:` as "run on
    # the session's model", while `model:` with a null value is a different
    # input. An explicit `--model` id is applied to every agent the map does not
    # cover, pinned or not.
    pinned = emitted_model(front.get("model"), model, model_map or {})
    if pinned is not None:
        out["model"] = pinned
    if front.get("thinking"):
        out["thinking"] = front["thinking"]
    if front.get("maxTurns") is not None:
        # pi's spelling; `maxTurns` would be ignored as an unknown key.
        out["max_turns"] = int(front["maxTurns"])

    builtins, nested, dropped, widened = translate_tools(front.get("tools"))
    # `tools: none` is the one value where omitting the key is NOT equivalent:
    # an omitted `tools:` grants all 7 built-ins in pi, which is the right
    # reading of an absent key (Claude Code inherits all there too) but the
    # opposite of an explicit none. Emit it so the narrowing survives.
    raw_tools = front.get("tools")
    explicit_none = isinstance(raw_tools, str) and raw_tools.strip().lower() == "none"
    if builtins:
        out["tools"] = ", ".join(builtins)
    elif explicit_none:
        out["tools"] = "none"
    if nested:
        # Dedupe, preserving declaration order.
        out["allowed_subagents"] = (
            PI_ALL_SUBAGENTS
            if PI_ALL_SUBAGENTS in nested
            else ", ".join(dict.fromkeys(nested))
        )
    skills = front.get("skills")
    if isinstance(skills, (list, tuple)) and skills:
        # Claude Code: "skill names to preload into agent context at startup"
        # (agent-development.md § Complete Field Reference). pi's list form preloads
        # those skills AND does not inherit the parent's rest — the preload
        # intent is shared, the inheritance edge is not, and pi is the narrower
        # of the two. Left in on that basis; `skills: true` (the pi default) is
        # never emitted, so an agent that declares none keeps inheriting.
        out["skills"] = ", ".join(str(skill) for skill in skills)

    # width=10**6: never wrap. A wrapped plain scalar is valid YAML *only* if the
    # reader implements flow folding, and a description split across lines is not
    # worth betting on the reader for. allow_unicode keeps an em dash literal
    # rather than `\u2014`, which a non-unescaping reader would show verbatim.
    header = yaml.safe_dump(
        out, default_flow_style=False, sort_keys=False, width=10**6, allow_unicode=True
    )
    return (
        f"---\n{header}---\n{body.lstrip(chr(10))}",
        widened,
        dropped,
        builtins,
        bool(nested),
    )


def plugin_name_error(repo_root: Path, name: str) -> str | None:
    """Why `name` is not a plugin of `repo_root`, or None when it is.

    Mirrors scripts/lib/plugin-args.sh `require_plugin`, so a typo fails
    loudly instead of exporting nothing.
    """
    if not name or "/" in name or name.startswith("."):
        return (
            f"invalid plugin name {name!r} (expected a directory name like git-plugin)"
        )
    if not (repo_root / "plugins" / name / ".claude-plugin" / "plugin.json").is_file():
        return f"{name!r} is not a plugin in {repo_root} (no plugins/{name}/.claude-plugin/plugin.json)"
    return None


def main(
    repo_root: Path,
    out_dir: Path,
    model: str = MODEL_PRESERVE,
    model_map: dict[str, str] | None = None,
    plugins: frozenset[str] = frozenset(),
) -> int:
    """`plugins` limits the export to those plugins' agents; empty means all."""
    model_map = model_map or {}
    used_tiers: set[str] = set()
    agents_out = out_dir / "agents"
    agents_out.mkdir(parents=True, exist_ok=True)

    sources = sorted(repo_root.glob("plugins/*-plugin/agents/*.md"))
    if plugins:
        sources = [s for s in sources if s.parent.parent.name in plugins]
    written, skipped = 0, []
    widened_total, nested_total, model_pins = 0, 0, 0
    dropped_by_tool: dict[str, int] = {}
    dropped_keys: dict[str, list[str]] = {}
    readonly_widened: list[str] = []

    for src in sources:
        rel = src.relative_to(repo_root)
        try:
            front, body = split_frontmatter(src.read_text(encoding="utf-8"))
            if not front.get("description"):
                # pi routes subagents by description; emitting one without it
                # produces an agent the model can never be told to pick.
                skipped.append(f"{rel}: no description")
                continue
            # Rendered inside the try: one malformed agent must be SKIPPED and
            # reported, never a traceback that aborts the other 20.
            text, widened, dropped, builtins, has_nesting = render(
                front, body, src.stem, model, model_map
            )
        except (ValueError, TypeError, yaml.YAMLError) as exc:
            skipped.append(f"{rel}: {exc}")
            continue
        (agents_out / src.name).write_text(text, encoding="utf-8")
        written += 1
        widened_total += widened
        if widened and not {"write", "edit"} & set(builtins):
            # Read-only by construction in Claude Code, write-capable through
            # the unscoped shell in pi (#2645).
            readonly_widened.append(str(rel))
        # Counted from what is EMITTED (the same rule `render` applies), so
        # `inherit` reports MODEL_PINS=0 rather than the source's count.
        if emitted_model(front.get("model"), model, model_map) is not None:
            model_pins += 1
        source_pin = front.get("model")
        if source_pin and str(source_pin) in model_map:
            used_tiers.add(str(source_pin))
        if has_nesting:
            nested_total += 1
        for tool in dropped:
            dropped_by_tool[tool] = dropped_by_tool.get(tool, 0) + 1
        extra = [
            key for key in front if key not in MAPPED_KEYS and key not in IGNORED_KEYS
        ]
        if extra:
            dropped_keys[str(rel)] = [str(key) for key in extra]

        # Guard integrity: validate the emitted tool names against pi's built-in
        # set. A mapper bug must fail loudly here, not produce an agent that pi
        # rejects at load time with `tools-error:…`.
        for name in builtins:
            if name not in PI_BUILTIN_TOOLS:
                print(
                    f"ERROR=emitted unknown pi tool {name!r} for {rel}",
                    file=sys.stderr,
                )
                return 1

    print("=== PI AGENT EXPORT ===")
    print(f"SOURCE={repo_root}")
    print(f"OUTPUT={agents_out}")
    print("PLUGINS=" + (",".join(sorted(plugins)) or "all"))
    print(f"SOURCE_AGENTS={len(sources)}")
    print(f"OUTPUT_AGENTS={written}")
    print(f"SKIPPED_AGENTS={len(skipped)}")
    print(f"MODEL_MODE={model}")
    if model_map:
        print("MODEL_MAP=" + ",".join(f"{k}={v}" for k, v in sorted(model_map.items())))
        print("MODEL_MAP_UNUSED=" + ",".join(sorted(set(model_map) - used_tiers)))
    print(f"MODEL_PINS={model_pins}")
    print(f"AGENTS_WITH_NESTING={nested_total}")
    print(f"WIDENED_BASH={widened_total}")
    print("READONLY_WIDENED=" + ",".join(sorted(readonly_widened)))
    print(
        "DROPPED_TOOLS="
        + ",".join(f"{k}:{v}" for k, v in sorted(dropped_by_tool.items()))
    )
    for name, keys in sorted(dropped_keys.items()):
        print(f"DROPPED_KEYS={name}:{','.join(keys)}")
    for entry in skipped:
        print(f"SKIPPED={entry}")
    if skipped:
        print("STATUS=WARN")
        print(f"ISSUE_COUNT={len(skipped)}")
    else:
        print("STATUS=OK")
        print("ISSUE_COUNT=0")
    print("=== END PI AGENT EXPORT ===")
    return 1 if skipped else 0


if __name__ == "__main__":
    parser = argparse.ArgumentParser(
        description="Project marketplace subagents into pi-subagents' agent format."
    )
    parser.add_argument("repo_root", type=Path, help="marketplace repository root")
    parser.add_argument(
        "out_dir", type=Path, help="output dir; agents land in <out-dir>/agents/"
    )
    parser.add_argument(
        "--model",
        type=model_mode,
        default=MODEL_PRESERVE,
        help="preserve (default): emit the source pin; inherit: emit no model key; "
        "any other value: a model id that replaces the pin on every agent",
    )
    parser.add_argument(
        "--model-map",
        type=model_map_arg,
        default={},
        help="<tier>=<target>,...: an agent pinned to a mapped tier gets its target "
        "(a model id, or inherit); every other agent follows --model",
    )
    parser.add_argument(
        "--plugin",
        action="append",
        default=[],
        metavar="NAME",
        help="limit the export to this plugin's agents (repeatable); none means all",
    )
    args = parser.parse_args()
    for name in args.plugin:
        bad = plugin_name_error(args.repo_root, name)
        if bad:
            parser.error(bad)
    sys.exit(
        main(
            args.repo_root.resolve(),
            args.out_dir.resolve(),
            args.model,
            args.model_map,
            frozenset(args.plugin),
        )
    )
