# Changelog

## [1.4.4](https://github.com/laurigates/claude-plugins/compare/bevy-plugin-v1.4.3...bevy-plugin-v1.4.4) (2026-12-23)


### Bug Fixes

* **bevy-plugin:** correct the plugin content against current docs ([4ca57f3](https://github.com/laurigates/claude-plugins/commit/4ca57f35b5ff97056c53c75c9153598b87b9a51d))

## [1.4.3](https://github.com/laurigates/claude-plugins/compare/bevy-plugin-v1.4.2...bevy-plugin-v1.4.3) (2026-12-22)


### Bug Fixes

* **bevy-plugin:** update the examples to Bevy 0.20 ([2400617](https://github.com/laurigates/claude-plugins/commit/2400617026c4ac23b9d75233962fea25d4c63fbd)), closes [#2738](https://github.com/laurigates/claude-plugins/issues/2738)

## [1.4.2](https://github.com/laurigates/claude-plugins/compare/bevy-plugin-v1.4.1...bevy-plugin-v1.4.2) (2026-09-03)


### Bug Fixes

* **ci:** restore four scheduled-audit signals that were reporting nothing, or nonsense ([#2576](https://github.com/laurigates/claude-plugins/issues/2576)) ([de4337c](https://github.com/laurigates/claude-plugins/commit/de4337c7776ba7531cbe923fe016df78ef9b7e8c))

## [1.4.1](https://github.com/laurigates/claude-plugins/compare/bevy-plugin-v1.4.0...bevy-plugin-v1.4.1) (2026-08-07)


### Code Refactoring

* **bevy-plugin:** split bevy-game-engine into a references/ sidecar ([#2278](https://github.com/laurigates/claude-plugins/issues/2278)) ([a6fe57c](https://github.com/laurigates/claude-plugins/commit/a6fe57cc15fbf82cbfeb7c7cb25e87090ccb1b3e)), closes [#2225](https://github.com/laurigates/claude-plugins/issues/2225)

## [1.4.0](https://github.com/laurigates/claude-plugins/compare/bevy-plugin-v1.3.3...bevy-plugin-v1.4.0) (2026-07-29)


### Features

* **rust-plugin:** add cargo-generate skill and foundryvtt template pilot ([#2205](https://github.com/laurigates/claude-plugins/issues/2205)) ([ca33968](https://github.com/laurigates/claude-plugins/commit/ca33968090643eae701cf5e96acaabfae2e98cbe))

## [1.3.3](https://github.com/laurigates/claude-plugins/compare/bevy-plugin-v1.3.2...bevy-plugin-v1.3.3) (2026-05-14)


### Code Refactoring

* **bevy-plugin:** tighten skill descriptions (continuation) ([160d3f3](https://github.com/laurigates/claude-plugins/commit/160d3f32b162901474fdf6ead639d7e880c4da7a))
* **bevy-plugin:** tighten skill descriptions for listing budget ([2860a79](https://github.com/laurigates/claude-plugins/commit/2860a79ee6b4eaf52eca0e8a2e79672ae1d52601))

## [1.3.2](https://github.com/laurigates/claude-plugins/compare/bevy-plugin-v1.3.1...bevy-plugin-v1.3.2) (2026-05-09)


### Documentation

* trim oversized SKILL.md descriptions across 41 plugins ([#1265](https://github.com/laurigates/claude-plugins/issues/1265)) ([e13d9f4](https://github.com/laurigates/claude-plugins/commit/e13d9f46a010559082c6d5eb61b0cb891843bf97))

## [1.3.1](https://github.com/laurigates/claude-plugins/compare/bevy-plugin-v1.3.0...bevy-plugin-v1.3.1) (2026-04-08)


### Bug Fixes

* **blueprint-plugin:** remove model field from skills and fix invocation syntax ([#1007](https://github.com/laurigates/claude-plugins/issues/1007)) ([42e1e5b](https://github.com/laurigates/claude-plugins/commit/42e1e5b6c73d43e5de4b27cdee16e316de44d4c0))

## [1.3.0](https://github.com/laurigates/claude-plugins/compare/bevy-plugin-v1.2.0...bevy-plugin-v1.3.0) (2026-02-27)


### Features

* add metadata fields to skill definitions across all plugins ([#828](https://github.com/laurigates/claude-plugins/issues/828)) ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))
* add skill invocation control via user-invocable and disable-model-invocation frontmatter ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))

## [1.2.0](https://github.com/laurigates/claude-plugins/compare/bevy-plugin-v1.1.3...bevy-plugin-v1.2.0) (2026-02-18)


### Features

* introduce three-tier model palette (opus/sonnet/haiku) ([#709](https://github.com/laurigates/claude-plugins/issues/709)) ([2c1e9cc](https://github.com/laurigates/claude-plugins/commit/2c1e9ccff5d48c2b426beac5b3b38cd4576c79a0))

## [1.1.3](https://github.com/laurigates/claude-plugins/compare/bevy-plugin-v1.1.2...bevy-plugin-v1.1.3) (2026-02-12)


### Bug Fixes

* standardize skill name fields to kebab-case across all plugins ([72c0f83](https://github.com/laurigates/claude-plugins/commit/72c0f837a1b07004850c5906a30d619a79098f69))

## [1.1.2](https://github.com/laurigates/claude-plugins/compare/bevy-plugin-v1.1.1...bevy-plugin-v1.1.2) (2026-02-08)


### Code Refactoring

* reframe negative guidance as positive guidance across skills ([7e755ee](https://github.com/laurigates/claude-plugins/commit/7e755ee1c32c39c124f3204a0d0a8d1d770e1573))

## [1.1.1](https://github.com/laurigates/claude-plugins/compare/bevy-plugin-v1.1.0...bevy-plugin-v1.1.1) (2026-02-01)


### Bug Fixes

* enforce granular Bash permissions across all plugins ([#267](https://github.com/laurigates/claude-plugins/issues/267)) ([afeb507](https://github.com/laurigates/claude-plugins/commit/afeb50754838c2923807c8f2a248b3798fd4281c))

## [1.1.0](https://github.com/laurigates/claude-plugins/compare/bevy-plugin-v1.0.0...bevy-plugin-v1.1.0) (2026-01-23)


### Features

* add model specification to all skills and commands ([#131](https://github.com/laurigates/claude-plugins/issues/131)) ([81f2961](https://github.com/laurigates/claude-plugins/commit/81f296155b50864b8b1687b9eb18a9c2cbb08791))
