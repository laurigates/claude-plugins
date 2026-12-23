---
name: kitty-session-persistence
description: Snapshot and restore kitty terminal sessions on macOS. Use when surviving WindowServer hangs without losing tabs, configuring snapshots, or restoring after a force-reboot.
user-invocable: false
allowed-tools: Bash(kitty *), Bash(kitten *), Bash(launchctl *), Bash(uname *), Bash(plutil *), Bash(test *), Read, Write, Edit, Grep, Glob
created: 2026-05-03
modified: 2026-12-23
reviewed: 2026-12-23
---

# Kitty Session Persistence (macOS)

## When to Use This Skill

| Use this skill when... | Use something else when... |
|------------------------|----------------------------|
| Terminal sessions need to survive WindowServer hangs and force-reboots | The user's terminal is iTerm2 / Terminal.app / Ghostty / Wezterm — kitty-specific |
| Configuring kitty's `listen_on` socket and a snapshot LaunchAgent | Cross-platform terminal config — this is macOS LaunchAgents |
| Restoring a previous session after a crash | One-off "open these tabs" — `kitty @ launch` directly is enough |
| Auditing whether snapshot capture is still running | General system diagnostics — see `macos-plugin:macos-incident-postmortem` |
| Snapshotting kitty's layout | Reading another pane's output, or deciding which `kitty @` commands are safe to run — see `kitty-remote-control` |

## Platform Guard

This skill is **macOS-only**. All commands assume Darwin and `launchctl`-managed LaunchAgents. Refuse to act if `uname -s` is not `Darwin`.

```bash
test "$(uname -s)" = "Darwin" || { echo "kitty-session-persistence: not Darwin, refusing"; exit 1; }
```

## Core Expertise

Kitty exposes a remote control protocol via a Unix socket. With `listen_on` configured, `kitten @ ls` returns a JSON description of every OS window, tab, and window inside kitty — enough to reconstruct the layout from scratch.

The pattern this skill installs:

1. **Known socket** — `listen_on unix:/tmp/kitty-USER` in `kitty.conf`. Kitty appends its pid (`/tmp/kitty-USER-1234`), so scripts match `/tmp/kitty-USER-*`.
2. **Snapshot script** — writes each kitty's layout to `~/.local/state/kitty-sessions/` twice: a `.kitty-session` file to restore from (needs kitty 0.43+) and a `.json` file to inspect, with a `latest.json` symlink.
3. **LaunchAgent** — runs the snapshot script every 5 minutes (default) so the worst-case loss is one window of work.
4. **Restore command** — `kitty --session <snapshot>.kitty-session` reopens the tabs, splits and working directories.

### Architectural notes

- Kitty's remote control requires `allow_remote_control yes` in `kitty.conf` **or** `--allow-remote-control yes` at launch.
- The socket name the snapshot script globs must match the `listen_on` value plus the pid suffix. A mismatch looks the same as "kitty not running": no snapshot and no error.
- launchd does not have kitty on its `PATH`, so the script names the app-bundle binary in full.
- LaunchAgent `StandardOutPath` and `StandardErrorPath` are essential — failing snapshots are otherwise silent.
- Use `RunAtLoad: false` and rely on `StartInterval` so a kitty restart doesn't spawn a backlog of immediate snapshots.

## Setup

### 1. Configure kitty

Add to `~/.config/kitty/kitty.conf`:

```conf
allow_remote_control yes
listen_on unix:/tmp/kitty-USER
```

Replace `USER` with the actual username. Kitty appends `-<pid>` to the path unless it already contains `{kitty_pid}`, so each instance gets its own socket.

`listen_on` is read only at startup: quit and reopen kitty after editing. A config reload does not open the socket. Then check it:

```bash
ls /tmp/kitty-USER-*
```

### 2. Install the snapshot script

Create `~/.local/bin/kitty-snapshot` (mode 0755):

```bash
#!/usr/bin/env bash
set -uo pipefail

[ "$(uname -s)" = "Darwin" ] || exit 0

# launchd's PATH does not include kitty, so name the binary in full
KITTEN="/Applications/kitty.app/Contents/MacOS/kitten"
STATE_DIR="${HOME}/.local/state/kitty-sessions"
mkdir -p "$STATE_DIR" && chmod 700 "$STATE_DIR"   # the JSON holds every pane's environment
[ -x "$KITTEN" ] || { echo "no kitten at $KITTEN" >&2; exit 1; }

ts="$(date -u +%Y%m%dT%H%M%SZ)"
for sock in "/tmp/kitty-${USER}"-*; do
  [ -S "$sock" ] || continue   # no match: kitty is not running
  out="${STATE_DIR}/${ts}-${sock##*-}"
  # A socket left by a dead kitty fails here and is skipped
  if "$KITTEN" @ --to "unix:$sock" ls >"$out.json" 2>>"${STATE_DIR}/snapshot.err" &&
     "$KITTEN" @ --to "unix:$sock" ls --output-format=session >"$out.kitty-session"; then
    ln -sfn "$out.json" "${STATE_DIR}/latest.json"
  else
    rm -f "$out.json" "$out.kitty-session"
  fi
done

# Two files per 5-minute snapshot: 14 days = 8064
ls -1t "$STATE_DIR"/2*.* 2>/dev/null | tail -n +8065 | xargs rm -f
```

With no socket the script does nothing and exits 0: the LaunchAgent fires every 5 minutes whether or not kitty is running.

### 3. Install the LaunchAgent

Write `~/Library/LaunchAgents/com.<reverse-dns>.kitty-snapshot.plist`:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
  "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>com.example.kitty-snapshot</string>
  <key>ProgramArguments</key>
  <array>
    <string>/Users/USER/.local/bin/kitty-snapshot</string>
  </array>
  <key>StartInterval</key>
  <integer>300</integer>
  <key>RunAtLoad</key>
  <false/>
  <key>StandardOutPath</key>
  <string>/Users/USER/.local/state/kitty-sessions/launchd.out</string>
  <key>StandardErrorPath</key>
  <string>/Users/USER/.local/state/kitty-sessions/launchd.err</string>
</dict>
</plist>
```

Replace `com.example` with a stable reverse-DNS prefix and `USER` with the literal username (LaunchAgents do not expand `$HOME`).

Validate, load, and verify:

```bash
plutil -lint ~/Library/LaunchAgents/com.example.kitty-snapshot.plist
launchctl bootstrap "gui/$(id -u)" ~/Library/LaunchAgents/com.example.kitty-snapshot.plist
launchctl print "gui/$(id -u)/com.example.kitty-snapshot" | grep -E 'state|last exit'
```

`bootstrap` replaces the deprecated `launchctl load`; on macOS 11+ prefer it.

### 4. Confirm capture is working

After ~5 minutes:

```bash
ls -lt ~/.local/state/kitty-sessions/*.json | head -3
```

There should be JSON files newer than the LaunchAgent install time. The newest file's content should match what kitty has open right now. If nothing appears, compare `ls /tmp/kitty-$USER-*` with the socket glob in the script, then read `snapshot.err` and `launchd.err`.

## Restore

Pick a snapshot from **before** the incident. Once kitty is open again, the LaunchAgent snapshots the new, empty layout within 5 minutes, so `latest.json` soon describes the wrong one. The names are UTC timestamps:

```bash
ls -1t ~/.local/state/kitty-sessions/*.kitty-session | head -20
```

Open it in a new kitty:

```bash
/Applications/kitty.app/Contents/MacOS/kitty --session ~/.local/state/kitty-sessions/<timestamp>-<pid>.kitty-session
```

Only panes launched with an explicit command run it again. A pane started as a shell gets a fresh shell in its directory, whatever was running in it; scrollback and shell state are not restored. Read the session file first (it is plain text) and delete `launch` lines for commands that must not run twice.

## Common Patterns

### Audit recent snapshots

```bash
ls -1t ~/.local/state/kitty-sessions/*.json | head -10
jq 'length, ([.[].tabs | length] | add)' ~/.local/state/kitty-sessions/latest.json
# → OS window count, tab count
```

### Confirm LaunchAgent is healthy

```bash
launchctl print "gui/$(id -u)/com.example.kitty-snapshot" | \
  grep -E 'state|last exit|on demand'
```

`state = running` (briefly, every 5 minutes) and `last exit code = 0` indicate health. Persistent non-zero exit means something is broken — check `launchd.err`.

### Disable / unload temporarily

```bash
launchctl bootout "gui/$(id -u)/com.example.kitty-snapshot"
```

`bootout` is the modern equivalent of `launchctl unload`.

### Snapshot interval tuning

| Interval | When to use |
|----------|-------------|
| 60s (`StartInterval=60`) | Heavy editing days — minimum loss-on-crash |
| 300s (default) | Balanced — typical workflow |
| 900s (15 min) | Stable, low-edit days — less noise in `ls -lt` |

Reload after editing the plist:

```bash
launchctl bootout "gui/$(id -u)/com.example.kitty-snapshot"
launchctl bootstrap "gui/$(id -u)" ~/Library/LaunchAgents/com.example.kitty-snapshot.plist
```

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Snapshot count last hour | `find ~/.local/state/kitty-sessions -name '*.json' -mmin -60 \| wc -l` |
| Most recent snapshot age | `stat -f '%Sm %N' ~/.local/state/kitty-sessions/latest.json` |
| Validate a plist | `plutil -lint ~/Library/LaunchAgents/com.example.kitty-snapshot.plist` |
| Last exit code | `launchctl print "gui/$(id -u)/com.example.kitty-snapshot" \| awk '/last exit code/{print $NF}'` |
| Live socket reachable | `for s in /tmp/kitty-$USER-*; do kitten @ --to "unix:$s" ls \| jq length; done` |

## Quick Reference

### LaunchAgent commands (macOS 11+)

| Operation | Command |
|-----------|---------|
| Load (modern) | `launchctl bootstrap "gui/$(id -u)" <plist>` |
| Unload (modern) | `launchctl bootout "gui/$(id -u)/<label>"` |
| Inspect | `launchctl print "gui/$(id -u)/<label>"` |
| Run now | `launchctl kickstart -k "gui/$(id -u)/<label>"` |
| List user agents | `launchctl list` |

### Kitty remote control

| Operation | Command |
|-----------|---------|
| List sessions | `kitten @ --to <socket> ls` |
| Layout as a session file | `kitten @ --to <socket> ls --output-format=session` |

### Snapshot file structure

```
~/.local/state/kitty-sessions/
├── 20260503T120000Z-1234.json
├── 20260503T120000Z-1234.kitty-session
├── ...
├── latest.json -> 20260503T143000Z-1234.json
├── snapshot.err
├── launchd.out
└── launchd.err
```

## Error Handling

| Symptom | Cause | Fix |
|---------|-------|-----|
| `kitten @ ls` fails with "remote control not allowed" | `allow_remote_control no` in `kitty.conf` | Set to `yes`, restart kitty |
| LaunchAgent loads but `last exit code = 78` | Script not executable | `chmod +x ~/.local/bin/kitty-snapshot` |
| LaunchAgent loads but never fires | `StartInterval` missing or zero | Set to a positive integer (seconds) |
| No snapshots, no errors | Kitty is not running, was not restarted after adding `listen_on`, or the socket glob does not match | `ls /tmp/kitty-$USER-*` and compare with `listen_on` |
| `bootstrap` fails with "already loaded" | Old `load` form still active | `launchctl bootout` first, then bootstrap |
| `unknown option --output-format` in `snapshot.err` | kitty older than 0.43 | Upgrade kitty |
