#!/usr/bin/env bash
# linux-disk-usage — usual-suspects fast-path scan.
#
# Extracts the mechanical "where does disk usually go" step of the
# linux-disk-usage skill into a deterministic artifact. A copy of
# macos-plugin's scan-suspects.sh (plugins cannot share files); only the
# catalog and the banner differ, so port fixes to both. Reads the public
# catalog (suspects.tsv) of KNOWN reclaim targets — dev caches, build-artifact
# dirs, VM images — du's the ones that exist on THIS machine, and emits a ranked
# rollup with the cleanup command and safety tier already attached. It also
# surfaces big directories NOT in the catalog, so real findings feed back into
# the catalog (grow it via PR, scrubbed to patterns).
#
# The agent still owns the judgment the catalog can't encode: reading the honest
# df/lsblk picture (Step 1), deciding which `decision`/`userdata` items to
# actually delete, and discounting reflinked copies `du` bills at full size.
# This script only does the repeatable measurement.
#
# The du/find core is portable BY DESIGN so the regression test runs offline on
# Linux CI against a PLANTED fixture home via the injectable seams:
#   --home-dir <path>   base for catalog `path` targets + default scan root
#   --root <path>       root(s) to scan for build-artifact dirs (repeatable)
#   --catalog <file>    catalog TSV (default: sibling suspects.tsv)
#   --min-mb <n>        unclassified-dir reporting threshold (default 500)
#   --top <n>           rows in the ranked table (default 25)
#   -h, --help          print usage and exit 0 (unknown arguments exit 2)
# The Linux-specific suspects are DATA (catalog rows); elsewhere they simply don't
# exist and are skipped, so there is no Linux guard here (the SKILL enforces it).
#
# Emits the structured KEY=value / STATUS= convention
# (.claude/rules/structured-script-output.md). Exit 0 on a clean run.
set -uo pipefail

home_dir=""
catalog=""
min_mb=500
top_n=25
roots=()

usage() {
  cat <<'USAGE'
Usage: scan-suspects.sh [--home-dir <path>] [--root <path>]... [--catalog <file>]
                        [--min-mb <n>] [--top <n>]

Ranked rollup of known disk reclaim targets (suspects.tsv) present on this
machine, with cleanup command and safety tier, plus big uncatalogued dirs.

  --home-dir <path>   base for catalog `path` targets + default scan root ($HOME)
  --root <path>       root to scan for build-artifact dirs (repeatable)
  --catalog <file>    catalog TSV (default: sibling suspects.tsv)
  --min-mb <n>        unclassified-dir reporting threshold (default 500)
  --top <n>           rows in the ranked table (default 25)
  -h, --help          show this help and exit
USAGE
}

while [ $# -gt 0 ]; do
  case "$1" in
    --home-dir) home_dir="$2"; shift 2 ;;
    --root)     roots+=("$2"); shift 2 ;;
    --catalog)  catalog="$2"; shift 2 ;;
    --min-mb)   min_mb="$2"; shift 2 ;;
    --top)      top_n="$2"; shift 2 ;;
    -h|--help)  usage; exit 0 ;;
    *)
      echo "scan-suspects.sh: unknown argument: $1" >&2
      usage >&2
      echo "STATUS=ERROR_BAD_ARG"
      exit 2
      ;;
  esac
done

: "${home_dir:=$HOME}"
script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
: "${catalog:=${script_dir}/suspects.tsv}"
[ "${#roots[@]}" -gt 0 ] || roots=("$home_dir")
# A trailing slash (shell tab completion) would make find spell paths unlike the
# catalog pass and break the path comparisons below; strip it, leaving "/".
strip_slash() {
  local p="$1"
  while [ "$p" != "/" ] && [ "${p%/}" != "$p" ]; do p=${p%/}; done
  printf '%s' "$p"
}
home_dir="$(strip_slash "$home_dir")"
for i in "${!roots[@]}"; do roots[i]="$(strip_slash "${roots[i]}")"; done
min_kb=$(( min_mb * 1024 ))

# KB -> human (input already in KB; 1 unit == 1 KiB).
hsize() {
  awk -v k="$1" 'BEGIN{
    u="KMGT"; s=k; i=1;
    while (s>=1024 && i<4) { s/=1024; i++ }
    if (i==1) printf "%d%s", s, substr(u,i,1);
    else      printf "%.1f%s", s, substr(u,i,1)
  }'
}

# Accumulators for the ranked table + tier totals. Newline-delimited
# "size_kb<TAB>tier<TAB>id<TAB>path" records; paths never contain a tab.
results=""
reported=""              # newline-delimited reported paths, for unclassified exclusion
safe_kb=0; decision_kb=0; userdata_kb=0

record() {  # size_kb tier id path
  results+="$1	$2	$3	$4
"
  reported+="$4
"
  case "$2" in
    safe)     safe_kb=$(( safe_kb + $1 )) ;;
    decision) decision_kb=$(( decision_kb + $1 )) ;;
    userdata) userdata_kb=$(( userdata_kb + $1 )) ;;
  esac
}

echo "=== LINUX DISK SUSPECTS SCAN ==="
echo "HOME_DIR=$home_dir"
echo "ROOTS=${roots[*]}"
echo "CATALOG=$catalog"
echo "MIN_MB=$min_mb"

if [ ! -f "$catalog" ]; then
  echo "STATUS=ERROR_NO_CATALOG"
  exit 1
fi

# --- Pass 1: fixed-path suspects -------------------------------------------
echo "--- FIXED-PATH SUSPECTS ---"
# shellcheck disable=SC2034  # regen,note are catalog columns for humans, not read here
while IFS=$'\t' read -r kind id target marker tier command regen note; do
  case "$kind" in \#*|kind|"") continue ;; esac
  [ "$kind" = "path" ] || continue
  case "$target" in
    /*) p="$target" ;;
    *)  p="$home_dir/$target" ;;
  esac
  [ -e "$p" ] || continue
  size=$(du -skx "$p" 2>/dev/null | awk 'NR==1{print $1}')
  [ -n "${size:-}" ] || continue
  printf -v qp '%q' "$p"
  cmd=${command//\{dir\}/"$qp"}
  echo "SUSPECT id=$id tier=$tier size_kb=$size path=$p cmd=\"$cmd\""
  record "$size" "$tier" "$id" "$p"
done < "$catalog"

# --- Pass 2: build-artifact dirs under the scan roots ----------------------
echo "--- BUILD-ARTIFACT DIRS ---"
# shellcheck disable=SC2034  # regen,note are catalog columns for humans, not read here
while IFS=$'\t' read -r kind id target marker tier command regen note; do
  case "$kind" in \#*|kind|"") continue ;; esac
  [ "$kind" = "dir" ] || continue
  for root in "${roots[@]}"; do
    [ -d "$root" ] || continue
    # A bare basename matches with -name; a multi-component target
    # (e.g. .claude/worktrees) matches the path suffix, and {parent} plus the
    # marker check then refer to the dir containing the whole suffix.
    case "$target" in
      */*) find_test=(-path "*/$target") ;;
      *)   find_test=(-name "$target") ;;
    esac
    while IFS= read -r d; do
      [ -n "$d" ] || continue
      parent=${d%/"$target"}
      if [ "$marker" != "-" ] && [ ! -e "$parent/$marker" ]; then
        continue
      fi
      size=$(du -skx "$d" 2>/dev/null | awk 'NR==1{print $1}')
      [ -n "${size:-}" ] || continue
      printf -v qd '%q' "$d"
      printf -v qparent '%q' "$parent"
      cmd=${command//\{dir\}/"$qd"}
      cmd=${cmd//\{parent\}/"$qparent"}
      echo "SUSPECT id=$id tier=$tier size_kb=$size path=$d cmd=\"$cmd\""
      record "$size" "$tier" "$id" "$d"
    done < <(find "$root" -type d "${find_test[@]}" -prune -print 2>/dev/null)
  done
done < "$catalog"

# A dir is "covered" when it equals, contains, or sits inside a reported path,
# so known suspects don't reappear in later passes as noise.
is_covered() {  # candidate
  local c="$1" r
  while IFS= read -r r; do
    [ -n "$r" ] || continue
    [ "$c" = "$r" ] && return 0
    case "$c" in "$r"/*) return 0 ;; esac   # candidate inside a reported path
    case "$r" in "$c"/*) return 0 ;; esac   # candidate contains a reported path
  done <<EOF
$reported
EOF
  return 1
}

# --- Pass 2b: dirs tagged with CACHEDIR.TAG --------------------------------
# A directory holding a CACHEDIR.TAG whose first line is the spec signature
# (https://bford.info/cachedir/) declares itself a regenerable cache: cargo
# target dirs, uv, pip and many others write one. This catches caches the
# catalog has no row for, wherever a build tool put them. Dirs already
# reported by a catalog row are skipped.
echo "--- CACHEDIR.TAG DIRS ---"
cachedir_sig="Signature: 8a477f597d28d172789f06886806bc55"
for root in "${roots[@]}"; do
  [ -d "$root" ] || continue
  while IFS= read -r tag; do
    [ -n "$tag" ] || continue
    d=${tag%/CACHEDIR.TAG}
    # A tag file without a trailing newline still has its first line read:
    # `read` returns non-zero at EOF but has already filled the variable.
    first_line=""
    IFS= read -r first_line < "$tag" 2>/dev/null || true
    [ "${first_line:0:${#cachedir_sig}}" = "$cachedir_sig" ] || continue
    is_covered "$d" && continue
    size=$(du -skx "$d" 2>/dev/null | awk 'NR==1{print $1}')
    [ -n "${size:-}" ] || continue
    # A tag at the home dir or a scan root, or one level under either, would
    # have the cleanup take a whole top-level tree: make that a decision.
    tag_tier=safe
    up=${d%/*}
    [ -n "$up" ] || up=/
    for top in "$home_dir" "${roots[@]}"; do
      if [ "$d" = "$top" ] || [ "$up" = "$top" ]; then tag_tier=decision; break; fi
    done
    printf -v qd '%q' "$d"
    echo "SUSPECT id=cachedir-tag tier=$tag_tier size_kb=$size path=$d cmd=\"rm -rf -- $qd\""
    record "$size" "$tag_tier" "cachedir-tag" "$d"
  # Shallowest first, so a tagged parent is recorded before a tagged child
  # (the child is then covered) and never the other way round.
  # -xdev keeps to one filesystem, like du -x; .git and node_modules never
  # hold a cache tag worth reporting and are the slowest trees to walk.
  done < <(find "$root" -xdev \( -name .git -o -name node_modules \) -prune \
             -o -type f -name CACHEDIR.TAG -print 2>/dev/null \
             | awk -F/ '{print NF "\t" $0}' | sort -n -s | cut -f2-)
done

# --- Pass 3: unclassified big dirs (feedback loop) -------------------------
# What survives the coverage check is a candidate for a new catalog entry.
echo "--- UNCLASSIFIED (>= ${min_mb}M, not in catalog) ---"
unclassified=""
for root in "${roots[@]}"; do
  [ -d "$root" ] || continue
  while IFS=$'\t' read -r kb path; do
    [ -n "${kb:-}" ] || continue
    [ "$kb" -ge "$min_kb" ] 2>/dev/null || continue
    [ "$path" = "$root" ] && continue
    is_covered "$path" && continue
    unclassified+="$kb	$path
"
  done < <(du -kx -d 2 "$root" 2>/dev/null)
done
if [ -n "$unclassified" ]; then
  # De-nest: biggest first, then skip any dir that is an ancestor or descendant
  # of one already emitted, so a parent and its child don't both appear.
  emitted=""
  count=0
  while IFS=$'\t' read -r kb path; do
    [ -n "${kb:-}" ] || continue
    [ "$count" -ge 15 ] && break
    skip=0
    while IFS= read -r e; do
      [ -n "$e" ] || continue
      case "$path" in "$e"/*) skip=1; break ;; esac
      case "$e" in "$path"/*) skip=1; break ;; esac
    done <<EOF
$emitted
EOF
    [ "$skip" -eq 1 ] && continue
    echo "UNKNOWN size_kb=$kb path=$path"
    emitted+="$path
"
    count=$(( count + 1 ))
  done < <(printf '%s' "$unclassified" | sort -rn)
else
  echo "UNKNOWN none"
fi

# --- Ranked table + tier totals --------------------------------------------
echo "--- RANKED (top ${top_n} by size) ---"
if [ -n "$results" ]; then
  rank=0
  printf '%s' "$results" | sort -rn | head -n "$top_n" | while IFS=$'\t' read -r kb tier id path; do
    [ -n "${kb:-}" ] || continue
    rank=$(( rank + 1 ))
    printf '%d\t%s\t%-8s\t%s\t%s\n' "$rank" "$(hsize "$kb")" "$tier" "$id" "$path"
  done
else
  echo "(no known suspects present)"
fi

echo "--- TIER TOTALS ---"
echo "TIER_SAFE_KB=$safe_kb"
echo "TIER_DECISION_KB=$decision_kb"
echo "TIER_USERDATA_KB=$userdata_kb"
echo "RECLAIMABLE_SAFE=$(hsize "$safe_kb")"
echo "RECLAIMABLE_DECISION=$(hsize "$decision_kb")"
echo "STATUS=OK"
