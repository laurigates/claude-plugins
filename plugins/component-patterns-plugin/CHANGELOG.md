# Changelog

## [1.5.6](https://github.com/laurigates/claude-plugins/compare/component-patterns-plugin-v1.5.5...component-patterns-plugin-v1.5.6) (2026-12-24)


### Bug Fixes

* **skills:** stop 34 skills failing to load, and report exec-capable grants ([#4225](https://github.com/laurigates/claude-plugins/issues/4225)) ([5533a8a](https://github.com/laurigates/claude-plugins/commit/5533a8a703338780a47ee6f5d2ff534d80d83823))

## [1.5.5](https://github.com/laurigates/claude-plugins/compare/component-patterns-plugin-v1.5.4...component-patterns-plugin-v1.5.5) (2026-12-23)


### Bug Fixes

* **component-patterns-plugin:** correct the plugin content against current docs ([e77d274](https://github.com/laurigates/claude-plugins/commit/e77d274e44a55aac565d089b87725bec7318e645))

## [1.5.4](https://github.com/laurigates/claude-plugins/compare/component-patterns-plugin-v1.5.3...component-patterns-plugin-v1.5.4) (2026-11-16)


### Bug Fixes

* **repo:** narrow the bare Bash grant in 221 skills and lint full-shell grants ([#3670](https://github.com/laurigates/claude-plugins/issues/3670)) ([bc95ec9](https://github.com/laurigates/claude-plugins/commit/bc95ec96842b386f5c0ce2ff3e105fd5189c97b1))

## [1.5.3](https://github.com/laurigates/claude-plugins/compare/component-patterns-plugin-v1.5.2...component-patterns-plugin-v1.5.3) (2026-11-06)


### Bug Fixes

* **skills:** unescape quotes in the remaining context find commands ([#3410](https://github.com/laurigates/claude-plugins/issues/3410)) ([ee44ac9](https://github.com/laurigates/claude-plugins/commit/ee44ac94e07a0ca87312918438df708b944f8378)), closes [#3207](https://github.com/laurigates/claude-plugins/issues/3207)

## [1.5.2](https://github.com/laurigates/claude-plugins/compare/component-patterns-plugin-v1.5.1...component-patterns-plugin-v1.5.2) (2026-11-04)


### Code Refactoring

* **component-patterns-plugin:** move version-badge-pattern detail to REFERENCE.md ([e573cb3](https://github.com/laurigates/claude-plugins/commit/e573cb3375e050adf2f87620ea48ae80e5c57dad))

## [1.5.1](https://github.com/laurigates/claude-plugins/compare/component-patterns-plugin-v1.5.0...component-patterns-plugin-v1.5.1) (2026-10-10)


### Documentation

* **skills:** point Context-block references at the Context anchor and lower the positional baseline ([#2973](https://github.com/laurigates/claude-plugins/issues/2973)) ([921b3be](https://github.com/laurigates/claude-plugins/commit/921b3be483a0e8f5cc709dc0369eb659b599bbeb))

## [1.5.0](https://github.com/laurigates/claude-plugins/compare/component-patterns-plugin-v1.4.3...component-patterns-plugin-v1.5.0) (2026-06-18)


### Features

* **scripts:** context-command execution harness + sweep 122 fragile Context commands ([#1690](https://github.com/laurigates/claude-plugins/issues/1690)) ([609342f](https://github.com/laurigates/claude-plugins/commit/609342f2c5b6b5f2ee555f83dbac1f5f3dd1f93d))

## [1.4.3](https://github.com/laurigates/claude-plugins/compare/component-patterns-plugin-v1.4.2...component-patterns-plugin-v1.4.3) (2026-05-14)


### Code Refactoring

* **component-patterns-plugin:** further tighten descriptions under 180 chars ([8e4be29](https://github.com/laurigates/claude-plugins/commit/8e4be298d1b4b16043a4cff6039060477d070945))
* **component-patterns-plugin:** tighten skill descriptions (continuation) ([62428c8](https://github.com/laurigates/claude-plugins/commit/62428c83274a7cc95e306ea282cd42b727b4a1e3))
* **component-patterns-plugin:** tighten skill descriptions for listing budget ([e3310e1](https://github.com/laurigates/claude-plugins/commit/e3310e16f0871ac32a3ba955b0c5d1cd098a8aea))

## [1.4.2](https://github.com/laurigates/claude-plugins/compare/component-patterns-plugin-v1.4.1...component-patterns-plugin-v1.4.2) (2026-05-09)


### Documentation

* trim oversized SKILL.md descriptions across 41 plugins ([#1265](https://github.com/laurigates/claude-plugins/issues/1265)) ([e13d9f4](https://github.com/laurigates/claude-plugins/commit/e13d9f46a010559082c6d5eb61b0cb891843bf97))

## [1.4.1](https://github.com/laurigates/claude-plugins/compare/component-patterns-plugin-v1.4.0...component-patterns-plugin-v1.4.1) (2026-04-25)


### Documentation

* **component-patterns-plugin:** standardise When to Use tables ([#1177](https://github.com/laurigates/claude-plugins/issues/1177)) ([acff37d](https://github.com/laurigates/claude-plugins/commit/acff37de5964fd8cd4e6f0ed3ae0a6d92507cc6d)), closes [#1156](https://github.com/laurigates/claude-plugins/issues/1156)

## [1.4.0](https://github.com/laurigates/claude-plugins/compare/component-patterns-plugin-v1.3.1...component-patterns-plugin-v1.4.0) (2026-04-19)


### Features

* make skills discoverable by Claude's auto-invocation ([#1090](https://github.com/laurigates/claude-plugins/issues/1090)) ([cded1da](https://github.com/laurigates/claude-plugins/commit/cded1da1ebaf350cba1285b58ecadbbaa0eb01f6))

## [1.3.1](https://github.com/laurigates/claude-plugins/compare/component-patterns-plugin-v1.3.0...component-patterns-plugin-v1.3.1) (2026-04-08)


### Bug Fixes

* **blueprint-plugin:** remove model field from skills and fix invocation syntax ([#1007](https://github.com/laurigates/claude-plugins/issues/1007)) ([42e1e5b](https://github.com/laurigates/claude-plugins/commit/42e1e5b6c73d43e5de4b27cdee16e316de44d4c0))

## [1.3.0](https://github.com/laurigates/claude-plugins/compare/component-patterns-plugin-v1.2.2...component-patterns-plugin-v1.3.0) (2026-02-27)


### Features

* add metadata fields to skill definitions across all plugins ([#828](https://github.com/laurigates/claude-plugins/issues/828)) ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))
* add skill invocation control via user-invocable and disable-model-invocation frontmatter ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))

## [1.2.2](https://github.com/laurigates/claude-plugins/compare/component-patterns-plugin-v1.2.1...component-patterns-plugin-v1.2.2) (2026-02-25)


### Bug Fixes

* **skills:** add missing args field to 57 skills with argument-hint ([#812](https://github.com/laurigates/claude-plugins/issues/812)) ([f670423](https://github.com/laurigates/claude-plugins/commit/f670423777d3d0e4edf52a1594ad82efaa13793e)), closes [#805](https://github.com/laurigates/claude-plugins/issues/805)

## [1.2.1](https://github.com/laurigates/claude-plugins/compare/component-patterns-plugin-v1.2.0...component-patterns-plugin-v1.2.1) (2026-02-23)


### Bug Fixes

* remove 2&gt;/dev/null from context commands across all plugins ([#792](https://github.com/laurigates/claude-plugins/issues/792)) ([c72e67e](https://github.com/laurigates/claude-plugins/commit/c72e67ee37e809449f0e6282c48fac01363a59fd))

## [1.2.0](https://github.com/laurigates/claude-plugins/compare/component-patterns-plugin-v1.1.3...component-patterns-plugin-v1.2.0) (2026-02-18)


### Features

* introduce three-tier model palette (opus/sonnet/haiku) ([#709](https://github.com/laurigates/claude-plugins/issues/709)) ([2c1e9cc](https://github.com/laurigates/claude-plugins/commit/2c1e9ccff5d48c2b426beac5b3b38cd4576c79a0))

## [1.1.3](https://github.com/laurigates/claude-plugins/compare/component-patterns-plugin-v1.1.2...component-patterns-plugin-v1.1.3) (2026-02-14)


### Code Refactoring

* extract detailed content to REFERENCE.md files ([#605](https://github.com/laurigates/claude-plugins/issues/605)) ([7efbd83](https://github.com/laurigates/claude-plugins/commit/7efbd83b9a2b1ef67be702206396ba6d8102684d))

## [1.1.2](https://github.com/laurigates/claude-plugins/compare/component-patterns-plugin-v1.1.1...component-patterns-plugin-v1.1.2) (2026-02-12)


### Bug Fixes

* standardize skill name fields to kebab-case across all plugins ([72c0f83](https://github.com/laurigates/claude-plugins/commit/72c0f837a1b07004850c5906a30d619a79098f69))

## [1.1.1](https://github.com/laurigates/claude-plugins/compare/component-patterns-plugin-v1.1.0...component-patterns-plugin-v1.1.1) (2026-02-08)


### Bug Fixes

* update skill review dates to trigger release sync ([#489](https://github.com/laurigates/claude-plugins/issues/489)) ([ca20d06](https://github.com/laurigates/claude-plugins/commit/ca20d0667baaa31dfa805c7dc775a1828c515223))

## [1.1.0](https://github.com/laurigates/claude-plugins/compare/component-patterns-plugin-v1.0.0...component-patterns-plugin-v1.1.0) (2026-02-03)


### Features

* **component-patterns-plugin:** add version badge component pattern ([3dd9aec](https://github.com/laurigates/claude-plugins/commit/3dd9aecce2e26ad9504b7a21d374d53d672f608c))
