#!/usr/bin/env bash
# Regression test for scripts/configure-antigravity.sh.
#
# Antigravity CLI discovers skills natively via ~/.gemini/config/skills.json
# (global) or <workspace>/.agents/skills.json (project).
#
# Guards:
#   A. configure-antigravity.sh creates skills.json with this repo's skill paths
#   B. running configure-antigravity.sh twice is idempotent (zero duplicates added)
#   C. user-authored entries in skills.json are preserved during configure
#   D. running with --remove cleanly removes only this repo's entries and preserves
#      user-authored entries
#   E. both argument orders (target then --remove, or --remove then target) work
#   F. an unparseable or wrongly-shaped skills.json is left byte-identical and the
#      run exits non-zero (it may hold the user's own registrations)
#   G. install-antigravity.sh leaves an unparseable hooks.json byte-identical,
#      keeps the user's other hook keys, and rejects --agents-only --hooks-only
#   H. --plugin limits configure to that plugin's skills dir; --remove --plugin
#      removes only that one; an unknown plugin exits 2 and writes nothing
#   I. install --plugin installs only the named plugins' safety hooks: none for
#      a plugin that ships none (macos-plugin), git-plugin's alone for git-plugin
#   L. configure drops entries for this checkout's plugins that no longer exist
#   N. --skill registers and removes one skill directory, without widening the
#      scope `just harness-sync` refreshes
#   M. install records the plugin scope in its receipt, for `just harness-sync`
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "$script_dir/../.." && pwd)"
configure="$repo_root/scripts/configure-antigravity.sh"
install="$repo_root/scripts/install-antigravity.sh"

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

fixture="$(mktemp -d)"
if [ -z "$fixture" ] || [ ! -d "$fixture" ]; then echo "mktemp failed" >&2; exit 1; fi
trap 'rm -rf "$fixture"' EXIT
# Canonicalise: the installer `.resolve()`s its target, so on macOS (mktemp
# returns /var/folders/…, a symlink to /private/var/folders/…) hooks.json names
# the physical runner path and the grep built from the unresolved root never
# matched (#2949).
fixture="$(cd -P -- "$fixture" && pwd -P)" || { echo "cannot resolve $fixture" >&2; exit 1; }

echo "=== TEST A: fresh configure ==="
target_a="$fixture/target_a"
bash "$configure" "$target_a" >/dev/null

assert "target_a/skills.json was created" \
  "$([ -f "$target_a/skills.json" ] && echo true || echo false)"

assert "skills.json contains entries for marketplace skills" \
  "$(python3 - "$target_a/skills.json" "$repo_root" <<'PY'
import json, sys
data = json.load(open(sys.argv[1]))
repo = sys.argv[2]
entries = data.get("entries", [])
repo_entries = [e for e in entries if isinstance(e, dict) and repo in e.get("path", "")]
print("true" if len(repo_entries) >= 40 else "false")
PY
)"

echo "=== TEST B: idempotent second run ==="
out_b="$(bash "$configure" "$target_a" 2>&1)"
assert "second run adds 0 entries" \
  "$(case "$out_b" in *"ADDED_ENTRIES=0"*) echo true ;; *) echo false ;; esac)"

echo "=== TEST C: user entry preservation ==="
target_c="$fixture/target_c"
mkdir -p "$target_c"
cat > "$target_c/skills.json" <<'JSON'
{
  "entries": [
    {"path": "/Users/user/custom/my-skills"},
    {"path": "/opt/internal/tools/skills"}
  ]
}
JSON

bash "$configure" "$target_c" >/dev/null

assert "user entries preserved after configure" \
  "$(python3 - "$target_c/skills.json" <<'PY'
import json, sys
data = json.load(open(sys.argv[1]))
paths = [e.get("path") for e in data.get("entries", []) if isinstance(e, dict)]
print("true" if "/Users/user/custom/my-skills" in paths and "/opt/internal/tools/skills" in paths else "false")
PY
)"

echo "=== TEST D: --remove unconfigures cleanly ==="
bash "$configure" "$target_c" --remove >/dev/null

assert "user entries preserved after --remove" \
  "$(python3 - "$target_c/skills.json" "$repo_root" <<'PY'
import json, sys
data = json.load(open(sys.argv[1]))
repo = sys.argv[2]
entries = data.get("entries", [])
paths = [e.get("path") for e in entries if isinstance(e, dict)]
has_user = "/Users/user/custom/my-skills" in paths and "/opt/internal/tools/skills" in paths
has_repo = any(repo in (p or "") for p in paths)
print("true" if has_user and not has_repo else "false")
PY
)"

echo "=== TEST E: argument ordering (--remove before target) ==="
target_e="$fixture/target_e"
bash "$configure" "$target_e" >/dev/null
bash "$configure" --remove "$target_e" >/dev/null

assert "--remove before target removes all repo entries" \
  "$(python3 - "$target_e/skills.json" "$repo_root" <<'PY'
import json, sys
data = json.load(open(sys.argv[1]))
repo = sys.argv[2]
entries = data.get("entries", [])
repo_entries = [e for e in entries if isinstance(e, dict) and repo in e.get("path", "")]
print("true" if len(repo_entries) == 0 else "false")
PY
)"

echo "=== TEST F: unreadable skills.json is never rewritten ==="
for bad in '{"entries":[{"path":"/x"},]}' '[1, 2]' '{"entries":{"path":"/x"}}'; do
  target_f="$fixture/target_f"
  rm -rf "$target_f" && mkdir -p "$target_f"
  printf '%s' "$bad" > "$target_f/skills.json"
  cp "$target_f/skills.json" "$fixture/skills.before"
  bash "$configure" "$target_f" >/dev/null 2>&1 && rc_f=0 || rc_f=$?
  assert "configure exits non-zero on skills.json '$bad'" \
    "$([ "$rc_f" -ne 0 ] && echo true || echo false)"
  assert "skills.json '$bad' is left byte-identical" \
    "$(cmp -s "$target_f/skills.json" "$fixture/skills.before" && echo true || echo false)"
done

echo "=== TEST G: install never clobbers hooks.json ==="
target_g="$fixture/target_g"
mkdir -p "$target_g"
printf '%s' '{"mine": {"PreToolUse": []},' > "$target_g/hooks.json"
cp "$target_g/hooks.json" "$fixture/hooks.before"
bash "$install" "$target_g" --hooks-only >/dev/null 2>&1 && rc_g=0 || rc_g=$?
assert "install exits non-zero on an unparseable hooks.json" \
  "$([ "$rc_g" -ne 0 ] && echo true || echo false)"
assert "unparseable hooks.json is left byte-identical" \
  "$(cmp -s "$target_g/hooks.json" "$fixture/hooks.before" && echo true || echo false)"

printf '%s' '{"mine": {"PreToolUse": []}}' > "$target_g/hooks.json"
bash "$install" "$target_g" --hooks-only >/dev/null
assert "install keeps the user's hook keys and adds claude-safety-hooks" \
  "$(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print("true" if set(d) == {"mine", "claude-safety-hooks"} and d["mine"] == {"PreToolUse": []} else "false")' "$target_g/hooks.json")"
assert "installed hooks.json addresses the installed runner" \
  "$(grep -q "$target_g/run-agy-hook.py" "$target_g/hooks.json" && echo true || echo false)"

bash "$install" "$target_g" --agents-only --hooks-only >/dev/null 2>&1 && rc_x=0 || rc_x=$?
assert "--agents-only --hooks-only together is rejected" \
  "$([ "$rc_x" -eq 2 ] && echo true || echo false)"

echo "=== TEST H: --plugin filter ==="
target_h="$fixture/target_h"
bash "$configure" "$target_h" --plugin macos-plugin --plugin git-plugin >/dev/null
assert "--plugin registers exactly the named plugins' skills dirs" \
  "$(python3 - "$target_h/skills.json" "$repo_root" <<'PY'
import json, sys
paths = sorted(e["path"] for e in json.load(open(sys.argv[1]))["entries"])
repo = sys.argv[2]
want = sorted(f"{repo}/plugins/{p}/skills" for p in ("git-plugin", "macos-plugin"))
print("true" if paths == want else "false")
PY
)"
bash "$configure" "$target_h" --remove --plugin macos-plugin >/dev/null
assert "--remove --plugin removes only that plugin's entry" \
  "$(python3 -c 'import json,sys; p=[e["path"] for e in json.load(open(sys.argv[1]))["entries"]]; print("true" if p == [sys.argv[2] + "/plugins/git-plugin/skills"] else "false")' "$target_h/skills.json" "$repo_root")"
target_h2="$fixture/target_h2"
bash "$configure" "$target_h2" --plugin no-such-plugin >/dev/null 2>&1 && rc_h=0 || rc_h=$?
assert "unknown --plugin exits 2" "$([ "$rc_h" -eq 2 ] && echo true || echo false)"
assert "unknown --plugin writes no skills.json" "$([ ! -e "$target_h2/skills.json" ] && echo true || echo false)"

echo "=== TEST I: install --plugin ==="
target_i="$fixture/target_i"
bash "$install" "$target_i" --plugin macos-plugin >/dev/null 2>&1 && rc_i=0 || rc_i=$?
assert "install --plugin macos-plugin (no agents) exits 0" "$([ "$rc_i" -eq 0 ] && echo true || echo false)"
assert "install --plugin for a plugin with no safety hooks installs no hooks.json" \
  "$([ ! -e "$target_i/hooks.json" ] && echo true || echo false)"
target_i2="$fixture/target_i2"
bash "$install" "$target_i2" --plugin git-plugin --hooks-only >/dev/null
assert "install --plugin git-plugin installs hooks.json" \
  "$([ -f "$target_i2/hooks.json" ] && echo true || echo false)"
assert "install --plugin git-plugin installs only git-plugin's hook scripts" \
  "$(python3 -c 'import json,sys; p={h["plugin"] for h in json.load(open(sys.argv[1]))["hooks"]}; print("true" if p == {"git-plugin"} else "false")' "$target_i2/hooks_manifest.json")"

echo "=== TEST J: scoped installs accumulate hooks; unscoped replaces ==="
target_j="$fixture/target_j"
bash "$install" "$target_j" --plugin git-plugin --hooks-only >/dev/null
bash "$install" "$target_j" --plugin kubernetes-plugin --hooks-only >/dev/null
manifest_plugins() {
  python3 -c 'import json,sys; print(",".join(sorted({h["plugin"] for h in json.load(open(sys.argv[1]))["hooks"]})))' "$1"
}
assert "a second scoped install keeps the first plugin's hooks active (got $(manifest_plugins "$target_j/hooks_manifest.json"))" \
  "$([ "$(manifest_plugins "$target_j/hooks_manifest.json")" = "git-plugin,kubernetes-plugin" ] && echo true || echo false)"
bash "$install" "$target_j" --plugin git-plugin --hooks-only >/dev/null
assert "re-installing a plugin replaces its entries rather than duplicating them" \
  "$(python3 -c 'import json,sys; h=json.load(open(sys.argv[1]))["hooks"]; k=[(x["plugin"],x["script"]) for x in h]; print("true" if len(k)==len(set(k)) else "false")' "$target_j/hooks_manifest.json")"
bash "$install" "$target_j" --hooks-only >/dev/null
all_hook_plugins="$(manifest_plugins "$target_j/hooks_manifest.json")"
assert "an unscoped install writes every plugin's hooks (got $all_hook_plugins)" \
  "$(case "$all_hook_plugins" in *git-plugin*hooks-plugin*kubernetes-plugin*) echo true ;; *) echo false ;; esac)"

echo "=== TEST K: stray arguments are refused, not ignored ==="
for script in "$configure" "$install" "$repo_root/scripts/export-antigravity.sh"; do
  bash "$script" "$fixture/target_k" git-plugin >/dev/null 2>"$fixture/k.err" && rc_k=0 || rc_k=$?
  assert "$(basename "$script") exits 2 on a second positional argument" \
    "$([ "$rc_k" -eq 2 ] && grep -q 'unexpected argument: git-plugin' "$fixture/k.err" && echo true || echo false)"
done
python3 "$repo_root/scripts/generate-antigravity-hooks.py" "$repo_root" "$fixture/target_k2" --plugins git-plugin >/dev/null 2>&1 && rc_k=0 || rc_k=$?
assert "generate-antigravity-hooks.py exits 2 on an unknown flag" \
  "$([ "$rc_k" -eq 2 ] && echo true || echo false)"
assert "install-antigravity-hooks takes plugin names like its siblings" \
  "$(grep -q '^install-antigravity-hooks \*plugins:' "$repo_root/justfile" && echo true || echo false)"

echo "=== TEST L: configure drops entries for plugins that no longer exist ==="
target_l="$fixture/target_l"
mkdir -p "$target_l"
printf '{"entries":[{"path":"%s/gone-plugin/skills"},{"path":"/elsewhere/gone-plugin/skills"}]}\n' "$repo_root" >"$target_l/skills.json"
out_l="$(bash "$configure" "$target_l")"
assert "a dead path inside this checkout is pruned" \
  "$(grep -qx 'PRUNED_ENTRIES=1' <<<"$out_l" && ! grep -q "$repo_root/gone-plugin" "$target_l/skills.json" && echo true || echo false)"
assert "a dead path outside this checkout is the user's and stays" \
  "$(grep -q '/elsewhere/gone-plugin/skills' "$target_l/skills.json" && echo true || echo false)"

echo "=== TEST M: the receipt records the plugin scope ==="
receipt_scope() { sed -n 's/^skills_scope=//p' "$1/.claude-plugins-antigravity-receipt"; }
scope_is() { # scope_is <description> <expected>
  assert "$1 (got '$(receipt_scope "$target_m")')" "$([ "$(receipt_scope "$target_m")" = "$2" ] && echo true || echo false)"
}
target_m="$fixture/target_m"
bash "$configure" "$target_m" --plugin macos-plugin >/dev/null
scope_is "configure records a scope before anything is installed" "macos-plugin"
bash "$install" "$target_m" --plugin git-plugin >/dev/null
scope_is "a scoped install leaves the skills scope alone" "macos-plugin"
assert "and records its own" "$(grep -qx 'hooks_scope=git-plugin macos-plugin' "$target_m/.claude-plugins-antigravity-receipt" && echo true || echo false)"
bash "$configure" "$target_m" --all-surfaces --plugin git-plugin >/dev/null
scope_is "a scoped configure joins an earlier one" "git-plugin macos-plugin"
assert "--all-surfaces makes the others follow" "$(grep -q '^hooks_scope=' "$target_m/.claude-plugins-antigravity-receipt" && echo false || echo true)"
bash "$configure" "$target_m" --remove --plugin macos-plugin >/dev/null
scope_is "a scoped remove leaves the rest" "git-plugin"
bash "$configure" "$target_m" --remove >/dev/null
scope_is "a full remove empties it" ""
assert "the receipt's other lines are kept" \
  "$(grep -q '^agents=' "$target_m/.claude-plugins-antigravity-receipt" && echo true || echo false)"
bash "$configure" "$target_m" --plugin git-plugin >/dev/null
scope_is "a scoped setup after a full remove starts fresh" "git-plugin"
printf 'installed_at=x\nagents=1\n' >"$target_m/.claude-plugins-antigravity-receipt"
bash "$configure" "$target_m" --plugin macos-plugin >/dev/null
scope_is "an old scoped setup is read off skills.json" "git-plugin macos-plugin"
target_m="$fixture/target_m2"
bash "$configure" "$target_m" >/dev/null
printf 'installed_at=x\nagents=22\n' >"$target_m/.claude-plugins-antigravity-receipt"
bash "$configure" "$target_m" --plugin git-plugin >/dev/null
scope_is "so is an old full one" "all"
bash "$configure" "$target_m" --remove --plugin git-plugin >/dev/null
assert "removing one plugin from all names the others" \
  "$(case " $(receipt_scope "$target_m") " in *" git-plugin "*) echo false ;; *" macos-plugin "*) echo true ;; *) echo false ;; esac)"

echo "=== TEST N: --skill registers one skill directory ==="
entry_paths() { python3 -c 'import json,sys; print(" ".join(sorted(e["path"].split("/plugins/")[-1] for e in json.load(open(sys.argv[1]))["entries"])))' "$1/skills.json"; }
paths_are() { # paths_are <description> <target> <expected>
  assert "$1 (got '$(entry_paths "$2")')" "$([ "$(entry_paths "$2")" = "$3" ] && echo true || echo false)"
}
target_n="$fixture/target_n"
disk_usage="macos-plugin/skills/macos-disk-usage"
bash "$configure" "$target_n" --skill macos-plugin/macos-disk-usage >/dev/null
paths_are "--skill registers exactly that skill" "$target_n" "$disk_usage"
sync_scope() { bash -c '. "$1"; agy_scope_read "$2" "$3" "$4"' _ "$repo_root/scripts/lib/agy-scope.sh" "$1" "$repo_root" "$2"; }
for surface in skills agents hooks; do
  assert "a skill-only setup leaves an empty $surface scope, so sync adds nothing" \
    "$([ -z "$(sync_scope "$target_n" "$surface")" ] && echo true || echo false)"
done
out_n="$(bash "$configure" "$target_n" --skill macos-plugin/macos-disk-usage)"
assert "a second --skill run adds nothing" "$(grep -qx 'ADDED_ENTRIES=0' <<<"$out_n" && echo true || echo false)"
bash "$configure" "$target_n" --plugin git-plugin >/dev/null
paths_are "a plugin joins it, and the live skill is not pruned" "$target_n" "git-plugin/skills $disk_usage"
for surface in agents hooks; do
  assert "$surface follow the skills scope once a plugin is added" \
    "$([ "$(sync_scope "$target_n" "$surface")" = git-plugin ] && echo true || echo false)"
done
bash "$configure" "$target_n" --plugin macos-plugin >/dev/null
paths_are "registering the plugin replaces its skill's own entry" "$target_n" "git-plugin/skills macos-plugin/skills"
out_n="$(bash "$configure" "$target_n" --remove --skill macos-plugin/macos-disk-usage)"
assert "removing a skill of a registered plugin says it stays" \
  "$(grep -q '^STILL_COVERED=.*/macos-disk-usage ' <<<"$out_n" && echo true || echo false)"
bash "$configure" "$target_n" --remove --plugin macos-plugin >/dev/null
bash "$configure" "$target_n" --skill macos-plugin/macos-disk-usage >/dev/null
out_n="$(bash "$configure" "$target_n" --skill git-plugin/git-push)"
assert "a skill of a registered plugin is reported as covered" \
  "$(grep -q '^ALREADY_COVERED=.*/git-push$' <<<"$out_n" && echo true || echo false)"
assert "--skill leaves the recorded plugin scope alone" \
  "$([ "$(receipt_scope "$target_n")" = "git-plugin" ] && echo true || echo false)"
bash "$configure" "$target_n" --remove --skill macos-plugin/macos-disk-usage >/dev/null
paths_are "--remove --skill removes only that skill" "$target_n" "git-plugin/skills"
bash "$configure" "$target_n" --skill macos-plugin/macos-disk-usage >/dev/null
bash "$configure" "$target_n" --remove --plugin macos-plugin >/dev/null
paths_are "removing a plugin removes its single skills" "$target_n" "git-plugin/skills"
bash "$configure" "$target_n" --skill macos-plugin/macos-disk-usage >/dev/null
bash "$configure" "$target_n" --remove >/dev/null
paths_are "a full remove takes single skills too" "$target_n" ""
printf '{"entries":[{"path":"%s/plugins/macos-plugin/skills/gone-skill"},{"path":"%s/plugins/gone-plugin/skills/gone-skill"},{"path":"/no-checkout/plugins/git-plugin/skills/gone-skill"},{"path":"/elsewhere/skills/mine"}]}\n' "$repo_root" "$repo_root" >"$target_n/skills.json"
bash "$configure" "$target_n" --skill macos-plugin/macos-disk-usage >/dev/null
assert "a deleted skill is pruned and the user's own entry stays" \
  "$(! grep -q gone-skill "$target_n/skills.json" && grep -q /elsewhere/skills/mine "$target_n/skills.json" && echo true || echo false)"
for bad in macos-plugin macos-plugin/ macos-plugin/no-such-skill no-such-plugin/x macos-plugin/a/b ../x; do
  bash "$configure" "$fixture/target_n2" --skill "$bad" >/dev/null 2>&1 && rc_n=0 || rc_n=$?
  assert "--skill $bad exits 2 and writes nothing" \
    "$([ "$rc_n" -eq 2 ] && [ ! -e "$fixture/target_n2" ] && echo true || echo false)"
done
bash "$configure" "$fixture/target_n2" --all-surfaces --skill macos-plugin/macos-disk-usage >/dev/null 2>&1 && rc_n=0 || rc_n=$?
assert "--all-surfaces with --skill exits 2" "$([ "$rc_n" -eq 2 ] && echo true || echo false)"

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
