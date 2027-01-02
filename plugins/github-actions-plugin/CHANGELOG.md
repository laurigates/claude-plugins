# Changelog

## [3.0.0](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v2.1.2...github-actions-plugin-v3.0.0) (2027-01-02)


### ⚠ BREAKING CHANGES

* **github-actions-plugin:** the skill github-actions-auth-security is gone. Use github-actions-claude-auth or github-actions-hardening.

### Features

* **github-actions-plugin:** split auth and hardening into two skills ([f087a5b](https://github.com/laurigates/claude-plugins/commit/f087a5b63d568cfdae26a3ff8f673716bf6de552)), refs [#3992](https://github.com/laurigates/claude-plugins/issues/3992)


### Documentation

* **github-actions-plugin:** shorten three long skills ([7abf766](https://github.com/laurigates/claude-plugins/commit/7abf76648c6e3043a87c9d615bd9e1a5a03aabfd)), refs [#3992](https://github.com/laurigates/claude-plugins/issues/3992)
* shorten two skill descriptions to 200 characters ([52666c7](https://github.com/laurigates/claude-plugins/commit/52666c716619405dc65add2ade679f799337cfa0)), refs [#3992](https://github.com/laurigates/claude-plugins/issues/3992)

## [2.1.2](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v2.1.1...github-actions-plugin-v2.1.2) (2026-12-31)


### Bug Fixes

* **github-actions-plugin:** wait for a required check before a --required watch ([#4273](https://github.com/laurigates/claude-plugins/issues/4273)) ([74231f3](https://github.com/laurigates/claude-plugins/commit/74231f307f40720ae787cee8e7e504f86749a02b))

## [2.1.1](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v2.1.0...github-actions-plugin-v2.1.1) (2026-12-31)


### Bug Fixes

* stop routing to skills that are being removed ([db5fbf2](https://github.com/laurigates/claude-plugins/commit/db5fbf247c0f1e340f7a129e6048e7bd087bf2cd))


### Documentation

* name alternatives without showing commands the skills cannot run ([076543e](https://github.com/laurigates/claude-plugins/commit/076543e518eb199af347358a2ca368cb41ef1717))

## [2.1.0](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v2.0.3...github-actions-plugin-v2.1.0) (2026-12-24)


### Features

* **git-plugin:** cover pull conflicts, PR reviews by a named model and upstream issues ([#4209](https://github.com/laurigates/claude-plugins/issues/4209)) ([ee5d233](https://github.com/laurigates/claude-plugins/commit/ee5d2336e4f6e064ea2bc5eacdf3d3a32f1776a4))
* **git-plugin:** release-follow takes a merged PR to its public artifact ([#4194](https://github.com/laurigates/claude-plugins/issues/4194)) ([c42baae](https://github.com/laurigates/claude-plugins/commit/c42baae63721166749451ce41022c2726443ed54))

## [2.0.3](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v2.0.2...github-actions-plugin-v2.0.3) (2026-12-24)


### Bug Fixes

* **github-actions-plugin:** pass --allowedTools as one value in examples ([5e067b0](https://github.com/laurigates/claude-plugins/commit/5e067b06f97f010212c544713aadf187c56f4784)), refs [#4020](https://github.com/laurigates/claude-plugins/issues/4020)

## [2.0.2](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v2.0.1...github-actions-plugin-v2.0.2) (2026-12-23)


### Bug Fixes

* **github-actions-plugin:** correct the plugin content against current docs ([1b7ed16](https://github.com/laurigates/claude-plugins/commit/1b7ed161edd0d3fb6f4af06031c93028cccdac21))

## [2.0.1](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v2.0.0...github-actions-plugin-v2.0.1) (2026-12-20)


### Documentation

* **github-actions-plugin:** read per-repo billing net only from per-month calls ([#4125](https://github.com/laurigates/claude-plugins/issues/4125)) ([3335a04](https://github.com/laurigates/claude-plugins/commit/3335a040938c4c18b5cc942a6bef953e2fe9109c))

## [2.0.0](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.13.12...github-actions-plugin-v2.0.0) (2026-12-07)


### ⚠ BREAKING CHANGES

* **github-actions-plugin:** github-social-preview and github-issue-search are now in git-plugin (git-plugin:github-social-preview, git-plugin:github-issue-search). Install git-plugin to keep using them.

### Features

* **github-actions-plugin:** move github-social-preview and github-issue-search to git-plugin ([520d2f3](https://github.com/laurigates/claude-plugins/commit/520d2f3b1f163000255cb2671518512cd40a319d)), closes [#3899](https://github.com/laurigates/claude-plugins/issues/3899)

## [1.13.12](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.13.11...github-actions-plugin-v1.13.12) (2026-12-05)


### Bug Fixes

* issue convergence round 2 (changelog reviews, verifier rollups, blueprint, configure, grants) ([#3983](https://github.com/laurigates/claude-plugins/issues/3983)) ([b4eb15b](https://github.com/laurigates/claude-plugins/commit/b4eb15b425ce1b60fdef1a1c941eef38789b06e5))

## [1.13.11](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.13.10...github-actions-plugin-v1.13.11) (2026-11-29)


### Code Refactoring

* **git-plugin:** move misplaced GitHub skills between git and actions plugins ([#3899](https://github.com/laurigates/claude-plugins/issues/3899)) ([71a33ca](https://github.com/laurigates/claude-plugins/commit/71a33cad09774727a29fa98c154e6c1618351984))

## [1.13.10](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.13.9...github-actions-plugin-v1.13.10) (2026-11-27)


### Documentation

* **git-plugin:** add merge-over-red triage to git-merge-hazards ([992afd2](https://github.com/laurigates/claude-plugins/commit/992afd25bcd4007c157a7a2439cb47924bdb3206)), closes [#3844](https://github.com/laurigates/claude-plugins/issues/3844)
* **git-plugin:** keep two SKILL.md bodies under their 10,000-char pins ([8abae2e](https://github.com/laurigates/claude-plugins/commit/8abae2e0192dd40655ab965bea44638d7e043891)), closes [#3844](https://github.com/laurigates/claude-plugins/issues/3844) [#3841](https://github.com/laurigates/claude-plugins/issues/3841)
* **github-actions-plugin:** verify PyPI releases via the simple index ([be691b0](https://github.com/laurigates/claude-plugins/commit/be691b0cff882900183ccb96368f498633689c38)), closes [#3847](https://github.com/laurigates/claude-plugins/issues/3847)

## [1.13.9](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.13.8...github-actions-plugin-v1.13.9) (2026-11-26)


### Documentation

* inject workstation secrets per command instead of exporting them ([#3862](https://github.com/laurigates/claude-plugins/issues/3862)) ([30f6b89](https://github.com/laurigates/claude-plugins/commit/30f6b89ebef673a90b0316d0429d6279c5296834))

## [1.13.8](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.13.7...github-actions-plugin-v1.13.8) (2026-11-16)


### Bug Fixes

* **repo:** narrow the bare Bash grant in 221 skills and lint full-shell grants ([#3670](https://github.com/laurigates/claude-plugins/issues/3670)) ([bc95ec9](https://github.com/laurigates/claude-plugins/commit/bc95ec96842b386f5c0ce2ff3e105fd5189c97b1))

## [1.13.7](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.13.6...github-actions-plugin-v1.13.7) (2026-11-11)


### Documentation

* **github-actions-plugin:** tell an upstream DNS outage from a runner fault ([#3620](https://github.com/laurigates/claude-plugins/issues/3620)) ([32aa796](https://github.com/laurigates/claude-plugins/commit/32aa796202e1f74c63ae44206015b760e433ee98))

## [1.13.6](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.13.5...github-actions-plugin-v1.13.6) (2026-11-11)


### Documentation

* **github-actions-plugin:** document concurrency and re-run traps for event-triggered runs ([#3596](https://github.com/laurigates/claude-plugins/issues/3596)) ([1e32305](https://github.com/laurigates/claude-plugins/commit/1e32305e5ff7f67d3d4183cc49546934bd68e8b1))

## [1.13.5](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.13.4...github-actions-plugin-v1.13.5) (2026-10-29)


### Documentation

* **github-actions-plugin:** budget hard stop signature and budgets API ([#3258](https://github.com/laurigates/claude-plugins/issues/3258)) ([355e99b](https://github.com/laurigates/claude-plugins/commit/355e99b600ba0868bfa6b2a0bdeaf977a1b5526f))

## [1.13.4](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.13.3...github-actions-plugin-v1.13.4) (2026-10-10)


### Bug Fixes

* **github-actions-plugin:** cover bot-actor refusals, base-branch config restore and green-but-unpublished runs ([#2970](https://github.com/laurigates/claude-plugins/issues/2970)) ([9d5e7f6](https://github.com/laurigates/claude-plugins/commit/9d5e7f68847e55494057bfbbdc52643ad5c283f4))

## [1.13.3](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.13.2...github-actions-plugin-v1.13.3) (2026-10-07)


### Bug Fixes

* **skills:** resolve slash commands and read references/ sidecars in content guards ([#2945](https://github.com/laurigates/claude-plugins/issues/2945)) ([3057350](https://github.com/laurigates/claude-plugins/commit/305735016549ce5c66f5b4b9803c61bfec46ec75))

## [1.13.2](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.13.1...github-actions-plugin-v1.13.2) (2026-10-07)


### Bug Fixes

* **skills:** point at anchors, not directions — ratchet + reference-file guard ([#2941](https://github.com/laurigates/claude-plugins/issues/2941)) ([47b65fa](https://github.com/laurigates/claude-plugins/commit/47b65faf0fd141ca5dff9cf435717196e385b115))

## [1.13.1](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.13.0...github-actions-plugin-v1.13.1) (2026-10-07)


### Bug Fixes

* **skills:** correct sixteen content defects from the split sweep ([#2940](https://github.com/laurigates/claude-plugins/issues/2940)) ([9008c65](https://github.com/laurigates/claude-plugins/commit/9008c6586c27af680b6ee2afe2e238adbe1b2b00))

## [1.13.0](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.12.2...github-actions-plugin-v1.13.0) (2026-10-07)


### Features

* **documentation-plugin:** add public-export-sanitization; fold generic lessons into seven skills ([#2810](https://github.com/laurigates/claude-plugins/issues/2810)) ([b82ba11](https://github.com/laurigates/claude-plugins/commit/b82ba11afcb46a9055e6d83ca9a0d3da110d2068))
* **git-plugin:** adopt five portfolio skills into the marketplace ([#2651](https://github.com/laurigates/claude-plugins/issues/2651)) ([3401005](https://github.com/laurigates/claude-plugins/commit/34010056c02cbd2e302c5cab4908807389068183))
* **skills:** wave-2 skill homes for promoted always-loaded rules ([#2814](https://github.com/laurigates/claude-plugins/issues/2814)) ([7896233](https://github.com/laurigates/claude-plugins/commit/7896233c7c6c5663725beff7b3f50778eb15d559))


### Bug Fixes

* **ci:** restore four scheduled-audit signals that were reporting nothing, or nonsense ([#2576](https://github.com/laurigates/claude-plugins/issues/2576)) ([de4337c](https://github.com/laurigates/claude-plugins/commit/de4337c7776ba7531cbe923fe016df78ef9b7e8c))
* **github-actions-plugin:** add fourth ai-review cause and no-baseline triage ([#2770](https://github.com/laurigates/claude-plugins/issues/2770)) ([5cf72de](https://github.com/laurigates/claude-plugins/commit/5cf72de1560ea7487b1978e1e55ca02288f9cf7d))
* **github-actions-plugin:** drop the eval-task trigram from the inspection description ([#2405](https://github.com/laurigates/claude-plugins/issues/2405)) ([20706c5](https://github.com/laurigates/claude-plugins/commit/20706c53bcea6bbb5cc8dc757124dbce3cdba9c8)), closes [#2244](https://github.com/laurigates/claude-plugins/issues/2244)
* **plugins:** adapt rules, skills, agents, and guards for Claude Fable 5.1 ([#2561](https://github.com/laurigates/claude-plugins/issues/2561)) ([b9e1101](https://github.com/laurigates/claude-plugins/commit/b9e11016b20c42b0ff95c5fef57e98584a4e7c07))
* **repo:** close the open review items left on [#2814](https://github.com/laurigates/claude-plugins/issues/2814) ([#2825](https://github.com/laurigates/claude-plugins/issues/2825)) ([8c5ed57](https://github.com/laurigates/claude-plugins/commit/8c5ed574c580b6dedd152a0a395c9cb694bdf8bd))


### Code Refactoring

* **skills:** disambiguate cluster-6 skill descriptions ([#2401](https://github.com/laurigates/claude-plugins/issues/2401)) ([08aee60](https://github.com/laurigates/claude-plugins/commit/08aee609a6308f4e53692229ea1177f69800c5ea)), closes [#2244](https://github.com/laurigates/claude-plugins/issues/2244)
* **skills:** move reference material out of oversized SKILL.md bodies ([#2919](https://github.com/laurigates/claude-plugins/issues/2919)) ([765f0a9](https://github.com/laurigates/claude-plugins/commit/765f0a99487f222a1b5ea18f0fa5f001b2d435b4))


### Documentation

* **github-actions-plugin:** separate CODEOWNERS ownership from merge enforcement ([#2489](https://github.com/laurigates/claude-plugins/issues/2489)) ([827ec89](https://github.com/laurigates/claude-plugins/commit/827ec89f224ce3428527c8637917ebec1b518ace))

## [1.12.2](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.12.1...github-actions-plugin-v1.12.2) (2026-10-07)


### Code Refactoring

* **skills:** move reference material out of oversized SKILL.md bodies ([#2919](https://github.com/laurigates/claude-plugins/issues/2919)) ([765f0a9](https://github.com/laurigates/claude-plugins/commit/765f0a99487f222a1b5ea18f0fa5f001b2d435b4))

## [1.12.1](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.12.0...github-actions-plugin-v1.12.1) (2026-09-26)


### Bug Fixes

* **repo:** close the open review items left on [#2814](https://github.com/laurigates/claude-plugins/issues/2814) ([#2825](https://github.com/laurigates/claude-plugins/issues/2825)) ([8c5ed57](https://github.com/laurigates/claude-plugins/commit/8c5ed574c580b6dedd152a0a395c9cb694bdf8bd))

## [1.12.0](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.11.0...github-actions-plugin-v1.12.0) (2026-09-24)


### Features

* **skills:** wave-2 skill homes for promoted always-loaded rules ([#2814](https://github.com/laurigates/claude-plugins/issues/2814)) ([7896233](https://github.com/laurigates/claude-plugins/commit/7896233c7c6c5663725beff7b3f50778eb15d559))

## [1.11.0](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.10.0...github-actions-plugin-v1.11.0) (2026-09-24)


### Features

* **documentation-plugin:** add public-export-sanitization; fold generic lessons into seven skills ([#2810](https://github.com/laurigates/claude-plugins/issues/2810)) ([b82ba11](https://github.com/laurigates/claude-plugins/commit/b82ba11afcb46a9055e6d83ca9a0d3da110d2068))


### Bug Fixes

* **github-actions-plugin:** add fourth ai-review cause and no-baseline triage ([#2770](https://github.com/laurigates/claude-plugins/issues/2770)) ([5cf72de](https://github.com/laurigates/claude-plugins/commit/5cf72de1560ea7487b1978e1e55ca02288f9cf7d))

## [1.10.0](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.9.6...github-actions-plugin-v1.10.0) (2026-09-12)


### Features

* **git-plugin:** adopt five portfolio skills into the marketplace ([#2651](https://github.com/laurigates/claude-plugins/issues/2651)) ([3401005](https://github.com/laurigates/claude-plugins/commit/34010056c02cbd2e302c5cab4908807389068183))

## [1.9.6](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.9.5...github-actions-plugin-v1.9.6) (2026-09-03)


### Bug Fixes

* **ci:** restore four scheduled-audit signals that were reporting nothing, or nonsense ([#2576](https://github.com/laurigates/claude-plugins/issues/2576)) ([de4337c](https://github.com/laurigates/claude-plugins/commit/de4337c7776ba7531cbe923fe016df78ef9b7e8c))

## [1.9.5](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.9.4...github-actions-plugin-v1.9.5) (2026-09-02)


### Bug Fixes

* **plugins:** adapt rules, skills, agents, and guards for Claude Fable 5.1 ([#2561](https://github.com/laurigates/claude-plugins/issues/2561)) ([b9e1101](https://github.com/laurigates/claude-plugins/commit/b9e11016b20c42b0ff95c5fef57e98584a4e7c07))

## [1.9.4](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.9.3...github-actions-plugin-v1.9.4) (2026-08-23)


### Documentation

* **github-actions-plugin:** separate CODEOWNERS ownership from merge enforcement ([#2489](https://github.com/laurigates/claude-plugins/issues/2489)) ([827ec89](https://github.com/laurigates/claude-plugins/commit/827ec89f224ce3428527c8637917ebec1b518ace))

## [1.9.3](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.9.2...github-actions-plugin-v1.9.3) (2026-08-15)


### Bug Fixes

* **github-actions-plugin:** drop the eval-task trigram from the inspection description ([#2405](https://github.com/laurigates/claude-plugins/issues/2405)) ([20706c5](https://github.com/laurigates/claude-plugins/commit/20706c53bcea6bbb5cc8dc757124dbce3cdba9c8)), closes [#2244](https://github.com/laurigates/claude-plugins/issues/2244)

## [1.9.2](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.9.1...github-actions-plugin-v1.9.2) (2026-08-15)


### Code Refactoring

* **skills:** disambiguate cluster-6 skill descriptions ([#2401](https://github.com/laurigates/claude-plugins/issues/2401)) ([08aee60](https://github.com/laurigates/claude-plugins/commit/08aee609a6308f4e53692229ea1177f69800c5ea)), closes [#2244](https://github.com/laurigates/claude-plugins/issues/2244)

## [1.9.1](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.9.0...github-actions-plugin-v1.9.1) (2026-07-03)


### Documentation

* **github-actions-plugin:** claude-code-action v1 gotchas in claude-code-github-workflows ([#1910](https://github.com/laurigates/claude-plugins/issues/1910)) ([72e2b6c](https://github.com/laurigates/claude-plugins/commit/72e2b6cba4dd620e850195049b6458478de0d1d4))

## [1.9.0](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.8.0...github-actions-plugin-v1.9.0) (2026-06-18)


### Features

* **scripts:** context-command execution harness + sweep 122 fragile Context commands ([#1690](https://github.com/laurigates/claude-plugins/issues/1690)) ([609342f](https://github.com/laurigates/claude-plugins/commit/609342f2c5b6b5f2ee555f83dbac1f5f3dd1f93d))

## [1.8.0](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.7.9...github-actions-plugin-v1.8.0) (2026-06-16)


### Features

* **github-actions-plugin:** align workflow skills with GitHub secure-use baseline ([#1665](https://github.com/laurigates/claude-plugins/issues/1665)) ([5f742b2](https://github.com/laurigates/claude-plugins/commit/5f742b2e33005b3b64ac7dd03651fe071aec2871))

## [1.7.9](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.7.8...github-actions-plugin-v1.7.9) (2026-06-13)


### Bug Fixes

* **skills:** rename 45 skill.md files to canonical SKILL.md ([#1608](https://github.com/laurigates/claude-plugins/issues/1608)) ([786b701](https://github.com/laurigates/claude-plugins/commit/786b701ee78134e31251f8c69dc58c34e4ccbb14))

## [1.7.8](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.7.7...github-actions-plugin-v1.7.8) (2026-05-29)


### Code Refactoring

* **github-actions-plugin:** collapse ci-autofix-reusable into github-workflow-auto-fix ([#1445](https://github.com/laurigates/claude-plugins/issues/1445)) ([5d61f29](https://github.com/laurigates/claude-plugins/commit/5d61f29b83a487dadb5d9f87859c555da6f91cb8))

## [1.7.7](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.7.6...github-actions-plugin-v1.7.7) (2026-05-14)


### Code Refactoring

* **github-actions-plugin:** tighten skill descriptions for listing budget ([c47e092](https://github.com/laurigates/claude-plugins/commit/c47e09281bc3339762902ea340bd9ee471e4d17b))

## [1.7.6](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.7.5...github-actions-plugin-v1.7.6) (2026-05-09)


### Documentation

* trim oversized SKILL.md descriptions across 41 plugins ([#1265](https://github.com/laurigates/claude-plugins/issues/1265)) ([e13d9f4](https://github.com/laurigates/claude-plugins/commit/e13d9f46a010559082c6d5eb61b0cb891843bf97))

## [1.7.5](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.7.4...github-actions-plugin-v1.7.5) (2026-05-06)


### Bug Fixes

* **plugins:** quote args/argument-hint values to fix skill autocomplete ([#1254](https://github.com/laurigates/claude-plugins/issues/1254)) ([1874cff](https://github.com/laurigates/claude-plugins/commit/1874cfff8b724819bea6d9604b654cadf10b8038))

## [1.7.4](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.7.3...github-actions-plugin-v1.7.4) (2026-04-25)


### Bug Fixes

* **skills:** convert When to Use sections to required table format ([#1192](https://github.com/laurigates/claude-plugins/issues/1192)) ([4a52cb4](https://github.com/laurigates/claude-plugins/commit/4a52cb4f5cbc459e5df78d361891a91bbe1496ec))

## [1.7.3](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.7.2...github-actions-plugin-v1.7.3) (2026-04-25)


### Documentation

* **github-actions-plugin:** standardise When to Use tables ([#1174](https://github.com/laurigates/claude-plugins/issues/1174)) ([74973e1](https://github.com/laurigates/claude-plugins/commit/74973e101f2921bfe3463e553acf15853f08b31c)), closes [#1156](https://github.com/laurigates/claude-plugins/issues/1156)

## [1.7.2](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.7.1...github-actions-plugin-v1.7.2) (2026-04-25)


### Documentation

* **git-plugin,github-actions-plugin:** add When to Use tables to 3 skills ([#1144](https://github.com/laurigates/claude-plugins/issues/1144)) ([aa5a803](https://github.com/laurigates/claude-plugins/commit/aa5a8032ba06b299fb0dfa18d5e65c6b4d3ee851))

## [1.7.1](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.7.0...github-actions-plugin-v1.7.1) (2026-04-24)


### Bug Fixes

* **feedback-plugin,git-plugin,github-actions-plugin:** remove gh list from context ([#1123](https://github.com/laurigates/claude-plugins/issues/1123)) ([8ad0b71](https://github.com/laurigates/claude-plugins/commit/8ad0b7140028a749dd61027f80eb0c75bb6f8bfb))

## [1.7.0](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.6.1...github-actions-plugin-v1.7.0) (2026-04-19)


### Features

* make skills discoverable by Claude's auto-invocation ([#1090](https://github.com/laurigates/claude-plugins/issues/1090)) ([cded1da](https://github.com/laurigates/claude-plugins/commit/cded1da1ebaf350cba1285b58ecadbbaa0eb01f6))

## [1.6.1](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.6.0...github-actions-plugin-v1.6.1) (2026-04-08)


### Bug Fixes

* **blueprint-plugin:** remove model field from skills and fix invocation syntax ([#1007](https://github.com/laurigates/claude-plugins/issues/1007)) ([42e1e5b](https://github.com/laurigates/claude-plugins/commit/42e1e5b6c73d43e5de4b27cdee16e316de44d4c0))

## [1.6.0](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.5.0...github-actions-plugin-v1.6.0) (2026-03-07)


### Features

* **github-actions-plugin:** add reusable CI auto-fix workflow skill ([#895](https://github.com/laurigates/claude-plugins/issues/895)) ([8b34b53](https://github.com/laurigates/claude-plugins/commit/8b34b53eb97ab599a7d58780ea26bf70d9cece13))

## [1.5.0](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.4.4...github-actions-plugin-v1.5.0) (2026-02-27)


### Features

* add metadata fields to skill definitions across all plugins ([#828](https://github.com/laurigates/claude-plugins/issues/828)) ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))
* add skill invocation control via user-invocable and disable-model-invocation frontmatter ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))

## [1.4.4](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.4.3...github-actions-plugin-v1.4.4) (2026-02-25)


### Bug Fixes

* **skills:** add missing args field to 57 skills with argument-hint ([#812](https://github.com/laurigates/claude-plugins/issues/812)) ([f670423](https://github.com/laurigates/claude-plugins/commit/f670423777d3d0e4edf52a1594ad82efaa13793e)), closes [#805](https://github.com/laurigates/claude-plugins/issues/805)

## [1.4.3](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.4.2...github-actions-plugin-v1.4.3) (2026-02-23)


### Bug Fixes

* remove 2&gt;/dev/null from context commands across all plugins ([#792](https://github.com/laurigates/claude-plugins/issues/792)) ([c72e67e](https://github.com/laurigates/claude-plugins/commit/c72e67ee37e809449f0e6282c48fac01363a59fd))

## [1.4.2](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.4.1...github-actions-plugin-v1.4.2) (2026-02-20)


### Code Refactoring

* consolidate skill documentation and remove reference files ([#758](https://github.com/laurigates/claude-plugins/issues/758)) ([3d1e8cc](https://github.com/laurigates/claude-plugins/commit/3d1e8ccd9becba5faec5b1df1fa06f410eca7437))

## [1.4.1](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.4.0...github-actions-plugin-v1.4.1) (2026-02-19)


### Documentation

* **ci:** add issue descriptions for lint errors and max-turns config ([#764](https://github.com/laurigates/claude-plugins/issues/764)) ([eba261f](https://github.com/laurigates/claude-plugins/commit/eba261fa6be4134a025ad55c3ef76825b9662301))

## [1.4.0](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.3.0...github-actions-plugin-v1.4.0) (2026-02-18)


### Features

* **github-actions-plugin:** add workflow auto-fix for CI failures ([#751](https://github.com/laurigates/claude-plugins/issues/751)) ([27f1773](https://github.com/laurigates/claude-plugins/commit/27f1773022cf52f64873b13ed1e8321c5c9c1a0b))

## [1.3.0](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.2.0...github-actions-plugin-v1.3.0) (2026-02-18)


### Features

* introduce three-tier model palette (opus/sonnet/haiku) ([#709](https://github.com/laurigates/claude-plugins/issues/709)) ([2c1e9cc](https://github.com/laurigates/claude-plugins/commit/2c1e9ccff5d48c2b426beac5b3b38cd4576c79a0))

## [1.2.0](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.1.4...github-actions-plugin-v1.2.0) (2026-02-17)


### Features

* **configure-plugin:** replace detect-secrets with gitleaks for secret scanning ([#668](https://github.com/laurigates/claude-plugins/issues/668)) ([3fc5bbc](https://github.com/laurigates/claude-plugins/commit/3fc5bbc2f8500f30160cc5dfeb5e3d1253ed0a54))


### Bug Fixes

* remove pipe/ls operators from context commands and add CI linting ([#653](https://github.com/laurigates/claude-plugins/issues/653)) ([7a01eef](https://github.com/laurigates/claude-plugins/commit/7a01eef21495ed6243277fbaa88082b7ecabc793))

## [1.2.0](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.1.4...github-actions-plugin-v1.2.0) (2026-02-16)


### Features

* **configure-plugin:** replace detect-secrets with gitleaks for secret scanning ([#668](https://github.com/laurigates/claude-plugins/issues/668)) ([3fc5bbc](https://github.com/laurigates/claude-plugins/commit/3fc5bbc2f8500f30160cc5dfeb5e3d1253ed0a54))


### Bug Fixes

* remove pipe/ls operators from context commands and add CI linting ([#653](https://github.com/laurigates/claude-plugins/issues/653)) ([7a01eef](https://github.com/laurigates/claude-plugins/commit/7a01eef21495ed6243277fbaa88082b7ecabc793))

## [1.1.5](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.1.4...github-actions-plugin-v1.1.5) (2026-02-15)


### Bug Fixes

* remove pipe/ls operators from context commands and add CI linting ([#653](https://github.com/laurigates/claude-plugins/issues/653)) ([7a01eef](https://github.com/laurigates/claude-plugins/commit/7a01eef21495ed6243277fbaa88082b7ecabc793))

## [1.1.4](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.1.3...github-actions-plugin-v1.1.4) (2026-02-14)


### Code Refactoring

* extract detailed content to REFERENCE.md files ([#605](https://github.com/laurigates/claude-plugins/issues/605)) ([7efbd83](https://github.com/laurigates/claude-plugins/commit/7efbd83b9a2b1ef67be702206396ba6d8102684d))

## [1.1.3](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.1.2...github-actions-plugin-v1.1.3) (2026-02-13)


### Code Refactoring

* **github-actions-plugin:** remove redundant workflow-dev-zen skill ([#603](https://github.com/laurigates/claude-plugins/issues/603)) ([7b3abc3](https://github.com/laurigates/claude-plugins/commit/7b3abc398fe9de4877f4d51845e86a3f3ec55f53))

## [1.1.2](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.1.1...github-actions-plugin-v1.1.2) (2026-02-12)


### Bug Fixes

* standardize skill name fields to kebab-case across all plugins ([72c0f83](https://github.com/laurigates/claude-plugins/commit/72c0f837a1b07004850c5906a30d619a79098f69))

## [1.1.1](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.1.0...github-actions-plugin-v1.1.1) (2026-02-06)


### Bug Fixes

* **frontmatter:** resolve 83 validation errors across 75 files ([#434](https://github.com/laurigates/claude-plugins/issues/434)) ([5beb75e](https://github.com/laurigates/claude-plugins/commit/5beb75ed4b2cb0431d060bd7102903495c03c6c5))

## [1.1.0](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.0.1...github-actions-plugin-v1.1.0) (2026-01-23)


### Features

* add model specification to all skills and commands ([#131](https://github.com/laurigates/claude-plugins/issues/131)) ([81f2961](https://github.com/laurigates/claude-plugins/commit/81f296155b50864b8b1687b9eb18a9c2cbb08791))

## [1.0.1](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.0.0...github-actions-plugin-v1.0.1) (2025-12-28)


### Bug Fixes

* **github-actions-plugin:** condense verbose skill descriptions ([07d3fa5](https://github.com/laurigates/claude-plugins/commit/07d3fa55daa88cb85061f32455862ccf4529609d))

## [1.0.1](https://github.com/laurigates/claude-plugins/compare/github-actions-plugin-v1.0.0...github-actions-plugin-v1.0.1) (2025-12-28)


### Bug Fixes

* **github-actions-plugin:** condense verbose skill descriptions ([07d3fa5](https://github.com/laurigates/claude-plugins/commit/07d3fa55daa88cb85061f32455862ccf4529609d))
