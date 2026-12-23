#!/usr/bin/env bash
# Tests fetch-changelog-slice.sh with a stub curl; no network.
set -euo pipefail

script="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../fetch-changelog-slice.sh"
tmp=$(mktemp -d)
if [ -z "$tmp" ] || [ ! -d "$tmp" ]; then echo "mktemp failed" >&2; exit 1; fi
trap 'rm -rf "$tmp"' EXIT
export TMPDIR="$tmp"
mkdir "$tmp/bin"
cat >"$tmp/bin/curl" <<'STUB'
#!/usr/bin/env bash
[ -z "${CURL_FAIL:-}" ] || exit 22
while [ $# -gt 0 ]; do [ "$1" = "-o" ] && out="$2"; shift; done
printf '# Changelog\n\n## 2.1.12\n\n- c\n\n## 2.1.10\n\n- b\n\n## 2.1.1\n\n- a\n' >"$out"
STUB
chmod +x "$tmp/bin/curl"
export PATH="$tmp/bin:$PATH"

fails=0
run() { rc=0; out=$(bash "$script" "$@" 2>&1) || rc=$?; }
ok() { if "${@:2}"; then echo "PASS $1"; else echo "FAIL $1: rc=$rc $out"; fails=$((fails + 1)); fi; }
has() { grep -qxF -- "$1" <<<"$out"; }

run 2.1.1
ok "newer versions are listed" has "VERSIONS=2.1.12 2.1.10"
ok "they are counted" has "NEW_COUNT=2"
ok "a known version is OK" has "STATUS=OK"
slice=$(sed -n 's/^SLICE=//p' <<<"$out")
ok "the slice holds the new entries" grep -qx -- "- b" "$slice"
ok "the slice stops at the last checked version" test -z "$(grep -x -- '- a' "$slice" || true)"
run 2.1.12
ok "nothing new" has "NEW_COUNT=0"
run 2.1.11
ok "a version without a heading is a warning" has "STATUS=WARN"
CURL_FAIL=1 run 2.1.1
ok "a failed download is an error" test "$rc" -eq 1
run 'x; id'
ok "an argument that is not a version is refused" test "$rc" -eq 2

[ "$fails" -eq 0 ] || exit 1
echo "All checks passed"
