# harness-fixture.sh — shared setup of the scripts/harness.py suites: stub CLIs
# first on PATH, every config path in a temp dir, and the assert helpers. Source
# it; it exits 0 with a SKIP line when PyYAML is missing.
# shellcheck shell=bash
# shellcheck disable=SC2034  # used by the suites that source this

fixture_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "$fixture_dir/../.." && pwd)"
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
printf '#!/usr/bin/env bash\necho "${OC_STUB_VERSION:-1.19.3}-stub"\n' >"$stubs/opencode"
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
