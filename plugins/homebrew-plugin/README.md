# Homebrew Plugin

Workflows for distributing software through Homebrew: creating and maintaining
a tap, writing formulae, publishing formula updates from a release workflow,
and checking whether a project would be accepted into homebrew-core.

The skills are language-neutral. The worked examples lean on Rust CLIs
released with cargo-dist, since that pairing is the common route into a
personal tap. Related skills elsewhere:

- `rust-plugin:cargo-dist` builds the release archives and generates the
  formula these skills publish.
- `configure-plugin:configure-release-please` sets up the release PRs and tags
  that trigger the release workflow.
- `configure-plugin:configure-completions` covers shipping shell completions
  through a formula.

## Skills

| Skill | Description |
|-------|-------------|
| `homebrew-tap` | Create and maintain a `homebrew-<name>` tap: `Formula/` layout, README with tap-trust install steps (`brew install owner/tap/formula`, `brew trust`), CI with `brew audit --strict` and `brew test-bot` |
| `homebrew-formula-authoring` | Binary formulas (per-arch `url` + `sha256`, dist's `BINARY_ALIASES`), source formulas (`cargo install *std_cargo_args`, CMake with pinned `resource` blocks), `depends_on` including runtime tools dist omits, a meaningful `test do`, `livecheck` |
| `homebrew-publish-from-ci` | Push formulae to the tap from a dist custom publish job with an `actions/create-github-app-token` token: credential checks before the first release, ruleset bypass for the App, bot commit identity, the `app-id` / `client-id` lint split |
| `homebrew-core-eligibility` | Check a project against homebrew-core's acceptance rules (notability and the self-submission bar, stable tagged releases, open-source licence, source build, dependencies in core) and say when a tap or cask is the right home |

None of the skills assumes an owner, tap name, GitHub App or way of
provisioning secrets: they read these from the project or ask.

## Installation

```bash
claude plugin install homebrew-plugin@laurigates-claude-plugins
```

## License

MIT
