# Hook troubleshooting

## Debugging

| Error | Cause | Fix |
|-------|-------|-----|
| Hook cancelled | Timeout exceeded | Add `"timeout"` field or use background subshell pattern |
| Hook failed | Script error | Check exit code; add error handling |
| Command not found | Missing script | Verify script path and permissions |
| Permission denied | Script not executable | `chmod +x ~/.claude/script.sh` |
| Hook runs, output ignored | A field of another event, or invalid JSON | Compare with the event's section in the official reference; the debug log names validation failures |
| `${CLAUDE_PLUGIN_ROOT}` error | Used in a settings file | It exists only for hooks that a plugin declares; use `$CLAUDE_PROJECT_DIR` |

Use `/hooks` (read-only) to verify registration, `claude --debug` for a log in `~/.claude/debug/<session-id>.txt` (`--debug-file <path>` picks the file), and `echo '{"tool_input":{"command":"..."}}' | bash your-hook.sh` to test manually. Check `$?` for exit code.
