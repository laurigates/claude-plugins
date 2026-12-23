---
description: Validate Home Assistant YAML for syntax errors, undefined secrets, and duplicate keys. Use when validating HA config, diagnosing YAML errors, or running hass check_config.
args: "[path]"
allowed-tools: Bash(uv run --script ${CLAUDE_SKILL_DIR}/scripts/ha-yaml-check.py *), Bash(docker exec *), Bash(ha core check *), Read, Grep, Glob
argument-hint: "Optional path to config directory (defaults to current directory)"
created: 2025-02-01
modified: 2026-12-23
reviewed: 2026-12-23
name: ha-validate
---

# /ha:validate

Validate Home Assistant configuration files for YAML syntax errors and common issues.

## When to Use This Skill

| Use this skill when... | Use ha-configuration instead when... |
|---|---|
| Checking YAML syntax in configuration.yaml or automations.yaml | Editing configuration.yaml to add or change integrations |
| Detecting undefined `!secret` references against secrets.yaml | Adding new entries to secrets.yaml |
| Finding duplicate keys in scripts.yaml or scenes.yaml | Reorganizing configuration into packages |
| Running `hass --script check_config` via Docker or HA OS | Authoring template sensors and recorder/logger config |

## Context

- YAML files: !`find . -maxdepth 3 -name "*.yaml" -not -path "*/.git/*"`

## Parameters

`$ARGUMENTS` is the config directory. Use `.` when it is empty.

## Execution

### Step 1: Check the files

```bash
uv run --script ${CLAUDE_SKILL_DIR}/scripts/ha-yaml-check.py <config-dir>
```

Without `uv`, run it with `python3` where PyYAML is installed. It reads every
YAML file below the directory, knows Home Assistant's tags (`!secret`,
`!include`, `!include_dir_*`, `!input`, `!env_var`), and reports:

| Line | Meaning |
|------|---------|
| `ERROR <file>:<line>: <problem>` | Syntax error; the rest of that file is unchecked |
| `ERROR ... secret '<name>' is not defined` | No `secrets.yaml` in the file's folder or a parent has the name |
| `WARN ... duplicate key` | Home Assistant logs a warning and keeps the last value |

### Step 2: Run Home Assistant's own check, if one is available

Step 1 knows nothing about integrations. Only Home Assistant can tell whether
the options are valid.

| Installation | Command |
|--------------|---------|
| Container | `docker exec homeassistant python -m homeassistant --script check_config --config /config` |
| Home Assistant OS | `ha core check` |

Use the container's real name. Both check the installed configuration, not a
copy elsewhere, and exit non-zero on an error. Add `--fail-on-warnings` to the
container form to fail on warnings too. If neither is available, say in the
report that only the YAML was checked.

## Post-Validation

Report validation results:
- List the errors, then the warnings, with file and line numbers
- Say which checks ran and which did not
- Suggest fixes for common issues

## Common Fixes

| Issue | Fix |
|-------|-----|
| `secret '<name>' is not defined` | Add the entry to `secrets.yaml` |
| `found undefined alias` | Define the `&anchor` before the `*alias`, or quote a value that starts with `*` |
| `could not determine a constructor for the tag '!secret'` | Not a fault in the file: a plain YAML loader does not know Home Assistant's tags. Use the script from Step 1 |
| `duplicate key` | Remove or rename duplicate key |
| `expected <block end>` | Fix indentation alignment |
| `mapping values are not allowed` | Quote a value that contains `: `, or fix the indentation |
