#!/usr/bin/env bash
# test-install-hooks.sh — where install-hooks.sh puts the hooks, and that a
# mistyped flag never installs. A stub `task` answers the two `_get` reads.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SUT="${SCRIPT_DIR}/../install-hooks.sh"
TEMPLATES="${SCRIPT_DIR}/../../templates"
WORK="$(mktemp -d)"
trap 'rm -rf "${WORK:?}"' EXIT
pass=0; fail=0
check() { # check <label> <expected> <actual>
  if [ "$2" = "$3" ]; then pass=$((pass + 1))
  else fail=$((fail + 1)); printf 'FAIL: %s\n  expected: %s\n  actual:   %s\n' "$1" "$2" "$3" >&2; fi
}

mkdir -p "$WORK/bin" "$WORK/home"
cat > "$WORK/bin/task" <<'STUB'
#!/usr/bin/env bash
case "$*" in
  *rc.hooks.location) printf '%s\n' "${STUB_HOOKS:-}" ;;
  *rc.data.location) printf '%s\n' "${STUB_DATA:-}" ;;
esac
STUB
chmod +x "$WORK/bin/task"
run() { HOME="$WORK/home" PATH="$WORK/bin:$PATH" bash "$SUT" --templates-dir "$TEMPLATES" "$@" 2>/dev/null; }
dir_of() { grep -m1 '^HOOKS_DIR=' | cut -d= -f2-; }

check "hooks.location wins" "$WORK/custom" "$(STUB_HOOKS="$WORK/custom" STUB_DATA="$WORK/data" run --check | dir_of)"
# shellcheck disable=SC2088  # the script expands the ~ itself
check "~ in hooks.location expands" "$WORK/home/h" "$(STUB_HOOKS='~/h' run --check | dir_of)"
check "data.location/hooks otherwise" "$WORK/data/hooks" "$(STUB_DATA="$WORK/data" run --check | dir_of)"
check "default store" "$WORK/home/.task/hooks" "$(run --check | dir_of)"

STUB_DATA="$WORK/data" run --chek >/dev/null; check "unknown flag exits 2" "2" "$?"
check "unknown flag installs nothing" "no" "$([ -e "$WORK/data/hooks" ] && echo yes || echo no)"

STUB_HOOKS="$WORK/custom" run >/dev/null; check "install exits 0" "0" "$?"
check "three executable hooks" "3" "$(find "$WORK/custom" -type f -perm -u+x | wc -l | tr -d ' ')"
STUB_HOOKS="$WORK/custom" run --uninstall >/dev/null
check "uninstall removes them" "0" "$(find "$WORK/custom" -type f | wc -l | tr -d ' ')"

echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
