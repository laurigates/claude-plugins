#!/usr/bin/env bash
# shellcheck disable=SC1090,SC2154  # sourced library: TOOL_* are set by nhc_resolve_tools via lib/tools.sh, state keys by lib/state.sh
# lib/common.sh — options, guards, the per-check record and the per-dimension
# emitter shared by run.sh and every check-<dimension>.sh.
#
# require_tool and run_bounded are copied (not linked) from macos-plugin's
# macos-performance-benchmark scripts/lib/common.sh, so this plugin works
# without that one installed. Bash 3.2 safe.

NHC_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NHC_SCRIPTS_DIR="$(cd "${NHC_LIB_DIR}/.." && pwd)"
export NHC_LIB_DIR NHC_SCRIPTS_DIR

# shellcheck disable=SC1091
source "${NHC_LIB_DIR}/summary.sh"
# shellcheck disable=SC1091
source "${NHC_LIB_DIR}/parse.sh"
# shellcheck disable=SC1091
source "${NHC_LIB_DIR}/tools.sh"

NHC_USAGE='Usage: run.sh [--tier=quick|standard|deep] [--only=<dim,...>] [--format=kv|json]
              [--baseline=compare|accept|off] [--peer=<host>] [--sweep]
              [--no-external] [--privileged] [--plan] [--help]
Dimensions: pre, perf, latency, quality, dns, addressing, security, anomalies'

# nhc_parse_opts "$@" — sets NHC_* from flags; values exported by run.sh are
# the defaults, so a check script run on its own accepts the same flags.
# Exit 2 on a usage error.
nhc_parse_opts() {
  NHC_TIER="${NHC_TIER:-quick}"
  NHC_FORMAT="${NHC_FORMAT:-kv}"
  NHC_BASELINE="${NHC_BASELINE:-compare}"
  NHC_PEER="${NHC_PEER:-}"
  NHC_SWEEP="${NHC_SWEEP:-0}"
  NHC_NO_EXTERNAL="${NHC_NO_EXTERNAL:-0}"
  NHC_PRIVILEGED="${NHC_PRIVILEGED:-0}"
  NHC_ONLY="${NHC_ONLY:-}"
  NHC_PLAN_ONLY="${NHC_PLAN_ONLY:-0}"
  local arg
  for arg in "$@"; do
    case "$arg" in
      --tier=*) NHC_TIER="${arg#*=}" ;;
      --only=*) NHC_ONLY="${arg#*=}" ;;
      --format=*) NHC_FORMAT="${arg#*=}" ;;
      --baseline=*) NHC_BASELINE="${arg#*=}" ;;
      --peer=*) NHC_PEER="${arg#*=}" ;;
      --sweep) NHC_SWEEP=1 ;;
      --no-external) NHC_NO_EXTERNAL=1 ;;
      --privileged) NHC_PRIVILEGED=1 ;;
      --plan) NHC_PLAN_ONLY=1 ;;
      --help|-h) echo "$NHC_USAGE"; exit 0 ;;
      *) echo "ERROR: unknown option: $arg" >&2; echo "$NHC_USAGE" >&2; exit 2 ;;
    esac
  done
  case "$NHC_TIER" in quick|standard|deep) ;; *) echo "ERROR: --tier must be quick|standard|deep" >&2; exit 2 ;; esac
  case "$NHC_FORMAT" in kv|json) ;; *) echo "ERROR: --format must be kv|json" >&2; exit 2 ;; esac
  case "$NHC_BASELINE" in compare|accept|off) ;; *) echo "ERROR: --baseline must be compare|accept|off" >&2; exit 2 ;; esac
  case "$NHC_PEER" in *[!A-Za-z0-9.:_-]*) echo "ERROR: --peer must be a host name or address" >&2; exit 2 ;; esac
  local dim_name
  for dim_name in $(tr ',' ' ' <<<"$NHC_ONLY"); do
    case "$dim_name" in pre|perf|latency|quality|dns|addressing|security|anomalies) ;;
      *) echo "ERROR: unknown dimension in --only: $dim_name" >&2; exit 2 ;; esac
  done
  export NHC_TIER NHC_FORMAT NHC_BASELINE NHC_PEER NHC_SWEEP NHC_NO_EXTERNAL \
    NHC_PRIVILEGED NHC_ONLY NHC_PLAN_ONLY
}

# nhc_detect_os — macos|linux|unsupported (NHC_OS_OVERRIDE for tests)
nhc_detect_os() {
  if [ -n "${NHC_OS_OVERRIDE:-}" ]; then echo "$NHC_OS_OVERRIDE"; return; fi
  case "$(uname -s 2>/dev/null)" in
    Darwin) echo macos ;;
    Linux) echo linux ;;
    *) echo unsupported ;;
  esac
}

nhc_tier_at_least() {
  local want="$1"
  case "$want:$NHC_TIER" in
    quick:*|standard:standard|standard:deep|deep:deep) return 0 ;;
  esac
  return 1
}

nhc_external_allowed() { [ "${NHC_NO_EXTERNAL:-0}" != 1 ]; }

# Milliseconds since the epoch. bash 5 has EPOCHREALTIME; bash 3.2 falls back
# to perl, then whole seconds (BSD date has no %N).
nhc_now_ms() {
  if [ -n "${EPOCHREALTIME:-}" ]; then
    local s="${EPOCHREALTIME%[.,]*}" f="${EPOCHREALTIME#*[.,]}"
    echo $(( s * 1000 + 10#${f:0:3} ))
  elif command -v perl >/dev/null 2>&1; then
    perl -MTime::HiRes=time -e 'print int(time()*1000)'
  else
    echo $(( $(date +%s) * 1000 ))
  fi
}

# require_tool <bin> — exit 0 when present. The caller records the SKIP row.
require_tool() {
  command -v "$1" >/dev/null 2>&1
}

# run_bounded <seconds> <cmd...> — run cmd, killing it after <seconds>.
# macOS ships no `timeout`, and `dns-sd -B` never exits on its own. The killer
# subshell's output is detached from the caller's stdout; otherwise a
# $(run_bounded ...) capture waits for the killer's `sleep` to finish.
run_bounded() {
  local secs="$1"; shift
  "$@" &
  local cmd_pid=$!
  ( sleep "$secs"; kill -TERM "$cmd_pid" 2>/dev/null ) >/dev/null 2>&1 &
  local killer=$!
  wait "$cmd_pid" 2>/dev/null
  local rc=$?
  kill -TERM "$killer" 2>/dev/null
  wait "$killer" 2>/dev/null
  return "$rc"
}

# nhc_tcp_open <host> <port> [secs] — exit 0 when a TCP connect succeeds.
# The fallback when nmap is absent; one connect, no payload. NHC_TCP_PROBE names
# a command to run instead (`<cmd> <host> <port>`); the tests set it, because
# /dev/tcp is a bash builtin that no stub on PATH can shadow.
nhc_tcp_open() {
  if [ -n "${NHC_TCP_PROBE:-}" ]; then
    "$NHC_TCP_PROBE" "$1" "$2"
    return
  fi
  # shellcheck disable=SC2016  # $1/$2 expand in the child shell, not here
  run_bounded "${3:-2}" bash -c 'exec 3<>"/dev/tcp/$1/$2"' _ "$1" "$2" 2>/dev/null
}

# --- Records -----------------------------------------------------------------
#
# One row per check, fields separated by ASCII 0x1f (unit separator). A tab
# would collapse empty fields: tab is IFS whitespace for `read`.
# Fields in $NHC_RECORDS:
#   dimension id status value unit threshold threshold_source tool egress valid
#   duration_ms message remediation
# status: OK | WARN | ERROR | INFO | SKIP. egress: comma-separated hosts, or "".

nhc_clean_field() { tr '\t\n\r\037' '    ' <<<"$1" | sed 's/[[:space:]]*$//'; }

# nhc_record <dim> <id> <status> <value> <unit> <threshold> <source> <tool>
#            <egress> <valid> <duration_ms> <message> [remediation]
# A WARN/ERROR on a check whose preconditions failed (valid=false) is recorded
# as INFO: a VPN-held route or a busy link makes the number meaningless, not bad.
nhc_record() {
  local rec_status="$3" rec_valid="${10}" rec_msg="${12}"
  if [ "$rec_valid" = false ]; then
    case "$rec_status" in
      WARN|ERROR) rec_msg="invalid (${NHC_INVALID_REASON:-precondition}); would be ${rec_status}: ${rec_msg}"; rec_status=INFO ;;
    esac
  fi
  local row="" fld
  for fld in "$1" "$2" "$rec_status" "$4" "$5" "$6" "$7" "$8" "$9" "$rec_valid" "${11}" "$rec_msg" "${13:-}"; do
    row="${row}$(nhc_clean_field "$fld")"$'\x1f'
  done
  printf '%s\n' "${row%$'\x1f'}" >> "$NHC_RECORDS"
}

# nhc_skip <dim> <id> <reason> [tool]
nhc_skip() {
  nhc_record "$1" "$2" SKIP "" "" "" "" "${4:-none}" "" true 0 "$3" ""
}

# nhc_validity <dim> — "false" when the run's preconditions invalidate perf or
# latency numbers (VPN holds the default route, or the link was busy).
nhc_validity() {
  case "$1" in
    perf|latency)
      if [ "${VPN:-false}" = true ] || [ "${BG_LOAD_HIGH:-false}" = true ]; then
        echo false; return
      fi ;;
  esac
  echo true
}

# nhc_worse <a> <b> — the worse of two OK/WARN/ERROR values
nhc_worse() {
  case "$1:$2" in
    ERROR:*|*:ERROR) echo ERROR ;;
    WARN:*|*:WARN) echo WARN ;;
    *) echo OK ;;
  esac
}

# nhc_key <id> — "lat.gateway_idle" -> "LAT_GATEWAY_IDLE"
nhc_key() { tr '[:lower:].-' '[:upper:]__' <<<"$1"; }

# nhc_emit_dimension <dim> <TITLE> — print this dimension's section from the
# records and return 1 when any row is ERROR. SKIP rows become INFO
# TYPE=skipped issue rows; INFO rows stay INFO; neither raises STATUS.
nhc_emit_dimension() {
  local want_dim="$1" title="$2" dim_status=OK rows="" n_checks=0
  local d id st val unit msg rem key
  echo "=== NETWORK HEALTH ${title} ==="
  echo "DIMENSION=${want_dim}"
  echo "PLATFORM=${NHC_OS:-unknown}"
  echo "TIER=${NHC_TIER}"
  while IFS=$'\x1f' read -r d id st val unit _ _ _ _ _ _ msg rem; do
    [ "$d" = "$want_dim" ] || continue
    n_checks=$((n_checks + 1))
    key=$(nhc_key "$id")
    echo "${key}=${st}"
    [ -n "$val" ] && echo "${key}_VALUE=${val}${unit:+ ${unit}}"
    case "$st" in
      OK) ;;
      WARN|ERROR)
        dim_status=$(nhc_worse "$dim_status" "$st")
        [ -n "$rem" ] && echo "${key}_HINT=${rem}"
        rows="${rows}  - SEVERITY=${st} TYPE=${id} MSG=${msg}"$'\n' ;;
      INFO) rows="${rows}  - SEVERITY=INFO TYPE=${id} MSG=${msg}"$'\n' ;;
      SKIP) rows="${rows}  - SEVERITY=INFO TYPE=skipped CHECK=${id} MSG=${msg}"$'\n' ;;
    esac
  done < "$NHC_RECORDS"
  echo "CHECK_COUNT=${n_checks}"
  emit_summary "$dim_status" "$rows"
  echo "=== END NETWORK HEALTH ${title} ==="
  [ "$dim_status" = ERROR ] && return 1
  return 0
}

# nhc_dim_selected <dim> — honour --only
nhc_dim_selected() {
  [ -z "$NHC_ONLY" ] && return 0
  case ",${NHC_ONLY}," in *",$1,"*) return 0 ;; esac
  return 1
}

# nhc_check_init <dim> "$@" — shared prologue for check-<dim>.sh. Parses
# options, detects the OS, resolves tools, and loads passive state (collecting
# it when the script runs on its own).
nhc_check_init() {
  shift  # the dimension name; each script keeps its own copy in D
  nhc_parse_opts "$@"
  NHC_OS="${NHC_OS:-$(nhc_detect_os)}"
  export NHC_OS
  if [ -z "${NHC_RECORDS:-}" ]; then
    NHC_OWN_TMP=$(mktemp -d "${TMPDIR:-/tmp}/nhc.XXXXXX") || { echo "ERROR: mktemp failed" >&2; exit 2; }
    NHC_RUN_DIR="$NHC_OWN_TMP"
    NHC_RECORDS="${NHC_RUN_DIR}/records.tsv"
    : > "$NHC_RECORDS"
    export NHC_RUN_DIR NHC_RECORDS
    trap 'rm -rf "$NHC_OWN_TMP"' EXIT
  fi
  nhc_resolve_tools
  # shellcheck disable=SC1091
  source "${NHC_LIB_DIR}/state.sh"
  nhc_load_state
}

# nhc_unsupported_platform <dim> — the single INFO row a Windows/other host gets
nhc_unsupported_platform() {
  nhc_record "$1" "$1.platform" INFO "$(uname -s 2>/dev/null)" "" "" "" none "" true 0 \
    "unsupported platform: v1 covers macOS and Linux" ""
}

# nhc_probe_stats <host> <count> [interval_ms] — ICMP echo series through the
# latency ladder (fping, else ping); prints nhc_sample_stats keys plus TOOL=.
# fping -C writes per-probe results to stderr with "-" for a lost probe.
nhc_probe_stats() {
  local host="$1" count="$2" ival="${3:-200}" out
  case "$TOOL_latency" in
    fping)
      out=$(fping -C "$count" -p "$ival" -q "$host" 2>&1 >/dev/null)
      nhc_parse_fping_samples "$host" <<<"$out" | nhc_sample_stats "$count" ;;
    ping)
      out=$(ping -c "$count" -i 0.2 "$host" 2>/dev/null)
      nhc_parse_ping_samples <<<"$out" | nhc_sample_stats "$count" ;;
    *) printf 'COUNT=0\nLOST=0\nLOSS_PCT=\nMEDIAN=\nP95=\nMEAN=\nJITTER=\n' ;;
  esac
  echo "TOOL=$TOOL_latency"
}

# nhc_path_hops — "<hop> <ip> [loss_pct]" to 1.1.1.1 through the path ladder,
# run once per run directory (latency and addressing both read it)
nhc_path_hops() {
  case "$TOOL_path" in
    trip) nhc_cached path.trip run_bounded 40 trip --unprivileged --mode json --report-cycles 5 1.1.1.1 | nhc_parse_trip_json ;;
    traceroute) nhc_cached path.traceroute run_bounded 30 traceroute -n -q 1 -w 1 -m 12 1.1.1.1 | nhc_parse_traceroute ;;
  esac
}

# nhc_wifi_kv — WIFI_* keys for the active interface, read once per run into
# $NHC_RUN_DIR/wifi.kv (quality and security both grade it). macOS reads
# system_profiler (~5 s, unprivileged; SSID/BSSID are redacted without
# Location Services). Linux reads iw, /proc/net/wireless and nmcli's cached
# scan list (no rescan).
nhc_wifi_kv() {
  local kv_file="${NHC_RUN_DIR}/wifi.kv"
  if [ ! -f "$kv_file" ]; then
    if [ "${MEDIUM:-}" != wifi ]; then
      echo "WIFI_PRESENT=no" > "$kv_file"
    elif [ "$NHC_OS" = macos ]; then
      if [ "$TOOL_json" = none ]; then
        echo "WIFI_PRESENT=unknown" > "$kv_file"
      else
        system_profiler SPAirPortDataType -json 2>/dev/null | nhc_parse_sp_wifi "$IFACE" > "$kv_file"
      fi
    else
      {
        iw dev "$IFACE" link 2>/dev/null | nhc_parse_iw_link
        echo "WIFI_NOISE=$(nhc_parse_proc_wireless_noise "$IFACE" < "$NHC_PROC_WIRELESS" 2>/dev/null)"
        if command -v nmcli >/dev/null 2>&1; then
          local scan cur_chan
          scan=$(nmcli -t -f IN-USE,CHAN,SECURITY dev wifi list --rescan no 2>/dev/null)
          cur_chan=$(awk -F: '$1 == "*" { print $2; exit }' <<<"$scan")
          echo "WIFI_CHANNEL=$cur_chan"
          echo "WIFI_SECURITY=$(awk -F: '$1 == "*" { print tolower($3); exit }' <<<"$scan" | tr ' ' '_')"
          echo "WIFI_COCHANNEL=$(awk -F: -v c="$cur_chan" '$1 != "*" && $2 == c && c != "" { n++ } END { print n + 0 }' <<<"$scan")"
          echo "WIFI_OPEN_NEARBY=$(awk -F: '$1 != "*" && ($3 == "" || $3 == "--" || $3 ~ /WEP/) { n++ } END { print n + 0 }' <<<"$scan")"
        fi
      } > "$kv_file"
    fi
  fi
  cat "$kv_file"
}

# nhc_kv <key> <kv-text> — value of KEY= in a KEY=VALUE block
nhc_kv() { sed -n "s/^$1=//p" <<<"$2" | head -n1; }

# nhc_band <value> <ok_below> <warn_below> — OK|WARN|ERROR for lower-is-better
nhc_band() {
  awk -v v="$1" -v a="$2" -v b="$3" 'BEGIN { if (v < a) print "OK"; else if (v < b) print "WARN"; else print "ERROR" }'
}
# nhc_band_hib <value> <ok_at_least> <warn_at_least> — higher-is-better
nhc_band_hib() {
  awk -v v="$1" -v a="$2" -v b="$3" 'BEGIN { if (v >= a) print "OK"; else if (v >= b) print "WARN"; else print "ERROR" }'
}

# nhc_cached <name> <cmd...> — run once per run directory and replay after.
# Lets perf and latency share one networkQuality run, and security and quality
# share one system_profiler read.
nhc_cached() {
  local cache_name="$1"; shift
  local cache_file="${NHC_RUN_DIR}/cache.${cache_name}"
  if [ ! -f "$cache_file" ]; then
    "$@" > "$cache_file" 2>/dev/null
    echo $? > "${cache_file}.rc"
  fi
  cat "$cache_file"
  return "$(cat "${cache_file}.rc" 2>/dev/null || echo 1)"
}
