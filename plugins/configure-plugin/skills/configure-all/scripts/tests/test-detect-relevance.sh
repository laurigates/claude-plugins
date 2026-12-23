#!/usr/bin/env bash
# Regression test for detect-relevance.sh.
# Fixture repos prove: a package.json without vue/react is project type
# "typescript" (and typescript reaches the Dockerfile components, whose TYPES
# list names it); a
# Dockerfile, tests and an Express dependency raise the matching components to
# APPLY while absent subjects (Sentry, Kubernetes) stay SKIP; a Dockerfile that
# exists only under .claude/worktrees is not counted; --type overrides
# detection; an empty directory is "unknown" without crashing; a tracked
# project_type of "typescript" (quoted or bare) is honoured and the legacy
# "node" maps to it; a tracked type outside the enum warns and leaves only the
# TYPES=all rows eligible (#3830); Python, Rust and infrastructure fixtures get
# their type and the SKIP/APPLY tiers REFERENCE.md describes (#3818); a
# Python repo skips configure-cache-busting, whose TYPES is frontend only (#3906).
# A tracked standards_version that differs from components.yaml gives
# STATUS=WARN with a STANDARDS_VERSION_MISMATCH issue; a match does not (#3819).
# Exit 0 on success, non-zero on failure.

set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
detector="${script_dir}/../detect-relevance.sh"

fail() { echo "FAIL: $1" >&2; exit 1; }
pass() { echo "PASS: $1"; }

[ -f "$detector" ] || fail "detect-relevance.sh not found at $detector"

sandbox="$(mktemp -d)"
[ -n "$sandbox" ] || fail "mktemp -d returned empty"
trap 'rm -rf "$sandbox"' EXIT

tier_of() { # <output> <component> -> TIER value
  sed -n "s/^RELEVANCE=$2 TIER=\([A-Z]*\) .*/\1/p" <<<"$1"
}
expect_tier() { # <output> <component> <tier> <label>
  local got
  got="$(tier_of "$1" "$2")"
  [ "$got" = "$3" ] || fail "$4: expected $2 TIER=$3, got '${got}'"
}

# -----------------------------------------------------------------------------
# Case 1: Node + Express service with tests, Dockerfile, workflows, CI config
# -----------------------------------------------------------------------------
node_repo="${sandbox}/node-service"
mkdir -p "${node_repo}/tests" "${node_repo}/.github/workflows" "${node_repo}/bridge"
printf '{"dependencies":{"express":"^4.18.2"}}\n' > "${node_repo}/package.json"
printf '{"dependencies":{"express":"^4.18.2"}}\n' > "${node_repo}/bridge/package.json"
printf '{}\n' > "${node_repo}/package-lock.json"
printf '{}\n' > "${node_repo}/bridge/package-lock.json"
printf 'FROM node:24-alpine\n' > "${node_repo}/bridge/Dockerfile"
printf 'it("x",()=>{})\n' > "${node_repo}/tests/a.test.js"
printf 'name: ci\n' > "${node_repo}/.github/workflows/test.yml"
printf '{}\n' > "${node_repo}/release-please-config.json"

out1="$(bash "$detector" --project-dir "$node_repo")" || fail "detector exited non-zero on node repo:\n$out1"
grep -q '^PROJECT_TYPE=typescript$' <<<"$out1" || fail "expected PROJECT_TYPE=typescript:\n$out1"
grep -q '^PROJECT_TYPE_SOURCE=detected$' <<<"$out1" || fail "expected detected source:\n$out1"
grep -q '^STATUS=OK$' <<<"$out1" || fail "expected STATUS=OK:\n$out1"
expect_tier "$out1" configure-dockerfile APPLY "node repo"
expect_tier "$out1" configure-container APPLY "node repo"
expect_tier "$out1" configure-api-tests APPLY "node repo"
expect_tier "$out1" configure-coverage APPLY "node repo"
expect_tier "$out1" configure-release-please APPLY "node repo"
expect_tier "$out1" configure-workflows APPLY "node repo"
expect_tier "$out1" configure-package-management REVIEW "two lockfiles"
expect_tier "$out1" configure-sentry SKIP "node repo"
expect_tier "$out1" configure-skaffold SKIP "node repo"
expect_tier "$out1" configure-argocd-automerge SKIP "node repo"
expect_tier "$out1" configure-memory-profiling SKIP "node repo (python only)"
expect_tier "$out1" configure-ux-testing SKIP "node repo (frontend only)"
expect_tier "$out1" configure-cache-busting SKIP "node repo"
pass "node service: type typescript, subjects present raise tiers, absent subjects SKIP"

# -----------------------------------------------------------------------------
# Case 2: every component the lister knows gets exactly one RELEVANCE row
# -----------------------------------------------------------------------------
lister="${script_dir}/../list-components.sh"
want="$(bash "$lister" | grep -c '^COMPONENT=')"
got="$(grep -c '^RELEVANCE=' <<<"$out1")"
[ "$want" = "$got" ] || fail "expected ${want} RELEVANCE rows (one per manifest component), got ${got}"
sum=$(( $(sed -n 's/^APPLY_COUNT=//p' <<<"$out1") + $(sed -n 's/^REVIEW_COUNT=//p' <<<"$out1") + $(sed -n 's/^SKIP_COUNT=//p' <<<"$out1") ))
[ "$sum" = "$want" ] || fail "tier counts sum to ${sum}, expected ${want}"
pass "one RELEVANCE row per manifest component; tier counts sum to the roster"

# -----------------------------------------------------------------------------
# Case 3: a Dockerfile under .claude/worktrees is not a signal
# -----------------------------------------------------------------------------
wt_repo="${sandbox}/worktree-only"
mkdir -p "${wt_repo}/.claude/worktrees/agent-1"
printf '{}\n' > "${wt_repo}/package.json"
printf 'FROM node:24\n' > "${wt_repo}/.claude/worktrees/agent-1/Dockerfile"
out3="$(bash "$detector" --project-dir "$wt_repo")" || fail "detector failed on worktree-only repo"
grep -q '^SIGNAL_DOCKERFILE=false$' <<<"$out3" || fail "worktree Dockerfile counted as a signal:\n$out3"
expect_tier "$out3" configure-dockerfile SKIP "worktree-only"
pass "agent worktrees are pruned from the probes"

# -----------------------------------------------------------------------------
# Case 4: vue dependency -> frontend; --type override wins over detection
# -----------------------------------------------------------------------------
fe_repo="${sandbox}/frontend"
mkdir -p "$fe_repo"
printf '{"dependencies":{"vue":"^3.4.0"}}\n' > "${fe_repo}/package.json"
out4="$(bash "$detector" --project-dir "$fe_repo")"
grep -q '^PROJECT_TYPE=frontend$' <<<"$out4" || fail "expected PROJECT_TYPE=frontend:\n$out4"
expect_tier "$out4" configure-ux-testing REVIEW "frontend repo"
out4b="$(bash "$detector" --project-dir "$fe_repo" --type python)"
grep -q '^PROJECT_TYPE=python$' <<<"$out4b" || fail "expected override to python:\n$out4b"
grep -q '^PROJECT_TYPE_SOURCE=override$' <<<"$out4b" || fail "expected override source:\n$out4b"
expect_tier "$out4b" configure-ux-testing SKIP "python override"
pass "vue is frontend; --type overrides detection"

# -----------------------------------------------------------------------------
# Case 5: .project-standards.yaml project_type is honoured
# -----------------------------------------------------------------------------
printf 'standards_version: "2025.1"\nproject_type: "python"\n' > "${fe_repo}/.project-standards.yaml"
out5="$(bash "$detector" --project-dir "$fe_repo")"
grep -q '^PROJECT_TYPE=python$' <<<"$out5" || fail "expected declared python:\n$out5"
grep -q '^PROJECT_TYPE_SOURCE=standards_file$' <<<"$out5" || fail "expected standards_file source:\n$out5"
pass ".project-standards.yaml project_type is honoured"

# -----------------------------------------------------------------------------
# Case 6: empty directory -> unknown, still STATUS=OK, no crash
# -----------------------------------------------------------------------------
empty="${sandbox}/empty"
mkdir -p "$empty"
out6="$(bash "$detector" --project-dir "$empty")" || fail "detector crashed on empty dir:\n$out6"
grep -q '^PROJECT_TYPE=unknown$' <<<"$out6" || fail "expected PROJECT_TYPE=unknown:\n$out6"
grep -q '^STATUS=OK$' <<<"$out6" || fail "expected STATUS=OK on empty dir:\n$out6"
pass "empty directory is unknown without crashing"

# -----------------------------------------------------------------------------
# Case 7: missing project dir -> ERROR, exit 1
# -----------------------------------------------------------------------------
out7="$(bash "$detector" --project-dir "${sandbox}/nope")" && rc7=0 || rc7=$?
[ "$rc7" -ne 0 ] || fail "expected non-zero exit for a missing project dir"
grep -q 'TYPE=no_project_dir' <<<"$out7" || fail "expected no_project_dir issue:\n$out7"
pass "missing project dir raises ERROR"

# -----------------------------------------------------------------------------
# Case 8: tracked project_type typescript (quoted and bare) is honoured;
# the legacy "node" value written by the pre-#3830 detector maps to typescript
# -----------------------------------------------------------------------------
ts_repo="${sandbox}/ts-tracked"
mkdir -p "$ts_repo"
printf 'FROM node:24-alpine\n' > "${ts_repo}/Dockerfile"
for declared in 'project_type: "typescript"' 'project_type: typescript' "project_type: 'typescript'"; do
  printf 'standards_version: "2025.1"\n%s\n' "$declared" > "${ts_repo}/.project-standards.yaml"
  out8="$(bash "$detector" --project-dir "$ts_repo")"
  grep -q '^PROJECT_TYPE=typescript$' <<<"$out8" || fail "expected tracked typescript for [${declared}]:\n$out8"
  grep -q '^PROJECT_TYPE_SOURCE=standards_file$' <<<"$out8" || fail "expected standards_file source for [${declared}]:\n$out8"
  grep -q '^STATUS=OK$' <<<"$out8" || fail "expected STATUS=OK for [${declared}]:\n$out8"
  expect_tier "$out8" configure-dockerfile APPLY "tracked typescript [${declared}]"
done
printf 'standards_version: "2025.1"\nproject_type: "node"\n' > "${ts_repo}/.project-standards.yaml"
out8b="$(bash "$detector" --project-dir "$ts_repo")"
grep -q '^PROJECT_TYPE=typescript$' <<<"$out8b" || fail "expected legacy node to map to typescript:\n$out8b"
grep -q '^STATUS=OK$' <<<"$out8b" || fail "expected STATUS=OK for the node alias:\n$out8b"
expect_tier "$out8b" configure-dockerfile APPLY "legacy node alias"
out8c="$(bash "$detector" --project-dir "$ts_repo" --type node)"
grep -q '^PROJECT_TYPE=typescript$' <<<"$out8c" || fail "expected --type node to map to typescript:\n$out8c"
pass "tracked typescript is honoured (quoted or bare); legacy node maps to typescript"

# -----------------------------------------------------------------------------
# Case 9: a tracked project_type outside the enum warns and falls back to the
# TYPES=all rows; every other row is SKIP, even with its subject present
# -----------------------------------------------------------------------------
printf 'standards_version: "2025.1"\nproject_type: "cobol"\n' > "${ts_repo}/.project-standards.yaml"
out9="$(bash "$detector" --project-dir "$ts_repo")" || fail "unknown tracked type must not fail the run:\n$out9"
grep -q '^PROJECT_TYPE=cobol$' <<<"$out9" || fail "expected PROJECT_TYPE=cobol:\n$out9"
grep -q '^STATUS=WARN$' <<<"$out9" || fail "expected STATUS=WARN for an unknown tracked type:\n$out9"
grep -q '^REASON=unknown_project_type: .*cobol' <<<"$out9" || fail "expected REASON naming the unknown type:\n$out9"
grep -q 'SEVERITY=WARN TYPE=unknown_project_type MSG=.*cobol' <<<"$out9" || fail "expected a WARN issue line:\n$out9"
lister_rows="$(bash "$lister" | grep '^COMPONENT=')"
non_all=0
while IFS= read -r row; do
  cname="${row#COMPONENT=}"; cname="${cname%% *}"
  ctypes="${row##* TYPES=}"
  got="$(tier_of "$out9" "$cname")"
  if [ "$ctypes" = "all" ]; then
    case "$(sed -n "s/^RELEVANCE=${cname} TIER=[A-Z]* REASON=//p" <<<"$out9")" in
      type_*) fail "TYPES=all row ${cname} skipped for its type under an unknown project_type" ;;
    esac
  else
    non_all=$((non_all + 1))
    [ "$got" = "SKIP" ] || fail "unknown project_type: expected ${cname} (TYPES=${ctypes}) SKIP, got '${got}'"
  fi
done <<<"$lister_rows"
[ "$non_all" -gt 0 ] || fail "fixture proves nothing: no component has a TYPES list other than all"
expect_tier "$out9" configure-dockerfile SKIP "unknown tracked type (Dockerfile present)"
out9b="$(bash "$detector" --project-dir "$ts_repo" --type ts)"
grep -q '^STATUS=WARN$' <<<"$out9b" || fail "expected STATUS=WARN for an unknown --type:\n$out9b"
pass "unknown tracked project_type warns; only TYPES=all rows stay eligible"

# -----------------------------------------------------------------------------
# Case 10: every TYPES token in components.yaml is a type the detector knows
# -----------------------------------------------------------------------------
known="$(sed -n 's/^known_types="\(.*\)"$/\1/p' "$detector")"
[ -n "$known" ] || fail "detector has no known_types= line"
for t in $(bash "$lister" | sed -n 's/^COMPONENT=.* TYPES=//p' | tr ',' '\n' | sort -u); do
  [ "$t" = "all" ] && continue
  case " ${known} " in *" ${t} "*) ;; *) fail "components.yaml TYPES names '${t}', which detect-relevance.sh does not know (${known})" ;; esac
done
pass "every components.yaml TYPES value is in the detector's known_types"

# -----------------------------------------------------------------------------
# Case 11: Python service (FastAPI, Sentry, OpenFeature, uv, pytest, Dockerfile)
# -----------------------------------------------------------------------------
py_repo="${sandbox}/python-service"
mkdir -p "${py_repo}/tests"
cat > "${py_repo}/pyproject.toml" <<'TOML'
[project]
name = "svc"
dependencies = ["fastapi>=0.115", "sentry-sdk>=2.0", "openfeature-sdk>=0.8"]
TOML
printf 'version = 1\n' > "${py_repo}/uv.lock"
printf 'def test_x():\n    pass\n' > "${py_repo}/tests/test_app.py"
printf 'FROM python:3.13-slim\n' > "${py_repo}/Dockerfile"
out11="$(bash "$detector" --project-dir "$py_repo")" || fail "detector failed on python repo:\n$out11"
grep -q '^PROJECT_TYPE=python$' <<<"$out11" || fail "expected PROJECT_TYPE=python:\n$out11"
expect_tier "$out11" configure-memory-profiling REVIEW "python repo (python only)"
expect_tier "$out11" configure-ux-testing SKIP "python repo (frontend only)"
expect_tier "$out11" configure-cache-busting SKIP "python repo (frontend only, #3906)"
expect_tier "$out11" configure-dockerfile APPLY "python repo"
expect_tier "$out11" configure-api-tests APPLY "python repo (fastapi + tests)"
expect_tier "$out11" configure-coverage APPLY "python repo"
expect_tier "$out11" configure-sentry APPLY "python repo (sentry-sdk)"
expect_tier "$out11" configure-feature-flags APPLY "python repo (openfeature-sdk)"
expect_tier "$out11" configure-package-management APPLY "python repo (one uv.lock)"
expect_tier "$out11" configure-dead-code REVIEW "python repo"
expect_tier "$out11" configure-skaffold SKIP "python repo"
pass "python service: type python, python-only rows reachable, Python dependencies detected"

# -----------------------------------------------------------------------------
# Case 12: Rust CLI crate (Cargo.toml with [[bin]], tests/, Dockerfile)
# -----------------------------------------------------------------------------
rs_repo="${sandbox}/rust-cli"
mkdir -p "${rs_repo}/tests" "${rs_repo}/src"
printf '[package]\nname = "tool"\n\n[[bin]]\nname = "tool"\npath = "src/main.rs"\n' > "${rs_repo}/Cargo.toml"
printf 'fn main() {}\n' > "${rs_repo}/src/main.rs"
printf '#[test]\nfn t() {}\n' > "${rs_repo}/tests/cli.rs"
printf 'FROM rust:1-slim\n' > "${rs_repo}/Dockerfile"
out12="$(bash "$detector" --project-dir "$rs_repo")" || fail "detector failed on rust repo:\n$out12"
grep -q '^PROJECT_TYPE=rust$' <<<"$out12" || fail "expected PROJECT_TYPE=rust:\n$out12"
expect_tier "$out12" configure-completions REVIEW "rust repo ([[bin]])"
expect_tier "$out12" configure-dockerfile APPLY "rust repo"
expect_tier "$out12" configure-coverage APPLY "rust repo"
expect_tier "$out12" configure-dead-code REVIEW "rust repo"
expect_tier "$out12" configure-package-management SKIP "rust repo (uv/bun only)"
expect_tier "$out12" configure-memory-profiling SKIP "rust repo (python only)"
expect_tier "$out12" configure-ux-testing SKIP "rust repo (frontend only)"
expect_tier "$out12" configure-cache-busting SKIP "rust repo"
expect_tier "$out12" configure-api-tests SKIP "rust repo (no HTTP API)"
pass "rust CLI: type rust, CLI and tests raise tiers, JS/Python-only rows SKIP"

# -----------------------------------------------------------------------------
# Case 13: infrastructure repo (terraform, helm, argocd, a Dockerfile, CI)
# -----------------------------------------------------------------------------
tf_repo="${sandbox}/infra"
mkdir -p "${tf_repo}/helm/app" "${tf_repo}/argocd" "${tf_repo}/.github/workflows"
printf 'terraform {}\n' > "${tf_repo}/main.tf"
printf 'apiVersion: v2\n' > "${tf_repo}/helm/app/Chart.yaml"
printf 'FROM alpine:3\n' > "${tf_repo}/Dockerfile"
printf 'name: plan\n' > "${tf_repo}/.github/workflows/plan.yml"
out13="$(bash "$detector" --project-dir "$tf_repo")" || fail "detector failed on infra repo:\n$out13"
grep -q '^PROJECT_TYPE=infrastructure$' <<<"$out13" || fail "expected PROJECT_TYPE=infrastructure:\n$out13"
expect_tier "$out13" configure-argocd-automerge APPLY "infra repo"
expect_tier "$out13" configure-workflows APPLY "infra repo"
expect_tier "$out13" configure-linting APPLY "infra repo"
expect_tier "$out13" configure-dockerfile SKIP "infra repo (type not in TYPES)"
expect_tier "$out13" configure-container SKIP "infra repo (type not in TYPES)"
expect_tier "$out13" configure-dead-code SKIP "infra repo (no code)"
expect_tier "$out13" configure-docs SKIP "infra repo (no code)"
expect_tier "$out13" configure-package-management SKIP "infra repo"
expect_tier "$out13" configure-coverage SKIP "infra repo (no tests)"
expect_tier "$out13" configure-tests REVIEW "infra repo (no tests)"
expect_tier "$out13" configure-memory-profiling SKIP "infra repo"
expect_tier "$out13" configure-cache-busting SKIP "infra repo"
pass "infrastructure: type infrastructure, argocd APPLY, code and container rows SKIP"

# -----------------------------------------------------------------------------
# Case 14: a tracked standards_version that differs from components.yaml warns
# with STANDARDS_VERSION_MISMATCH (#3819); a matching or absent one does not
# -----------------------------------------------------------------------------
sv_repo="${sandbox}/standards-version"
mkdir -p "$sv_repo"
printf '{"dependencies":{}}\n' > "${sv_repo}/package.json"
skill_sv="$(bash "$lister" | sed -n 's/^STANDARDS_VERSION=//p')"
{ [ -n "$skill_sv" ] && [ "$skill_sv" != "unknown" ]; } || fail "lister reported no STANDARDS_VERSION"

printf 'standards_version: "2026.11"\nproject_type: "typescript"\n' > "${sv_repo}/.project-standards.yaml"
out14="$(bash "$detector" --project-dir "$sv_repo")" || fail "detector failed on a version mismatch:\n$out14"
grep -q '^STATUS=WARN$' <<<"$out14" || fail "mismatch: expected STATUS=WARN:\n$out14"
grep -q '^REASON=STANDARDS_VERSION_MISMATCH: ' <<<"$out14" || fail "mismatch: expected REASON=STANDARDS_VERSION_MISMATCH:\n$out14"
grep -qF "SEVERITY=WARN TYPE=STANDARDS_VERSION_MISMATCH MSG=tracked=2026.11 skill=${skill_sv}" <<<"$out14" || fail "mismatch: expected the issue row to name both versions:\n$out14"
grep -q '^STANDARDS_VERSION_TRACKED=2026.11$' <<<"$out14" || fail "mismatch: expected STANDARDS_VERSION_TRACKED=2026.11:\n$out14"
[ -n "$(tier_of "$out14" configure-workflows)" ] || fail "mismatch: the warning must not stop the ranking:\n$out14"

for tracked in "standards_version: \"${skill_sv}\"" "standards_version: ${skill_sv}" "standards_version: '${skill_sv}'"; do
  printf '%s\nproject_type: "typescript"\n' "$tracked" > "${sv_repo}/.project-standards.yaml"
  out14b="$(bash "$detector" --project-dir "$sv_repo")" || fail "detector failed on a matching version [${tracked}]:\n$out14b"
  if grep -q 'STANDARDS_VERSION_MISMATCH' <<<"$out14b"; then fail "match [${tracked}]: unexpected STANDARDS_VERSION_MISMATCH:\n$out14b"; fi
  grep -q '^STATUS=OK$' <<<"$out14b" || fail "match [${tracked}]: expected STATUS=OK:\n$out14b"
done

printf 'project_type: "typescript"\n' > "${sv_repo}/.project-standards.yaml"
out14c="$(bash "$detector" --project-dir "$sv_repo")" || fail "detector failed with no tracked version:\n$out14c"
if grep -q 'STANDARDS_VERSION_MISMATCH' <<<"$out14c"; then fail "no tracked version: unexpected STANDARDS_VERSION_MISMATCH:\n$out14c"; fi
grep -q '^STATUS=OK$' <<<"$out14c" || fail "no tracked version: expected STATUS=OK:\n$out14c"
pass "tracked standards_version: mismatch warns STANDARDS_VERSION_MISMATCH, match or absent does not"

echo "ALL TESTS PASSED"
