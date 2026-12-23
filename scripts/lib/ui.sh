# shellcheck shell=bash
# ui.sh — status lines for justfile recipes and scripts a person runs.
#
# Source it, then call:
#   ui_head "Next steps"            bold heading, blank line before
#   ui_ok   "registered in $f"      ✓ green
#   ui_warn "3 behind origin/main"  ! yellow
#   ui_fail "not installed"         ✗ red, on stderr
#   ui_skip "nothing to do"         – dim
#   ui_note "undo with …"           dim, indented
#   ui_step 1 "Serve the model" "just serve-pi-model"
#
# Colour rules match scripts/lib/termstyle.py: NO_COLOR wins, then FORCE_COLOR /
# CLICOLOR_FORCE, then a terminal. stdout and stderr are decided separately. The
# marker and the words are always printed, so the line reads without colour.

# ui_color_on <fd>
ui_color_on() {
    [ -z "${NO_COLOR:-}" ] || return 1
    case "${FORCE_COLOR:-0}" in 0) ;; *) return 0 ;; esac
    case "${CLICOLOR_FORCE:-0}" in 0) ;; *) return 0 ;; esac
    [ -t "$1" ] && [ "${TERM:-}" != "dumb" ]
}

if ui_color_on 1; then
    UI_BOLD=$'\033[1m' UI_DIM=$'\033[2m' UI_GREEN=$'\033[32m'
    UI_YELLOW=$'\033[33m' UI_CYAN=$'\033[36m' UI_RESET=$'\033[0m'
else
    UI_BOLD='' UI_DIM='' UI_GREEN='' UI_YELLOW='' UI_CYAN='' UI_RESET=''
fi
if ui_color_on 2; then
    UI_ERR_RED=$'\033[31m' UI_ERR_RESET=$'\033[0m'
else
    UI_ERR_RED='' UI_ERR_RESET=''
fi

ui_head() { printf '\n%s%s%s\n' "$UI_BOLD" "$*" "$UI_RESET"; }
ui_ok()   { printf '%s✓%s %s\n' "$UI_GREEN" "$UI_RESET" "$*"; }
ui_warn() { printf '%s!%s %s\n' "$UI_YELLOW" "$UI_RESET" "$*"; }
ui_fail() { printf '%s✗%s %s\n' "$UI_ERR_RED" "$UI_ERR_RESET" "$*" >&2; }
ui_skip() { printf '%s– %s%s\n' "$UI_DIM" "$*" "$UI_RESET"; }
ui_note() { printf '  %s%s%s\n' "$UI_DIM" "$*" "$UI_RESET"; }
ui_step() { printf '  %s. %-20s %s%s%s\n' "$1" "$2" "$UI_CYAN" "${3:-}" "$UI_RESET"; }
