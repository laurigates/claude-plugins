# Changelog

## [1.3.5](https://github.com/laurigates/claude-plugins/compare/codebase-attributes-plugin-v1.3.4...codebase-attributes-plugin-v1.3.5) (2026-12-23)


### Bug Fixes

* **codebase-attributes-plugin:** correct the plugin content against current docs ([aa2205a](https://github.com/laurigates/claude-plugins/commit/aa2205afb1dfd474b1a3b85f24e88995ddfa23d6))

## [1.3.4](https://github.com/laurigates/claude-plugins/compare/codebase-attributes-plugin-v1.3.3...codebase-attributes-plugin-v1.3.4) (2026-10-10)


### Performance

* **skills:** allow Haiku 5.5 within measured limits and run mechanical skills on it ([#3019](https://github.com/laurigates/claude-plugins/issues/3019)) ([21a20f2](https://github.com/laurigates/claude-plugins/commit/21a20f2c8157bdc22ed9ed2d9fb608c9d9136230))

## [1.3.3](https://github.com/laurigates/claude-plugins/compare/codebase-attributes-plugin-v1.3.2...codebase-attributes-plugin-v1.3.3) (2026-10-10)


### Bug Fixes

* **scripts:** read captured output from here-strings so grep -q cannot SIGPIPE a pipefail test ([#2992](https://github.com/laurigates/claude-plugins/issues/2992)) ([2e2865c](https://github.com/laurigates/claude-plugins/commit/2e2865c782f1b712c064b06ef8d871f2b1a1caa6))

## [1.3.2](https://github.com/laurigates/claude-plugins/compare/codebase-attributes-plugin-v1.3.1...codebase-attributes-plugin-v1.3.2) (2026-09-28)


### Bug Fixes

* **plugins:** quote CLAUDE_PLUGIN_ROOT in hook commands; apply 2.1.279-2.1.283 changelog review ([#2854](https://github.com/laurigates/claude-plugins/issues/2854)) ([3e15bf9](https://github.com/laurigates/claude-plugins/commit/3e15bf961986c0f475785fbac9b777d4f6ec4995))

## [1.3.1](https://github.com/laurigates/claude-plugins/compare/codebase-attributes-plugin-v1.3.0...codebase-attributes-plugin-v1.3.1) (2026-06-20)


### Bug Fixes

* **hooks-plugin:** guard test/hook mktemp -d sandboxes against shared-checkout git leak ([#1719](https://github.com/laurigates/claude-plugins/issues/1719)) ([448b212](https://github.com/laurigates/claude-plugins/commit/448b2127a7240136dffd721ad1309c2375cc0814))

## [1.3.0](https://github.com/laurigates/claude-plugins/compare/codebase-attributes-plugin-v1.2.2...codebase-attributes-plugin-v1.3.0) (2026-06-13)


### Features

* **codebase-attributes-plugin:** add SessionStart routing cue from health severity ([#1619](https://github.com/laurigates/claude-plugins/issues/1619)) ([c6bdcf6](https://github.com/laurigates/claude-plugins/commit/c6bdcf63eccadeed419ad810bb381fa3b641ef6a))

## [1.2.2](https://github.com/laurigates/claude-plugins/compare/codebase-attributes-plugin-v1.2.1...codebase-attributes-plugin-v1.2.2) (2026-05-14)


### Code Refactoring

* **codebase-attributes-plugin:** further tighten description under 180 chars ([3f5b497](https://github.com/laurigates/claude-plugins/commit/3f5b49748171de01f407f6d8d84645281f3771dd))
* **codebase-attributes-plugin:** tighten skill descriptions for listing budget ([118d267](https://github.com/laurigates/claude-plugins/commit/118d2674c0bc486e718919049c137ea181122ff9))

## [1.2.1](https://github.com/laurigates/claude-plugins/compare/codebase-attributes-plugin-v1.2.0...codebase-attributes-plugin-v1.2.1) (2026-05-09)


### Documentation

* trim oversized SKILL.md descriptions across 41 plugins ([#1265](https://github.com/laurigates/claude-plugins/issues/1265)) ([e13d9f4](https://github.com/laurigates/claude-plugins/commit/e13d9f46a010559082c6d5eb61b0cb891843bf97))

## [1.2.0](https://github.com/laurigates/claude-plugins/compare/codebase-attributes-plugin-v1.1.2...codebase-attributes-plugin-v1.2.0) (2026-04-19)


### Features

* make skills discoverable by Claude's auto-invocation ([#1090](https://github.com/laurigates/claude-plugins/issues/1090)) ([cded1da](https://github.com/laurigates/claude-plugins/commit/cded1da1ebaf350cba1285b58ecadbbaa0eb01f6))

## [1.1.2](https://github.com/laurigates/claude-plugins/compare/codebase-attributes-plugin-v1.1.1...codebase-attributes-plugin-v1.1.2) (2026-04-15)


### Documentation

* **plugins:** add flow diagrams for router and pipeline plugins ([#1034](https://github.com/laurigates/claude-plugins/issues/1034)) ([a5e0e08](https://github.com/laurigates/claude-plugins/commit/a5e0e087495f0e835c3ad7e5dcf5bf7f4e61ad02))

## [1.1.1](https://github.com/laurigates/claude-plugins/compare/codebase-attributes-plugin-v1.1.0...codebase-attributes-plugin-v1.1.1) (2026-04-08)


### Bug Fixes

* **blueprint-plugin:** remove model field from skills and fix invocation syntax ([#1007](https://github.com/laurigates/claude-plugins/issues/1007)) ([42e1e5b](https://github.com/laurigates/claude-plugins/commit/42e1e5b6c73d43e5de4b27cdee16e316de44d4c0))

## [1.1.0](https://github.com/laurigates/claude-plugins/compare/codebase-attributes-plugin-v1.0.0...codebase-attributes-plugin-v1.1.0) (2026-03-15)


### Features

* structured codebase attributes with severity-based agent routing ([#946](https://github.com/laurigates/claude-plugins/issues/946)) ([87f03c3](https://github.com/laurigates/claude-plugins/commit/87f03c324c774ba3b4ab8189b0d51fd33cc5e651))
