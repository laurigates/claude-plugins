# Changelog

## [1.9.0](https://github.com/laurigates/claude-plugins/compare/terraform-plugin-v1.8.4...terraform-plugin-v1.9.0) (2026-12-31)


### Features

* **terraform-plugin:** append the version marker to block messages ([2b7067b](https://github.com/laurigates/claude-plugins/commit/2b7067be0410124ae9b5abec2ef23a183b803883)), refs [#3532](https://github.com/laurigates/claude-plugins/issues/3532)

## [1.8.4](https://github.com/laurigates/claude-plugins/compare/terraform-plugin-v1.8.3...terraform-plugin-v1.8.4) (2026-12-24)


### Bug Fixes

* **blueprint-plugin,code-quality-plugin:** show edit cues as advice and clear the [#3992](https://github.com/laurigates/claude-plugins/issues/3992) follow-ups ([#4221](https://github.com/laurigates/claude-plugins/issues/4221)) ([3d84cb3](https://github.com/laurigates/claude-plugins/commit/3d84cb3815ee085f4310f56cc8e8911c644967a7))

## [1.8.3](https://github.com/laurigates/claude-plugins/compare/terraform-plugin-v1.8.2...terraform-plugin-v1.8.3) (2026-12-23)


### Bug Fixes

* **hooks-plugin:** stop blocking chained git add and commit ([c97b817](https://github.com/laurigates/claude-plugins/commit/c97b817ea73469c8531297550cfaa93a69b43f6c)), closes [#4072](https://github.com/laurigates/claude-plugins/issues/4072)

## [1.8.2](https://github.com/laurigates/claude-plugins/compare/terraform-plugin-v1.8.1...terraform-plugin-v1.8.2) (2026-12-23)


### Bug Fixes

* **terraform-plugin:** correct the plugin content against current docs ([86c02eb](https://github.com/laurigates/claude-plugins/commit/86c02eb5d7dd6989c823831f31a49509a2503214))

## [1.8.1](https://github.com/laurigates/claude-plugins/compare/terraform-plugin-v1.8.0...terraform-plugin-v1.8.1) (2026-12-05)


### Bug Fixes

* issue convergence round 2 (changelog reviews, verifier rollups, blueprint, configure, grants) ([#3983](https://github.com/laurigates/claude-plugins/issues/3983)) ([b4eb15b](https://github.com/laurigates/claude-plugins/commit/b4eb15b425ce1b60fdef1a1c941eef38789b06e5))

## [1.8.0](https://github.com/laurigates/claude-plugins/compare/terraform-plugin-v1.7.14...terraform-plugin-v1.8.0) (2026-11-29)


### Features

* **terraform-plugin:** guard tofu/terraform pipes into early-closing readers ([b4e0619](https://github.com/laurigates/claude-plugins/commit/b4e0619b685dd79a156ebe430bf0dc137b4fd8cf)), closes [#3849](https://github.com/laurigates/claude-plugins/issues/3849)

## [1.7.14](https://github.com/laurigates/claude-plugins/compare/terraform-plugin-v1.7.13...terraform-plugin-v1.7.14) (2026-11-26)


### Documentation

* inject workstation secrets per command instead of exporting them ([#3862](https://github.com/laurigates/claude-plugins/issues/3862)) ([30f6b89](https://github.com/laurigates/claude-plugins/commit/30f6b89ebef673a90b0316d0429d6279c5296834))

## [1.7.13](https://github.com/laurigates/claude-plugins/compare/terraform-plugin-v1.7.12...terraform-plugin-v1.7.13) (2026-11-17)


### Bug Fixes

* **terraform-plugin:** skip the apply-guard test when ast-grep is absent ([#3707](https://github.com/laurigates/claude-plugins/issues/3707)) ([48db1bb](https://github.com/laurigates/claude-plugins/commit/48db1bbb33bc93d46a1101f417e308ecfe5fe9a8)), closes [#3660](https://github.com/laurigates/claude-plugins/issues/3660)

## [1.7.12](https://github.com/laurigates/claude-plugins/compare/terraform-plugin-v1.7.11...terraform-plugin-v1.7.12) (2026-11-16)


### Bug Fixes

* **repo:** narrow the bare Bash grant in 221 skills and lint full-shell grants ([#3670](https://github.com/laurigates/claude-plugins/issues/3670)) ([bc95ec9](https://github.com/laurigates/claude-plugins/commit/bc95ec96842b386f5c0ce2ff3e105fd5189c97b1))

## [1.7.11](https://github.com/laurigates/claude-plugins/compare/terraform-plugin-v1.7.10...terraform-plugin-v1.7.11) (2026-10-22)


### Bug Fixes

* **agents:** deliver the report before maxTurns cuts an agent off ([#3158](https://github.com/laurigates/claude-plugins/issues/3158)) ([8dfa0a7](https://github.com/laurigates/claude-plugins/commit/8dfa0a7528bc08825bd4367984e884259cac49d6)), closes [#3152](https://github.com/laurigates/claude-plugins/issues/3152)

## [1.7.10](https://github.com/laurigates/claude-plugins/compare/terraform-plugin-v1.7.9...terraform-plugin-v1.7.10) (2026-10-12)


### Bug Fixes

* **skills:** fix nine defects from the Haiku 5.5 re-evaluation ([#3057](https://github.com/laurigates/claude-plugins/issues/3057)) ([05ccdc1](https://github.com/laurigates/claude-plugins/commit/05ccdc1f98a55607a1c4ee334310b9283ae65b8a)), closes [#3018](https://github.com/laurigates/claude-plugins/issues/3018)

## [1.7.9](https://github.com/laurigates/claude-plugins/compare/terraform-plugin-v1.7.8...terraform-plugin-v1.7.9) (2026-09-28)


### Bug Fixes

* **plugins:** quote CLAUDE_PLUGIN_ROOT in hook commands; apply 2.1.279-2.1.283 changelog review ([#2854](https://github.com/laurigates/claude-plugins/issues/2854)) ([3e15bf9](https://github.com/laurigates/claude-plugins/commit/3e15bf961986c0f475785fbac9b777d4f6ec4995))

## [1.7.8](https://github.com/laurigates/claude-plugins/compare/terraform-plugin-v1.7.7...terraform-plugin-v1.7.8) (2026-09-04)


### Bug Fixes

* **terraform-plugin:** decide apply command position with ast-grep ([#2590](https://github.com/laurigates/claude-plugins/issues/2590)) ([6efa442](https://github.com/laurigates/claude-plugins/commit/6efa4420b9aa0553281d96da61156b2ab1f6961a))

## [1.7.7](https://github.com/laurigates/claude-plugins/compare/terraform-plugin-v1.7.6...terraform-plugin-v1.7.7) (2026-09-03)


### Bug Fixes

* **ci:** restore four scheduled-audit signals that were reporting nothing, or nonsense ([#2576](https://github.com/laurigates/claude-plugins/issues/2576)) ([de4337c](https://github.com/laurigates/claude-plugins/commit/de4337c7776ba7531cbe923fe016df78ef9b7e8c))

## [1.7.6](https://github.com/laurigates/claude-plugins/compare/terraform-plugin-v1.7.5...terraform-plugin-v1.7.6) (2026-06-18)


### Bug Fixes

* **hooks-plugin:** stop bash-antipatterns blocking git chains quoted in gh bodies ([#1693](https://github.com/laurigates/claude-plugins/issues/1693)) ([96ed6b0](https://github.com/laurigates/claude-plugins/commit/96ed6b0d440e63cda0be47b8ca8e0880b3381590))


### Code Refactoring

* enforce always-Opus for all plugin agents ([#1691](https://github.com/laurigates/claude-plugins/issues/1691)) ([529397d](https://github.com/laurigates/claude-plugins/commit/529397da8aa6207b86ed96c083b55a1cdfacc641))

## [1.7.5](https://github.com/laurigates/claude-plugins/compare/terraform-plugin-v1.7.4...terraform-plugin-v1.7.5) (2026-05-14)


### Code Refactoring

* **terraform-plugin:** tighten skill descriptions for listing budget ([806f8e7](https://github.com/laurigates/claude-plugins/commit/806f8e7de8784964e9863d3d2e6f356d22037e6c))

## [1.7.4](https://github.com/laurigates/claude-plugins/compare/terraform-plugin-v1.7.3...terraform-plugin-v1.7.4) (2026-05-09)


### Documentation

* trim oversized SKILL.md descriptions across 41 plugins ([#1265](https://github.com/laurigates/claude-plugins/issues/1265)) ([e13d9f4](https://github.com/laurigates/claude-plugins/commit/e13d9f46a010559082c6d5eb61b0cb891843bf97))

## [1.7.3](https://github.com/laurigates/claude-plugins/compare/terraform-plugin-v1.7.2...terraform-plugin-v1.7.3) (2026-05-07)


### Bug Fixes

* **agents:** bake tool-selection rules into agent definitions ([#1262](https://github.com/laurigates/claude-plugins/issues/1262)) ([a9b128a](https://github.com/laurigates/claude-plugins/commit/a9b128af9238f2c20cc3c4efb92ec86c06a39752))

## [1.7.2](https://github.com/laurigates/claude-plugins/compare/terraform-plugin-v1.7.1...terraform-plugin-v1.7.2) (2026-04-25)


### Documentation

* **terraform-plugin:** standardise When to Use tables ([#1161](https://github.com/laurigates/claude-plugins/issues/1161)) ([606c0de](https://github.com/laurigates/claude-plugins/commit/606c0de5e6112af7574269141a3b14a66ac5d6fe)), closes [#1156](https://github.com/laurigates/claude-plugins/issues/1156)

## [1.7.1](https://github.com/laurigates/claude-plugins/compare/terraform-plugin-v1.7.0...terraform-plugin-v1.7.1) (2026-04-08)


### Bug Fixes

* **blueprint-plugin:** remove model field from skills and fix invocation syntax ([#1007](https://github.com/laurigates/claude-plugins/issues/1007)) ([42e1e5b](https://github.com/laurigates/claude-plugins/commit/42e1e5b6c73d43e5de4b27cdee16e316de44d4c0))

## [1.7.0](https://github.com/laurigates/claude-plugins/compare/terraform-plugin-v1.6.0...terraform-plugin-v1.7.0) (2026-03-09)


### Features

* **rules:** update rules for Claude Code 2.1.63-2.1.71 changes ([#917](https://github.com/laurigates/claude-plugins/issues/917)) ([20341e8](https://github.com/laurigates/claude-plugins/commit/20341e871fe7e91eb79d51aa02ad7bc9003a93e1))

## [1.6.0](https://github.com/laurigates/claude-plugins/compare/terraform-plugin-v1.5.0...terraform-plugin-v1.6.0) (2026-03-05)


### Features

* standardize shell script conventions and add linting ([#892](https://github.com/laurigates/claude-plugins/issues/892)) ([0eba700](https://github.com/laurigates/claude-plugins/commit/0eba7009728418bdef6355bd91fc9ee50c6982a8))

## [1.5.0](https://github.com/laurigates/claude-plugins/compare/terraform-plugin-v1.4.0...terraform-plugin-v1.5.0) (2026-02-27)


### Features

* add safety hooks for Terraform, Kubernetes, Git, and Blueprint plugins ([#835](https://github.com/laurigates/claude-plugins/issues/835)) ([d4d86a0](https://github.com/laurigates/claude-plugins/commit/d4d86a03b96d99642f341effb8f3999df5246c8b))
* **blueprint-plugin:** add PreCompact hook for derivation workflow context ([d4d86a0](https://github.com/laurigates/claude-plugins/commit/d4d86a03b96d99642f341effb8f3999df5246c8b))
* **kubernetes-plugin:** add kubectl dry-run injection hook ([d4d86a0](https://github.com/laurigates/claude-plugins/commit/d4d86a03b96d99642f341effb8f3999df5246c8b))
* **terraform-plugin:** add terraform apply gate hook ([d4d86a0](https://github.com/laurigates/claude-plugins/commit/d4d86a03b96d99642f341effb8f3999df5246c8b))

## [1.4.0](https://github.com/laurigates/claude-plugins/compare/terraform-plugin-v1.3.0...terraform-plugin-v1.4.0) (2026-02-27)


### Features

* add metadata fields to skill definitions across all plugins ([#828](https://github.com/laurigates/claude-plugins/issues/828)) ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))
* add skill invocation control via user-invocable and disable-model-invocation frontmatter ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))

## [1.3.0](https://github.com/laurigates/claude-plugins/compare/terraform-plugin-v1.2.3...terraform-plugin-v1.3.0) (2026-02-18)


### Features

* introduce three-tier model palette (opus/sonnet/haiku) ([#709](https://github.com/laurigates/claude-plugins/issues/709)) ([2c1e9cc](https://github.com/laurigates/claude-plugins/commit/2c1e9ccff5d48c2b426beac5b3b38cd4576c79a0))

## [1.2.3](https://github.com/laurigates/claude-plugins/compare/terraform-plugin-v1.2.2...terraform-plugin-v1.2.3) (2026-02-08)


### Bug Fixes

* update skill review dates to trigger release sync ([#489](https://github.com/laurigates/claude-plugins/issues/489)) ([ca20d06](https://github.com/laurigates/claude-plugins/commit/ca20d0667baaa31dfa805c7dc775a1828c515223))

## [1.2.2](https://github.com/laurigates/claude-plugins/compare/terraform-plugin-v1.2.1...terraform-plugin-v1.2.2) (2026-02-03)


### Bug Fixes

* **agent-patterns-plugin:** block git writes for parallel agents to prevent conflicts ([#299](https://github.com/laurigates/claude-plugins/issues/299)) ([a2c2ce0](https://github.com/laurigates/claude-plugins/commit/a2c2ce07d67ead9b30470b398777be355672281b))

## [1.2.2](https://github.com/laurigates/claude-plugins/compare/terraform-plugin-v1.2.1...terraform-plugin-v1.2.2) (2026-02-02)


### Bug Fixes

* **agent-patterns-plugin:** block git writes for parallel agents to prevent conflicts ([#299](https://github.com/laurigates/claude-plugins/issues/299)) ([a2c2ce0](https://github.com/laurigates/claude-plugins/commit/a2c2ce07d67ead9b30470b398777be355672281b))

## [1.2.1](https://github.com/laurigates/claude-plugins/compare/terraform-plugin-v1.2.0...terraform-plugin-v1.2.1) (2026-01-26)


### Bug Fixes

* rename marketplace from 'lgates-claude-plugins' to 'laurigates-plugins' ([#195](https://github.com/laurigates/claude-plugins/issues/195)) ([4310935](https://github.com/laurigates/claude-plugins/commit/43109350d121f9c0749af86461daef9849eea133))

## [1.2.1](https://github.com/laurigates/claude-plugins/compare/terraform-plugin-v1.2.0...terraform-plugin-v1.2.1) (2026-01-25)


### Bug Fixes

* rename marketplace from 'lgates-claude-plugins' to 'laurigates-plugins' ([#195](https://github.com/laurigates/claude-plugins/issues/195)) ([4310935](https://github.com/laurigates/claude-plugins/commit/43109350d121f9c0749af86461daef9849eea133))

## [1.2.1](https://github.com/laurigates/claude-plugins/compare/terraform-plugin-v1.2.0...terraform-plugin-v1.2.1) (2026-01-25)


### Bug Fixes

* rename marketplace from 'lgates-claude-plugins' to 'laurigates-plugins' ([#195](https://github.com/laurigates/claude-plugins/issues/195)) ([4310935](https://github.com/laurigates/claude-plugins/commit/43109350d121f9c0749af86461daef9849eea133))

## [1.2.0](https://github.com/laurigates/claude-plugins/compare/terraform-plugin-v1.1.0...terraform-plugin-v1.2.0) (2026-01-24)


### Features

* add model specification to all skills and commands ([#131](https://github.com/laurigates/claude-plugins/issues/131)) ([81f2961](https://github.com/laurigates/claude-plugins/commit/81f296155b50864b8b1687b9eb18a9c2cbb08791))

## [1.2.0](https://github.com/laurigates/claude-plugins/compare/terraform-plugin-v1.1.0...terraform-plugin-v1.2.0) (2026-01-23)


### Features

* add model specification to all skills and commands ([#131](https://github.com/laurigates/claude-plugins/issues/131)) ([81f2961](https://github.com/laurigates/claude-plugins/commit/81f296155b50864b8b1687b9eb18a9c2cbb08791))

## [1.2.0](https://github.com/laurigates/claude-plugins/compare/terraform-plugin-v1.1.0...terraform-plugin-v1.2.0) (2026-01-23)


### Features

* add model specification to all skills and commands ([#131](https://github.com/laurigates/claude-plugins/issues/131)) ([81f2961](https://github.com/laurigates/claude-plugins/commit/81f296155b50864b8b1687b9eb18a9c2cbb08791))

## [1.1.0](https://github.com/laurigates/claude-plugins/compare/terraform-plugin-v1.0.0...terraform-plugin-v1.1.0) (2026-01-20)


### Features

* **terraform-plugin:** add -chdir flag and agentic optimizations ([#115](https://github.com/laurigates/claude-plugins/issues/115)) ([ed5e25a](https://github.com/laurigates/claude-plugins/commit/ed5e25a14055bc080d56ab1ff99ea528a0e5ea2e))
