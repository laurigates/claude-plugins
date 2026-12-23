#!/usr/bin/env bash
# Regression test for scripts/harness.py — `just harness-sync`, `harness-check`
# and the pi/agy/OpenCode check and register recipes built on it.
#
# Every path it writes comes from an environment variable, so the test points
# those at a fixture and puts stub CLIs first on PATH. The exports are the real
# ones, generated from this checkout.
#
# Guards:
#   A. an empty setup: every surface ERROR, exit 1, and check writes nothing
#   B. sync fixes them (FIXED only after a second probe), then check agrees
#   C. a second sync changes no file
#   D. what the user wrote survives: other agents, hooks, skills, settings keys
#   E. an outdated install is ERROR, not "present" — agents, hooks, skills —
#      and sync repairs it
#   F. a custom pi `model:` survives, and a new agent takes its tier's choice
#   G. a plugin-hooks dir this repo did not write is reported and left alone
#   H. a recorded plugin scope is kept, not widened
#   I. an unparseable config is reported and left byte-identical
#   J. a harness that is not installed: skipped by default, ERROR when named
#   K. sync refuses to run from a linked worktree; check still works there
#   L. a fix that does not take is reported as still wrong, never FIXED
#   M. version checks: an outdated CLI is WARN, sync upgrades it; pins hold
#   N. register/unregister are idempotent and touch only their own keys
#   O. every plain output satisfies the structured-output contract
#   P. the recipes call harness.py, also when a parent justfile mounts this one
#   Q. a user's own agent under one of our names is left alone; a file from before
#      the record is backed up before it is replaced
#   R. files this repo no longer ships are removed, edited ones are not
#   S. what the user switched off stays off: pi `-path`, `-builtin:mcp`, agy
#      `enabled: false`, and their own permission.skill rules
#   T. a scope that is malformed, or names a deleted plugin, never widens
#   U. agy: configure, unconfigure and a changed scope converge; a moved checkout
#      is repaired
#   V. OpenCode: a .jsonc is read but not rewritten, a moved checkout keeps the
#      adapter's options, no config yields only our two keys, 2.x gets nothing
set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "$script_dir/../.." && pwd)"
harness="$repo_root/scripts/harness.py"
contract="$repo_root/scripts/check-structured-output-contract.sh"
justfile="$repo_root/justfile"

if ! python3 -c 'import yaml' 2>/dev/null; then
  echo "SKIP: PyYAML not available"
  exit 0
fi

pass_count=0
fail_count=0
# assert <description> <command...>: passes when the command exits 0
assert() {
  local what="$1"
  shift
  if "$@" >/dev/null 2>&1; then
    pass_count=$((pass_count + 1))
  else
    echo "FAIL: $what" >&2
    fail_count=$((fail_count + 1))
  fi
}
refute() {
  local what="$1"
  shift
  if "$@" >/dev/null 2>&1; then
    echo "FAIL: $what" >&2
    fail_count=$((fail_count + 1))
  else
    pass_count=$((pass_count + 1))
  fi
}

tmp="$(mktemp -d)"
[ -n "$tmp" ] || { echo "mktemp failed" >&2; exit 1; }
tmp="$(cd -P -- "$tmp" && pwd -P)" || { echo "cannot resolve $tmp" >&2; exit 1; }
trap 'rm -rf "$tmp"' EXIT

# As a commit hook in a linked worktree this inherits GIT_DIR, and `git init` in a
# fixture would then re-initialise the real repository as bare.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR GIT_NAMESPACE GIT_PREFIX
unset FORCE_COLOR NO_COLOR CLICOLOR_FORCE REPORT_VIEW PI_SETTINGS PI_AGENTS_DIR PI_EXTENSIONS_DIR PI_SKILL_DISCOVERY
unset OPENCODE_MODEL OPENCODE_PORT OPENCODE_PLUGINS
export HARNESS_ALLOW_WORKTREE=1

# --- stub CLIs ----------------------------------------------------------------
stubs="$tmp/bin"
mkdir -p "$stubs"
cat >"$stubs/pi" <<'SH'
#!/usr/bin/env bash
case "$1" in
  --version) echo "9.9.1-stub" ;;
  --help) echo "pi stub" ;;
  install)
    file="$PI_CODING_AGENT_DIR/settings.json"
    [ -s "$file" ] || echo '{}' >"$file"
    jq --arg source "$2" '.packages = ((.packages // []) + [$source])' "$file" >"$file.new" && mv "$file.new" "$file"
    ;;
esac
SH
printf '#!/usr/bin/env bash\necho 9.9.2-stub\n' >"$stubs/agy"
# shellcheck disable=SC2016  # expanded by the stub
printf '#!/usr/bin/env bash\necho "${OC_STUB_VERSION:-1.9.3}-stub"\n' >"$stubs/opencode"
# bun would install into the real adapters/ dir and ollama would pull a model.
printf '#!/usr/bin/env bash\necho "stub: no install" >&2\nexit 1\n' | tee "$stubs/bun" >"$stubs/ollama"
chmod +x "$stubs"/*
export PATH="$stubs:$PATH"
for tool in pi agy opencode; do
  if ! "$tool" --version | grep -q -- '-stub$'; then
    echo "stub $tool is not first on PATH" >&2
    exit 1
  fi
done

use() { # use <fixture name>: point every harness at $tmp/<name>
  home="$tmp/$1"
  mkdir -p "$home/pi" "$home/agy" "$home/oc"
  export PI_CODING_AGENT_DIR="$home/pi" AGY_CONFIG="$home/agy" OPENCODE_CONFIG="$home/oc"
  export PI_SKILL_DISCOVERY="$home/pi/skill-discovery.json"
}
go() { # go <args...>: run offline, leaving $out and $rc
  rc=0
  out="$(python3 "$harness" "$@" --offline 2>"$tmp/err")" || rc=$?
}
# Both are called through assert, which shellcheck cannot follow.
# shellcheck disable=SC2317
is() { grep -q "^$1=$2\\b" <<<"$out"; }
# shellcheck disable=SC2317
valid() { bash "$contract" --validate - <<<"$out"; }
snapshot() { (cd "$1" && find . -type f -exec cksum {} + | sort); }

echo "=== TEST A: nothing set up ==="
use a
before="$(snapshot "$home")"
go check
assert "A: exit 1" test "$rc" -eq 1
for key in PI_SKILL_ADAPTER PI_SAFETY_HOOKS AGY_SKILLS AGY_SUBAGENTS AGY_SAFETY_HOOKS OPENCODE_SKILL_ADAPTER OPENCODE_AGENTS_HOOKS; do
  assert "A: $key is ERROR" is "$key" ERROR
done
assert "A: a missing pi package is only a WARN" is PI_SUBAGENT_PACKAGE WARN
assert "A: check wrote nothing" test "$before" = "$(snapshot "$home")"
assert "A: contract holds with WARN and ERROR rows" valid

echo "=== TEST B/C/D: sync, sync again, user content ==="
use b
echo '{"theme":"dark","extensions":["!/mine/*.old.ts","/mine/ext.ts"]}' >"$home/pi/settings.json"
mkdir -p "$home/pi/agents" "$home/agy/agents/mine" "$home/oc/agents"
echo "my agent" | tee "$home/pi/agents/mine.md" "$home/agy/agents/mine/agent.md" "$home/oc/agents/mine.md" >/dev/null
echo '{"my-hook":{"PreToolUse":[]}}' >"$home/agy/hooks.json"
echo '{"entries":[{"path":"/mine/skills"}]}' >"$home/agy/skills.json"
echo '{"model":"me/mine","plugin":["my-plugin"],"permission":{"bash":"ask"}}' >"$home/oc/opencode.json"
go sync
assert "B: exit 0 once everything fixable is fixed" test "$rc" -eq 0
for key in PI_SKILL_ADAPTER PI_SUBAGENT_PACKAGE PI_MCP_CLIENT PI_SUBAGENTS PI_SAFETY_HOOKS AGY_SKILLS AGY_SUBAGENTS AGY_SAFETY_HOOKS OPENCODE_SKILL_ADAPTER OPENCODE_AGENTS_HOOKS; do
  assert "B: $key is FIXED" is "$key" FIXED
done
assert "B: contract holds for sync" valid
assert "B: a first install needs no backup" test ! -e "$home/pi/claude-plugins-backup"
go check
assert "B: check agrees (exit 0)" test "$rc" -eq 0
refute "B: check finds no ERROR" grep -q '=ERROR' <<<"$out"
settled="$(snapshot "$home" | grep -v receipt)"
go sync
assert "C: a second sync fixes nothing" grep -qx 'FIXED_COUNT=0' <<<"$out"
assert "C: a second sync changes no file" test "$settled" = "$(snapshot "$home" | grep -v receipt)"
assert "D: pi settings keep the user's keys and extensions" \
  jq -e '.theme == "dark" and (.extensions | index("!/mine/*.old.ts") != null and index("/mine/ext.ts") != null)' "$home/pi/settings.json"
for file in pi/agents/mine.md agy/agents/mine/agent.md oc/agents/mine.md; do
  assert "D: $file is untouched" grep -qx 'my agent' "$home/$file"
done
assert "D: the user's agy hook stays" jq -e 'has("my-hook") and has("claude-safety-hooks")' "$home/agy/hooks.json"
assert "D: the user's agy skills path stays" jq -e 'any(.entries[]; .path == "/mine/skills")' "$home/agy/skills.json"
assert "D: opencode keeps model, plugin and permission" \
  jq -e '.model == "me/mine" and .plugin[0] == "my-plugin" and .permission == {"bash":"ask","skill":"deny"}' "$home/oc/opencode.json"

echo "=== TEST E/F: outdated installs and custom models ==="
cp -R "$tmp/b" "$tmp/e"
use e
go check agy
assert "E: a hook registration for another directory is outdated" is AGY_SAFETY_HOOKS ERROR
go sync agy
python3 - "$home" <<'PY'
import json, re, sys
from pathlib import Path

home = Path(sys.argv[1])
for path in (home / "pi/agents").glob("*.md"):
    path.write_text(re.sub(r"(?m)^model: opus$", "model: local/big", path.read_text(), count=1))
debug = home / "pi/agents/debug.md"
debug.write_text(debug.read_text() + "\nold text\n")
(home / "agy/agents/debug/agent.md").write_text("# Debug Agent\n\nold text\n")
(home / "oc/agents/debug.md").write_text("# Debug Agent\n\nold text\n")
(home / "pi/agents/ci.md").unlink()
next((home / "pi/extensions/plugin-hooks/hook-scripts").rglob("bash-safety.sh")).write_text("old\n")
(home / "pi/extensions/plugin-hooks/retired.sh").write_text("old\n")
next((home / "agy/hook-scripts").rglob("bash-safety.sh")).unlink()
skills = home / "agy/skills.json"
data = json.loads(skills.read_text())
data["entries"] = [e for e in data["entries"] if "git-plugin" not in e["path"]]
skills.write_text(json.dumps(data))
PY
go check
assert "E: exit 1" test "$rc" -eq 1
assert "E: pi subagents: 1 missing, 1 outdated" grep -q '^PI_SUBAGENTS=ERROR (1 missing, 1 outdated (ci.md, debug.md))' <<<"$out"
assert "E: pi hooks name the outdated script" grep -q '^PI_SAFETY_HOOKS=ERROR (1 outdated, 1 retired (bash-safety.sh, retired.sh))' <<<"$out"
assert "E: agy hooks name the missing script" grep -q '^AGY_SAFETY_HOOKS=ERROR (1 missing (bash-safety.sh))' <<<"$out"
assert "E: agy subagents name the agent" grep -q '^AGY_SUBAGENTS=ERROR (1 outdated (debug))' <<<"$out"
assert "E: agy skills name the unregistered plugin" grep -q '^AGY_SKILLS=ERROR (1 of [0-9]* plugins not registered (git-plugin))' <<<"$out"
assert "E: opencode agent is outdated" grep -q '^OPENCODE_AGENTS_HOOKS=ERROR (1 outdated (debug.md))' <<<"$out"
go sync
assert "E: sync repairs it" test "$rc" -eq 0
refute "E: the hook file this repo no longer ships is gone" test -e "$home/pi/extensions/plugin-hooks/retired.sh"
assert "F: the custom model survives the update" grep -qx 'model: local/big' "$home/pi/agents/debug.md"
refute "F: the outdated body is replaced" grep -q 'old text' "$home/pi/agents/debug.md"
assert "F: a new agent takes the model its tier uses here" grep -qx 'model: local/big' "$home/pi/agents/ci.md"
assert "F: another tier keeps its own model" grep -qx 'model: haiku' "$home/pi/agents/lean-reader.md"
sed -i.bak '/^model:/d' "$home/pi/agents/debug.md" && rm "$home/pi/agents/debug.md.bak"
go check pi
assert "F: a dropped model line (inherit) counts as current" is PI_SUBAGENTS OK

echo "=== TEST G: foreign plugin-hooks directory ==="
use g
mkdir -p "$home/pi/extensions/plugin-hooks"
echo "// somebody else" >"$home/pi/extensions/plugin-hooks/index.ts"
go sync pi
assert "G: exit 1" test "$rc" -eq 1
assert "G: reported as not ours" grep -q '^PI_SAFETY_HOOKS=ERROR (.*not installed by this repo' <<<"$out"
assert "G: left alone" grep -qx '// somebody else' "$home/pi/extensions/plugin-hooks/index.ts"

echo "=== TEST H: plugin scope ==="
use h
echo '{"plugins":["git-plugin"]}' >"$home/pi/skill-discovery.json"
echo 'plugins=git-plugin' >"$home/agy/.claude-plugins-antigravity-receipt"
jq -n --arg ext "$repo_root/adapters/opencode/index.ts" '{plugin: [[$ext, {k: 5, plugins: ["git-plugin"]}]]}' >"$home/oc/opencode.json"
go sync
assert "H: exit 0" test "$rc" -eq 0
assert "H: the scope is reported for all three" test "$(grep -c 'SKILL_SCOPE=INFO (1 plugin(s): git-plugin)' <<<"$out")" -eq 3
assert "H: agy registers only git-plugin" jq -e '[.entries[].path | split("/")[-2]] == ["git-plugin"]' "$home/agy/skills.json"
assert "H: pi installs only its agents" test "$(find "$home/pi/agents" -name '*.md' | wc -l)" -eq 1
assert "H: opencode keeps the adapter's plugins option" jq -e '.plugin[0][1].plugins == ["git-plugin"]' "$home/oc/opencode.json"
assert "H: the receipt still says git-plugin" grep -qx 'plugins=git-plugin' "$home/agy/.claude-plugins-antigravity-receipt"

echo "=== TEST I: unparseable configs ==="
use i
printf '{ "packages": [ ' | tee "$home/pi/settings.json" "$home/agy/skills.json" "$home/agy/hooks.json" "$home/oc/opencode.json" >/dev/null
before="$(cksum <"$home/pi/settings.json")"
go sync
assert "I: exit 1" test "$rc" -eq 1
assert "I: the error names the file" grep -q "settings.json is not valid JSON" <<<"$out"
for file in pi/settings.json agy/skills.json agy/hooks.json oc/opencode.json; do
  assert "I: $file is byte-identical" test "$before" = "$(cksum <"$home/$file")"
done

echo "=== TEST J: harness not installed ==="
use j
bare="$tmp/bare"
mkdir -p "$bare"
for tool in python3 git bash; do ln -s "$(command -v "$tool")" "$bare/$tool"; done
rc=0
out="$(PATH="$bare:/usr/bin:/bin" python3 "$harness" check --offline)" || rc=$?
assert "J: with none installed the rest is skipped, exit 0" test "$rc" -eq 0
assert "J: agy is SKIP" is AGY_COMMAND SKIP
rc=0
out="$(PATH="$bare:/usr/bin:/bin" python3 "$harness" check agy --offline)" || rc=$?
assert "J: a named one is an ERROR" is AGY_COMMAND ERROR
assert "J: and exits 1" test "$rc" -eq 1
rc=0
python3 "$harness" check nope >/dev/null 2>&1 || rc=$?
assert "J: an unknown name exits 2" test "$rc" -eq 2

echo "=== TEST K: linked worktree ==="
mini="$tmp/mini"
mkdir -p "$mini/scripts/lib"
cp "$harness" "$mini/scripts/"
cp "$repo_root/scripts/lib/termstyle.py" "$mini/scripts/lib/"
git -C "$mini" init -q
git -C "$mini" add -- scripts
git -C "$mini" -c user.name=t -c user.email=t@example.invalid -c commit.gpgsign=false -c core.hooksPath=/dev/null commit -qm init
git -C "$mini" -c core.hooksPath=/dev/null worktree add -q "$tmp/linked" 2>/dev/null
use k
rc=0
HARNESS_ALLOW_WORKTREE='' python3 "$tmp/linked/scripts/harness.py" register pi >"$tmp/k.out" 2>&1 || rc=$?
assert "K: a write from a worktree exits 1" test "$rc" -eq 1
assert "K: and names the main checkout" grep -q "run it from $mini" "$tmp/k.out"
refute "K: and writes nothing" test -e "$home/pi/settings.json"
rc=0
HARNESS_ALLOW_WORKTREE='' python3 "$mini/scripts/harness.py" register pi >/dev/null 2>&1 || rc=$?
assert "K: control: the main checkout may write" test "$rc" -eq 0
assert "K: check from the worktree compares with the main checkout" \
  grep -q '^PI_SKILL_ADAPTER=OK' <(HARNESS_ALLOW_WORKTREE='' python3 "$tmp/linked/scripts/harness.py" check pi --offline 2>/dev/null)

echo "=== TEST L/M: fixes that fail, versions ==="
cat >"$stubs/mise" <<'SH'
#!/usr/bin/env bash
state="$MISE_STUB_STATE"
case "$1" in
  which) echo pi ;;
  outdated) if [ -e "$state/offline" ]; then echo '{}'; echo "mise WARN Could not check 1 tool for updates" >&2; elif [ -e "$state/upgraded" ]; then echo '{}'; else echo '{"pi":{"latest":"9.9.9"}}'; fi ;;
  upgrade) [ -e "$state/broken" ] || touch "$state/upgraded" ;;
esac
SH
chmod +x "$stubs/mise"
export MISE_STUB_STATE="$tmp/mise-state"
mkdir -p "$MISE_STUB_STATE"
cat >"$tmp/unit.py" <<'PY'
import sys
from pathlib import Path

sys.path.insert(0, sys.argv[1])
import harness as h

session = h.Session("sync", False, Path(sys.argv[2]))
version = h.Check("pi", "version", lambda: session.version("pi"), lambda: session.fix_version("pi"))
state = Path(sys.argv[2]) / "mise-state"

print("outdated", h.perform(version, "check").level)
(state / "broken").touch()
result = h.perform(version, "sync")
print("not-taken", result.level, "still, after the fix ran" in result.detail)
(state / "broken").unlink()
print("upgraded", h.perform(version, "sync").level)
print("current", h.perform(version, "sync").level)
(state / "offline").touch()
print("mise-offline", h.perform(version, "sync").level)


def boom():
    raise h.HarnessError("no network")


failed = h.perform(h.Check("x", "y", lambda: h.Result("error", "bad"), boom), "sync")
print("fix-raised", failed.level, "no network" in failed.detail)

h.npm_latest = lambda name: {"free": "2.10.0", "@s/new": "1.0.0"}.get(name)
modules = session.pi_home / "npm/node_modules"
for name, installed in {"free": "2.9.0", "pinned": "1.0.0", "@s/new": "1.0.1"}.items():
    (modules / name).mkdir(parents=True)
    h.write_json(modules / name / "package.json", {"version": installed})
h.write_json(session.pi_settings, {"packages": ["npm:free", "npm:pinned@1.0.0", {"source": "npm:@s/new"}, "git:x"]})
print("prerelease", h.version_key("1.0.0-beta.1") < h.version_key("1.0.0") < h.version_key("1.0.1"))
print("packages", session.pi_packages().detail)
for source in ("git:github.com/tintinweb/pi-subagents@v0.19.0", "/src/pi-subagents/", "npm:@tintinweb/pi-subagents@1"):
    h.write_json(session.pi_settings, {"packages": [source]})
    print("source", session.pi_has_package("@tintinweb/pi-subagents"))
for source in ("npm:@tintinweb/pi-subagents-extras", "git:github.com/me/pi-subagents-fork@v1"):
    h.write_json(session.pi_settings, {"packages": [source]})
    print("near-miss", session.pi_has_package("@tintinweb/pi-subagents"))
PY
use m
unit="$(python3 "$tmp/unit.py" "$repo_root/scripts" "$tmp" 2>&1)"
assert "M: an outdated CLI is WARN" grep -qx 'outdated warn' <<<"$unit"
assert "L: an upgrade that changes nothing stays WARN" grep -qx 'not-taken warn True' <<<"$unit"
assert "M: sync upgrades it" grep -qx 'upgraded fixed' <<<"$unit"
assert "M: then it is current" grep -qx 'current ok' <<<"$unit"
assert "L: a fix that raises stays ERROR with the cause" grep -qx 'fix-raised error True' <<<"$unit"
assert "M: only the unpinned, older package is outdated" grep -qx 'packages outdated: free 2.9.0 → 2.10.0; not compared: git:x' <<<"$unit"
assert "M: a pre-release is older than its release" grep -qx 'prerelease True' <<<"$unit"
assert "M: mise that could not look is not 'up to date'" grep -qx 'mise-offline info' <<<"$unit"
assert "M: git, path and pinned npm sources count" test "$(grep -cx 'source True' <<<"$unit")" -eq 3
assert "M: near-miss names do not count" test "$(grep -cx 'near-miss False' <<<"$unit")" -eq 2
rm "$stubs/mise"

echo "=== TEST N: register and unregister ==="
use n
reg() { python3 "$harness" "$@"; }
jq -n --arg dead "$tmp/gone/adapters/pi/index.ts" '{keep: 1, extensions: ["/mine.ts", $dead]}' >"$home/pi/settings.json"
chmod 640 "$home/pi/settings.json"
reg register pi >/dev/null
# shellcheck disable=SC2016  # $ext is a jq variable
assert "N: pi: added, and the dead path dropped" \
  jq -e --arg ext "$repo_root/adapters/pi/index.ts" '.keep == 1 and .extensions == ["/mine.ts", $ext]' "$home/pi/settings.json"
assert "N: the file mode is kept" test -n "$(find "$home/pi/settings.json" -perm 640)"
assert "N: a repeat says so" grep -q 'already registered' <(reg register pi)
reg unregister pi >/dev/null
assert "N: pi: removed, the rest kept" jq -e '. == {keep: 1, extensions: ["/mine.ts"]}' "$home/pi/settings.json"
echo '{"plugin":["mine"],"permission":{"bash":"ask"}}' >"$home/oc/opencode.json"
reg register opencode >/dev/null
assert "N: opencode: entry and deny land together" jq -e '(.plugin | length == 2) and .permission.skill == "deny"' "$home/oc/opencode.json"
reg unregister opencode >/dev/null
assert "N: opencode: both are removed" jq -e '. == {plugin: ["mine"], permission: {bash: "ask"}}' "$home/oc/opencode.json"
jq -n --arg ext "$repo_root/adapters/opencode/index.ts" '{plugin: [[$ext, {}]], permission: {skill: {"mine-*": "allow"}}}' >"$home/oc/opencode.json"
reg unregister opencode >/dev/null
assert "N: opencode: unregister keeps the user's skill rules" jq -e '.permission.skill == {"mine-*": "allow"}' "$home/oc/opencode.json"
echo '{"permission":"ask"}' >"$home/oc/opencode.json"
refute "N: a string permission is refused" reg register opencode
assert "N: and left as it was" grep -qx '{"permission":"ask"}' "$home/oc/opencode.json"

echo "=== TEST P: recipes ==="
for recipe in 'harness-sync \*harnesses:' 'harness-check \*harnesses:' 'pi-adapter-check \*args:' 'agy-check \*args:' 'oc-adapter-check \*args:'; do
  assert "P: $recipe runs harness.py" grep -q '{{harness}}' <(grep -A 1 "^$recipe" "$justfile")
done
if command -v just >/dev/null 2>&1; then
  use b
  just --justfile "$justfile" agy-check --offline >"$tmp/just.out" 2>&1
  assert "P: agy-check passes its config dir and flags on" grep -q '^AGY_SUBAGENTS=OK' "$tmp/just.out"
  printf "mod plugins '%s'\n" "$repo_root" >"$tmp/parent.just"
  just --justfile "$tmp/parent.just" plugins::agy-check --offline >"$tmp/just.out" 2>&1
  assert "P: it also works as a module of a parent justfile" grep -q '^AGY_SUBAGENTS=OK' "$tmp/just.out"
fi

echo "=== TEST Q/R: files that are not ours, or no longer shipped ==="
cp -R "$tmp/b" "$tmp/q"
use q
own=$'---\nname: debug\ndescription: my very own\n---\n# Mine\n'
for file in pi/agents/debug.md agy/agents/debug/agent.md oc/agents/debug.md; do printf '%s' "$own" >"$home/$file"; done
printf '# Review Agent\n\nfrom before the record\n' >"$home/pi/agents/review.md"
python3 - "$home" <<'PY'
import hashlib, json, sys
from pathlib import Path

home = Path(sys.argv[1])
for folder, area, names in (("pi", "agents", ("retired.md", "edited.md")), ("agy", "agents", ("retired/agent.md",))):
    path = home / folder / ".claude-plugins-files.json"
    record = json.loads(path.read_text())
    for name in names:
        file = home / folder / "agents" / name
        file.parent.mkdir(exist_ok=True)
        file.write_text("shipped once\n")
        record[area][name] = hashlib.sha256(file.read_bytes()).hexdigest()
    path.write_text(json.dumps(record))
(home / "pi/agents/edited.md").write_text("shipped once, then edited\n")
(home / "oc/plugins/gone-plugin-hooks.js").write_text("// Generated by scripts/generate-opencode-hook-plugins.py\n")
(home / "oc/plugins/my-plugin-hooks.js").write_text("// mine\n")
PY
go sync
for file in pi/agents/debug.md agy/agents/debug/agent.md oc/agents/debug.md; do
  assert "Q: the user's own $file is left alone" test "$(printf '%s' "$own")" = "$(cat "$home/$file")"
done
assert "Q: and named in the row" grep -q '^PI_SUBAGENTS=.*FIXED' <<<"$out"
assert "Q: an unrecorded copy is backed up" grep -q 'before the record' "$home/pi/claude-plugins-backup/agents/review.md"
go check
assert "Q: the kept file is not an error" grep -q '^PI_SUBAGENTS=OK (.*left alone: debug.md)' <<<"$out"
refute "R: a retired pi agent is removed" test -e "$home/pi/agents/retired.md"
refute "R: a retired agy agent is removed with its directory" test -e "$home/agy/agents/retired"
assert "R: a retired agent the user edited stays" test -e "$home/pi/agents/edited.md"
refute "R: a hook plugin no longer shipped is removed" test -e "$home/oc/plugins/gone-plugin-hooks.js"
assert "R: a hook plugin of the user's stays" test -e "$home/oc/plugins/my-plugin-hooks.js"

echo "=== TEST S: switched off by the user ==="
cp -R "$tmp/b" "$tmp/s"
use s
adapter="$repo_root/adapters/pi/index.ts"
jq --arg off "-$adapter" --arg hooks "-$home/pi/extensions/plugin-hooks/index.ts" \
  '.extensions = [$off, $hooks, "-builtin:mcp"] | .packages = ["npm:@tintinweb/pi-subagents"]' "$home/pi/settings.json" >"$home/new" && mv "$home/new" "$home/pi/settings.json"
go sync agy
jq '."claude-safety-hooks".enabled = false' "$home/agy/hooks.json" >"$home/new" && mv "$home/new" "$home/agy/hooks.json"
jq '.permission.skill = {"mine-*": "allow"}' "$home/oc/opencode.json" >"$home/new" && mv "$home/new" "$home/oc/opencode.json"
before="$(cksum <"$home/pi/settings.json"; cksum <"$home/agy/hooks.json"; cksum <"$home/oc/opencode.json")"
go sync
assert "S: exit 0: these are choices, not faults" test "$rc" -eq 0
assert "S: pi's adapter is reported as switched off" grep -q '^PI_SKILL_ADAPTER=INFO (switched off' <<<"$out"
assert "S: so is its MCP client" grep -q '^PI_MCP_CLIENT=INFO (switched off' <<<"$out"
assert "S: switched-off safety hooks are a WARN in pi" grep -q '^PI_SAFETY_HOOKS=WARN (switched off' <<<"$out"
assert "S: and in agy" grep -q '^AGY_SAFETY_HOOKS=WARN (switched off' <<<"$out"
assert "S: own permission.skill rules are a WARN" is OPENCODE_SKILL_ADAPTER WARN
assert "S: no config file changed" \
  test "$before" = "$(cksum <"$home/pi/settings.json"; cksum <"$home/agy/hooks.json"; cksum <"$home/oc/opencode.json")"
bash "$repo_root/scripts/install-antigravity.sh" "$home/agy" --hooks-only >/dev/null
assert "S: a reinstall keeps enabled: false" jq -e '."claude-safety-hooks".enabled == false' "$home/agy/hooks.json"

echo "=== TEST T: scopes that cannot be honoured ==="
use t
echo '{"packages":["npm:@tintinweb/pi-subagents"]}' >"$home/pi/settings.json"
for bad in '{"plugins":["git-plugin",]}' '{"plugins":"git-plugin"}' '{"plugins":["git-plugin",3]}' '{"plugins":["gone-plugin"]}'; do
  printf '%s' "$bad" >"$home/pi/skill-discovery.json"
  go sync pi
  assert "T: $bad is an ERROR" is PI_SKILL_SCOPE ERROR
  refute "T: $bad installs no agents" test -e "$home/pi/agents"
  refute "T: $bad installs no hooks" test -e "$home/pi/extensions/plugin-hooks"
done
echo '{"plugins":["git-plugin","gone-plugin"]}' >"$home/pi/skill-discovery.json"
go sync pi
assert "T: a deleted plugin in the scope is a WARN naming it" grep -q '^PI_SKILL_SCOPE=WARN (.*gone-plugin' <<<"$out"
assert "T: the rest of the scope is still installed" is PI_SAFETY_HOOKS FIXED
assert "T: and nothing else" test "$(find "$home/pi/agents" -name '*.md' | wc -l)" -eq 1
echo '{"plugins":["macos-plugin"]}' >"$home/pi/skill-discovery.json"
go sync pi
refute "T: a scope without hooks removes ours" test -e "$home/pi/extensions/plugin-hooks"
refute "T: and the agents it installed" test -e "$home/pi/agents/git-ops.md"

echo "=== TEST U: agy scope and a moved checkout ==="
use u
configure="$repo_root/scripts/configure-antigravity.sh"
bash "$configure" "$home/agy" --plugin git-plugin >/dev/null
go sync agy
assert "U: a skills-only scoped setup is not widened" jq -e '[.entries[].path | split("/")[-2]] == ["git-plugin"]' "$home/agy/skills.json"
sed -i.bak 's/^plugins=.*/plugins=kubernetes-plugin/' "$home/agy/.claude-plugins-antigravity-receipt"
go sync agy
assert "U: a changed scope converges (exit 0)" test "$rc" -eq 0
assert "U: to exactly its hooks" jq -e '[.hooks[].plugin] | unique == ["kubernetes-plugin"]' "$home/agy/hooks_manifest.json"
jq '.repo_root = "/gone/checkout"' "$home/agy/hooks_manifest.json" >"$home/new" && mv "$home/new" "$home/agy/hooks_manifest.json"
jq '.entries += [{path: "/gone/checkout/git-plugin/skills"}]' "$home/agy/skills.json" >"$home/new" && mv "$home/new" "$home/agy/skills.json"
go check agy
assert "U: hooks that point at a gone checkout are an ERROR" is AGY_SAFETY_HOOKS ERROR
assert "U: so is a skills path of one" is AGY_SKILLS ERROR
go sync agy
assert "U: sync repairs both" test "$rc" -eq 0
bash "$configure" "$home/agy" --remove >/dev/null
go sync agy
assert "U: a removed setup stays removed" is AGY_SETUP SKIP
assert "U: with no skills registered" jq -e '.entries == []' "$home/agy/skills.json"

echo "=== TEST V: OpenCode configs ==="
use v
go sync opencode
assert "V: no config: only the adapter and the deny are written" jq -e 'keys == ["permission", "plugin"]' "$home/oc/opencode.json"
refute "V: and no orchestrator agent" test -e "$home/oc/agents/orchestrator.md"
use v2
jq -n '{plugin: [["/gone/adapters/opencode/index.ts", {k: 12, pins: ["a"], plugins: ["git-plugin"]}]]}' >"$home/oc/opencode.json"
go sync opencode
assert "V: a moved checkout keeps k, pins and plugins" \
  jq -e '.plugin | length == 1 and .[0][1] == {k: 12, pins: ["a"], plugins: ["git-plugin"]}' "$home/oc/opencode.json"
assert "V: and its scope" test "$(find "$home/oc/agents" -name '*.md' | wc -l)" -eq 1
use v3
printf '{\n  // mine\n  "model": "me/x", "url": "http://a//b",\n}\n' >"$home/oc/opencode.jsonc"
before="$(cksum <"$home/oc/opencode.jsonc")"
go sync opencode
assert "V: a .jsonc is not rewritten" test "$before" = "$(cksum <"$home/oc/opencode.jsonc")"
refute "V: nor shadowed by a new opencode.json" test -e "$home/oc/opencode.json"
assert "V: the row says why" grep -q '^OPENCODE_SKILL_ADAPTER=ERROR (.*has comments' <<<"$out"
use v4
rc=0
out="$(OC_STUB_VERSION=2.1.4 python3 "$harness" sync opencode --offline)" || rc=$?
assert "V: OpenCode 2 is a WARN" is OPENCODE_PLUGIN_API WARN
assert "V: and gets nothing installed" test -z "$(ls -A "$home/oc")"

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
