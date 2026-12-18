#!/usr/bin/env bash
# shellcheck disable=SC1090,SC2154  # NHC_*/TOOL_* and state keys are assigned in sourced lib/ files and the state env
# check-dns.sh — resolver configuration, NXDOMAIN rewriting, DNSSEC validation
# (two independent broken-signature oracles), transparent DNS interception,
# DoT/DoH reachability; deep tier adds rebinding protection.
#
# Every configured resolver is tested, IPv4 and IPv6: a v6 resolver that does
# not validate goes unnoticed when only the first v4 address is queried.
#
# Usage: check-dns.sh [run.sh options]
# Egress: lookups of public test names through the configured resolvers;
#         1.1.1.1, 9.9.9.9 and cloudflare-dns.com directly. --no-external
#         skips every check that resolves a public name.
# Exit: 0 OK/WARN, 1 ERROR, 2 usage error.
#
# set -u only: a diagnostic must reach every check even when one probe fails.
set -u

# shellcheck disable=SC1091
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
nhc_check_init dns "$@"
D=dns

if [ "$NHC_OS" = unsupported ]; then
  nhc_unsupported_platform "$D"
  nhc_emit_dimension "$D" DNS; exit $?
fi

# nhc_dig_status <server> <name> [type] [extra...] -> "<STATUS> <flags> <answer-count>"
nhc_dig_status() {
  local srv="$1" qname="$2" qtype="${3:-A}"; shift 3 2>/dev/null || shift $#
  dig @"$srv" "$qname" "$qtype" +tries=1 +time=2 "$@" 2>/dev/null | awk '
    /->>HEADER<<-/ { for (i = 1; i <= NF; i++) if ($i == "status:") { s = $(i + 1); sub(/,$/, "", s) } }
    /^;; flags:/ { f = $0; sub(/^;; flags: /, "", f); sub(/;.*/, "", f); gsub(/ /, ",", f)
                   for (i = 1; i <= NF; i++) if ($i == "ANSWER:") { a = $(i + 1); sub(/,$/, "", a) } }
    END { print (s == "" ? "NOANSWER" : s), (f == "" ? "-" : f), (a == "" ? 0 : a) }'
}

RES_LIST="${RESOLVERS:-}"

# dns.config
if [ -z "$RES_LIST" ]; then
  nhc_record "$D" dns.config ERROR "" "" "at least one resolver" "RFC 2131/2132" "$( [ "$NHC_OS" = macos ] && echo scutil || echo resolvectl)" "" true 0 \
    "no DNS resolver configured" "check DHCP or the manual DNS setting"
else
  classes=""
  for r in $RES_LIST; do classes="${classes:+$classes, }${r} ($(nhc_ip_class "$r"))"; done
  st=OK; msg="resolvers: ${classes}"
  if [ -n "${DHCP_DNS:-}" ]; then
    v4_got=$(tr ' ' '\n' <<<"$RES_LIST" | sed '/^$/d' | grep -v ':' | sort -u | paste -sd, -)
    want=$(tr ' ' '\n' <<<"$DHCP_DNS" | sed '/^$/d' | sort -u | paste -sd, -)
    if [ -n "$v4_got" ] && [ "$v4_got" != "$want" ]; then
      st=WARN; msg="${msg}; differs from the DHCP-offered ${want} (manual override, VPN or profile)"
    fi
  fi
  nhc_record "$D" dns.config "$st" "$(tr ' ' ',' <<<"$RES_LIST")" "" "matches DHCP offer; changes vs baseline are graded in anomalies" "NSA Best Practices for Securing Your Home Network (2023)" \
    "$( [ "$NHC_OS" = macos ] && echo scutil || echo resolvectl)" "" true 0 "$msg" "confirm the override is intended; DNSChanger-class malware rewrites resolvers"
fi

if [ "$TOOL_dns" = none ]; then
  for cid in dns.nxdomain_hijack dns.dnssec_validation dns.interception; do
    nhc_skip "$D" "$cid" "no dig ($(nhc_install_hint dig))"
  done
elif ! nhc_external_allowed; then
  for cid in dns.nxdomain_hijack dns.dnssec_validation dns.interception dns.encrypted_availability; do
    nhc_skip "$D" "$cid" "--no-external (resolves public test names)"
  done
elif [ -z "$RES_LIST" ]; then
  nhc_skip "$D" dns.nxdomain_hijack "no resolver"
  nhc_skip "$D" dns.dnssec_validation "no resolver"
else
  # dns.nxdomain_hijack — a random .com label and an RFC 6761 .invalid name
  t0=$(nhc_now_ms); st=OK; bad=""
  rand_label=$(printf 'nhc-%04x%04x%04x' "$RANDOM" "$RANDOM" "$RANDOM")
  for r in $RES_LIST; do
    for qn in "${rand_label}.com" "${rand_label}.invalid"; do
      read -r rs _ ra <<<"$(nhc_dig_status "$r" "$qn" A)"
      if [ "$rs" = NOERROR ] && [ "${ra:-0}" -gt 0 ]; then st=ERROR; bad="${bad:+$bad, }${r} answers ${qn}"; fi
    done
  done
  dur=$(( $(nhc_now_ms) - t0 ))
  nhc_record "$D" dns.nxdomain_hijack "$st" "$( [ "$st" = OK ] && echo NXDOMAIN || echo rewritten)" "" "NXDOMAIN for non-existent names" "RFC 6761 (.invalid); RFC 8020" dig "via-resolver:<random>.com,via-resolver:<random>.invalid" true "$dur" \
    "$( [ "$st" = OK ] && echo "every resolver returns NXDOMAIN for non-existent names" || echo "NXDOMAIN rewriting: $bad")" \
    "turn off the ISP/router 'search assist' or switch resolver"

  # dns.dnssec_validation — two independent broken-signature zones (Comcast's
  # dnssec-failed.org, CZ.NIC's rhybar.cz) must SERVFAIL, a signed zone must set AD
  t0=$(nhc_now_ms); st=OK; notes=""; no_val=""; disagree=""; n_valid=0
  for r in $RES_LIST; do
    read -r s1 _ _ <<<"$(nhc_dig_status "$r" dnssec-failed.org A +dnssec)"
    read -r s2 _ _ <<<"$(nhc_dig_status "$r" rhybar.cz A +dnssec)"
    read -r sg fg _ <<<"$(nhc_dig_status "$r" isc.org A +dnssec)"
    if [ "$s1" = SERVFAIL ] && [ "$s2" = SERVFAIL ] && [[ ",$fg," == *",ad,"* ]]; then
      notes="${notes:+$notes; }${r} validates"; n_valid=$((n_valid + 1))
    elif [ "$s1" = NOERROR ] && [ "$s2" = NOERROR ]; then
      no_val="${no_val:+$no_val, }${r}"
    elif [ "$s1" = NOANSWER ] && [ "$s2" = NOANSWER ]; then
      notes="${notes:+$notes; }${r} did not answer"
    else
      disagree="${disagree:+$disagree, }${r} (dnssec-failed.org ${s1}, rhybar.cz ${s2}, isc.org ${sg}/${fg})"
    fi
  done
  dur=$(( $(nhc_now_ms) - t0 ))
  if [ -n "$no_val" ]; then
    nhc_record "$D" dns.dnssec_validation WARN "no" "" "both broken zones SERVFAIL and a signed zone sets AD" "RFC 4033-4035" dig "via-resolver:dnssec-failed.org,via-resolver:rhybar.cz,via-resolver:isc.org" true "$dur" \
      "resolver(s) not validating DNSSEC: ${no_val}${notes:+; $notes}" "enable DNSSEC validation on the router's resolver (Unbound/dnsmasq) or use a validating upstream"
  elif [ -n "$disagree" ]; then
    nhc_record "$D" dns.dnssec_validation INFO "inconclusive" "" "both oracles must agree" "RFC 4033-4035" dig "via-resolver:dnssec-failed.org,via-resolver:rhybar.cz,via-resolver:isc.org" false "$dur" \
      "oracles disagree: ${disagree}; a test zone may have changed" "check the zones by hand with dns-tools"
  elif [ "$n_valid" -eq 0 ]; then
    # OK needs at least one observed validation: a resolver that answers
    # neither oracle has shown nothing either way.
    nhc_record "$D" dns.dnssec_validation INFO "inconclusive" "" "both broken zones SERVFAIL and a signed zone sets AD" "RFC 4033-4035" dig "via-resolver:dnssec-failed.org,via-resolver:rhybar.cz,via-resolver:isc.org" false "$dur" \
      "no resolver answered the DNSSEC oracle queries${notes:+: $notes}" "check that the resolvers answer at all (dns-tools), then re-run"
  else
    nhc_record "$D" dns.dnssec_validation OK "yes" "" "both broken zones SERVFAIL and a signed zone sets AD" "RFC 4033-4035" dig "via-resolver:dnssec-failed.org,via-resolver:rhybar.cz,via-resolver:isc.org" true "$dur" \
      "${notes}" ""
  fi

  # dns.interception — resolver identity from two anycast operators. A
  # transparent redirect answers both from the same local box.
  t0=$(nhc_now_ms)
  id_cf=$(dig @1.1.1.1 id.server CH TXT +short +tries=1 +time=2 2>/dev/null | tr -d '"' | head -n1)
  id_q9=$(dig @9.9.9.9 id.server CH TXT +short +tries=1 +time=2 2>/dev/null | tr -d '"' | head -n1)
  dur=$(( $(nhc_now_ms) - t0 ))
  if [ -n "$id_cf" ] && [ -n "$id_q9" ] && [ "$id_cf" != "$id_q9" ]; then
    nhc_record "$D" dns.interception OK "no" "" "each operator answers with its own identity" "standard resolver-identity technique" dig "1.1.1.1,9.9.9.9" true "$dur" \
      "1.1.1.1 and 9.9.9.9 answer with distinct operator identities" ""
  elif [ -n "$id_cf" ] && [ "$id_cf" = "$id_q9" ]; then
    nhc_record "$D" dns.interception ERROR "yes" "" "each operator answers with its own identity" "standard resolver-identity technique" dig "1.1.1.1,9.9.9.9" true "$dur" \
      "1.1.1.1 and 9.9.9.9 return the same identity '${id_cf}': port 53 is redirected to one resolver" "find the box rewriting DNS (router DNS redirect rule, ISP, captive portal)"
  else
    nhc_record "$D" dns.interception WARN "unknown" "" "each operator answers with its own identity" "standard resolver-identity technique" dig "1.1.1.1,9.9.9.9" true "$dur" \
      "no identity answer from 1.1.1.1 '${id_cf}' / 9.9.9.9 '${id_q9}': outbound port 53 may be filtered or rewritten" "check whether outbound DNS to public resolvers is blocked (dns-tools)"
  fi
fi

# dns.encrypted_availability — DoT (853) and DoH (443) reachability
if nhc_external_allowed && [ "$TOOL_dns" != none ]; then
  t0=$(nhc_now_ms); dot=no; doh=no; via=""; doh_note=""
  if command -v doggo >/dev/null 2>&1; then
    via=doggo
    run_bounded 6 doggo example.com A @tls://1.1.1.1 --timeout=4s >/dev/null 2>&1 && dot=yes
    run_bounded 6 doggo example.com A @https://cloudflare-dns.com/dns-query --timeout=4s >/dev/null 2>&1 && doh=yes
  else
    via="bash-tcp"
    nhc_tcp_open 1.1.1.1 853 3 && dot=yes
    if [ "$TOOL_curl" = none ]; then
      # No DoH client: a missing tool is not a blocked network.
      doh=untested; doh_note=" (no curl or doggo: $(nhc_install_hint curl))"
    else
      via="bash-tcp,curl"
      curl -s -o /dev/null --max-time 4 -H 'accept: application/dns-json' \
        'https://cloudflare-dns.com/dns-query?name=example.com&type=A' -w '%{http_code}' 2>/dev/null | grep -q '^200$' && doh=yes
    fi
  fi
  dur=$(( $(nhc_now_ms) - t0 ))
  st=$(nhc_grade_encrypted_dns "$dot" "$doh")
  nhc_record "$D" dns.encrypted_availability "$st" "DoT=${dot},DoH=${doh}" "" "both OK; one blocked WARN; both blocked ERROR" "RFC 7858 (DoT), RFC 8484 (DoH)" "$via" "1.1.1.1,cloudflare-dns.com" true "$dur" \
    "DNS-over-TLS ${dot}, DNS-over-HTTPS ${doh}${doh_note}" "a network that blocks encrypted DNS while plain DNS works is filtering; check router or ISP policy"
fi

# dns.rebinding_protection — deep tier only: uses the public nip.io service
if nhc_tier_at_least deep; then
  if ! nhc_external_allowed || [ "$TOOL_dns" = none ] || [ -z "$RES_LIST" ]; then
    nhc_skip "$D" dns.rebinding_protection "--no-external, no dig or no resolver"
  else
    r="${RES_LIST%% *}"
    # The header tells a withheld answer (NXDOMAIN, or NOERROR with no A
    # record) from no answer at all (timeout: no header).
    reb_out=$(dig @"$r" 10.0.0.1.nip.io A +tries=1 +time=2 2>/dev/null)
    reb_st=$(awk '/->>HEADER<<-/ { for (i = 1; i <= NF; i++) if ($i == "status:") { s = $(i + 1); sub(/,$/, "", s) } } END { print (s == "" ? "NOANSWER" : s) }' <<<"$reb_out")
    reb_ans=$(awk '/^;; ANSWER SECTION:/ { a = 1; next } a && /^$/ { a = 0 } a && $4 == "A" { print $5 }' <<<"$reb_out")
    if grep -qx 10.0.0.1 <<<"$reb_ans"; then
      nhc_record "$D" dns.rebinding_protection WARN "private answer" "" "public names resolving to RFC 1918 are blocked" "common guidance (dnsmasq --stop-dns-rebind, Unbound private-address)" dig "nip.io" true 0 \
        "${r} returns 10.0.0.1 for a public name: no DNS-rebinding protection" "enable rebind protection on the router's resolver"
    elif [ "$reb_st" = NXDOMAIN ] || { [ "$reb_st" = NOERROR ] && [ -z "$reb_ans" ]; }; then
      nhc_record "$D" dns.rebinding_protection OK "blocked" "" "public names resolving to RFC 1918 are blocked" "common guidance" dig "nip.io" true 0 \
        "${r} withholds a private answer for a public name (${reb_st})" ""
    elif [ "$reb_st" = NOANSWER ]; then
      nhc_skip "$D" dns.rebinding_protection "${r} did not answer the nip.io query" dig
    else
      nhc_record "$D" dns.rebinding_protection INFO "inconclusive" "" "public names resolving to RFC 1918 are blocked" "common guidance" dig "nip.io" false 0 \
        "${r} answered ${reb_st}${reb_ans:+ with $(paste -sd, - <<<"$reb_ans")}: neither a private answer nor a withheld one" "query 10.0.0.1.nip.io by hand (dns-tools)"
    fi
  fi
fi

nhc_emit_dimension "$D" DNS
