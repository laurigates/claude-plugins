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
| `!` | `WARN` | works, but outdated or degraded (a newer CLI, no ollama), or switched off by you |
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
| Packages | pi-subagents, an MCP client, and newer versions of unpinned npm packages | | |

`agy update` has no dry run, so `harness-check` only prints agy's version.

OpenCode 1.18.29 and later and 2.x are set up the same way: one adapter entry and
one set of hook plugins serve both. An older OpenCode is an error, and nothing is
written for it. An adapter entry that names `adapters/opencode/index.ts`, which
OpenCode 2 skips, is replaced by one that names the directory; its options stay.

The checkout itself is reported when it is behind `origin/main` or on another
branch, but not changed.

## What it keeps

- **Files this repo did not install.** Sync records what it writes in
  `.claude-plugins-files.json` beside each harness's files. An agent that has one
  of our names but is neither recorded nor recognisable by its title or
  description is yours: it is named in the row and left alone. A file from before
  the record existed is copied to `claude-plugins-backup/` before it is replaced.
  A recorded file that this repo no longer ships is removed, unless you edited it.
- **Plugin scope.** It reads the names a scoped setup recorded: `plugins` in
  `skill-discovery.json` (pi), the adapter's `plugins` option (OpenCode), and
  `skills_scope=`, `agents_scope=` and `hooks_scope=` in
  `.claude-plugins-antigravity-receipt` (agy, `scripts/lib/agy-scope.sh`). A
  malformed scope is an error and installs nothing. An agy setup from before
  scopes were recorded is read off `skills.json`: fewer than half of the plugins
  registered is a chosen subset, more is an old full setup.
- **What you switched off**: a `-path` entry or `-builtin:mcp` in pi's
  `extensions` (also as `pi config` writes it), `enabled: false` on agy's `claude-safety-hooks`, and your own
  `permission.skill` rules in OpenCode.
- **pi agent models.** An installed agent whose `model:` is not a Claude tier, or
  that has no `model:` line, keeps that choice. A new agent takes the model most
  installed agents of its tier use.
- **Version pins**, in mise and in pi's `packages`.
- **Configs it cannot rewrite safely.** One that does not parse, or an
  `opencode.json(c)` with comments, is reported and left as it is.

- **Skills paths that are not ours.** Only a path inside this checkout, or a
  missing one of a plugin this repo ships, is removed from agy's `skills.json`,
  and the row names it.

`just unconfigure-antigravity` removes the skills only. Installed subagents and
safety hooks stay in use, so sync keeps them current.

`setup-pi`, `setup-antigravity` and `setup-opencode` record the scope and then run
this sync, so they follow the same rules. `install-pi-agents`,
`install-antigravity-agents` and `install-opencode` use the same record: they
leave your own agent of the same name alone and say so. They remove nothing.

It refuses to write from a linked worktree, whose content may be unmerged and
whose path disappears when the branch lands.
