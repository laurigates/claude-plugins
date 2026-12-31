# Changelog

## [2.0.0](https://github.com/laurigates/claude-plugins/compare/migration-patterns-plugin-v1.7.5...migration-patterns-plugin-v2.0.0) (2026-12-31)


### ⚠ BREAKING CHANGES

* **migration-patterns-plugin:** migration-patterns-plugin:dual-write and shadow-mode are gone, without a replacement.

### Features

* **migration-patterns-plugin:** remove the dual-write and shadow-mode skills ([6ed23f9](https://github.com/laurigates/claude-plugins/commit/6ed23f9a0d6581df77680c7df9563656957d78c9))

## [1.7.5](https://github.com/laurigates/claude-plugins/compare/migration-patterns-plugin-v1.7.4...migration-patterns-plugin-v1.7.5) (2026-12-23)


### Bug Fixes

* **typescript-plugin:** correct the Biome skills against the 2.6 docs ([#4159](https://github.com/laurigates/claude-plugins/issues/4159)) ([1225da7](https://github.com/laurigates/claude-plugins/commit/1225da7b1055b8939a9f4ca8aeaa9b0b2d30f6f0))

## [1.7.4](https://github.com/laurigates/claude-plugins/compare/migration-patterns-plugin-v1.7.3...migration-patterns-plugin-v1.7.4) (2026-12-23)


### Bug Fixes

* **migration-patterns-plugin:** correct the plugin content against current docs ([7527ec3](https://github.com/laurigates/claude-plugins/commit/7527ec3a89f725316a988ddcbe2cd001de361842))

## [1.7.3](https://github.com/laurigates/claude-plugins/compare/migration-patterns-plugin-v1.7.2...migration-patterns-plugin-v1.7.3) (2026-12-22)


### Bug Fixes

* **configure-plugin:** update the linting templates and ESLint migration to Biome 2 ([a77473c](https://github.com/laurigates/claude-plugins/commit/a77473c3bef9707b9be713e210a66f8388d4d619)), closes [#2738](https://github.com/laurigates/claude-plugins/issues/2738)
* **skills:** match the tool grants to the corrected examples ([2c4c791](https://github.com/laurigates/claude-plugins/commit/2c4c791772c27f7913dd9ec163b1d887a1bc5ef1)), closes [#2738](https://github.com/laurigates/claude-plugins/issues/2738)

## [1.7.2](https://github.com/laurigates/claude-plugins/compare/migration-patterns-plugin-v1.7.1...migration-patterns-plugin-v1.7.2) (2026-12-03)


### Bug Fixes

* **skills:** unpin model-loaded sonnet skills, set effort on the rest ([dd535dc](https://github.com/laurigates/claude-plugins/commit/dd535dc43d4bf07572e8a0756b6d1585f9b133fd)), closes [#3957](https://github.com/laurigates/claude-plugins/issues/3957)

## [1.7.1](https://github.com/laurigates/claude-plugins/compare/migration-patterns-plugin-v1.7.0...migration-patterns-plugin-v1.7.1) (2026-11-16)


### Bug Fixes

* **repo:** narrow the bare Bash grant in 221 skills and lint full-shell grants ([#3670](https://github.com/laurigates/claude-plugins/issues/3670)) ([bc95ec9](https://github.com/laurigates/claude-plugins/commit/bc95ec96842b386f5c0ce2ff3e105fd5189c97b1))

## [1.7.0](https://github.com/laurigates/claude-plugins/compare/migration-patterns-plugin-v1.6.0...migration-patterns-plugin-v1.7.0) (2026-09-24)


### Features

* **documentation-plugin:** add public-export-sanitization; fold generic lessons into seven skills ([#2810](https://github.com/laurigates/claude-plugins/issues/2810)) ([b82ba11](https://github.com/laurigates/claude-plugins/commit/b82ba11afcb46a9055e6d83ca9a0d3da110d2068))

## [1.6.0](https://github.com/laurigates/claude-plugins/compare/migration-patterns-plugin-v1.5.0...migration-patterns-plugin-v1.6.0) (2026-09-12)


### Features

* **git-plugin:** adopt five portfolio skills into the marketplace ([#2651](https://github.com/laurigates/claude-plugins/issues/2651)) ([3401005](https://github.com/laurigates/claude-plugins/commit/34010056c02cbd2e302c5cab4908807389068183))

## [1.5.0](https://github.com/laurigates/claude-plugins/compare/migration-patterns-plugin-v1.4.2...migration-patterns-plugin-v1.5.0) (2026-07-31)


### Features

* **scripts:** lint skills that grant Bash without running shell ([#2254](https://github.com/laurigates/claude-plugins/issues/2254)) ([45b827b](https://github.com/laurigates/claude-plugins/commit/45b827b6e0211ae02102e1ddaab54601fc5486f6)), closes [#2250](https://github.com/laurigates/claude-plugins/issues/2250)

## [1.4.2](https://github.com/laurigates/claude-plugins/compare/migration-patterns-plugin-v1.4.1...migration-patterns-plugin-v1.4.2) (2026-05-14)


### Code Refactoring

* **migration-patterns-plugin:** tighten skill descriptions (continuation) ([f3b7e87](https://github.com/laurigates/claude-plugins/commit/f3b7e870524b876c7846af5a86a5a94c673a3bde))
* **migration-patterns-plugin:** tighten skill descriptions for listing budget ([582d294](https://github.com/laurigates/claude-plugins/commit/582d294571b89e7e374c47da9271c87b44ca3b85))

## [1.4.1](https://github.com/laurigates/claude-plugins/compare/migration-patterns-plugin-v1.4.0...migration-patterns-plugin-v1.4.1) (2026-05-09)


### Documentation

* trim oversized SKILL.md descriptions across 41 plugins ([#1265](https://github.com/laurigates/claude-plugins/issues/1265)) ([e13d9f4](https://github.com/laurigates/claude-plugins/commit/e13d9f46a010559082c6d5eb61b0cb891843bf97))

## [1.4.0](https://github.com/laurigates/claude-plugins/compare/migration-patterns-plugin-v1.3.0...migration-patterns-plugin-v1.4.0) (2026-05-04)


### Features

* **rules:** re-enable model: parameter for skills at the extremes ([#1232](https://github.com/laurigates/claude-plugins/issues/1232)) ([5abba3a](https://github.com/laurigates/claude-plugins/commit/5abba3aa13a9b7574e6a7aadd1a9dd7ca4dea812))

## [1.3.0](https://github.com/laurigates/claude-plugins/compare/migration-patterns-plugin-v1.2.1...migration-patterns-plugin-v1.3.0) (2026-04-15)


### Features

* **configure-plugin:** add /configure:repo driver, marketplace enrollment, stack-aware permissions ([#1036](https://github.com/laurigates/claude-plugins/issues/1036)) ([2952cea](https://github.com/laurigates/claude-plugins/commit/2952cea59db59c88a2c61d1d87da36598a3516a9))

## [1.2.1](https://github.com/laurigates/claude-plugins/compare/migration-patterns-plugin-v1.2.0...migration-patterns-plugin-v1.2.1) (2026-04-08)


### Bug Fixes

* **blueprint-plugin:** remove model field from skills and fix invocation syntax ([#1007](https://github.com/laurigates/claude-plugins/issues/1007)) ([42e1e5b](https://github.com/laurigates/claude-plugins/commit/42e1e5b6c73d43e5de4b27cdee16e316de44d4c0))

## [1.2.0](https://github.com/laurigates/claude-plugins/compare/migration-patterns-plugin-v1.1.0...migration-patterns-plugin-v1.2.0) (2026-02-27)


### Features

* add metadata fields to skill definitions across all plugins ([#828](https://github.com/laurigates/claude-plugins/issues/828)) ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))
* add skill invocation control via user-invocable and disable-model-invocation frontmatter ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))

## [1.1.0](https://github.com/laurigates/claude-plugins/compare/migration-patterns-plugin-v1.0.0...migration-patterns-plugin-v1.1.0) (2026-02-18)


### Features

* **migration-patterns-plugin:** add dual-write and shadow-mode skills ([72ff505](https://github.com/laurigates/claude-plugins/commit/72ff50539b508ec819d84f0b5dc93b4439c606c2))

## [1.1.0](https://github.com/laurigates/claude-plugins/compare/migration-patterns-plugin-v1.0.0...migration-patterns-plugin-v1.1.0) (2026-02-18)


### Features

* **migration-patterns-plugin:** add dual-write and shadow-mode skills ([72ff505](https://github.com/laurigates/claude-plugins/commit/72ff50539b508ec819d84f0b5dc93b4439c606c2))

## [1.1.0](https://github.com/laurigates/claude-plugins/compare/migration-patterns-plugin-v1.0.0...migration-patterns-plugin-v1.1.0) (2026-02-18)


### Features

* **migration-patterns-plugin:** add dual-write and shadow-mode skills ([72ff505](https://github.com/laurigates/claude-plugins/commit/72ff50539b508ec819d84f0b5dc93b4439c606c2))
