# Changelog

## [2.0.1](https://github.com/laurigates/claude-plugins/compare/prose-plugin-v2.0.0...prose-plugin-v2.0.1) (2026-12-31)


### Bug Fixes

* **prose-plugin:** run only the house rules for --kind ticket ([#4289](https://github.com/laurigates/claude-plugins/issues/4289)) ([bd22f4f](https://github.com/laurigates/claude-plugins/commit/bd22f4f257c474423441aeb4b19ee852bd38d6f4))

## [2.0.0](https://github.com/laurigates/claude-plugins/compare/prose-plugin-v1.8.0...prose-plugin-v2.0.0) (2026-12-31)


### ⚠ BREAKING CHANGES

* **prose-plugin:** prose-plugin:prose-synthesize is gone. Ask for a plan in plain words.

### Features

* **prose-plugin:** remove the prose-synthesize skill ([d4c69b2](https://github.com/laurigates/claude-plugins/commit/d4c69b21bf3111f43720330c86b280c430992119))

## [1.8.0](https://github.com/laurigates/claude-plugins/compare/prose-plugin-v1.7.2...prose-plugin-v1.8.0) (2026-12-24)


### Features

* **prose-plugin:** check drafts for 25 more AI-writing tells ([0c05a72](https://github.com/laurigates/claude-plugins/commit/0c05a7288afce69f286ab88ea4cb467b8e127a93)), refs [#3823](https://github.com/laurigates/claude-plugins/issues/3823)


### Bug Fixes

* **prose-plugin:** fetch the style packages again when their version changes ([b417c59](https://github.com/laurigates/claude-plugins/commit/b417c59cafa28136b0f6256aca43b5aa7dfacce2)), refs [#3823](https://github.com/laurigates/claude-plugins/issues/3823)
* **prose-plugin:** stop an old vale on PATH from forcing a download every run ([0b5ae17](https://github.com/laurigates/claude-plugins/commit/0b5ae173bf730c78a39235ea1f7f6a1f9c638812)), refs [#3823](https://github.com/laurigates/claude-plugins/issues/3823)

## [1.7.2](https://github.com/laurigates/claude-plugins/compare/prose-plugin-v1.7.1...prose-plugin-v1.7.2) (2026-12-23)


### Bug Fixes

* **prose-plugin:** skip capitalization hits on label-led list items ([#4167](https://github.com/laurigates/claude-plugins/issues/4167)) ([2eafcc9](https://github.com/laurigates/claude-plugins/commit/2eafcc9ee5b5c21577e31293a729e4fd07a77349))

## [1.7.1](https://github.com/laurigates/claude-plugins/compare/prose-plugin-v1.7.0...prose-plugin-v1.7.1) (2026-12-23)


### Bug Fixes

* **prose-plugin:** correct the plugin content against current docs ([8e9a28a](https://github.com/laurigates/claude-plugins/commit/8e9a28ae935675d49acd01bac6ffee91aa404e2f))

## [1.7.0](https://github.com/laurigates/claude-plugins/compare/prose-plugin-v1.6.0...prose-plugin-v1.7.0) (2026-12-23)


### Features

* **prose-check:** add --kind letter for prose written to a person ([#4161](https://github.com/laurigates/claude-plugins/issues/4161)) ([accdb2b](https://github.com/laurigates/claude-plugins/commit/accdb2b88e3a31482f0eb8c40cdc82f1cdde6f0c))

## [1.6.0](https://github.com/laurigates/claude-plugins/compare/prose-plugin-v1.5.0...prose-plugin-v1.6.0) (2026-12-16)


### Features

* **prose-plugin:** install vale and harper-cli when prose-check finds them missing ([075ad01](https://github.com/laurigates/claude-plugins/commit/075ad0152277d2ab7c6bc51a0bac56cc1c58f5f2))

## [1.5.0](https://github.com/laurigates/claude-plugins/compare/prose-plugin-v1.4.5...prose-plugin-v1.5.0) (2026-11-25)


### Features

* **prose-plugin:** add --kind email to prose-check ([#3810](https://github.com/laurigates/claude-plugins/issues/3810)) ([d622299](https://github.com/laurigates/claude-plugins/commit/d6222997ae1db4d4ca00831cabc0ec22e1a5943a)), closes [#3740](https://github.com/laurigates/claude-plugins/issues/3740)

## [1.4.5](https://github.com/laurigates/claude-plugins/compare/prose-plugin-v1.4.4...prose-plugin-v1.4.5) (2026-11-20)


### Documentation

* **comfyui-plugin:** replace maintainer-layout paths in comfy-metadata, banner scripts and prose-check ([#3719](https://github.com/laurigates/claude-plugins/issues/3719)) ([944e1da](https://github.com/laurigates/claude-plugins/commit/944e1da7e67d548d235d422ef380be44de78fc50)), closes [#3709](https://github.com/laurigates/claude-plugins/issues/3709)

## [1.4.4](https://github.com/laurigates/claude-plugins/compare/prose-plugin-v1.4.3...prose-plugin-v1.4.4) (2026-11-17)


### Bug Fixes

* **skills:** stop test-loop pattern eval and anchor bundled script paths ([#3708](https://github.com/laurigates/claude-plugins/issues/3708)) ([0658c31](https://github.com/laurigates/claude-plugins/commit/0658c313953478603550b4464f71310221b93ddc))

## [1.4.3](https://github.com/laurigates/claude-plugins/compare/prose-plugin-v1.4.2...prose-plugin-v1.4.3) (2026-11-16)


### Bug Fixes

* **repo:** narrow the bare Bash grant in 221 skills and lint full-shell grants ([#3670](https://github.com/laurigates/claude-plugins/issues/3670)) ([bc95ec9](https://github.com/laurigates/claude-plugins/commit/bc95ec96842b386f5c0ce2ff3e105fd5189c97b1))

## [1.4.2](https://github.com/laurigates/claude-plugins/compare/prose-plugin-v1.4.1...prose-plugin-v1.4.2) (2026-10-07)


### Bug Fixes

* **skills:** resolve slash commands and read references/ sidecars in content guards ([#2945](https://github.com/laurigates/claude-plugins/issues/2945)) ([3057350](https://github.com/laurigates/claude-plugins/commit/305735016549ce5c66f5b4b9803c61bfec46ec75))

## [1.4.1](https://github.com/laurigates/claude-plugins/compare/prose-plugin-v1.4.0...prose-plugin-v1.4.1) (2026-10-07)


### Bug Fixes

* **skills:** point at anchors, not directions — ratchet + reference-file guard ([#2941](https://github.com/laurigates/claude-plugins/issues/2941)) ([47b65fa](https://github.com/laurigates/claude-plugins/commit/47b65faf0fd141ca5dff9cf435717196e385b115))

## [1.4.0](https://github.com/laurigates/claude-plugins/compare/prose-plugin-v1.3.4...prose-plugin-v1.4.0) (2026-08-27)


### Features

* **prose:** add prose-check, a self-evaluation gate against the house rubric ([#2520](https://github.com/laurigates/claude-plugins/issues/2520)) ([a5fbbf0](https://github.com/laurigates/claude-plugins/commit/a5fbbf0a881f009c3a7b5fa68183545123388419))

## [1.3.4](https://github.com/laurigates/claude-plugins/compare/prose-plugin-v1.3.3...prose-plugin-v1.3.4) (2026-05-14)


### Code Refactoring

* **prose-plugin:** tighten skill descriptions for listing budget ([504d590](https://github.com/laurigates/claude-plugins/commit/504d590fedb05764402e86319d61717009454872))

## [1.3.3](https://github.com/laurigates/claude-plugins/compare/prose-plugin-v1.3.2...prose-plugin-v1.3.3) (2026-05-09)


### Documentation

* trim oversized SKILL.md descriptions across 41 plugins ([#1265](https://github.com/laurigates/claude-plugins/issues/1265)) ([e13d9f4](https://github.com/laurigates/claude-plugins/commit/e13d9f46a010559082c6d5eb61b0cb891843bf97))

## [1.3.2](https://github.com/laurigates/claude-plugins/compare/prose-plugin-v1.3.1...prose-plugin-v1.3.2) (2026-05-06)


### Bug Fixes

* **plugins:** quote args/argument-hint values to fix skill autocomplete ([#1254](https://github.com/laurigates/claude-plugins/issues/1254)) ([1874cff](https://github.com/laurigates/claude-plugins/commit/1874cfff8b724819bea6d9604b654cadf10b8038))

## [1.3.1](https://github.com/laurigates/claude-plugins/compare/prose-plugin-v1.3.0...prose-plugin-v1.3.1) (2026-04-08)


### Bug Fixes

* **blueprint-plugin:** remove model field from skills and fix invocation syntax ([#1007](https://github.com/laurigates/claude-plugins/issues/1007)) ([42e1e5b](https://github.com/laurigates/claude-plugins/commit/42e1e5b6c73d43e5de4b27cdee16e316de44d4c0))

## [1.3.0](https://github.com/laurigates/claude-plugins/compare/prose-plugin-v1.2.0...prose-plugin-v1.3.0) (2026-02-18)


### Features

* introduce three-tier model palette (opus/sonnet/haiku) ([#709](https://github.com/laurigates/claude-plugins/issues/709)) ([2c1e9cc](https://github.com/laurigates/claude-plugins/commit/2c1e9ccff5d48c2b426beac5b3b38cd4576c79a0))

## [1.2.0](https://github.com/laurigates/claude-plugins/compare/prose-plugin-v1.1.0...prose-plugin-v1.2.0) (2026-02-16)


### Features

* **prose-plugin:** add prose-synthesize skill for structuring unstructured thinking ([141e2b4](https://github.com/laurigates/claude-plugins/commit/141e2b48c1da8d5e5d9b3473bd0ad4c1ab27db5e))

## [1.1.0](https://github.com/laurigates/claude-plugins/compare/prose-plugin-v1.0.0...prose-plugin-v1.1.0) (2026-02-14)


### Features

* add prose-distill skill for text condensation ([#607](https://github.com/laurigates/claude-plugins/issues/607)) ([59c8391](https://github.com/laurigates/claude-plugins/commit/59c8391094d94d263d7c3cd07a057ce7c9d6a78d))

## 1.0.0 (TBD)

### Features

* add prose plugin with distill skill
