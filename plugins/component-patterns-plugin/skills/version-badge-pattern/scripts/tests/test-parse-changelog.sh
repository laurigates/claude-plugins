#!/usr/bin/env bash
# Tests parse-changelog.mjs against release-please output. The first version read
# the bold commit scope as the change type, so every feature and fix was dropped
# or shown as a refactor.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
script="$here/../parse-changelog.mjs"

if ! command -v node >/dev/null 2>&1 || ! command -v jq >/dev/null 2>&1; then
  echo "SKIP: node and jq are required"
  exit 0
fi

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
fail=0

check() { # name jq-filter expected
  local got
  got="$(jq -c "$2" "$tmp/out.json")"
  if [ "$got" = "$3" ]; then
    echo "ok   $1"
  else
    echo "FAIL $1: expected $3, got $got"
    fail=1
  fi
}

cat >"$tmp/CHANGELOG.md" <<'MD'
# Changelog

## [2.0.0](https://example.com/compare/v1.1.0...v2.0.0) (2026-01-02)


### ⚠ BREAKING CHANGES

* **api:** drop v1

### Features

* **web-app:** add search ([#12](https://example.com/12)) ([abc1234](https://example.com/c)), closes [#9](https://example.com/9)
* unscoped feature ([abc1235](https://example.com/c))
* third
* fourth


### Bug Fixes

* **api:** handle null

### Dependencies

* bump x

## 1.1.0 (2026-01-01)

### Performance Improvements

* **db:** cache queries

## [1.0.0](https://example.com) (2025-12-01)

### Features

* first
MD

node "$script" "$tmp/CHANGELOG.md" >"$tmp/out.json"
check "keeps the last two versions" '[.[].version]' '["2.0.0","1.1.0"]'
check "types come from the section heading" '[.[0].features[].type] | unique' '["feat"]'
check "scoped, hyphenated and unscoped entries, limited to three" '[.[0].features[].description]' \
  '["web-app: add search","unscoped feature","third"]'
check "fixes" '.[0].fixes' '[{"type":"fix","icon":"bug","description":"api: handle null"}]'
check "breaking changes; unknown sections skipped" '[.[0].other[] | [.type, .description]]' '[["breaking","api: drop v1"]]'
check "unlinked version heading" '.[1].other[0].type' '"perf"'

node "$script" "$tmp/missing.md" >"$tmp/out.json"
check "missing file prints an empty array" '.' '[]'

[ "$fail" -eq 0 ] && echo "PASS: parse-changelog"
exit "$fail"
