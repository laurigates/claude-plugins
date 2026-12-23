# Justfile - Claude Code Plugin Collection
# Run `just` or `just help` to see available recipes

set positional-arguments

# Subdirectory modules — invoke via `just <mod>::recipe`.
mod claude-probe 'experiments/claude-probe'
mod skill-catalog-routing 'experiments/skill-catalog-routing'
mod subagent-compaction 'experiments/subagent-compaction'

# Show available recipes
default:
    @just --list

####################
# Linting
####################

# Lint SKILL.md context commands for patterns that break backtick execution
[group: "lint"]
lint-context-commands *args:
    ./scripts/lint-context-commands.sh {{args}}

# Run plugin compliance checks (validates plugin.json, frontmatter, marketplace, release-please)
[group: "lint"]
lint-compliance *args:
    ./scripts/plugin-compliance-check.sh {{args}}

# Run blueprint health check (skill inventory, staleness, frontmatter completeness)
[group: "lint"]
lint-health:
    ./scripts/blueprint-health-check.sh

# Run infrastructure compliance check (registry sync, workflow health, versions, security)
[group: "lint"]
lint-infra:
    ./scripts/infra-compliance-check.sh

# Lint taskwarrior-plugin docs for hyphenated tag names (taskwarrior parser quirk)
[group: "lint"]
lint-taskwarrior-tags:
    ./scripts/lint-taskwarrior-tags.sh

# Regenerate docs/CATALOG.md from marketplace.json and the plugin dirs
catalog:
    python3 scripts/generate-catalog.py

# Re-render docs/diagrams/plugin-relationships.svg with the d2 version the .svg records.
# Uses d2 on PATH, else the docs-refresh cloud-session install under tmp/d2/.
render-diagrams:
    #!/usr/bin/env bash
    set -euo pipefail
    svg=docs/diagrams/plugin-relationships.svg
    want="$(grep -o 'data-d2-version="[^"]*"' "$svg" | cut -d'"' -f2)"
    d2_bin="$(command -v d2 || true)"
    [ -n "$d2_bin" ] || { [ -x "tmp/d2/d2-$want/bin/d2" ] && d2_bin="tmp/d2/d2-$want/bin/d2"; } || true
    if [ -z "$d2_bin" ]; then
        echo "d2 $want not found. Install it: .claude/skills/docs-refresh/SKILL.md § Cloud sessions" >&2
        exit 1
    fi
    have="$("$d2_bin" --version)"
    if [ "$have" != "$want" ]; then
        echo "d2 is $have but $svg was rendered with $want; install $want (.claude/skills/docs-refresh/SKILL.md § Cloud sessions)" >&2
        exit 1
    fi
    "$d2_bin" docs/diagrams/plugin-relationships.d2 "$svg"

# Render docs/assets: the social-preview PNG, and the README banner with its text
# outlined so it renders identically whatever fonts the viewer has
brand-assets:
    rsvg-convert docs/assets/social-preview.svg -o docs/assets/social-preview.png
    rsvg-convert -f svg docs/assets/readme-banner.src.svg -o docs/assets/readme-banner.svg

# Channel M scan for the six context-engineering shifts (C1-C6); --strict gates the always-loaded ratchet
[group: "lint"]
lint-context-engineering *args:
    ./scripts/check-context-engineering.py {{args}}

# Lint all shell scripts for shell-scripting.md compliance (shebang, set flags, block())
[group: "lint"]
lint-shell *args:
    ./scripts/lint-shell-scripts.sh {{args}}

# Deliberately NOT in lint-all: it needs the pack repos checked out locally
# (~/repos/laurigates/comfyui-nodes), so on any other machine — and in CI — it
# would report a clean no-op and make lint-all look greener than it is. The
# scheduled sweep is .github/workflows/fleet-drift-audit.yml.
# Report drift between the ComfyUI pack fleet and the scaffold template
[group: "lint"]
lint-fleet-drift *args:
    ./plugins/comfyui-plugin/skills/comfyui-node-scaffold/scripts/check-fleet-drift.py {{args}}

# Run all lint checks
[group: "lint"]
lint-all: lint-context-commands lint-compliance lint-health lint-infra lint-taskwarrior-tags lint-shell lint-context-engineering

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
    uv run --script ./plugins/health-plugin/scripts/config-drift.py --format=report --waivers plugins/health-plugin/config-drift-waivers.json {{args}}

# Re-derive the T_PROMOTE distribution over a corpus (dev-only; see the
# constant's comment for the numbers this produced on 2026-08-29). Point --root
# at a wider tree to calibrate against it: `just config-drift-calibrate --root ~/repos`
# Measure the promotion-band distribution used to set T_PROMOTE
[group: "lint"]
config-drift-calibrate *args:
    uv run --script ./plugins/health-plugin/scripts/config-drift.py --calibrate {{args}}

####################
# Testing
####################

# Run every skill-local regression test (**/skills/**/scripts/tests/test-*.sh). Usage: just test-skill-scripts [--jobs N] [--only <glob>]...
[group: "test"]
test-skill-scripts *args:
    ./scripts/run-skill-script-tests.sh "$@"

# Mutation probe: mutate a file with a sed expression, run a gate, restore the file, report MUTANT=killed|survived. Usage: just mutation-check [-E] <path> <sed-expr> -- <gate command...>
[group: "test"]
mutation-check *args:
    ./plugins/agent-patterns-plugin/skills/parallel-agent-dispatch/scripts/mutation-check.sh "$@"

####################
# GitHub
####################

# Rebase all open PRs onto their base branch
[group: "github"]
[confirm("This will rebase all open PRs. Continue?")]
pr-rebase-all:
    #!/usr/bin/env bash
    set -euo pipefail
    prs=$(gh pr list --json number,title --jq '.[].number')
    if [ -z "$prs" ]; then
        echo "No open PRs found"
        exit 0
    fi
    for pr in $prs; do
        title=$(gh pr view "$pr" --json title --jq '.title')
        printf "PR #%-5s %s ... " "$pr" "$title"
        if gh pr update-branch --rebase "$pr" 2>/dev/null; then
            echo "ok"
        else
            echo "FAILED"
        fi
    done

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
eval-adapter *args:
    cd adapters && bun eval/run-eval.ts {{args}}

# Run the retrieval eval with hybrid fusion (needs a reachable ollama /api/embed)
[group: "adapters"]
eval-adapter-hybrid:
    cd adapters && bun eval/run-eval.ts --with-embeddings

# node_modules populated + ollama reachable with nomic-embed-text = hybrid ranker;
# a missing embed model still works but degrades to BM25-only (worse ranking).
# Also reports the other pi extension surfaces (docs/pi-export.md § Extension
# surfaces): the two npm packages, and the safety-hook extension — which
# `setup-pi` installs and nothing else checks. SKILL_SCOPE is the global config's
# plugin filter only: a project `.pi/skill-discovery.json` overrides it, so the
# per-directory answer is `just pi-adapter-status <dir>`.
# `pi install` records each source in settings.json `packages` (a string or a
# {source} object): npm:<pkg>[@version] is matched on the package name, a git
# URL or local path on its last segment. npm installs also land under
# npm/node_modules/, which counts too. Informational like every other line: a
# missing package never fails the check.
# Verify the pi adapter's prerequisites (deterministic, no model call, no cost)
[group: "adapters"]
pi-adapter-check:
    #!/usr/bin/env bash
    set -euo pipefail
    ext="{{justfile_directory()}}/adapters/pi/index.ts"
    echo "=== PI ADAPTER PREREQS ==="
    command -v pi >/dev/null && echo "PI=$(pi --version 2>&1 | head -1)" || echo "PI=MISSING (bun install -g @earendil-works/pi)"
    [ -f "$ext" ] && echo "EXTENSION=$ext" || echo "EXTENSION=MISSING"
    [ -d "{{justfile_directory()}}/adapters/node_modules" ] && echo "NODE_MODULES=present" || echo "NODE_MODULES=MISSING (just adapters-install)"
    endpoint="${OLLAMA_ENDPOINT:-http://localhost:11434}"
    if models="$(curl -s --max-time 3 "$endpoint/api/tags" 2>/dev/null)"; then
        if grep -q '"name":"nomic-embed-text' <<<"$models"; then
            echo "EMBED_MODEL=nomic-embed-text (hybrid ranker available)"
        else
            echo "EMBED_MODEL=MISSING — ranker degrades to BM25-only (ollama pull nomic-embed-text)"
        fi
    else
        echo "OLLAMA=unreachable at $endpoint — ranker degrades to BM25-only"
    fi
    agent_home="${PI_CODING_AGENT_DIR:-$HOME/.pi/agent}"
    pi_package() {
        if jq -e --arg name "$1" '
                ($name | sub("^@[^/]+/"; "")) as $short
                | [.packages[]? | if type == "object" then .source else . end | strings
                   | if startswith("npm:")
                     then (ltrimstr("npm:") | try capture("^(?<n>@?[^@]+)").n catch "") == $name
                     else (rtrimstr("/") | split("/") | last | try capture("^(?<n>[^@]*)").n catch "" | rtrimstr(".git")) == $short
                     end]
                | any' "$agent_home/settings.json" >/dev/null 2>&1 \
            || [ -d "$agent_home/npm/node_modules/$1" ]; then
            echo "present ($1)"
        else
            echo "MISSING (pi install npm:$1) — $2"
        fi
    }
    echo "SUBAGENTS=$(pi_package @tintinweb/pi-subagents 'pi ignores exported agents without it')"
    echo "MCP_ADAPTER=$(pi_package pi-mcp-adapter 'pi has no MCP client, so .mcp.json servers are unreachable')"
    hooks="$agent_home/extensions/plugin-hooks"
    if [ -f "$hooks/index.ts" ]; then
        if grep -q 'Generated by scripts/generate-pi-hook-extension.py' "$hooks/index.ts"; then
            echo "HOOKS=present ($hooks)"
        else
            echo "HOOKS=foreign ($hooks — not installed by this repo)"
        fi
    else
        echo "HOOKS=MISSING (just install-pi-hooks) — every marketplace safety hook is inert under pi"
    fi
    scope_file="$agent_home/skill-discovery.json"
    # A malformed file or a non-array value reads as "no filter" — the same
    # fail-safe the adapter applies — so this line never claims a scope that is
    # not in effect.
    scoped="$(jq -c '(.plugins? // []) | if type == "array" then map(select(type == "string" and length > 0)) else [] end' \
        "$scope_file" 2>/dev/null || echo '[]')"
    if [ "$(jq 'length' <<<"$scoped")" -eq 0 ]; then
        echo "SKILL_SCOPE=all plugins (no \"plugins\" filter in $scope_file)"
    else
        echo "SKILL_SCOPE=$(jq 'length' <<<"$scoped") plugins ($(jq -r 'join(",")' <<<"$scoped")) — per-directory: just pi-adapter-status <dir>"
    fi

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
    bun "{{justfile_directory()}}/adapters/pi/status.ts" "{{dir}}" "{{query}}"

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
    ./scripts/set-adapter-plugins.sh pi "{{config}}" {{plugins}}

# Launches pi with the ADR-0022 skill-discovery extension via --extension,
# replacing the uncapped native <available_skills> listing with pins + ranked
# top-k. Pass args through, e.g. `just pi-adapter -p "find a git-commit skill"`.
# Make it permanent with `just pi-adapter-register`.
# Trial the pi adapter with ZERO config changes (interactive unless -p is passed)
[group: "adapters"]
pi-adapter *args:
    pi -e "{{justfile_directory()}}/adapters/pi/index.ts" {{args}}

# Persist the adapter into pi's `extensions` array (global ~/.pi/agent/settings.json
# by default; override target with PI_SETTINGS=<path>, e.g. a project .pi/settings.json).
# Idempotent and non-clobbering: appends only the one path, preserves every other
# key, creates the file if absent, writes mode 600. NB pi loads local extensions
# from `extensions`, NOT the `packages` array `pi install`/`pi list` manage — so
# `pi list` will not show it; that is expected, not a failure.
# Register the pi adapter permanently (edits pi's settings.json, reversible)
[group: "adapters"]
pi-adapter-register:
    #!/usr/bin/env bash
    set -euo pipefail
    ext="{{justfile_directory()}}/adapters/pi/index.ts"
    settings="${PI_SETTINGS:-$HOME/.pi/agent/settings.json}"
    mkdir -p "$(dirname "$settings")"
    [ -s "$settings" ] || echo '{}' > "$settings"
    if jq -e --arg ext "$ext" '(.extensions // []) | index($ext) != null' "$settings" >/dev/null; then
        echo "already registered in $settings:"
        echo "  $ext"
        exit 0
    fi
    tmp="$(mktemp "$(dirname "$settings")/settings.XXXXXX")"
    jq --arg ext "$ext" '.extensions = ((.extensions // []) + [$ext])' "$settings" > "$tmp"
    chmod 600 "$tmp"
    mv "$tmp" "$settings"
    echo "registered in $settings:"
    echo "  $ext"
    echo "Run any pi session (no -e needed) to use it; undo with \`just pi-adapter-unregister\`."

# Remove the adapter from pi's `extensions` array (mirror of pi-adapter-register;
# same PI_SETTINGS override). No-op if it was never registered.
# Unregister the pi adapter (reverses pi-adapter-register)
[group: "adapters"]
pi-adapter-unregister:
    #!/usr/bin/env bash
    set -euo pipefail
    ext="{{justfile_directory()}}/adapters/pi/index.ts"
    settings="${PI_SETTINGS:-$HOME/.pi/agent/settings.json}"
    if [ ! -f "$settings" ] || ! jq -e --arg ext "$ext" '(.extensions // []) | index($ext) != null' "$settings" >/dev/null; then
        echo "not registered in ${settings} — nothing to do"
        exit 0
    fi
    tmp="$(mktemp "$(dirname "$settings")/settings.XXXXXX")"
    jq --arg ext "$ext" '.extensions = ((.extensions // []) | map(select(. != $ext)))' "$settings" > "$tmp"
    chmod 600 "$tmp"
    mv "$tmp" "$settings"
    echo "unregistered from $settings:"
    echo "  $ext"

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
export-opencode *args:
    ./scripts/export-opencode.sh {{args}}

# Additive: the user's own agents/plugins under the target are preserved.
# Target: OPENCODE_CONFIG (default ~/.config/opencode).
# Install exported agents + hook plugins into an OpenCode config dir; optional plugin names limit it
[group: "opencode"]
install-opencode *plugins:
    #!/usr/bin/env bash
    set -euo pipefail
    flags=(); for p in {{plugins}}; do flags+=(--plugin "$p"); done
    ./scripts/install-opencode.sh "{{opencode_config}}" ${flags[@]+"${flags[@]}"}

# Non-destructive: an existing opencode.json is kept and a .opencode-sample written.
# Target: OPENCODE_CONFIG. Plugin names go into the adapter options' "plugins".
# Generate opencode.json (provider + skill adapter) + agents/orchestrator.md; optional plugin names scope the adapter
[group: "opencode"]
configure-opencode *plugins:
    #!/usr/bin/env bash
    set -euo pipefail
    flags=(); for p in {{plugins}}; do flags+=(--plugin "$p"); done
    ./scripts/configure-opencode.sh "{{opencode_config}}" \
        --provider "{{opencode_provider}}" \
        --model "{{opencode_model}}" \
        --port "{{opencode_port}}" \
        --plugins "{{opencode_plugins}}" \
        ${flags[@]+"${flags[@]}"}

# Plugin names limit all three surfaces: the adapter indexes only their skills
# ("plugins" in its opencode.json options), and only their subagents and hook
# plugins are installed. configure-opencode keeps an existing opencode.json, so
# set-adapter-plugins.sh then edits the adapter entry there in place; with no
# names it removes "plugins", so re-running unscoped is really unscoped.
# Install + configure, then print the serve + run next steps; optional plugin names limit all three
[group: "opencode"]
setup-opencode *plugins: (install-opencode plugins) (configure-opencode plugins)
    ./scripts/set-adapter-plugins.sh opencode "{{opencode_config}}/opencode.json" {{plugins}}
    @echo ""
    @echo "Next steps:"
    @echo "  1. Install the server:  uv tool install mlx-lm"
    @echo "  2. Serve the model:     just serve-opencode-model"
    @echo "     (or: mlx_lm.server --model {{opencode_model}} --port {{opencode_port}})"
    @echo "  3. Verify it is up:     curl -s localhost:{{opencode_port}}/v1/models"
    @echo "  4. Run OpenCode:        cd <project> && opencode   (Tab or /agents to reach orchestrator)"

# Serve the local model via mlx-lm (OpenAI-compatible /v1 on the configured port)
[group: "opencode"]
serve-opencode-model:
    mlx_lm.server --model {{opencode_model}} --port {{opencode_port}}

# Opt-in: install OCX orchestration plugins (worktree + background-agents; excludes workspace)
[group: "opencode"]
install-opencode-ocx target=opencode_config:
    ./scripts/install-opencode-ocx.sh "{{target}}"

# Verify the OpenCode adapter's prerequisites (deterministic, no model call, no cost)
[group: "adapters"]
oc-adapter-check target=opencode_config:
    #!/usr/bin/env bash
    set -euo pipefail
    ext="{{justfile_directory()}}/adapters/opencode/index.ts"
    target="{{target}}"
    target="${target/#\~/$HOME}"
    echo "=== OPENCODE ADAPTER PREREQS ==="
    command -v opencode >/dev/null && echo "OPENCODE=$(opencode --version 2>&1 | head -1)" || echo "OPENCODE=MISSING (mise use -g npm:opencode-ai)"
    [ -f "$ext" ] && echo "PLUGIN=$ext" || echo "PLUGIN=MISSING"
    [ -d "{{justfile_directory()}}/adapters/node_modules" ] && echo "NODE_MODULES=present" || echo "NODE_MODULES=MISSING (cd adapters && bun install)"
    cfg="$target/opencode.json"
    if [ -f "$cfg" ]; then
        jq -e --arg ext "$ext" '[.plugin // [] | .[] | select(type == "array") | .[0]] | index($ext) != null' "$cfg" >/dev/null \
            && echo "REGISTERED=true" || echo "REGISTERED=false (just oc-adapter-register)"
        # Without this the native uncapped <available_skills> block is still
        # injected and the model sees two competing skill surfaces.
        [ "$(jq -r '.permission.skill // "unset"' "$cfg")" = "deny" ] \
            && echo "NATIVE_LISTING=suppressed" || echo "NATIVE_LISTING=ACTIVE (needs permission.skill=deny)"
    else
        echo "CONFIG=MISSING ($cfg — just configure-opencode)"
    fi
    endpoint="${OLLAMA_ENDPOINT:-http://localhost:11434}"
    if models="$(curl -s --max-time 3 "$endpoint/api/tags" 2>/dev/null)"; then
        if grep -q '"name":"nomic-embed-text' <<<"$models"; then
            echo "EMBED_MODEL=nomic-embed-text (hybrid ranker available)"
        else
            echo "EMBED_MODEL=MISSING — ranker degrades to BM25-only (ollama pull nomic-embed-text)"
        fi
    else
        echo "OLLAMA=unreachable at $endpoint — ranker degrades to BM25-only"
    fi

# `just configure-opencode` already wires the adapter into a config it generates;
# this is the path for a hand-tuned config the generator refuses to clobber.
# Register the OpenCode adapter into an existing opencode.json (idempotent, reversible)
[group: "adapters"]
oc-adapter-register target=opencode_config:
    #!/usr/bin/env bash
    set -euo pipefail
    ext="{{justfile_directory()}}/adapters/opencode/index.ts"
    target="{{target}}"
    target="${target/#\~/$HOME}"
    cfg="$target/opencode.json"
    mkdir -p "$target"
    [ -f "$cfg" ] || echo '{}' > "$cfg"
    if jq -e --arg ext "$ext" '[.plugin // [] | .[] | select(type == "array") | .[0]] | index($ext) != null' "$cfg" >/dev/null; then
        echo "already registered in $cfg:"
        echo "  $ext"
        exit 0
    fi
    tmp="$(mktemp "$target/opencode.XXXXXX")"
    # Both halves land together: the plugin entry serves skills, the deny stops
    # OpenCode also injecting its own uncapped listing beside it.
    jq --arg ext "$ext" \
        '.plugin = ((.plugin // []) + [[$ext, {k: 5, pins: []}]]) | .permission = ((.permission // {}) + {skill: "deny"})' \
        "$cfg" > "$tmp"
    mv "$tmp" "$cfg"
    echo "registered in $cfg:"
    echo "  $ext"
    echo "Undo with \`just oc-adapter-unregister\`."

# No-op if it was never registered.
# Unregister the OpenCode adapter (reverses oc-adapter-register)
[group: "adapters"]
oc-adapter-unregister target=opencode_config:
    #!/usr/bin/env bash
    set -euo pipefail
    ext="{{justfile_directory()}}/adapters/opencode/index.ts"
    target="{{target}}"
    target="${target/#\~/$HOME}"
    cfg="$target/opencode.json"
    if [ ! -f "$cfg" ] || ! jq -e --arg ext "$ext" '[.plugin // [] | .[] | select(type == "array") | .[0]] | index($ext) != null' "$cfg" >/dev/null; then
        echo "not registered in ${cfg} — nothing to do"
        exit 0
    fi
    tmp="$(mktemp "$target/opencode.XXXXXX")"
    # Drop the deny too, or the model is left with no skill surface at all.
    jq --arg ext "$ext" \
        '.plugin = ((.plugin // []) | map(select((type == "array" and .[0] == $ext) | not))) | del(.permission.skill)' \
        "$cfg" > "$tmp"
    mv "$tmp" "$cfg"
    echo "unregistered from $cfg:"
    echo "  $ext"

####################
# pi (pi.dev) export
####################

# Local-model defaults (overridable via environment or `just pi_model=… <recipe>`).
pi_model := env_var_or_default("PI_MODEL", "mlx-community/Qwen3.6-35B-A3B-4bit")
pi_port := env_var_or_default("PI_PORT", "8080")
# Where `install-pi-agents` writes projected subagents. Global by default; a
# project that keeps its own agents in .pi/agents/ overrides the global ones
# (pi resolves project > workspace > global).
pi_agents_dir := env_var_or_default("PI_AGENTS_DIR", "~/.pi/agent/agents")
# Where `install-pi-hooks` writes the safety-hook extension. Global by default;
# a project .pi/extensions/ dir loads only once the project is trusted.
pi_extensions_dir := env_var_or_default("PI_EXTENSIONS_DIR", "~/.pi/agent/extensions")
# The pi adapter's config file, where `setup-pi <plugin>...` writes "plugins".
# Global by default; a project .pi/skill-discovery.json overrides it key by key.
pi_skill_discovery := env_var_or_default("PI_SKILL_DISCOVERY", "~/.pi/agent/skill-discovery.json")

# Fail with exit 2 on a name that is not a plugin directory, before a setup
# recipe's other dependencies write anything (scripts/lib/plugin-args.sh).
[private]
_require-plugins *plugins:
    #!/usr/bin/env bash
    set -euo pipefail
    . "{{justfile_directory()}}/scripts/lib/plugin-args.sh"
    for p in {{plugins}}; do require_plugin "{{justfile_directory()}}" "$p"; done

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
    case "$out" in /*) ;; *) out="{{justfile_directory()}}/$out" ;; esac
    map_args=()
    if [ -n {{quote(model_map)}} ]; then map_args=(--model-map={{quote(model_map)}}); fi
    flags=(); for p in {{plugins}}; do flags+=(--plugin "$p"); done
    python3 "{{justfile_directory()}}/scripts/export-pi-agents.py" \
        --model={{quote(model)}} ${map_args[@]+"${map_args[@]}"} ${flags[@]+"${flags[@]}"} \
        "{{justfile_directory()}}" "$out"

# Additive: agents you wrote yourself under <target> are preserved — never an
# rm -rf of a shared directory. No-op with a hint when @tintinweb/pi-subagents is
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
    target="{{target}}"
    if [ "${target#\~}" != "$target" ]; then
        target="$HOME${target#\~}"
    fi
    agent_home="${PI_CODING_AGENT_DIR:-$HOME/.pi/agent}"
    if ! grep -q 'pi-subagents' "$agent_home/settings.json" 2>/dev/null \
        && [ ! -d "$agent_home/npm/node_modules/@tintinweb/pi-subagents" ]; then
        echo "SKIP: @tintinweb/pi-subagents is not installed — pi ignores $target without it"
        echo "      install it with: pi install npm:@tintinweb/pi-subagents"
        exit 0
    fi
    tmp="$(mktemp -d)"
    trap 'rm -rf "$tmp"' EXIT
    map_args=()
    if [ -n {{quote(model_map)}} ]; then map_args=(--model-map={{quote(model_map)}}); fi
    flags=(); for p in {{plugins}}; do flags+=(--plugin "$p"); done
    python3 "{{justfile_directory()}}/scripts/export-pi-agents.py" \
        --model={{quote(model)}} ${map_args[@]+"${map_args[@]}"} ${flags[@]+"${flags[@]}"} \
        "{{justfile_directory()}}" "$tmp" >/dev/null
    shopt -s nullglob
    exported=("$tmp"/agents/*.md)
    if [ "${#exported[@]}" -eq 0 ]; then
        echo "no subagents in {{ if plugins == "" { "the marketplace" } else { plugins } }} — nothing installed in $target"
        exit 0
    fi
    mkdir -p "$target"
    cp "${exported[@]}" "$target/"
    echo "installed ${#exported[@]} subagent file(s) in $target"
    echo "(project scope .pi/agents/ overrides this; add one with: just install-pi-agents .pi/agents)"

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
    case "$out" in /*) ;; *) out="{{justfile_directory()}}/$out" ;; esac
    flags=(); for p in {{plugins}}; do flags+=(--plugin "$p"); done
    python3 "{{justfile_directory()}}/scripts/generate-pi-hook-extension.py" \
        "{{justfile_directory()}}" "$out" ${flags[@]+"${flags[@]}"}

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
    target="{{target}}"
    if [ "${target#\~}" != "$target" ]; then
        target="$HOME${target#\~}"
    fi
    dest="$target/plugin-hooks"
    if [ -e "$dest" ] && ! grep -q 'Generated by scripts/generate-pi-hook-extension.py' "$dest/index.ts" 2>/dev/null; then
        echo "REFUSED: $dest exists and was not installed by this recipe — move it aside first"
        exit 1
    fi
    tmp="$(mktemp -d)"
    trap 'rm -rf "$tmp"' EXIT
    flags=(); for p in {{plugins}}; do flags+=(--plugin "$p"); done
    python3 "{{justfile_directory()}}/scripts/generate-pi-hook-extension.py" \
        "{{justfile_directory()}}" "$tmp" ${flags[@]+"${flags[@]}"} >/dev/null
    if [ ! -d "$tmp/extensions/plugin-hooks" ]; then
        echo "no safety hooks in {{plugins}} — nothing installed in $target"
        [ -e "$dest" ] && echo "(the existing $dest is unchanged; remove it to drop its hooks)"
        exit 0
    fi
    mkdir -p "$target"
    rm -rf "$dest"
    cp -R "$tmp/extensions/plugin-hooks" "$dest"
    echo "installed $(find "$dest/hook-scripts" -name '*.sh' -not -path '*/lib/*' | wc -l | tr -d ' ') safety hook script(s) in $dest"
    echo "(pi loads it on the next session; remove $dest to undo)"

# Registers the ADR-0022 skill-discovery adapter (prereq-checked first), then
# prints the local-provider models.json block + run next steps. Skill discovery
# is the adapter's job — the tier installer it replaced was removed in #2093.
# `install-pi-agents` self-skips (with a hint) when @tintinweb/pi-subagents is
# absent, so wiring it in needs no conditional here; the adapter is prereq-checked
# first.
# Plugin names limit all three surfaces: the adapter indexes only their skills
# ("plugins" in PI_SKILL_DISCOVERY, default ~/.pi/agent/skill-discovery.json),
# and only their subagents and safety hooks are installed. With no names the
# "plugins" key is removed, so re-running unscoped is really unscoped.
# Wire pi up end to end: register the adapter, project the subagents, install the safety hooks, print next steps
[group: "pi"]
setup-pi *plugins: (_require-plugins plugins) pi-adapter-check pi-adapter-register (install-pi-agents pi_agents_dir "preserve" "" plugins) (install-pi-hooks pi_extensions_dir plugins)
    ./scripts/set-adapter-plugins.sh pi "{{pi_skill_discovery}}" {{plugins}}
    @echo ""
    @echo "Next steps:"
    @echo "  1. Install the server:  uv tool install mlx-lm"
    @echo "  2. Serve the model:     just serve-pi-model"
    @echo "     (or: mlx_lm.server --model {{pi_model}} --port {{pi_port}})"
    @echo "  3. Add a local provider to ~/.pi/agent/models.json:"
    @echo '     {"providers":{"mlx-local":{"baseUrl":"http://localhost:{{pi_port}}/v1","api":"openai-completions","apiKey":"mlx","compat":{"supportsDeveloperRole":false,"supportsReasoningEffort":false},"models":[{"id":"{{pi_model}}","name":"{{pi_model}} (local)","contextWindow":128000,"maxTokens":32000,"cost":{"input":0,"output":0,"cacheRead":0,"cacheWrite":0}}]}}}'
    @echo "     (full block + rationale: docs/pi-export.md)"
    @echo "  4. Run pi:              cd <project> && pi --model mlx-local/{{pi_model}}"
    @echo "     (the adapter is registered, so no -e flag is needed)"
    @echo "  5. Undo the wiring:     just pi-adapter-unregister"
    @echo "     (subagents: just install-pi-agents — needs @tintinweb/pi-subagents)"
    @echo "     (safety hooks: delete {{pi_extensions_dir}}/plugin-hooks)"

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
    case "$out" in /*) ;; *) out="{{justfile_directory()}}/$out" ;; esac
    ./scripts/export-antigravity.sh "$out"

# Install exported subagents into Antigravity agents dir (target: AGY_CONFIG, default ~/.gemini/config); optional plugin names limit it
[group: "antigravity"]
install-antigravity-agents *plugins:
    #!/usr/bin/env bash
    set -euo pipefail
    flags=(); for p in {{plugins}}; do flags+=(--plugin "$p"); done
    ./scripts/install-antigravity.sh "{{agy_config}}" --agents-only ${flags[@]+"${flags[@]}"}

# Install safety hooks + CLAUDE_* variable rewriter (target: AGY_CONFIG, default ~/.gemini/config); optional plugin names limit it
[group: "antigravity"]
install-antigravity-hooks *plugins:
    #!/usr/bin/env bash
    set -euo pipefail
    flags=(); for p in {{plugins}}; do flags+=(--plugin "$p"); done
    ./scripts/install-antigravity.sh "{{agy_config}}" --hooks-only ${flags[@]+"${flags[@]}"}

# Register marketplace skills in-place via skills.json (zero copying, zero drift); optional plugin names limit it
[group: "antigravity"]
configure-antigravity *plugins:
    #!/usr/bin/env bash
    set -euo pipefail
    flags=(); for p in {{plugins}}; do flags+=(--plugin "$p"); done
    ./scripts/configure-antigravity.sh "{{agy_config}}" ${flags[@]+"${flags[@]}"}

# Unregister marketplace skills from skills.json; optional plugin names limit it
[group: "antigravity"]
unconfigure-antigravity *plugins:
    #!/usr/bin/env bash
    set -euo pipefail
    flags=(); for p in {{plugins}}; do flags+=(--plugin "$p"); done
    ./scripts/configure-antigravity.sh "{{agy_config}}" --remove ${flags[@]+"${flags[@]}"}

# Verify Antigravity CLI prerequisites and configuration (deterministic, no model call, zero cost)
[group: "antigravity"]
agy-check target=agy_config:
    ./scripts/check-antigravity.sh "{{target}}"

# End-to-end setup: register skills, install subagents + safety hooks; optional plugin names limit all three
[group: "antigravity"]
setup-antigravity *plugins: (configure-antigravity plugins)
    #!/usr/bin/env bash
    set -euo pipefail
    flags=(); for p in {{plugins}}; do flags+=(--plugin "$p"); done
    ./scripts/install-antigravity.sh "{{agy_config}}" ${flags[@]+"${flags[@]}"}
    echo ""
    echo "Antigravity CLI setup complete!"
    echo "Next steps:"
    echo "  1. Verify setup:   just agy-check"
    echo "  2. Run the CLI:    agy"
    echo "  3. Undo setup:     just unconfigure-antigravity {{plugins}}"

