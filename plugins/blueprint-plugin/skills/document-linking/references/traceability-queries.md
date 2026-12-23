# document-linking — Traceability Queries

Registry queries for related documents and PRD → PRP → work-order → issue chains.

### Find All Related Documents

```bash
# Get all documents related to a specific ID
get_related() {
  local id="$1"
  local manifest="docs/blueprint/manifest.json"

  # Direct relations from document
  jq -r --arg id "$id" '
    .id_registry.documents[$id].relates_to // [] | .[]
  ' "$manifest"

  # Documents that reference this one
  jq -r --arg id "$id" '
    .id_registry.documents | to_entries[] |
    select(.value.relates_to // [] | any(. == $id)) | .key
  ' "$manifest"
}
```

### Find Implementation Chain

`implements` lives in the frontmatter of PRPs and work-orders; the registry does
not derive it, so the chain is read from the documents.

```bash
# PRD -> PRP -> Work-Orders -> GitHub Issues
get_implementation_chain() {
  local prd_id="$1" links prp prp_id

  # One "<implemented id><TAB><file>" row per `implements:` entry
  links=$(find docs/prps docs/blueprint/work-orders -name '*.md' -exec awk '
    FNR == 1 { on = 0; if (!/^---/) exit; next }
    /^---/ { exit }
    /^[a-z]/ { on = /^implements:/; sub(/^implements:/, "") }
    on { gsub(/[^A-Za-z0-9-]/, " "); for (i = 1; i <= NF; i++) if ($i != "-") print $i "\t" FILENAME }
  ' {} \; 2>/dev/null)

  echo "=== Implementation Chain for $prd_id ==="
  awk -F'\t' -v id="$prd_id" '$1 == id { print $2 }' <<< "$links" | while IFS= read -r prp; do
    prp_id=$(grep -m1 '^id:' "$prp" | sed 's/^id:[[:space:]]*//')
    echo "$prp_id: $prp"
    awk -F'\t' -v id="$prp_id" '$1 == id { print "  " $2 }' <<< "$links"
  done

  echo "GitHub issues:"
  jq -r --arg id "$prd_id" '
    .id_registry.documents[$id].github_issues // [] | .[] | "  - #\(.)"
  ' docs/blueprint/manifest.json
}
```
