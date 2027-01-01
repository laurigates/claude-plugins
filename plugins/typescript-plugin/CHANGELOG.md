# Changelog

## [2.0.1](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v2.0.0...typescript-plugin-v2.0.1) (2027-01-01)


### Bug Fixes

* **typescript-plugin:** give bun's junit reporter its output file ([f38a485](https://github.com/laurigates/claude-plugins/commit/f38a4854b4b8bab9fabd7bf0f9c23e09a6b21769)), refs [#2853](https://github.com/laurigates/claude-plugins/issues/2853)

## [2.0.0](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v1.10.7...typescript-plugin-v2.0.0) (2026-12-31)


### ⚠ BREAKING CHANGES

* **typescript-plugin:** bun-build, bun-outdated, bun-package-manager and bun-test are gone. bun-development and bun-install stay.

### Features

* **typescript-plugin:** remove four bun skills ([f333dbf](https://github.com/laurigates/claude-plugins/commit/f333dbf2a016e0f4a671f521e2146d707ab092d6))


### Documentation

* name alternatives without showing commands the skills cannot run ([076543e](https://github.com/laurigates/claude-plugins/commit/076543e518eb199af347358a2ca368cb41ef1717))

## [1.10.7](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v1.10.6...typescript-plugin-v1.10.7) (2026-12-23)


### Bug Fixes

* **typescript-plugin:** correct the Biome skills against the 2.6 docs ([#4159](https://github.com/laurigates/claude-plugins/issues/4159)) ([1225da7](https://github.com/laurigates/claude-plugins/commit/1225da7b1055b8939a9f4ca8aeaa9b0b2d30f6f0))

## [1.10.6](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v1.10.5...typescript-plugin-v1.10.6) (2026-12-23)


### Bug Fixes

* **typescript-plugin:** correct the plugin content against current docs ([edf9fbe](https://github.com/laurigates/claude-plugins/commit/edf9fbe4a3040fed877231a7cfb9d70db8baf9ea))

## [1.10.5](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v1.10.4...typescript-plugin-v1.10.5) (2026-12-22)


### Bug Fixes

* **skills:** match the tool grants to the corrected examples ([2c4c791](https://github.com/laurigates/claude-plugins/commit/2c4c791772c27f7913dd9ec163b1d887a1bc5ef1)), closes [#2738](https://github.com/laurigates/claude-plugins/issues/2738)
* **typescript-plugin:** correct Knip flags and configuration keys ([bcdc214](https://github.com/laurigates/claude-plugins/commit/bcdc214bcc53efd0adf67232fadea1c3090eaa99)), closes [#2738](https://github.com/laurigates/claude-plugins/issues/2738)
* **typescript-plugin:** move biome-tooling to the Biome 2 configuration ([0f19027](https://github.com/laurigates/claude-plugins/commit/0f190270a4377a0a3a87d40027d7176f7794900a)), closes [#2738](https://github.com/laurigates/claude-plugins/issues/2738)
* **typescript-plugin:** update Sentry setup for SDK v11 ([4cae2ad](https://github.com/laurigates/claude-plugins/commit/4cae2adf0a2882a38371c064d1005361ce2e24b7)), closes [#2738](https://github.com/laurigates/claude-plugins/issues/2738)
* **typescript-plugin:** update strict options for TypeScript 7 ([fe497aa](https://github.com/laurigates/claude-plugins/commit/fe497aa66fa0280f7e8d2a0869b9ae04dfd16a16)), closes [#2738](https://github.com/laurigates/claude-plugins/issues/2738)

## [1.10.4](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v1.10.3...typescript-plugin-v1.10.4) (2026-11-16)


### Bug Fixes

* **repo:** narrow the bare Bash grant in 221 skills and lint full-shell grants ([#3670](https://github.com/laurigates/claude-plugins/issues/3670)) ([bc95ec9](https://github.com/laurigates/claude-plugins/commit/bc95ec96842b386f5c0ce2ff3e105fd5189c97b1))

## [1.10.3](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v1.10.2...typescript-plugin-v1.10.3) (2026-10-22)


### Documentation

* **repo:** drop phantom skill rows from plugin READMEs and gate them in check-docs-index ([#3159](https://github.com/laurigates/claude-plugins/issues/3159)) ([fcdefa7](https://github.com/laurigates/claude-plugins/commit/fcdefa7e890e578770da63858f8f5cb3e303a92d)), closes [#3149](https://github.com/laurigates/claude-plugins/issues/3149)

## [1.10.2](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v1.10.1...typescript-plugin-v1.10.2) (2026-10-10)


### Performance

* **skills:** allow Haiku 5.5 within measured limits and run mechanical skills on it ([#3019](https://github.com/laurigates/claude-plugins/issues/3019)) ([21a20f2](https://github.com/laurigates/claude-plugins/commit/21a20f2c8157bdc22ed9ed2d9fb608c9d9136230))

## [1.10.1](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v1.10.0...typescript-plugin-v1.10.1) (2026-10-07)


### Code Refactoring

* **skills:** move reference material out of oversized SKILL.md bodies ([#2922](https://github.com/laurigates/claude-plugins/issues/2922)) ([79fd4ae](https://github.com/laurigates/claude-plugins/commit/79fd4ae75f7c9260a71e92b6ecf16e0a735eed6f))

## [1.10.0](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v1.9.1...typescript-plugin-v1.10.0) (2026-09-29)


### Features

* **typescript-plugin:** add typescript-temporal skill for date and time handling ([#2862](https://github.com/laurigates/claude-plugins/issues/2862)) ([aa558b7](https://github.com/laurigates/claude-plugins/commit/aa558b7389606e6d0cee9678141158ad83c12854))

## [1.9.1](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v1.9.0...typescript-plugin-v1.9.1) (2026-09-28)


### Documentation

* **typescript-plugin:** Sentry ignoreErrors/console-capture gotchas, knip 6.28 re-exports ([#2845](https://github.com/laurigates/claude-plugins/issues/2845)) ([0e9345d](https://github.com/laurigates/claude-plugins/commit/0e9345dd74b4f9247b13cd46dfbfd0f0f6deb8d4))

## [1.9.0](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v1.8.11...typescript-plugin-v1.9.0) (2026-09-24)


### Features

* **documentation-plugin:** add public-export-sanitization; fold generic lessons into seven skills ([#2810](https://github.com/laurigates/claude-plugins/issues/2810)) ([b82ba11](https://github.com/laurigates/claude-plugins/commit/b82ba11afcb46a9055e6d83ca9a0d3da110d2068))

## [1.8.11](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v1.8.10...typescript-plugin-v1.8.11) (2026-09-03)


### Bug Fixes

* **ci:** restore four scheduled-audit signals that were reporting nothing, or nonsense ([#2576](https://github.com/laurigates/claude-plugins/issues/2576)) ([de4337c](https://github.com/laurigates/claude-plugins/commit/de4337c7776ba7531cbe923fe016df78ef9b7e8c))

## [1.8.10](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v1.8.9...typescript-plugin-v1.8.10) (2026-08-07)


### Bug Fixes

* **code-quality-plugin:** replace unrendered template conditionals with a detection step and lookup table ([#2289](https://github.com/laurigates/claude-plugins/issues/2289)) ([a743cff](https://github.com/laurigates/claude-plugins/commit/a743cff9fc9a1650218a5d357937e5f90149435f)), closes [#2265](https://github.com/laurigates/claude-plugins/issues/2265)

## [1.8.9](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v1.8.8...typescript-plugin-v1.8.9) (2026-07-29)


### Code Refactoring

* **typescript-plugin:** apply the demoted body-section mandates ([#2200](https://github.com/laurigates/claude-plugins/issues/2200)) ([9bb2fec](https://github.com/laurigates/claude-plugins/commit/9bb2fecbb364e8ced44862bc1932dda2bc09e2e4)), closes [#2141](https://github.com/laurigates/claude-plugins/issues/2141)

## [1.8.8](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v1.8.7...typescript-plugin-v1.8.8) (2026-06-30)


### Documentation

* **typescript:** modernize bun-lockfile-update (text bun.lock + Renovate consolidation) ([#1886](https://github.com/laurigates/claude-plugins/issues/1886)) ([de62523](https://github.com/laurigates/claude-plugins/commit/de625239e485363b6df2cbd509ce5de9fb7b20eb))

## [1.8.7](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v1.8.6...typescript-plugin-v1.8.7) (2026-06-13)


### Bug Fixes

* **skills:** rename 45 skill.md files to canonical SKILL.md ([#1608](https://github.com/laurigates/claude-plugins/issues/1608)) ([786b701](https://github.com/laurigates/claude-plugins/commit/786b701ee78134e31251f8c69dc58c34e4ccbb14))

## [1.8.6](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v1.8.5...typescript-plugin-v1.8.6) (2026-06-08)


### Documentation

* **rules:** sync hook/agent/plugin rules for changelog 2.1.138→2.1.159 ([#1537](https://github.com/laurigates/claude-plugins/issues/1537)) ([f282a48](https://github.com/laurigates/claude-plugins/commit/f282a4813a01de59f94ef185a7bfdbe8adfffb06))

## [1.8.5](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v1.8.4...typescript-plugin-v1.8.5) (2026-06-07)


### Documentation

* refresh stale plugin-relationships diagram and guard it ([#1523](https://github.com/laurigates/claude-plugins/issues/1523)) ([#1533](https://github.com/laurigates/claude-plugins/issues/1533)) ([924025e](https://github.com/laurigates/claude-plugins/commit/924025eb378c1519b044fb65bbbf7cec922dbbb8))

## [1.8.4](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v1.8.3...typescript-plugin-v1.8.4) (2026-05-14)


### Code Refactoring

* **typescript-plugin:** tighten skill descriptions for listing budget ([2b0d073](https://github.com/laurigates/claude-plugins/commit/2b0d073732c498adc12087f8837eba0b8d7b457f))

## [1.8.3](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v1.8.2...typescript-plugin-v1.8.3) (2026-05-09)


### Documentation

* trim oversized SKILL.md descriptions across 41 plugins ([#1265](https://github.com/laurigates/claude-plugins/issues/1265)) ([e13d9f4](https://github.com/laurigates/claude-plugins/commit/e13d9f46a010559082c6d5eb61b0cb891843bf97))

## [1.8.2](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v1.8.1...typescript-plugin-v1.8.2) (2026-05-06)


### Bug Fixes

* **plugins:** quote args/argument-hint values to fix skill autocomplete ([#1254](https://github.com/laurigates/claude-plugins/issues/1254)) ([1874cff](https://github.com/laurigates/claude-plugins/commit/1874cfff8b724819bea6d9604b654cadf10b8038))

## [1.8.1](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v1.8.0...typescript-plugin-v1.8.1) (2026-04-25)


### Documentation

* **typescript-plugin:** standardise When to Use tables ([#1170](https://github.com/laurigates/claude-plugins/issues/1170)) ([8ac81ab](https://github.com/laurigates/claude-plugins/commit/8ac81ab9eda86effd140a59235f76b4329bb9dcb)), closes [#1156](https://github.com/laurigates/claude-plugins/issues/1156)

## [1.8.0](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v1.7.1...typescript-plugin-v1.8.0) (2026-04-19)


### Features

* make skills discoverable by Claude's auto-invocation ([#1090](https://github.com/laurigates/claude-plugins/issues/1090)) ([cded1da](https://github.com/laurigates/claude-plugins/commit/cded1da1ebaf350cba1285b58ecadbbaa0eb01f6))

## [1.7.1](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v1.7.0...typescript-plugin-v1.7.1) (2026-04-08)


### Bug Fixes

* **blueprint-plugin:** remove model field from skills and fix invocation syntax ([#1007](https://github.com/laurigates/claude-plugins/issues/1007)) ([42e1e5b](https://github.com/laurigates/claude-plugins/commit/42e1e5b6c73d43e5de4b27cdee16e316de44d4c0))

## [1.7.0](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v1.6.0...typescript-plugin-v1.7.0) (2026-03-27)


### Features

* **configure-plugin,typescript-plugin:** add Next.js Sentry patterns from theme-management ([#990](https://github.com/laurigates/claude-plugins/issues/990)) ([7dcfb2a](https://github.com/laurigates/claude-plugins/commit/7dcfb2a6878fe30963471cbd0b92ee5bf62c0a7e))

## [1.6.0](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v1.5.4...typescript-plugin-v1.6.0) (2026-02-27)


### Features

* add metadata fields to skill definitions across all plugins ([#828](https://github.com/laurigates/claude-plugins/issues/828)) ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))
* add skill invocation control via user-invocable and disable-model-invocation frontmatter ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))

## [1.5.4](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v1.5.3...typescript-plugin-v1.5.4) (2026-02-14)


### Code Refactoring

* extract detailed content to REFERENCE.md files ([#605](https://github.com/laurigates/claude-plugins/issues/605)) ([7efbd83](https://github.com/laurigates/claude-plugins/commit/7efbd83b9a2b1ef67be702206396ba6d8102684d))

## [1.5.3](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v1.5.2...typescript-plugin-v1.5.3) (2026-02-12)


### Bug Fixes

* standardize skill name fields to kebab-case across all plugins ([72c0f83](https://github.com/laurigates/claude-plugins/commit/72c0f837a1b07004850c5906a30d619a79098f69))

## [1.5.2](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v1.5.1...typescript-plugin-v1.5.2) (2026-02-08)


### Code Refactoring

* reframe negative guidance as positive guidance across skills ([7e755ee](https://github.com/laurigates/claude-plugins/commit/7e755ee1c32c39c124f3204a0d0a8d1d770e1573))

## [1.5.1](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v1.5.0...typescript-plugin-v1.5.1) (2026-02-06)


### Bug Fixes

* **frontmatter:** resolve 83 validation errors across 75 files ([#434](https://github.com/laurigates/claude-plugins/issues/434)) ([5beb75e](https://github.com/laurigates/claude-plugins/commit/5beb75ed4b2cb0431d060bd7102903495c03c6c5))

## [1.5.0](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v1.4.1...typescript-plugin-v1.5.0) (2026-02-04)


### Features

* Add args and argument-hint parameters to commands ([6f7958e](https://github.com/laurigates/claude-plugins/commit/6f7958e78ba39b91e6d1e918935d58ae7ad376aa))

## [1.5.0](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v1.4.1...typescript-plugin-v1.5.0) (2026-02-03)


### Features

* Add args and argument-hint parameters to commands ([6f7958e](https://github.com/laurigates/claude-plugins/commit/6f7958e78ba39b91e6d1e918935d58ae7ad376aa))

## [1.4.1](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v1.4.0...typescript-plugin-v1.4.1) (2026-01-25)


### Bug Fixes

* rename marketplace from 'lgates-claude-plugins' to 'laurigates-plugins' ([#195](https://github.com/laurigates/claude-plugins/issues/195)) ([4310935](https://github.com/laurigates/claude-plugins/commit/43109350d121f9c0749af86461daef9849eea133))

## [1.4.1](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v1.4.0...typescript-plugin-v1.4.1) (2026-01-25)


### Bug Fixes

* rename marketplace from 'lgates-claude-plugins' to 'laurigates-plugins' ([#195](https://github.com/laurigates/claude-plugins/issues/195)) ([4310935](https://github.com/laurigates/claude-plugins/commit/43109350d121f9c0749af86461daef9849eea133))

## [1.4.0](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v1.3.0...typescript-plugin-v1.4.0) (2026-01-23)


### Features

* add model specification to all skills and commands ([#131](https://github.com/laurigates/claude-plugins/issues/131)) ([81f2961](https://github.com/laurigates/claude-plugins/commit/81f296155b50864b8b1687b9eb18a9c2cbb08791))

## [1.3.0](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v1.2.1...typescript-plugin-v1.3.0) (2026-01-22)


### Features

* **typescript-plugin:** add TypeScript debugging skill and /bun:debug command ([#129](https://github.com/laurigates/claude-plugins/issues/129)) ([b10c595](https://github.com/laurigates/claude-plugins/commit/b10c595d5cb894586726db0acd3025107fa22e0b))

## [1.2.1](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v1.2.0...typescript-plugin-v1.2.1) (2026-01-09)


### Bug Fixes

* sync plugin.json versions to match release-please manifest ([1ac44e1](https://github.com/laurigates/claude-plugins/commit/1ac44e1240eed27eb3f829edaaac9bc863634d89))

## [1.2.0](https://github.com/laurigates/claude-plugins/compare/typescript-plugin-v1.1.1...typescript-plugin-v1.2.0) (2025-12-28)


### Features

* **typescript-plugin:** add Bun skills and commands ([3fff872](https://github.com/laurigates/claude-plugins/commit/3fff87290e7202630bd4b2aad2d4912eba027781))
* **typescript-plugin:** add bun-publishing skill and publish command ([89711e3](https://github.com/laurigates/claude-plugins/commit/89711e32c3ef842df8043f2916a3285b9fdb2730))


### Bug Fixes

* **typescript-plugin:** sync version with release-please manifest ([b090f91](https://github.com/laurigates/claude-plugins/commit/b090f917fb71c41fddd115a9792d938d115acf71))

## [1.1.1](https://github.com/laurigates/claude-plugins/compare/v1.1.0...v1.1.1) (2025-12-25)


### Bug Fixes

* **typescript-plugin:** sync version with release-please manifest ([b090f91](https://github.com/laurigates/claude-plugins/commit/b090f917fb71c41fddd115a9792d938d115acf71))

## [1.1.0](https://github.com/laurigates/claude-plugins/compare/v1.0.0...v1.1.0) (2025-12-23)


### Features

* **typescript-plugin:** add Bun skills and commands ([3fff872](https://github.com/laurigates/claude-plugins/commit/3fff87290e7202630bd4b2aad2d4912eba027781))
* **typescript-plugin:** add bun-publishing skill and publish command ([89711e3](https://github.com/laurigates/claude-plugins/commit/89711e32c3ef842df8043f2916a3285b9fdb2730))
