# Keeping pi, agy and OpenCode up to date

`just harness-sync` compares this marketplace's setup in every installed harness
with the current checkout, fixes what is missing or outdated, and reports each
surface. `just harness-check` runs the same checks and changes nothing.

```bash
just harness-sync                # every installed harness
just harness-sync pi agy         # only these
just harness-sync --offline      # skip CLI and package versions
just harness-check               # report only
```

| Mark | Plain value | Meaning |
|---|---|---|
| `✓` | `OK` | matches this checkout |
| `↻` | `FIXED` | was wrong; fixed, and a second probe passed |
| `!` | `WARN` | works, but outdated or degraded (a newer CLI, no ollama) |
| `✗` | `ERROR` | missing or outdated content, or a fix that did not take |
| `·` `–` | `INFO` `SKIP` | context, or a harness that is not installed |

It exits 1 when any `✗` remains. The per-harness recipes `pi-adapter-check`,
`agy-check` and `oc-adapter-check` run one part of the same checks.

## What it compares

Subagents and safety hooks are generated from the checkout into a temporary
directory and compared file by file with the installed copies, so an install that
exists but predates the current plugins is reported.

| Surface | pi | agy | OpenCode |
|---|---|---|---|
| CLI version | `mise upgrade`, when mise provides it | `agy update` | `mise upgrade`, when mise provides it |
| Skills | adapter in `settings.json` | every plugin in `skills.json`, no dead paths | adapter and `permission.skill: deny` in `opencode.json` |
| Subagents | file contents | file contents | file contents |
| Safety hooks | `plugin-hooks` extension | registration, hook list, scripts | hook plugins and scripts |
| Packages | pi-subagents, an MCP client, and newer versions of unpinned packages | | |

`agy update` has no dry run, so `harness-check` only prints agy's version.

The checkout itself is reported when it is behind `origin/main` or on another
branch, but not changed.

## What it keeps

- **Plugin scope.** It reads the names a scoped setup recorded: `plugins` in
  `skill-discovery.json` (pi), the adapter's `plugins` option (OpenCode), and
  `plugins=` in `.claude-plugins-antigravity-receipt` (agy). An agy receipt from
  before scopes were recorded reads as every plugin; run
  `just setup-antigravity <plugin>...` on a fresh config to record one.
- **pi agent models.** An installed agent whose `model:` is not a Claude tier, or
  that has no `model:` line, keeps that choice. A new agent takes the model most
  installed agents of its tier use.
- **Version pins**, in mise and in pi's `packages`.
- **Everything this repo did not write**: other agents, hooks, extensions, skills
  paths and settings keys. A config that does not parse is reported and left as
  it is.

It refuses to write from a linked worktree, whose content may be unmerged and
whose path disappears when the branch lands.
