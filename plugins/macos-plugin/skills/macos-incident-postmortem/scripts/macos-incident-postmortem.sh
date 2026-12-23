#!/usr/bin/env bash
# macOS Incident Postmortem — deterministic signal gathering + reboot/hang classifier.
#
# Extracts the mechanical procedure of the macos-incident-postmortem skill
# (issue #1557): reboot-vs-hang signal detection, DiagnosticReports timeline,
# per-category report counts, CPU-event offender histogram, jetsam victim list,
# and the fixed reboot/hang decision tree. The model still reads panic
# backtraces, names suspect kexts, and writes the narrative — those are judgment,
# not procedure, and stay with the agent.
#
# Every macOS-only system probe sits behind an injectable seam so this runs
# offline on Linux CI against PLANTED fixture files:
#   --reports-dir <path>   DiagnosticReports source (repeatable). Defaults to
#                          /Library/Logs/DiagnosticReports and
#                          ~/Library/Logs/DiagnosticReports.
#   MACOS_PM_UNAME         override `uname -s` (default: real uname).
#   MACOS_PM_LAST_REBOOT   command emitting `last reboot`-style lines.
#   MACOS_PM_LAST_SHUTDOWN command emitting `last shutdown`-style lines.
#   MACOS_PM_BOOTTIME      kern.boottime unix epoch (overrides sysctl probe).
#   MACOS_PM_INCIDENT_EPOCH  unix epoch of the incident time T (optional; enables
#                            the reboot-vs-hang classifier when boottime is known).
#   MACOS_PM_WINDOW_HOURS    only reports written within this many hours of T
#                            count as evidence for the classifier (default 24).
#
# Runs under bash 3.2, the /bin/bash macOS ships: no associative arrays, and no
# expansion of a possibly-empty array under `set -u`.
#
# Emits the structured KEY=value / STATUS= convention
# (.claude/rules/structured-script-output.md).
#
# Usage:
#   macos-incident-postmortem.sh [--home-dir <path>] [--project-dir <path>]
#                                [--reports-dir <path> ...] [--verbose]
set -uo pipefail

home_dir=""
project_dir=""
verbose_mode=false
reports_dirs=()

while [ $# -gt 0 ]; do
  case "$1" in
    --home-dir) home_dir="$2"; shift 2 ;;
    --project-dir) project_dir="$2"; shift 2 ;;
    --reports-dir) reports_dirs+=("$2"); shift 2 ;;
    --verbose) verbose_mode=true; shift ;;
    *) shift ;;
  esac
done

: "${home_dir:=$HOME}"
: "${project_dir:=$(pwd)}"

# Default report sources when none injected.
if [ "${#reports_dirs[@]}" -eq 0 ]; then
  reports_dirs=(
    "/Library/Logs/DiagnosticReports"
    "${home_dir}/Library/Logs/DiagnosticReports"
  )
fi

echo "=== MACOS INCIDENT POSTMORTEM ==="

issue_count=0
check_status="OK"
issues_list=""

add_issue() {
  # $1 severity, $2 type, $3 message
  issues_list="${issues_list}  - SEVERITY=$1 TYPE=$2 MSG=$3\n"
  issue_count=$((issue_count + 1))
  case "$1" in
    ERROR) check_status="ERROR" ;;
    WARN) [ "$check_status" = "OK" ] && check_status="WARN" ;;
  esac
}

# --- Platform note (do not hard-fail offline; CI runs on Linux) -------------
host_uname="${MACOS_PM_UNAME:-$(uname -s 2>/dev/null || echo unknown)}"
echo "HOST_UNAME=${host_uname}"
if [ "$host_uname" != "Darwin" ]; then
  echo "PLATFORM=non-darwin"
  add_issue WARN non_darwin "not running on Darwin; system probes inert, scanning injected report dirs only"
fi

# --- Resolve which report dirs actually exist ------------------------------
present_dirs=()
for d in "${reports_dirs[@]}"; do
  if [ -d "$d" ]; then
    present_dirs+=("$d")
    [ "$verbose_mode" = true ] && echo "REPORTS_DIR_PRESENT=${d}"
  else
    [ "$verbose_mode" = true ] && echo "REPORTS_DIR_ABSENT=${d}"
  fi
done

echo "REPORTS_DIRS_PRESENT=${#present_dirs[@]}"

if [ "${#present_dirs[@]}" -eq 0 ]; then
  # Degrade gracefully — a missing source is a known, non-fatal state.
  echo "REPORT_COUNT=0"
  add_issue WARN no_reports_dir "no DiagnosticReports directory found; cannot reconstruct timeline from report files"
fi

# --- Category counts + CPU histogram + jetsam list -------------------------
# Walk each present dir once, classify by filename suffix.
report_total=0
panic_count=0
hang_count=0
spindump_count=0
cpu_count=0
wakeups_count=0
diskwrites_count=0
jetsam_count=0
crash_count=0
ips_count=0

# One process name per line; print_histogram turns them into counts.
cpu_offenders=""
# Victims from "name":"<proc>" lines in JetsamEvent files.
jetsam_victims=""

incident_epoch="${MACOS_PM_INCIDENT_EPOCH:-}"
window_secs=$(( ${MACOS_PM_WINDOW_HOURS:-24} * 3600 ))
# Categories with a report near T. An older report is not evidence about T.
near_panic=0
near_hang=0
near_cpu=0
near_jetsam=0

latest_panic=""
latest_panic_epoch=0
latest_hang=""
latest_hang_epoch=0

# Portable mtime epoch. GNU first: GNU `stat -f` prints filesystem details to
# stdout before it fails, while BSD `stat -c` fails with no stdout.
file_mtime_epoch() {
  stat -c '%Y' "$1" 2>/dev/null || stat -f '%m' "$1" 2>/dev/null || echo 0
}

near_incident() {  # epoch
  [ -n "$incident_epoch" ] || return 1
  local delta=$(( $1 - incident_epoch ))
  [ "$delta" -ge "-$window_secs" ] && [ "$delta" -le "$window_secs" ]
}

print_histogram() {  # newline-separated names -> rows, most frequent first
  printf '%s' "$1" | sort | uniq -c | sort -rn | while read -r cnt name; do
    echo "  - PROC=${name} COUNT=${cnt}"
  done
}

for d in ${present_dirs[@]+"${present_dirs[@]}"}; do
  while IFS= read -r f; do
    [ -f "$f" ] || continue
    base="${f##*/}"
    report_total=$((report_total + 1))
    e="$(file_mtime_epoch "$f")"
    near=0
    near_incident "$e" && near=1
    case "$base" in
      *.panic|[Pp]anic-*.ips)
        panic_count=$((panic_count + 1))
        near_panic=$((near_panic + near))
        if [ "$e" -ge "$latest_panic_epoch" ]; then
          latest_panic_epoch="$e"; latest_panic="$f"
        fi
        ;;
      *.spindump.txt)
        spindump_count=$((spindump_count + 1))
        near_hang=$((near_hang + near))
        ;;
      *.hang)
        hang_count=$((hang_count + 1))
        near_hang=$((near_hang + near))
        if [ "$e" -ge "$latest_hang_epoch" ]; then
          latest_hang_epoch="$e"; latest_hang="$f"
        fi
        ;;
      *.cpu_resource.diag)
        cpu_count=$((cpu_count + 1))
        near_cpu=$((near_cpu + near))
        # Offender = everything before the date, joined to it by '-' or '_'.
        proc="${base%.cpu_resource.diag}"
        proc="${proc%%[-_][0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]*}"
        cpu_offenders="${cpu_offenders}${proc}"$'\n'
        ;;
      *.wakeups_resource.diag)
        wakeups_count=$((wakeups_count + 1))
        ;;
      *.diskwrites_resource.diag)
        diskwrites_count=$((diskwrites_count + 1))
        ;;
      JetsamEvent-*)
        jetsam_count=$((jetsam_count + 1))
        near_jetsam=$((near_jetsam + near))
        # Collect victim process names from "name":"<proc>" occurrences.
        while IFS= read -r victim; do
          [ -n "$victim" ] || continue
          jetsam_victims="${jetsam_victims}${victim}"$'\n'
        done < <(grep -hoE '"name"[[:space:]]*:[[:space:]]*"[^"]+"' "$f" 2>/dev/null \
                   | sed -E 's/.*"name"[[:space:]]*:[[:space:]]*"([^"]+)".*/\1/')
        ;;
      *.crash)
        crash_count=$((crash_count + 1))
        ;;
      *.ips)
        ips_count=$((ips_count + 1))
        ;;
    esac
  done < <(find "$d" -type f 2>/dev/null)
done

echo "REPORT_COUNT=${report_total}"
echo "PANIC_COUNT=${panic_count}"
echo "HANG_COUNT=${hang_count}"
echo "SPINDUMP_COUNT=${spindump_count}"
echo "CPU_RESOURCE_COUNT=${cpu_count}"
echo "WAKEUPS_RESOURCE_COUNT=${wakeups_count}"
echo "DISKWRITES_RESOURCE_COUNT=${diskwrites_count}"
echo "JETSAM_COUNT=${jetsam_count}"
echo "CRASH_COUNT=${crash_count}"
echo "IPS_COUNT=${ips_count}"

[ -n "$latest_panic" ] && echo "LATEST_PANIC=${latest_panic}"
[ -n "$latest_hang" ] && echo "LATEST_HANG=${latest_hang}"

# CPU offender histogram (descending by count). One row per offender.
if [ -n "$cpu_offenders" ]; then
  echo "CPU_OFFENDERS:"
  print_histogram "$cpu_offenders"
fi

# Jetsam victim histogram (descending by count).
if [ -n "$jetsam_victims" ]; then
  echo "JETSAM_VICTIMS:"
  print_histogram "$jetsam_victims"
fi

# --- Reboot-vs-hang signal detection ---------------------------------------
# Boot time: injected epoch wins; else parse `sysctl -n kern.boottime`.
boot_epoch=""
if [ -n "${MACOS_PM_BOOTTIME:-}" ]; then
  boot_epoch="$MACOS_PM_BOOTTIME"
elif [ "$host_uname" = "Darwin" ] && command -v sysctl >/dev/null 2>&1; then
  # sysctl emits e.g. "{ sec = 1714723200, usec = 0 } Tue Apr 22 ..."
  boot_raw="$(sysctl -n kern.boottime 2>/dev/null || true)"
  boot_epoch="$(printf '%s' "$boot_raw" | sed -nE 's/.*sec = ([0-9]+).*/\1/p')"
fi
[ -n "$boot_epoch" ] && echo "BOOT_EPOCH=${boot_epoch}"

# Most-recent boot-history line, via injectable seam.
last_reboot_line=""
if [ -n "${MACOS_PM_LAST_REBOOT:-}" ]; then
  last_reboot_line="$(eval "${MACOS_PM_LAST_REBOOT}" 2>/dev/null | grep -v '^$' | head -1)"
elif [ "$host_uname" = "Darwin" ] && command -v last >/dev/null 2>&1; then
  last_reboot_line="$(last reboot 2>/dev/null | grep -v '^$' | head -1)"
fi
[ -n "$last_reboot_line" ] && echo "LAST_REBOOT=${last_reboot_line}"

last_shutdown_line=""
if [ -n "${MACOS_PM_LAST_SHUTDOWN:-}" ]; then
  last_shutdown_line="$(eval "${MACOS_PM_LAST_SHUTDOWN}" 2>/dev/null | grep -v '^$' | head -1)"
elif [ "$host_uname" = "Darwin" ] && command -v last >/dev/null 2>&1; then
  last_shutdown_line="$(last shutdown 2>/dev/null | grep -v '^$' | head -1)"
fi
[ -n "$last_shutdown_line" ] && echo "LAST_SHUTDOWN=${last_shutdown_line}"

# --- Reboot/hang classifier (pure function over gathered signals) ----------
# Only classify when we have both the incident time T and the boot epoch — the
# two facts the decision tree turns on. Otherwise report UNKNOWN and let the
# model gather more.
classification="UNKNOWN"
classification_reason="insufficient signals (need incident epoch + boot epoch)"

[ -n "$incident_epoch" ] && echo "INCIDENT_EPOCH=${incident_epoch}"

if [ -n "$incident_epoch" ] && [ -n "$boot_epoch" ]; then
  if [ "$boot_epoch" -ge "$incident_epoch" ]; then
    # Machine booted at or after the incident → a reboot happened around T.
    if [ "$near_panic" -gt 0 ]; then
      classification="REBOOT_PANIC"
      classification_reason="boot at/after T and >=1 panic report near T"
    else
      classification="REBOOT_NO_PANIC"
      classification_reason="boot at/after T, no panic report near T (restart, watchdog, forced power-off or power loss)"
    fi
  else
    # Boot predates the incident → the kernel never reset; it was a hang.
    if [ "$near_hang" -gt 0 ]; then
      classification="HANG_UI"
      classification_reason="boot before T with hang/spindump report near T (UI thread hang)"
    elif [ "$near_cpu" -gt 0 ]; then
      classification="HANG_CPU"
      classification_reason="boot before T with cpu_resource report near T (daemon CPU storm)"
    elif [ "$near_jetsam" -gt 0 ]; then
      classification="HANG_JETSAM"
      classification_reason="boot before T with jetsam event near T (memory-pressure kill)"
    else
      classification="HANG_UNEXPLAINED"
      classification_reason="boot before T, no hang/cpu/jetsam report near T (the machine did not reset; read the unified log around T)"
    fi
  fi
fi

echo "CLASSIFICATION=${classification}"
echo "CLASSIFICATION_REASON=${classification_reason}"

# --- Trailer ----------------------------------------------------------------
echo "STATUS=${check_status}"
echo "ISSUE_COUNT=${issue_count}"
if [ -n "$issues_list" ]; then
  echo "ISSUES:"
  echo -e "$issues_list" | sed '/^$/d'
fi
echo "=== END MACOS INCIDENT POSTMORTEM ==="

# Exit 0 on OK/WARN, 1 on ERROR.
[ "$check_status" = "ERROR" ] && exit 1
exit 0
