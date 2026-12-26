#!/usr/bin/env bash
# shellcheck disable=SC2016  # file-level: backticked commands in planted fixtures are literal markdown
# Regression test for scripts/check-skill-fact-denylist.sh
#
#   DETECTION  — each seeded wrong fact is flagged and the report names the file
#   NARROWNESS — the corrected form is clean; a blockquote may cite the wrong
#                form; a row's file gate keeps a generic pattern (LOG_LEVEL) out
#                of skills about another domain
#   TEETH      — the pre-fix feature-flag skills, pinned at commit 65f18de1f (the
#                parent of the fix, so the baseline never moves), are ERROR with
#                the CLI, env-var, port and React-prop facts among the findings
#   CONTRACT   — output passes check-structured-output-contract.sh --validate
#   EMPTY      — a tree with no skill markdown is ERROR nothing_scanned, not OK
#
# Every case executes the real guard against a planted fixture tree (not a git
# work tree, so the guard's find fallback is exercised) and asserts on exit
# code and output.
#
# Exit codes: 0 all assertions pass, 1 otherwise.
set -uo pipefail

# pre-commit exports GIT_INDEX_FILE (and a hook may export GIT_DIR); clear them
# so every git call below targets the repo or fixture it names (#1745).
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
guard="$repo_root/scripts/check-skill-fact-denylist.sh"
denylist="$repo_root/scripts/skill-fact-denylist.tsv"
contract="$repo_root/scripts/check-structured-output-contract.sh"
prefix_commit="65f18de1f"
prefix_commit_full="65f18de1f667ae6ec5b586403fb0936cbf765b83"

pass=0
fail=0
ok() { pass=$((pass + 1)); printf '  PASS: %s\n' "$1"; }
bad() { fail=$((fail + 1)); printf '  FAIL: %s\n' "$1"; [ -n "${2:-}" ] && printf '%s\n' "$2" | sed 's/^/    /'; }

fixture="$(mktemp -d)" || { echo "mktemp failed" >&2; exit 1; }
if [ -z "$fixture" ] || [ ! -d "$fixture" ]; then echo "mktemp returned no dir" >&2; exit 1; fi
trap 'rm -rf "$fixture"' EXIT
mkdir -p "$fixture/plugins/demo-plugin/skills/goff" "$fixture/plugins/demo-plugin/skills/other"
printf '# Other\n\nPlain skill.\n' > "$fixture/plugins/demo-plugin/skills/other/SKILL.md"

run_guard() { bash "$guard" --project-dir "$fixture" --denylist "$denylist" 2>&1; }

# run_case <label> <expect: flag|clean> <relative-path> <body> [expected-type]
run_case() {
  local label="$1" expect="$2" rel="$3" body="$4" want_type="${5:-}" out rc
  mkdir -p "$fixture/$(dirname "$rel")"
  printf '%s\n' "$body" > "$fixture/$rel"
  out="$(run_guard)"; rc=$?
  if [ "$expect" = flag ]; then
    if [ "$rc" -eq 1 ] && grep -qF "FILE=$rel" <<<"$out" && { [ -z "$want_type" ] || grep -qF "TYPE=$want_type " <<<"$out"; }; then
      ok "$label"
    else
      bad "$label (rc=$rc)" "$out"
    fi
  else
    if [ "$rc" -eq 0 ] && grep -q '^STATUS=OK$' <<<"$out"; then ok "$label"; else bad "$label (rc=$rc)" "$out"; fi
  fi
  rm -f "$fixture/$rel"
}

printf 'test-check-skill-fact-denylist\n'

# --- control ----------------------------------------------------------------
if out="$(run_guard)" && grep -q '^STATUS=OK$' <<<"$out"; then ok "control: clean fixture is OK"; else bad "control" "$out"; fi

# --- detection --------------------------------------------------------------
g='plugins/demo-plugin/skills/goff/SKILL.md'
run_case "goff lint --config" flag "$g" $'GO Feature Flag\n\n`goff lint --config flags.goff.yaml`' goff-cli-name
run_case "go install cmd/goff" flag "$g" $'GO Feature Flag\ngo install github.com/thomaspoignant/go-feature-flag/cmd/goff@latest' goff-cli-install-path
run_case "POLLING_INTERVAL_MS env var" flag "$g" $'GO Feature Flag relay\n      - POLLING_INTERVAL_MS=10000' goff-env-var-names
run_case "health on localhost:1032" flag "$g" $'GO Feature Flag\ncurl http://localhost:1032/health' goff-monitoring-port
run_case "k8s retriever kind" flag "$g" $'GO Feature Flag\nRETRIEVER_KIND=file|s3|http|k8s|googlecloud' goff-kind-names
run_case "teams notifier kind" flag "$g" $'GO Feature Flag\n  - kind: teams' goff-kind-names
run_case "CEL-like query claim" flag "$g" $'GO Feature Flag uses a CEL-like query syntax' goff-query-syntax
run_case "/v1/feature/flags endpoint" flag "$g" $'GO Feature Flag\ncurl -s http://localhost:1031/v1/feature/flags' goff-nonexistent-endpoint
run_case "React provider prop" flag "plugins/demo-plugin/skills/goff/REFERENCE.md" $'OpenFeature React\n<OpenFeatureProvider provider={provider}>' openfeature-react-provider-prop
run_case "provider.on PROVIDER_READY" flag "$g" $'OpenFeature\nprovider.on(\'PROVIDER_READY\', () => {})' openfeature-provider-event-api
run_case "detected in a references/ sidecar" flag "plugins/demo-plugin/skills/goff/references/relay.md" $'gofeatureflag relay\nHTTP_PORT=1031' goff-env-var-names

# --- narrowness -------------------------------------------------------------
run_case "corrected CLI and env vars are clean" clean "$g" $'GO Feature Flag\n`go-feature-flag-cli lint flags.goff.yaml --format yaml`\nPOLLINGINTERVAL=10000 SERVER_PORT=1031 SERVER_MONITORINGPORT=1032\ncurl -sf http://localhost:1031/health\n  - kind: microsoftteams'
run_case "blockquote may cite the wrong form" clean "$g" $'GO Feature Flag\n> Not `goff lint --config`: that binary does not exist.'
run_case "file gate: LOG_LEVEL in a non-GOFF skill is clean" clean "plugins/demo-plugin/skills/other/REFERENCE.md" $'Python logging\nLOG_LEVEL=debug'
run_case "React with setProvider is clean" clean "plugins/demo-plugin/skills/goff/REFERENCE.md" $'OpenFeature\nOpenFeature.setProvider(p);\n<OpenFeatureProvider domain="app">'

# --- contract ---------------------------------------------------------------
printf 'GO Feature Flag\ngoff lint --config a.yaml\nHTTP_PORT=1\n' > "$fixture/$g"
out="$(run_guard)"
if [ -x "$contract" ] || [ -f "$contract" ]; then
  if vout="$(printf '%s\n' "$out" | bash "$contract" --validate 2>&1)"; then ok "ERROR output passes the structured-output contract"; else bad "ERROR output contract" "$vout"; fi
  out_ok="$(rm -f "$fixture/$g"; run_guard)"
  if vout="$(printf '%s\n' "$out_ok" | bash "$contract" --validate 2>&1)"; then ok "OK output passes the structured-output contract"; else bad "OK output contract" "$vout"; fi
fi
rm -f "$fixture/$g"

# --- teeth: the pre-fix skills ----------------------------------------------
# The pinned commits predate the move into plugins/ (#3087), so they are read at
# the old root paths and planted under plugins/, where the guard looks.
# CI checks out shallow, so the pinned commit may be absent. It is on main, so
# fetch it by full SHA; only a clone that still cannot reach it fails the case.
if ! git -C "$repo_root" cat-file -e "$prefix_commit^{commit}" 2>/dev/null; then
  git -C "$repo_root" fetch --quiet --depth=1 origin "$prefix_commit_full" 2>/dev/null || true
fi
if git -C "$repo_root" cat-file -e "$prefix_commit^{commit}" 2>/dev/null; then
  teeth="$(mktemp -d)" || { echo "mktemp failed" >&2; exit 1; }
  if [ -z "$teeth" ] || [ ! -d "$teeth" ]; then echo "mktemp returned no dir" >&2; exit 1; fi
  while IFS= read -r old; do
    mkdir -p "$teeth/plugins/$(dirname "$old")"
    git -C "$repo_root" show "$prefix_commit:$old" > "$teeth/plugins/$old"
  done < <(git -C "$repo_root" ls-tree -r --name-only "$prefix_commit" -- configure-plugin/skills/go-feature-flag configure-plugin/skills/openfeature configure-plugin/skills/configure-feature-flags)
  tout="$(bash "$guard" --project-dir "$teeth" --denylist "$denylist" 2>&1)"; trc=$?
  missing=""
  for t in goff-cli-name goff-env-var-names goff-monitoring-port goff-kind-names openfeature-react-provider-prop openfeature-provider-event-api; do
    grep -qF "TYPE=$t " <<<"$tout" || missing="$missing $t"
  done
  if [ "$trc" -eq 1 ] && [ -z "$missing" ]; then
    ok "pre-fix skills ($prefix_commit) are ERROR with every core fact flagged"
  else
    bad "pre-fix skills: rc=$trc missing:${missing:- none}" "$(head -20 <<<"$tout")"
  fi
  rm -rf "$teeth"
else
  bad "teeth: commit $prefix_commit not in this clone (shallow?)"
fi

# --- teeth: the pre-fix networking skills ------------------------------------
# 0ba8f2e32 is the parent of the networking-plugin fix, so this baseline never
# moves. Each fact id below must fire on those files.
net_commit="0ba8f2e32"
net_commit_full="0ba8f2e325c509c6228880dd4bad799c5ca8274d"
net_facts="trippy-mode-not-protocol trippy-count-flag trippy-port-flag trippy-interface-flag trippy-misread-flags trippy-unprivileged-claim trippy-agentic-row-privileged gping-nonexistent-flags gping-repeated-cmd gping-buffer-unit gping-agent-row gping-clear-description dns-dog-client arp-scan-rs-binary-name arp-scan-rs-output-flag arp-scan-rs-nonexistent-flags arp-scan-rs-list-flag arp-scan-rs-positional-target arp-scan-rs-json-shape rustscan-quiet-flag rustscan-ulimit-semantics bandwhich-raw-format oha-removed-flags oha-latency-correction-default oha-short-only-flags oha-json-paths"
if ! git -C "$repo_root" cat-file -e "$net_commit^{commit}" 2>/dev/null; then
  git -C "$repo_root" fetch --quiet --depth=1 origin "$net_commit_full" 2>/dev/null || true
fi
if git -C "$repo_root" cat-file -e "$net_commit^{commit}" 2>/dev/null; then
  nteeth="$(mktemp -d)" || { echo "mktemp failed" >&2; exit 1; }
  if [ -z "$nteeth" ] || [ ! -d "$nteeth" ]; then echo "mktemp returned no dir" >&2; exit 1; fi
  while IFS= read -r old; do
    mkdir -p "$nteeth/plugins/$(dirname "$old")"
    git -C "$repo_root" show "$net_commit:$old" > "$nteeth/plugins/$old"
  done < <(git -C "$repo_root" ls-tree -r --name-only "$net_commit" -- networking-plugin/skills)
  nout="$(bash "$guard" --project-dir "$nteeth" --denylist "$denylist" 2>&1)"; nrc=$?
  missing=""
  for t in $net_facts; do
    grep -qF "TYPE=$t " <<<"$nout" || missing="$missing $t"
  done
  if [ "$nrc" -eq 1 ] && [ -z "$missing" ]; then
    ok "pre-fix networking skills ($net_commit) are ERROR with every networking fact flagged"
  else
    bad "pre-fix networking skills: rc=$nrc missing:${missing:- none}" "$(head -20 <<<"$nout")"
  fi
  rm -rf "$nteeth"
else
  bad "networking teeth: commit $net_commit not in this clone (shallow?)"
fi

# --- networking-plugin facts -------------------------------------------------
# Each wrong form the networking skills shipped is flagged; the corrected form
# written into the skills is clean. Verified against the installed tools and
# the upstream source at the tags named in scripts/skill-fact-denylist.tsv.
n='plugins/demo-plugin/skills/net/SKILL.md'
run_case "trip -m tcp (mode read as protocol)" flag "$n" $'trippy\n```bash\ntrip -m tcp example.com\n```' trippy-mode-not-protocol
run_case "trippy flag table: -m is Protocol" flag "$n" $'trippy\n| `-m` | `--mode` | Protocol: icmp, udp, tcp |' trippy-mode-not-protocol
run_case "trip -c 10 (config file read as count)" flag "$n" $'trippy\ntrip example.com --mode json -c 10' trippy-count-flag
run_case "trip -p 443 (protocol read as port)" flag "$n" $'trippy\ntrip --tcp -p 443 example.com' trippy-port-flag
run_case "trip -i en0 (round duration read as interface)" flag "$n" $'trippy\ntrip -i en0 example.com' trippy-interface-flag
run_case "trip -N 16 (no such flag)" flag "$n" $'trippy\ntrip example.com -N 16' trippy-misread-flags
run_case "trippy UDP needs no root claim" flag "$n" $'trippy\n- **trippy**: ICMP mode requires root; UDP/TCP modes work without elevation' trippy-unprivileged-claim
run_case "agentic trip row without -u" flag "$n" $'trippy\n| Path analysis (JSON) | `trip -m json -C 5 HOST` |' trippy-agentic-row-privileged
run_case "agentic trip row, pre-fix flag order" flag "$n" $'trippy\n| TCP path check | `trip --tcp -P 443 -m pretty -C 3 HOST` |' trippy-agentic-row-privileged
run_case "agentic trip rows with -u are clean" clean "$n" $'trippy\n| Path analysis (JSON) | `trip -u -m json -C 5 HOST` |\n| TCP path check | `trip -u --tcp -P 443 -m pretty -C 3 HOST` |\n| Unprivileged | `trip --unprivileged -m json -C 5 HOST` |'
run_case "gping -w (no such flag)" flag "$n" $'gping\n```bash\ngping -w 2 example.com\n```' gping-nonexistent-flags
run_case "gping flag table: -w / --interval" flag "$n" $'gping\n| `-n` | `--interval` | Ping interval (seconds) |\n| `-w` | `--watch-interval` | Watch timeout |' gping-nonexistent-flags
run_case "gping --cmd given twice" flag "$n" $'gping\ngping --cmd "curl -s localhost:3000" --cmd "curl -s localhost:8080"' gping-repeated-cmd
run_case "gping -b read as a ping count" flag "$n" $'gping\n# Set buffer size (number of pings to display)\ngping -b 100 example.com' gping-buffer-unit
run_case "gping in an agent-facing table" flag "$n" $'gping\n| Quick latency check | `gping -b 10 HOST 2>&1 \\| head -20` |' gping-agent-row
run_case "gping --clear described as clearing first" flag "$n" $'gping\n```bash\n# Clear screen before starting\ngping --clear example.com\n```' gping-clear-description
run_case "gping --clear flag table, pre-fix wording" flag "$n" $'gping\n| | `--clear` | Clear screen before starting |' gping-clear-description
run_case "gping --clear described as clearing on exit is clean" clean "$n" $'gping\n```bash\n# Clear the graph from the terminal on exit\ngping --clear example.com\n```\n| | `--clear` | Clear the graph from the terminal on exit |'
run_case "corrected gping usage is clean" clean "$n" $'gping\n```bash\ngping -n 0.5 example.com\ngping -b 60 example.com\ngping --tcp --tcp-port 443 example.com\ngping --cmd "curl -s localhost:3000" "curl -s localhost:8080"\n```\n| `-b` | `--buffer` | Seconds of history in the graph (default 30) |\n| `-n` | `--watch-interval` | Interval in seconds |\n| Quick latency check | `ping -c 5 HOST` |'
run_case "rustscan -q (no such flag)" flag "$n" $'RustScan\n| Suppress banners | `rustscan -a $IP -q -- -sV` |' rustscan-quiet-flag
run_case "rustscan flag table: -q Quiet" flag "$n" $'RustScan\nrustscan -a 10.0.0.1\n| `-q` | Quiet mode |' rustscan-quiet-flag
run_case "rustscan flag table with no rustscan command" flag "$n" $'### RustScan Flags\n| `-q` | Quiet mode |' rustscan-quiet-flag
run_case "arping -q row in a skill that only names RustScan" clean "$n" $'Use network-discovery (RustScan) for ports.\n### arping Flags\n| `-q` | Quiet mode |'
run_case "rustscan --ulimit default claimed" flag "$n" $'RustScan\nrustscan -a 10.0.0.1\n| `--ulimit` | Max file descriptors (default: 5000) |' rustscan-ulimit-semantics
run_case "rustscan: reduce ulimit for too many open files" flag "$n" $'RustScan\n# Reduce ulimit and batch size\nrustscan -a $IP --ulimit 2000 --batch-size 1000' rustscan-ulimit-semantics
run_case "arping -q beside a RustScan pointer is clean" clean "$n" $'| Scan open ports | | network-discovery (RustScan, nmap) |\n### arping Flags\n| `-q` | Quiet mode |'
run_case "corrected rustscan usage is clean" clean "$n" $'RustScan\n| Suppress banners | `rustscan -a $IP --no-banner -- -sV` |\n| `-u`, `--ulimit` | Raise the open-file limit to N before scanning (no default) |\n# Lower the batch size below the open-file limit\nrustscan -a $IP -b 1000\nrustscan -a hosts.txt -- -sV -oN scan-results.txt'
run_case "cargo install dog (unrelated crate)" flag "$n" $'DNS lookups\n```bash\ncargo install dog\n```' dns-dog-client
run_case "dog @resolver query" flag "$n" $'DNS lookups\n```bash\ndog @8.8.8.8 example.com\n```' dns-dog-client
run_case "sibling pointer to dns-tools (dog, dig)" flag "$n" $'| Look up DNS records | | dns-tools (dog, dig) |' dns-dog-client
run_case "doggo --tls (dog transport flag)" flag "$n" $'doggo\ndoggo --tls @1.1.1.1 example.com' doggo-dog-flags
run_case "doggo invocations and pointers are clean" clean "$n" $'DNS lookups with doggo\n```bash\nbrew install doggo\ndoggo example.com MX @1.1.1.1\ndoggo example.com @tls://1.1.1.1 --tls-hostname=one.one.one.one\ndoggo example.com --do --rd=false\n```\n| Look up DNS records | | dns-tools (doggo, dig) |'
run_case "arp-scan-rs invoked by crate name" flag "$n" $'arp-scan-rs\nsudo arp-scan-rs -l' arp-scan-rs-binary-name
run_case "arp-scan --json / --format json" flag "$n" $'arp-scan-rs\narp-scan -l --json\narp-scan-rs --format json' arp-scan-rs-output-flag
run_case "arp-scan --alive-only" flag "$n" $'arp-scan-rs\narp-scan -p fast --alive-only' arp-scan-rs-nonexistent-flags
run_case "arp-scan -i en0 -l (list read as scan)" flag "$n" $'arp-scan-rs\narp-scan -i en0 -l' arp-scan-rs-list-flag
run_case "arp-scan flag table: -l is --localnet" flag "$n" $'arp-scan-rs\n| `-l` | `--localnet` | Scan local network |' arp-scan-rs-list-flag
run_case "arp-scan positional CIDR" flag "$n" $'arp-scan-rs\narp-scan -i eth0 192.168.1.0/24' arp-scan-rs-positional-target
run_case "arp-scan JSON read as .hosts[].ip" flag "$n" $'arp-scan-rs\narp-scan -o json | jq -r \'.hosts[].ip\'' arp-scan-rs-json-shape
run_case "arp-scan --timeout as minimum scan duration" flag "$n" $'arp-scan-rs\n| `-t`, `--timeout` | Minimum scan duration (e.g. `5s`, default 2000ms) |' arp-scan-rs-timeout-semantics
run_case "arp-scan --timeout as reply wait is clean" clean "$n" $'arp-scan-rs\n| `-t`, `--timeout` | Wait for ARP replies after sending (e.g. `5s`; default 2000ms, 800ms with `-p fast`) |'
run_case "corrected arp-scan-rs invocations are clean" clean "$n" $'### arp-scan-rs - Local Network Discovery\narp-scan-rs (kongbytes)\n```bash\nbrew install arp-scan-rs\narp-scan -l   # list interfaces\narp-scan -i en0 -p fast -o json | jq -r \'.results[].ipv4\'\narp-scan -n 192.168.1.0/24 -Q 100 --numeric\n```\n| `-l` | `--list` | List interfaces and exit |'
run_case "bandwhich -r colon format" flag "$n" $'bandwhich\n```\n<interface>:<process_name>:<bytes_downloaded>:<bytes_uploaded>\nen0:firefox:1048576:65536\n```' bandwhich-raw-format
run_case "bandwhich -r parsed with cut -d:" flag "$n" $'bandwhich\n| Parse top processes | `sudo bandwhich -r \\| cut -d: -f2 \\| sort` |' bandwhich-raw-format
run_case "bandwhich log parsed with cut -d: on its own line" flag "$n" $'bandwhich\n```bash\nsudo timeout 10 bandwhich -r > /tmp/bandwidth.log\ncat /tmp/bandwidth.log | cut -d: -f2 | sort | uniq -c | sort -rn\n```' bandwhich-raw-format
run_case "bandwhich log file handed to cut -d:" flag "$n" $'bandwhich\ncut -d: -f2 /tmp/bw.log | sort | uniq -c' bandwhich-raw-format
run_case "bandwhich real raw lines are clean" clean "$n" $'bandwhich\n```\nRefreshing:\nprocess: <1734441600> "firefox" up/down Bps: 65536/1048576 connections: 3\n```\ngrep \'^process:\' bw.log | cut -d\'"\' -f2 | sort | uniq -c'
run_case "oha -j (removed)" flag "$n" $'oha\noha --no-tui -j -n 1000 https://api.example.com/health' oha-removed-flags
run_case "oha --disable-latency-correction (removed)" flag "$n" $'oha\noha --no-tui --disable-latency-correction -n 10 https://x.example' oha-removed-flags
run_case "oha latency correction claimed default" flag "$n" $'oha addresses this with `--latency-correction` (enabled by default).' oha-latency-correction-default
run_case "oha invented long flag" flag "$n" $'oha\n| `-n, --number` | Total requests to send | 200 |' oha-short-only-flags
run_case "oha JSON .latencyDistribution / successRate > 99" flag "$n" $'oha\njq \'.latencyDistribution."99"\'\njq -e \'.summary.successRate > 99\'' oha-json-paths
run_case "corrected oha invocations are clean" clean "$n" $'oha\n```bash\noha --no-tui --output-format json -t 10s -q 100 -z 30s --latency-correction https://x.example\noha -m POST -D request.json --connect-timeout 5s https://x.example\noha --no-tui --output-format json https://x.example | jq -e \'.summary.successRate > 0.99\'\njq \'.latencyPercentiles.p99\'\n```\n| `-n` | Total requests to send | 200 |'
run_case "corrected trippy invocations are clean" clean "$n" $'trippy\n```bash\ntrip -u --tcp -P 443 -m pretty -C 3 example.com\ntrip -I en0 -p udp example.com\ntrip -m json -C 10 --packet-size 64 -U 16 example.com\ngping -i en0 example.com\n```\n| `-m` | `--mode` | Output mode |\n| `-P` | `--target-port` | Target port |'

# --- git-plugin facts (2026-12-23) ------------------------------------------
gp='plugins/demo-plugin/skills/git/SKILL.md'
run_case "sub_issue_id sent as a string" flag "$gp" $'gh api repos/o/r/issues/1/sub_issues -f sub_issue_id=5' gh-subissue-string-id
run_case "blocked_by issue_id sent as a string" flag "$gp" $'gh api repos/o/r/issues/1/dependencies/blocked_by \\\n  -f issue_id=$ID' gh-subissue-string-id
run_case "sub-issue deleted through the plural path" flag "$gp" $'gh api repos/o/r/issues/1/sub_issues/5 -X DELETE' gh-subissue-delete-path
run_case "gh issue create --json" flag "$gp" $'N=$(gh issue create --title "x" --body "y" --json number --jq .number)' gh-issue-create-json
run_case "gh pr merge --update-branch" flag "$gp" $'| rebase | `gh pr merge --update-branch` |' gh-pr-merge-update-branch
run_case "gh repo view parent.nameWithOwner" flag "$gp" $'gh repo view --json parent -q \'.parent.nameWithOwner\'' gh-repo-parent-namewithowner
run_case "hyphenated lock reason" flag "$gp" $'gh issue lock 5 --reason off-topic' gh-lock-reason-spelling
run_case "owner/repo sed that needs .git" flag "$gp" $'git remote get-url origin | sed \'s/.*\\/\\(.*\\)\\.git/\\1/\'' git-repo-sed-requires-dot-git
run_case "dotted release-please config name" flag "$gp" $'release-please\ncat .release-please-config.json' release-please-config-dotfile
run_case "retired card validator" flag "$gp" $'social preview\nhttps://cards-dev.twitter.com/validator' twitter-card-validator
run_case "corrected gh, git and release-please forms are clean" clean "$gp" $'social preview, twitter, release-please\ngh api repos/o/r/issues/1/sub_issues -F sub_issue_id=5\ngh api repos/o/r/issues/1/dependencies/blocked_by -F issue_id=5\ngh api -X DELETE repos/o/r/issues/1/sub_issue -F sub_issue_id=5\nURL=$(gh issue create --title "x" --body "y")\ngh issue list --json number\ngh pr update-branch 5\ngh repo view --json nameWithOwner\ngh api repos/o/r --jq .parent.full_name\ngh issue lock 5 --reason off_topic\ngit remote get-url origin | sed -E \'s,(\\.git)?/?$,,; s,.*[:/]([^/:]+/[^/]+)$,\\1,\'\ncat release-please-config.json .release-please-manifest.json'

# --- one wrong form per row, checked in a single run -------------------------
# <row id><TAB><wrong form>, `\n` for a line break. Each goes in its own file, so
# a row that stops matching its own example is named.
table="$fixture/plugins/demo-plugin/skills/table"
mkdir -p "$table"
table_ids=()
while IFS=$'\t' read -r row_id wrong; do
  table_ids+=("$row_id")
  printf '%s\n' "${wrong//\\n/$'\n'}" > "$table/$row_id.md"
done <<'ROWS'
claude-code-bedrock-region-flag	claude_args for bedrock: --bedrock-region us-east-1
gh-run-list-conclusion	gh run list --branch main --conclusion failure
gh-api-colon-placeholders	gh api repos/:owner/:repo/pulls
mcp-github-old-names	allowed: mcp__github__get_issue
kubectl-state	kubectl state pods
eso-v1beta1	apiVersion: external-secrets.io/v1beta1
tfsec	tfsec .
gh-review-reviewer	gh pr review 5 --reviewer octocat
sendmessage-recipient	SendMessage(recipient: "a", content: "b")
taskcreate-title	TaskCreate(title: "a")
agent-hex-color	color: "#E53E3E"
rebase-droponupstream	git config rebase.dropOnUpstream true
gh-issue-create-hash-number	gh issue create --title x | grep -o '#[0-9]*'
ask-user-allow-multi-select	allowMultiSelect: true
comfy-pending-older	comfy: Pending, installs still serve an older version
comfy-kjnodes-concat	KJNodes ImageConcatenate
comfy-userdata-publish	POST /userdata/x.json/publish
otel-node-metric-reader	@opentelemetry/sdk-node\n  metricReader: reader,
npm-ci-only-production	RUN npm ci --only=production
permission-scripts-space	permissions: "Bash(./scripts/ *)"
pages-cname-file	deploy-pages: create a CNAME file
healthcheck-k8s	HEALTHCHECK is required for Kubernetes
axe-single-tag	.withTags([level])
goff-jsonlogic-endswith	jsonlogic: {"endsWith": [{"var": "email"}, "@x.y"]}
gitleaks-go-path	go install github.com/gitleaks/gitleaks/v8@latest
k6-npm	npm install -D @grafana/k6
setup-uv-major	- uses: astral-sh/setup-uv@v8
mise-legacy-version-file	mise: legacy_version_file = true
argocd-mcp-env	argocd-mcp ARGOCD_AUTH_TOKEN
bun-pm-ls-json	bun pm ls --json
file-patterns-brace	file-patterns: "**/*.{ts,tsx}"
uefi-parser-O	uefi-firmware-parser -O out fw.bin
air-moved	go install github.com/cosmtrek/air@latest
trivy-master	- uses: aquasecurity/trivy-action@master
claude-chat-file	claude chat --file a.md
ingress-nginx-manifest	kubectl apply -f https://x/ingress-nginx/controller-v1.9.0/deploy/static/provider/cloud/deploy.yaml
turbo-scope	turbo prune --scope=web
langchain-classic	import { X } from "langchain/vectorstores/memory"
ha-color-temp	service: light.turn_on\n  color_temp: 300
md5-macos	cat f | md5
play-action-path	uses: laurigates/claude-plugins/android-play-plugin@abc
ty-pre-commit-exists	ty-pre-commit does not yet exist
uv-remove-or-true	uv remove mypy || true
gchat-4096	Google Chat has a 4096-character limit
linkerd-mirroring	A mesh (Linkerd) mirrors traffic
claude-plugins-add	claude plugins add x
pydantic-v1-validator	from pydantic import BaseModel, validator
plugin-cache-owner-repo	~/.claude/plugins/cache/<owner>/<repo>
obsidian-rg-L	rg -L tag
zsh-read-path	while read -r path; do
vitest-basic-reporter	vitest run --reporter=basic
pip-audit-space	pip audit
claude-docs-configuration	https://code.claude.com/docs/en/configuration
session-id-slice	--agent claude-${CLAUDE_SESSION_ID:0:8}
task-import-hooks	task import does not fire native hooks
kubectl-describe-o	kubectl describe pod x -o yaml
hook-updated-prompt	{"updatedPrompt": "x"}
skip-perms-camel	claude --dangerouslySkipPermissions
stash-create-untracked	git stash create --include-untracked
project-distill	/project-distill
ty-hook-repo	astral-sh/ty\n  - repo: https://github.com/astral-sh/ty
uv-version-provider	[tool.uv]\nversion-provider = "git"
uv-publish-package	uv publish --package x
uv-lock-no-install	uv lock --no-install
uv-unknown-keys	[tool.uv]\nrequire-hashes = true
uv-index-env-expansion	[[tool.uv.index]]\nurl = "https://${TOKEN}@x.y"
pytest-bail-dots	pytest --bail
msw-unhandled-request	msw: server.listen({ onUnhandledRequest: "error" })
playwright-cli-npx	npx playwright-cli open
odiff-threshold	odiff: Raise from default (0.1) to be stricter
mmdc-removed-flags	mmdc -i a.mmd -w 800 -o a.png
binwalk-v2-flags	binwalk --dd='.*' fw.bin
jq-old-site	https://stedolan.github.io/jq/
kitty-at-clipboard	kitty @ get-clipboard
macos-log-event-key	log show --predicate 'event == "boot"'
gnome-lid-close-key	gsettings get org.gnome.settings-daemon.plugins.power lid-close-battery-action
diskonaut-aqua	mise use aqua:imsnif/diskonaut
bun-remove-dev	bun remove --dev vitest
bun-backend-npm	bun install --backend=npm
web-vitals-getfid	import { getFID } from "web-vitals"
sentry-browsertracing	Sentry: new Sentry.BrowserTracing()
llvm-cov-fail-under-branches	cargo llvm-cov --fail-under-branches 80
wasm32-wasi	rustup target add wasm32-wasi
embedded-hal-v2	use embedded_hal::digital::v2::OutputPin;
license-checker	npx license-checker --summary
git-grep-n-sort-u	git grep -n foo | sort -u
ROWS
out="$(run_guard)"
for row_id in "${table_ids[@]}"; do
  if grep -qF "TYPE=$row_id FILE=plugins/demo-plugin/skills/table/$row_id.md " <<<"$out"; then ok "$row_id"; else bad "$row_id is not flagged"; fi
done
rm -rf "$table"
run_case "corrected forms of the table rows are clean" clean "$gp" $'gh run list --status failure\nmcp__github__issue_read\nSendMessage(to: "a", message: "b")\nrecipients: x\nTaskCreate(subject: "a")\ncolor: red\nsdk-node metricReaders: [r]\nnpm ci --omit=dev\npermissions Bash(./scripts/*)\ngo install github.com/zricethezav/gitleaks/v8@latest\nuses: astral-sh/setup-uv@v8.0.1\nuses: aquasecurity/trivy-action@v0.33.1\nlight.turn_on\n  color_temp_kelvin: 3000\nuv run pip-audit\nrepo: https://github.com/astral-sh/ty-pre-commit\n[tool.uv]\nurl = "https://x.y"\npytest -x -q\nnpx --no-install playwright-cli open\nkubectl get pod x -o yaml\nkubectl describe pod x\nwhile read -r file_path; do\nrustup target add wasm32-wasip1\nnpx license-checker-rseidelsohn --summary\nfrom pydantic import field_validator\nfile-patterns: "**/*.ts"\nHEALTHCHECK is ignored by Kubernetes'

# --- empty scope ------------------------------------------------------------
empty="$(mktemp -d)" || { echo "mktemp failed" >&2; exit 1; }
if [ -z "$empty" ] || [ ! -d "$empty" ]; then echo "mktemp returned no dir" >&2; exit 1; fi
eout="$(bash "$guard" --project-dir "$empty" --denylist "$denylist" 2>&1)"; erc=$?
if [ "$erc" -eq 1 ] && grep -qF 'TYPE=nothing_scanned' <<<"$eout"; then ok "empty tree is ERROR nothing_scanned"; else bad "empty tree (rc=$erc)" "$eout"; fi
rm -rf "$empty"

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ] || exit 1
exit 0
