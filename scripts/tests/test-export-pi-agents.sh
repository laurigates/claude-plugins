#!/usr/bin/env bash
# Regression test for scripts/export-pi-agents.py (#2633, #2649).
#
# The projection is the only thing standing between 21 marketplace subagents and
# invisibility in pi: pi does not read `.claude/agents/`, so an exporter that
# silently drops a tool, misnames a field, or emits a name pi rejects produces
# agents that either under-perform or fail to load with `tools-error:…`. None of
# that raises an error anywhere else, which is why this suite executes the
# exporter rather than grepping it.
#
# Guards:
#   A. Claude Code tool names translate to pi's built-ins, order preserved
#   B. `Agent(a, b)` becomes `allowed_subagents:` (nesting), not a tool grant
#   C. scoped `Bash(cmd *)` widens to `bash` and is REPORTED (`WIDENED_BASH=`)
#   D. Claude-Code-only tools are dropped and REPORTED, never emitted
#   E. `maxTurns` -> `max_turns`, `skills:` list preserved, unknown keys reported
#   F. an agent with no description is SKIPPED and reported, never emitted bare
#   G. the prompt body survives verbatim and the header round-trips as YAML
#   H. every emitted tool name is one of pi's 7 built-ins (the schema contract)
#   I. the justfile recipes exist, are additive, and the export has no network step
#   J. --model (#2649): preserve (default) emits the source pin, inherit emits NO
#      `model:` key at all, a model id replaces the pin, a bad value (incl. a wrong-case mode name) exits non-zero,
#      and the justfile threads the mode through both recipes
#   K. --model-map: a source pin naming a mapped tier (`opus=prov/x`) takes the
#      map's target, every other agent falls through to --model, a target of
#      `inherit` drops the key, unmatched tiers are reported, malformed maps exit 2
#   L. read-only widening cohort (#2645): an agent with a scoped Bash(...) and no
#      Write/Edit is REPORTED in READONLY_WIDENED=, and the real corpus's cohort
#      equals the table in docs/pi-export.md § Subagents, so no agent joins the
#      cohort (gains an unscoped shell in pi) without being listed there
#   N. no exported agent carries an `ext:` selector (#2647), which would hide the
#      adapter's search_skills, and the adapter keeps the selector name the docs give
#   M. --plugin NAME (repeatable) exports only those plugins' agents; a plugin
#      with no agents exports zero with STATUS=OK; an unknown or malformed name
#      exits 2 before anything is written; the justfile threads the names
#      through export-, install- and setup-pi; install-pi-agents rejects an
#      unknown name even when it would self-skip for a missing pi-subagents
set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "$script_dir/../.." && pwd)"
exporter="$repo_root/scripts/export-pi-agents.py"
justfile="$repo_root/justfile"

pass_count=0
fail_count=0
assert() {
  if [ "$2" = "true" ]; then
    pass_count=$((pass_count + 1))
  else
    echo "FAIL: $1" >&2
    fail_count=$((fail_count + 1))
  fi
}

if ! python3 -c 'import yaml' 2>/dev/null; then
  echo "SKIP: PyYAML not available"
  exit 0
fi

fixture="$(mktemp -d)"
[ -n "$fixture" ] || { echo "mktemp failed" >&2; exit 1; }
trap 'rm -rf "$fixture"' EXIT

# --- fixture marketplace -----------------------------------------------------
mkdir -p "$fixture/src/plugins/demo-plugin/agents"
cat > "$fixture/src/plugins/demo-plugin/agents/worker.md" <<'MD'
---
name: worker
model: opus
color: "#7B1FA2"
description: |
  Does the work.
  Wrapped across lines on purpose.
tools: Glob, Grep, Read, Edit, Write, Bash(git diff *), Bash(git log *), Bash, Agent(reviewer, tester), TodoWrite, WebFetch
skills:
  - alpha-skill
  - beta-skill
context: fork
maxTurns: 20
created: 2026-01-24
modified: 2026-06-28
reviewed: 2026-06-28
---

# Worker Agent

Body line one.

| a | b |
|---|---|
| 1 | 2 |
MD

# `tools: "*"` is the wildcard spelling; it must expand to every built-in, not
# to whatever the map happens to contain.
cat > "$fixture/src/plugins/demo-plugin/agents/wildcard.md" <<'MD'
---
name: wildcard
description: Declares the wildcard tool scope.
tools: "*"
maxTurns: 5
---

# Wildcard Agent
MD

# `tools: none` is the one value where an omitted key is NOT equivalent: no key
# grants all 7 built-ins in pi, so dropping it here would widen the agent.
cat > "$fixture/src/plugins/demo-plugin/agents/no-tools.md" <<'MD'
---
name: no-tools
description: Declares no built-in tools at all.
tools: none
---

# No Tools Agent
MD

# No description — pi routes subagents by description, so emitting this bare
# would produce an agent the model can never be told to pick.
cat > "$fixture/src/plugins/demo-plugin/agents/nameless.md" <<'MD'
---
name: nameless
model: opus
---

# Nameless
MD

echo "=== TEST A/B/C/D/E: projection of a full-frontmatter agent ==="
export_out="$(python3 "$exporter" "$fixture/src" "$fixture/out" 2>&1)"
export_rc=$?
out_agent="$fixture/out/agents/worker.md"
assert "worker.md is emitted" "$([ -f "$out_agent" ] && echo true || echo false)"

# Order is preserved as declared (Glob, Grep, Read, Edit, Write -> find, grep,
# read, edit, write) and `bash` follows the first Bash(...) entry it came from.
assert "tools translate to pi built-ins, in declaration order" \
  "$(python3 - "$out_agent" <<'PY'
import sys, yaml
t = open(sys.argv[1]).read()
fm = yaml.safe_load(t[4:t.find("\n---\n", 3)])
print("true" if fm.get("tools") == "find, grep, read, edit, write, bash" else "false")
PY
)"

assert "Agent(a, b) becomes allowed_subagents, not a tool" \
  "$(python3 - "$out_agent" <<'PY'
import sys, yaml
t = open(sys.argv[1]).read()
fm = yaml.safe_load(t[4:t.find("\n---\n", 3)])
ok = fm.get("allowed_subagents") == "reviewer, tester"
print("true" if ok and "agent" not in str(fm.get("tools", "")).lower() else "false")
PY
)"

# A bare `Agent` allows every type; pi needs `all`, since an omitted key means
# the agent cannot delegate at all.
mkdir -p "$fixture/src-router/plugins/demo-plugin/agents"
cat > "$fixture/src-router/plugins/demo-plugin/agents/router.md" <<'MD'
---
name: router
description: Delegates to any agent.
tools: Read, Agent
---

# Router Agent
MD
python3 "$exporter" "$fixture/src-router" "$fixture/out-router" >/dev/null 2>&1
assert "a bare Agent becomes allowed_subagents: all" \
  "$(grep -qx 'allowed_subagents: all' "$fixture/out-router/agents/router.md" && echo true || echo false)"

assert "maxTurns -> max_turns; skills list preserved; unreviewed keys dropped" \
  "$(python3 - "$out_agent" <<'PY'
import sys, yaml
t = open(sys.argv[1]).read()
fm = yaml.safe_load(t[4:t.find("\n---\n", 3)])
ok = (
    fm.get("max_turns") == 20
    and fm.get("skills") == "alpha-skill, beta-skill"
    and "maxTurns" not in fm
    and "created" not in fm
    and "modified" not in fm
    and "reviewed" not in fm
)
print("true" if ok else "false")
PY
)"

# Guard integrity: the two assertions above are equalities, so a dropped key is
# already excluded — assert the drops by NAME so a loosened comparison cannot
# quietly readmit them, and assert `context` is reported rather than mapped.
assert "Claude-Code-only tools are NOT emitted" \
  "$(python3 - "$out_agent" <<'PY'
import sys, yaml
t = open(sys.argv[1]).read()
fm = yaml.safe_load(t[4:t.find("\n---\n", 3)])
bad = {"TodoWrite", "WebFetch", "TaskOutput", "WebSearch", "context"}
print("true" if not (bad & set(fm)) else "false")
PY
)"

# Two scoped Bash(..) entries plus one bare `Bash`: the count is of entries whose
# scope was dropped, not of `bash` occurrences in the output (which is one).
assert "scoped Bash(..) widening is reported per entry (WIDENED_BASH=2)" \
  "$(case "$export_out" in *"WIDENED_BASH=2"*) echo true ;; *) echo false ;; esac)"

assert "dropped tools are reported by name, never silent" \
  "$(case "$export_out" in *"DROPPED_TOOLS="*"TodoWrite:1"*) case "$export_out" in *"WebFetch:1"*) echo true ;; *) echo false ;; esac ;; *) echo false ;; esac)"

assert "unmapped source keys are reported (DROPPED_KEYS names context)" \
  "$(case "$export_out" in *"DROPPED_KEYS=plugins/demo-plugin/agents/worker.md:context"*) echo true ;; *) echo false ;; esac)"

echo "=== TEST F/G/H: skips, body fidelity, and the pi tool-name contract ==="
assert "description-less agent is SKIPPED, not emitted" \
  "$([ ! -f "$fixture/out/agents/nameless.md" ] && echo true || echo false)"
assert "the skip is reported (never silent) and non-zero" \
  "$(case "$export_out" in *"SKIPPED_AGENTS=1"*"nameless.md"*) [ "$export_rc" -ne 0 ] && echo true || echo false ;; *) echo false ;; esac)"

assert "prompt body survives verbatim" \
  "$(python3 - "$out_agent" <<'PY'
import sys
t = open(sys.argv[1]).read()
body = t[t.find("\n---\n", 3) + 5:]
print("true" if body.strip().startswith("# Worker Agent")
      and "| 1 | 2 |" in body else "false")
PY
)"

# The multi-line `description: |` must arrive as ONE logical line: no folded
# scalar, no escaped unicode, no trailing newline artefact.
assert "a block-scalar description lands as a single line" \
  "$(python3 - "$out_agent" <<'PY'
import sys, yaml
t = open(sys.argv[1]).read()
end = t.find("\n---\n", 3)
fm = yaml.safe_load(t[4:end])
desc = fm.get("description", "")
print("true" if desc == "Does the work. Wrapped across lines on purpose." else "false")
PY
)"

# THE schema contract: pi's `tools:` is a name-only allowlist and an unknown
# entry is a hard error at load time. Assert against the built-in set
# (createCodingTools + createReadOnlyTools, pi 0.84.1) by name, not by count.
assert "every emitted tool is one of pi's 7 built-ins" \
  "$(python3 - "$out_agent" <<'PY'
import sys, yaml
PI_BUILTINS = {"read", "bash", "edit", "write", "grep", "find", "ls"}
t = open(sys.argv[1]).read()
fm = yaml.safe_load(t[4:t.find("\n---\n", 3)])
emitted = {tool.strip() for tool in str(fm.get("tools", "")).split(",") if tool.strip()}
print("true" if emitted and emitted <= PI_BUILTINS else "false")
PY
)"

assert "tools: '*' expands to all 7 built-ins" \
  "$(python3 - "$fixture/out/agents/wildcard.md" <<'PY'
import sys, yaml
PI_BUILTINS = {"read", "bash", "edit", "write", "grep", "find", "ls"}
t = open(sys.argv[1]).read()
fm = yaml.safe_load(t[4:t.find("\n---\n", 3)])
emitted = {tool.strip() for tool in str(fm.get("tools", "")).split(",") if tool.strip()}
print("true" if emitted == PI_BUILTINS else "false")
PY
)"

# The negative direction of the same key: an omitted `tools:` grants all 7 in
# pi, so `none` must survive as `none` rather than being dropped.
assert "tools: none stays none (it must not widen to all built-ins)" \
  "$(python3 - "$fixture/out/agents/no-tools.md" <<'PY'
import sys, yaml
t = open(sys.argv[1]).read()
fm = yaml.safe_load(t[4:t.find("\n---\n", 3)])
print("true" if fm.get("tools") == "none" else "false")
PY
)"

echo "=== TEST I: recipes exist, install is additive, no network step ==="
assert "justfile carries export-pi-agents and install-pi-agents" \
  "$(grep -q '^export-pi-agents' "$justfile" && grep -q '^install-pi-agents' "$justfile" && echo true || echo false)"
assert "setup-pi wires the export in" \
  "$(grep -A 4 '^setup-pi \*plugins:' "$justfile" | grep -q '{{harness}} sync pi' && grep -A 25 '^install-pi-agents' "$justfile" | grep -q 'export-pi-agents.py' && echo true || echo false)"
# The install must never rm -rf the target: ~/.pi/agent/agents/ is shared with
# agents the user wrote, and a clobbering install is unrecoverable.
# shellcheck disable=SC2016  # $target is a literal to match in the justfile, not an expansion
assert "install-pi-agents does not rm -rf its target" \
  "$(grep -A 20 '^install-pi-agents' "$justfile" | grep -qE 'rm -rf "?\$?\{?target|rm -rf \$target' && echo false || echo true)"
assert "the exporter invokes no bunx/npx/network step" \
  "$(grep -qE '(bunx|npx)[[:space:]]|npm install|curl ' "$exporter" && echo false || echo true)"

echo "=== TEST J: --model preserve | inherit | <model> ==="
# fm_model <agent-file> — the emitted header's `model` value, or __ABSENT__ when
# the key is not there at all (inherit must omit it, not emit a null).
fm_model() {
  python3 - "$1" <<'PY'
import sys, yaml
t = open(sys.argv[1]).read()
fm = yaml.safe_load(t[4:t.find("\n---\n", 3)])
print(fm["model"] if "model" in fm else "__ABSENT__")
PY
}

assert "default (preserve) emits the source pin: model: opus" \
  "$([ "$(fm_model "$out_agent")" = "opus" ] && echo true || echo false)"
assert "default run reports MODEL_MODE=preserve and the emitted pin count" \
  "$(case "$export_out" in *"MODEL_MODE=preserve"*"MODEL_PINS=1"*) echo true ;; *) echo false ;; esac)"

preserve_out="$(python3 "$exporter" --model=preserve "$fixture/src" "$fixture/out-preserve" 2>&1)"
assert "explicit --model=preserve keeps model: opus" \
  "$(grep -qx 'model: opus' "$fixture/out-preserve/agents/worker.md" && echo true || echo false)"
assert "explicit --model=preserve reports MODEL_MODE=preserve" \
  "$(case "$preserve_out" in *"MODEL_MODE=preserve"*) echo true ;; *) echo false ;; esac)"

inherit_out="$(python3 "$exporter" --model inherit "$fixture/src" "$fixture/out-inherit" 2>&1)"
assert "--model inherit emits no ^model: line at all" \
  "$(grep -q '^model:' "$fixture/out-inherit/agents/worker.md" && echo false || echo true)"
assert "--model inherit leaves no model key (absent, not null)" \
  "$([ "$(fm_model "$fixture/out-inherit/agents/worker.md")" = "__ABSENT__" ] && echo true || echo false)"
assert "--model inherit reports MODEL_MODE=inherit and MODEL_PINS=0" \
  "$(case "$inherit_out" in *"MODEL_MODE=inherit"*"MODEL_PINS=0"*) echo true ;; *) echo false ;; esac)"
assert "--model inherit keeps the rest of the header (tools survive)" \
  "$(grep -qx 'tools: find, grep, read, edit, write, bash' "$fixture/out-inherit/agents/worker.md" && echo true || echo false)"

override_out="$(python3 "$exporter" --model mlx-local/qwen3 "$fixture/src" "$fixture/out-override" 2>&1)"
assert "--model <id> replaces the source pin" \
  "$([ "$(fm_model "$fixture/out-override/agents/worker.md")" = "mlx-local/qwen3" ] && echo true || echo false)"
assert "--model <id> pins agents that declared none (one model for the set)" \
  "$([ "$(fm_model "$fixture/out-override/agents/wildcard.md")" = "mlx-local/qwen3" ] && echo true || echo false)"
assert "--model <id> reports MODEL_MODE=<id> and counts every emitted pin" \
  "$(case "$override_out" in *"MODEL_MODE=mlx-local/qwen3"*"MODEL_PINS=3"*) echo true ;; *) echo false ;; esac)"

python3 "$exporter" --model '' "$fixture/src" "$fixture/out-bad" >/dev/null 2>&1; bad_rc=$?
assert "an empty --model is rejected non-zero (exit 2)" \
  "$([ "$bad_rc" -eq 2 ] && echo true || echo false)"
python3 "$exporter" --model 'two words' "$fixture/src" "$fixture/out-bad" >/dev/null 2>&1; bad_rc=$?
assert "a --model with whitespace is rejected non-zero (exit 2)" \
  "$([ "$bad_rc" -eq 2 ] && echo true || echo false)"
python3 "$exporter" --model PRESERVE "$fixture/src" "$fixture/out-bad" >/dev/null 2>&1; bad_rc=$?
assert "a wrong-case mode name (--model PRESERVE) is rejected non-zero (exit 2)" \
  "$([ "$bad_rc" -eq 2 ] && echo true || echo false)"
python3 "$exporter" --model Inherit "$fixture/src" "$fixture/out-bad" >/dev/null 2>&1; bad_rc=$?
assert "a wrong-case mode name (--model Inherit) is rejected non-zero (exit 2)" \
  "$([ "$bad_rc" -eq 2 ] && echo true || echo false)"
assert "a rejected --model writes nothing" \
  "$([ ! -e "$fixture/out-bad" ] && echo true || echo false)"
python3 "$exporter" "$fixture/src" >/dev/null 2>&1; bad_rc=$?
assert "a missing positional is still a usage error (exit 2)" \
  "$([ "$bad_rc" -eq 2 ] && echo true || echo false)"

assert "export-pi-agents recipe takes model=\"preserve\" and passes --model" \
  "$(grep -qE '^export-pi-agents .*model="preserve"' "$justfile" && grep -A 8 '^export-pi-agents' "$justfile" | grep -q -- '--model' && echo true || echo false)"
assert "install-pi-agents recipe takes model=\"preserve\" and passes --model" \
  "$(grep -qE '^install-pi-agents .*model="preserve"' "$justfile" && grep -A 25 '^install-pi-agents' "$justfile" | grep -q -- '--model' && echo true || echo false)"

echo "=== TEST K: --model-map <tier>=<target>,... ==="
# A separate source tree, so the pin counts asserted in J stay unchanged.
tiers="$fixture/src-tiers/plugins/tier-plugin/agents"
mkdir -p "$tiers"
for spec in big:opus small:haiku mid:sonnet plain:; do
  agent=${spec%%:*}; pin=${spec#*:}
  {
    echo "---"
    echo "name: $agent"
    echo "description: The $agent tier agent."
    [ -n "$pin" ] && echo "model: $pin"
    echo "tools: Read"
    echo "---"
    echo ""
    echo "# $agent"
  } > "$tiers/$agent.md"
done

map_out="$(python3 "$exporter" --model-map opus=prov/large,haiku=prov/small "$fixture/src-tiers" "$fixture/out-map" 2>&1)"; map_rc=$?
assert "--model-map exits 0" "$([ "$map_rc" -eq 0 ] && echo true || echo false)"
assert "a mapped opus pin becomes its target" \
  "$([ "$(fm_model "$fixture/out-map/agents/big.md")" = "prov/large" ] && echo true || echo false)"
assert "a mapped haiku pin becomes its own target" \
  "$([ "$(fm_model "$fixture/out-map/agents/small.md")" = "prov/small" ] && echo true || echo false)"
assert "an unmapped tier falls through to --model (default preserve keeps sonnet)" \
  "$([ "$(fm_model "$fixture/out-map/agents/mid.md")" = "sonnet" ] && echo true || echo false)"
assert "an unpinned agent stays unpinned under preserve" \
  "$([ "$(fm_model "$fixture/out-map/agents/plain.md")" = "__ABSENT__" ] && echo true || echo false)"
assert "the map is reported sorted, with MODEL_PINS counting emitted pins" \
  "$(case "$map_out" in *"MODEL_MAP=haiku=prov/small,opus=prov/large"*"MODEL_PINS=3"*) echo true ;; *) echo false ;; esac)"
assert "a map whose tiers all matched reports an empty MODEL_MAP_UNUSED" \
  "$(grep -qx 'MODEL_MAP_UNUSED=' <<<"$map_out" && echo true || echo false)"

both_out="$(python3 "$exporter" --model prov/default --model-map opus=prov/large "$fixture/src-tiers" "$fixture/out-both" 2>&1)"
assert "with --model <id>, the map wins for mapped tiers" \
  "$([ "$(fm_model "$fixture/out-both/agents/big.md")" = "prov/large" ] && echo true || echo false)"
assert "with --model <id>, unmapped tiers take --model" \
  "$([ "$(fm_model "$fixture/out-both/agents/small.md")" = "prov/default" ] && [ "$(fm_model "$fixture/out-both/agents/mid.md")" = "prov/default" ] && echo true || echo false)"
assert "with --model <id>, unpinned agents take --model" \
  "$([ "$(fm_model "$fixture/out-both/agents/plain.md")" = "prov/default" ] && echo true || echo false)"
assert "--model <id> plus a map reports MODEL_PINS=4" \
  "$(grep -qx 'MODEL_PINS=4' <<<"$both_out" && echo true || echo false)"

python3 "$exporter" --model inherit --model-map haiku=prov/small "$fixture/src-tiers" "$fixture/out-inh" >/dev/null 2>&1
assert "with --model inherit, a mapped tier still gets its target" \
  "$([ "$(fm_model "$fixture/out-inh/agents/small.md")" = "prov/small" ] && echo true || echo false)"
assert "with --model inherit, unmapped tiers lose the key" \
  "$([ "$(fm_model "$fixture/out-inh/agents/big.md")" = "__ABSENT__" ] && echo true || echo false)"

drop_out="$(python3 "$exporter" --model-map opus=inherit,fable=prov/x "$fixture/src-tiers" "$fixture/out-drop" 2>&1)"
assert "a map target of inherit drops that tier's model key" \
  "$([ "$(fm_model "$fixture/out-drop/agents/big.md")" = "__ABSENT__" ] && echo true || echo false)"
assert "a tier no agent pins is reported in MODEL_MAP_UNUSED, not an error" \
  "$(grep -qx 'MODEL_MAP_UNUSED=fable' <<<"$drop_out" && grep -qx 'STATUS=OK' <<<"$drop_out" && echo true || echo false)"

for bad in 'opus' 'opus=' '=prov/x' 'opus=a,opus=b' 'opus=preserve' 'opus=two words' 'opus=a,,haiku=b' ''; do
  python3 "$exporter" --model-map "$bad" "$fixture/src-tiers" "$fixture/out-map-bad" >/dev/null 2>&1; bad_rc=$?
  assert "a malformed --model-map '$bad' is rejected non-zero (exit 2)" \
    "$([ "$bad_rc" -eq 2 ] && echo true || echo false)"
done
assert "a rejected --model-map writes nothing" \
  "$([ ! -e "$fixture/out-map-bad" ] && echo true || echo false)"

assert "export-pi-agents recipe takes model_map=\"\" and passes --model-map" \
  "$(grep -qE '^export-pi-agents .*model_map=""' "$justfile" && grep -A 10 '^export-pi-agents' "$justfile" | grep -q -- '--model-map' && echo true || echo false)"
assert "install-pi-agents recipe takes model_map=\"\" and passes --model-map" \
  "$(grep -qE '^install-pi-agents .*model_map=""' "$justfile" && grep -A 28 '^install-pi-agents' "$justfile" | grep -q -- '--model-map' && echo true || echo false)"

echo "=== TEST N: no ext: selector, and a stable adapter name (#2647) ==="
# One `ext:` entry turns an agent's extension tools into an allowlist, so an
# exported web selector would hide the adapter's search_skills.
python3 "$exporter" "$repo_root" "$fixture/out-ext" >/dev/null 2>&1
assert "research is exported" "$([ -s "$fixture/out-ext/agents/research.md" ] && echo true || echo false)"
assert "no exported agent has an ext: selector" \
  "$(grep -lE '^tools:.*ext:' "$fixture"/out-ext/agents/*.md >/dev/null 2>&1 && echo false || echo true)"
# pi-subagents names an extension after the package that declares its entry file;
# docs/pi-export.md tells hand-written agents to select it by that name.
assert "adapters/package.json declares pi/index.ts under the documented name" \
  "$(python3 - "$repo_root" <<'PY'
import json, sys
from pathlib import Path
root = Path(sys.argv[1])
pkg = json.loads((root / "adapters/package.json").read_text())
short = pkg["name"].rsplit("/", 1)[-1]
doc = (root / "docs/pi-export.md").read_text()
ok = "./pi/index.ts" in pkg["pi"]["extensions"] and f"ext:{short}," in doc
print("true" if ok else "false")
PY
)"

echo "=== TEST L: read-only widening cohort (#2645) ==="
# A separate source tree, so the counts asserted above stay unchanged.
ro="$fixture/src-ro/plugins/ro-plugin/agents"
mkdir -p "$ro"
for spec in "reader:Read, Grep, Bash(cat *), Bash(jq *)" \
            "writer:Read, Edit, Bash(git diff *)" \
            "shell:Read, Bash" \
            "plain:Read, Grep"; do
  agent=${spec%%:*}; tools=${spec#*:}
  printf -- '---\nname: %s\ndescription: The %s agent.\ntools: %s\n---\n\n# %s\n' \
    "$agent" "$agent" "$tools" "$agent" > "$ro/$agent.md"
done
ro_out="$(python3 "$exporter" "$fixture/src-ro" "$fixture/out-ro" 2>&1)"
# Only `reader` loses a scope with no Write/Edit: `writer` can already write,
# `shell` declared an unscoped Bash (nothing widened), `plain` has no Bash.
assert "a scoped-Bash agent without Write/Edit is reported in READONLY_WIDENED=" \
  "$(grep -qx 'READONLY_WIDENED=plugins/ro-plugin/agents/reader.md' <<<"$ro_out" && echo true || echo false)"

doc="$repo_root/docs/pi-export.md"
# shellcheck disable=SC2016  # the backticks are literal markdown, not an expansion
documented="$(awk '/<!-- readonly-widened:start -->/{f=1;next} /<!-- readonly-widened:end -->/{f=0} f' "$doc" \
  | grep -oE '^\| `plugins/[a-z0-9-]+-plugin/agents/[a-z0-9-]+\.md`' | tr -d '|` ' | LC_ALL=C sort | paste -sd, -)"
corpus_out="$(python3 "$exporter" "$repo_root" "$fixture/out-corpus" 2>&1)"
actual="$(grep -m1 '^READONLY_WIDENED=' <<<"$corpus_out" | cut -d= -f2)"
assert "docs/pi-export.md lists the read-only widened agents (table not empty)" \
  "$([ -n "$documented" ] && echo true || echo false)"
if [ "$actual" != "$documented" ]; then
  echo "  corpus:     $actual" >&2
  echo "  documented: $documented" >&2
fi
assert "the corpus's read-only widened cohort equals the documented list" \
  "$([ -n "$actual" ] && [ "$actual" = "$documented" ] && echo true || echo false)"

echo "=== TEST M: --plugin limits the export ==="
pf="$fixture/src-pf"
for plug in one-plugin two-plugin empty-plugin; do
  mkdir -p "$pf/plugins/$plug/.claude-plugin"
  echo '{"name": "'"$plug"'"}' > "$pf/plugins/$plug/.claude-plugin/plugin.json"
done
for spec in one-plugin:alpha one-plugin:beta two-plugin:gamma; do
  plug=${spec%%:*}; agent=${spec#*:}
  mkdir -p "$pf/plugins/$plug/agents"
  printf -- '---\nname: %s\ndescription: The %s agent.\ntools: Read\n---\n\n# %s\n' \
    "$agent" "$agent" "$agent" > "$pf/plugins/$plug/agents/$agent.md"
done
pf_out="$(python3 "$exporter" --plugin one-plugin "$pf" "$fixture/out-pf1" 2>&1)"
assert "--plugin one-plugin exports only its two agents" \
  "$(grep -qx 'OUTPUT_AGENTS=2' <<<"$pf_out" && [ -f "$fixture/out-pf1/agents/alpha.md" ] \
     && [ ! -e "$fixture/out-pf1/agents/gamma.md" ] && echo true || echo false)"
assert "--plugin is reported as PLUGINS=" \
  "$(grep -qx 'PLUGINS=one-plugin' <<<"$pf_out" && echo true || echo false)"
pf_out="$(python3 "$exporter" --plugin one-plugin --plugin two-plugin "$pf" "$fixture/out-pf2" 2>&1)"
assert "repeated --plugin unions the selection" \
  "$(grep -qx 'OUTPUT_AGENTS=3' <<<"$pf_out" && echo true || echo false)"
pf_out="$(python3 "$exporter" "$pf" "$fixture/out-pf-all" 2>&1)"
assert "no --plugin exports every plugin (PLUGINS=all)" \
  "$(grep -qx 'OUTPUT_AGENTS=3' <<<"$pf_out" && grep -qx 'PLUGINS=all' <<<"$pf_out" && echo true || echo false)"
pf_out="$(python3 "$exporter" --plugin empty-plugin "$pf" "$fixture/out-pf-empty" 2>&1)"; pf_rc=$?
assert "a plugin with no agents exports zero with STATUS=OK and exit 0" \
  "$([ "$pf_rc" -eq 0 ] && grep -qx 'OUTPUT_AGENTS=0' <<<"$pf_out" && grep -qx 'STATUS=OK' <<<"$pf_out" && echo true || echo false)"
# The message is asserted too: argparse also exits 2 on an unrecognised flag,
# so the exit code alone cannot tell validation from "no --plugin support".
pf_err="$(python3 "$exporter" --plugin nope-plugin "$pf" "$fixture/out-pf-bad" 2>&1)"; pf_rc=$?
assert "an unknown plugin name exits 2 naming it, and writes nothing" \
  "$([ "$pf_rc" -eq 2 ] && [ ! -e "$fixture/out-pf-bad" ] && grep -q "'nope-plugin' is not a plugin" <<<"$pf_err" && echo true || echo false)"
pf_err="$(python3 "$exporter" --plugin ../one-plugin "$pf" "$fixture/out-pf-bad2" 2>&1)"; pf_rc=$?
assert "a path-shaped plugin name exits 2 as invalid" \
  "$([ "$pf_rc" -eq 2 ] && [ ! -e "$fixture/out-pf-bad2" ] && grep -q 'invalid plugin name' <<<"$pf_err" && echo true || echo false)"
assert "export-pi-agents and install-pi-agents take *plugins and pass --plugin" \
  "$(grep -qE '^export-pi-agents .*\*plugins:' "$justfile" && grep -qE '^install-pi-agents .*\*plugins:' "$justfile" \
     && grep -A 30 '^install-pi-agents' "$justfile" | grep -q -- '--plugin' && echo true || echo false)"
if command -v just >/dev/null 2>&1; then
  # PI_CODING_AGENT_DIR points at an empty dir, so pi-subagents is "absent"
  # and the recipe would self-skip; the name check must come first.
  pf_err="$(PI_CODING_AGENT_DIR="$fixture/no-pi" just -f "$justfile" install-pi-agents "$fixture/pi-agents-bad" preserve "" nope-plugin 2>&1)"; pf_rc=$?
  assert "install-pi-agents rejects an unknown plugin before its pi-subagents skip" \
    "$([ "$pf_rc" -eq 2 ] && grep -q "'nope-plugin' is not a plugin" <<<"$pf_err" && ! grep -q '^SKIP' <<<"$pf_err" && echo true || echo false)"
else
  echo "SKIP: just not available — install-pi-agents name-check case not run"
fi

echo ""
echo "=== SUMMARY ==="
echo "PASSED=$pass_count"
echo "FAILED=$fail_count"
if [ "$fail_count" -eq 0 ]; then
  echo "STATUS=OK"
  exit 0
fi
echo "STATUS=FAIL"
exit 1
