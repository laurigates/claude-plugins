#!/usr/bin/env bash
# shellcheck disable=SC2016
# SC2016: the backticks and `$` in the README-row regexes are literal pattern text,
# not expansions.
# Audit top-level documentation maps for mechanical drift (Layer 1 of #1460).
#
# Ten zero-false-positive checks:
#   1. RULES INDEX  — every .claude/rules/*.md appears as the first cell of a
#      table row inside the CLAUDE.md `## Rules` section (a row appended under
#      another heading, or a prose mention, does not count — #2838 A-5),
#      and every table entry exists on disk (bidirectional).
#   2. PLUGIN MAPS  — the plugin set agrees across marketplace.json,
#      release-please-config.json, .release-please-manifest.json, the plugins/*-plugin
#      directories on disk, and docs/PLUGIN-MAP.md.
#   3. DOC COUNTS   — per-plugin skill/agent counts stated in README.md and
#      docs/PLUGIN-MAP.md match the files on disk, plus the headline totals in
#      the README intro AND the docs/PLUGIN-MAP.md header line ("N plugins and
#      M+ skills").
#   4. DIAGRAM      — node labels in docs/diagrams/plugin-relationships.d2 name a
#      plugin that exists and state a count matching disk. Guards the #1523
#      command-analytics / sync drift class. The rendered .svg is Check 6's job.
#   5. RULE REVIEWED — every .claude/rules/*.md carries a `reviewed:` frontmatter
#      field with a real YYYY-MM-DD value (not the `YYYY-MM-DD` placeholder), so
#      the stale-reviewed-date currency check is measurable (#1851).
#   6. DIAGRAM SVG  — the COMMITTED docs/diagrams/plugin-relationships.svg renders
#      the same per-plugin labels the .d2 source states. Check 4 reads the .d2
#      only, so a .d2 edit committed without re-rendering left the published
#      diagram silently stale at STATUS=OK — exactly what happened after #2450
#      (git 38→42, code-quality 15→16, documentation 5→8) (#2453). ERROR, not
#      WARN: `--strict` is the always-on required gate in plugin-pr-checks.yml,
#      and a staleness check that cannot turn it red is not a gate.
#      KNOWN LIMIT: it compares rendered label TEXT only, so it needs no d2
#      binary and ignores layout/styling churn — but it therefore cannot tell a
#      correctly re-rendered .svg from one hand-patched to agree with the .d2.
#      Re-render with `d2 <src> <out>`; do not hand-edit the .svg. Without d2
#      (cloud sessions), the docs-refresh skill gives the install path.
#   7. README SKILL ROWS — a `/<ns>:<name>` invocation path used as the LEADING
#      table cell of a plugin README row resolves to a skill directory. Guards
#      the phantom-row class (#2453: git-plugin advertised
#      `/git:resolve-conflicts`, which never existed). Resolution is EXACT
#      (`<ns>-<name>/` or `<name>/`) — a shorthand that resolves to nothing is a
#      finding, not a tolerated alias — and namespace-aware: the row is resolved
#      against the plugins that own `<ns>` as well as the README's own plugin, so
#      a legitimate cross-plugin row cannot false-positive.
#      KNOWN LIMIT — coverage is PARTIAL and modest. The leading-cell regex
#      matches ~60 rows across 9 of the 44 plugin READMEs; plugins that catalogue
#      skills as headings instead (agent-patterns' `#### \`/meta:assimilate\``,
#      blueprint, configure, testing, project) are outside it entirely. It is a
#      cheap gate on the rows it does see, not a corpus-wide index audit.
#      The REVERSE direction (a skill directory named nowhere in its README) is
#      Check 10's job.
#
#   8. README SKILL TABLES — in a plugin README table whose first header cell is
#      `Skill`/`Skills`, a leading cell holding a bare hyphenated skill name
#      (`workflow-parallel-issues`, optionally backticked) must name a directory
#      under <plugin>/skills/. Check 7 only sees `/<ns>:<name>` leading cells, so
#      a table whose leading cell is the bare name and whose command sits in the
#      second column (#3149: workflow-orchestration listed two skills that never
#      existed) was invisible. Tables under a heading containing "planned",
#      "roadmap", "future" or "todo" are exempt - they declare intent, not
#      presence. EXACT match; a shorthand (`ground-response` for
#      `prompt-engineering-ground-response`) is a finding. ERROR severity.
#   9. LOCAL SKILL NAMES — no repo-local .claude/skills/<dir> takes, as its
#      directory or frontmatter `name:`, a skill name Claude Code bundles
#      (BUNDLED_SKILL_NAMES), and CLAUDE.md, .claude/rules/*.md and
#      .claude/skills/**/*.md never invoke such a name as a backticked
#      `/<name>`. A session started outside this repo resolves that name to the
#      bundled skill, so the pointer loads an unrelated guide (#3185:
#      `/marketplace-authoring` loaded Claude Code's mods guide). A prose mention of
#      the bundled name without the slash is not a pointer and is not flagged.
#      ERROR severity.
#  10. README SKILL COVERAGE — every <plugin>/skills/<name>/ holding a SKILL.md
#      is named somewhere in <plugin>/README.md: the directory name, or an
#      invocation path for it (`/<ns>:<rest>`, `/<plugin-prefix>:<name>`), each
#      bounded so a longer name does not satisfy a shorter one. Layout is not
#      checked: a heading, a table row in any column, or prose all count (#3164,
#      option C; layout auditing waits until a malformed row is observed).
#      #3149's README omitted two skills and no check noticed. WARN severity,
#      against a shrink-only baseline (scripts/docs-index-readme-baseline.txt,
#      `<plugin>/<skill>` per line) holding the 17 omissions present when the
#      check landed; a new omission is readme_skill_missing, and a baseline
#      entry that is now named or no longer exists is readme_baseline_stale.
#
# Emits the structured KEY=value / STATUS= convention
# (.claude/rules/structured-script-output.md) so scheduled-audits can roll it up.
#
# Usage:
#   check-docs-index.sh [--project-dir <path>] [--issue-body] [--strict]
#
#   --project-dir   Repo root to audit (default: git toplevel, else cwd)
#   --issue-body    Emit a markdown issue body (empty when clean) instead of the
#                   structured section — for the scheduled-audits workflow
#   --strict        Exit 1 when drift is found (default: always exit 0)
set -uo pipefail

proj_dir=""
emit_issue_body=false
strict=false

while [ $# -gt 0 ]; do
  case "$1" in
    --project-dir) proj_dir="$2"; shift 2 ;;
    --issue-body) emit_issue_body=true; shift ;;
    --strict) strict=true; shift ;;
    *) shift ;;
  esac
done

if [ -z "$proj_dir" ]; then
  proj_dir="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
fi

claude_md="$proj_dir/CLAUDE.md"
rules_dir="$proj_dir/.claude/rules"
marketplace="$proj_dir/.claude-plugin/marketplace.json"
rp_config="$proj_dir/release-please-config.json"
rp_manifest="$proj_dir/.release-please-manifest.json"
plugin_map="$proj_dir/docs/PLUGIN-MAP.md"
diagram_d2="$proj_dir/docs/diagrams/plugin-relationships.d2"
diagram_svg="$proj_dir/docs/diagrams/plugin-relationships.svg"

# Skill names Claude Code ships as bundled skills (Check 9). Append a name when a
# release notes a new bundled skill that could shadow a repo-local one.
BUNDLED_SKILL_NAMES=(plugin-authoring)

issue_count=0
declare -a issues=()

add_issue() {
  # add_issue <severity> <type> <message>
  issues+=("  - SEVERITY=$1 TYPE=$2 MSG=$3")
  issue_count=$((issue_count + 1))
}

# --- Check 1: rules index vs disk ---------------------------------------------
rules_on_disk="$(find "$rules_dir" -maxdepth 1 -name '*.md' -type f 2>/dev/null \
  | sed "s#$rules_dir/##" | sort)"
# Only the FIRST cell of table rows inside the `## Rules` section counts. A
# whole-file grep let a row appended after the table (it renders as stray text
# under another heading) or a prose mention satisfy the index (#2838 A-5).
rules_in_table="$(awk '
    /^## / { in_rules = ($0 ~ /^## Rules[ \t]*$/); next }
    in_rules && /^\|/ {
      split($0, cells, "|")
      if (match(cells[2], /\.claude\/rules\/[a-z0-9-]+\.md/))
        print substr(cells[2], RSTART + 14, RLENGTH - 14)
    }
  ' "$claude_md" 2>/dev/null | sort -u)"

missing_from_table="$(comm -23 <(printf '%s\n' "$rules_on_disk") <(printf '%s\n' "$rules_in_table"))"
missing_from_disk="$(comm -13 <(printf '%s\n' "$rules_on_disk") <(printf '%s\n' "$rules_in_table"))"

while IFS= read -r rule; do
  [ -n "$rule" ] && add_issue WARN rule_not_indexed "$rule exists but is absent from the CLAUDE.md Rules table"
done <<< "$missing_from_table"

while IFS= read -r rule; do
  [ -n "$rule" ] && add_issue ERROR rule_table_dangling "CLAUDE.md Rules table lists $rule but no such file exists"
done <<< "$missing_from_disk"

rules_disk_count="$(printf '%s\n' "$rules_on_disk" | grep -c . || true)"
rules_table_count="$(printf '%s\n' "$rules_in_table" | grep -c . || true)"

# --- Check 2: plugin maps agree -----------------------------------------------
mkt_set="$(jq -r '.plugins[].name' "$marketplace" 2>/dev/null | sort)"
rp_set="$(jq -r '.packages | keys[]' "$rp_config" 2>/dev/null | grep -v '^\.$' | sed 's#^plugins/##' | sort)"
manifest_set="$(jq -r 'keys[]' "$rp_manifest" 2>/dev/null | grep -v '^\.$' | sed 's#^plugins/##' | sort)"
# The plugin names in the sets above are bare; the directories sit in plugins/.
plugins_dir="$proj_dir/plugins"
disk_set="$(find "$plugins_dir" -mindepth 1 -maxdepth 1 -type d -name '*-plugin' 2>/dev/null \
  | sed "s#$plugins_dir/##" | sort)"

compare_sets() {
  # compare_sets <label-a> <set-a> <label-b> <set-b>
  local only_a only_b
  only_a="$(comm -23 <(printf '%s\n' "$2") <(printf '%s\n' "$4"))"
  only_b="$(comm -13 <(printf '%s\n' "$2") <(printf '%s\n' "$4"))"
  while IFS= read -r p; do
    [ -n "$p" ] && add_issue ERROR plugin_map_drift "$p in $1 but missing from $3"
  done <<< "$only_a"
  while IFS= read -r p; do
    [ -n "$p" ] && add_issue ERROR plugin_map_drift "$p in $3 but missing from $1"
  done <<< "$only_b"
}

compare_sets "marketplace.json" "$mkt_set" "release-please-config.json" "$rp_set"
compare_sets "marketplace.json" "$mkt_set" ".release-please-manifest.json" "$manifest_set"
compare_sets "marketplace.json" "$mkt_set" "plugin dirs on disk" "$disk_set"

# PLUGIN-MAP.md is prose, so check presence (substring) rather than exact set.
while IFS= read -r p; do
  [ -n "$p" ] || continue
  grep -q "$p" "$plugin_map" 2>/dev/null || add_issue WARN plugin_map_missing "$p not mentioned in docs/PLUGIN-MAP.md"
done <<< "$mkt_set"

mkt_count="$(printf '%s\n' "$mkt_set" | grep -c . || true)"

# --- Check 3: per-plugin skill/agent counts in README + PLUGIN-MAP -------------
# Each plugin's skill count = number of skill.md files (case-insensitive) under
# <plugin>/skills/; agent count = *.md files under <plugin>/agents/. The README
# and PLUGIN-MAP tables state these as `| **name** | N |` or `| name | N + M
# agent(s) |`. Zero-false-positive: only a table row whose FIRST cell is exactly
# the plugin name (optionally bold) and whose count cell starts with an integer
# is compared. Rows a doc omits (PLUGIN-MAP only covers the tier plugins) are
# skipped, not flagged.
readme_md="$proj_dir/README.md"

skill_count() { find "$plugins_dir/$1/skills" -iname 'skill.md' 2>/dev/null | grep -c . || true; }
agent_count() { find "$plugins_dir/$1/agents" -name '*.md' -type f 2>/dev/null | grep -c . || true; }

# stated_rows <file> <plugin-name> -> emits "<lineno> <skills> <agents|-1>" per
# matching first-cell row (agents=-1 when the cell states no agent count).
stated_rows() {
  awk -v name="$2" -F'|' '
    NF < 3 { next }
    {
      cell = $2
      gsub(/^[ \t]+|[ \t]+$/, "", cell)
      gsub(/\*\*/, "", cell)
      if (cell != name) next
      cnt = $3
      gsub(/^[ \t]+|[ \t]+$/, "", cnt)
      if (!match(cnt, /^[0-9]+/)) next
      sk = substr(cnt, 1, RLENGTH)
      ag = -1
      if (match(cnt, /\+[ ]*[0-9]+[ ]*agent/)) {
        a = substr(cnt, RSTART, RLENGTH); gsub(/[^0-9]/, "", a); ag = a
      }
      print FNR, sk, ag
    }
  ' "$1"
}

total_skills=0
total_agents=0
while IFS= read -r p; do
  [ -n "$p" ] || continue
  cs="$(skill_count "$p")"
  ca="$(agent_count "$p")"
  total_skills=$((total_skills + cs))
  total_agents=$((total_agents + ca))
  for doc in "$readme_md" "$plugin_map"; do
    [ -f "$doc" ] || continue
    docname="$(basename "$doc")"
    while read -r lineno st_sk st_ag; do
      [ -n "$st_sk" ] || continue
      if [ "$st_sk" -ne "$cs" ]; then
        add_issue WARN doc_count_drift "$docname:$lineno states $p has $st_sk skills but $cs exist on disk"
      fi
      if [ "$st_ag" -ne -1 ] && [ "$st_ag" -ne "$ca" ]; then
        add_issue WARN doc_count_drift "$docname:$lineno states $p has $st_ag agents but $ca exist on disk"
      fi
    done <<< "$(stated_rows "$doc" "$p")"
  done
done <<< "$disk_set"

# Headline totals in README intro ("N Claude Code plugins ... and M agents").
if [ -f "$readme_md" ]; then
  hp="$(grep -oE '[0-9]+ Claude Code plugins' "$readme_md" | head -1 | grep -oE '^[0-9]+' || true)"
  if [ -n "$hp" ] && [ "$hp" -ne "$mkt_count" ]; then
    add_issue WARN doc_count_drift "README.md headline states $hp plugins but marketplace lists $mkt_count"
  fi
  ha="$(grep -oE 'and [0-9]+ agents' "$readme_md" | head -1 | grep -oE '[0-9]+' || true)"
  if [ -n "$ha" ] && [ "$ha" -ne "$total_agents" ]; then
    add_issue WARN doc_count_drift "README.md headline states $ha agents but $total_agents exist on disk"
  fi
  hsfloor="$(grep -oE '[0-9]+\+ skills' "$readme_md" | head -1 | grep -oE '^[0-9]+' || true)"
  if [ -n "$hsfloor" ] && [ "$total_skills" -lt "$hsfloor" ]; then
    add_issue WARN doc_count_drift "README.md headline claims ${hsfloor}+ skills but only $total_skills exist on disk"
  fi
fi

# Headline totals in the PLUGIN-MAP.md header ("N plugins and M+ skills").
# The plugin count is exact (must equal marketplace); the skill count is a
# floor ("M+ skills") so disk only has to be >= M. This header line drifted
# silently because nothing parsed it — the README headline guard above did
# not cover PLUGIN-MAP.md. (#1948)
if [ -f "$plugin_map" ]; then
  mp="$(grep -oE '[0-9]+ plugins' "$plugin_map" | head -1 | grep -oE '^[0-9]+' || true)"
  if [ -n "$mp" ] && [ "$mp" -ne "$mkt_count" ]; then
    add_issue WARN doc_count_drift "PLUGIN-MAP.md header states $mp plugins but marketplace lists $mkt_count"
  fi
  mpsfloor="$(grep -oE '[0-9]+\+ skills' "$plugin_map" | head -1 | grep -oE '^[0-9]+' || true)"
  if [ -n "$mpsfloor" ] && [ "$total_skills" -lt "$mpsfloor" ]; then
    add_issue WARN doc_count_drift "PLUGIN-MAP.md header claims ${mpsfloor}+ skills but only $total_skills exist on disk"
  fi
fi

# --- Check 4: plugin-relationships.d2 node labels vs disk ----------------------
# The diagram source states each plugin's count as `label: "<name>\n<N> skills"`
# or `label: "<name>\n<N> skills + <M> agent(s)"`. A node naming a plugin that no
# longer exists on disk is dead (the #1523 command-analytics / sync drift); a node
# whose stated count diverges from disk is stale. The rendered .svg is compared
# separately by Check 6 — this check guards the .d2 source. Zero-false-positive:
# only `label:` lines whose text matches `<name>\n<int> skill` are compared; the
# title and tier-label nodes (no `\nN skill`) are skipped.
diagram_nodes=0
if [ -f "$diagram_d2" ]; then
  while IFS='|' read -r dn_name dn_sk dn_ag; do
    [ -n "$dn_name" ] || continue
    diagram_nodes=$((diagram_nodes + 1))
    dn_dir="${dn_name}-plugin"
    if [ ! -d "$plugins_dir/$dn_dir" ]; then
      add_issue ERROR diagram_node_dangling "plugin-relationships.d2 has a '$dn_name' node but $dn_dir does not exist on disk"
      continue
    fi
    cs="$(skill_count "$dn_dir")"
    ca="$(agent_count "$dn_dir")"
    if [ "$dn_sk" -ne "$cs" ]; then
      add_issue WARN diagram_count_drift "plugin-relationships.d2 states $dn_name has $dn_sk skills but $cs exist on disk"
    fi
    if [ "$dn_ag" -ne -1 ] && [ "$dn_ag" -ne "$ca" ]; then
      add_issue WARN diagram_count_drift "plugin-relationships.d2 states $dn_name has $dn_ag agents but $ca exist on disk"
    fi
  done <<< "$(awk '
    match($0, /label: "[a-z0-9-]+\\n[0-9]+ skill/) {
      seg = substr($0, RSTART + 8)            # drop label: "
      q = index(seg, "\\n"); name = substr(seg, 1, q - 1)
      rest = substr(seg, q + 2)               # after \n
      match(rest, /^[0-9]+/); sk = substr(rest, 1, RLENGTH)
      ag = -1
      if (match(rest, /\+[ ]*[0-9]+[ ]*agent/)) {
        a = substr(rest, RSTART, RLENGTH); gsub(/[^0-9]/, "", a); ag = a
      }
      print name "|" sk "|" ag
    }
  ' "$diagram_d2")"
fi

# --- Check 5: rule reviewed: frontmatter presence + placeholder ---------------
# ENFORCE (#1851): every .claude/rules/*.md must carry a `reviewed:` frontmatter
# field, and its value must be a real date, not the `YYYY-MM-DD` placeholder. A
# missing or placeholder value makes the "stale reviewed date" currency check
# unmeasurable. WARN, matching the sibling drift checks (weekly scheduled-audits
# roll-up), never a hard ERROR. Only the file's OWN frontmatter block (leading
# `---` … `---`) is inspected — `YYYY-MM-DD` in a documented body example is not
# flagged.
rules_checked=0
while IFS= read -r rule_file; do
  [ -n "$rule_file" ] || continue
  rules_checked=$((rules_checked + 1))
  rule_name="${rule_file##*/}"
  # reviewed_state: MISSING (no field), PLACEHOLDER (value contains YYYY), or the
  # value itself. awk `exit` always runs END, so carry state in a variable.
  reviewed_state="$(awk '
    NR==1 && $0!="---" { exit }
    NR==1 { infm=1; next }
    infm && /^---$/ { exit }
    infm && /^reviewed:/ {
      val=$0; sub(/^reviewed:[ \t]*/, "", val)
      gsub(/[ \t\r]+$/, "", val)
      found=1
      if (val ~ /YYYY/) state="PLACEHOLDER"; else state=val
      exit
    }
    END { if (!found) print "MISSING"; else print state }
  ' "$rule_file")"

  if [ "$reviewed_state" = "MISSING" ]; then
    add_issue WARN rule_reviewed_missing "$rule_name lacks a reviewed: frontmatter field"
  elif [ "$reviewed_state" = "PLACEHOLDER" ]; then
    add_issue WARN rule_reviewed_placeholder "$rule_name has a reviewed: YYYY-MM-DD placeholder, not a real date"
  fi
done < <(find "$rules_dir" -maxdepth 1 -name '*.md' -type f 2>/dev/null | sort)

# --- Check 6: committed .svg matches the .d2 source ---------------------------
# The .svg is GENERATED (`d2 <src> <out>`) and must never be hand-edited, but it
# is also COMMITTED — so it is the artefact readers actually see, and a .d2 edit
# landed without re-rendering leaves it stale with nothing to catch it (#2453).
# Compares only the per-plugin node label text ("<N> skills[ + <M> agent(s)]")
# that Check 4 already parses out of the .d2, so it needs no d2 binary and is
# blind to layout/styling churn. ERROR severity so `--strict` — the always-on,
# path-filter-free required step in plugin-pr-checks.yml — actually goes red:
# the PR shape that produced #2453 (edit the .d2, skip the render) must not
# merge green. Degrades silently when either file is absent (…SVG_NODES=0).
diagram_svg_nodes=0
# Cloud sessions have no d2 and no api.github.com (#3487); the skill holds the
# github.com release-download path.
d2_install_hint=" (no d2 installed: .claude/skills/docs-refresh/SKILL.md § Cloud sessions)"
if [ -f "$diagram_d2" ] && [ -f "$diagram_svg" ]; then
  # One "<name>|<label>" row per rendered node, from the d2-emitted tspan pair.
  svg_pairs="$(grep -o '>[a-z0-9-]*</tspan><tspan[^>]*>[0-9]* skill[^<]*</tspan>' "$diagram_svg" 2>/dev/null \
    | sed -E 's#^>([a-z0-9-]*)</tspan><tspan[^>]*>(.*)</tspan>$#\1|\2#')"

  while IFS='|' read -r dn_name dn_label; do
    [ -n "$dn_name" ] || continue
    diagram_svg_nodes=$((diagram_svg_nodes + 1))
    svg_label="$(printf '%s\n' "$svg_pairs" | grep -m1 "^${dn_name}|" | cut -d'|' -f2-)"
    if [ -z "$svg_label" ]; then
      add_issue ERROR diagram_svg_node_missing \
        "plugin-relationships.svg has no '$dn_name' node; re-render with: d2 docs/diagrams/plugin-relationships.d2 docs/diagrams/plugin-relationships.svg$d2_install_hint"
    elif [ "$svg_label" != "$dn_label" ]; then
      add_issue ERROR diagram_svg_stale \
        "plugin-relationships.svg renders $dn_name as '$svg_label' but the .d2 states '$dn_label'; re-render with: d2 docs/diagrams/plugin-relationships.d2 docs/diagrams/plugin-relationships.svg$d2_install_hint"
    fi
  done <<< "$(awk '
    match($0, /label: "[a-z0-9-]+\\n[0-9]+ skill/) {
      seg = substr($0, RSTART + 8)            # drop label: "
      q = index(seg, "\\n"); name = substr(seg, 1, q - 1)
      rest = substr(seg, q + 2)               # after \n
      e = index(rest, "\"")                   # up to the closing quote
      if (e > 0) rest = substr(rest, 1, e - 1)
      print name "|" rest
    }
  ' "$diagram_d2")"
fi

# --- Check 7: plugin README `/<ns>:<name>` rows resolve to a skill dir ---------
# A leading-cell invocation path is a claim that the skill is invocable. Two
# deliberate properties, both learned from review:
#   * Resolution is EXACT — `<ns>-<name>/` or `<name>/`, no prefix tolerance. A
#     row whose path resolves to nothing is reported even when a LONGER
#     directory shares its prefix; that shape is the defect, not an alias.
#     (`/evaluate:plugin` vs `evaluate-plugin-batch/` was exactly that, and is
#     fixed in the README rather than tolerated here.)
#   * Resolution is NAMESPACE-AWARE — a row's `<ns>` selects which plugins may
#     satisfy it: the README's own plugin, the `<ns>-plugin` directory, and any
#     plugin already owning skills prefixed `<ns>-`. A legitimate cross-plugin
#     row (git-plugin's README citing `/taskwarrior:task-claim`) therefore
#     resolves instead of hard-ERRORing on a required gate.
# Coverage is partial by construction — see the KNOWN LIMIT in the header.
readme_skill_rows=0
readme_row_plugins=0

# namespace -> owning plugin dirs, from `<ns>-<rest>` skill directory names.
declare -A ns_owner=()
while IFS= read -r p; do
  [ -n "$p" ] || continue
  [ -d "$plugins_dir/$p/skills" ] || continue
  while IFS= read -r d; do
    [ -n "$d" ] || continue
    ns="${d%%-*}"
    case " ${ns_owner[$ns]:-} " in
      *" $p "*) ;;
      *) ns_owner[$ns]="${ns_owner[$ns]:-} $p" ;;
    esac
  done < <(find "$plugins_dir/$p/skills" -maxdepth 1 -mindepth 1 -type d 2>/dev/null | sed 's#.*/##')
done <<< "$disk_set"

while IFS= read -r p; do
  [ -n "$p" ] || continue
  p_readme="$plugins_dir/$p/README.md"
  if [ ! -f "$p_readme" ] || [ ! -d "$plugins_dir/$p/skills" ]; then continue; fi

  rows="$(grep -oE '^\| *`?/[a-z0-9-]+:[a-z0-9-]+`? *\|' "$p_readme" 2>/dev/null \
    | sed -E 's#^\| *`?/([a-z0-9-]+):([a-z0-9-]+)`? *\|$#\1|\2#' | sort -u)"
  [ -n "$rows" ] && readme_row_plugins=$((readme_row_plugins + 1))

  while IFS='|' read -r row_ns row_name; do
    [ -n "$row_name" ] || continue
    readme_skill_rows=$((readme_skill_rows + 1))

    # Candidate plugins for this row's namespace, own plugin first, deduped.
    cand_plugins=""
    for cp in "$p" "${row_ns}-plugin" ${ns_owner[$row_ns]:-}; do
      [ -d "$plugins_dir/$cp/skills" ] || continue
      case " $cand_plugins " in *" $cp "*) continue ;; esac
      cand_plugins="$cand_plugins $cp"
    done

    resolved=false
    for cp in $cand_plugins; do
      for cand in "${row_ns}-${row_name}" "$row_name"; do
        if [ -d "$plugins_dir/$cp/skills/$cand" ]; then
          resolved=true
          break 2
        fi
      done
    done
    if [ "$resolved" = false ]; then
      add_issue ERROR readme_row_dangling \
        "$p/README.md lists /$row_ns:$row_name but no matching skill directory exists (searched:$cand_plugins)"
    fi
  done <<< "$rows"
done <<< "$disk_set"

# --- Check 8: plugin README skill-table leading cells resolve to a skill dir ---
# See header (#3149). Table = contiguous `|` lines; it is a skill table when its
# first header cell is Skill/Skills. Data rows are the lines after the separator.
readme_table_rows=0
while IFS= read -r p; do
  [ -n "$p" ] || continue
  p_readme="$plugins_dir/$p/README.md"
  if [ ! -f "$p_readme" ] || [ ! -d "$plugins_dir/$p/skills" ]; then continue; fi
  while IFS= read -r t_name; do
    [ -n "$t_name" ] || continue
    readme_table_rows=$((readme_table_rows + 1))
    if [ ! -d "$plugins_dir/$p/skills/$t_name" ]; then
      add_issue ERROR readme_table_row_dangling \
        "$p/README.md skill table lists $t_name but $p/skills/$t_name/ does not exist"
    fi
  done < <(awk '
    /^#+ / { planned = (tolower($0) ~ /planned|roadmap|future|todo/); intab = 0; next }
    /^\|/ {
      split($0, c, "|"); cell = c[2]
      gsub(/^[ \t`*]+|[ \t`*]+$/, "", cell)
      if (!intab) { intab = 1; hdr = (tolower(cell) ~ /^skills?$/); next }
      if (cell ~ /^[-: ]+$/) next
      if (hdr && !planned && cell ~ /^[a-z0-9]+(-[a-z0-9]+)+$/) print cell
      next
    }
    { intab = 0 }
  ' "$p_readme")
done <<< "$disk_set"

# --- Check 9: repo-local skill names vs Claude Code bundled skills -------------
# See header (#3185). A repo-local skill sharing a bundled skill's name loses to
# the bundled one in any session started outside this repo, so a `/<name>`
# pointer in CLAUDE.md loads the wrong guide there.
local_skills=0
local_skills_dir="$proj_dir/.claude/skills"
if [ -d "$local_skills_dir" ]; then
  for ls_dir in "$local_skills_dir"/*/; do
    [ -f "${ls_dir}SKILL.md" ] || continue
    local_skills=$((local_skills + 1))
    ls_base="$(basename "$ls_dir")"
    ls_fm_name="$(awk 'NR==1 && $0!="---" {exit} NR>1 && $0=="---" {exit} NR>1 && /^name:/ {sub(/^name:[ \t]*/, ""); print; exit}' "${ls_dir}SKILL.md" | tr -d '\r')"
    for bs_name in "${BUNDLED_SKILL_NAMES[@]}"; do
      if [ "$ls_base" = "$bs_name" ] || [ "$ls_fm_name" = "$bs_name" ]; then
        add_issue ERROR local_skill_name_collision \
          ".claude/skills/$ls_base (name: ${ls_fm_name:-unset}) collides with the Claude Code bundled skill $bs_name; rename it"
      fi
    done
  done
fi
for bs_name in "${BUNDLED_SKILL_NAMES[@]}"; do
  bs_scan=()
  [ -f "$claude_md" ] && bs_scan+=("CLAUDE.md")
  while IFS= read -r bs_f; do
    [ -n "$bs_f" ] && bs_scan+=("$bs_f")
  done < <(cd "$proj_dir" && find .claude/rules .claude/skills -name '*.md' -type f 2>/dev/null | sort)
  [ "${#bs_scan[@]}" -gt 0 ] || continue
  while IFS= read -r bs_hit; do
    [ -n "$bs_hit" ] || continue
    add_issue ERROR bundled_skill_pointer \
      "${bs_hit%%:*}:$(printf '%s' "$bs_hit" | cut -d: -f2): invokes \`/$bs_name\`, which resolves to the Claude Code bundled skill outside this repo"
  done < <(cd "$proj_dir" && grep -HnF "\`/$bs_name\`" "${bs_scan[@]}" 2>/dev/null)
done

# --- Check 10: every skill directory is named in its plugin README -------------
# See header (#3164). A skill counts as mentioned when its README contains the
# directory name, or an invocation path for it (`/<ns>:<rest>` from the name's
# first segment, or `/<plugin-prefix>:<name>` with or without the prefix
# repeated). Every form is bounded by non-[a-z0-9-] characters, so `alpha-one`
# is not satisfied by a mention of `alpha-one-two`.
readme_skills_checked=0
readme_skills_baselined=0
readme_baseline="$proj_dir/scripts/docs-index-readme-baseline.txt"
declare -A readme_baseline_set=()
if [ -f "$readme_baseline" ]; then
  while IFS= read -r bl_entry; do
    bl_entry="${bl_entry%%#*}"
    bl_entry="${bl_entry//[[:space:]]/}"
    [ -n "$bl_entry" ] && readme_baseline_set[$bl_entry]=1
  done < "$readme_baseline"
fi

readme_mentions() {
  # readme_mentions <readme> <plugin> <skill> — exit 0 when the skill is named
  local rm_pre="${2%-plugin}" rm_s="$3"
  local rm_ns="${rm_s%%-*}" rm_rest="${rm_s#*-}" rm_b='([^a-z0-9-]|$)'
  grep -qE -- "(^|[^a-z0-9-])${rm_s}${rm_b}|/${rm_ns}:${rm_rest}${rm_b}|/${rm_pre}:${rm_s}${rm_b}|/${rm_pre}:${rm_s#"$rm_pre"-}${rm_b}" "$1"
}

while IFS= read -r p; do
  [ -n "$p" ] || continue
  p_readme="$plugins_dir/$p/README.md"
  if [ ! -f "$p_readme" ] || [ ! -d "$plugins_dir/$p/skills" ]; then continue; fi
  for rs_dir in "$plugins_dir/$p/skills"/*/; do
    [ -f "${rs_dir}SKILL.md" ] || continue
    rs_name="$(basename "$rs_dir")"
    readme_skills_checked=$((readme_skills_checked + 1))
    readme_mentions "$p_readme" "$p" "$rs_name" && continue
    if [ -n "${readme_baseline_set[$p/$rs_name]:-}" ]; then
      readme_skills_baselined=$((readme_skills_baselined + 1))
      continue
    fi
    add_issue WARN readme_skill_missing \
      "plugins/$p/skills/$rs_name/ is named nowhere in plugins/$p/README.md; add it to the README's skill list"
  done
done <<< "$disk_set"

# Shrink-only: an entry that is now mentioned, or whose skill is gone, is stale.
for bl_entry in "${!readme_baseline_set[@]}"; do
  bl_plugin="${bl_entry%%/*}"
  bl_skill="${bl_entry#*/}"
  if [ ! -f "$plugins_dir/$bl_plugin/skills/$bl_skill/SKILL.md" ] \
    || readme_mentions "$plugins_dir/$bl_plugin/README.md" "$bl_plugin" "$bl_skill" 2>/dev/null; then
    add_issue WARN readme_baseline_stale \
      "$bl_entry is in scripts/docs-index-readme-baseline.txt but is now named in its README or no longer exists; delete the entry"
  fi
done

# --- Status -------------------------------------------------------------------
overall_status="OK"
exit_severity=0
for line in "${issues[@]}"; do
  case "$line" in
    *SEVERITY=ERROR*) overall_status="ERROR"; exit_severity=1 ;;
  esac
done
if [ "$overall_status" = "OK" ] && [ "$issue_count" -gt 0 ]; then
  overall_status="WARN"
fi

# --- Output -------------------------------------------------------------------
if [ "$emit_issue_body" = true ]; then
  if [ "$issue_count" -gt 0 ]; then
    echo "## Top-level documentation drift (Layer 1)"
    echo ""
    echo "\`scripts/check-docs-index.sh\` found $issue_count mechanical drift issue(s)."
    echo ""
    echo "| Severity | Type | Detail |"
    echo "|----------|------|--------|"
    for line in "${issues[@]}"; do
      sev="$(printf '%s' "$line" | sed -n 's/.*SEVERITY=\([A-Z]*\).*/\1/p')"
      typ="$(printf '%s' "$line" | sed -n 's/.*TYPE=\([a-z_]*\).*/\1/p')"
      msg="$(printf '%s' "$line" | sed -n 's/.*MSG=//p')"
      echo "| $sev | \`$typ\` | $msg |"
    done
    echo ""
    echo "See \`.claude/rules\` and the Plugin Lifecycle section of the \`/marketplace-authoring\` skill. Tracked under the recurring Layer 1 audit (#1460)."
  fi
else
  echo "=== DOCS INDEX AUDIT ==="
  echo "RULES_ON_DISK=$rules_disk_count"
  echo "RULES_IN_TABLE=$rules_table_count"
  echo "MARKETPLACE_PLUGINS=$mkt_count"
  echo "TOTAL_SKILLS=$total_skills"
  echo "TOTAL_AGENTS=$total_agents"
  echo "DIAGRAM_NODES=$diagram_nodes"
  echo "DIAGRAM_SVG_NODES=$diagram_svg_nodes"
  echo "README_SKILL_ROWS=$readme_skill_rows"
  echo "README_ROW_PLUGINS=$readme_row_plugins"
  echo "README_TABLE_ROWS=$readme_table_rows"
  echo "LOCAL_SKILLS=$local_skills"
  echo "README_SKILLS_CHECKED=$readme_skills_checked"
  echo "README_SKILLS_BASELINED=$readme_skills_baselined"
  echo "RULES_CHECKED=$rules_checked"
  echo "STATUS=$overall_status"
  if [ "$overall_status" != "OK" ]; then
    # REASON= is the first finding at the reported severity as `<TYPE>: <MSG>`,
    # one line, cut to 180 chars, plus ` (+N more)` when other findings exist
    # (.claude/rules/structured-script-output.md, #2760).
    reason=""
    for line in "${issues[@]}"; do
      case "$line" in *"SEVERITY=$overall_status "*) ;; *) continue ;; esac
      [ -z "$reason" ] || continue
      reason_type="${line#*TYPE=}"
      reason_type="${reason_type%% *}"
      reason="$(printf '%s: %s' "$reason_type" "${line#*MSG=}" | tr -s '[:space:]' ' ' | cut -c1-180)"
    done
    [ "$issue_count" -gt 1 ] && reason="$reason (+$((issue_count - 1)) more)"
    echo "REASON=$reason"
  fi
  echo "ISSUE_COUNT=$issue_count"
  if [ "$issue_count" -gt 0 ]; then
    echo "ISSUES:"
    printf '%s\n' "${issues[@]}"
  fi
  echo "=== END DOCS INDEX AUDIT ==="
fi

if [ "$strict" = true ]; then
  exit "$exit_severity"
fi
exit 0
