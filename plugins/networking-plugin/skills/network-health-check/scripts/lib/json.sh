#!/usr/bin/env bash
# shellcheck disable=SC1090,SC2154  # sourced library: NHC_* and state keys come from the caller
# lib/json.sh — result.json writer (schema_version 1). Pure bash, so the agent
# contract does not depend on jq or python being installed.

nhc_json_str() {
  local s="$1"
  s="${s//\\/\\\\}"
  s="${s//\"/\\\"}"
  s="${s//$'\t'/\\t}"
  s="${s//$'\n'/\\n}"
  s="${s//$'\r'/\\r}"
  printf '"%s"' "$s"
}

# number when it looks like one, else a string
nhc_json_scalar() {
  if [[ "$1" =~ ^-?[0-9]+(\.[0-9]+)?$ ]]; then printf '%s' "$1"
  elif [ -z "$1" ]; then printf 'null'
  else nhc_json_str "$1"; fi
}

# nhc_write_result_json <out-file> <overall-status> <dim-status-lines>
# dim-status-lines: "<dim> <STATUS>" per selected dimension
nhc_write_result_json() {
  local out="$1" overall="$2" dims="$3" first=1
  local d id st val unit thr src tool egress valid dur msg rem e efirst
  {
    printf '{\n'
    printf '  "schema_version": 1,\n'
    printf '  "tool": "network-health-check",\n'
    printf '  "generated_at": %s,\n' "$(nhc_json_str "$(date -u +%Y-%m-%dT%H:%M:%SZ)")"
    printf '  "platform": %s,\n' "$(nhc_json_str "$NHC_OS")"
    printf '  "tier": %s,\n' "$(nhc_json_str "$NHC_TIER")"
    printf '  "network_id": %s,\n' "$(nhc_json_scalar "${NETWORK_ID:-}")"
    printf '  "options": {"only": %s, "baseline": %s, "peer": %s, "sweep": %s, "no_external": %s, "privileged": %s},\n' \
      "$(nhc_json_str "$NHC_ONLY")" "$(nhc_json_str "$NHC_BASELINE")" "$(nhc_json_str "$NHC_PEER")" \
      "$( [ "$NHC_SWEEP" = 1 ] && echo true || echo false)" "$( [ "$NHC_NO_EXTERNAL" = 1 ] && echo true || echo false)" \
      "$( [ "$NHC_PRIVILEGED" = 1 ] && echo true || echo false)"
    printf '  "status": %s,\n' "$(nhc_json_str "$overall")"
    printf '  "dimensions": {'
    local dfirst=1 dn ds
    while read -r dn ds; do
      [ -n "$dn" ] || continue
      [ "$dfirst" = 1 ] || printf ', '
      printf '%s: %s' "$(nhc_json_str "$dn")" "$(nhc_json_str "$ds")"
      dfirst=0
    done <<<"$dims"
    printf '},\n'
    printf '  "checks": [\n'
    while IFS=$'\x1f' read -r d id st val unit thr src tool egress valid dur msg rem; do
      [ -n "$id" ] || continue
      [ "$first" = 1 ] || printf ',\n'
      first=0
      printf '    {"id": %s, "dimension": %s, "status": %s, "value": %s, "unit": %s, ' \
        "$(nhc_json_str "$id")" "$(nhc_json_str "$d")" "$(nhc_json_str "$st")" "$(nhc_json_scalar "$val")" "$(nhc_json_str "$unit")"
      printf '"threshold": %s, "threshold_source": %s, "tool": %s, "egress": [' \
        "$(nhc_json_str "$thr")" "$(nhc_json_str "$src")" "$(nhc_json_str "$tool")"
      efirst=1
      for e in $(tr ',' ' ' <<<"$egress"); do
        [ "$efirst" = 1 ] || printf ', '
        nhc_json_str "$e"; efirst=0
      done
      printf '], "valid": %s, "duration_ms": %s, "message": %s, "remediation": %s}' \
        "$( [ "$valid" = false ] && echo false || echo true)" "${dur:-0}" "$(nhc_json_str "$msg")" "$(nhc_json_str "$rem")"
    done < "$NHC_RECORDS"
    printf '\n  ]\n}\n'
  } > "$out"
}
