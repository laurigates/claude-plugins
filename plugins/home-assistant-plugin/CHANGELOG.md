# Changelog

## [2.0.0](https://github.com/laurigates/claude-plugins/compare/home-assistant-plugin-v1.4.4...home-assistant-plugin-v2.0.0) (2026-12-31)


### ⚠ BREAKING CHANGES

* **home-assistant-plugin:** home-assistant-plugin:ha-automations is gone, without a replacement.

### Features

* **home-assistant-plugin:** remove the ha-automations skill ([e05010b](https://github.com/laurigates/claude-plugins/commit/e05010b634d604a914399cfeb4ec8e7b431efb1b))

## [1.4.4](https://github.com/laurigates/claude-plugins/compare/home-assistant-plugin-v1.4.3...home-assistant-plugin-v1.4.4) (2026-12-23)


### Bug Fixes

* **home-assistant-plugin:** correct the plugin content against current docs ([217c142](https://github.com/laurigates/claude-plugins/commit/217c1428ebfe5217d476c1d5bb612e0fe2be548d))

## [1.4.3](https://github.com/laurigates/claude-plugins/compare/home-assistant-plugin-v1.4.2...home-assistant-plugin-v1.4.3) (2026-12-22)


### Bug Fixes

* **home-assistant-plugin:** update YAML that Home Assistant no longer accepts ([a494ca7](https://github.com/laurigates/claude-plugins/commit/a494ca77d8c338b0b385793f5dea6abd28ffe4c8)), closes [#2738](https://github.com/laurigates/claude-plugins/issues/2738)

## [1.4.2](https://github.com/laurigates/claude-plugins/compare/home-assistant-plugin-v1.4.1...home-assistant-plugin-v1.4.2) (2026-12-05)


### Bug Fixes

* issue convergence round 2 (changelog reviews, verifier rollups, blueprint, configure, grants) ([#3983](https://github.com/laurigates/claude-plugins/issues/3983)) ([b4eb15b](https://github.com/laurigates/claude-plugins/commit/b4eb15b425ce1b60fdef1a1c941eef38789b06e5))

## [1.4.1](https://github.com/laurigates/claude-plugins/compare/home-assistant-plugin-v1.4.0...home-assistant-plugin-v1.4.1) (2026-10-12)


### Bug Fixes

* **skills:** fix nine defects from the Haiku 5.5 re-evaluation ([#3057](https://github.com/laurigates/claude-plugins/issues/3057)) ([05ccdc1](https://github.com/laurigates/claude-plugins/commit/05ccdc1f98a55607a1c4ee334310b9283ae65b8a)), closes [#3018](https://github.com/laurigates/claude-plugins/issues/3018)

## [1.4.0](https://github.com/laurigates/claude-plugins/compare/home-assistant-plugin-v1.3.3...home-assistant-plugin-v1.4.0) (2026-06-18)


### Features

* **scripts:** context-command execution harness + sweep 122 fragile Context commands ([#1690](https://github.com/laurigates/claude-plugins/issues/1690)) ([609342f](https://github.com/laurigates/claude-plugins/commit/609342f2c5b6b5f2ee555f83dbac1f5f3dd1f93d))

## [1.3.3](https://github.com/laurigates/claude-plugins/compare/home-assistant-plugin-v1.3.2...home-assistant-plugin-v1.3.3) (2026-05-14)


### Code Refactoring

* **home-assistant-plugin:** tighten skill descriptions for listing budget ([0777a75](https://github.com/laurigates/claude-plugins/commit/0777a75fca975a23b5b2203fa65b9c22015700b5))

## [1.3.2](https://github.com/laurigates/claude-plugins/compare/home-assistant-plugin-v1.3.1...home-assistant-plugin-v1.3.2) (2026-05-09)


### Documentation

* trim oversized SKILL.md descriptions across 41 plugins ([#1265](https://github.com/laurigates/claude-plugins/issues/1265)) ([e13d9f4](https://github.com/laurigates/claude-plugins/commit/e13d9f46a010559082c6d5eb61b0cb891843bf97))

## [1.3.1](https://github.com/laurigates/claude-plugins/compare/home-assistant-plugin-v1.3.0...home-assistant-plugin-v1.3.1) (2026-04-25)


### Documentation

* **home-assistant-plugin:** standardise When to Use tables ([#1176](https://github.com/laurigates/claude-plugins/issues/1176)) ([f300d84](https://github.com/laurigates/claude-plugins/commit/f300d841732780ff5d75b65f2b6e0852117493c4)), closes [#1156](https://github.com/laurigates/claude-plugins/issues/1156)

## [1.3.0](https://github.com/laurigates/claude-plugins/compare/home-assistant-plugin-v1.2.1...home-assistant-plugin-v1.3.0) (2026-04-19)


### Features

* make skills discoverable by Claude's auto-invocation ([#1090](https://github.com/laurigates/claude-plugins/issues/1090)) ([cded1da](https://github.com/laurigates/claude-plugins/commit/cded1da1ebaf350cba1285b58ecadbbaa0eb01f6))

## [1.2.1](https://github.com/laurigates/claude-plugins/compare/home-assistant-plugin-v1.2.0...home-assistant-plugin-v1.2.1) (2026-04-08)


### Bug Fixes

* **blueprint-plugin:** remove model field from skills and fix invocation syntax ([#1007](https://github.com/laurigates/claude-plugins/issues/1007)) ([42e1e5b](https://github.com/laurigates/claude-plugins/commit/42e1e5b6c73d43e5de4b27cdee16e316de44d4c0))

## [1.2.0](https://github.com/laurigates/claude-plugins/compare/home-assistant-plugin-v1.1.5...home-assistant-plugin-v1.2.0) (2026-02-27)


### Features

* add metadata fields to skill definitions across all plugins ([#828](https://github.com/laurigates/claude-plugins/issues/828)) ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))
* add skill invocation control via user-invocable and disable-model-invocation frontmatter ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))

## [1.1.5](https://github.com/laurigates/claude-plugins/compare/home-assistant-plugin-v1.1.4...home-assistant-plugin-v1.1.5) (2026-02-23)


### Bug Fixes

* remove 2&gt;/dev/null from context commands across all plugins ([#792](https://github.com/laurigates/claude-plugins/issues/792)) ([c72e67e](https://github.com/laurigates/claude-plugins/commit/c72e67ee37e809449f0e6282c48fac01363a59fd))

## [1.1.4](https://github.com/laurigates/claude-plugins/compare/home-assistant-plugin-v1.1.3...home-assistant-plugin-v1.1.4) (2026-02-14)


### Code Refactoring

* extract detailed content to REFERENCE.md files ([#605](https://github.com/laurigates/claude-plugins/issues/605)) ([7efbd83](https://github.com/laurigates/claude-plugins/commit/7efbd83b9a2b1ef67be702206396ba6d8102684d))

## [1.1.3](https://github.com/laurigates/claude-plugins/compare/home-assistant-plugin-v1.1.2...home-assistant-plugin-v1.1.3) (2026-02-08)


### Bug Fixes

* update skill review dates to trigger release sync ([#489](https://github.com/laurigates/claude-plugins/issues/489)) ([ca20d06](https://github.com/laurigates/claude-plugins/commit/ca20d0667baaa31dfa805c7dc775a1828c515223))

## [1.1.2](https://github.com/laurigates/claude-plugins/compare/home-assistant-plugin-v1.1.1...home-assistant-plugin-v1.1.2) (2026-02-03)


### Bug Fixes

* remove shell operators from context commands in multiple plugins ([#326](https://github.com/laurigates/claude-plugins/issues/326)) ([b028f73](https://github.com/laurigates/claude-plugins/commit/b028f7385f66f8f063a95874840c51e553694205))

## [1.1.1](https://github.com/laurigates/claude-plugins/compare/home-assistant-plugin-v1.1.0...home-assistant-plugin-v1.1.1) (2026-02-03)


### Bug Fixes

* remove shell operators from context commands across all plugins ([#316](https://github.com/laurigates/claude-plugins/issues/316)) ([ecabe72](https://github.com/laurigates/claude-plugins/commit/ecabe72ebd100af1219f97012832d8ba500965b5))

## [1.1.0](https://github.com/laurigates/claude-plugins/compare/home-assistant-plugin-v1.0.0...home-assistant-plugin-v1.1.0) (2026-02-02)


### Features

* **home-assistant-plugin:** add Home Assistant configuration management plugin ([#261](https://github.com/laurigates/claude-plugins/issues/261)) ([fd97770](https://github.com/laurigates/claude-plugins/commit/fd977707d51291c18642919a26acff0a182845ed))
