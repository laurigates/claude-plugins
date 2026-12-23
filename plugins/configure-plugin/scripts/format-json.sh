#!/usr/bin/env bash
# Format JSON files a configure skill just wrote (.mcp.json,
# .claude/settings.json) so they pass the target repo's formatter (#3850).
#
# 1. Always rewrites each file in the biome/prettier default layout: 2-space
#    indent, objects expanded, an array of scalars on one line when that line
#    fits in 80 columns (indent, key and trailing comma included).
# 2. Then runs the repo's own formatter over the files, if one is configured:
#      biome.json / biome.jsonc  -> bunx @biomejs/biome@<v> format --write
#      .prettierrc* / prettier.config.* / "prettier" in package.json
#                                -> npx --yes prettier@<v> --write
#    <v> is the version the repo resolves: node_modules/<pkg>/package.json
#    first, then the package.json range with ^ ~ >= = v stripped. Never the
#    biome.json $schema URL, which can lag (scansift: 2.3.8 vs 2.6.3).
#    No resolvable version: run unpinned and report STATUS=WARN.
#
# Usage: format-json.sh [--project-dir DIR] FILE...
#   FILE paths are relative to DIR (default .). Exit 0 OK/WARN, 1 ERROR, 2 usage.
set -uo pipefail

project_dir="."
files=()
while [ $# -gt 0 ]; do
  case "$1" in
    --project-dir)
      [ $# -ge 2 ] || { echo "usage: format-json.sh [--project-dir DIR] FILE..." >&2; exit 2; }
      project_dir="$2"; shift 2 ;;
    -h|--help) sed -n '2,19p' "$0"; exit 0 ;;
    --) shift; files+=("$@"); break ;;
    -*) echo "unknown option: $1" >&2; exit 2 ;;
    *) files+=("$1"); shift ;;
  esac
done
[ "${#files[@]}" -gt 0 ] || { echo "usage: format-json.sh [--project-dir DIR] FILE..." >&2; exit 2; }
cd "$project_dir" || { echo "cannot enter $project_dir" >&2; exit 2; }

issues=()
add_issue() { issues+=("SEVERITY=$1 TYPE=$2 MSG=$3"); }

# Resolve the version of npm package $1: installed copy, then package.json range.
resolve_version() {
  local pkg="$1" v=""
  if [ -f "node_modules/$pkg/package.json" ]; then
    v="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("version",""))' "node_modules/$pkg/package.json" 2>/dev/null)"
  fi
  if [ -z "$v" ] && [ -f package.json ]; then
    v="$(python3 -c '
import json, re, sys
d = json.load(open("package.json"))
for k in ("devDependencies", "dependencies"):
    r = (d.get(k) or {}).get(sys.argv[1], "")
    m = re.fullmatch(r"[\^~>=v ]*(\d+\.\d+\.\d+(?:-[0-9A-Za-z.]+)?)", r)
    if m:
        print(m.group(1)); break
' "$pkg" 2>/dev/null)"
  fi
  printf '%s' "$v"
}

# Step 1: built-in layout. Missing or invalid files are reported and skipped.
targets=()
for f in "${files[@]}"; do
  if [ ! -f "$f" ]; then add_issue ERROR missing_file "$f"; continue; fi
  if err="$(python3 - "$f" 2>&1 <<'PY'
import json, sys

WIDTH = 80
path = sys.argv[1]
with open(path, encoding="utf-8") as fh:
    data = json.load(fh)

def scalar(v):
    return not isinstance(v, (dict, list))

def enc(v):
    return json.dumps(v, ensure_ascii=False)

def render(v, level, prefix_len, suffix_len):
    """Render v whose first line starts after prefix_len columns."""
    pad = "  " * level
    if isinstance(v, dict):
        if not v:
            return "{}"
        items = list(v.items())
        lines = []
        for i, (k, val) in enumerate(items):
            comma = "," if i < len(items) - 1 else ""
            key = enc(k) + ": "
            inner = "  " * (level + 1)
            lines.append(inner + key + render(val, level + 1, len(inner) + len(key), len(comma)) + comma)
        return "{\n" + "\n".join(lines) + "\n" + pad + "}"
    if isinstance(v, list):
        if not v:
            return "[]"
        if all(scalar(x) for x in v):
            one = "[" + ", ".join(enc(x) for x in v) + "]"
            if prefix_len + len(one) + suffix_len <= WIDTH:
                return one
        inner = "  " * (level + 1)
        lines = []
        for i, x in enumerate(v):
            comma = "," if i < len(v) - 1 else ""
            lines.append(inner + render(x, level + 1, len(inner), len(comma)) + comma)
        return "[\n" + "\n".join(lines) + "\n" + pad + "]"
    return enc(v)

out = render(data, 0, 0, 0) + "\n"
with open(path, "w", encoding="utf-8") as fh:
    fh.write(out)
PY
)"; then
    targets+=("$f")
  else
    add_issue ERROR invalid_json "$f: $(printf '%s' "$err" | tail -n1)"
  fi
done

# Step 2: the repo's own formatter.
formatter="builtin"
version=""
cmd=()
if [ -f biome.json ] || [ -f biome.jsonc ] || [ -f .biome.json ] || [ -f .biome.jsonc ]; then
  formatter="biome"
  version="$(resolve_version @biomejs/biome)"
  runner=(bunx); command -v bunx >/dev/null 2>&1 || runner=(npx --yes)
  cmd=("${runner[@]}" "@biomejs/biome${version:+@$version}" format --write --no-errors-on-unmatched)
elif compgen -G '.prettierrc*' >/dev/null || compgen -G 'prettier.config.*' >/dev/null \
  || { [ -f package.json ] && python3 -c 'import json,sys; sys.exit(0 if "prettier" in json.load(open("package.json")) else 1)' 2>/dev/null; }; then
  formatter="prettier"
  version="$(resolve_version prettier)"
  cmd=(npx --yes "prettier${version:+@$version}" --write)
fi

if [ "$formatter" != "builtin" ] && [ "${#targets[@]}" -gt 0 ]; then
  [ -n "$version" ] || add_issue WARN formatter_version_unresolved "no installed or pinned $formatter version; ran unpinned"
  if ! fout="$("${cmd[@]}" "${targets[@]}" 2>&1)"; then
    add_issue ERROR formatter_failed "$formatter: $(printf '%s' "$fout" | tail -n1)"
  fi
fi

status="OK"
for i in "${issues[@]+"${issues[@]}"}"; do
  case "$i" in SEVERITY=ERROR*) status="ERROR" ;; SEVERITY=WARN*) [ "$status" = OK ] && status="WARN" ;; esac
done

echo "=== FORMAT JSON ==="
echo "PROJECT_DIR=$(pwd)"
echo "FORMATTER=$formatter"
[ -n "$version" ] && echo "FORMATTER_VERSION=$version"
[ "${#cmd[@]}" -gt 0 ] && echo "FORMATTER_COMMAND=${cmd[*]}"
for f in "${targets[@]+"${targets[@]}"}"; do echo "FILE=$f"; done
echo "STATUS=$status"
if [ "$status" != OK ]; then
  first="" count=0
  for i in "${issues[@]}"; do
    case "$i" in "SEVERITY=$status "*) [ -z "$first" ] && first="$i" ;; esac
  done
  count=$(( ${#issues[@]} - 1 ))
  t="${first#*TYPE=}"; t="${t%% MSG=*}"; m="${first#* MSG=}"
  reason="$(printf '%s: %s' "$t" "$m" | tr -s '[:space:]' ' ' | cut -c1-180)"
  [ "$count" -gt 0 ] && reason="$reason (+$count more)"
  echo "REASON=$reason"
fi
echo "ISSUE_COUNT=${#issues[@]}"
if [ "${#issues[@]}" -gt 0 ]; then
  echo "ISSUES:"
  for i in "${issues[@]}"; do echo "  - $i"; done
fi
echo "=== END FORMAT JSON ==="
[ "$status" = ERROR ] && exit 1
exit 0
