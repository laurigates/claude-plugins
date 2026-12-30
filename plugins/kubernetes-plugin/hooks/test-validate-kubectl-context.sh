#!/usr/bin/env bash
# shellcheck disable=SC2016  # Single-quoted JSON test data contains $() intentionally
# Regression tests for validate-kubectl-context.sh
#
# Run: bash plugins/kubernetes-plugin/hooks/test-validate-kubectl-context.sh
# Exit 0 = all tests pass, Exit 1 = failures
set -euo pipefail

HOOK="$(dirname "$0")/validate-kubectl-context.sh"
PASS=0
FAIL=0

run_hook() {
    local json="$1"
    printf '%s' "$json" | bash "$HOOK" 2>/dev/null
}

assert_exit() {
    local desc="$1" expected="$2" json="$3"
    local actual
    actual=$(run_hook "$json"; echo "$?") || true
    actual="${actual##*$'\n'}"  # last line is exit code from subshell
    # Re-run cleanly to capture exit code
    local exit_code=0
    printf '%s' "$json" | bash "$HOOK" >/dev/null 2>&1 || exit_code=$?
    if [ "$exit_code" -eq "$expected" ]; then
        printf "  PASS: %s\n" "$desc"
        PASS=$((PASS + 1))
    else
        printf "  FAIL: %s (expected exit %d, got %d)\n" "$desc" "$expected" "$exit_code"
        FAIL=$((FAIL + 1))
    fi
}

# assert_exit discards stdout and stderr, so it pins that a context-less command
# is refused but not the corrected form the refusal prints — and the corrected
# form is what makes the block recoverable in one retry (issue #2715). Capture
# stderr and read it.
assert_stderr_contains() {
    local desc="$1" needle="$2" json="$3"
    local out
    out=$(printf '%s' "$json" | bash "$HOOK" 2>&1 >/dev/null || true)
    if grep -qF -- "$needle" <<<"$out"; then
        printf "  PASS: %s\n" "$desc"
        PASS=$((PASS + 1))
    else
        printf "  FAIL: %s (stderr missing: %s)\n" "$desc" "$needle"
        FAIL=$((FAIL + 1))
    fi
}

echo "=== validate-kubectl-context hook tests ==="

# ── Heredoc regression tests ────────────────────────────────────────────────
# Regression: the word "kubectl" in a heredoc body (e.g. PR descriptions,
# commit messages) was falsely triggering the hook.
echo ""
echo "Heredoc false-positive regression:"

# Single-quoted heredoc body mentioning kubectl — must be allowed (exit 0)
assert_exit \
    "kubectl in single-quoted heredoc body" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"git commit -m \"$(cat <<'"'"'EOF'"'"'\nNote: the validate-kubectl-context hook triggered on kubectl in text.\nEOF\n)\""}}'

# Double-quoted heredoc body mentioning kubectl — must be allowed (exit 0)
assert_exit \
    "kubectl in double-quoted heredoc body" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"cat <<\"EOF\"\nrun kubectl --context=x get pods\nEOF"}}'

# Unquoted heredoc body mentioning kubectl — must be allowed (exit 0)
assert_exit \
    "kubectl in unquoted heredoc body" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"cat <<EOF\nuse kubectl to manage your cluster\nEOF"}}'

# helm in heredoc body — must be allowed (exit 0)
assert_exit \
    "helm in heredoc body" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"git commit -m \"$(cat <<'"'"'MSG'"'"'\nResolves helm --kube-context issue.\nMSG\n)\""}}'

# ── Quoted-string false-positive regression tests ──────────────────────────
# Regression (issue #1430): kubectl/helm mentioned inside a quoted grep
# pattern, echo argument, awk regex, or find -name pattern was falsely
# triggering this hook.
echo ""
echo "Quoted-string false-positive regression (#1430):"

# grep with kubectl inside a double-quoted alternation pattern
assert_exit \
    "grep with kubectl in double-quoted pattern" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"grep -n \"pod-exec|pod-db|namespace|kubectl exec|skaffold\" justfile | head -40"}}'

# grep with kubectl in a bare double-quoted pattern
assert_exit \
    "grep with bare kubectl pattern" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"grep -rn \"kubectl\" docs/"}}'

# echo with kubectl in a double-quoted argument
assert_exit \
    "echo with kubectl in double-quoted arg" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"echo \"run kubectl get pods to list things\""}}'

# awk with kubectl inside a single-quoted regex
assert_exit \
    "awk with kubectl in single-quoted regex" 0 \
    "{\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"awk '/kubectl/ {print}' justfile\"}}"

# find with kubectl in a quoted -name pattern
assert_exit \
    "find -name with kubectl in quoted pattern" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"find . -name \"kubectl*\" -type f"}}'

# helm mentioned inside a quoted grep pattern
assert_exit \
    "grep with helm in double-quoted pattern" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"grep -n \"helm install\" justfile"}}'

# Legitimate kubectl with quoted --context value (must still be allowed)
assert_exit \
    "kubectl with quoted --context value" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"kubectl --context=\"prod\" get pods"}}'

# Legitimate kubectl with quoted argument after --context (must still be allowed)
assert_exit \
    "kubectl --context plus quoted positional arg" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"kubectl --context=staging get pods -l \"app=foo\""}}'

# Pipe into kubectl (legitimate; must still be blocked without --context)
assert_exit \
    "pipe into kubectl without --context is blocked" 2 \
    '{"tool_name":"Bash","tool_input":{"command":"cat manifest.yaml | kubectl apply -f -"}}'

# Pipe into kubectl with --context (allowed)
assert_exit \
    "pipe into kubectl with --context is allowed" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"cat manifest.yaml | kubectl --context=staging apply -f -"}}'

# ── Multi-line quoted-string false-positive regression tests ───────────────
# Regression (issue #3286): quote stripping ran sed line by line, so a quoted
# argument spanning newlines (a gh pr comment body, a multi-paragraph commit
# message) was never removed. A later line such as "(kubectl auth ..." then
# sat in command position — "(" counts as a separator — and was blocked.
echo ""
echo "Multi-line quoted-string false-positive regression (#3286):"

assert_exit \
    "kubectl in multi-line double-quoted gh pr comment body is allowed" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"gh pr comment 1 -b \"First line.\n\nNot verified (kubectl auth was unavailable).\""}}'

assert_exit \
    "kubectl in multi-line double-quoted commit message is allowed" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"git commit -m \"subject\n\nbody mentions (kubectl get pods) here\""}}'

assert_exit \
    "kubectl in multi-line single-quoted argument is allowed" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"git commit -m '"'"'subject\n\n(kubectl get pods) in the body'"'"'"}}'

assert_exit \
    "helm in multi-line double-quoted argument is allowed" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"gh pr comment 1 -b \"Summary\n(helm install was not run)\""}}'

# Protection preserved: a real invocation after a closed multi-line quote
assert_exit \
    "kubectl after a closed multi-line quote on the same line is blocked" 2 \
    '{"tool_name":"Bash","tool_input":{"command":"echo \"a\nb\" && kubectl get pods"}}'

assert_exit \
    "kubectl on the line after a closed multi-line quote is blocked" 2 \
    '{"tool_name":"Bash","tool_input":{"command":"echo \"a\nb\"\nkubectl get pods"}}'

assert_exit \
    "kubectl after a closed multi-line single quote is blocked" 2 \
    '{"tool_name":"Bash","tool_input":{"command":"echo '"'"'a\nb'"'"'; kubectl get pods"}}'

# Protection preserved: an escaped quote outside quotes does not open a string
assert_exit \
    "kubectl after an escaped quote outside quotes is blocked" 2 \
    "{\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"echo \\\\' ; kubectl get pods\"}}"

# Protection preserved: an unterminated quote does not swallow the rest
assert_exit \
    "kubectl after an unterminated quote is still blocked" 2 \
    '{"tool_name":"Bash","tool_input":{"command":"echo \"oops\nkubectl get pods"}}'

# ── Prose-substring false-positive regression tests ────────────────────────
# Regression (issue #1544): the detection anchor allowed ANY whitespace before
# the tool name, so a bare mention of "helm"/"kubectl" in prose that leaked past
# heredoc/quote stripping (e.g. a commit message with an escaped quote) was
# blocked as if it were a real invocation. Detection now anchors on command
# position (start, after a separator, or after env/sudo prefixes), so mid-prose
# mentions are allowed while genuine invocations are still enforced.
echo ""
echo "Prose-substring false-positive regression (#1544):"

# helm mentioned mid-sentence in an unquoted command (prose, not an invocation)
assert_exit \
    "helm mid-prose after a non-command word is allowed" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"echo please install helm soon"}}'

# kubectl mentioned mid-sentence in an unquoted command
assert_exit \
    "kubectl mid-prose after a non-command word is allowed" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"echo run kubectl later to inspect pods"}}'

# Commit message whose escaped quote defeats naive quote-stripping, leaking the
# word "helm" into the cleaned command — must NOT be treated as an invocation
assert_exit \
    "helm in commit message with escaped quote is allowed" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"git commit -m \"rename the \\\"fix\\\" fork to a helm hook name\""}}'

# Same shape for kubectl
assert_exit \
    "kubectl in commit message with escaped quote is allowed" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"git commit -m \"document the \\\"new\\\" kubectl context flow\""}}'

# Protection preserved: sudo/env-prefixed invocations are still real invocations
assert_exit \
    "sudo helm install without --kube-context is still blocked" 2 \
    '{"tool_name":"Bash","tool_input":{"command":"sudo helm install myapp ./chart"}}'

assert_exit \
    "env-prefixed kubectl without --context is still blocked" 2 \
    '{"tool_name":"Bash","tool_input":{"command":"KUBECONFIG=/tmp/kc kubectl get pods"}}'

assert_exit \
    "sudo helm with --kube-context is allowed" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"sudo helm --kube-context=prod install myapp ./chart"}}'

assert_exit \
    "env-prefixed kubectl with --context is allowed" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"KUBECONFIG=/tmp/kc kubectl --context=prod get pods"}}'

# ── kubectl enforcement tests ────────────────────────────────────────────────
echo ""
echo "kubectl enforcement:"

assert_exit \
    "kubectl without --context is blocked" 2 \
    '{"tool_name":"Bash","tool_input":{"command":"kubectl get pods"}}'

assert_exit \
    "kubectl with --context=NAME is allowed" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"kubectl --context=staging get pods"}}'

assert_exit \
    "kubectl with --context NAME is allowed" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"kubectl --context staging get pods"}}'

assert_exit \
    "kubectl config (safe subcommand) is allowed" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"kubectl config get-contexts"}}'

assert_exit \
    "kubectl version (safe subcommand) is allowed" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"kubectl version"}}'

# ── helm enforcement tests ───────────────────────────────────────────────────
echo ""
echo "helm enforcement:"

assert_exit \
    "helm install without --kube-context is blocked" 2 \
    '{"tool_name":"Bash","tool_input":{"command":"helm install myapp ./chart"}}'

assert_exit \
    "helm install with --kube-context=NAME is allowed" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"helm --kube-context=staging install myapp ./chart"}}'

assert_exit \
    "helm version (safe subcommand) is allowed" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"helm version"}}'

# Regression: `helm pull`/`fetch` and other chart-only subcommands were
# missing from the safe list, blocking chart downloads from a repo even
# though the commands never touch a cluster.
assert_exit \
    "helm pull --repo is allowed (downloads chart, no cluster)" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"helm pull --repo https://example.com/charts mychart --version 1.0.0"}}'

assert_exit \
    "helm fetch is allowed (alias for pull)" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"helm fetch mychart"}}'

assert_exit \
    "helm search repo is allowed" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"helm search repo --repo https://example.com/charts mychart"}}'

assert_exit \
    "helm lint is allowed (local chart analysis)" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"helm lint ./mychart"}}'

assert_exit \
    "helm dependency update is allowed (local chart deps)" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"helm dependency update ./mychart"}}'

assert_exit \
    "helm registry login is allowed (registry, not cluster)" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"helm registry login registry.example.com"}}'

assert_exit \
    "helm push is allowed (pushes to registry, not cluster)" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"helm push mychart-1.0.0.tgz oci://registry.example.com/charts"}}'

assert_exit \
    "helm verify is allowed (local provenance check)" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"helm verify mychart-1.0.0.tgz"}}'

# ── skaffold enforcement tests (issue #1870) ────────────────────────────────
# skaffold deploys to the current kubectl context by default, so context-less
# cluster writes must be blocked exactly like kubectl/helm.
echo ""
echo "skaffold enforcement (#1870):"

assert_exit \
    "skaffold deploy without --kube-context is blocked" 2 \
    '{"tool_name":"Bash","tool_input":{"command":"skaffold deploy"}}'

assert_exit \
    "skaffold run without --kube-context is blocked" 2 \
    '{"tool_name":"Bash","tool_input":{"command":"skaffold run"}}'

assert_exit \
    "skaffold delete without --kube-context is blocked" 2 \
    '{"tool_name":"Bash","tool_input":{"command":"skaffold delete"}}'

assert_exit \
    "skaffold dev without --kube-context is blocked" 2 \
    '{"tool_name":"Bash","tool_input":{"command":"skaffold dev"}}'

assert_exit \
    "skaffold deploy with --kube-context=NAME is allowed" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"skaffold --kube-context=staging deploy"}}'

assert_exit \
    "skaffold run with --kube-context NAME is allowed" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"skaffold run --kube-context kind-dev"}}'

assert_exit \
    "skaffold build (safe subcommand) is allowed" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"skaffold build"}}'

assert_exit \
    "skaffold render (safe subcommand, no cluster write) is allowed" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"skaffold render"}}'

assert_exit \
    "skaffold diagnose (safe subcommand) is allowed" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"skaffold diagnose"}}'

assert_exit \
    "skaffold version (safe subcommand) is allowed" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"skaffold version"}}'

# Prose/quote false-positive guards for skaffold (same class as kubectl/helm)
assert_exit \
    "skaffold in double-quoted grep pattern is allowed" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"grep -n \"skaffold deploy\" justfile"}}'

assert_exit \
    "skaffold mid-prose in echo is allowed" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"echo remember to run skaffold later"}}'

# env-prefixed skaffold deploy is still a real invocation → blocked
assert_exit \
    "env-prefixed skaffold deploy without --kube-context is still blocked" 2 \
    '{"tool_name":"Bash","tool_input":{"command":"SKAFFOLD_DEFAULT_REPO=reg.example.com skaffold deploy"}}'

# ── Block messages name the missing flag and the corrected form (#2715) ─────
# Each of the three blocks must say which flag is missing AND print the command
# shape that satisfies it. The kubectl case replays the #2715 command verbatim.
echo ""
echo "Block messages name the missing flag and the corrected form (#2715):"

ISSUE_KUBECTL='{"tool_name":"Bash","tool_input":{"command":"kubectl -n internal-tools get pods"}}'
assert_exit \
    "kubectl -n <ns> get pods without --context is blocked (#2715 command)" 2 \
    "$ISSUE_KUBECTL"
assert_stderr_contains \
    "kubectl block names the missing --context flag" \
    "KUBECTL SAFETY: Missing --context flag." "$ISSUE_KUBECTL"
assert_stderr_contains \
    "kubectl block prints the corrected command form" \
    "kubectl --context=CONTEXT_NAME <command>" "$ISSUE_KUBECTL"

HELM_NO_CONTEXT='{"tool_name":"Bash","tool_input":{"command":"helm install myapp ./chart"}}'
assert_stderr_contains \
    "helm block names the missing --kube-context flag" \
    "HELM SAFETY: Missing --kube-context flag." "$HELM_NO_CONTEXT"
assert_stderr_contains \
    "helm block prints the corrected command form" \
    "helm --kube-context=CONTEXT_NAME <command>" "$HELM_NO_CONTEXT"

SKAFFOLD_NO_CONTEXT='{"tool_name":"Bash","tool_input":{"command":"skaffold deploy"}}'
assert_stderr_contains \
    "skaffold block names the missing --kube-context flag" \
    "SKAFFOLD SAFETY: Missing --kube-context flag." "$SKAFFOLD_NO_CONTEXT"
assert_stderr_contains \
    "skaffold block prints the corrected command form" \
    "skaffold --kube-context=CONTEXT_NAME deploy" "$SKAFFOLD_NO_CONTEXT"

# ── Several calls in one command ─────────────────────────────────────────────
# Regression: a safe subcommand, or a context flag, anywhere in the command
# excused every other call in it.
echo ""
echo "Each call is judged on its own:"

assert_exit "helm lint does not excuse a chained helm upgrade" 2 \
    '{"tool_name":"Bash","tool_input":{"command":"helm lint ./c && helm upgrade app ./c"}}'
assert_exit "kubectl config does not excuse a chained kubectl delete" 2 \
    '{"tool_name":"Bash","tool_input":{"command":"kubectl config current-context; kubectl delete ns x"}}'
assert_exit "one --context does not excuse a second kubectl call" 2 \
    '{"tool_name":"Bash","tool_input":{"command":"kubectl --context=dev get ns; kubectl delete ns x"}}'
assert_exit "a safe helm call does not excuse kubectl" 2 \
    '{"tool_name":"Bash","tool_input":{"command":"helm template ./c | kubectl apply -f -"}}'
assert_exit "a call inside a command substitution is checked" 2 \
    '{"tool_name":"Bash","tool_input":{"command":"kubectl --context=dev get pod $(kubectl get pod -o name)"}}'
assert_exit "skaffold build does not excuse a chained skaffold deploy" 2 \
    '{"tool_name":"Bash","tool_input":{"command":"skaffold build && skaffold deploy"}}'
assert_exit "every call pinned is allowed" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"helm lint ./c && helm --kube-context=dev upgrade app ./c && kubectl --context=dev get pods"}}'
assert_exit "flag after a command substitution still counts" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"kubectl get pod $(kubectl get pod -o name --context=dev) --context=dev"}}'
assert_exit "flag after 2>&1 still counts" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"kubectl get pods 2>&1 --context=dev | head"}}'
assert_exit "flag on a continuation line still counts" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"helm upgrade app ./c \\\n  --kube-context=dev \\\n  --wait"}}'

# Regression: a shell keyword before the call hid it from the hook.
echo ""
echo "Calls after a shell keyword:"

assert_exit "a call in a for loop is checked" 2 \
    '{"tool_name":"Bash","tool_input":{"command":"for n in a b; do kubectl delete ns $n; done"}}'
assert_exit "a call after then is checked" 2 \
    '{"tool_name":"Bash","tool_input":{"command":"if true; then helm uninstall x; fi"}}'
assert_exit "a call in braces is checked" 2 \
    '{"tool_name":"Bash","tool_input":{"command":"{ kubectl delete ns x; }"}}'
assert_exit "a negated condition is checked" 2 \
    '{"tool_name":"Bash","tool_input":{"command":"if ! kubectl get ns x; then echo no; fi"}}'
assert_exit "a pinned call in a loop is allowed" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"for n in a b; do kubectl --context=dev delete ns $n; done"}}'
assert_exit "a keyword as an argument is allowed" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"echo then kubectl get ns"}}'

# Regression: a hook that runs into its 5 s timeout does not block, and a long
# command took it past that.
echo ""
echo "Long commands:"

long_json=$({ for _ in $(seq 1500); do echo 'x=$(a) y'; done; echo 'kubectl delete ns x'; } |
    jq -Rs '{tool_name: "Bash", tool_input: {command: .}}')
long_rc=0
printf '%s' "$long_json" | timeout 5 bash "$HOOK" >/dev/null 2>&1 || long_rc=$?
if [ "$long_rc" -eq 2 ]; then
    printf "  PASS: %s\n" "1500 lines are judged within the hook timeout"
    PASS=$((PASS + 1))
else
    printf "  FAIL: %s (exit %d, 124 = timed out)\n" "1500 lines are judged within the hook timeout" "$long_rc"
    FAIL=$((FAIL + 1))
fi

# ── Edge cases ───────────────────────────────────────────────────────────────
echo ""
echo "Edge cases:"

assert_exit \
    "empty command is allowed" 0 \
    '{"tool_name":"Bash","tool_input":{}}'

assert_exit \
    "non-kubectl command is allowed" 0 \
    '{"tool_name":"Bash","tool_input":{"command":"git status"}}'

# ── Version marker (#3532) ──────────────────────────────────────────────────
# The block message ends with this plugin's version marker, so the weekly
# friction report can tell which build blocked (#3532). A copy of the hook
# without lib/ still blocks, with no marker.
echo ""
echo "Version marker:"
MARKER="$(jq -r '"[\(.name)@\(.version)]"' "$(dirname "$HOOK")/../.claude-plugin/plugin.json")"
BLOCKED_JSON='{"tool_name":"Bash","tool_input":{"command":"kubectl get pods"}}'
NOLIB=$(mktemp -d) || { echo "mktemp -d failed" >&2; exit 1; }
trap 'rm -rf "$NOLIB"' EXIT
cp "$HOOK" "$NOLIB/hook.sh"
rc=0
out=$(printf '%s' "$BLOCKED_JSON" | env -u CLAUDE_PLUGIN_ROOT bash "$HOOK" 2>&1 >/dev/null) || rc=$?
if [ "$rc" -eq 2 ] && [ "$(tail -n 1 <<<"$out")" = "$MARKER" ]; then
    printf "  PASS: a block ends with %s\n" "$MARKER"; PASS=$((PASS + 1))
else
    printf "  FAIL: a block ends with %s (exit %d: %s)\n" "$MARKER" "$rc" "$out"; FAIL=$((FAIL + 1))
fi
rc=0
out=$(printf '%s' "$BLOCKED_JSON" | bash "$NOLIB/hook.sh" 2>&1 >/dev/null) || rc=$?
if [ "$rc" -eq 2 ] && ! grep -qF "$MARKER" <<<"$out"; then
    printf "  PASS: without lib/ it still blocks, unmarked\n"; PASS=$((PASS + 1))
else
    printf "  FAIL: without lib/ it still blocks, unmarked (exit %d: %s)\n" "$rc" "$out"; FAIL=$((FAIL + 1))
fi

# ── Summary ──────────────────────────────────────────────────────────────────
echo ""
echo "Results: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ] && exit 0 || exit 1
