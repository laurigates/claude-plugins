# Changelog

## [1.16.9](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.16.8...documentation-plugin-v1.16.9) (2026-12-26)


### Bug Fixes

* **evaluate-plugin:** correct the model comparison and record its result ([#4254](https://github.com/laurigates/claude-plugins/issues/4254)) ([1173771](https://github.com/laurigates/claude-plugins/commit/1173771bd754dad9435d9894644d71c1f737d93b))

## [1.16.8](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.16.7...documentation-plugin-v1.16.8) (2026-12-23)


### Bug Fixes

* **documentation-plugin:** close gaps in the chained-add leak check ([97a9c5a](https://github.com/laurigates/claude-plugins/commit/97a9c5a83cde9fd5b36f676edc78e1c7a2874398)), closes [#4072](https://github.com/laurigates/claude-plugins/issues/4072)
* **documentation-plugin:** leak gate reads files a chained add -f stages ([b6b3e99](https://github.com/laurigates/claude-plugins/commit/b6b3e991a789949fb0bb4b005c69911fea6c873d)), closes [#4072](https://github.com/laurigates/claude-plugins/issues/4072)
* **documentation-plugin:** read what a chained git add stages in one pass ([44a4130](https://github.com/laurigates/claude-plugins/commit/44a4130df401ead9e045b9c6b64e82f12bab5063)), closes [#4072](https://github.com/laurigates/claude-plugins/issues/4072)
* **hooks-plugin:** keep reading after a case pattern in a substitution ([6985043](https://github.com/laurigates/claude-plugins/commit/698504358060d49ea2df5e2f2c277b5fe85e1c83)), closes [#4072](https://github.com/laurigates/claude-plugins/issues/4072)
* **hooks-plugin:** see git add behind a dynamic assignment and backticks ([13f4417](https://github.com/laurigates/claude-plugins/commit/13f4417be930a5dd1a517610733d3b8ffb73d29f)), closes [#4072](https://github.com/laurigates/claude-plugins/issues/4072)
* **hooks-plugin:** stop blocking chained git add and commit ([c97b817](https://github.com/laurigates/claude-plugins/commit/c97b817ea73469c8531297550cfaa93a69b43f6c)), closes [#4072](https://github.com/laurigates/claude-plugins/issues/4072)

## [1.16.7](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.16.6...documentation-plugin-v1.16.7) (2026-12-23)


### Bug Fixes

* **documentation-plugin:** correct the plugin content against current docs ([72300ac](https://github.com/laurigates/claude-plugins/commit/72300acc10a9696aad497b3cd4555f590491dc1c))

## [1.16.6](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.16.5...documentation-plugin-v1.16.6) (2026-12-22)


### Bug Fixes

* **documentation-plugin:** repair the LaTeX templates that did not compile ([c74ceb2](https://github.com/laurigates/claude-plugins/commit/c74ceb2834d90e132d6ade01e987ba64f075f38e)), closes [#2738](https://github.com/laurigates/claude-plugins/issues/2738)

## [1.16.5](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.16.4...documentation-plugin-v1.16.5) (2026-12-18)


### Bug Fixes

* **documentation-plugin:** read whole heredoc delimiter in the public-repo leak gate ([#4097](https://github.com/laurigates/claude-plugins/issues/4097)) ([d6b071e](https://github.com/laurigates/claude-plugins/commit/d6b071e13459e63a2baead074d7c78974f4b278b)), closes [#4067](https://github.com/laurigates/claude-plugins/issues/4067)

## [1.16.4](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.16.3...documentation-plugin-v1.16.4) (2026-12-13)


### Bug Fixes

* **documentation-plugin:** scrub redirect targets in the public-repo leak gate ([#4044](https://github.com/laurigates/claude-plugins/issues/4044)) ([a09fdf0](https://github.com/laurigates/claude-plugins/commit/a09fdf0180a18133106cc90faf2a29227cc837c0))

## [1.16.3](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.16.2...documentation-plugin-v1.16.3) (2026-12-05)


### Bug Fixes

* issue convergence round 2 (changelog reviews, verifier rollups, blueprint, configure, grants) ([#3983](https://github.com/laurigates/claude-plugins/issues/3983)) ([b4eb15b](https://github.com/laurigates/claude-plugins/commit/b4eb15b425ce1b60fdef1a1c941eef38789b06e5))

## [1.16.2](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.16.1...documentation-plugin-v1.16.2) (2026-11-27)


### Bug Fixes

* **documentation-plugin:** load the public-repo leak gate hooks ([0c428c4](https://github.com/laurigates/claude-plugins/commit/0c428c41c208a40b04932b7f166989aa4cb573fe)), closes [#3794](https://github.com/laurigates/claude-plugins/issues/3794)

## [1.16.1](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.16.0...documentation-plugin-v1.16.1) (2026-11-16)


### Bug Fixes

* **repo:** narrow the bare Bash grant in 221 skills and lint full-shell grants ([#3670](https://github.com/laurigates/claude-plugins/issues/3670)) ([bc95ec9](https://github.com/laurigates/claude-plugins/commit/bc95ec96842b386f5c0ce2ff3e105fd5189c97b1))

## [1.16.0](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.15.1...documentation-plugin-v1.16.0) (2026-11-09)


### Features

* **documentation-plugin:** add docs-reference-check dangling doc-reference gate ([88fd82d](https://github.com/laurigates/claude-plugins/commit/88fd82da96f8363f00daee445051045dfdf7c2a3))

## [1.15.1](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.15.0...documentation-plugin-v1.15.1) (2026-11-07)


### Documentation

* **documentation-plugin:** add lore.kernel.org thread-mbox fallback to docs-fetch-fallbacks ([#3472](https://github.com/laurigates/claude-plugins/issues/3472)) ([805d1c4](https://github.com/laurigates/claude-plugins/commit/805d1c44db73a0c108b03ffd4100e9d52195d26c)), closes [#3465](https://github.com/laurigates/claude-plugins/issues/3465)

## [1.15.0](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.14.0...documentation-plugin-v1.15.0) (2026-11-07)


### Features

* **testing-plugin,documentation-plugin,code-quality-plugin:** promote comfyui-nodes measurement rules to skills ([#3476](https://github.com/laurigates/claude-plugins/issues/3476)) ([03293ef](https://github.com/laurigates/claude-plugins/commit/03293efee8a22bfc2a530de315a171602196310a))

## [1.14.0](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.13.4...documentation-plugin-v1.14.0) (2026-10-29)


### Features

* **documentation-plugin:** gate public-repo leaks at the write, keyed on destination visibility ([#3226](https://github.com/laurigates/claude-plugins/issues/3226)) ([8c000be](https://github.com/laurigates/claude-plugins/commit/8c000be5a9332ced22e21c843f16882d68c0bd59))

## [1.13.4](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.13.3...documentation-plugin-v1.13.4) (2026-10-29)


### Bug Fixes

* **documentation-plugin:** stop GCP project-number pattern matching decimal fractions ([#3274](https://github.com/laurigates/claude-plugins/issues/3274)) ([db83857](https://github.com/laurigates/claude-plugins/commit/db838575702fe0c60ad26a408fadd67ca8dac3e7)), closes [#3272](https://github.com/laurigates/claude-plugins/issues/3272)

## [1.13.3](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.13.2...documentation-plugin-v1.13.3) (2026-10-10)


### Bug Fixes

* **documentation-plugin:** scan dot-directories and keep #-prefixed names in check-public-export ([#2979](https://github.com/laurigates/claude-plugins/issues/2979)) ([322048f](https://github.com/laurigates/claude-plugins/commit/322048f9374ef04eaca1b8d710dc5307aadded4d))

## [1.13.2](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.13.1...documentation-plugin-v1.13.2) (2026-10-10)


### Documentation

* **skills:** point Context-block references at the Context anchor and lower the positional baseline ([#2973](https://github.com/laurigates/claude-plugins/issues/2973)) ([921b3be](https://github.com/laurigates/claude-plugins/commit/921b3be483a0e8f5cc709dc0369eb659b599bbeb))

## [1.13.1](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.13.0...documentation-plugin-v1.13.1) (2026-10-07)


### Bug Fixes

* **skills:** resolve slash commands and read references/ sidecars in content guards ([#2945](https://github.com/laurigates/claude-plugins/issues/2945)) ([3057350](https://github.com/laurigates/claude-plugins/commit/305735016549ce5c66f5b4b9803c61bfec46ec75))

## [1.13.0](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.12.0...documentation-plugin-v1.13.0) (2026-10-01)


### Features

* **documentation-plugin:** add three export-sanitization lessons ([#2864](https://github.com/laurigates/claude-plugins/issues/2864)) ([f8ec3c6](https://github.com/laurigates/claude-plugins/commit/f8ec3c68be87ad30a765b14606b7c47cc4150191))

## [1.12.0](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.11.2...documentation-plugin-v1.12.0) (2026-09-24)


### Features

* **documentation-plugin:** add public-export-sanitization; fold generic lessons into seven skills ([#2810](https://github.com/laurigates/claude-plugins/issues/2810)) ([b82ba11](https://github.com/laurigates/claude-plugins/commit/b82ba11afcb46a9055e6d83ca9a0d3da110d2068))

## [1.11.2](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.11.1...documentation-plugin-v1.11.2) (2026-08-23)


### Documentation

* **documentation-plugin:** add the empty-SPA case to docs-fetch-fallbacks ([#2481](https://github.com/laurigates/claude-plugins/issues/2481)) ([5cb22b6](https://github.com/laurigates/claude-plugins/commit/5cb22b649f374217178da43480c4de6d210462dc))

## [1.11.1](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.11.0...documentation-plugin-v1.11.1) (2026-08-22)


### Documentation

* fix catalog drift after [#2450](https://github.com/laurigates/claude-plugins/issues/2450) and gate it in check-docs-index ([f5e000c](https://github.com/laurigates/claude-plugins/commit/f5e000c8e8532edc0ec0456b594bae753a9e447c)), closes [#2453](https://github.com/laurigates/claude-plugins/issues/2453)

## [1.11.0](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.10.1...documentation-plugin-v1.11.0) (2026-08-20)


### Features

* **documentation-plugin:** add three skills promoted from always-loaded user rules ([7d03a70](https://github.com/laurigates/claude-plugins/commit/7d03a707715d0e65336a3cbb0224569de1801590)), closes [#353](https://github.com/laurigates/claude-plugins/issues/353)


### Documentation

* **documentation-plugin:** trim docs-verify-machine-facts description under the 200-char band ([71d7a9c](https://github.com/laurigates/claude-plugins/commit/71d7a9c65999ae6f21d5c9b84d2003d39448c3ed))

## [1.10.1](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.10.0...documentation-plugin-v1.10.1) (2026-07-28)


### Bug Fixes

* **testing-plugin:** route test-analyze to agent types that exist ([#2196](https://github.com/laurigates/claude-plugins/issues/2196)) ([3f586bf](https://github.com/laurigates/claude-plugins/commit/3f586bf05306968e4edde675c2d47e898e65e546)), closes [#2170](https://github.com/laurigates/claude-plugins/issues/2170) [#2174](https://github.com/laurigates/claude-plugins/issues/2174)

## [1.10.0](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.9.0...documentation-plugin-v1.10.0) (2026-07-05)


### Features

* **repo:** roll out context: fork to single-subagent skills ([#1971](https://github.com/laurigates/claude-plugins/issues/1971)) ([2dfa3a2](https://github.com/laurigates/claude-plugins/commit/2dfa3a239656c688ad55e9b12bd2857bfad63a9b))

## [1.9.0](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.8.4...documentation-plugin-v1.9.0) (2026-06-18)


### Features

* **scripts:** context-command execution harness + sweep 122 fragile Context commands ([#1690](https://github.com/laurigates/claude-plugins/issues/1690)) ([609342f](https://github.com/laurigates/claude-plugins/commit/609342f2c5b6b5f2ee555f83dbac1f5f3dd1f93d))

## [1.8.4](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.8.3...documentation-plugin-v1.8.4) (2026-05-14)


### Code Refactoring

* **documentation-plugin:** further tighten descriptions under 180 chars ([0261724](https://github.com/laurigates/claude-plugins/commit/02617244a671dff94853dd1cad90f3aa829df908))
* **documentation-plugin:** tighten skill descriptions for listing budget ([ca4f0b3](https://github.com/laurigates/claude-plugins/commit/ca4f0b380745e79cd7f6fe361561869b3d895c3f))

## [1.8.3](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.8.2...documentation-plugin-v1.8.3) (2026-05-09)


### Documentation

* trim oversized SKILL.md descriptions across 41 plugins ([#1265](https://github.com/laurigates/claude-plugins/issues/1265)) ([e13d9f4](https://github.com/laurigates/claude-plugins/commit/e13d9f46a010559082c6d5eb61b0cb891843bf97))

## [1.8.2](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.8.1...documentation-plugin-v1.8.2) (2026-05-06)


### Bug Fixes

* **plugins:** quote args/argument-hint values to fix skill autocomplete ([#1254](https://github.com/laurigates/claude-plugins/issues/1254)) ([1874cff](https://github.com/laurigates/claude-plugins/commit/1874cfff8b724819bea6d9604b654cadf10b8038))

## [1.8.1](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.8.0...documentation-plugin-v1.8.1) (2026-04-25)


### Documentation

* **documentation-plugin:** standardise When to Use tables ([#1187](https://github.com/laurigates/claude-plugins/issues/1187)) ([d4ad41c](https://github.com/laurigates/claude-plugins/commit/d4ad41cef796a0046480d98a85b1a13a90ac6f3a)), closes [#1156](https://github.com/laurigates/claude-plugins/issues/1156)

## [1.8.0](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.7.2...documentation-plugin-v1.8.0) (2026-04-19)


### Features

* make skills discoverable by Claude's auto-invocation ([#1090](https://github.com/laurigates/claude-plugins/issues/1090)) ([cded1da](https://github.com/laurigates/claude-plugins/commit/cded1da1ebaf350cba1285b58ecadbbaa0eb01f6))

## [1.7.2](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.7.1...documentation-plugin-v1.7.2) (2026-04-08)


### Bug Fixes

* **blueprint-plugin:** remove model field from skills and fix invocation syntax ([#1007](https://github.com/laurigates/claude-plugins/issues/1007)) ([42e1e5b](https://github.com/laurigates/claude-plugins/commit/42e1e5b6c73d43e5de4b27cdee16e316de44d4c0))

## [1.7.1](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.7.0...documentation-plugin-v1.7.1) (2026-03-25)


### Bug Fixes

* remove context: fork from all plugin skills to fix rate limit errors ([#981](https://github.com/laurigates/claude-plugins/issues/981)) ([56a90b1](https://github.com/laurigates/claude-plugins/commit/56a90b1464a9b1233a8bdb3d0716f1673bc70ad3))

## [1.7.0](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.6.1...documentation-plugin-v1.7.0) (2026-03-09)


### Features

* **rules:** update rules for Claude Code 2.1.63-2.1.71 changes ([#917](https://github.com/laurigates/claude-plugins/issues/917)) ([20341e8](https://github.com/laurigates/claude-plugins/commit/20341e871fe7e91eb79d51aa02ad7bc9003a93e1))

## [1.6.1](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.6.0...documentation-plugin-v1.6.1) (2026-03-01)


### Bug Fixes

* replace test -f/-d with find in context commands ([#850](https://github.com/laurigates/claude-plugins/issues/850)) ([a236ac8](https://github.com/laurigates/claude-plugins/commit/a236ac80ab81ce37878268b2ad76f7ad6d4aa5fb))

## [1.6.0](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.5.0...documentation-plugin-v1.6.0) (2026-02-27)


### Features

* add `context: fork` guidance and apply to verbose skills ([#833](https://github.com/laurigates/claude-plugins/issues/833)) ([cced641](https://github.com/laurigates/claude-plugins/commit/cced641a953953b97f37528960782cacd75dbcab))
* **skills:** add context: fork to verbose autonomous skills ([cced641](https://github.com/laurigates/claude-plugins/commit/cced641a953953b97f37528960782cacd75dbcab))

## [1.5.0](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.4.3...documentation-plugin-v1.5.0) (2026-02-27)


### Features

* add metadata fields to skill definitions across all plugins ([#828](https://github.com/laurigates/claude-plugins/issues/828)) ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))
* add skill invocation control via user-invocable and disable-model-invocation frontmatter ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))

## [1.4.3](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.4.2...documentation-plugin-v1.4.3) (2026-02-25)


### Bug Fixes

* **skills:** add missing args field to 57 skills with argument-hint ([#812](https://github.com/laurigates/claude-plugins/issues/812)) ([f670423](https://github.com/laurigates/claude-plugins/commit/f670423777d3d0e4edf52a1594ad82efaa13793e)), closes [#805](https://github.com/laurigates/claude-plugins/issues/805)

## [1.4.2](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.4.1...documentation-plugin-v1.4.2) (2026-02-23)


### Bug Fixes

* remove 2&gt;/dev/null from context commands across all plugins ([#792](https://github.com/laurigates/claude-plugins/issues/792)) ([c72e67e](https://github.com/laurigates/claude-plugins/commit/c72e67ee37e809449f0e6282c48fac01363a59fd))

## [1.4.1](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.4.0...documentation-plugin-v1.4.1) (2026-02-20)


### Code Refactoring

* consolidate skill documentation and remove reference files ([#758](https://github.com/laurigates/claude-plugins/issues/758)) ([3d1e8cc](https://github.com/laurigates/claude-plugins/commit/3d1e8ccd9becba5faec5b1df1fa06f410eca7437))

## [1.4.0](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.3.1...documentation-plugin-v1.4.0) (2026-02-18)


### Features

* introduce three-tier model palette (opus/sonnet/haiku) ([#709](https://github.com/laurigates/claude-plugins/issues/709)) ([2c1e9cc](https://github.com/laurigates/claude-plugins/commit/2c1e9ccff5d48c2b426beac5b3b38cd4576c79a0))

## [1.3.1](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.3.0...documentation-plugin-v1.3.1) (2026-02-15)


### Bug Fixes

* remove pipe/ls operators from context commands and add CI linting ([#653](https://github.com/laurigates/claude-plugins/issues/653)) ([7a01eef](https://github.com/laurigates/claude-plugins/commit/7a01eef21495ed6243277fbaa88082b7ecabc793))

## [1.3.0](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.2.2...documentation-plugin-v1.3.0) (2026-02-09)


### Features

* **blueprint-plugin,documentation-plugin:** adapt skills to Claude Code auto memory and [@import](https://github.com/import) features ([f18e27b](https://github.com/laurigates/claude-plugins/commit/f18e27bb0b2261e2a829659b919ee0f5f4fb1a4e))

## [1.2.2](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.2.1...documentation-plugin-v1.2.2) (2026-02-08)


### Bug Fixes

* update skill review dates to trigger release sync ([#489](https://github.com/laurigates/claude-plugins/issues/489)) ([ca20d06](https://github.com/laurigates/claude-plugins/commit/ca20d0667baaa31dfa805c7dc775a1828c515223))

## [1.2.1](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.2.0...documentation-plugin-v1.2.1) (2026-02-05)


### Bug Fixes

* replace ls -la with find in context commands to prevent false errors ([de8ce95](https://github.com/laurigates/claude-plugins/commit/de8ce954b4095b6c46e9326588b3fe632e87bffb))

## [1.2.0](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.1.2...documentation-plugin-v1.2.0) (2026-02-03)


### Features

* Add args and argument-hint parameters to commands ([6f7958e](https://github.com/laurigates/claude-plugins/commit/6f7958e78ba39b91e6d1e918935d58ae7ad376aa))

## [1.1.2](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.1.1...documentation-plugin-v1.1.2) (2026-02-03)


### Bug Fixes

* remove shell operators from context commands in multiple plugins ([#326](https://github.com/laurigates/claude-plugins/issues/326)) ([b028f73](https://github.com/laurigates/claude-plugins/commit/b028f7385f66f8f063a95874840c51e553694205))

## [1.1.2](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.1.1...documentation-plugin-v1.1.2) (2026-02-03)


### Bug Fixes

* remove shell operators from context commands in multiple plugins ([#326](https://github.com/laurigates/claude-plugins/issues/326)) ([b028f73](https://github.com/laurigates/claude-plugins/commit/b028f7385f66f8f063a95874840c51e553694205))

## [1.1.1](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.1.0...documentation-plugin-v1.1.1) (2026-01-25)


### Bug Fixes

* rename marketplace from 'lgates-claude-plugins' to 'laurigates-plugins' ([#195](https://github.com/laurigates/claude-plugins/issues/195)) ([4310935](https://github.com/laurigates/claude-plugins/commit/43109350d121f9c0749af86461daef9849eea133))

## [1.1.1](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.1.0...documentation-plugin-v1.1.1) (2026-01-25)


### Bug Fixes

* rename marketplace from 'lgates-claude-plugins' to 'laurigates-plugins' ([#195](https://github.com/laurigates/claude-plugins/issues/195)) ([4310935](https://github.com/laurigates/claude-plugins/commit/43109350d121f9c0749af86461daef9849eea133))

## [1.1.0](https://github.com/laurigates/claude-plugins/compare/documentation-plugin-v1.0.0...documentation-plugin-v1.1.0) (2026-01-22)


### Features

* add model specification to all skills and commands ([#131](https://github.com/laurigates/claude-plugins/issues/131)) ([81f2961](https://github.com/laurigates/claude-plugins/commit/81f296155b50864b8b1687b9eb18a9c2cbb08791))
