#!/usr/bin/env bash
# Regression test for configure-instrumentation.sh detection.
# Fixtures prove: a project with the OTel SDK + init file recommends
# "configured"; a bare project recommends "setup" (WARN); a Sentry-only or
# logger-only project recommends "partial" with the no_otel_sdk issue; a
# Python OTel project is detected through pyproject.toml; a Python stdlib
# logging.Formatter subclass that emits JSON counts as a structured logger (#3873).
# Exit 0 on success, non-zero on failure.

set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
check_script="${script_dir}/../configure-instrumentation.sh"

fail() { echo "FAIL: $1" >&2; exit 1; }
pass() { echo "PASS: $1"; }

[ -f "$check_script" ] || fail "configure-instrumentation.sh not found at $check_script"

# -----------------------------------------------------------------------------
# Case 1: OTel SDK + init file → RECOMMENDATION=configured, STATUS=OK
# -----------------------------------------------------------------------------
otel_proj="$(mktemp -d)"
[ -n "$otel_proj" ] || fail "mktemp -d returned empty"
trap 'rm -rf "$otel_proj"' EXIT
cat > "${otel_proj}/package.json" <<'JSON'
{"dependencies":{"@opentelemetry/sdk-node":"^0.52.0","@opentelemetry/api":"^1.9.0","@opentelemetry/exporter-trace-otlp-http":"^0.52.0","pino":"^9.0.0"}}
JSON
cat > "${otel_proj}/instrumentation.ts" <<'TS'
import { NodeSDK } from "@opentelemetry/sdk-node";
TS

out1="$(bash "$check_script" --home-dir "$HOME" --project-dir "$otel_proj")"
grep -q "^OTEL_SDK=true$" <<<"$out1" || fail "expected OTEL_SDK=true:\n$out1"
grep -q "^OTEL_INIT=true$" <<<"$out1" || fail "expected OTEL_INIT=true:\n$out1"
grep -q "^STRUCTURED_LOGGER=node$" <<<"$out1" || fail "expected STRUCTURED_LOGGER=node:\n$out1"
grep -q "^RECOMMENDATION=configured$" <<<"$out1" || fail "expected RECOMMENDATION=configured:\n$out1"
grep -q "^STATUS=OK$" <<<"$out1" || fail "expected STATUS=OK:\n$out1"
pass "OTel SDK + init file recommends configured"
rm -rf "$otel_proj"

# -----------------------------------------------------------------------------
# Case 2: bare project → RECOMMENDATION=setup, STATUS=WARN
# -----------------------------------------------------------------------------
bare="$(mktemp -d)"
[ -n "$bare" ] || fail "mktemp -d returned empty"
printf '{}' > "${bare}/package.json"
out2="$(bash "$check_script" --home-dir "$HOME" --project-dir "$bare")"
grep -q "^OTEL_SDK=false$" <<<"$out2" || fail "expected OTEL_SDK=false:\n$out2"
grep -q "^RECOMMENDATION=setup$" <<<"$out2" || fail "expected RECOMMENDATION=setup:\n$out2"
grep -q "^STATUS=WARN$" <<<"$out2" || fail "expected STATUS=WARN:\n$out2"
grep -q "TYPE=no_instrumentation" <<<"$out2" || fail "expected no_instrumentation issue:\n$out2"
pass "bare project recommends setup"
rm -rf "$bare"

# -----------------------------------------------------------------------------
# Case 3: Sentry-only project → RECOMMENDATION=partial + no_otel_sdk issue
# -----------------------------------------------------------------------------
sentry_only="$(mktemp -d)"
[ -n "$sentry_only" ] || fail "mktemp -d returned empty"
printf '{"dependencies":{"@sentry/node":"^8.0.0"}}' > "${sentry_only}/package.json"
out3="$(bash "$check_script" --home-dir "$HOME" --project-dir "$sentry_only")"
grep -q "^SENTRY_SDK=true$" <<<"$out3" || fail "expected SENTRY_SDK=true:\n$out3"
grep -q "^RECOMMENDATION=partial$" <<<"$out3" || fail "expected RECOMMENDATION=partial:\n$out3"
grep -q "TYPE=no_otel_sdk" <<<"$out3" || fail "expected no_otel_sdk issue:\n$out3"
pass "sentry-only project recommends partial"
rm -rf "$sentry_only"

# -----------------------------------------------------------------------------
# Case 4: Python OTel via pyproject.toml + structlog → configured
# -----------------------------------------------------------------------------
py_proj="$(mktemp -d)"
[ -n "$py_proj" ] || fail "mktemp -d returned empty"
cat > "${py_proj}/pyproject.toml" <<'TOML'
[project]
dependencies = ["opentelemetry-sdk>=1.25", "opentelemetry-api>=1.25", "structlog>=24.0"]
TOML
cat > "${py_proj}/telemetry.py" <<'PY'
from opentelemetry import trace
PY
out4="$(bash "$check_script" --home-dir "$HOME" --project-dir "$py_proj")"
grep -q "^OTEL_SDK=true$" <<<"$out4" || fail "expected OTEL_SDK=true from pyproject:\n$out4"
grep -q "^STRUCTURED_LOGGER=python$" <<<"$out4" || fail "expected STRUCTURED_LOGGER=python:\n$out4"
grep -q "^RECOMMENDATION=configured$" <<<"$out4" || fail "expected RECOMMENDATION=configured for python fixture:\n$out4"
pass "python OTel project detected via pyproject.toml"
rm -rf "$py_proj"

# -----------------------------------------------------------------------------
# Case 5 (#3873): Python stdlib logging with a JSON Formatter subclass, or
# python-json-logger, is a structured logger; a plain Formatter subclass is not
# -----------------------------------------------------------------------------
dj_proj="$(mktemp -d)"
[ -n "$dj_proj" ] || fail "mktemp -d returned empty"
mkdir -p "${dj_proj}/app/core" "${dj_proj}/.venv/lib"
printf '[project]\ndependencies = ["django>=5.0", "gunicorn"]\n' > "${dj_proj}/pyproject.toml"
cat > "${dj_proj}/app/core/logs.py" <<'PY'
import json
import logging


class CloudLoggingFormatter(logging.Formatter):
    def format(self, record):
        return json.dumps({"severity": record.levelname, "message": record.getMessage()})
PY
out5="$(bash "$check_script" --home-dir "$HOME" --project-dir "$dj_proj")"
grep -q "^STRUCTURED_LOGGER=python$" <<<"$out5" || fail "expected STRUCTURED_LOGGER=python for a JSON Formatter subclass:\n$out5"
grep -q "^STRUCTURED_LOGGER_FILE=app/core/logs.py$" <<<"$out5" || fail "expected STRUCTURED_LOGGER_FILE naming the formatter:\n$out5"
grep -q "TYPE=no_structured_logger" <<<"$out5" && fail "no_structured_logger reported for a JSON Formatter subclass:\n$out5"

printf 'import logging\n\nclass Plain(logging.Formatter):\n    pass\n' > "${dj_proj}/app/core/logs.py"
cat > "${dj_proj}/.venv/lib/vendored.py" <<'PY'
import json, logging
class VendoredJson(logging.Formatter):
    def format(self, record):
        return json.dumps({})
PY
out5b="$(bash "$check_script" --home-dir "$HOME" --project-dir "$dj_proj")"
grep -q "^STRUCTURED_LOGGER=false$" <<<"$out5b" || fail "a non-JSON Formatter (or one under .venv) must not count:\n$out5b"

rm -f "${dj_proj}/app/core/logs.py"
printf '[project]\ndependencies = ["django>=5.0", "python-json-logger>=3.0"]\n' > "${dj_proj}/pyproject.toml"
out5c="$(bash "$check_script" --home-dir "$HOME" --project-dir "$dj_proj")"
grep -q "^STRUCTURED_LOGGER=python$" <<<"$out5c" || fail "expected STRUCTURED_LOGGER=python for python-json-logger:\n$out5c"
pass "python stdlib JSON formatter and python-json-logger are structured loggers"
rm -rf "$dj_proj"

echo "ALL TESTS PASSED"
