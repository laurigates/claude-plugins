#!/usr/bin/env bash
# shellcheck disable=SC1090,SC2154  # sourced library: NHC_* and state keys come from the caller
# lib/baseline.sh — per-network baseline of security facts.
#
# Key: NETWORK_ID = hash(gateway MAC + DHCP server id + subnet). macOS redacts
# the SSID/BSSID without Location Services and randomizes the host's own MAC,
# so neither can identify the network. The baseline holds a device inventory,
# the gateway MAC and DNS resolvers: it is private data. It is written 0600
# under a 0700 directory in the user's cache, never under the repository.

nhc_cache_root() { echo "${XDG_CACHE_HOME:-$HOME/.cache}/network-health-check"; }

nhc_baseline_file() { echo "$(nhc_cache_root)/${NETWORK_ID}/baseline.env"; }

# nhc_sorted_csv — words on stdin -> sorted, de-duplicated, comma separated
nhc_sorted_csv() { tr ',' ' ' | tr ' ' '\n' | sed '/^$/d' | sort -u | paste -sd, -; }

# nhc_current_facts — the facts this run observed, as KEY=%q lines
nhc_current_facts() {
  local inventory=""
  if [ -s "${NEIGHBORS_FILE:-/nonexistent}" ]; then
    # Randomized (locally administered) MACs rotate by design; counting them as
    # new devices would WARN on every phone that rejoins.
    inventory=$(while read -r _ nb_mac _; do
      nhc_mac_is_laa "$nb_mac" || echo "$nb_mac"
    done < "$NEIGHBORS_FILE" | nhc_sorted_csv)
  fi
  printf '%s=%q\n' GATEWAY_MAC "${GATEWAY_MAC:-}"
  printf '%s=%q\n' DHCP_SERVER "${DHCP_SERVER:-}"
  printf '%s=%q\n' SUBNET "${SUBNET:-}"
  printf '%s=%q\n' RESOLVERS "$(nhc_sorted_csv <<<"${RESOLVERS:-}")"
  printf '%s=%q\n' RA_ROUTERS "$(nhc_sorted_csv <<<"${RA_ROUTERS:-}")"
  printf '%s=%q\n' INVENTORY "$inventory"
  if [ -f "${NHC_RUN_DIR}/facts.extra" ]; then
    cat "${NHC_RUN_DIR}/facts.extra"
  fi
}

# nhc_baseline_sibling — path of another network's baseline with the same
# subnet but a different gateway MAC, or nothing. The gateway MAC is part of
# NETWORK_ID, so a changed MAC (a new router, or ARP spoofing of the gateway IP)
# arrives as an unknown network; this lookup is what turns it into a
# gateway-MAC change instead of a silent "first run".
#
# The DHCP server id only rules a candidate out when both sides know it and
# they differ. It is empty on a static address and on Linux without nmcli
# (systemd-networkd, dhclient), and requiring it there would let a changed
# gateway MAC pass as a new network. A candidate whose DHCP server matches
# wins over one where either side is unknown.
nhc_baseline_sibling() {
  local cand c_subnet c_dhcp c_gw fallback=""
  [ -n "${SUBNET:-}" ] || return 0
  for cand in "$(nhc_cache_root)"/*/baseline.env; do
    [ -f "$cand" ] || continue
    [ "$cand" = "$(nhc_baseline_file)" ] && continue
    c_subnet=$( (source "$cand"; echo "${SUBNET:-}") 2>/dev/null)
    c_dhcp=$( (source "$cand"; echo "${DHCP_SERVER:-}") 2>/dev/null)
    c_gw=$( (source "$cand"; echo "${GATEWAY_MAC:-}") 2>/dev/null)
    if [ "$c_subnet" != "$SUBNET" ] || [ "$c_gw" = "${GATEWAY_MAC:-}" ]; then continue; fi
    if [ -n "${DHCP_SERVER:-}" ] && [ "$c_dhcp" = "$DHCP_SERVER" ]; then
      echo "$cand"
      return 0
    fi
    if [ -z "${DHCP_SERVER:-}" ] || [ -z "$c_dhcp" ]; then
      [ -z "$fallback" ] && fallback="$cand"
    fi
  done
  [ -n "$fallback" ] && echo "$fallback"
  return 0
}

# nhc_baseline_dhcp_changed — path of a baseline with the same gateway MAC and
# subnet but another DHCP server id (both known), or nothing. With several, the
# newest: every matching run touches its baseline, so that is the last one used. The id is part of
# NETWORK_ID, so without this lookup a rogue or replaced DHCP server arrives as
# an unknown network and its facts become the baseline of a silent "first run".
# Another subnet behind the same gateway MAC is a different network (guest
# Wi-Fi, a VLAN) and does not match.
nhc_baseline_dhcp_changed() {
  local cand c_subnet c_dhcp c_gw found=""
  [ -n "${SUBNET:-}" ] && [ -n "${DHCP_SERVER:-}" ] && [ -n "${GATEWAY_MAC:-}" ] || return 0
  for cand in "$(nhc_cache_root)"/*/baseline.env; do
    [ -f "$cand" ] || continue
    c_subnet=$( (source "$cand"; echo "${SUBNET:-}") 2>/dev/null)
    c_dhcp=$( (source "$cand"; echo "${DHCP_SERVER:-}") 2>/dev/null)
    c_gw=$( (source "$cand"; echo "${GATEWAY_MAC:-}") 2>/dev/null)
    if [ "$c_gw" = "$GATEWAY_MAC" ] && [ "$c_subnet" = "$SUBNET" ] \
      && [ -n "$c_dhcp" ] && [ "$c_dhcp" != "$DHCP_SERVER" ]; then
      if [ -z "$found" ] || [ "$cand" -nt "$found" ]; then found="$cand"; fi
    fi
  done
  [ -n "$found" ] && echo "$found"
  return 0
}

# nhc_baseline_subnet_known — succeeds when a stored network with another
# gateway MAC uses this subnet. A network that differs in both gateway MAC and
# DHCP server is either another site with the same addressing or a rogue router
# serving both; the first-run message says so, since nothing can tell them apart.
nhc_baseline_subnet_known() {
  local cand c_subnet c_gw
  [ -n "${SUBNET:-}" ] || return 1
  for cand in "$(nhc_cache_root)"/*/baseline.env; do
    [ -f "$cand" ] || continue
    c_subnet=$( (source "$cand"; echo "${SUBNET:-}") 2>/dev/null)
    c_gw=$( (source "$cand"; echo "${GATEWAY_MAC:-}") 2>/dev/null)
    [ "$c_subnet" = "$SUBNET" ] && [ "$c_gw" != "${GATEWAY_MAC:-}" ] && return 0
  done
  return 1
}

# nhc_baseline_write <facts-file> — atomically replace the baseline
nhc_baseline_write() {
  local facts="$1" target dir_name
  target=$(nhc_baseline_file)
  dir_name=$(dirname "$target")
  ( umask 077; mkdir -p "$dir_name" ) || return 1
  chmod 700 "$dir_name" "$(nhc_cache_root)" 2>/dev/null
  ( umask 077; cp "$facts" "${target}.tmp" && mv "${target}.tmp" "$target" ) || return 1
  chmod 600 "$target" 2>/dev/null
}

# nhc_baseline_add_missing <facts-file> — add keys the baseline lacks (e.g.
# GATEWAY_OPEN_PORTS on the first standard-tier run) without touching the rest
nhc_baseline_add_missing() {
  local facts="$1" target key line
  target=$(nhc_baseline_file)
  while IFS= read -r line; do
    key="${line%%=*}"
    grep -q "^${key}=" "$target" 2>/dev/null || printf '%s\n' "$line" >> "$target"
  done < "$facts"
}

# nhc_baseline_diff <baseline-file> <facts-file> — prints, for every key both
# files carry with a non-empty baseline value:
#   CHANGED <KEY> <old> <new>       for exact-match security facts
#   NEW_DEVICES <mac,mac>           inventory entries absent from the baseline
# The gateway MAC, DHCP server id and subnet are not compared here: they form
# NETWORK_ID, so they are equal whenever this network's baseline was found.
nhc_baseline_diff() {
  local base_file="$1" facts_file="$2" key old_val new_val
  for key in RESOLVERS RA_ROUTERS GATEWAY_OPEN_PORTS; do
    old_val=$( (source "$base_file"; eval "echo \"\${$key:-}\"") 2>/dev/null)
    new_val=$( (source "$facts_file"; eval "echo \"\${$key:-}\"") 2>/dev/null)
    [ -z "$old_val" ] && continue
    if ! grep -q "^${key}=" "$facts_file"; then continue; fi
    [ "$old_val" != "$new_val" ] && echo "CHANGED ${key} ${old_val} ${new_val:-<none>}"
  done
  old_val=$( (source "$base_file"; echo "${INVENTORY:-}") 2>/dev/null)
  new_val=$( (source "$facts_file"; echo "${INVENTORY:-}") 2>/dev/null)
  if [ -n "$new_val" ]; then
    local fresh
    fresh=$(comm -13 <(tr ',' '\n' <<<"$old_val" | sed '/^$/d' | sort -u) <(tr ',' '\n' <<<"$new_val" | sed '/^$/d' | sort -u) | paste -sd, -)
    [ -n "$fresh" ] && echo "NEW_DEVICES ${fresh}"
  fi
  return 0
}
