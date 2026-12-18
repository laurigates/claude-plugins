#!/usr/bin/env bash
# shellcheck disable=SC1090,SC2153,SC2154  # NHC_* and state keys are assigned in sourced lib/ files and the state env
# run.sh — single entrypoint of the local network health & safety check.
#
# Prints a PLAN section (tools, estimated seconds, every third-party host the
# run will contact), collects passive state once, runs each selected
# check-<dimension>.sh in a fixed order, then prints a ROLLUP section.
#
#   --tier=quick|standard|deep  quick (default): passive state, idle latency,
#                               DNS, Wi-Fi, host posture. standard: + load test,
#                               path, gateway-only TCP scan. deep: + rebinding,
#                               and with --privileged the sudo commands to run.
#   --only=<dim,...>            pre,perf,latency,quality,dns,addressing,security,anomalies
#   --format=kv|json            json writes result.json and prints RESULT_JSON=
#   --baseline=compare|accept|off
#   --peer=<host>               LAN throughput to a host running `iperf3 -s`
#   --sweep                     subnet host sweep + per-device service check
#                               (only on a network you administer)
#   --no-external               no third-party egress at all
#   --privileged                print the root-only checks as commands; never sudo
#   --plan                      print the PLAN section and exit
#
# Exit: 0 when every dimension is OK/WARN, 1 on any ERROR, 2 on a usage error.
#
# set -u only: a diagnostic must reach every dimension even when one fails.
set -u

# shellcheck disable=SC1091
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
# shellcheck disable=SC1091
source "${NHC_LIB_DIR}/json.sh"

nhc_parse_opts "$@"
NHC_OS=$(nhc_detect_os)
export NHC_OS
nhc_resolve_tools

ORDER="pre addressing dns quality latency security perf anomalies"
DIMS=""
for dim_name in $ORDER; do nhc_dim_selected "$dim_name" && DIMS="${DIMS:+$DIMS }$dim_name"; done

# --- Plan: what this run costs and whom it contacts --------------------------
est=2; egress=""
add_egress() { case ",$egress," in *",$1,"*) ;; *) egress="${egress:+$egress,}$1" ;; esac; }
if nhc_external_allowed; then
  est=$((est + 18))
  for h in 1.1.1.1 9.9.9.9 2606:4700:4700::1111 cloudflare-dns.com www.cloudflare.com via-resolver:dnssec-failed.org via-resolver:rhybar.cz via-resolver:isc.org via-resolver:example.com "via-resolver:<random>.com" "via-resolver:<random>.invalid"; do add_egress "$h"; done
  if [ "$NHC_OS" = macos ]; then add_egress time.apple.com; add_egress captive.apple.com; add_egress via-resolver:wpad; else add_egress cp.cloudflare.com; fi
else
  est=$((est + 6))
fi
[ "$NHC_OS" = macos ] && est=$((est + 5))
if nhc_tier_at_least standard; then
  est=$((est + 25))
  if nhc_external_allowed; then
    est=$((est + 40))
    [ "$TOOL_rpm" = networkQuality ] && add_egress mensura.cdn-apple.com
  fi
fi
if nhc_tier_at_least deep && nhc_external_allowed; then add_egress nip.io; fi
[ -n "$NHC_PEER" ] && { est=$((est + 8)); add_egress "$NHC_PEER"; }
[ "$NHC_SWEEP" = 1 ] && est=$((est + 120))

echo "=== NETWORK HEALTH PLAN ==="
echo "PLATFORM=${NHC_OS}"
echo "TIER=${NHC_TIER}"
echo "DIMENSIONS=$(tr ' ' ',' <<<"$DIMS")"
echo "ESTIMATED_SECONDS=${est}"
echo "EGRESS_HOSTS=${egress:-none}"
# Segment-wide queries in standard: the mDNS browse, and SSDP discovery when
# upnpc (miniupnpc) is installed to answer sec.upnp_igd.
lan="gateway"
if nhc_tier_at_least standard; then
  lan="${lan},gateway-tcp-scan-top100,mdns-service-browse"
  command -v upnpc >/dev/null 2>&1 && lan="${lan},ssdp-discovery"
fi
[ -n "$NHC_PEER" ] && lan="${lan},peer"
[ "$NHC_SWEEP" = 1 ] && lan="${lan},subnet-sweep,device-services"
echo "LAN_TARGETS=${lan}"
echo "PRIVILEGED_COMMANDS=$( [ "$NHC_PRIVILEGED" = 1 ] && echo printed || echo skipped)"
nhc_print_tools
echo "STATUS=OK"
echo "ISSUE_COUNT=0"
echo "=== END NETWORK HEALTH PLAN ==="
[ "$NHC_PLAN_ONLY" = 1 ] && exit 0

# --- Run ---------------------------------------------------------------------
NHC_RUN_DIR=$(mktemp -d "${TMPDIR:-/tmp}/nhc-run.XXXXXX") || { echo "ERROR: mktemp failed" >&2; exit 2; }
[ -n "$NHC_RUN_DIR" ] && [ -d "$NHC_RUN_DIR" ] || exit 2
trap 'rm -rf "$NHC_RUN_DIR"' EXIT
NHC_RECORDS="${NHC_RUN_DIR}/records.tsv"
: > "$NHC_RECORDS"
export NHC_RUN_DIR NHC_RECORDS

# Passive state FIRST: nothing has pinged or swept yet.
# shellcheck disable=SC1091
source "${NHC_LIB_DIR}/state.sh"
nhc_collect_state
# shellcheck disable=SC1090
source "$NHC_STATE_FILE"

overall=OK; dim_lines=""; rollup_rows=""
for dim_name in $DIMS; do
  section=$(bash "${NHC_SCRIPTS_DIR}/check-${dim_name}.sh")
  [ "$NHC_FORMAT" = kv ] && printf '%s\n' "$section"
  d_status=$(sed -n 's/^STATUS=//p' <<<"$section" | head -n1)
  d_reason=$(sed -n 's/^REASON=//p' <<<"$section" | head -n1)
  d_status="${d_status:-ERROR}"
  d_reason="${d_reason% (+* more)}"
  [ -z "$section" ] && d_reason="check-${dim_name}.sh produced no output"
  dim_lines="${dim_lines}${dim_name} ${d_status}"$'\n'
  overall=$(nhc_worse "$overall" "$d_status")
  if [ "$d_status" != OK ]; then
    rollup_rows="${rollup_rows}  - SEVERITY=${d_status} TYPE=${dim_name} MSG=${d_reason}"$'\n'
  fi
done

result_json=""
if [ "$NHC_FORMAT" = json ]; then
  # shellcheck disable=SC1091
  source "${NHC_LIB_DIR}/baseline.sh"
  out_dir="$(nhc_cache_root)/${NETWORK_ID:-unknown-network}/$(date -u +%Y%m%dT%H%M%SZ)"
  ( umask 077; mkdir -p "$out_dir" ) && chmod 700 "$(nhc_cache_root)" "$(dirname "$out_dir")" "$out_dir" 2>/dev/null
  result_json="${out_dir}/result.json"
  ( umask 077; nhc_write_result_json "$result_json" "$overall" "$dim_lines" )
fi

echo "=== NETWORK HEALTH ROLLUP ==="
echo "PLATFORM=${NHC_OS}"
echo "TIER=${NHC_TIER}"
echo "MEDIUM=${MEDIUM:-unknown}"
echo "VPN=${VPN:-false}"
while read -r dn ds; do
  [ -n "$dn" ] && echo "DIM_$(nhc_key "$dn")=${ds}"
done <<<"$dim_lines"
[ -n "$result_json" ] && echo "RESULT_JSON=${result_json}"
emit_summary "$overall" "$rollup_rows"
echo "=== END NETWORK HEALTH ROLLUP ==="
[ "$overall" = ERROR ] && exit 1
exit 0
