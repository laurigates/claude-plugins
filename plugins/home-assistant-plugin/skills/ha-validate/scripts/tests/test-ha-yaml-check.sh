#!/usr/bin/env bash
# ha-yaml-check.py: HA tags parse, duplicates and undefined secrets are found,
# a syntax error does not hide the other files, and secret values stay private.
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
script="$here/../ha-yaml-check.py"
if ! python3 -c 'import yaml' 2>/dev/null; then echo "SKIP: PyYAML is not installed"; exit 0; fi
tmp="$(mktemp -d)"
if [ -z "$tmp" ] || [ ! -d "$tmp" ]; then echo "mktemp failed" >&2; exit 1; fi
trap 'rm -rf "$tmp"' EXIT

fails=0
rc=0
out=""
run() { rc=0; out=$(python3 "$script" "$@" 2>&1) || rc=$?; }
is_rc() { if [ "$rc" -eq "$2" ]; then echo "PASS $1"; else echo "FAIL $1: exit $rc, want $2: $out"; fails=$((fails + 1)); fi; }
has() { if grep -qF -- "$2" <<<"$out"; then echo "PASS $1"; else echo "FAIL $1: no '$2' in: $out"; fails=$((fails + 1)); fi; }
hasnt() { if grep -qF -- "$2" <<<"$out"; then echo "FAIL $1: '$2' in: $out"; fails=$((fails + 1)); else echo "PASS $1"; fi; }

mkdir -p "$tmp/good/packages" "$tmp/bad" "$tmp/empty"
cat > "$tmp/good/configuration.yaml" <<'Y'
homeassistant:
  packages: !include_dir_named packages/
automation: !include automations.yaml
http:
  key: !env_var HTTP_KEY
Y
printf 'mqtt_pw2: hunter2\nroot-key: x\n' > "$tmp/good/secrets.yaml"
printf 'local_only: x\n' > "$tmp/good/packages/secrets.yaml"
cat > "$tmp/good/packages/net.yaml" <<'Y'
rest:
  - a: !secret mqtt_pw2
    b: !secret root-key
    c: !secret local_only
    d: &d {x: 1}
    e:
      <<: *d
      x: 2
Y
run "$tmp/good"
is_rc "HA tags, parent and local secrets, merge keys" 0
has "good config is OK" "STATUS=OK"

cat > "$tmp/bad/scripts.yaml" <<'Y'
hello:
  alias: a
hello:
  alias: !secret missing_one
Y
printf 'a:\n  - b\n c: d\n' > "$tmp/bad/broken.yaml"
printf 'other: hunter2\n' > "$tmp/bad/secrets.yaml"
run "$tmp/bad"
is_rc "errors exit 1" 1
has "duplicate key is located" "scripts.yaml:3: duplicate key 'hello' (first on line 1)"
has "undefined secret is located" "scripts.yaml:4: secret 'missing_one' is not defined"
has "syntax error is located" "ERROR broken.yaml:3:"
hasnt "secret values are not printed" "hunter2"

# {{ … }} without quotes is a mapping used as a key; Home Assistant rejects it.
mkdir -p "$tmp/template"
printf 'sensor:\n  - name: a\n    state: {{ states("sensor.a") }}\n' > "$tmp/template/t.yaml"
run "$tmp/template"
is_rc "an unquoted template is an error" 1
has "unquoted template is located" "ERROR t.yaml:3: a mapping or list as a key"
printf 'sensor:\n  - name: a\n    state: "{{ states(1) }}"\n' > "$tmp/template/t.yaml"
run "$tmp/template"
is_rc "a quoted template is fine" 0

run "$tmp/empty"
is_rc "a directory without YAML is not a pass" 2
run "$tmp/nope"
is_rc "a missing directory is not a pass" 2

[ "$fails" -eq 0 ] || { echo "$fails check(s) failed"; exit 1; }
echo "All checks passed"
