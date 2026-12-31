---
description: "Bun debugger via --inspect. Use when the user wants to debug a TS/JS file interactively, break at first line, wait for attach, or debug tests with --inspect-brk."
args: <file> [--brk] [--wait] [--port=<port>]
allowed-tools: Bash(bun --inspect-brk test *), Read
argument-hint: <script.ts> [--brk] [--wait] [--port=9229]
created: 2026-01-22
modified: 2026-12-23
reviewed: 2026-12-23
name: bun-debug
model: haiku
effort: low
---

# /bun:debug

Launch a script with Bun's debugger enabled for interactive debugging.

## When to Use This Skill

| Use this skill when... | Use typescript-debugging instead when... |
|---|---|
| Attaching an interactive debugger to a Bun script via `--inspect` | Diagnosing TypeScript compile errors or type mismatches |
| Breaking at the first line of a fast-exiting script (`--inspect-brk`) | Setting up VSCode launch configurations for non-Bun runtimes |
| Debugging Bun tests with `bun --inspect-brk test` | No skill needed when you just want to run tests, not step through them |
| Waiting for a debugger to attach before execution | No skill needed when reproducing a build-time error |

## Parameters

- `file` (required): Script file to debug
- `--brk`: Break at first line (for fast-exiting scripts)
- `--wait`: Wait for debugger to attach before running
- `--port=<port>`: Use specific port (default: 6499, or the next free one)

## Execution

`--inspect-brk` and `--inspect-wait` do not return until a debugger attaches.
Start them, and any long-running script, as a background command, then read the
URL from its output. A foreground call hangs until it times out.

**Standard debug (opens debug URL):**
```bash
bun --inspect $FILE
```

**Break at first line:**
```bash
bun --inspect-brk $FILE
```

**Wait for debugger attachment:**
```bash
bun --inspect-wait $FILE
```

**Custom port** (the value goes on whichever flag is used):
```bash
bun --inspect=$PORT $FILE
bun --inspect-brk=$PORT $FILE
```

**Debug tests:**
```bash
bun --inspect-brk test $PATTERN
```

## Output

The command prints the address to stderr. The last path segment is random for
each run, and the debugger does not connect without it:
```
--------------------- Bun Inspector ---------------------
Listening:
  ws://localhost:6499/e4c3cc05-2de5-4945-8d7a-f6399f74be08
Inspect in browser:
  https://debug.bun.sh/#localhost:6499/e4c3cc05-2de5-4945-8d7a-f6399f74be08
--------------------- Bun Inspector ---------------------
```

For an address that stays the same, choose the path:
`bun --inspect=localhost:6499/debug $FILE`.

## Post-launch

1. Report the full debug URL to the user, path included
2. Explain how to connect:
   - Open the printed `debug.bun.sh` URL in a browser
   - Or attach the VSCode Bun extension to the `ws://` URL
3. Remind about breakpoint controls (F8 continue, F10 step over, F11 step into)

## VSCode Integration

For VSCode debugging, suggest adding to `.vscode/launch.json`:

```json
{
  "type": "bun",
  "request": "launch",
  "name": "Debug",
  "program": "${file}",
  "stopOnEntry": true
}
```
