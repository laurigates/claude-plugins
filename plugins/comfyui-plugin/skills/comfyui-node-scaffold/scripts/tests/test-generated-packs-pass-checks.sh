#!/usr/bin/env bash
# test-generated-packs-pass-checks.sh — a freshly generated pack passes its own
# checks, for every shape scaffold.py can emit (issue #2224).
#
# The pack's TypeScript lives in Python strings, where no compiler or linter
# sees it, and its dependency ranges resolve to whatever is newest on the day a
# pack is created. The other tests here only match text in the output. This one
# generates each shape, installs its dependencies and runs the commands the
# pack's own CI runs: typecheck, build, biome, knip, vitest with coverage, ruff
# and pytest.
#
# One pytest case is deselected: test_registry_display_assets_present fails by
# design until the pack's artwork is drawn.
#
# A last case puts a type error in one pack and expects typecheck to fail, so
# the passes above mean something.
#
# Requires python3, bun and uv, and the network for the installs. SKIPs when a
# tool is missing; CI lists it in scripts/required-to-run-tests.txt, where a
# SKIP is an error.

set -uo pipefail

unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR GIT_NAMESPACE GIT_PREFIX

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCAFFOLD="${SCRIPT_DIR}/../../scaffold.py"

pass=0
fail=0
check() { # check <description> <expected> <actual>
    if [ "$2" = "$3" ]; then
        pass=$((pass + 1))
    else
        fail=$((fail + 1))
        printf 'FAIL: %s\n  expected: %s\n  actual:   %s\n' "$1" "$2" "$3" >&2
    fi
}

for tool in python3 bun uv; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "SKIP: $tool not available" >&2
        exit 0
    fi
done

WORK="$(mktemp -d)"
[ -n "$WORK" ] || { echo "mktemp failed" >&2; exit 1; }
trap 'rm -rf "$WORK"' EXIT

# <shape> <scaffold.py arguments>. `widget` and `standalone` are both the
# frontend variant: --widgets swaps the whole entry point.
SHAPES=(
    "widget --variant frontend --widgets seed,cfg"
    "standalone --variant frontend"
    "backend --variant backend"
    "gesture --variant gesture"
    "shim --variant shim"
)

STEPS=(typecheck build biome knip vitest ruff ruff-format pytest)
step() { # step <name> — run one of the pack's checks in the current directory
    case "$1" in
        typecheck) bun run typecheck ;;
        build) bun run build ;;
        biome) bunx --no-install biome check ;;
        knip) bun run knip ;;
        vitest) bun run test:coverage ;;
        ruff) uv run --group dev ruff check . ;;
        ruff-format) uv run --group dev ruff format --check . ;;
        pytest) uv run --group dev pytest -q -k 'not test_registry_display_assets_present' ;;
    esac
}

# The registry is the only flaky part, so only the installs are retried.
retry() {
    local attempt
    for attempt in 1 2 3; do
        "$@" && return 0
        sleep $((attempt * 5))
    done
    return 1
}

# run_shape <shape> — writes <shape>.<step>.rc and .log for the parent to read.
run_shape() {
    local name="$1" s
    cd "$WORK/$name/comfyui-probe-$name" || return 1
    git init -q -b main && git add -A
    retry bun install >"$WORK/$name.install.log" 2>&1 &&
        retry uv sync --group dev >>"$WORK/$name.install.log" 2>&1
    echo $? >"$WORK/$name.install.rc"
    for s in "${STEPS[@]}"; do
        step "$s" >"$WORK/$name.$s.log" 2>&1
        echo $? >"$WORK/$name.$s.rc"
    done
}

for shape in "${SHAPES[@]}"; do
    read -r name args <<<"$shape"
    mkdir "$WORK/$name"
    # shellcheck disable=SC2086 # args is a flag list
    if python3 "$SCAFFOLD" --name "comfyui-probe-$name" --display "Probe $name" \
        --desc "A probe pack for checks." --publisher acme-probe --author "A Dev" \
        --dir "$WORK/$name" $args >"$WORK/$name.generate.log" 2>&1; then
        check "$name: generates" ok ok
        run_shape "$name" &
    else
        check "$name: generates" ok failed
        tail -5 "$WORK/$name.generate.log" >&2
    fi
done
wait

for shape in "${SHAPES[@]}"; do
    name="${shape%% *}"
    for s in install "${STEPS[@]}"; do
        rc="$(cat "$WORK/$name.$s.rc" 2>/dev/null || echo "not run")"
        check "$name: $s" 0 "$rc"
        [ "$rc" = 0 ] || tail -25 "$WORK/$name.$s.log" >&2
    done
done

# Control: a type error in a generated pack must fail typecheck.
control="$WORK/shim/comfyui-probe-shim"
if [ -f "$control/src/index.ts" ]; then
    echo 'export const probe: number = "text";' >>"$control/src/index.ts"
    (cd "$control" && bun run typecheck) >"$WORK/control.log" 2>&1
    check "control: a type error fails typecheck" yes \
        "$(grep -q 'error TS2322' "$WORK/control.log" && echo yes || echo no)"
else
    check "control: shim pack exists" yes no
fi

echo "PASS_COUNT=${pass}"
echo "FAIL_COUNT=${fail}"
[ "$fail" -eq 0 ] && { echo "STATUS=OK"; exit 0; }
echo "STATUS=FAIL"
exit 1
