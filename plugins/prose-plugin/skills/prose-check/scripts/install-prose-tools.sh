#!/usr/bin/env bash
# install-prose-tools.sh -- make vale and harper-cli available for prose-check.
#
# For each requested tool: use an existing binary when its version is at or
# above the minimum, otherwise download the pinned release from GitHub into
# $PROSE_TOOLS_BIN (default ~/.local/bin). Linux and macOS, x86_64 and arm64.
#
# Why a download and not a package manager: a cloud container has neither brew
# nor a mise config, and harper-cli is not on crates.io or aqua (only harper-ls
# is). Both projects publish static release binaries, and github.com release
# downloads are reachable from sandboxes that block the GitHub API, so the
# versions are pinned here rather than resolved from `releases/latest`.
#
# vale is verified against the release's own checksums file. harper publishes
# no checksums, so its archive is trusted on TLS alone.
#
# Usage: install-prose-tools.sh [vale] [harper]     (default: both)
#        install-prose-tools.sh --check [vale] [harper]   report only, no install
#
# Output (KEY=VALUE, .claude/rules/structured-script-output.md):
#   === PROSE TOOLS === section; per tool <KEY>_BIN=, <KEY>_VERSION=,
#   <KEY>_ACTION=present|installed|failed|missing (KEY = VALE, HARPER);
#   STATUS=OK|ERROR, REASON= on ERROR, ISSUE_COUNT=, ISSUES:
# Exit 0 when every requested tool ends usable, 1 otherwise.

set -uo pipefail

# renovate: datasource=github-releases depName=errata-ai/vale extractVersion=^v(?<version>.+)$
VALE_VERSION="3.32.0"
# renovate: datasource=github-releases depName=Automattic/harper extractVersion=^v(?<version>.+)$
HARPER_VERSION="3.4.0"

# Oldest versions known to work with prose-check.sh's flags. An older binary on
# PATH is left in place and the pinned one is installed alongside it.
# proselint asks for vale 3.28.1, AvoidAIWriting for 3.24.
VALE_MIN="3.28.1"
HARPER_MIN="3.4.0"

BIN_DIR="${PROSE_TOOLS_BIN:-$HOME/.local/bin}"
CHECK_ONLY=0
declare -a TOOLS=()

for arg in "$@"; do
    case "$arg" in
        --check) CHECK_ONLY=1 ;;
        vale|harper) TOOLS+=("$arg") ;;
        -h|--help) sed -n '2,24p' "$0"; exit 0 ;;
        *) echo "unknown argument: $arg" >&2; exit 2 ;;
    esac
done
[ ${#TOOLS[@]} -eq 0 ] && TOOLS=(vale harper)

# version_ge A B -- true when version A >= B.
version_ge() {
    [ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | head -1)" = "$2" ]
}

# bin_version PATH -- bare x.y.z, or empty.
bin_version() {
    "$1" --version 2>/dev/null | grep -Eo '[0-9]+\.[0-9]+\.[0-9]+' | head -1
}

# find_bin NAME MIN -- "PATH<TAB>VERSION" of the first binary at or above MIN:
# PATH first, then the install dir, mise shims, brew prefixes (the order of
# resolve_tool in prose-check.sh). With none new enough, the first one found.
# An old binary on PATH must not hide the pinned one in BIN_DIR, or every run
# downloads it again.
find_bin() {
    local name="$1" min="$2" c ver first=""
    for c in "$(command -v "$name" 2>/dev/null)" "$BIN_DIR/$name" \
        "${MISE_DATA_DIR:-$HOME/.local/share/mise}/shims/$name" \
        /opt/homebrew/bin/"$name" /usr/local/bin/"$name"; do
        [ -n "$c" ] && [ -x "$c" ] || continue
        ver="$(bin_version "$c")"
        if [ -n "$ver" ] && version_ge "$ver" "$min"; then
            printf '%s\t%s\n' "$c" "$ver"; return
        fi
        [ -n "$first" ] || first="$(printf '%s\t%s' "$c" "$ver")"
    done
    [ -z "$first" ] || printf '%s\n' "$first"
}

# platform TOOL -- the release asset's platform part, or empty if unsupported.
platform() {
    local os arch
    os="$(uname -s)"; arch="$(uname -m)"
    case "$arch" in
        x86_64|amd64) arch=x86_64 ;;
        aarch64|arm64) arch=arm64 ;;
        *) return ;;
    esac
    case "$1:$os:$arch" in
        vale:Linux:x86_64) echo "Linux_64-bit" ;;
        vale:Linux:arm64) echo "Linux_arm64" ;;
        vale:Darwin:x86_64) echo "macOS_64-bit" ;;
        vale:Darwin:arm64) echo "macOS_arm64" ;;
        # musl builds are static, so they run on any glibc or Alpine image.
        harper:Linux:x86_64) echo "x86_64-unknown-linux-musl" ;;
        harper:Linux:arm64) echo "aarch64-unknown-linux-musl" ;;
        harper:Darwin:x86_64) echo "x86_64-apple-darwin" ;;
        harper:Darwin:arm64) echo "aarch64-apple-darwin" ;;
    esac
}

sha256_of() {
    if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | cut -d' ' -f1
    else shasum -a 256 "$1" | cut -d' ' -f1; fi
}

fetch() {
    curl -fsSL --connect-timeout 10 --max-time 120 --retry 2 -o "$2" "$1"
}

# install_tool TOOL -- download, verify, extract into BIN_DIR. Runs in a
# subshell so the EXIT trap cleans the temp dir. Prints the reason on stderr
# and returns 1 on failure.
install_tool() (
    tool="$1"
    plat="$(platform "$tool")"
    if [ -z "$plat" ]; then
        echo "no $tool release for $(uname -s)/$(uname -m)" >&2; return 1
    fi
    command -v curl >/dev/null 2>&1 || { echo "curl not found" >&2; return 1; }
    tmp="$(mktemp -d "${TMPDIR:-/tmp}/prose-tools.XXXXXX")" || return 1
    [ -n "$tmp" ] && [ -d "$tmp" ] || return 1
    trap 'rm -rf "$tmp"' EXIT

    case "$tool" in
        vale)
            asset="vale_${VALE_VERSION}_${plat}.tar.gz"
            url="https://github.com/errata-ai/vale/releases/download/v${VALE_VERSION}"
            binname=vale
            fetch "$url/$asset" "$tmp/$asset" || { echo "download failed: $url/$asset" >&2; return 1; }
            fetch "$url/vale_${VALE_VERSION}_checksums.txt" "$tmp/sums" \
                || { echo "checksum download failed" >&2; return 1; }
            want="$(awk -v a="$asset" '$2 == a { print $1 }' "$tmp/sums")"
            got="$(sha256_of "$tmp/$asset")"
            if [ -z "$want" ] || [ "$want" != "$got" ]; then
                echo "checksum mismatch for $asset (want '${want}', got '${got}')" >&2; return 1
            fi
            ;;
        harper)
            asset="harper-cli-${plat}.tar.gz"
            url="https://github.com/Automattic/harper/releases/download/v${HARPER_VERSION}"
            binname=harper-cli
            fetch "$url/$asset" "$tmp/$asset" || { echo "download failed: $url/$asset" >&2; return 1; }
            ;;
    esac

    tar -xzf "$tmp/$asset" -C "$tmp" "$binname" 2>/dev/null \
        || { echo "$binname not found in $asset" >&2; return 1; }
    mkdir -p "$BIN_DIR" || { echo "cannot create $BIN_DIR" >&2; return 1; }
    if ! mv -f "$tmp/$binname" "$BIN_DIR/$binname" || ! chmod +x "$BIN_DIR/$binname"; then
        echo "cannot write $BIN_DIR/$binname" >&2; return 1
    fi
)

echo "=== PROSE TOOLS ==="
status=OK
issues=()
for tool in "${TOOLS[@]}"; do
    case "$tool" in
        vale) key=VALE; binname=vale; min="$VALE_MIN" ;;
        harper) key=HARPER; binname=harper-cli; min="$HARPER_MIN" ;;
    esac
    IFS=$'\t' read -r bin ver <<<"$(find_bin "$binname" "$min")"
    action=present; reason=""

    if [ -z "$bin" ] || [ -z "$ver" ] || ! version_ge "$ver" "$min"; then
        if [ "$CHECK_ONLY" -eq 1 ]; then
            reason="$binname ${ver:-not found} (minimum $min)"
            action=missing; bin=""; ver=""; status=ERROR
            issues+=("missing: $reason")
        elif reason="$(install_tool "$tool" 2>&1 >/dev/null)"; then
            bin="$BIN_DIR/$binname"
            ver="$(bin_version "$bin")"
            action=installed
        else
            action=failed; bin=""; ver=""; status=ERROR
            issues+=("install_failed: $binname: $(printf '%s' "$reason" | tr '\n' ' ')")
        fi
    fi

    echo "${key}_BIN=$bin"
    echo "${key}_VERSION=$ver"
    echo "${key}_ACTION=$action"
    [ -n "$reason" ] && echo "${key}_REASON=$(printf '%s' "$reason" | tr '\n' ' ')"
done
echo "STATUS=$status"
if [ ${#issues[@]} -gt 0 ]; then
    more=""
    [ ${#issues[@]} -gt 1 ] && more=" (+$(( ${#issues[@]} - 1 )) more)"
    echo "REASON=$(printf '%s' "${issues[0]}" | cut -c1-180)$more"
fi
echo "ISSUE_COUNT=${#issues[@]}"
if [ ${#issues[@]} -gt 0 ]; then
    echo "ISSUES:"
    for i in "${issues[@]}"; do
        echo "  - SEVERITY=ERROR TYPE=${i%%:*} MSG=${i#*: }"
    done
fi
echo "=== END PROSE TOOLS ==="
[ "$status" = OK ]
