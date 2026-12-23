# Errors Track — Fallback When ast-grep Is Unavailable

1. Run the same scan through npm, which needs no install:

   ```bash
   npx --yes --package @ast-grep/cli ast-grep scan -c ${CLAUDE_SKILL_DIR}/rules/sgconfig.yml --json=compact <path>
   ```

2. If that is not possible, search for the patterns in the
   `REFERENCE-{js,python,go,rust}.md` tables with `grep`, read each hit in
   context, and say in the report that the scan was textual.

On Linux `sg` is often the set-group command from shadow-utils, not ast-grep.
Check `sg --version` before using that name.

Prefer the repo's own `errcheck`/`staticcheck` (Go) or `cargo clippy` (Rust) when
configured — the rule project surfaces what those linters would catch, it does
not replace them.
