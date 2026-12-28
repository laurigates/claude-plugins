# Software Design Plugin

A design-time check to run before taking on a heavy dependency.

## Skills

| Skill | Use when... |
|-------|-------------|
| [`design-diy-vs-dependency`](skills/design-diy-vs-dependency/SKILL.md) | About to depend on a heavy single-purpose tool — GUI wrapper, bundled runtime, unaudited or non-cross-platform binary |

It takes an optional `[tool-or-dependency]`; with no argument it evaluates the
dependencies the current change adds. To audit the dependencies a project
already has, use `code-quality-plugin:code-dep-audit`.

## Installation

```bash
claude plugin marketplace add laurigates/claude-plugins
claude plugin install software-design-plugin@laurigates-claude-plugins
```

## License

MIT License - See LICENSE file for details.
