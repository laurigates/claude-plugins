---
name: agy-headless
description: Drive Antigravity CLI (agy) from Claude Code — headless prompts with JSON results, or a tmux-hosted TUI. Use when delegating a task to agy or reading an open agy session.
allowed-tools: Bash(bash ${CLAUDE_SKILL_DIR}/scripts/agy.sh *), Bash(agy models), Read
created: 2026-11-29
modified: 2026-12-23
reviewed: 2026-12-23
---

# agy-headless

Run Google Antigravity CLI (`agy`) as a delegate from a Claude Code session and
read its result as data. Every call goes through
`${CLAUDE_SKILL_DIR}/scripts/agy.sh`, which pins the output format, maps agy's
JSON to `KEY=VALUE` lines, refuses to write into a conversation another `agy`
process has open, and can host an interactive agy in tmux for live use.

## When to Use This Skill

| Use this skill when... | Use instead when... |
|---|---|
| Handing a bounded task to agy and reading back its answer | Asking several models for a design opinion: `agent-patterns-plugin:multi-model-delegation` |
| Checking which agy conversation is live and what it last ran | Making this marketplace's skills available inside agy: its own export recipe, not this skill |

## Execution

### Step 1: Check the environment

```bash
bash "${CLAUDE_SKILL_DIR}/scripts/agy.sh" status
```

`AGY_VERSION=` empty or `STATUS=ERROR` means agy or jq is not on PATH; stop and
report. Each `LIVE=<id> pid=<pid> cmd=<cmd>` line is a conversation an
interactive `agy` holds open.

### Step 2: Run one headless turn

```bash
bash "${CLAUDE_SKILL_DIR}/scripts/agy.sh" run --dir <workdir> --timeout 600s -- "<prompt>"
```

Options: `--model <id>` (ids from `agy models`), `--resume <conversation-id>`,
`--schema '<json-schema>'` for structured output, `--out <file>` to keep the
raw JSON, `--yolo` for `--dangerously-skip-permissions` (since agy 1.5.2,
commands on the system denylist stay blocked under it).

The Bash tool stops a command after 2 minutes by default and 10 at most, so set
its `timeout` above `--timeout`, or use `run_in_background: true` for a turn of
10 minutes or more. The same goes for `tmux-send`.

Read the result:

| Line | Meaning |
|---|---|
| `STATUS=SUCCESS`, exit 0 | The text after `---` is agy's answer |
| `STATUS=ERROR`, exit 1 | `REASON=` holds agy's first error line; `RAW=` the full JSON |
| `STATUS=REFUSED`, exit 2 | The wrapper declined (live conversation, bad usage); nothing ran |

Keep `CONVERSATION_ID=` to continue the same thread with `--resume`.

### Step 3: Look at an open session without touching it

```bash
bash "${CLAUDE_SKILL_DIR}/scripts/agy.sh" peek <conversation-id> 10
```

Prints the last N tool calls (`CommandLine`, `toolSummary`) the conversation
made, read from its SQLite store with `sqlite3 -readonly`. The store holds
protobuf blobs and has no published schema, so treat this as a best-effort view
of agy 1.5.x, not an API.

### Step 4: Talk to an interactive agy through tmux

When the user wants to watch the conversation live, run agy in tmux and type
into it:

```bash
bash "${CLAUDE_SKILL_DIR}/scripts/agy.sh" tmux-start <session> --dir <workdir> -- --model <id>
bash "${CLAUDE_SKILL_DIR}/scripts/agy.sh" tmux-send <session> --timeout 600 -- "<one-line prompt>"
bash "${CLAUDE_SKILL_DIR}/scripts/agy.sh" tmux-read <session> 40
```

The user can watch with `tmux attach -t <session>`. `tmux-send` types only
when the TUI's footer reads `? for shortcuts` (idle), checks that the text
appeared on screen before pressing Enter, waits for the footer to return to
idle, and prints the lines between the echoed prompt and the input box. It
refuses (exit 2, nothing typed) on a busy turn (`esc to cancel`), a trust
prompt, a banner, or any screen it does not recognise. `tmux-start` stops at
a folder-trust prompt and leaves answering it to the user.

## Constraints

- **Never resume a conversation another agy has open.** agy accepts
  `agy -p --conversation <id>` while a TUI holds that conversation, but the TUI
  does not reload it: its next turn is written over the same step rows, and the
  headless turn is lost (agy 1.5.20, verified on a scratch conversation). Neither
  SIGWINCH nor a resize reloads it; they only repaint. SIGHUP exits agy. The
  wrapper refuses such a resume. To reach an open conversation, use the tmux
  route if it runs in tmux, or have the user close that agy first.
- **Validate every identifier before using it.** An empty PID or conversation
  id silently widens a lookup: `lsof -p ""` lists every process. The wrapper
  refuses empty or non-UUID ids.
- **Never use `-c`/`--continue` headless.** It picks the most recent
  conversation, which is usually the one the user has open.
- **Tool approval follows the user's agy settings.** With
  `"toolPermission": "proceed-in-sandbox"`, unlisted shell commands run in the
  terminal sandbox without a prompt even in print mode. Headless runs start in
  Auto mode where available. Point `--dir` at a scratch or worktree directory
  when the task should not touch the current checkout.
- **Resumed turns are slow.** A fresh turn took 2–7 s; resuming the same short
  conversation took 64–89 s on 1.5.20. Set `--timeout` accordingly.

## Running in a cloud container

Possible with token auth, untested here:

- `GEMINI_API_KEY` is a supported sign-in (agy's changelog lists API-key fixes
  for `-p`, plugins and models). Remote Control, `--remote-agent` and quota
  commands are unavailable with an API key.
- `AGY_ADC_AUTH` with Application Default Credentials
  (`GOOGLE_APPLICATION_CREDENTIALS` pointing at a service-account key) is the
  Google Cloud route, billed to the project.
- The binary references Linux amd64/arm64 builds; confirm the install path for
  the container image before relying on it. The sandbox needs user namespaces
  on Linux.

## Agentic Optimizations

| Context | Command |
|---|---|
| Is agy usable, what is live | `agy.sh status` |
| One-shot answer | `agy.sh run --dir <d> -- "<prompt>"` |
| Structured answer | `agy.sh run --schema '<json-schema>' -- "<prompt>"` |
| Continue a thread | `agy.sh run --resume <id> -- "<prompt>"` |
| What an open session last ran | `agy.sh peek <id> 10` |
| Live, watchable session | `agy.sh tmux-start <s> --dir <d>`, then `agy.sh tmux-send <s> -- "<prompt>"` |
| Models | `agy models` |
