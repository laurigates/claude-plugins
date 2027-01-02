# Justfile - Claude Code Plugin Collection
# Run `just` or `just help` to see available recipes

set positional-arguments

# Output conventions (.claude/rules/structured-script-output.md § Human view):
#   - a recipe that runs a report script goes through {{pretty}}: styled with a
#     closing ✓/!/✗ verdict on a terminal, the script's own bytes through a pipe
#   - a recipe that prints its own status lines sources {{ui}} for ui_ok & co.
#   - a tool with its own colours (bun, tsc, biome, uv, pi) runs directly
pretty := "python3 '" + module_directory() + "/scripts/run-pretty.py'"
ui := module_directory() + "/scripts/lib/ui.sh"
# module_directory(), because a parent justfile mounts this one with `mod`.
harness := "python3 '" + module_directory() + "/scripts/harness.py'"
# The one version pre-commit and CI run (scripts/check-ruff-version-sync.sh).
ruff_version := `sed -n '/ruff-pre-commit/,/rev:/s/.*rev: v//p' .pre-commit-config.yaml`

# System-prompt override A/B testing harness (`just claude-probe::<recipe>`)
mod claude-probe 'experiments/claude-probe'
# Does the skill catalog help an agent route? (`just skill-catalog-routing::<recipe>`)
mod skill-catalog-routing 'experiments/skill-catalog-routing'
# Subagent compaction experiment (`just subagent-compaction::<recipe>`)
mod subagent-compaction 'experiments/subagent-compaction'

# git add && git commit lock experiment (`just git-chain-index-lock::<recipe>`)
mod git-chain-index-lock 'experiments/git-chain-index-lock'

# Show available recipes
default:
    @just --list

####################
# Linting
####################

# Lint SKILL.md context commands for patterns that break backtick execution
[group: "lint"]
[no-exit-message]
lint-context-commands *args:
    @{{pretty}} lint-context-commands -- ./scripts/lint-context-commands.sh "$@"

# Run plugin compliance checks (validates plugin.json, frontmatter, marketplace, release-please)
[group: "lint"]
[no-exit-message]
lint-compliance *args:
    @{{pretty}} lint-compliance -- ./scripts/plugin-compliance-check.sh "$@"

# Run blueprint health check (skill inventory, staleness, frontmatter completeness)
[group: "lint"]
[no-exit-message]
lint-health:
    @{{pretty}} lint-health -- ./scripts/blueprint-health-check.sh

# Run infrastructure compliance check (registry sync, workflow health, versions, security)
[group: "lint"]
[no-exit-message]
lint-infra:
    @{{pretty}} lint-infra -- ./scripts/infra-compliance-check.sh

# Lint taskwarrior-plugin docs for hyphenated tag names (taskwarrior parser quirk)
[group: "lint"]
[no-exit-message]
lint-taskwarrior-tags:
    @{{pretty}} lint-taskwarrior-tags -- ./scripts/lint-taskwarrior-tags.sh

# Channel M scan for the six context-engineering shifts (C1-C6); --strict gates the always-loaded ratchet
[group: "lint"]
[no-exit-message]
lint-context-engineering *args:
    @{{pretty}} lint-context-engineering -- ./scripts/check-context-engineering.py "$@"

# Lint all shell scripts for shell-scripting.md compliance (shebang, set flags, block())
[group: "lint"]
[no-exit-message]
lint-shell *args:
    @{{pretty}} lint-shell -- ./scripts/lint-shell-scripts.sh "$@"

# Deliberately NOT in lint-all: it needs the pack repos checked out locally
# (~/repos/laurigates/comfyui-nodes), so on any other machine — and in CI — it
# would report a clean no-op and make lint-all look greener than it is. The
# scheduled sweep is .github/workflows/fleet-drift-audit.yml.
# Report drift between the ComfyUI pack fleet and the scaffold template
[group: "lint"]
[no-exit-message]
lint-fleet-drift *args:
    @{{pretty}} lint-fleet-drift -- ./plugins/comfyui-plugin/skills/comfyui-node-scaffold/scripts/check-fleet-drift.py "$@"

# The checks only read, so they run at the same time and lint-all takes as long as
# the slowest one. A passing check prints only its verdict line; a failing one
# prints its whole report under it.
# Run all lint checks and print one verdict line per check
[group: "lint"]
[no-exit-message]
lint-all:
    #!/usr/bin/env bash
    set -euo pipefail
    . "{{ui}}"
    if ui_color_on 1; then export FORCE_COLOR=1; else export NO_COLOR=1; fi
    logs="$(mktemp -d)"
    trap 'rm -rf "$logs"' EXIT
    checks=(lint-context-commands lint-taskwarrior-tags lint-context-engineering lint-infra lint-health lint-shell lint-compliance)
    pids=() failed=()
    for check in "${checks[@]}"; do
        REPORT_VIEW=human "{{just_executable()}}" --justfile "{{module_directory()}}/justfile" "$check" >"$logs/$check" 2>&1 &
        pids+=("$!")
    done
    for i in "${!checks[@]}"; do
        check="${checks[$i]}"
        if [ -t 1 ]; then printf '%s… %s%s' "$UI_DIM" "$check" "$UI_RESET"; fi
        rc=0
        wait "${pids[$i]}" || rc=$?
        if [ -t 1 ]; then printf '\r\033[K'; fi
        tail -n 1 "$logs/$check"
        if [ "$rc" -ne 0 ]; then
            failed+=("$check")
            sed -e '$d' -e 's/^/    /' "$logs/$check"
        fi
    done
    echo ""
    if [ "${#failed[@]}" -gt 0 ]; then
        ui_fail "${#failed[@]} of ${#checks[@]} lint checks failed: ${failed[*]}"
        exit 1
    fi
    ui_ok "all ${#checks[@]} lint checks passed (full report: just <check>)"

# Check Python and run every plugin lint; changes nothing
[group: "lint"]
lint: lint-all
    uvx "ruff@{{ruff_version}}" check .
    uvx "ruff@{{ruff_version}}" format --check .

####################
# Generated docs and assets
####################

# Regenerate docs/CATALOG.md from marketplace.json and the plugin dirs
[group: "docs"]
catalog:
    @{{pretty}} catalog -- python3 scripts/generate-catalog.py

# Uses d2 on PATH, else the docs-refresh cloud-session install under tmp/d2/.
# Re-render docs/diagrams/plugin-relationships.svg with the d2 version the .svg records
[group: "docs"]
[no-exit-message]
render-diagrams:
    #!/usr/bin/env bash
    set -euo pipefail
    . "{{ui}}"
    svg=docs/diagrams/plugin-relationships.svg
    want="$(grep -o 'data-d2-version="[^"]*"' "$svg" | cut -d'"' -f2)"
    d2_bin="$(command -v d2 || true)"
    [ -n "$d2_bin" ] || { [ -x "tmp/d2/d2-$want/bin/d2" ] && d2_bin="tmp/d2/d2-$want/bin/d2"; } || true
    if [ -z "$d2_bin" ]; then
        ui_fail "d2 $want not found. Install it: .claude/skills/docs-refresh/SKILL.md § Cloud sessions"
        exit 1
    fi
    have="$("$d2_bin" --version)"
    if [ "$have" != "$want" ]; then
        ui_fail "d2 is $have but $svg was rendered with $want; install $want (.claude/skills/docs-refresh/SKILL.md § Cloud sessions)"
        exit 1
    fi
    "$d2_bin" docs/diagrams/plugin-relationships.d2 "$svg"
    ui_ok "rendered $svg with d2 $have"

# The banner's text is outlined so it renders identically whatever fonts the viewer has.
# Render docs/assets: the social-preview PNG and the README banner
[group: "docs"]
brand-assets:
    #!/usr/bin/env bash
    set -euo pipefail
    . "{{ui}}"
    rsvg-convert docs/assets/social-preview.svg -o docs/assets/social-preview.png
    ui_ok "docs/assets/social-preview.png"
    rsvg-convert -f svg docs/assets/readme-banner.src.svg -o docs/assets/readme-banner.svg
    ui_ok "docs/assets/readme-banner.svg"

####################
# Config drift
####################

# The EXPENSIVE tier of config-drift: semantic overlap + promotion candidates.
#
# Deliberately NOT in lint-all and NOT reachable from the SessionStart probe.
# It runs the analyzer through `uv run --script` because the PEP-723 block at
# the top of config-drift.py declares fastembed + numpy, and neither is
# installed for the bare `python3` the probe hook and the test suite invoke —
# so this is the only supported way to reach the embedding pass. First run
# downloads the BAAI/bge-small-en-v1.5 model; later runs read
# ~/.cache/config-drift/embeddings.json, which is content-keyed and warm.
#
# It existed only as a command line in a PR body before this recipe.
#
# Exits 1 whenever any warn-severity finding exists, which on a real corpus is
# the normal state (review_staleness alone accounts for ~49 unwaived). That is
# the analyzer's standing contract, not a fault in this recipe — read the
# report, and use `--gate` (exit 2 on error only) for a CI gate.
#
# Reads this repo's committed waiver file — the same one CI reads — so a hand
# run reports what CI reports. Both flags can be overridden from {{args}} (the
# last occurrence wins): `just config-drift-semantic --format=waivers` drafts
# waiver entries, hashes filled in, for the findings the committed file does not
# already cover (#2319).
# Semantic-tier config drift: embedding overlap and promotion candidates
[group: "lint"]
config-drift-semantic *args:
    uv run --script ./plugins/health-plugin/scripts/config-drift.py --format=report --waivers plugins/health-plugin/config-drift-waivers.json "$@"

# Embed every rule, skill, agent and CLAUDE.md of this checkout into the shared
# corpus index (#2529): corpus.jsonl, vectors.f32 and meta.json in
# $XDG_CACHE_HOME/claude-plugins-corpus-index/<hash of the checkout path>/. The
# pi / OpenCode adapters then need ollama for the query only, and `just
# config-drift-semantic --index` needs no model. Both refuse an index that no
# longer matches the files on disk, so rerun this after a pull. About a minute
# and a half on 4 CPU cores with nothing cached; later runs embed only what changed.
# Build the shared embedding index the adapters and config-drift read
[group: "lint"]
corpus-index *args:
    uv run --script ./plugins/health-plugin/scripts/config-drift.py --write-index "$@"

# Re-derive the T_PROMOTE distribution over a corpus (dev-only; see the
# constant's comment for the numbers this produced on 2026-08-29). Point --root
# at a wider tree to calibrate against it: `just config-drift-calibrate --root ~/repos`
# Measure the promotion-band distribution used to set T_PROMOTE
[group: "lint"]
config-drift-calibrate *args:
    uv run --script ./plugins/health-plugin/scripts/config-drift.py --calibrate "$@"

####################
# Testing
####################

# Run the script tests, the adapter tests included
[group: "test"]
test: test-skill-scripts adapters-test

# Run every skill-local regression test (**/skills/**/scripts/tests/test-*.sh). Usage: just test-skill-scripts [--jobs N] [--only <glob>]...
[group: "test"]
[no-exit-message]
test-skill-scripts *args:
    @{{pretty}} test-skill-scripts -- ./scripts/run-skill-script-tests.sh "$@"

# Prove tests can fail: run them on old or mutated source, then restore it. Usage: just teeth-check (--from-ref REF FILE... | --mutants TABLE.json | --replace FILE BEFORE AFTER) -- <test command...>
[group: "test"]
[no-exit-message]
teeth-check *args:
    @{{pretty}} teeth-check -- ./plugins/testing-plugin/skills/test-teeth-check/scripts/teeth-check.py "$@"

####################
# GitHub
####################

# Rebase all open PRs onto their base branch
[group: "github"]
[confirm("This will rebase all open PRs. Continue?")]
[no-exit-message]
pr-rebase-all:
    #!/usr/bin/env bash
    set -euo pipefail
    . "{{ui}}"
    prs="$(gh pr list --limit 200 --json number,title --jq '.[] | "\(.number)\t\(.title)"')"
    if [ -z "$prs" ]; then
        ui_skip "no open PRs"
        exit 0
    fi
    rebased=0 failed=0
    while IFS=$'\t' read -r pr title; do
        if reason="$(gh pr update-branch --rebase "$pr" 2>&1 </dev/null)"; then
            ui_ok "#$pr $title"
            rebased=$((rebased + 1))
        else
            ui_fail "#$pr $title"
            ui_note "${reason##*$'\n'}"
            failed=$((failed + 1))
        fi
    done <<<"$prs"
    echo ""
    if [ "$failed" -gt 0 ]; then ui_fail "$rebased rebased, $failed failed"; exit 1; fi
    ui_ok "$rebased rebased"

####################
# Harness setup (pi, agy, OpenCode)
####################

# Covers every harness that is installed, or only the ones named: `just harness-sync pi agy`.
# Fixes the skill registration, subagents, safety hooks, missing or outdated pi
# packages and the CLI version, then probes each fix again. Keeps your plugin
# scope, agent models, version pins and anything this repo did not write.
# `--offline` skips CLI and package versions. Run it from the main checkout.
# Bring pi, agy and OpenCode up to date with this checkout: report what was right, wrong and fixed
[group: "harness"]
[no-exit-message]
harness-sync *harnesses:
    @{{harness}} sync "$@"

# Same checks as harness-sync, with nothing changed
[group: "harness"]
[no-exit-message]
harness-check *harnesses:
    @{{harness}} check "$@"

####################
# Adapters (skill-discovery core — ADR-0022)
####################

# Run the adapters test suite (bun test; includes the eval meta-tests)
[group: "adapters"]
adapters-test:
    cd adapters && bun test

# Type-check + lint the adapters package (local↔CI parity with test-adapters.yml)
[group: "adapters"]
adapters-check:
    cd adapters && bunx tsc --noEmit && bunx biome ci .

# `bun install` inside adapters/ — the docs' "Step 1" for every consumer. It is
# needed for tsc/bun test/the eval harness, not for pi at runtime (pi's extension
# loader aliases typebox to its own copy).
# Install the adapters package's bun dependencies
[group: "adapters"]
adapters-install:
    cd adapters && bun install

# Run the retrieval eval (BM25-only smoke; structured === SECTION === output)
[group: "adapters"]
[no-exit-message]
eval-adapter *args:
    @cd adapters && {{pretty}} eval-adapter -- bun eval/run-eval.ts "$@"

# Run the retrieval eval with hybrid fusion (needs a reachable ollama /api/embed)
[group: "adapters"]
[no-exit-message]
eval-adapter-hybrid:
    @cd adapters && {{pretty}} eval-adapter-hybrid -- bun eval/run-eval.ts --with-embeddings

# The pi part of `just harness-check`: CLI, skill adapter, packages, subagents and
# safety hooks, compared with this checkout. The skill scope is the global
# config's plugin filter; a project `.pi/skill-discovery.json` overrides it, so
# the per-directory answer is `just pi-adapter-status <dir>`.
# Check pi's setup against this checkout (no model call, no changes)
[group: "adapters"]
[no-exit-message]
pi-adapter-check *args:
    @{{harness}} check pi "$@"

# What the adapter resolves for ONE directory — the verification step for a
# `plugins` filter, which is otherwise visible only inside a live session. Runs
# the binding's own `loadConfig` → `buildIndex` path in one process: no pi
# session, no model call, no writes beyond the shared embedding cache. Prints
# `KEY=value` lines (REPO_ROOT, CONFIG_GLOBAL/PROJECT, SKILL_SCOPE, PLUGINS, K,
# PINS, MODE, INDEXED, MARKETPLACE, PROJECT_SKILLS) and the config/scan warnings
# on stderr with the session's `skill-discovery:` prefix. `--search "<query>"`
# adds the ranked hits, so a wrong scope shows up as a wrong top-1 (the query is
# a positional, so shell quoting survives:
# `just pi-adapter-status . 'deploy the SD card'`). Defaults to the directory
# `just` was invoked from, i.e. the project a session would run in. Informational:
# a BM25-only index is reported, not failed, so the exit status stays 0.
# Report what the adapter indexes for a directory, and how a query ranks there
[group: "adapters"]
pi-adapter-status dir=invocation_directory() query="":
    @{{pretty}} pi-adapter-status -- bun "{{module_directory()}}/adapters/pi/status.ts" "{{dir}}" "{{query}}"

# Set the `plugins` key of ONE skill-discovery config file, validating every name
# against the marketplace first (scripts/set-adapter-plugins.sh, tested by
# scripts/tests/test-set-adapter-plugins.sh). Every other key is preserved.
# Defaults to the global config `setup-pi` writes; pass the project path for a
# single-repo scope, which the adapter prefers over the global file:
#   just pi-adapter-scope .pi/skill-discovery.json git-plugin macos-plugin
# With no names the key is deleted, so the file falls back to "every plugin".
# Scope the adapter's skill index for one config file (default: the global one)
[group: "adapters"]
pi-adapter-scope config=pi_skill_discovery *plugins: (_require-plugins plugins)
    @{{pretty}} pi-adapter-scope -- ./scripts/set-adapter-plugins.sh pi "{{config}}" {{plugins}}

# Launches pi with the ADR-0022 skill-discovery extension via --extension,
# replacing the uncapped native <available_skills> listing with pins + ranked
# top-k. Pass args through, e.g. `just pi-adapter -p "find a git-commit skill"`.
# Make it permanent with `just pi-adapter-register`.
# Trial the pi adapter with ZERO config changes (interactive unless -p is passed)
[group: "adapters"]
pi-adapter *args:
    pi -e "{{module_directory()}}/adapters/pi/index.ts" "$@"

# Persist the adapter into pi's `extensions` array (global ~/.pi/agent/settings.json
# by default; override target with PI_SETTINGS=<path>, e.g. a project .pi/settings.json).
# Idempotent and non-clobbering: appends only the one path (and drops this
# adapter's entries at paths that no longer exist), preserves every other key,
# creates the file if absent. NB pi loads local extensions from `extensions`, NOT
# the `packages` array `pi install`/`pi list` manage — so `pi list` will not show
# it; that is expected, not a failure.
# Register the pi adapter permanently (edits pi's settings.json, reversible)
[group: "adapters"]
[no-exit-message]
pi-adapter-register:
    @{{harness}} register pi

# Same PI_SETTINGS override. No-op if it was never registered.
# Unregister the pi adapter (reverses pi-adapter-register)
[group: "adapters"]
[no-exit-message]
pi-adapter-unregister:
    @{{harness}} unregister pi

####################
# OpenCode (adapter + agents/hooks export)
####################

# Defaults are overridable via environment or `just opencode_model=… <recipe>`.
opencode_config := env_var_or_default("OPENCODE_CONFIG", "~/.config/opencode")
opencode_model := env_var_or_default("OPENCODE_MODEL", "mlx-community/Qwen3.6-35B-A3B-4bit")
opencode_port := env_var_or_default("OPENCODE_PORT", "8080")
opencode_provider := "mlx-local"
# Default ecosystem plugins baked into the generated config (verified npm packages,
# no API key, self-host-friendly). Override with OPENCODE_PLUGINS or `just opencode_plugins=…`.
# Full verified menu (incl. opt-in + OCX plugins) in docs/opencode-export.md.
opencode_plugins := env_var_or_default("OPENCODE_PLUGINS", "@openspoon/subtask2 opencode-pty @tarquinen/opencode-dcp")

# Skills are NOT exported — they reach OpenCode via the adapter (ADR-0022, #2094).
# Args pass through: [OUTPUT_DIR] [--plugin NAME ...].
# Project subagents + hooks to OpenCode format (output: dist/opencode)
[group: "opencode"]
[no-exit-message]
export-opencode *args:
    @{{pretty}} export-opencode -- ./scripts/export-opencode.sh "$@"

# Additive: the user's own agents/plugins under the target are preserved.
# Target: OPENCODE_CONFIG (default ~/.config/opencode).
# Install exported agents + hook plugins into an OpenCode config dir; optional plugin names limit it
[group: "opencode"]
[no-exit-message]
install-opencode *plugins:
    #!/usr/bin/env bash
    set -euo pipefail
    flags=(); for p in {{plugins}}; do flags+=(--plugin "$p"); done
    {{pretty}} install-opencode -- ./scripts/install-opencode.sh "{{opencode_config}}" ${flags[@]+"${flags[@]}"}

# Non-destructive: an existing opencode.json is kept and a .opencode-sample written.
# Target: OPENCODE_CONFIG. Plugin names go into the adapter options' "plugins".
# Generate opencode.json (provider + skill adapter) + agents/orchestrator.md; optional plugin names scope the adapter
[group: "opencode"]
[no-exit-message]
configure-opencode *plugins:
    #!/usr/bin/env bash
    set -euo pipefail
    flags=(); for p in {{plugins}}; do flags+=(--plugin "$p"); done
    {{pretty}} configure-opencode -- ./scripts/configure-opencode.sh "{{opencode_config}}" \
        --provider "{{opencode_provider}}" \
        --model "{{opencode_model}}" \
        --port "{{opencode_port}}" \
        --plugins "{{opencode_plugins}}" \
        ${flags[@]+"${flags[@]}"}

# Plugin names limit all three surfaces: the adapter indexes only their skills
# ("plugins" in its opencode.json options), and only their subagents and hook
# plugins are installed. With no names "plugins" is removed, so re-running
# unscoped is really unscoped. configure-opencode keeps an existing opencode.json;
# the adapter entry is then added to it.
# Install + configure for OpenCode, then print the serve + run next steps; optional plugin names limit all three
[group: "opencode"]
[no-exit-message]
setup-opencode *plugins: _opencode-version (_require-plugins plugins) (configure-opencode plugins) && _opencode-next-steps
    @OPENCODE_CONFIG="{{opencode_config}}" {{harness}} register opencode
    @{{pretty}} opencode-scope -- ./scripts/set-adapter-plugins.sh opencode "{{opencode_config}}/opencode.json" {{plugins}}
    @OPENCODE_CONFIG="{{opencode_config}}" {{harness}} sync opencode --offline

# The adapter and the hook plugins need the default export OpenCode 1.18.29 added.
[private]
[no-exit-message]
_opencode-version:
    #!/usr/bin/env bash
    set -euo pipefail
    . "{{ui}}"
    version="$(opencode --version 2>/dev/null | grep -oE '[0-9]+\.[0-9.]+' || true)"
    if [ -n "$version" ] && [ "$(printf '%s\n' 1.18.29 "$version" | sort -V | head -1)" != 1.18.29 ]; then
        ui_fail "OpenCode $version is older than 1.18.29 and loads neither our skill adapter nor our hook plugins; nothing was installed"
        ui_note "upgrade it: mise use -g npm:@opencode/cli"
        exit 1
    fi

[private]
_opencode-next-steps:
    #!/usr/bin/env bash
    set -euo pipefail
    . "{{ui}}"
    ui_head "Next steps"
    ui_step 1 "Install the server" "uv tool install mlx-lm"
    ui_step 2 "Serve the model" "just serve-opencode-model"
    ui_note "   or: mlx_lm.server --model {{opencode_model}} --port {{opencode_port}}"
    ui_step 3 "Verify it is up" "curl -s localhost:{{opencode_port}}/v1/models"
    ui_step 4 "Run OpenCode" "cd <project> && opencode"
    ui_note "   Tab or /agents reaches the orchestrator"

# Serve the local model via mlx-lm (OpenAI-compatible /v1 on the configured port)
[group: "opencode"]
serve-opencode-model:
    mlx_lm.server --model {{opencode_model}} --port {{opencode_port}}

# Opt-in: install OCX orchestration plugins (worktree + background-agents; excludes workspace)
[group: "opencode"]
install-opencode-ocx target=opencode_config:
    @{{pretty}} install-opencode-ocx -- ./scripts/install-opencode-ocx.sh "{{target}}"

# The OpenCode part of `just harness-check`.
# Check OpenCode's setup against this checkout (no model call, no changes)
[group: "adapters"]
[no-exit-message]
oc-adapter-check *args:
    @OPENCODE_CONFIG="{{opencode_config}}" {{harness}} check opencode "$@"

# `just configure-opencode` already wires the adapter into a config it generates;
# this is the path for a hand-tuned config the generator refuses to clobber.
# Register the OpenCode adapter into an existing opencode.json (idempotent, reversible)
[group: "adapters"]
[no-exit-message]
oc-adapter-register target=opencode_config:
    @OPENCODE_CONFIG="{{target}}" {{harness}} register opencode

# No-op if it was never registered.
# Unregister the OpenCode adapter (reverses oc-adapter-register)
[group: "adapters"]
[no-exit-message]
oc-adapter-unregister target=opencode_config:
    @OPENCODE_CONFIG="{{target}}" {{harness}} unregister opencode

####################
# pi (pi.dev) export
####################

# Local-model defaults (overridable via environment or `just pi_model=… <recipe>`).
pi_model := env_var_or_default("PI_MODEL", "mlx-community/Qwen3.6-35B-A3B-4bit")
pi_port := env_var_or_default("PI_PORT", "8080")
pi_home := env_var_or_default("PI_CODING_AGENT_DIR", "~/.pi/agent")
# Where `install-pi-agents` writes projected subagents. Global by default; a
# project that keeps its own agents in .pi/agents/ overrides the global ones
# (pi resolves project > workspace > global).
pi_agents_dir := env_var_or_default("PI_AGENTS_DIR", pi_home / "agents")
# Where `install-pi-hooks` writes the safety-hook extension. Global by default;
# a project .pi/extensions/ dir loads only once the project is trusted.
pi_extensions_dir := env_var_or_default("PI_EXTENSIONS_DIR", pi_home / "extensions")
# The pi adapter's config file, where `setup-pi <plugin>...` writes "plugins".
# Global by default; a project .pi/skill-discovery.json overrides it key by key.
# The adapter reads this path whatever PI_CODING_AGENT_DIR says.
pi_skill_discovery := env_var_or_default("PI_SKILL_DISCOVERY", "~/.pi/agent/skill-discovery.json")

# Fail with exit 2 on a name that is not a plugin directory, before a setup
# recipe's other dependencies write anything (scripts/lib/plugin-args.sh).
[private]
_require-plugins *plugins:
    #!/usr/bin/env bash
    set -euo pipefail
    . "{{module_directory()}}/scripts/lib/plugin-args.sh"
    for p in {{plugins}}; do require_plugin "{{module_directory()}}" "$p"; done

# Serve the local model via mlx-lm (OpenAI-compatible /v1 on the configured port)
[group: "pi"]
serve-pi-model:
    mlx_lm.server --model {{pi_model}} --port {{pi_port}}

# Subagents are the one surface pi cannot read in place: it does not look at
# `.claude/agents/`, so all 21 marketplace agents stay invisible until projected
# into pi-subagents' frontmatter (#2633). Skills are NOT exported — the adapter
# serves those (ADR-0022). See docs/pi-export.md § Subagents.
# `model` (#2649): preserve (default) keeps each agent's `model: opus`; inherit
# drops the key so a local-model-only pi runs agents on the session model
# instead of reporting `(unavailable, fallback: inherit)` on every dispatch; any
# other value is a pi model id applied to every agent.
# `model_map` (e.g. opus=prov/large,haiku=prov/small) sends each pinned tier to
# its own target; agents whose tier is not in the map follow `model`.
# Trailing plugin names limit the export to those plugins' agents.
# Project marketplace subagents into pi-subagents' agent format (output: dist/pi)
[group: "pi"]
export-pi-agents out="dist/pi" model="preserve" model_map="" *plugins:
    #!/usr/bin/env bash
    set -euo pipefail
    out="{{out}}"
    case "$out" in /*) ;; *) out="{{module_directory()}}/$out" ;; esac
    map_args=()
    if [ -n {{quote(model_map)}} ]; then map_args=(--model-map={{quote(model_map)}}); fi
    flags=(); for p in {{plugins}}; do flags+=(--plugin "$p"); done
    {{pretty}} export-pi-agents -- python3 "{{module_directory()}}/scripts/export-pi-agents.py" \
        --model={{quote(model)}} ${map_args[@]+"${map_args[@]}"} ${flags[@]+"${flags[@]}"} \
        "{{module_directory()}}" "$out"

# Additive: agents you wrote yourself under <target> are preserved, also one that
# has the name of ours — never an rm -rf of a shared directory. No-op with a hint when @tintinweb/pi-subagents is
# absent, because pi ignores .pi/agents/ entirely without it: installing anyway
# would look like it worked and change nothing.
# `model` and `model_map` are the same switches as export-pi-agents; trailing
# plugin names limit the install to those plugins' agents (zero is fine). Names
# are validated first, so a typo exits 2 even when the install would self-skip.
# Install exported subagents into a pi agents dir (default: global)
[group: "pi"]
install-pi-agents target=pi_agents_dir model="preserve" model_map="" *plugins: (_require-plugins plugins)
    #!/usr/bin/env bash
    set -euo pipefail
    . "{{ui}}"
    target="{{target}}"
    if [ "${target#\~}" != "$target" ]; then
        target="$HOME${target#\~}"
    fi
    agent_home="${PI_CODING_AGENT_DIR:-$HOME/.pi/agent}"
    if ! grep -q 'pi-subagents' "$agent_home/settings.json" 2>/dev/null \
        && [ ! -d "$agent_home/npm/node_modules/@tintinweb/pi-subagents" ]; then
        ui_warn "SKIP: @tintinweb/pi-subagents is not installed — pi ignores $target without it"
        ui_note "install it with: pi install npm:@tintinweb/pi-subagents"
        exit 0
    fi
    tmp="$(mktemp -d)"
    trap 'rm -rf "$tmp"' EXIT
    map_args=()
    if [ -n {{quote(model_map)}} ]; then map_args=(--model-map={{quote(model_map)}}); fi
    flags=(); for p in {{plugins}}; do flags+=(--plugin "$p"); done
    python3 "{{module_directory()}}/scripts/export-pi-agents.py" \
        --model={{quote(model)}} ${map_args[@]+"${map_args[@]}"} ${flags[@]+"${flags[@]}"} \
        "{{module_directory()}}" "$tmp" >/dev/null
    shopt -s nullglob
    exported=("$tmp"/agents/*.md)
    if [ "${#exported[@]}" -eq 0 ]; then
        ui_skip "no subagents in {{ if plugins == "" { "the marketplace" } else { plugins } }} — nothing installed in $target"
        exit 0
    fi
    placed="$({{harness}} install pi "$tmp/agents" "$target")"
    kept="$(sed -n 's/^KEPT_COUNT=//p' <<<"$placed")"
    ui_ok "installed $(( ${#exported[@]} - kept )) subagent file(s) in $target"
    if [ "$kept" -gt 0 ]; then
        ui_warn "not from this repo, left alone: $(sed -n 's/^KEPT=//p' <<<"$placed")"
    fi
    ui_note "project scope .pi/agents/ overrides this; add one with: just install-pi-agents .pi/agents"

# pi never evaluates a Claude Code hook manifest, so the marketplace's safety
# hooks are inert there until projected into a pi extension (#2634). Only the
# safety allowlist in the generator is exported; nudges are skipped by name.
# See docs/pi-export.md § Safety hooks.
# Trailing plugin names limit it to the hooks those plugins own.
# Project the marketplace safety hooks into one pi extension (output: dist/pi)
[group: "pi"]
export-pi-hooks out="dist/pi" *plugins:
    #!/usr/bin/env bash
    set -euo pipefail
    out="{{out}}"
    case "$out" in /*) ;; *) out="{{module_directory()}}/$out" ;; esac
    flags=(); for p in {{plugins}}; do flags+=(--plugin "$p"); done
    {{pretty}} export-pi-hooks -- python3 "{{module_directory()}}/scripts/generate-pi-hook-extension.py" \
        "{{module_directory()}}" "$out" ${flags[@]+"${flags[@]}"}

# pi auto-discovers <extensions>/*/index.ts, so no settings.json edit is needed.
# Replaces only a previous install of this extension (its index.ts carries the
# generator marker); refuses a same-named directory it did not write. Undo by
# deleting <target>/plugin-hooks. Trailing plugin names limit it to the hooks
# those plugins own; when they own none, nothing is installed and an existing
# install is left as it is.
# Install the safety-hook extension into a pi extensions dir (default: global)
[group: "pi"]
install-pi-hooks target=pi_extensions_dir *plugins:
    #!/usr/bin/env bash
    set -euo pipefail
    . "{{ui}}"
    target="{{target}}"
    if [ "${target#\~}" != "$target" ]; then
        target="$HOME${target#\~}"
    fi
    dest="$target/plugin-hooks"
    if [ -e "$dest" ] && ! grep -q 'Generated by scripts/generate-pi-hook-extension.py' "$dest/index.ts" 2>/dev/null; then
        ui_fail "REFUSED: $dest exists and was not installed by this recipe — move it aside first"
        exit 1
    fi
    tmp="$(mktemp -d)"
    trap 'rm -rf "$tmp"' EXIT
    flags=(); for p in {{plugins}}; do flags+=(--plugin "$p"); done
    python3 "{{module_directory()}}/scripts/generate-pi-hook-extension.py" \
        "{{module_directory()}}" "$tmp" ${flags[@]+"${flags[@]}"} >/dev/null
    if [ ! -d "$tmp/extensions/plugin-hooks" ]; then
        ui_skip "no safety hooks in {{plugins}} — nothing installed in $target"
        [ -e "$dest" ] && ui_note "the existing $dest is unchanged; remove it to drop its hooks"
        exit 0
    fi
    mkdir -p "$target"
    rm -rf "$dest"
    cp -R "$tmp/extensions/plugin-hooks" "$dest"
    ui_ok "installed $(find "$dest/hook-scripts" -name '*.sh' -not -path '*/lib/*' | wc -l | tr -d ' ') safety hook script(s) in $dest"
    ui_note "pi loads it on the next session; remove $dest to undo"

# Records the plugin scope, then lets harness-sync register the ADR-0022
# skill-discovery adapter and install pi-subagents, the subagents and the safety
# hooks, and prints the local-provider models.json block + run next steps.
# Plugin names limit all three surfaces: the adapter indexes only their skills
# ("plugins" in PI_SKILL_DISCOVERY, default ~/.pi/agent/skill-discovery.json),
# and only their subagents and safety hooks are installed. With no names the
# "plugins" key is removed, so re-running unscoped is really unscoped.
# Wire pi up end to end: adapter, subagents, safety hooks, then print next steps; optional plugin names limit all three
[group: "pi"]
[no-exit-message]
setup-pi *plugins: (_require-plugins plugins) && _pi-next-steps
    @{{pretty}} pi-scope -- ./scripts/set-adapter-plugins.sh pi "{{pi_skill_discovery}}" {{plugins}}
    @PI_AGENTS_DIR="{{pi_agents_dir}}" PI_EXTENSIONS_DIR="{{pi_extensions_dir}}" PI_SKILL_DISCOVERY="{{pi_skill_discovery}}" {{harness}} sync pi --offline

[private]
_pi-next-steps:
    #!/usr/bin/env bash
    set -euo pipefail
    . "{{ui}}"
    ui_head "Next steps"
    ui_step 1 "Install the server" "uv tool install mlx-lm"
    ui_step 2 "Serve the model" "just serve-pi-model"
    ui_note "   or: mlx_lm.server --model {{pi_model}} --port {{pi_port}}"
    ui_step 3 "Add a local provider" "~/.pi/agent/models.json"
    echo '     {"providers":{"mlx-local":{"baseUrl":"http://localhost:{{pi_port}}/v1","api":"openai-completions","apiKey":"mlx","compat":{"supportsDeveloperRole":false,"supportsReasoningEffort":false},"models":[{"id":"{{pi_model}}","name":"{{pi_model}} (local)","contextWindow":128000,"maxTokens":32000,"cost":{"input":0,"output":0,"cacheRead":0,"cacheWrite":0}}]}}}'
    ui_note "   full block + rationale: docs/pi-export.md"
    ui_step 4 "Run pi" "cd <project> && pi --model mlx-local/{{pi_model}}"
    ui_step 5 "Undo the wiring" "just pi-adapter-unregister"
    ui_note "   safety hooks: delete {{pi_extensions_dir}}/plugin-hooks"

####################
# Antigravity CLI (in-place skills + agent/hook export)
####################

agy_config := env_var_or_default("AGY_CONFIG", "~/.gemini/config")

# Project marketplace subagents + lifecycle hooks to Antigravity format (output: dist/antigravity)
[group: "antigravity"]
export-antigravity out="dist/antigravity":
    #!/usr/bin/env bash
    set -euo pipefail
    out="{{out}}"
    case "$out" in /*) ;; *) out="{{module_directory()}}/$out" ;; esac
    {{pretty}} export-antigravity -- ./scripts/export-antigravity.sh "$out"

# Install exported subagents into Antigravity agents dir (target: AGY_CONFIG, default ~/.gemini/config); optional plugin names limit it
[group: "antigravity"]
[no-exit-message]
install-antigravity-agents *plugins:
    #!/usr/bin/env bash
    set -euo pipefail
    flags=(); for p in {{plugins}}; do flags+=(--plugin "$p"); done
    {{pretty}} install-antigravity-agents -- ./scripts/install-antigravity.sh "{{agy_config}}" --agents-only ${flags[@]+"${flags[@]}"}

# Install safety hooks + CLAUDE_* variable rewriter (target: AGY_CONFIG, default ~/.gemini/config); optional plugin names limit it
[group: "antigravity"]
[no-exit-message]
install-antigravity-hooks *plugins:
    #!/usr/bin/env bash
    set -euo pipefail
    flags=(); for p in {{plugins}}; do flags+=(--plugin "$p"); done
    {{pretty}} install-antigravity-hooks -- ./scripts/install-antigravity.sh "{{agy_config}}" --hooks-only ${flags[@]+"${flags[@]}"}

# Register marketplace skills in-place via skills.json (zero copying, zero drift); optional plugin or <plugin>/<skill> names limit it
[group: "antigravity"]
[no-exit-message]
configure-antigravity *plugins:
    #!/usr/bin/env bash
    set -euo pipefail
    flags=(); for p in {{plugins}}; do case "$p" in */*) flags+=(--skill "$p") ;; *) flags+=(--plugin "$p") ;; esac; done
    {{pretty}} configure-antigravity -- ./scripts/configure-antigravity.sh "{{agy_config}}" ${flags[@]+"${flags[@]}"}

# Unregister marketplace skills from skills.json; optional plugin or <plugin>/<skill> names limit it
[group: "antigravity"]
[no-exit-message]
unconfigure-antigravity *plugins:
    #!/usr/bin/env bash
    set -euo pipefail
    flags=(); for p in {{plugins}}; do case "$p" in */*) flags+=(--skill "$p") ;; *) flags+=(--plugin "$p") ;; esac; done
    {{pretty}} unconfigure-antigravity -- ./scripts/configure-antigravity.sh "{{agy_config}}" --remove ${flags[@]+"${flags[@]}"}

# The agy part of `just harness-check`.
# Check Antigravity CLI's setup against this checkout (no model call, no changes)
[group: "antigravity"]
[no-exit-message]
agy-check *args:
    @AGY_CONFIG="{{agy_config}}" {{harness}} check agy "$@"

# Names add to an earlier scoped setup; `just unconfigure-antigravity` first starts over.
# End-to-end setup: register skills, install subagents + safety hooks; optional plugin names limit all three
[group: "antigravity"]
[no-exit-message]
setup-antigravity *plugins: && _agy-next-steps
    #!/usr/bin/env bash
    set -euo pipefail
    flags=(); for p in {{plugins}}; do flags+=(--plugin "$p"); done
    {{pretty}} configure-antigravity -- ./scripts/configure-antigravity.sh "{{agy_config}}" --all-surfaces ${flags[@]+"${flags[@]}"}
    AGY_CONFIG="{{agy_config}}" {{harness}} sync agy --offline

[private]
_agy-next-steps:
    #!/usr/bin/env bash
    set -euo pipefail
    . "{{ui}}"
    ui_head "Next steps"
    ui_step 1 "Run the CLI" "agy"
    ui_step 2 "Keep it current" "just harness-sync agy"
    ui_step 3 "Undo setup" "just unconfigure-antigravity"
