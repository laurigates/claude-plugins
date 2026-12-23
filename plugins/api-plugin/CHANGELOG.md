# Changelog

## [2.1.2](https://github.com/laurigates/claude-plugins/compare/api-plugin-v2.1.1...api-plugin-v2.1.2) (2026-12-23)


### Bug Fixes

* **api-plugin:** correct the plugin content against current docs ([d07a603](https://github.com/laurigates/claude-plugins/commit/d07a603eb739a5c077ad5639af5999359acb5117))

## [2.1.1](https://github.com/laurigates/claude-plugins/compare/api-plugin-v2.1.0...api-plugin-v2.1.1) (2026-12-22)


### Bug Fixes

* **configure-plugin:** repair the integration-test templates ([1dce4e7](https://github.com/laurigates/claude-plugins/commit/1dce4e7ca970f60ce1eca4bb17e216b6e4178777)), closes [#2738](https://github.com/laurigates/claude-plugins/issues/2738)

## [2.1.0](https://github.com/laurigates/claude-plugins/compare/api-plugin-v2.0.1...api-plugin-v2.1.0) (2026-12-12)


### Features

* add browser-secret-handoff and web-form-replay skills ([#4039](https://github.com/laurigates/claude-plugins/issues/4039)) ([21fe87b](https://github.com/laurigates/claude-plugins/commit/21fe87bf18974e9c39de64fd25f1ddd079740cb5))

## [2.0.1](https://github.com/laurigates/claude-plugins/compare/api-plugin-v2.0.0...api-plugin-v2.0.1) (2026-09-02)


### Bug Fixes

* **plugins:** adapt rules, skills, agents, and guards for Claude Fable 5.1 ([#2561](https://github.com/laurigates/claude-plugins/issues/2561)) ([b9e1101](https://github.com/laurigates/claude-plugins/commit/b9e11016b20c42b0ff95c5fef57e98584a4e7c07))

## [2.0.0](https://github.com/laurigates/claude-plugins/compare/api-plugin-v1.7.1...api-plugin-v2.0.0) (2026-07-05)


### ⚠ BREAKING CHANGES

* **api-plugin:** remove api-tests (duplicate of configure-api-tests) ([#1980](https://github.com/laurigates/claude-plugins/issues/1980))

### Features

* **api-plugin:** remove api-tests (duplicate of configure-api-tests) ([#1980](https://github.com/laurigates/claude-plugins/issues/1980)) ([9806e7e](https://github.com/laurigates/claude-plugins/commit/9806e7ed7b2d4fbefc3f8c5a937ea1d0ff3bcfa9))

## [1.7.1](https://github.com/laurigates/claude-plugins/compare/api-plugin-v1.7.0...api-plugin-v1.7.1) (2026-07-05)


### Code Refactoring

* **configure-plugin:** sharpen cross-plugin skill boundaries ([#1987](https://github.com/laurigates/claude-plugins/issues/1987)) ([3c68b74](https://github.com/laurigates/claude-plugins/commit/3c68b74a6507977f74414dff2e901e99d96db334))

## [1.7.0](https://github.com/laurigates/claude-plugins/compare/api-plugin-v1.6.3...api-plugin-v1.7.0) (2026-06-18)


### Features

* **scripts:** context-command execution harness + sweep 122 fragile Context commands ([#1690](https://github.com/laurigates/claude-plugins/issues/1690)) ([609342f](https://github.com/laurigates/claude-plugins/commit/609342f2c5b6b5f2ee555f83dbac1f5f3dd1f93d))

## [1.6.3](https://github.com/laurigates/claude-plugins/compare/api-plugin-v1.6.2...api-plugin-v1.6.3) (2026-05-14)


### Code Refactoring

* **api-plugin:** tighten skill descriptions for listing budget ([e39b6d3](https://github.com/laurigates/claude-plugins/commit/e39b6d3cfbb7807371e7d6fae70c94cd5f56d676))

## [1.6.2](https://github.com/laurigates/claude-plugins/compare/api-plugin-v1.6.1...api-plugin-v1.6.2) (2026-05-09)


### Documentation

* trim oversized SKILL.md descriptions across 41 plugins ([#1265](https://github.com/laurigates/claude-plugins/issues/1265)) ([e13d9f4](https://github.com/laurigates/claude-plugins/commit/e13d9f46a010559082c6d5eb61b0cb891843bf97))

## [1.6.1](https://github.com/laurigates/claude-plugins/compare/api-plugin-v1.6.0...api-plugin-v1.6.1) (2026-04-25)


### Documentation

* **api-plugin:** standardise When to Use tables ([#1186](https://github.com/laurigates/claude-plugins/issues/1186)) ([1e77ea2](https://github.com/laurigates/claude-plugins/commit/1e77ea21e149a3dc5ddc5ba1df86687974a084d4)), closes [#1156](https://github.com/laurigates/claude-plugins/issues/1156)

## [1.6.0](https://github.com/laurigates/claude-plugins/compare/api-plugin-v1.5.3...api-plugin-v1.6.0) (2026-04-19)


### Features

* make skills discoverable by Claude's auto-invocation ([#1090](https://github.com/laurigates/claude-plugins/issues/1090)) ([cded1da](https://github.com/laurigates/claude-plugins/commit/cded1da1ebaf350cba1285b58ecadbbaa0eb01f6))

## [1.5.3](https://github.com/laurigates/claude-plugins/compare/api-plugin-v1.5.2...api-plugin-v1.5.3) (2026-04-17)


### Documentation

* update Claude Opus model references to 4.7 ([#1052](https://github.com/laurigates/claude-plugins/issues/1052)) ([9ffadc5](https://github.com/laurigates/claude-plugins/commit/9ffadc553de069f47efebd4d2c54ff89e47649fd))

## [1.5.2](https://github.com/laurigates/claude-plugins/compare/api-plugin-v1.5.1...api-plugin-v1.5.2) (2026-04-08)


### Bug Fixes

* **blueprint-plugin:** remove model field from skills and fix invocation syntax ([#1007](https://github.com/laurigates/claude-plugins/issues/1007)) ([42e1e5b](https://github.com/laurigates/claude-plugins/commit/42e1e5b6c73d43e5de4b27cdee16e316de44d4c0))

## [1.5.1](https://github.com/laurigates/claude-plugins/compare/api-plugin-v1.5.0...api-plugin-v1.5.1) (2026-03-10)


### Bug Fixes

* **skills:** use find -exec in context commands for missing file resilience ([#919](https://github.com/laurigates/claude-plugins/issues/919)) ([9520d25](https://github.com/laurigates/claude-plugins/commit/9520d250132a293833c3604ade47f5b547de28f1))

## [1.5.0](https://github.com/laurigates/claude-plugins/compare/api-plugin-v1.4.2...api-plugin-v1.5.0) (2026-02-27)


### Features

* add metadata fields to skill definitions across all plugins ([#828](https://github.com/laurigates/claude-plugins/issues/828)) ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))
* add skill invocation control via user-invocable and disable-model-invocation frontmatter ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))

## [1.4.2](https://github.com/laurigates/claude-plugins/compare/api-plugin-v1.4.1...api-plugin-v1.4.2) (2026-02-25)


### Bug Fixes

* **skills:** add missing args field to 57 skills with argument-hint ([#812](https://github.com/laurigates/claude-plugins/issues/812)) ([f670423](https://github.com/laurigates/claude-plugins/commit/f670423777d3d0e4edf52a1594ad82efaa13793e)), closes [#805](https://github.com/laurigates/claude-plugins/issues/805)

## [1.4.1](https://github.com/laurigates/claude-plugins/compare/api-plugin-v1.4.0...api-plugin-v1.4.1) (2026-02-23)


### Bug Fixes

* remove 2&gt;/dev/null from context commands across all plugins ([#792](https://github.com/laurigates/claude-plugins/issues/792)) ([c72e67e](https://github.com/laurigates/claude-plugins/commit/c72e67ee37e809449f0e6282c48fac01363a59fd))

## [1.4.0](https://github.com/laurigates/claude-plugins/compare/api-plugin-v1.3.0...api-plugin-v1.4.0) (2026-02-18)


### Features

* introduce three-tier model palette (opus/sonnet/haiku) ([#709](https://github.com/laurigates/claude-plugins/issues/709)) ([2c1e9cc](https://github.com/laurigates/claude-plugins/commit/2c1e9ccff5d48c2b426beac5b3b38cd4576c79a0))

## [1.3.0](https://github.com/laurigates/claude-plugins/compare/api-plugin-v1.2.2...api-plugin-v1.3.0) (2026-02-16)


### Features

* **configure-plugin:** replace detect-secrets with gitleaks for secret scanning ([#668](https://github.com/laurigates/claude-plugins/issues/668)) ([3fc5bbc](https://github.com/laurigates/claude-plugins/commit/3fc5bbc2f8500f30160cc5dfeb5e3d1253ed0a54))

## [1.2.2](https://github.com/laurigates/claude-plugins/compare/api-plugin-v1.2.1...api-plugin-v1.2.2) (2026-02-14)


### Code Refactoring

* extract detailed content to REFERENCE.md files ([#605](https://github.com/laurigates/claude-plugins/issues/605)) ([7efbd83](https://github.com/laurigates/claude-plugins/commit/7efbd83b9a2b1ef67be702206396ba6d8102684d))

## [1.2.1](https://github.com/laurigates/claude-plugins/compare/api-plugin-v1.2.0...api-plugin-v1.2.1) (2026-02-13)


### Documentation

* improve skill documentation, standards, and context patterns ([#599](https://github.com/laurigates/claude-plugins/issues/599)) ([4a351dc](https://github.com/laurigates/claude-plugins/commit/4a351dcfac7229dd26586cdf7c8cbd51fec451d2))
* **skills:** improve documentation, standards, and context patterns ([4a351dc](https://github.com/laurigates/claude-plugins/commit/4a351dcfac7229dd26586cdf7c8cbd51fec451d2)), closes [#596](https://github.com/laurigates/claude-plugins/issues/596)

## [1.2.0](https://github.com/laurigates/claude-plugins/compare/api-plugin-v1.1.3...api-plugin-v1.2.0) (2026-02-11)


### Features

* add required quality sections to refactored skills ([#544](https://github.com/laurigates/claude-plugins/issues/544)) ([342af54](https://github.com/laurigates/claude-plugins/commit/342af54af0f81fa50d239d06b32b353ddb7335fc))

## [1.1.3](https://github.com/laurigates/claude-plugins/compare/api-plugin-v1.1.2...api-plugin-v1.1.3) (2026-02-08)


### Code Refactoring

* reframe negative guidance as positive guidance across skills ([7e755ee](https://github.com/laurigates/claude-plugins/commit/7e755ee1c32c39c124f3204a0d0a8d1d770e1573))

## [1.1.2](https://github.com/laurigates/claude-plugins/compare/api-plugin-v1.1.1...api-plugin-v1.1.2) (2026-02-08)


### Bug Fixes

* update skill review dates to trigger release sync ([#489](https://github.com/laurigates/claude-plugins/issues/489)) ([ca20d06](https://github.com/laurigates/claude-plugins/commit/ca20d0667baaa31dfa805c7dc775a1828c515223))

## [1.1.1](https://github.com/laurigates/claude-plugins/compare/api-plugin-v1.1.0...api-plugin-v1.1.1) (2026-02-01)


### Bug Fixes

* enforce granular Bash permissions across all plugins ([#267](https://github.com/laurigates/claude-plugins/issues/267)) ([afeb507](https://github.com/laurigates/claude-plugins/commit/afeb50754838c2923807c8f2a248b3798fd4281c))

## [1.1.0](https://github.com/laurigates/claude-plugins/compare/api-plugin-v1.0.0...api-plugin-v1.1.0) (2026-01-23)


### Features

* add model specification to all skills and commands ([#131](https://github.com/laurigates/claude-plugins/issues/131)) ([81f2961](https://github.com/laurigates/claude-plugins/commit/81f296155b50864b8b1687b9eb18a9c2cbb08791))
