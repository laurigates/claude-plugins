#!/usr/bin/env bash
# PreToolUse hook for Bash tool - validates kubectl/helm/skaffold commands include a context
#
# This hook enforces explicit Kubernetes context selection to prevent accidental
# operations on the wrong cluster. It blocks kubectl, helm, and skaffold commands
# that reach a cluster, reads included, without specifying a context flag
# (kubectl --context, helm/skaffold --kube-context).
#
# Configuration (add to .claude/settings.json or plugin.json):
# {
#   "hooks": {
#     "PreToolUse": [
#       {
#         "matcher": "Bash",
#         "hooks": [
#           {
#             "type": "command",
#             "command": "bash /path/to/validate-kubectl-context.sh",
#             "timeout": 3000
#           }
#         ]
#       }
#     ]
#   }
# }

set -euo pipefail

# Block messages end with this plugin's version marker (#3532). Without the
# library the fallback prints the message alone, and the hook still blocks.
_lib="$(dirname "${BASH_SOURCE[0]}")/lib"
# shellcheck source=lib/hook-block.sh
# shellcheck disable=SC1091  # path resolves at runtime, relative to this hook
if [ -r "$_lib/hook-block.sh" ]; then . "$_lib/hook-block.sh"; else hook_block_msg() { printf '%s\n' "$1"; }; fi

# Read the JSON input from stdin
INPUT=$(cat)

# Extract the command from the tool input
COMMAND=$(echo "$INPUT" | jq -r '.tool_input.command // empty')

# If no command, allow it
if [ -z "$COMMAND" ]; then
    exit 0
fi

# Function to output a blocking message (exit code 2 = blocking error)
block() {
    hook_block_msg "$1" >&2
    exit 2
}

# Strip heredoc bodies from a command string so that kubectl/helm mentioned
# in heredoc text (e.g. PR descriptions, commit messages) does not trigger
# validation. Only shell commands outside heredoc bodies are checked.
#
# Regression: heredoc bodies containing the word "kubectl" falsely triggered
# this hook even when kubectl was not being invoked as a shell command.
strip_heredocs() {
    local in_heredoc=0
    local marker=""
    while IFS= read -r line; do
        if [ "$in_heredoc" -eq 0 ]; then
            printf '%s\n' "$line"
            # Detect heredoc start: <<, <<-, with optional quoting around marker
            if [[ $line == *'<<'* ]]; then
                marker=$(printf '%s' "$line" | sed 's/.*<<[^A-Za-z_]*//' | grep -oE '^[A-Za-z_][A-Za-z_0-9]*')
                [ -n "$marker" ] && in_heredoc=1
            fi
        else
            # Strip leading whitespace (handles <<- indented heredocs) then check for end marker
            stripped=$(printf '%s' "$line" | sed 's/^[[:space:]]*//')
            if [ "$stripped" = "$marker" ]; then
                in_heredoc=0
            fi
            # Do not output heredoc body lines
        fi
    done
}

# Strip single- and double-quoted string contents so that kubectl/helm
# mentioned inside a grep pattern, echo argument, awk regex, etc. does
# not trigger validation. Only shell tokens outside quoted strings are
# checked.
#
# Regression: `grep -n "kubectl exec|pod-db" justfile` falsely triggered
# this hook because the substring "kubectl" inside the quoted grep
# pattern matched the kubectl-detection regex. Legitimate kubectl
# invocations like `kubectl --context="prod" get pods` are preserved
# because the `kubectl` token sits outside the quoted string.
#
# Regression (issue #3286): the previous sed pass worked line by line, so
# a quoted argument spanning newlines (a `gh pr comment -b "..."` body, a
# multi-paragraph `git commit -m "..."`) was never removed, and a later
# line like "(kubectl auth was unavailable)" sat in command position.
# This is a single awk scan over the whole input, so quoted strings are
# removed across newlines while newlines OUTSIDE quotes are preserved
# (command-position detection on later lines keeps working).
#
# Scan rules (a heuristic, not a full shell parser):
#   - outside quotes, a backslash escapes the next character (`\'` does
#     not open a string);
#   - inside double quotes, a backslash escapes the next character
#     (`\"` does not close the string);
#   - inside single quotes, nothing is special until the closing `'`;
#   - an unterminated quote fails safe: the rest of the input is emitted
#     unstripped, so it is still checked.
# Portable to BSD awk (macOS) and bash 3.2 — no GNU-only `sed -z`, no perl.
strip_quoted_strings() {
    awk '
        { buf = (NR == 1) ? $0 : buf "\n" $0 }
        END {
            n = length(buf); q = ""; start = 0; out = ""
            for (i = 1; i <= n; i++) {
                c = substr(buf, i, 1)
                if (q == "") {
                    if (c == "\\") { out = out c substr(buf, i + 1, 1); i++ }
                    else if (c == "\"" || c == "\047") { q = c; start = i }
                    else out = out c
                } else if (q == "\"" && c == "\\") {
                    i++
                } else if (c == q) {
                    q = ""
                }
            }
            if (q != "") out = out substr(buf, start)
            print out
        }
    '
}

# Strip heredoc bodies, then quoted string contents, before checking
# for kubectl/helm invocations.
COMMAND_CLEAN=$(printf '%s\n' "$COMMAND" | strip_heredocs | strip_quoted_strings)

# Detect whether a tool name appears as an actual command invocation in
# COMMAND_CLEAN, rather than as a bare substring inside prose. A command
# position is:
#   - the start of the command (or any line of it), or
#   - immediately after a shell command separator: ; & | (  — which also
#     covers &&, ||, and $( ), or
#   - after a run of leading command-prefix tokens: env assignments
#     (NAME=value), sudo/time/env/command/exec/nice/nohup, or a shell keyword
#     that a command follows (do, then, else, elif, if, while, until, !, {).
#
# Regression (issue #1544): the previous anchor allowed ANY whitespace
# (`\s`) before the tool name, so a bare mention in prose that leaked past
# heredoc/quote stripping — e.g. "a helm hook" in a `git commit -m "..."`
# message containing an escaped quote — was treated as a `helm` invocation
# and blocked. Anchoring on command position eliminates that false-positive
# while still catching env-prefixed and sudo-prefixed invocations.
invocation_re() {
    printf '%s' "(^|[;&|(])[[:space:]]*([A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*[[:space:]]+|(sudo|time|env|command|exec|nice|nohup|do|then|else|elif|if|while|until|!|\\{)[[:space:]]+)*$1[[:space:]]"
}
is_invocation() {
    grep -Eq "$(invocation_re "$1")" <<<"$COMMAND_CLEAN"
}

# List the simple commands of COMMAND_CLEAN, one per line, so that each
# kubectl/helm/skaffold call is judged on its own words.
#
# Regression: the safe-subcommand and flag checks used to read the whole
# command string, so one harmless call excused every other one:
# `helm lint ./c && helm upgrade app ./c` and
# `kubectl --context=dev get ns; kubectl delete ns x` were both allowed.
#
# Subshells and $( ) bodies are lifted out innermost first and listed as
# commands of their own, so `kubectl get pod $(…) --context=x` keeps the flag
# that follows the substitution. `2>&1` and `&>` are not separators, and a
# backslash-newline joins lines. One awk pass, because a hook that runs into its
# timeout does not block. Portable to BSD awk.
split_commands() {
    printf '%s\n' "$1" | awk '
        { buf = (NR == 1) ? $0 : buf "\n" $0 }
        END {
            n = length(buf); d = 0; part[0] = ""
            for (i = 1; i <= n; i++) {
                c = substr(buf, i, 1)
                if (c == "\\" && substr(buf, i + 1, 1) == "\n") { part[d] = part[d] " "; i++ }
                else if (c == "(") part[++d] = ""
                else if (c == ")" && d > 0) { print part[d]; part[--d] = part[d] " " }
                else part[d] = part[d] c
            }
            for (; d >= 0; d--) print part[d]
        }
    ' |
        sed -E 's/[0-9]*[<>]&[0-9-]+/ /g; s/&>>?/ /g' |
        tr ';&|(' '[\n*]'
}
COMMAND_LIST=""

# True when some call of tool $1 is neither one of the safe subcommands $2 nor
# carries the context flag $3.
lacks_context() {
    local unpinned
    [ -n "$COMMAND_LIST" ] || COMMAND_LIST=$(split_commands "$COMMAND_CLEAN")
    unpinned=$(grep -E "$(invocation_re "$1")" <<<"$COMMAND_LIST" |
        grep -Ev "$1[[:space:]]+($2)" |
        grep -Ev "[[:space:]]$3[= ]") || true
    [ -n "$unpinned" ]
}

# Commands that don't require --context (read-only info commands)
# These are safe because they don't modify cluster state
SAFE_KUBECTL_SUBCOMMANDS="config|version|api-resources|api-versions|explain|completion"

# Check if this is a kubectl command
if is_invocation kubectl; then

    # Every call needs --context unless its subcommand is safe
    if lacks_context kubectl "$SAFE_KUBECTL_SUBCOMMANDS" --context; then
        block "KUBECTL SAFETY: Missing --context flag.

Always specify the Kubernetes context explicitly to avoid operating on the wrong cluster:

  kubectl --context=CONTEXT_NAME <command>

Available contexts can be listed with:
  kubectl config get-contexts

Example with context:
  kubectl --context=production get pods
  kubectl --context=staging apply -f deployment.yaml

To set a default context for your session (not recommended for automation):
  kubectl config use-context CONTEXT_NAME

Using explicit --context prevents accidental operations on production or other critical clusters."
    fi
fi

# Check if this is a helm command
if is_invocation helm; then

    # Helm commands that don't need context
    # These operate on charts, repos, or registries — never on a cluster.
    # Regression: `helm pull` (and its alias `helm fetch`) was missing, blocking
    # chart downloads from a repo.
    SAFE_HELM_SUBCOMMANDS="version|completion|env|repo|search|show|inspect|plugin|create|package|template|pull|fetch|lint|verify|dependency|registry|push"

    # Every call needs --kube-context (helm has no --context) unless it is safe
    if lacks_context helm "$SAFE_HELM_SUBCOMMANDS" --kube-context; then
        block "HELM SAFETY: Missing --kube-context flag.

Always specify the Kubernetes context explicitly to avoid operating on the wrong cluster:

  helm --kube-context=CONTEXT_NAME <command>

Example with context:
  helm --kube-context=production list
  helm --kube-context=staging install myapp ./chart

Available contexts can be listed with:
  kubectl config get-contexts

Using explicit --kube-context prevents accidental deployments to production or other critical clusters."
    fi
fi

# Check if this is a skaffold command
#
# skaffold performs cluster writes (deploy/delete/run/dev/debug/apply) using the
# *current* kubectl context, so it can silently mutate the wrong cluster exactly
# like kubectl/helm. Issue #1870: `skaffold deploy` deployed a dev stack into a
# production GKE cluster because the current context was prod and skaffold was
# unguarded. skaffold accepts the same `--kube-context` flag as helm.
if is_invocation skaffold; then

    # skaffold subcommands that never touch a cluster — safe without a context.
    # Everything not listed here (deploy, delete, run, dev, debug, apply, verify)
    # falls through to the --kube-context requirement, failing safe on unknown
    # subcommands.
    SAFE_SKAFFOLD_SUBCOMMANDS="build|render|diagnose|init|fix|schema|config|completion|version|filter|inspect|credits|survey|test|options|help|lsp|apiserver"

    # Every call needs --kube-context unless its subcommand is safe
    if lacks_context skaffold "$SAFE_SKAFFOLD_SUBCOMMANDS" --kube-context; then
        block "SKAFFOLD SAFETY: Missing --kube-context flag.

skaffold deploys to the CURRENT kubectl context by default, which can silently
push a dev stack into production. Always pin the context explicitly:

  skaffold --kube-context=CONTEXT_NAME deploy
  skaffold --kube-context=staging run

Setting deploy.kubeContext in skaffold.yaml is a good second guard, but this
hook reads only the command, so the flag is still needed here.

Available contexts can be listed with:
  kubectl config get-contexts

Using an explicit --kube-context prevents
accidental deploys to production or other critical clusters."
    fi
fi

# If we get here, the command is allowed
exit 0
