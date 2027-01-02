# Changelog

## [2.2.1](https://github.com/laurigates/claude-plugins/compare/macos-plugin-v2.2.0...macos-plugin-v2.2.1) (2027-01-02)


### Documentation

* **macos-plugin:** shorten two long skills ([577e5e0](https://github.com/laurigates/claude-plugins/commit/577e5e075cfa1f24f76e6974962d222addb635b0)), refs [#3992](https://github.com/laurigates/claude-plugins/issues/3992)

## [2.2.0](https://github.com/laurigates/claude-plugins/compare/macos-plugin-v2.1.1...macos-plugin-v2.2.0) (2026-12-23)


### Features

* **macos-plugin,linux-plugin:** pick disk cleanup targets from a multi-select, port troubleshooting to Linux ([7ab9471](https://github.com/laurigates/claude-plugins/commit/7ab947104d52e016d56d25b474e035ee073b102b)), closes [#4120](https://github.com/laurigates/claude-plugins/issues/4120) [#4143](https://github.com/laurigates/claude-plugins/issues/4143)

## [2.1.1](https://github.com/laurigates/claude-plugins/compare/macos-plugin-v2.1.0...macos-plugin-v2.1.1) (2026-12-23)


### Bug Fixes

* **macos-plugin:** correct the plugin content against current docs ([964715a](https://github.com/laurigates/claude-plugins/commit/964715a80e0750d6eb6c5204d0e110116e172d3b))

## [2.1.0](https://github.com/laurigates/claude-plugins/compare/macos-plugin-v2.0.4...macos-plugin-v2.1.0) (2026-12-22)


### Features

* **macos-plugin:** cover disk-usage gaps found in a cleanup session ([#4142](https://github.com/laurigates/claude-plugins/issues/4142)) ([7bc44cd](https://github.com/laurigates/claude-plugins/commit/7bc44cd90af359d4d7d404dd58f8406aa1b94068))

## [2.0.4](https://github.com/laurigates/claude-plugins/compare/macos-plugin-v2.0.3...macos-plugin-v2.0.4) (2026-12-05)


### Bug Fixes

* issue convergence round 2 (changelog reviews, verifier rollups, blueprint, configure, grants) ([#3983](https://github.com/laurigates/claude-plugins/issues/3983)) ([b4eb15b](https://github.com/laurigates/claude-plugins/commit/b4eb15b425ce1b60fdef1a1c941eef38789b06e5))

## [2.0.3](https://github.com/laurigates/claude-plugins/compare/macos-plugin-v2.0.2...macos-plugin-v2.0.3) (2026-11-30)


### Documentation

* **macos-plugin:** cover Option typing Unicode in tui-keybinding-debug ([#3923](https://github.com/laurigates/claude-plugins/issues/3923)) ([2e7b96a](https://github.com/laurigates/claude-plugins/commit/2e7b96a31abe93971d3b59ac1101fd9109b09504)), closes [#3912](https://github.com/laurigates/claude-plugins/issues/3912)

## [2.0.2](https://github.com/laurigates/claude-plugins/compare/macos-plugin-v2.0.1...macos-plugin-v2.0.2) (2026-11-24)


### Bug Fixes

* **scripts:** check plugin README links and fix the 15 dead ones ([#3790](https://github.com/laurigates/claude-plugins/issues/3790)) ([2442b2d](https://github.com/laurigates/claude-plugins/commit/2442b2d3fcd0c03a08cb47d135a0ecd60c1da0d8))

## [2.0.1](https://github.com/laurigates/claude-plugins/compare/macos-plugin-v2.0.0...macos-plugin-v2.0.1) (2026-11-16)


### Bug Fixes

* **repo:** narrow the bare Bash grant in 221 skills and lint full-shell grants ([#3670](https://github.com/laurigates/claude-plugins/issues/3670)) ([bc95ec9](https://github.com/laurigates/claude-plugins/commit/bc95ec96842b386f5c0ce2ff3e105fd5189c97b1))

## [2.0.0](https://github.com/laurigates/claude-plugins/compare/macos-plugin-v1.9.4...macos-plugin-v2.0.0) (2026-11-09)


### ⚠ BREAKING CHANGES

* **kitty-plugin:** macos-plugin:kitty-session-persistence is now kitty-plugin:kitty-session-persistence. Enable kitty-plugin to keep it.

### Features

* **kitty-plugin:** add kitty-plugin and move kitty-session-persistence into it ([#3538](https://github.com/laurigates/claude-plugins/issues/3538)) ([8696d3a](https://github.com/laurigates/claude-plugins/commit/8696d3aafc20731f0eece4cfe8b39761a83c2ac7))

## [1.9.4](https://github.com/laurigates/claude-plugins/compare/macos-plugin-v1.9.3...macos-plugin-v1.9.4) (2026-11-02)


### Documentation

* **macos-plugin:** point macos-disk-usage at linux-plugin:linux-disk-usage ([ab4dcfb](https://github.com/laurigates/claude-plugins/commit/ab4dcfb73968fb3456e7d2f37fbb21575803fcce))
* **macos-plugin:** shorten linux-disk-usage cross-reference ([e19ca2e](https://github.com/laurigates/claude-plugins/commit/e19ca2ef07876e0889ef614b533b6b3ffd2fff2f))

## [1.9.3](https://github.com/laurigates/claude-plugins/compare/macos-plugin-v1.9.2...macos-plugin-v1.9.3) (2026-10-18)


### Bug Fixes

* **macos-plugin:** scope disk-usage cleanup commands and catalog agent worktrees ([#3078](https://github.com/laurigates/claude-plugins/issues/3078)) ([66ab8e3](https://github.com/laurigates/claude-plugins/commit/66ab8e3037366d53e81684c3182e8df9ddfd7670))

## [1.9.2](https://github.com/laurigates/claude-plugins/compare/macos-plugin-v1.9.1...macos-plugin-v1.9.2) (2026-10-10)


### Performance

* **skills:** allow Haiku 5.5 within measured limits and run mechanical skills on it ([#3019](https://github.com/laurigates/claude-plugins/issues/3019)) ([21a20f2](https://github.com/laurigates/claude-plugins/commit/21a20f2c8157bdc22ed9ed2d9fb608c9d9136230))

## [1.9.1](https://github.com/laurigates/claude-plugins/compare/macos-plugin-v1.9.0...macos-plugin-v1.9.1) (2026-10-10)


### Bug Fixes

* **scripts:** sweep printf|echo "$var" | grep -q from every pipefail suite and widen lint Check 6 ([#2996](https://github.com/laurigates/claude-plugins/issues/2996)) ([32f124d](https://github.com/laurigates/claude-plugins/commit/32f124d41f428967305ef6beb564fd8ebc1f3279))

## [1.9.0](https://github.com/laurigates/claude-plugins/compare/macos-plugin-v1.8.1...macos-plugin-v1.9.0) (2026-10-07)


### Features

* promote licence-position and workflow-scale rules to skills ([#2860](https://github.com/laurigates/claude-plugins/issues/2860)) ([a6ec7d0](https://github.com/laurigates/claude-plugins/commit/a6ec7d0caefff29b6f46cc76e1c3f5bba064b5c6))


### Bug Fixes

* **macos-plugin:** report scaling efficiency instead of gating on it ([#2279](https://github.com/laurigates/claude-plugins/issues/2279)) ([86d1ff9](https://github.com/laurigates/claude-plugins/commit/86d1ff92591cff0b2357fefedc53e7f65c652252)), closes [#2183](https://github.com/laurigates/claude-plugins/issues/2183)


### Code Refactoring

* **skills:** move reference material out of oversized SKILL.md bodies ([#2919](https://github.com/laurigates/claude-plugins/issues/2919)) ([765f0a9](https://github.com/laurigates/claude-plugins/commit/765f0a99487f222a1b5ea18f0fa5f001b2d435b4))


### Documentation

* **macos-plugin:** correct du guidance for copy-on-write clones ([#2270](https://github.com/laurigates/claude-plugins/issues/2270)) ([194e7da](https://github.com/laurigates/claude-plugins/commit/194e7da4191e6cda120dbeb70d005fb8a312715f))

## [1.8.1](https://github.com/laurigates/claude-plugins/compare/macos-plugin-v1.8.0...macos-plugin-v1.8.1) (2026-10-07)


### Code Refactoring

* **skills:** move reference material out of oversized SKILL.md bodies ([#2919](https://github.com/laurigates/claude-plugins/issues/2919)) ([765f0a9](https://github.com/laurigates/claude-plugins/commit/765f0a99487f222a1b5ea18f0fa5f001b2d435b4))

## [1.8.0](https://github.com/laurigates/claude-plugins/compare/macos-plugin-v1.7.2...macos-plugin-v1.8.0) (2026-09-29)


### Features

* promote licence-position and workflow-scale rules to skills ([#2860](https://github.com/laurigates/claude-plugins/issues/2860)) ([a6ec7d0](https://github.com/laurigates/claude-plugins/commit/a6ec7d0caefff29b6f46cc76e1c3f5bba064b5c6))

## [1.7.2](https://github.com/laurigates/claude-plugins/compare/macos-plugin-v1.7.1...macos-plugin-v1.7.2) (2026-08-07)


### Bug Fixes

* **macos-plugin:** report scaling efficiency instead of gating on it ([#2279](https://github.com/laurigates/claude-plugins/issues/2279)) ([86d1ff9](https://github.com/laurigates/claude-plugins/commit/86d1ff92591cff0b2357fefedc53e7f65c652252)), closes [#2183](https://github.com/laurigates/claude-plugins/issues/2183)

## [1.7.1](https://github.com/laurigates/claude-plugins/compare/macos-plugin-v1.7.0...macos-plugin-v1.7.1) (2026-08-05)


### Documentation

* **macos-plugin:** correct du guidance for copy-on-write clones ([#2270](https://github.com/laurigates/claude-plugins/issues/2270)) ([194e7da](https://github.com/laurigates/claude-plugins/commit/194e7da4191e6cda120dbeb70d005fb8a312715f))

## [1.7.0](https://github.com/laurigates/claude-plugins/compare/macos-plugin-v1.6.1...macos-plugin-v1.7.0) (2026-07-18)


### Features

* **macos-disk-usage:** add usual-suspects fast-path scan ([#2100](https://github.com/laurigates/claude-plugins/issues/2100)) ([a6b03b2](https://github.com/laurigates/claude-plugins/commit/a6b03b2f7da1ea672dbd5ac40ad4c58f5ed66939))

## [1.6.1](https://github.com/laurigates/claude-plugins/compare/macos-plugin-v1.6.0...macos-plugin-v1.6.1) (2026-07-12)


### Bug Fixes

* **macos-plugin:** correct invalid du flags, document dust JSON output ([#2040](https://github.com/laurigates/claude-plugins/issues/2040)) ([14cf8ae](https://github.com/laurigates/claude-plugins/commit/14cf8ae75fcf609bccd07b42c83f4e38db47d219))

## [1.6.0](https://github.com/laurigates/claude-plugins/compare/macos-plugin-v1.5.0...macos-plugin-v1.6.0) (2026-07-05)


### Features

* **macos-plugin:** add tui-keybinding-debug skill ([#1984](https://github.com/laurigates/claude-plugins/issues/1984)) ([4c586d5](https://github.com/laurigates/claude-plugins/commit/4c586d56aa3ad40a6350251b0808558e869bce7d)), closes [#1965](https://github.com/laurigates/claude-plugins/issues/1965)

## [1.5.0](https://github.com/laurigates/claude-plugins/compare/macos-plugin-v1.4.0...macos-plugin-v1.5.0) (2026-07-03)


### Features

* **macos-plugin:** add macos-performance-benchmark skill ([#1912](https://github.com/laurigates/claude-plugins/issues/1912)) ([bf165ed](https://github.com/laurigates/claude-plugins/commit/bf165ed79ad2c9423b77e96a5fe0d66d179605fa))

## [1.4.0](https://github.com/laurigates/claude-plugins/compare/macos-plugin-v1.3.0...macos-plugin-v1.4.0) (2026-06-30)


### Features

* **macos-plugin:** add macos-performance-triage skill ([#1888](https://github.com/laurigates/claude-plugins/issues/1888)) ([8973142](https://github.com/laurigates/claude-plugins/commit/89731423ecb0df7962af3fc7544896d778751ffa))

## [1.3.0](https://github.com/laurigates/claude-plugins/compare/macos-plugin-v1.2.2...macos-plugin-v1.3.0) (2026-06-22)


### Features

* **macos-plugin:** add disk-usage / space-recovery skill ([#1741](https://github.com/laurigates/claude-plugins/issues/1741)) ([4578f57](https://github.com/laurigates/claude-plugins/commit/4578f578c74fdbed55094bacfbc0ef348e47da84))

## [1.2.2](https://github.com/laurigates/claude-plugins/compare/macos-plugin-v1.2.1...macos-plugin-v1.2.2) (2026-06-13)


### Bug Fixes

* **skills:** rename 45 skill.md files to canonical SKILL.md ([#1608](https://github.com/laurigates/claude-plugins/issues/1608)) ([786b701](https://github.com/laurigates/claude-plugins/commit/786b701ee78134e31251f8c69dc58c34e4ccbb14))

## [1.2.1](https://github.com/laurigates/claude-plugins/compare/macos-plugin-v1.2.0...macos-plugin-v1.2.1) (2026-06-10)


### Code Refactoring

* **macos-plugin:** extract macos-incident-postmortem procedure to scripts + regression test ([#1565](https://github.com/laurigates/claude-plugins/issues/1565)) ([25f54f6](https://github.com/laurigates/claude-plugins/commit/25f54f600981bc76ce8cad1de9d5350d79c83633))

## [1.2.0](https://github.com/laurigates/claude-plugins/compare/macos-plugin-v1.1.2...macos-plugin-v1.2.0) (2026-06-03)


### Features

* **macos-plugin:** add endpoint-security-cpu skill ([#1486](https://github.com/laurigates/claude-plugins/issues/1486)) ([9b6293f](https://github.com/laurigates/claude-plugins/commit/9b6293f0cfe8c3431c0be918c82e9853659dbd2f))

## [1.1.2](https://github.com/laurigates/claude-plugins/compare/macos-plugin-v1.1.1...macos-plugin-v1.1.2) (2026-05-14)


### Code Refactoring

* **macos-plugin:** further tighten description under 180 chars ([0c7677e](https://github.com/laurigates/claude-plugins/commit/0c7677eb78927b1c8688ec4ef8b2a6c9801ae069))
* **macos-plugin:** tighten skill descriptions (continuation) ([1623157](https://github.com/laurigates/claude-plugins/commit/162315721e5a6e0e78dfe01c8a5f318882f39d2f))
* **macos-plugin:** tighten skill descriptions for listing budget ([658b239](https://github.com/laurigates/claude-plugins/commit/658b2399f08e2149a8fd98057e4a83a77e371f3a))

## [1.1.1](https://github.com/laurigates/claude-plugins/compare/macos-plugin-v1.1.0...macos-plugin-v1.1.1) (2026-05-09)


### Documentation

* trim oversized SKILL.md descriptions across 41 plugins ([#1265](https://github.com/laurigates/claude-plugins/issues/1265)) ([e13d9f4](https://github.com/laurigates/claude-plugins/commit/e13d9f46a010559082c6d5eb61b0cb891843bf97))

## [1.1.0](https://github.com/laurigates/claude-plugins/compare/macos-plugin-v1.0.0...macos-plugin-v1.1.0) (2026-05-04)


### Features

* **macos-plugin:** add macOS-specific dev environment plugin ([#1227](https://github.com/laurigates/claude-plugins/issues/1227)) ([9b6ca2e](https://github.com/laurigates/claude-plugins/commit/9b6ca2e4a0b304a5d7beaf8261a75e1a022bed43)), closes [#1108](https://github.com/laurigates/claude-plugins/issues/1108)
