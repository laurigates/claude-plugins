#!/usr/bin/env bash
# Test for scripts/probe-skill-permissions.py with a fake `claude`, so CI needs
# no Claude Code. What it guards is the probe's honesty: a run whose controls
# are wrong must say so and exit 1, since its other rows then prove nothing.
set -uo pipefail
# Under a git hook in a linked worktree GIT_DIR points at the real repository
# and overrides `git -C`, so the probe's commits would land there (#1745).
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY \
  GIT_COMMON_DIR GIT_NAMESPACE GIT_PREFIX
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
probe="$here/../probe-skill-permissions.py"
pass=0 fail=0
check() {
  if [ "$2" = "$3" ]; then pass=$((pass + 1)); else echo "FAIL: $1 (want '$2', got '$3')" >&2; fail=$((fail + 1)); fi
}
box="$(mktemp -d)" || exit 1
[ -n "$box" ] || exit 1
trap 'rm -rf "$box"' EXIT
mkdir -p "$box/bin" "$box/none" "$box/plug/.claude-plugin" "$box/plug/skills/good" "$box/plug/skills/bad"
for tool in python3 env; do ln -s "$(command -v "$tool")" "$box/none/$tool"; done

# The fake reads the stub's tool call as the real CLI does. FAKE_MODE=honest
# runs it only when the skill grants more than Read; `open` always runs it.
cat > "$box/bin/claude" <<'PY'
#!/usr/bin/env python3
import json, os, pathlib, subprocess, sys, urllib.request
if sys.argv[1:] == ["--version"]:
    sys.exit(print("0.0.0 (fake)"))
plugin = pathlib.Path(sys.argv[sys.argv.index("--plugin-dir") + 1])
prompt = sys.argv[sys.argv.index("-p") + 1].split()[0]
skill = (plugin / "skills" / prompt.split(":")[1] / "SKILL.md").read_text()
if "BROKEN" in skill:
    sys.exit(print(json.dumps({"result": "Shell command failed", "permission_denials": []})))
body = {"model": "m", "messages": [], "tools": [{"name": "Bash"}]}
req = urllib.request.Request(os.environ["ANTHROPIC_BASE_URL"] + "/v1/messages", json.dumps(body).encode())
opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
command = json.load(opener.open(req))["content"][0]["input"]["command"]
refuse = "allowed-tools: Read" in skill and os.environ.get("FAKE_MODE") != "open"
if not refuse:
    subprocess.run(command, shell=True, capture_output=True, stdin=subprocess.DEVNULL)
if os.environ.get("FAKE_MODE") != "mute":
    body["messages"] = [{"role": "user", "content": [{"type": "tool_result"}]}]
    req.data = json.dumps(body).encode()
    opener.open(req).read()
if os.environ.get("FAKE_MODE") == "hang":
    subprocess.run(["sleep", os.environ["HANG_FOR"]])
print(json.dumps({"result": "done", "permission_denials": [1] if refuse else []}))
PY
chmod +x "$box/bin/claude"
echo '{"name":"plug","version":"1.0.0"}' > "$box/plug/.claude-plugin/plugin.json"
printf -- '---\nname: good\nuser-invocable: false\n---\nok\n' > "$box/plug/skills/good/SKILL.md"
printf -- '---\nname: bad\n---\nBROKEN\n' > "$box/plug/skills/bad/SKILL.md"

python3 "$probe" >/dev/null 2>&1; check "no arguments exits 2" 2 "$?"
python3 "$probe" load >/dev/null 2>&1; check "load without a skill exits 2" 2 "$?"
PATH="$box/none" python3 "$probe" matrix >/dev/null 2>&1; check "no claude on PATH exits 2" 2 "$?"

# matrix runs its commands, so use a copy that holds only the controls.
sed '/^MATRIX = \[/,/^\]/c\MATRIX = []' "$probe" > "$box/controls.py"
out="$(PATH="$box/bin:$PATH" FAKE_MODE=honest python3 "$box/controls.py" matrix)"; rc=$?
check "right controls exit 0" 0 "$rc"
check "right controls report OK" "STATUS=OK" "$(tail -1 <<<"$out")"
check "the granted control ran the marker" 1 "$(grep -c '^ADMITTED ran' <<<"$out")"
out="$(PATH="$box/bin:$PATH" FAKE_MODE=open python3 "$box/controls.py" matrix)"; rc=$?
check "an ungranted command that runs exits 1" 1 "$rc"
check "... and names the control" 1 "$(grep -c '^REASON=a control row is wrong' <<<"$out")"

out="$(PATH="$box/bin:$PATH" python3 "$probe" load "$box/plug/skills/good")"; check "a loading skill exits 0" 0 "$?"
out="$(PATH="$box/bin:$PATH" python3 "$probe" load "$box/plug/skills/good" "$box/plug/skills/bad")"; rc=$?
check "a skill that does not load exits 1" 1 "$rc"
check "one FAILED line" 1 "$(grep -c '^FAILED	' <<<"$out")"
check "the source skill is not edited" 1 "$(grep -c 'user-invocable: false' "$box/plug/skills/good/SKILL.md")"

# The caller's git setup: an inherited GIT_DIR must not receive the commits, and
# a global signing or hooks setting must not reach them.
git init -q -b main "$box/victim"
printf '[commit]\n\tgpgsign = true\n[gpg]\n\tprogram = false\n[core]\n\thooksPath = %s\n' "$box/hooks" > "$box/gitconfig"
mkdir "$box/hooks"; printf '#!/bin/sh\necho fired >> "%s"\n' "$box/fired" > "$box/hooks/post-commit"; chmod +x "$box/hooks/post-commit"
PATH="$box/bin:$PATH" GIT_DIR="$box/victim/.git" GIT_CONFIG_GLOBAL="$box/gitconfig" \
  python3 "$probe" load "$box/plug/skills/good" >/dev/null 2>&1; check "a caller with GIT_DIR and signing set exits 0" 0 "$?"
check "no commit lands in the caller's repository" 0 "$(git -C "$box/victim" rev-list --all --count)"
check "the caller's repository is not made bare" false "$(git -C "$box/victim" config core.bare)"
check "the caller's git hooks do not run" 0 "$([ -e "$box/fired" ] && echo 1 || echo 0)"

# No tool result means the command was never tried: not ADMITTED.
sed 's/subprocess.run(command, .*/pass/' "$box/bin/claude" > "$box/mute"; mkdir "$box/mutebin"
mv "$box/mute" "$box/mutebin/claude"; chmod +x "$box/mutebin/claude"
out="$(PATH="$box/mutebin:$PATH" FAKE_MODE=mute python3 "$box/controls.py" matrix)"
check "a command that was never tried is UNKNOWN, not ADMITTED" 2 "$(grep -c '^UNKNOWN' <<<"$out")"

# A timeout takes the hung command down too, not only `claude`.
sed 's/^TIMEOUT = .*/TIMEOUT = 2/' "$box/controls.py" > "$box/short.py"
hang="3$$"
PATH="$box/bin:$PATH" FAKE_MODE=hang HANG_FOR="$hang" python3 "$box/short.py" matrix >/dev/null 2>&1
check "no process outlives a timeout" 0 "$(pgrep -fc "sleep $hang" || true)"

echo "PASS=$pass FAIL=$fail"
[ "$fail" -eq 0 ]
