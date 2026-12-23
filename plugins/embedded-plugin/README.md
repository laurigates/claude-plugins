# Embedded Plugin

Workflows for embedded and firmware development: code cross-compiled for a
target other than the machine running Claude Code (ESP32/Xtensa, ARM
Cortex-M, RISC-V, AVR). The plugin starts with one skill and is the home for
further firmware and cross-compile skills.

Related skills elsewhere:

- `bios-plugin` and `reverse-engineering-plugin` cover reading, patching and
  reverse-engineering existing firmware images rather than building new code.
- `code-quality-plugin:code-lint` covers linting host code, where the language
  server and the compiler agree.

## Skills

| Skill | Description |
|-------|-------------|
| `embedded-toolchain-verification` | Verify C/C++ changes to target code with the project's cross-toolchain (a per-file `-fsyntax-only` run from `compile_commands.json`, then the build-only full build) instead of trusting host clangd diagnostics; optional clangd setup (`--query-driver`, flag removal, vendor clangd); ESP-IDF on Xtensa as the worked example |

## Installation

```bash
claude plugin install embedded-plugin@laurigates-claude-plugins
```

## License

MIT
