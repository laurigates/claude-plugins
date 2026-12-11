# shellcheck shell=bash
# Structured output for the android-play-plugin shell scripts:
#   out_begin NAME; out_issue SEVERITY TYPE MSG; out_finish (exits 0 on OK/WARN, 1 on ERROR)
# Format: === NAME === / KEY=VALUE / STATUS / REASON / ISSUE_COUNT / ISSUES / === END NAME ===

_out_name=""
_out_sev=()
_out_type=()
_out_msg=()

out_begin() {
    _out_name="$1"
    echo "=== $_out_name ==="
}

out_issue() {
    _out_sev+=("$1")
    _out_type+=("$2")
    _out_msg+=("$3")
}

out_fail() {
    out_issue ERROR "$1" "$2"
    out_finish
}

out_finish() {
    local state=OK i n=${#_out_sev[@]}
    for i in "${_out_sev[@]}"; do
        [[ "$i" == ERROR ]] && state=ERROR
        [[ "$i" == WARN && "$state" == OK ]] && state=WARN
    done
    echo "STATUS=$state"
    if [[ "$state" != OK ]]; then
        for ((i = 0; i < n; i++)); do
            if [[ "${_out_sev[$i]}" == "$state" ]]; then
                local reason="${_out_type[$i]}: ${_out_msg[$i]}"
                reason="${reason:0:180}"
                [[ $n -gt 1 ]] && reason="$reason (+$((n - 1)) more)"
                echo "REASON=$reason"
                break
            fi
        done
    fi
    echo "ISSUE_COUNT=$n"
    if [[ $n -gt 0 ]]; then
        echo "ISSUES:"
        for ((i = 0; i < n; i++)); do
            echo "  - SEVERITY=${_out_sev[$i]} TYPE=${_out_type[$i]} MSG=${_out_msg[$i]}"
        done
    fi
    echo "=== END $_out_name ==="
    [[ "$state" == ERROR ]] && exit 1
    exit 0
}

# py: Python 3.11+ (tomllib, datetime.UTC). Uses python3 when it is new enough,
# else a uv-managed interpreter, so macOS's /usr/bin/python3 (3.9) is never hit.
py() {
    if python3 -c 'import sys; sys.exit(sys.version_info < (3, 11))' 2>/dev/null; then
        python3 "$@"
    else
        uv run --quiet --no-project --python '>=3.11' python "$@"
    fi
}
