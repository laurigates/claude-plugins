#!/usr/bin/env bash
# shellcheck disable=SC1090,SC2154  # sourced library: NHC_* and state keys come from the caller
# lib/tools.sh — capability resolver with a fallback ladder per capability.
#
# nhc_resolve_tools sets TOOL_<cap>=<bin>|none for every capability and prints
# nothing; nhc_print_tools prints the TOOL_<cap>= and TOOL_<cap>_VERSION= lines.
# A capability whose ladder is empty resolves to `none`, and the check that
# needs it records a SKIP row with an install hint. Nothing is installed here.
#
# Ladders (first present wins):
#   latency   fping -> ping
#   dns       dig
#   dot       doggo -> curl (DoH) + bash /dev/tcp connect to :853
#   rpm       networkQuality (macOS) -> mach -> cloudflare-speed-cli
#   path      trip --unprivileged (macOS, with jq) -> traceroute
#   tls       tlsx -> openssl
#   http      oha (+jq) -> curl
#   scan      nmap -> bash /dev/tcp connect
#   lan       iperf3
#   mdns      dns-sd (macOS) -> avahi-browse (Linux)
#   json      jq

nhc_first_tool() {
  local cand
  for cand in "$@"; do
    if command -v "$cand" >/dev/null 2>&1; then
      echo "$cand"
      return 0
    fi
  done
  echo none
  return 1
}

nhc_resolve_tools() {
  TOOL_latency=$(nhc_first_tool fping ping)
  TOOL_dns=$(nhc_first_tool dig)
  TOOL_dot=$(nhc_first_tool doggo curl)
  if [ "${NHC_OS:-}" = macos ]; then
    TOOL_rpm=$(nhc_first_tool networkQuality mach cloudflare-speed-cli)
    TOOL_mdns=$(nhc_first_tool dns-sd)
  else
    TOOL_rpm=$(nhc_first_tool mach cloudflare-speed-cli)
    TOOL_mdns=$(nhc_first_tool avahi-browse)
  fi
  TOOL_json=$(nhc_first_tool jq)
  # trippy traces unprivileged on macOS (--unprivileged); its JSON report needs
  # jq. On Linux it needs CAP_NET_RAW, so it is a printed --privileged command.
  if [ "${NHC_OS:-}" = macos ] && [ "$TOOL_json" != none ]; then
    TOOL_path=$(nhc_first_tool trip traceroute)
  else
    TOOL_path=$(nhc_first_tool traceroute)
  fi
  TOOL_tls=$(nhc_first_tool tlsx openssl)
  if [ "$TOOL_json" != none ]; then
    TOOL_http=$(nhc_first_tool oha curl)
  else
    TOOL_http=$(nhc_first_tool curl)
  fi
  TOOL_scan=$(nhc_first_tool nmap)
  [ "$TOOL_scan" = none ] && TOOL_scan=bash-tcp
  TOOL_lan=$(nhc_first_tool iperf3)
  TOOL_curl=$(nhc_first_tool curl)
  export TOOL_latency TOOL_dns TOOL_dot TOOL_rpm TOOL_mdns TOOL_path TOOL_tls \
    TOOL_json TOOL_http TOOL_scan TOOL_lan TOOL_curl
}

# nhc_tool_version <bin> — first version-looking token, or "unknown"
nhc_tool_version() {
  local bin_name="$1" out=""
  case "$bin_name" in
    none|bash-tcp) echo "-"; return ;;
    fping) out=$(fping -v 2>&1) ;;
    dig) out=$(dig -v 2>&1) ;;
    nmap) out=$(nmap --version 2>&1) ;;
    openssl) out=$(openssl version 2>&1) ;;
    curl) out=$(curl --version 2>&1) ;;
    doggo|oha|jq|iperf3|mach|cloudflare-speed-cli|trip) out=$("$bin_name" --version 2>&1) ;;
    tlsx) out=$(tlsx -version 2>&1) ;;
    traceroute|ping|networkQuality|dns-sd|avahi-browse) echo os; return ;;
    *) echo unknown; return ;;
  esac
  out=$(grep -Eo '[0-9]+\.[0-9]+(\.[0-9]+)?' <<<"$out" | head -n1)
  echo "${out:-unknown}"
}

nhc_print_tools() {
  local cap bin_name
  for cap in latency dns dot rpm path tls http scan lan mdns json; do
    bin_name=$(eval "echo \"\${TOOL_${cap}:-none}\"")
    echo "TOOL_$(tr '[:lower:]' '[:upper:]' <<<"$cap")=${bin_name}"
    echo "TOOL_$(tr '[:lower:]' '[:upper:]' <<<"$cap")_VERSION=$(nhc_tool_version "$bin_name")"
  done
}

# Install hints in mise -> aqua -> brew order; printed, never run.
nhc_install_hint() {
  case "$1" in
    fping) echo "brew install fping (Linux: apt install fping)" ;;
    dig) echo "Linux: apt install dnsutils / dnf install bind-utils" ;;
    nmap) echo "brew install nmap (Linux: apt install nmap)" ;;
    iperf3) echo "mise use -g aqua:esnet/iperf (or brew install iperf3)" ;;
    jq) echo "mise use -g aqua:jqlang/jq" ;;
    traceroute) echo "Linux: apt install traceroute" ;;
    rpm) echo "Linux: install cloudflare/networkquality-rs (mach) or cloudflare-speed-cli" ;;
    *) echo "install $1" ;;
  esac
}
