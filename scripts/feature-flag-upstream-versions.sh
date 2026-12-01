#!/usr/bin/env bash
# Print the current release of every upstream the feature-flag skills
# (configure-plugin go-feature-flag, openfeature, configure-feature-flags)
# document, as one compact JSON object {"<name>": "<version>", ...}.
#
# The scheduled "Plugin: Feature-flag upstream review" workflow diffs this
# against .feature-flag-upstream-versions.json and asks Claude to review the
# skills only when a version moved.
#
# Fail-fast: a source that answers with nothing, or with a string that is not a
# plain version, aborts with exit 1 instead of recording "unknown" — a silent
# gap would hide a release forever, and the value is interpolated into a Claude
# prompt, so it must be a version and nothing else.
#
# Sources: GitHub releases (gh api), the npm registry, PyPI, the Go module
# proxy and crates.io. Needs gh (authenticated), curl and jq.
#
# Usage: feature-flag-upstream-versions.sh
# Exit: 0 printed, 1 a source failed or returned a non-version.
set -euo pipefail

declare -A versions=()

ua="claude-plugins-upstream-check"

record() {
  local up_name="$1" up_version="$2"
  if [[ ! "$up_version" =~ ^v?[0-9]+(\.[0-9A-Za-z-]+)*(\+[0-9A-Za-z.-]+)?$ ]]; then
    echo "ERROR: $up_name returned '$up_version', not a version" >&2
    exit 1
  fi
  versions["$up_name"]="$up_version"
}

gh_release() { gh api "repos/$1/releases/latest" --jq '.tag_name'; }
npm_latest() { curl -fsSL -A "$ua" "https://registry.npmjs.org/$1/latest" | jq -r '.version'; }
pypi_latest() { curl -fsSL -A "$ua" "https://pypi.org/pypi/$1/json" | jq -r '.info.version'; }
go_latest() { curl -fsSL -A "$ua" "https://proxy.golang.org/$1/@latest" | jq -r '.Version'; }
crate_latest() { curl -fsSL -A "$ua" "https://crates.io/api/v1/crates/$1" | jq -r '.crate.max_stable_version'; }

record go-feature-flag "$(gh_release thomaspoignant/go-feature-flag)"
record java-sdk "$(gh_release open-feature/java-sdk)"

for pkg in @openfeature/server-sdk @openfeature/web-sdk @openfeature/react-sdk \
  @openfeature/go-feature-flag-provider @openfeature/go-feature-flag-web-provider \
  @openfeature/flagd-provider @openfeature/ofrep-provider; do
  record "npm:$pkg" "$(npm_latest "$pkg")"
done

for pkg in openfeature-sdk gofeatureflag-python-provider openfeature-provider-flagd; do
  record "pypi:$pkg" "$(pypi_latest "$pkg")"
done

record go-sdk "$(go_latest github.com/open-feature/go-sdk)"
record go-sdk-contrib-go-feature-flag "$(go_latest github.com/open-feature/go-sdk-contrib/providers/go-feature-flag)"
record crate:open-feature "$(crate_latest open-feature)"

for up_name in "${!versions[@]}"; do
  printf '%s\t%s\n' "$up_name" "${versions[$up_name]}"
done | jq -RcnS '[inputs | split("\t") | {(.[0]): .[1]}] | add'   # -S: stable key order for diffing
