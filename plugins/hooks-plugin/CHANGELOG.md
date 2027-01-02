# Changelog

## [2.29.2](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.29.1...hooks-plugin-v2.29.2) (2027-01-01)


### Bug Fixes

* **hooks-plugin:** say which runner needs --reporter-outfile ([e246fcf](https://github.com/laurigates/claude-plugins/commit/e246fcfbe25bf9256a5b1852069ca0889016d0a5)), refs [#4299](https://github.com/laurigates/claude-plugins/issues/4299)
* **hooks-plugin:** stop naming reporters bun does not have ([9424299](https://github.com/laurigates/claude-plugins/commit/942429910b8d296feaf56ef2ea243747dd73bad0)), refs [#2853](https://github.com/laurigates/claude-plugins/issues/2853)

## [2.29.1](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.29.0...hooks-plugin-v2.29.1) (2026-12-31)


### Bug Fixes

* **hooks-plugin:** close merge-guard pipe gaps ([#4278](https://github.com/laurigates/claude-plugins/issues/4278)) ([22fd17a](https://github.com/laurigates/claude-plugins/commit/22fd17a14a1eba08399828962f894f03497daa2d))

## [2.29.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.28.0...hooks-plugin-v2.29.0) (2026-12-30)


### Features

* **hooks-plugin:** append the version marker to every blocking hook's message ([#4259](https://github.com/laurigates/claude-plugins/issues/4259)) ([8957ce2](https://github.com/laurigates/claude-plugins/commit/8957ce28eedd007af58bf14557a046213055c819))


### Bug Fixes

* **hooks-plugin:** allow file-fed graphql variables in the merge guard, fix overlap report ([#4255](https://github.com/laurigates/claude-plugins/issues/4255)) ([d6bb0b8](https://github.com/laurigates/claude-plugins/commit/d6bb0b89855ff81e2359704d784f4d99e9bc7602))

## [2.28.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.27.0...hooks-plugin-v2.28.0) (2026-12-26)


### Features

* **git-plugin:** let merge-chain ignore a named advisory check ([2bbbea2](https://github.com/laurigates/claude-plugins/commit/2bbbea2608796441b6c3bc5e9c7141071d5d1577)), refs [#4234](https://github.com/laurigates/claude-plugins/issues/4234)
* **hooks-plugin:** add hook_block version-marker helper and guard ([#4206](https://github.com/laurigates/claude-plugins/issues/4206)) ([bbc41b8](https://github.com/laurigates/claude-plugins/commit/bbc41b8fa4e66bbe90fe3e5b0676e7e0a8b681af))


### Bug Fixes

* **hooks-plugin:** pass data piped to a script file and name the REST merge ([3140f5b](https://github.com/laurigates/claude-plugins/commit/3140f5b8ad364cdac648c6a6ea720d424014e154)), refs [#4233](https://github.com/laurigates/claude-plugins/issues/4233) [#4238](https://github.com/laurigates/claude-plugins/issues/4238)

## [2.27.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.26.2...hooks-plugin-v2.27.0) (2026-12-24)


### Features

* **hooks-plugin:** ask before deleting a clone with a never-pushed branch ([58a1cdc](https://github.com/laurigates/claude-plugins/commit/58a1cdc8abffec9316acf7fd65baaca953947c16)), refs [#3992](https://github.com/laurigates/claude-plugins/issues/3992)


### Bug Fixes

* **agent-patterns-plugin:** catalog the worktree flag, skip the hook for OpenCode ([f531091](https://github.com/laurigates/claude-plugins/commit/f531091624f318326a77529e2de0ff79d3d807fc)), refs [#2371](https://github.com/laurigates/claude-plugins/issues/2371)
* **hooks-plugin:** close the gaps a review found in both warnings ([bd53c82](https://github.com/laurigates/claude-plugins/commit/bd53c8257a06f5450494e739d9dbc5a02a88c68a))

## [2.26.2](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.26.1...hooks-plugin-v2.26.2) (2026-12-24)


### Bug Fixes

* **skills:** stop 34 skills failing to load, and report exec-capable grants ([#4225](https://github.com/laurigates/claude-plugins/issues/4225)) ([5533a8a](https://github.com/laurigates/claude-plugins/commit/5533a8a703338780a47ee6f5d2ff534d80d83823))

## [2.26.1](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.26.0...hooks-plugin-v2.26.1) (2026-12-24)


### Bug Fixes

* **blueprint-plugin,code-quality-plugin:** show edit cues as advice and clear the [#3992](https://github.com/laurigates/claude-plugins/issues/3992) follow-ups ([#4221](https://github.com/laurigates/claude-plugins/issues/4221)) ([3d84cb3](https://github.com/laurigates/claude-plugins/commit/3d84cb3815ee085f4310f56cc8e8911c644967a7))

## [2.26.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.25.1...hooks-plugin-v2.26.0) (2026-12-24)


### Features

* **git-plugin:** clean up after merged PRs and report jobs that never ran ([#4193](https://github.com/laurigates/claude-plugins/issues/4193)) ([8b17edd](https://github.com/laurigates/claude-plugins/commit/8b17edda25fb326150076a73c9cd1a2671fb1c86))

## [2.25.1](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.25.0...hooks-plugin-v2.25.1) (2026-12-23)


### Bug Fixes

* **typescript-plugin:** correct the Biome skills against the 2.6 docs ([#4159](https://github.com/laurigates/claude-plugins/issues/4159)) ([1225da7](https://github.com/laurigates/claude-plugins/commit/1225da7b1055b8939a9f4ca8aeaa9b0b2d30f6f0))

## [2.25.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.24.0...hooks-plugin-v2.25.0) (2026-12-23)


### Features

* **git-plugin:** merge Renovate PRs in merge-chain with --include-bot-deps ([6a58906](https://github.com/laurigates/claude-plugins/commit/6a58906f6711bec5133c59890cc93733f9cee2bc)), closes [#4113](https://github.com/laurigates/claude-plugins/issues/4113)


### Bug Fixes

* **hooks-plugin:** block every broad git add form in a chain ([d054b1e](https://github.com/laurigates/claude-plugins/commit/d054b1eb3d286a2002dff13a8f30455a6fa7f0cc)), closes [#4072](https://github.com/laurigates/claude-plugins/issues/4072)
* **hooks-plugin:** keep reading after a case pattern in a substitution ([6985043](https://github.com/laurigates/claude-plugins/commit/698504358060d49ea2df5e2f2c277b5fe85e1c83)), closes [#4072](https://github.com/laurigates/claude-plugins/issues/4072)
* **hooks-plugin:** keep reading after an arithmetic &lt;&lt; in the staging block ([bb5d9c5](https://github.com/laurigates/claude-plugins/commit/bb5d9c5692a84d7733e8f4075ea526d935df0d3c)), closes [#4072](https://github.com/laurigates/claude-plugins/issues/4072)
* **hooks-plugin:** merge guard also reads `&>` the way a POSIX sh does ([5c7947b](https://github.com/laurigates/claude-plugins/commit/5c7947b1750760b1e2e268f4c1025216d13018ba)), closes [#4137](https://github.com/laurigates/claude-plugins/issues/4137)
* **hooks-plugin:** scan &&gt; commands once per shell reading in the merge guard ([68a6c7c](https://github.com/laurigates/claude-plugins/commit/68a6c7cf00b7bca70c97fc7821d3d8855487955f)), closes [#4137](https://github.com/laurigates/claude-plugins/issues/4137)
* **hooks-plugin:** see git add behind a dynamic assignment and backticks ([13f4417](https://github.com/laurigates/claude-plugins/commit/13f4417be930a5dd1a517610733d3b8ffb73d29f)), closes [#4072](https://github.com/laurigates/claude-plugins/issues/4072)
* **hooks-plugin:** stop blocking chained git add and commit ([c97b817](https://github.com/laurigates/claude-plugins/commit/c97b817ea73469c8531297550cfaa93a69b43f6c)), closes [#4072](https://github.com/laurigates/claude-plugins/issues/4072)

## [2.24.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.23.12...hooks-plugin-v2.24.0) (2026-12-23)


### Features

* **agent-patterns-plugin:** add user-command-handoff for commands the user runs ([7ab859e](https://github.com/laurigates/claude-plugins/commit/7ab859e5aae7fc1bb9fb62c4380e8b0c797a1714)), closes [#4061](https://github.com/laurigates/claude-plugins/issues/4061)


### Bug Fixes

* **hooks-plugin:** merge guard accepts output-only suffixes after a leading cd ([753e1fb](https://github.com/laurigates/claude-plugins/commit/753e1fb8ebcbefd8d2b207e15f910138988cb983)), closes [#4137](https://github.com/laurigates/claude-plugins/issues/4137)

## [2.23.12](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.23.11...hooks-plugin-v2.23.12) (2026-12-23)


### Bug Fixes

* **hooks-plugin:** correct the plugin content against current docs ([636faeb](https://github.com/laurigates/claude-plugins/commit/636faebfd0467091c51cff4d5282d7754fe40167))
* **hooks-plugin:** delete the permission-auto-approve hook ([e2550ca](https://github.com/laurigates/claude-plugins/commit/e2550ca82612ae88f1dbe2c5723463dbe2dce38a))

## [2.23.11](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.23.10...hooks-plugin-v2.23.11) (2026-12-22)


### Bug Fixes

* **hooks-plugin:** keep the secret-protection block when its exemption re-check crashes ([#4154](https://github.com/laurigates/claude-plugins/issues/4154)) ([16ddcf7](https://github.com/laurigates/claude-plugins/commit/16ddcf7d79f28d63343d9b56dd77045828042653))

## [2.23.10](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.23.9...hooks-plugin-v2.23.10) (2026-12-22)


### Bug Fixes

* **hooks-plugin:** skip the SubagentStop completeness check when stop_hook_active is set ([#4139](https://github.com/laurigates/claude-plugins/issues/4139)) ([4ee4854](https://github.com/laurigates/claude-plugins/commit/4ee48547ef5519501d53491217934121faed1af4))

## [2.23.9](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.23.8...hooks-plugin-v2.23.9) (2026-12-16)


### Bug Fixes

* **hooks-plugin:** keep the prose nudge hook from installing tools ([12e115d](https://github.com/laurigates/claude-plugins/commit/12e115de17c93058d83b7d45d528383589e2bc90))

## [2.23.8](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.23.7...hooks-plugin-v2.23.8) (2026-12-15)


### Bug Fixes

* **hooks-plugin:** name the command-substitution argument when the external-PR guard refuses a concat word ([#4074](https://github.com/laurigates/claude-plugins/issues/4074)) ([c43e229](https://github.com/laurigates/claude-plugins/commit/c43e229e3a687573a6f4cb197f56751e0d2696ba)), closes [#3533](https://github.com/laurigates/claude-plugins/issues/3533)

## [2.23.7](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.23.6...hooks-plugin-v2.23.7) (2026-12-15)


### Bug Fixes

* **hooks-plugin:** create info/ before the worktree exclude hint appends ([#4070](https://github.com/laurigates/claude-plugins/issues/4070)) ([c4d267e](https://github.com/laurigates/claude-plugins/commit/c4d267ee4960ba428cf790e86435374d02d4d9d3)), closes [#4059](https://github.com/laurigates/claude-plugins/issues/4059)

## [2.23.6](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.23.5...hooks-plugin-v2.23.6) (2026-12-08)


### Bug Fixes

* **hooks-plugin:** stop secret-protection matching a read verb inside an option word ([#4025](https://github.com/laurigates/claude-plugins/issues/4025)) ([51e2e83](https://github.com/laurigates/claude-plugins/commit/51e2e83e5b2edbb51bfd250088ca5d9daa6e2250)), closes [#4017](https://github.com/laurigates/claude-plugins/issues/4017)

## [2.23.5](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.23.4...hooks-plugin-v2.23.5) (2026-12-05)


### Bug Fixes

* issue convergence round 2 (changelog reviews, verifier rollups, blueprint, configure, grants) ([#3983](https://github.com/laurigates/claude-plugins/issues/3983)) ([b4eb15b](https://github.com/laurigates/claude-plugins/commit/b4eb15b425ce1b60fdef1a1c941eef38789b06e5))

## [2.23.4](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.23.3...hooks-plugin-v2.23.4) (2026-12-04)


### Bug Fixes

* **hooks-plugin:** refuse quoted variable merge-chain.sh paths except the plugin variables ([#3972](https://github.com/laurigates/claude-plugins/issues/3972)) ([10cebed](https://github.com/laurigates/claude-plugins/commit/10cebed97404efd91b2eeb1073568325fa4ac1d9))

## [2.23.3](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.23.2...hooks-plugin-v2.23.3) (2026-12-03)


### Bug Fixes

* **hooks-plugin:** count gone-upstream branch commits in repo-deletion tier 2 ([ad43fad](https://github.com/laurigates/claude-plugins/commit/ad43fad8948b60f8c3db077c221e8a758de23aaa)), closes [#3801](https://github.com/laurigates/claude-plugins/issues/3801)
* **hooks-plugin:** keep quoted separators inside the secret-print span ([6f2e275](https://github.com/laurigates/claude-plugins/commit/6f2e2755c902ae6bfd27dba19e99faa55000d491)), closes [#3939](https://github.com/laurigates/claude-plugins/issues/3939)
* **hooks-plugin:** let git-chain allow chains made only of git add ([7916b25](https://github.com/laurigates/claude-plugins/commit/7916b2515dc86d089aea273c8dca80a37791979c)), closes [#3042](https://github.com/laurigates/claude-plugins/issues/3042)

## [2.23.2](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.23.1...hooks-plugin-v2.23.2) (2026-12-02)


### Bug Fixes

* **hooks-plugin:** end the secret-protection echo span at command separators ([#3937](https://github.com/laurigates/claude-plugins/issues/3937)) ([4207a4b](https://github.com/laurigates/claude-plugins/commit/4207a4badf8cec059ea0930048ea6674dbf991be))

## [2.23.1](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.23.0...hooks-plugin-v2.23.1) (2026-11-29)


### Bug Fixes

* **git-plugin:** keep closing keywords out of commit messages ([#3913](https://github.com/laurigates/claude-plugins/issues/3913)) ([c88d9bc](https://github.com/laurigates/claude-plugins/commit/c88d9bcf049004912dd4619fa978fcf4d80c2b6a))

## [2.23.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.22.9...hooks-plugin-v2.23.0) (2026-11-29)


### Features

* **terraform-plugin:** guard tofu/terraform pipes into early-closing readers ([b4e0619](https://github.com/laurigates/claude-plugins/commit/b4e0619b685dd79a156ebe430bf0dc137b4fd8cf)), closes [#3849](https://github.com/laurigates/claude-plugins/issues/3849)


### Bug Fixes

* **hooks-plugin:** resolve same-command literal variables in repo-deletion-safety ([#3893](https://github.com/laurigates/claude-plugins/issues/3893)) ([fd724a9](https://github.com/laurigates/claude-plugins/commit/fd724a9d063732f64be3f709cd8d7346d41301a0)), closes [#3801](https://github.com/laurigates/claude-plugins/issues/3801)

## [2.22.9](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.22.8...hooks-plugin-v2.22.9) (2026-11-28)


### Bug Fixes

* **hooks-plugin:** accept $HOME paths and inert heredocs in external-pr-merge-guard ([#3881](https://github.com/laurigates/claude-plugins/issues/3881)) ([a545099](https://github.com/laurigates/claude-plugins/commit/a5450999aa26490f001d1d14a4e5860fcc3863ff)), closes [#3533](https://github.com/laurigates/claude-plugins/issues/3533)

## [2.22.8](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.22.7...hooks-plugin-v2.22.8) (2026-11-27)


### Bug Fixes

* **hooks-plugin:** make the bash-antipatterns Grep/Glob hints conditional ([5ac66f4](https://github.com/laurigates/claude-plugins/commit/5ac66f4bea0c27a9c7e38c57d5038b638363eadb)), closes [#3858](https://github.com/laurigates/claude-plugins/issues/3858)

## [2.22.7](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.22.6...hooks-plugin-v2.22.7) (2026-11-26)


### Documentation

* inject workstation secrets per command instead of exporting them ([#3862](https://github.com/laurigates/claude-plugins/issues/3862)) ([30f6b89](https://github.com/laurigates/claude-plugins/commit/30f6b89ebef673a90b0316d0429d6279c5296834))

## [2.22.6](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.22.5...hooks-plugin-v2.22.6) (2026-11-25)


### Documentation

* **session-plugin:** catalog the session-ledger flags ([074f413](https://github.com/laurigates/claude-plugins/commit/074f41395771baf6f0b02f46a2822e53e55e3996))

## [2.22.5](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.22.4...hooks-plugin-v2.22.5) (2026-11-24)


### Documentation

* **claude:** context diet 2026-11-24 ([#3788](https://github.com/laurigates/claude-plugins/issues/3788)) ([a4e0432](https://github.com/laurigates/claude-plugins/commit/a4e04323190f5e81715ed2a843ff7afdb916b971))

## [2.22.4](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.22.3...hooks-plugin-v2.22.4) (2026-11-23)


### Bug Fixes

* **hooks-plugin:** let TaskCompleted pass confirmed external deliverables ([#3770](https://github.com/laurigates/claude-plugins/issues/3770)) ([b830eb2](https://github.com/laurigates/claude-plugins/commit/b830eb23234496b17e95a428b7807f1bb9c3ff58)), closes [#3449](https://github.com/laurigates/claude-plugins/issues/3449)

## [2.22.3](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.22.2...hooks-plugin-v2.22.3) (2026-11-16)


### Bug Fixes

* **repo:** narrow the bare Bash grant in 221 skills and lint full-shell grants ([#3670](https://github.com/laurigates/claude-plugins/issues/3670)) ([bc95ec9](https://github.com/laurigates/claude-plugins/commit/bc95ec96842b386f5c0ce2ff3e105fd5189c97b1))

## [2.22.2](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.22.1...hooks-plugin-v2.22.2) (2026-11-14)


### Bug Fixes

* **repo:** take maintainer-specific paths and owners in shipped skills from context ([#3656](https://github.com/laurigates/claude-plugins/issues/3656)) ([5f547a1](https://github.com/laurigates/claude-plugins/commit/5f547a1e00fcf7ec31dcea25fcfc1fdd5db02976))

## [2.22.1](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.22.0...hooks-plugin-v2.22.1) (2026-11-14)


### Documentation

* **hooks-plugin:** list the files a new hook touches under Extending ([#3651](https://github.com/laurigates/claude-plugins/issues/3651)) ([bf24364](https://github.com/laurigates/claude-plugins/commit/bf243642d2b1ec74424c6bf209f4b51aac6d2a0e))

## [2.22.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.21.0...hooks-plugin-v2.22.0) (2026-11-13)


### Features

* **hooks-plugin:** fix merge-guard lookup errors and extend secret-protection and bare-declaration coverage ([#3633](https://github.com/laurigates/claude-plugins/issues/3633)) ([3981535](https://github.com/laurigates/claude-plugins/commit/398153527619bcb6b2f197bf6363d66ba3d8c94c))

## [2.21.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.20.2...hooks-plugin-v2.21.0) (2026-11-12)


### Features

* **hooks-plugin:** block declarations that can run bare in shell files ([993aa37](https://github.com/laurigates/claude-plugins/commit/993aa379880124cb262d0bc86cc69c05964be162))

## [2.20.2](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.20.1...hooks-plugin-v2.20.2) (2026-11-11)


### Bug Fixes

* **hooks-plugin:** resolve worktree paths against a preceding cd in the guard ([#3600](https://github.com/laurigates/claude-plugins/issues/3600)) ([12dd6c8](https://github.com/laurigates/claude-plugins/commit/12dd6c8f4fc468ba9a03854346aae29c643d10d9)), closes [#3562](https://github.com/laurigates/claude-plugins/issues/3562)

## [2.20.1](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.20.0...hooks-plugin-v2.20.1) (2026-11-09)


### Bug Fixes

* **hooks-plugin:** allow sed -i in the harness scratchpad and fix the cp-snapshot quote match ([769f57b](https://github.com/laurigates/claude-plugins/commit/769f57b500de317b833d0795cf7910234415bb32)), closes [#3525](https://github.com/laurigates/claude-plugins/issues/3525)

## [2.20.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.19.2...hooks-plugin-v2.20.0) (2026-11-07)


### Features

* **git-plugin:** nudge when .claude/worktrees/ is not git-ignored ([#3477](https://github.com/laurigates/claude-plugins/issues/3477)) ([174417f](https://github.com/laurigates/claude-plugins/commit/174417f55d3db6dcf2de88724f3ee6009074a7d3))

## [2.19.2](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.19.1...hooks-plugin-v2.19.2) (2026-11-07)


### Bug Fixes

* **hooks-plugin:** warn when .claude/worktrees/ is not git-ignored ([#3457](https://github.com/laurigates/claude-plugins/issues/3457)) ([d6003c5](https://github.com/laurigates/claude-plugins/commit/d6003c5905389bc2026473a685b8fa7787b69323))

## [2.19.1](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.19.0...hooks-plugin-v2.19.1) (2026-11-06)


### Bug Fixes

* **hooks-plugin:** allow secret references inside remote single-quoted scripts ([#3431](https://github.com/laurigates/claude-plugins/issues/3431)) ([25fea8a](https://github.com/laurigates/claude-plugins/commit/25fea8aa150c947c66ecd6592669b6d47c551615)), closes [#3424](https://github.com/laurigates/claude-plugins/issues/3424)

## [2.19.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.18.0...hooks-plugin-v2.19.0) (2026-11-03)


### Features

* **hooks-plugin:** split bash-antipatterns' safety blocks into bash-safety.sh ([e18546c](https://github.com/laurigates/claude-plugins/commit/e18546c5459c6b80bf8a05335edfe486248647ea)), closes [#2788](https://github.com/laurigates/claude-plugins/issues/2788)

## [2.18.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.17.1...hooks-plugin-v2.18.0) (2026-11-02)


### Features

* **hooks-plugin:** add worktree-location-guard PreToolUse hook ([adc0a75](https://github.com/laurigates/claude-plugins/commit/adc0a75a27ed44fe6fd6fe242e3bc4b0ff054380))
* **hooks-plugin:** point the merge guard's dyn refusal at GraphQL variables ([e93fdd3](https://github.com/laurigates/claude-plugins/commit/e93fdd383876b07a87f736500d355b1c8f7f4e1a)), closes [#3298](https://github.com/laurigates/claude-plugins/issues/3298)
* **hooks-plugin:** tell subagents waiting on a background job to collect its result ([#3369](https://github.com/laurigates/claude-plugins/issues/3369)) ([3585053](https://github.com/laurigates/claude-plugins/commit/35850534b0a45d798a38ad3f18d435c8a58919cb))


### Bug Fixes

* **hooks-plugin:** bound the workflow scale estimate inside its 5 s hook budget ([2d0fc46](https://github.com/laurigates/claude-plugins/commit/2d0fc46b6eb7f71d8473da450a528b552cbd27ab)), closes [#3093](https://github.com/laurigates/claude-plugins/issues/3093)
* **hooks-plugin:** build secret-protection rules without command substitution for bash 3.2 ([#3322](https://github.com/laurigates/claude-plugins/issues/3322)) ([d3659b2](https://github.com/laurigates/claude-plugins/commit/d3659b2c1784ad4f15c0abde5657385bc000fbd2)), closes [#3145](https://github.com/laurigates/claude-plugins/issues/3145) [#3261](https://github.com/laurigates/claude-plugins/issues/3261)
* **hooks-plugin:** create .git/info before writing exclude in test sandboxes ([#3311](https://github.com/laurigates/claude-plugins/issues/3311)) ([3efcc45](https://github.com/laurigates/claude-plugins/commit/3efcc45e835727514ece1604d12542bbeb18c924)), closes [#3280](https://github.com/laurigates/claude-plugins/issues/3280)
* **hooks-plugin:** exempt .env templates followed by a backtick or punctuation ([#3309](https://github.com/laurigates/claude-plugins/issues/3309)) ([ea4d560](https://github.com/laurigates/claude-plugins/commit/ea4d5607dc7cfec09193313caad01e39e6189762)), closes [#3297](https://github.com/laurigates/claude-plugins/issues/3297)
* **hooks-plugin:** judge worktree checkpoints in the worktree that took them ([8d5a6ae](https://github.com/laurigates/claude-plugins/commit/8d5a6ae033007571779efcd053bdff0d0def5515)), closes [#3055](https://github.com/laurigates/claude-plugins/issues/3055)
* **hooks-plugin:** look up the merge guard's PR author over REST when GraphQL is refused ([6f4ba4b](https://github.com/laurigates/claude-plugins/commit/6f4ba4b721e6b88738cbb653bdaf634204b4bdd4))
* **hooks-plugin:** make auto-checkpoint opt-in and gate the reminder's checkpoint branch ([34ed2a9](https://github.com/laurigates/claude-plugins/commit/34ed2a9fe934b0d98095f2305f1a67d3ad8bbb22)), closes [#2652](https://github.com/laurigates/claude-plugins/issues/2652) [#3235](https://github.com/laurigates/claude-plugins/issues/3235)
* **hooks-plugin:** run bash-antipatterns per-character awk walkers under LC_ALL=C ([#3323](https://github.com/laurigates/claude-plugins/issues/3323)) ([7d3c2be](https://github.com/laurigates/claude-plugins/commit/7d3c2be105626702f5803ad7dc496193c32b34b7)), closes [#3313](https://github.com/laurigates/claude-plugins/issues/3313)
* **hooks-plugin:** skip data-only heredoc bodies in the bash-antipatterns safety regexes ([#3368](https://github.com/laurigates/claude-plugins/issues/3368)) ([526f4ec](https://github.com/laurigates/claude-plugins/commit/526f4ecc8e2b497a1fb530512e978bac1546d37f))
* **hooks-plugin:** skip data-sink heredoc bodies in regex safety blocks ([526f4ec](https://github.com/laurigates/claude-plugins/commit/526f4ecc8e2b497a1fb530512e978bac1546d37f)), closes [#3363](https://github.com/laurigates/claude-plugins/issues/3363)


### Documentation

* **hooks-plugin:** link the merge guard ledger row to its issue ([bdd0582](https://github.com/laurigates/claude-plugins/commit/bdd0582f1a2ba53d21061835bfd72d45f2f954f4)), closes [#3353](https://github.com/laurigates/claude-plugins/issues/3353)

## [2.17.1](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.17.0...hooks-plugin-v2.17.1) (2026-10-29)


### Bug Fixes

* **hooks-plugin:** stop pipe-to-shell block matching grep-pattern text ([#3214](https://github.com/laurigates/claude-plugins/issues/3214)) ([067dc2b](https://github.com/laurigates/claude-plugins/commit/067dc2bed928862e858925707f34c6454ae838dc))

## [2.17.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.16.1...hooks-plugin-v2.17.0) (2026-10-29)


### Features

* **documentation-plugin:** gate public-repo leaks at the write, keyed on destination visibility ([#3226](https://github.com/laurigates/claude-plugins/issues/3226)) ([8c000be](https://github.com/laurigates/claude-plugins/commit/8c000be5a9332ced22e21c843f16882d68c0bd59))

## [2.16.1](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.16.0...hooks-plugin-v2.16.1) (2026-10-29)


### Bug Fixes

* **hooks-plugin:** deny merge forms the guard parser missed ([ba68a2c](https://github.com/laurigates/claude-plugins/commit/ba68a2c402db9242866773e86202662a5ac17d90)), closes [#3262](https://github.com/laurigates/claude-plugins/issues/3262)
* **hooks-plugin:** match secret-print verbs only at command position ([#3275](https://github.com/laurigates/claude-plugins/issues/3275)) ([d62f73e](https://github.com/laurigates/claude-plugins/commit/d62f73e2d0a593c37574bf7f0bd1100c3948dac3)), closes [#3271](https://github.com/laurigates/claude-plugins/issues/3271)
* **hooks-plugin:** scope the test-output grep-chain block to one pipeline ([#3242](https://github.com/laurigates/claude-plugins/issues/3242)) ([152ece3](https://github.com/laurigates/claude-plugins/commit/152ece33eb9cca7e7b2d41a0af7afd5f72d9ae5f)), closes [#3236](https://github.com/laurigates/claude-plugins/issues/3236)

## [2.16.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.15.5...hooks-plugin-v2.16.0) (2026-10-27)


### Features

* **hooks-plugin:** check every PR merge-chain.sh would merge in external-pr-merge-guard ([#3260](https://github.com/laurigates/claude-plugins/issues/3260)) ([ae941e9](https://github.com/laurigates/claude-plugins/commit/ae941e90f6a1d0c535dc6d3c37bd2f609a8753ea))

## [2.15.5](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.15.4...hooks-plugin-v2.15.5) (2026-10-24)


### Bug Fixes

* **hooks-plugin:** resolve cd-relative and $VAR operands for the sed -i tmp/ exemption ([#3189](https://github.com/laurigates/claude-plugins/issues/3189)) ([8072cc4](https://github.com/laurigates/claude-plugins/commit/8072cc45f14d0725173b7dda1fcbc09cb8066df9))

## [2.15.4](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.15.3...hooks-plugin-v2.15.4) (2026-10-24)


### Bug Fixes

* **hooks-plugin:** match curl-to-shell only on a real pipe into a shell word ([#3188](https://github.com/laurigates/claude-plugins/issues/3188)) ([fdf3948](https://github.com/laurigates/claude-plugins/commit/fdf39488b0bb994fde528d7d9cf5df2a108fc646))

## [2.15.3](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.15.2...hooks-plugin-v2.15.3) (2026-10-24)


### Bug Fixes

* **hooks-plugin:** rebalance bash-antipatterns write blocks on measured friction ([#3175](https://github.com/laurigates/claude-plugins/issues/3175)) ([97e8ba8](https://github.com/laurigates/claude-plugins/commit/97e8ba82cc31b1f91e72b1dae10f7f1ede8c69b4))

## [2.15.2](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.15.1...hooks-plugin-v2.15.2) (2026-10-18)


### Bug Fixes

* **hooks-plugin:** decide four hook triggers on parsed commands, not raw text ([#3106](https://github.com/laurigates/claude-plugins/issues/3106)) ([6464253](https://github.com/laurigates/claude-plugins/commit/646425359b9d3f228174c44afd96a3bed571f3e8))

## [2.15.1](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.15.0...hooks-plugin-v2.15.1) (2026-10-18)


### Bug Fixes

* **hooks-plugin:** prescribe one git add in the git-chain block message ([#3089](https://github.com/laurigates/claude-plugins/issues/3089)) ([d31159a](https://github.com/laurigates/claude-plugins/commit/d31159a96a8ca0af787a8c7b5fff48519067dbb7)), closes [#3042](https://github.com/laurigates/claude-plugins/issues/3042)

## [2.15.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.14.0...hooks-plugin-v2.15.0) (2026-10-15)


### Features

* **hooks-plugin:** warn the agent when its context nears a size threshold ([#3102](https://github.com/laurigates/claude-plugins/issues/3102)) ([2e8f716](https://github.com/laurigates/claude-plugins/commit/2e8f716ef29cd482fabcfc0686a9da262d69d4ac))

## [2.14.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.13.2...hooks-plugin-v2.14.0) (2026-10-14)


### Features

* **hooks-plugin:** fail closed on safety hooks; refresh read-block rationale ([#3077](https://github.com/laurigates/claude-plugins/issues/3077)) ([eaf0e4b](https://github.com/laurigates/claude-plugins/commit/eaf0e4b097f85aabef4d37825bd382fe7a8237ba))

## [2.13.2](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.13.1...hooks-plugin-v2.13.2) (2026-10-13)


### Bug Fixes

* **hooks-plugin:** close permission-auto-approve bypasses in git, runner, linter and gh rules ([#3051](https://github.com/laurigates/claude-plugins/issues/3051)) ([4e4cdd5](https://github.com/laurigates/claude-plugins/commit/4e4cdd5a3dd36b63e550751559173f728993a95c))
* **hooks-plugin:** give the CI workflow-model checker a longer estimator parse timeout ([#3045](https://github.com/laurigates/claude-plugins/issues/3045)) ([6de07b9](https://github.com/laurigates/claude-plugins/commit/6de07b96dfceac6d75a2381cc7cb8c3cb1bcd93a))

## [2.13.1](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.13.0...hooks-plugin-v2.13.1) (2026-10-12)


### Bug Fixes

* **hooks-plugin:** check every gh pr merge and resolve -R/--repo/GH_REPO in external-pr-merge-guard ([#3054](https://github.com/laurigates/claude-plugins/issues/3054)) ([039e632](https://github.com/laurigates/claude-plugins/commit/039e632f1ecb1bca3a31dd40d383a156db43258c))

## [2.13.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.12.11...hooks-plugin-v2.13.0) (2026-10-10)


### Features

* **hooks-plugin:** add an external-event restatement branch to no-calendar-estimates ([#2967](https://github.com/laurigates/claude-plugins/issues/2967)) ([8dd344d](https://github.com/laurigates/claude-plugins/commit/8dd344d1e049ab667948427a410860f2db8add25))

## [2.12.11](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.12.10...hooks-plugin-v2.12.11) (2026-10-10)


### Bug Fixes

* **hooks-plugin:** treat mktemp -d dirs and a git-ignored project tmp/ as scratch for write blocks ([#2984](https://github.com/laurigates/claude-plugins/issues/2984)) ([9dd1182](https://github.com/laurigates/claude-plugins/commit/9dd11820b3f7371c9ce19f764aad7469f2a7c905))

## [2.12.10](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.12.9...hooks-plugin-v2.12.10) (2026-10-10)


### Documentation

* **skills:** point Context-block references at the Context anchor and lower the positional baseline ([#2973](https://github.com/laurigates/claude-plugins/issues/2973)) ([921b3be](https://github.com/laurigates/claude-plugins/commit/921b3be483a0e8f5cc709dc0369eb659b599bbeb))

## [2.12.9](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.12.8...hooks-plugin-v2.12.9) (2026-10-10)


### Bug Fixes

* **scripts:** sweep printf|echo "$var" | grep -q from every pipefail suite and widen lint Check 6 ([#2996](https://github.com/laurigates/claude-plugins/issues/2996)) ([32f124d](https://github.com/laurigates/claude-plugins/commit/32f124d41f428967305ef6beb564fd8ebc1f3279))

## [2.12.8](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.12.7...hooks-plugin-v2.12.8) (2026-10-10)


### Bug Fixes

* **scripts:** read captured output from here-strings so grep -q cannot SIGPIPE a pipefail test ([#2992](https://github.com/laurigates/claude-plugins/issues/2992)) ([2e2865c](https://github.com/laurigates/claude-plugins/commit/2e2865c782f1b712c064b06ef8d871f2b1a1caa6))

## [2.12.7](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.12.6...hooks-plugin-v2.12.7) (2026-10-10)


### Bug Fixes

* **hooks-plugin:** auto-checkpoint skips a store identical to the previous one ([#3010](https://github.com/laurigates/claude-plugins/issues/3010)) ([29bf9cc](https://github.com/laurigates/claude-plugins/commit/29bf9cc0f7d9f330bf8ad93234e5f280c114452d))

## [2.12.6](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.12.5...hooks-plugin-v2.12.6) (2026-10-09)


### Bug Fixes

* **hooks-plugin:** reminder skips a stash whose content is already committed ([#3008](https://github.com/laurigates/claude-plugins/issues/3008)) ([271d636](https://github.com/laurigates/claude-plugins/commit/271d636c4a6adcb45f3127b64f1c46ba41fd849c))

## [2.12.5](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.12.4...hooks-plugin-v2.12.5) (2026-10-09)


### Bug Fixes

* **hooks-plugin,blueprint-plugin,configure-plugin,evaluate-plugin,git-plugin,health-plugin,taskwarrior-plugin:** find drift-protocol.sh in the versioned plugin cache ([#2997](https://github.com/laurigates/claude-plugins/issues/2997)) ([45f8cf5](https://github.com/laurigates/claude-plugins/commit/45f8cf5534c8e00e5baadabb5c5f6fa5ec714206))

## [2.12.4](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.12.3...hooks-plugin-v2.12.4) (2026-10-07)


### Code Refactoring

* **skills:** move reference material out of oversized SKILL.md bodies ([#2924](https://github.com/laurigates/claude-plugins/issues/2924)) ([0dc3595](https://github.com/laurigates/claude-plugins/commit/0dc3595ca678565d8944a02d380d6da78caed9ff))

## [2.12.3](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.12.2...hooks-plugin-v2.12.3) (2026-10-02)


### Bug Fixes

* **hooks-plugin,kubernetes-plugin:** decide allow-side hooks on parsed command nodes ([#2880](https://github.com/laurigates/claude-plugins/issues/2880)) ([ae46358](https://github.com/laurigates/claude-plugins/commit/ae46358514b48ef7444dc3ff23e3f7ef0aac71d5))

## [2.12.2](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.12.1...hooks-plugin-v2.12.2) (2026-09-28)


### Bug Fixes

* **plugins:** quote CLAUDE_PLUGIN_ROOT in hook commands; apply 2.1.279-2.1.283 changelog review ([#2854](https://github.com/laurigates/claude-plugins/issues/2854)) ([3e15bf9](https://github.com/laurigates/claude-plugins/commit/3e15bf961986c0f475785fbac9b777d4f6ec4995))

## [2.12.1](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.12.0...hooks-plugin-v2.12.1) (2026-09-27)


### Bug Fixes

* **hooks-plugin:** replace workflow-scale estimator with a count-or-ask rule ([#2831](https://github.com/laurigates/claude-plugins/issues/2831)) ([4b934fa](https://github.com/laurigates/claude-plugins/commit/4b934fae9b23416182e5d46cbc7aad376091956f))

## [2.12.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.11.10...hooks-plugin-v2.12.0) (2026-09-26)


### Features

* **hooks-plugin:** add after-the-fact subagent-count tripwire ([#2828](https://github.com/laurigates/claude-plugins/issues/2828)) ([3315ce5](https://github.com/laurigates/claude-plugins/commit/3315ce59d017fbd8fa2b9b2ab27992e53a5ee4f6))

## [2.11.10](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.11.9...hooks-plugin-v2.11.10) (2026-09-24)


### Bug Fixes

* **project-plugin:** catch bare tool removals and retire TaskOutput ([#2752](https://github.com/laurigates/claude-plugins/issues/2752)) ([2e07766](https://github.com/laurigates/claude-plugins/commit/2e07766617d92e8955e9939014e949836b6356ba))

## [2.11.9](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.11.8...hooks-plugin-v2.11.9) (2026-09-19)


### Bug Fixes

* **hooks-plugin:** make the git-stash-reminder block satisfiable ([a753b72](https://github.com/laurigates/claude-plugins/commit/a753b729dba5181dc11e63ce18cb2660a05c840b)), closes [#2686](https://github.com/laurigates/claude-plugins/issues/2686)
* **hooks-plugin:** scope calendar-estimate match to the agent's own trailing message ([3e712a8](https://github.com/laurigates/claude-plugins/commit/3e712a8dc978fd3bcdc532e7d33f3865f96ef4ed)), closes [#2650](https://github.com/laurigates/claude-plugins/issues/2650)
* **hooks-plugin:** stop no-calendar-estimates matching currency rates and non-adjacent day counts ([7733811](https://github.com/laurigates/claude-plugins/commit/77338118e5914c115424b4a1b6deb5f5b60542b7)), closes [#2654](https://github.com/laurigates/claude-plugins/issues/2654)

## [2.11.8](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.11.7...hooks-plugin-v2.11.8) (2026-09-16)


### Bug Fixes

* **hooks-plugin:** allow echo/printf writes to /tmp scratch files ([#2660](https://github.com/laurigates/claude-plugins/issues/2660)) ([75b2b51](https://github.com/laurigates/claude-plugins/commit/75b2b51b607eddd6f99dd323b9d3d77e519251a5))

## [2.11.7](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.11.6...hooks-plugin-v2.11.7) (2026-09-10)


### Bug Fixes

* **hooks-plugin:** inspect all reader matches for secret protection ([#2611](https://github.com/laurigates/claude-plugins/issues/2611)) ([#2638](https://github.com/laurigates/claude-plugins/issues/2638)) ([f74ce08](https://github.com/laurigates/claude-plugins/commit/f74ce08cebc7aad0ca19791fcfcbfa3053f320c0))
* **hooks-plugin:** use non-destructive stash create in auto-checkpoint ([#2610](https://github.com/laurigates/claude-plugins/issues/2610)) ([#2641](https://github.com/laurigates/claude-plugins/issues/2641)) ([834c2ad](https://github.com/laurigates/claude-plugins/commit/834c2adf59c87f56a7979c742863dfbf3403a683))

## [2.11.6](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.11.5...hooks-plugin-v2.11.6) (2026-09-05)


### Bug Fixes

* **hooks-plugin:** anchor secret-protection reader verbs at a word boundary ([#2606](https://github.com/laurigates/claude-plugins/issues/2606)) ([1b4e923](https://github.com/laurigates/claude-plugins/commit/1b4e9239cc1399c76027cc50b08a169a3b793374))

## [2.11.5](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.11.4...hooks-plugin-v2.11.5) (2026-09-04)


### Bug Fixes

* **terraform-plugin:** decide apply command position with ast-grep ([#2590](https://github.com/laurigates/claude-plugins/issues/2590)) ([6efa442](https://github.com/laurigates/claude-plugins/commit/6efa4420b9aa0553281d96da61156b2ab1f6961a))

## [2.11.4](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.11.3...hooks-plugin-v2.11.4) (2026-09-03)


### Bug Fixes

* **hooks-plugin:** name the external-job case in the calendar-estimate nudge ([#2579](https://github.com/laurigates/claude-plugins/issues/2579)) ([f1728f1](https://github.com/laurigates/claude-plugins/commit/f1728f1662a539a2162aa07323dc33ec49204887)), closes [#2574](https://github.com/laurigates/claude-plugins/issues/2574)

## [2.11.3](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.11.2...hooks-plugin-v2.11.3) (2026-09-02)


### Bug Fixes

* **plugins:** adapt rules, skills, agents, and guards for Claude Fable 5.1 ([#2561](https://github.com/laurigates/claude-plugins/issues/2561)) ([b9e1101](https://github.com/laurigates/claude-plugins/commit/b9e11016b20c42b0ff95c5fef57e98584a4e7c07))

## [2.11.2](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.11.1...hooks-plugin-v2.11.2) (2026-08-31)


### Bug Fixes

* **hooks-plugin:** exclude heredoc bodies from the teach hook's pipeline count ([#2525](https://github.com/laurigates/claude-plugins/issues/2525)) ([d9323a5](https://github.com/laurigates/claude-plugins/commit/d9323a5d283dca8273bf9b84fd8b43f675958a5e))

## [2.11.1](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.11.0...hooks-plugin-v2.11.1) (2026-08-30)


### Bug Fixes

* **hooks-plugin:** match a bare cd into a scratch prefix in scratch_ctx ([#2517](https://github.com/laurigates/claude-plugins/issues/2517)) ([a03bb6a](https://github.com/laurigates/claude-plugins/commit/a03bb6aa0cfb58e9895d2221af6ddaac3efad88f)), closes [#2422](https://github.com/laurigates/claude-plugins/issues/2422)

## [2.11.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.10.2...hooks-plugin-v2.11.0) (2026-08-27)


### Features

* **prose:** add prose-check, a self-evaluation gate against the house rubric ([#2520](https://github.com/laurigates/claude-plugins/issues/2520)) ([a5fbbf0](https://github.com/laurigates/claude-plugins/commit/a5fbbf0a881f009c3a7b5fa68183545123388419))

## [2.10.2](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.10.1...hooks-plugin-v2.10.2) (2026-08-22)


### Bug Fixes

* **hooks-plugin:** make the awk and commit-file rules quote-state-aware ([2fa92bd](https://github.com/laurigates/claude-plugins/commit/2fa92bd7bbd607ced917417e00f0fb6ee1f5c64f)), closes [#2463](https://github.com/laurigates/claude-plugins/issues/2463) [#2462](https://github.com/laurigates/claude-plugins/issues/2462)


### Code Refactoring

* **hooks-plugin:** report preflight findings instead of restating git-repo-delete-check's options ([dae0ca2](https://github.com/laurigates/claude-plugins/commit/dae0ca278add7f3578aab5901ef08448f69c1427)), closes [#2454](https://github.com/laurigates/claude-plugins/issues/2454)

## [2.10.1](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.10.0...hooks-plugin-v2.10.1) (2026-08-21)


### Bug Fixes

* **hooks-plugin:** exempt symlink-resolved macOS temp paths from repo-deletion block ([64c9933](https://github.com/laurigates/claude-plugins/commit/64c9933bb10651e9f40869e172f0e6db35bc2dec)), closes [#2465](https://github.com/laurigates/claude-plugins/issues/2465)
* **hooks-plugin:** stop secret-protection Bash path blocking .env templates and bridging separators ([ad33f86](https://github.com/laurigates/claude-plugins/commit/ad33f868a0b9f6e708e97cd440bfda1b74866c26)), closes [#2444](https://github.com/laurigates/claude-plugins/issues/2444)

## [2.10.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.9.1...hooks-plugin-v2.10.0) (2026-08-21)


### Features

* **feedback-plugin:** log skill invocations for the slow loop to target ([bfd17da](https://github.com/laurigates/claude-plugins/commit/bfd17da5a9625405e67df7150299830992a283a2))

## [2.9.1](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.9.0...hooks-plugin-v2.9.1) (2026-08-20)


### Bug Fixes

* **hooks-plugin:** diagnose a shell-variable --repo, not just a shell-variable PR selector, in external-pr-merge-guard ([11966b4](https://github.com/laurigates/claude-plugins/commit/11966b435b8b2af3e2bb91e3d4b4dfc1ef55134e)), closes [#2449](https://github.com/laurigates/claude-plugins/issues/2449)
* **hooks-plugin:** verify sg is ast-grep before accepting it as the parser probe ([a276542](https://github.com/laurigates/claude-plugins/commit/a27654210342fd98aeaa2ee5155fe56b9893cdc4)), closes [#2451](https://github.com/laurigates/claude-plugins/issues/2451)

## [2.9.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.8.6...hooks-plugin-v2.9.0) (2026-08-20)


### Features

* **hooks-plugin:** add repo-deletion-safety and branch-base-guard PreToolUse hooks ([c5f79b7](https://github.com/laurigates/claude-plugins/commit/c5f79b726a483291809787a58ce8cc480fe458b9)), closes [#353](https://github.com/laurigates/claude-plugins/issues/353)

## [2.8.6](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.8.5...hooks-plugin-v2.8.6) (2026-08-19)


### Bug Fixes

* **hooks-plugin:** scan heredoc-stripped view in ^-anchored blocks ([#2432](https://github.com/laurigates/claude-plugins/issues/2432)) ([8feb21c](https://github.com/laurigates/claude-plugins/commit/8feb21c86c349a866f19902df3b6e47078c9e2d5)), closes [#2431](https://github.com/laurigates/claude-plugins/issues/2431)

## [2.8.5](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.8.4...hooks-plugin-v2.8.5) (2026-08-18)


### Bug Fixes

* **hooks-plugin:** make the sed -i scratch-path exemption reachable ([#2422](https://github.com/laurigates/claude-plugins/issues/2422)) ([96e8fd7](https://github.com/laurigates/claude-plugins/commit/96e8fd723ed9610ade2bf432c7eacf62b59884f3))

## [2.8.4](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.8.3...hooks-plugin-v2.8.4) (2026-08-10)


### Bug Fixes

* **hooks-plugin:** narrow git-chain block to two index-modifying commands ([#2349](https://github.com/laurigates/claude-plugins/issues/2349)) ([4a0056d](https://github.com/laurigates/claude-plugins/commit/4a0056d37d862b590a65d08335d93fd5c3193c94))

## [2.8.3](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.8.2...hooks-plugin-v2.8.3) (2026-08-09)


### Bug Fixes

* **scripts:** discover repo-root scripts/tests in the skill-script runner ([#2341](https://github.com/laurigates/claude-plugins/issues/2341)) ([be70c98](https://github.com/laurigates/claude-plugins/commit/be70c987d7e7eb343168421023130339dfeaa5f0))

## [2.8.2](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.8.1...hooks-plugin-v2.8.2) (2026-08-08)


### Bug Fixes

* **repo:** correct five misfiring guards across hooks, session and CI ([#2308](https://github.com/laurigates/claude-plugins/issues/2308)) ([22612fd](https://github.com/laurigates/claude-plugins/commit/22612fdfd74d76fd6698e970763948a9714e9d2a)), closes [#2307](https://github.com/laurigates/claude-plugins/issues/2307) [#2306](https://github.com/laurigates/claude-plugins/issues/2306) [#2301](https://github.com/laurigates/claude-plugins/issues/2301) [#2304](https://github.com/laurigates/claude-plugins/issues/2304) [#2285](https://github.com/laurigates/claude-plugins/issues/2285)

## [2.8.1](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.8.0...hooks-plugin-v2.8.1) (2026-08-07)


### Bug Fixes

* **session-plugin:** repair five guards that silently did nothing or reported a confident wrong answer ([#2277](https://github.com/laurigates/claude-plugins/issues/2277)) ([fa53f8c](https://github.com/laurigates/claude-plugins/commit/fa53f8c377763faa0166b4d9d340b70d2bc27cca))

## [2.8.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.7.2...hooks-plugin-v2.8.0) (2026-07-30)


### Features

* **hooks-plugin:** refuse agent merges of external-contributor PRs ([#2240](https://github.com/laurigates/claude-plugins/issues/2240)) ([2839081](https://github.com/laurigates/claude-plugins/commit/2839081c2467595e38e7880b429708a5a6d93453)), closes [#2231](https://github.com/laurigates/claude-plugins/issues/2231)

## [2.7.2](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.7.1...hooks-plugin-v2.7.2) (2026-07-28)


### Bug Fixes

* **hooks-plugin:** narrow the cat/head/tail read block to whole-command reads ([#2191](https://github.com/laurigates/claude-plugins/issues/2191)) ([3c9d5b8](https://github.com/laurigates/claude-plugins/commit/3c9d5b84222aaa06744de94fdcc3d2ba3357bd20)), closes [#2148](https://github.com/laurigates/claude-plugins/issues/2148)

## [2.7.1](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.7.0...hooks-plugin-v2.7.1) (2026-07-27)


### Bug Fixes

* **hooks-plugin:** confine the awk file-modification block to one pipe segment ([34fcb28](https://github.com/laurigates/claude-plugins/commit/34fcb2897597d26bf837f53b09164f935249179b)), closes [#2131](https://github.com/laurigates/claude-plugins/issues/2131)

## [2.7.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.6.1...hooks-plugin-v2.7.0) (2026-07-18)


### Features

* **hooks-plugin:** structural ast-grep classifier for bash-antipatterns read/write detectors ([#2114](https://github.com/laurigates/claude-plugins/issues/2114)) ([50513c0](https://github.com/laurigates/claude-plugins/commit/50513c010db1321595c60c28888297e4cc42340a))

## [2.6.1](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.6.0...hooks-plugin-v2.6.1) (2026-07-18)


### Bug Fixes

* **hooks-plugin:** ignore tool idioms inside # comments in bash-antipatterns ([#2111](https://github.com/laurigates/claude-plugins/issues/2111)) ([519ae90](https://github.com/laurigates/claude-plugins/commit/519ae90d01b461f202b3eba3423ba828b6a720de)), closes [#2106](https://github.com/laurigates/claude-plugins/issues/2106)

## [2.6.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.5.15...hooks-plugin-v2.6.0) (2026-07-17)


### Features

* **hooks-plugin:** add # allow-timeout escape hatch to the timeout block ([#2078](https://github.com/laurigates/claude-plugins/issues/2078)) ([b11cd52](https://github.com/laurigates/claude-plugins/commit/b11cd52f7aade168ae3eaf091ed071b8cb767e31))

## [2.5.15](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.5.14...hooks-plugin-v2.5.15) (2026-07-17)


### Bug Fixes

* **hooks-plugin:** resolve bash-antipatterns false-positive cluster ([#2077](https://github.com/laurigates/claude-plugins/issues/2077)) ([e1bf92d](https://github.com/laurigates/claude-plugins/commit/e1bf92de1e7960c6255aafd9a5336918be69e0c6))

## [2.5.14](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.5.13...hooks-plugin-v2.5.14) (2026-07-12)


### Bug Fixes

* **hooks-plugin:** demote ls→Glob exit-2 block to opt-in teach nudge ([#2037](https://github.com/laurigates/claude-plugins/issues/2037)) ([8cd679f](https://github.com/laurigates/claude-plugins/commit/8cd679fffa5cd95659d75a6154d2e0ff32aed9d0))

## [2.5.13](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.5.12...hooks-plugin-v2.5.13) (2026-07-04)


### Bug Fixes

* **hooks-plugin:** require positive test signal before test-output grep-chain block ([#1929](https://github.com/laurigates/claude-plugins/issues/1929)) ([ece84e5](https://github.com/laurigates/claude-plugins/commit/ece84e5ad898e24da2a6bb8c23ab63fdd15eac4a))

## [2.5.12](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.5.11...hooks-plugin-v2.5.12) (2026-07-04)


### Bug Fixes

* **hooks-plugin:** fix two bash-antipatterns false-positives ([#1935](https://github.com/laurigates/claude-plugins/issues/1935)) ([f3911e7](https://github.com/laurigates/claude-plugins/commit/f3911e7cfb22d137692cfbc5e9b345fb0e02a837)), closes [#1909](https://github.com/laurigates/claude-plugins/issues/1909) [#1914](https://github.com/laurigates/claude-plugins/issues/1914)

## [2.5.11](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.5.10...hooks-plugin-v2.5.11) (2026-07-02)


### Bug Fixes

* **hooks-plugin:** exempt remote-exec commands from read/list nudges ([#1901](https://github.com/laurigates/claude-plugins/issues/1901)) ([31565ed](https://github.com/laurigates/claude-plugins/commit/31565ed23b70e2ec5c4a27dc7489d0458a1de349))

## [2.5.10](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.5.9...hooks-plugin-v2.5.10) (2026-06-29)


### Bug Fixes

* **hooks-plugin:** stop bash-antipatterns blocking head/tail identifiers in heredocs ([#1874](https://github.com/laurigates/claude-plugins/issues/1874)) ([14c855f](https://github.com/laurigates/claude-plugins/commit/14c855f04b06f4fe00960ecdb8f65b961b159725)), closes [#1848](https://github.com/laurigates/claude-plugins/issues/1848)


### Code Refactoring

* **hooks-plugin:** demote find→Glob from hard block to opt-in teach nudge ([#1871](https://github.com/laurigates/claude-plugins/issues/1871)) ([21c1b5f](https://github.com/laurigates/claude-plugins/commit/21c1b5fa44498507433e0d73b6106bb70ff4975a))


### Documentation

* **hooks-plugin:** catalog plugin feature flags + coverage guard ([#1872](https://github.com/laurigates/claude-plugins/issues/1872)) ([40f80e1](https://github.com/laurigates/claude-plugins/commit/40f80e192762847bb16bbf9fd315454755fe2c60))

## [2.5.9](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.5.8...hooks-plugin-v2.5.9) (2026-06-28)


### Bug Fixes

* **hooks-plugin:** exempt log-stream pipelines from grep-chain scrape detectors ([#1839](https://github.com/laurigates/claude-plugins/issues/1839)) ([8352d35](https://github.com/laurigates/claude-plugins/commit/8352d35bcdc1aa27f8653f2ca18f445eae6ec175))

## [2.5.8](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.5.7...hooks-plugin-v2.5.8) (2026-06-25)


### Bug Fixes

* **hooks-plugin:** allow find -path and offer Glob-unavailable fallback ([#1807](https://github.com/laurigates/claude-plugins/issues/1807)) ([6d3ed23](https://github.com/laurigates/claude-plugins/commit/6d3ed2345886984ac78b0ddf01a5c62d6b35da9c))

## [2.5.7](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.5.6...hooks-plugin-v2.5.7) (2026-06-23)


### Bug Fixes

* **hooks-plugin:** neutralize inherited git context in test-bash-antipatterns sandboxes ([#1773](https://github.com/laurigates/claude-plugins/issues/1773)) ([4667840](https://github.com/laurigates/claude-plugins/commit/4667840a35e2d459fd6ce19dad47b9bd6b07d049))

## [2.5.6](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.5.5...hooks-plugin-v2.5.6) (2026-06-22)


### Bug Fixes

* **hooks-plugin:** defer safety gating to auto mode, drop prompt classifier ([#1765](https://github.com/laurigates/claude-plugins/issues/1765)) ([19ecb00](https://github.com/laurigates/claude-plugins/commit/19ecb0091dcb1e0585d147a06cfe0ef8c8f86e4d))

## [2.5.5](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.5.4...hooks-plugin-v2.5.5) (2026-06-22)


### Bug Fixes

* **hooks-plugin:** stop blocking echo/printf fd-redirect to /dev/null ([#1736](https://github.com/laurigates/claude-plugins/issues/1736)) ([b936a4e](https://github.com/laurigates/claude-plugins/commit/b936a4eca5c6414a2ce456727e28a30f8ff6b1bb)), closes [#1722](https://github.com/laurigates/claude-plugins/issues/1722) [#1721](https://github.com/laurigates/claude-plugins/issues/1721)

## [2.5.4](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.5.3...hooks-plugin-v2.5.4) (2026-06-20)


### Bug Fixes

* **hooks-plugin:** guard test/hook mktemp -d sandboxes against shared-checkout git leak ([#1719](https://github.com/laurigates/claude-plugins/issues/1719)) ([448b212](https://github.com/laurigates/claude-plugins/commit/448b2127a7240136dffd721ad1309c2375cc0814))

## [2.5.3](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.5.2...hooks-plugin-v2.5.3) (2026-06-20)


### Bug Fixes

* **hooks-plugin:** stop bash-antipatterns blocking echo/printf to stdout and /dev streams ([#1713](https://github.com/laurigates/claude-plugins/issues/1713)) ([b6e8f4a](https://github.com/laurigates/claude-plugins/commit/b6e8f4afc64f4c7d3c3fbeb8b90a8008a732f179))

## [2.5.2](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.5.1...hooks-plugin-v2.5.2) (2026-06-19)


### Bug Fixes

* **hooks-plugin:** resolve branch-protection branch from hook-input cwd in worktrees ([#1708](https://github.com/laurigates/claude-plugins/issues/1708)) ([ce8b518](https://github.com/laurigates/claude-plugins/commit/ce8b518e8bb8cbae5090660257c19b005b3dcc82))

## [2.5.1](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.5.0...hooks-plugin-v2.5.1) (2026-06-18)


### Bug Fixes

* **hooks-plugin:** stop bash-antipatterns blocking git chains quoted in gh bodies ([#1693](https://github.com/laurigates/claude-plugins/issues/1693)) ([96ed6b0](https://github.com/laurigates/claude-plugins/commit/96ed6b0d440e63cda0be47b8ca8e0880b3381590))

## [2.5.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.4.7...hooks-plugin-v2.5.0) (2026-06-18)


### Features

* **scripts:** context-command execution harness + sweep 122 fragile Context commands ([#1690](https://github.com/laurigates/claude-plugins/issues/1690)) ([609342f](https://github.com/laurigates/claude-plugins/commit/609342f2c5b6b5f2ee555f83dbac1f5f3dd1f93d))

## [2.4.7](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.4.6...hooks-plugin-v2.4.7) (2026-06-17)


### Bug Fixes

* **hooks-plugin:** allow `find … -delete` in bash-antipatterns hook ([#1677](https://github.com/laurigates/claude-plugins/issues/1677)) ([9a05b49](https://github.com/laurigates/claude-plugins/commit/9a05b49b159e16bc96a64dfd5c09274e7bb59f51))

## [2.4.6](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.4.5...hooks-plugin-v2.4.6) (2026-06-14)


### Bug Fixes

* **hooks-plugin:** reduce false positives across bash-antipatterns, branch-protection, and secret-protection hooks ([#1633](https://github.com/laurigates/claude-plugins/issues/1633)) ([c000f9e](https://github.com/laurigates/claude-plugins/commit/c000f9eaae4c7ada611b1d1e25cc8e6a4016bc4b))

## [2.4.5](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.4.4...hooks-plugin-v2.4.5) (2026-06-12)


### Bug Fixes

* **hooks-plugin:** scope git-commit heredoc reminder to actual git commit/tag ([#1596](https://github.com/laurigates/claude-plugins/issues/1596)) ([229d4a3](https://github.com/laurigates/claude-plugins/commit/229d4a36c5b4798c855a3162ba69ecab02bb516f))

## [2.4.4](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.4.3...hooks-plugin-v2.4.4) (2026-06-10)


### Documentation

* **rules:** distill session-end learnings (Stop-hook races, cross-plugin moves, hook tests in CI) ([#1570](https://github.com/laurigates/claude-plugins/issues/1570)) ([1d3b913](https://github.com/laurigates/claude-plugins/commit/1d3b91354ccd3e1d095c6d7c2c4c880b574c22e0))

## [2.4.3](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.4.2...hooks-plugin-v2.4.3) (2026-06-07)


### Bug Fixes

* **hooks-plugin:** allow initial bootstrap push to main ([#1535](https://github.com/laurigates/claude-plugins/issues/1535)) ([7ac0e32](https://github.com/laurigates/claude-plugins/commit/7ac0e32f95c10f2e6df902666f249b93e90bedb4))

## [2.4.2](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.4.1...hooks-plugin-v2.4.2) (2026-06-02)


### Performance

* **hooks-plugin:** dedup bash-antipatterns-teach hints per session ([#1475](https://github.com/laurigates/claude-plugins/issues/1475)) ([6d3d1dc](https://github.com/laurigates/claude-plugins/commit/6d3d1dc28454b5c931459a2878e64c3ab768386b))

## [2.4.1](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.4.0...hooks-plugin-v2.4.1) (2026-05-31)


### Documentation

* **repo:** remove dangling friction-file references ([#1467](https://github.com/laurigates/claude-plugins/issues/1467)) ([c89c621](https://github.com/laurigates/claude-plugins/commit/c89c621d8272844a0a041712c7eac37839e0d466))

## [2.4.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.3.2...hooks-plugin-v2.4.0) (2026-05-24)


### Features

* **hooks-plugin:** add SessionStart drift-nudge architecture ([#1401](https://github.com/laurigates/claude-plugins/issues/1401)) ([47815e2](https://github.com/laurigates/claude-plugins/commit/47815e2035923e9c714142597cd6ed4ad43e9f7e))

## [2.3.2](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.3.1...hooks-plugin-v2.3.2) (2026-05-24)


### Bug Fixes

* **hooks-plugin:** branch-protection parses git -C &lt;path&gt; for branch detection ([#1394](https://github.com/laurigates/claude-plugins/issues/1394)) ([b6b7c87](https://github.com/laurigates/claude-plugins/commit/b6b7c876518c66fadc288339222ebf1fd67b815d))

## [2.3.1](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.3.0...hooks-plugin-v2.3.1) (2026-05-24)


### Code Refactoring

* **hooks-plugin:** merge claude-hooks-configuration into hooks-configuration ([#1384](https://github.com/laurigates/claude-plugins/issues/1384)) ([4ca1afd](https://github.com/laurigates/claude-plugins/commit/4ca1afdcd5af605b1c8e52d2a6ae55d44c83305d))

## [2.3.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.2.1...hooks-plugin-v2.3.0) (2026-05-23)


### Features

* **hooks-plugin:** add no-calendar-estimates Stop hook (opt-in) ([#1379](https://github.com/laurigates/claude-plugins/issues/1379)) ([71d43ec](https://github.com/laurigates/claude-plugins/commit/71d43ec0fb3e26762288ca465623ca5df706c210))


### Bug Fixes

* **hooks-plugin:** upgrade bash-antipatterns block messages to substitution format ([#1378](https://github.com/laurigates/claude-plugins/issues/1378)) ([03b3021](https://github.com/laurigates/claude-plugins/commit/03b302132303dab2c795143e3f2d96649448063a))

## [2.2.1](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.2.0...hooks-plugin-v2.2.1) (2026-05-14)


### Code Refactoring

* **hooks-plugin:** tighten skill descriptions for listing budget ([c364ffd](https://github.com/laurigates/claude-plugins/commit/c364ffdf9f324604534c49581080c3e9b5244643))

## [2.2.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.1.1...hooks-plugin-v2.2.0) (2026-05-12)


### Features

* **hooks-plugin:** add bash-antipatterns-teach PostToolUse hook (opt-in) ([#1308](https://github.com/laurigates/claude-plugins/issues/1308)) ([edf32fd](https://github.com/laurigates/claude-plugins/commit/edf32fdb552037526a0f794380122c36c713acf0))

## [2.1.1](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.1.0...hooks-plugin-v2.1.1) (2026-05-09)


### Documentation

* trim oversized SKILL.md descriptions across 41 plugins ([#1265](https://github.com/laurigates/claude-plugins/issues/1265)) ([e13d9f4](https://github.com/laurigates/claude-plugins/commit/e13d9f46a010559082c6d5eb61b0cb891843bf97))

## [2.1.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v2.0.0...hooks-plugin-v2.1.0) (2026-05-06)


### Features

* **configure-plugin:** add --exhaustive flag to configure-claude-plugins ([#1251](https://github.com/laurigates/claude-plugins/issues/1251)) ([ba25a76](https://github.com/laurigates/claude-plugins/commit/ba25a76b2b9097bba951f4e8635d15f01863c126))


### Bug Fixes

* **hooks-plugin:** exclude root-level vendor paths and long banner runs from task-completeness ([#1253](https://github.com/laurigates/claude-plugins/issues/1253)) ([573f9eb](https://github.com/laurigates/claude-plugins/commit/573f9eb0b61bf24b0759c0d901f9a7e0524c4bdc))

## [2.0.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.16.10...hooks-plugin-v2.0.0) (2026-05-04)


### ⚠ BREAKING CHANGES

* **hooks-plugin:** scope test-verification to TaskCompleted with HEAD and fast-recipe gates ([#1235](https://github.com/laurigates/claude-plugins/issues/1235))

### Code Refactoring

* **hooks-plugin:** scope test-verification to TaskCompleted with HEAD and fast-recipe gates ([#1235](https://github.com/laurigates/claude-plugins/issues/1235)) ([f3aff45](https://github.com/laurigates/claude-plugins/commit/f3aff4513f886f6354d2dc75555e7526f772522b))

## [1.16.10](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.16.9...hooks-plugin-v1.16.10) (2026-05-04)


### Bug Fixes

* **hooks-plugin:** exclude docs files and repair the TODO check in task-completeness ([#1229](https://github.com/laurigates/claude-plugins/issues/1229)) ([6c8e3b3](https://github.com/laurigates/claude-plugins/commit/6c8e3b3a8a94b82e5ffa0dd0f1be70d9ea7a79de))

## [1.16.9](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.16.8...hooks-plugin-v1.16.9) (2026-05-02)


### Bug Fixes

* filter auto-generated/vendor files from TODO/FIXME check in task-completeness hook ([#1222](https://github.com/laurigates/claude-plugins/issues/1222)) ([037d0ea](https://github.com/laurigates/claude-plugins/commit/037d0eaac2171fbe872b784298913111b5ee8444))

## [1.16.8](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.16.7...hooks-plugin-v1.16.8) (2026-04-30)


### Bug Fixes

* **hooks-plugin:** drop standalone === from conflict-marker regex ([#1216](https://github.com/laurigates/claude-plugins/issues/1216)) ([49365d5](https://github.com/laurigates/claude-plugins/commit/49365d55870558fb791db1fde58826495ebb3ef6))

## [1.16.7](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.16.6...hooks-plugin-v1.16.7) (2026-04-30)


### Documentation

* **rules:** add auto-mode rule and cross-link permission references ([#1213](https://github.com/laurigates/claude-plugins/issues/1213)) ([0e01f6e](https://github.com/laurigates/claude-plugins/commit/0e01f6e76109ad3243df0ef44adf5063c0ecbe38))

## [1.16.6](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.16.5...hooks-plugin-v1.16.6) (2026-04-17)


### Bug Fixes

* **hooks-plugin:** strip heredoc bodies & modernize branch-protection message ([#1076](https://github.com/laurigates/claude-plugins/issues/1076)) ([25b848e](https://github.com/laurigates/claude-plugins/commit/25b848ec074bccc9209e5ce82420ba9a386ff56f)), closes [#1068](https://github.com/laurigates/claude-plugins/issues/1068)

## [1.16.5](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.16.4...hooks-plugin-v1.16.5) (2026-04-08)


### Bug Fixes

* **hooks-plugin:** add regression test and document prompt-leaking limitation ([#1014](https://github.com/laurigates/claude-plugins/issues/1014)) ([a294964](https://github.com/laurigates/claude-plugins/commit/a29496442ef33e1fe4292a58dcc2f6ba0ecdd5fc))

## [1.16.4](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.16.3...hooks-plugin-v1.16.4) (2026-04-08)


### Bug Fixes

* **blueprint-plugin:** remove model field from skills and fix invocation syntax ([#1007](https://github.com/laurigates/claude-plugins/issues/1007)) ([42e1e5b](https://github.com/laurigates/claude-plugins/commit/42e1e5b6c73d43e5de4b27cdee16e316de44d4c0))

## [1.16.3](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.16.2...hooks-plugin-v1.16.3) (2026-04-07)


### Bug Fixes

* **hooks-plugin:** replace prompt hook with command script for task completeness ([#1010](https://github.com/laurigates/claude-plugins/issues/1010)) ([9c03197](https://github.com/laurigates/claude-plugins/commit/9c03197c1a6578ba745202a2b8cd6424008644d7))

## [1.16.2](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.16.1...hooks-plugin-v1.16.2) (2026-04-01)


### Bug Fixes

* change test timeout decision from warn to approve ([#1000](https://github.com/laurigates/claude-plugins/issues/1000)) ([1e5fcfe](https://github.com/laurigates/claude-plugins/commit/1e5fcfe9b04f20ae274c571da64520c240a5a207))
* **hooks-plugin:** use valid schema value for test timeout decision ([1e5fcfe](https://github.com/laurigates/claude-plugins/commit/1e5fcfe9b04f20ae274c571da64520c240a5a207))

## [1.16.1](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.16.0...hooks-plugin-v1.16.1) (2026-04-01)


### Bug Fixes

* **hooks-plugin:** prevent UserPromptSubmit hook from misinterpreting user messages as agent messages ([716835e](https://github.com/laurigates/claude-plugins/commit/716835e16dd2c0cf8c6c9107ff087e8d7a0e0fc1))


### Performance

* safety classifier to distinguish user messages from AI responses ([#998](https://github.com/laurigates/claude-plugins/issues/998)) ([716835e](https://github.com/laurigates/claude-plugins/commit/716835e16dd2c0cf8c6c9107ff087e8d7a0e0fc1))

## [1.16.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.15.1...hooks-plugin-v1.16.0) (2026-03-30)


### Features

* hard timeout and fast test recipe preferences to test verification hook ([#996](https://github.com/laurigates/claude-plugins/issues/996)) ([ae039cd](https://github.com/laurigates/claude-plugins/commit/ae039cd462efac3c241aa9b24d80336ec9b0207e))

## [1.15.1](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.15.0...hooks-plugin-v1.15.1) (2026-03-30)


### Bug Fixes

* false positives in echo/printf redirection check for quoted strings ([#993](https://github.com/laurigates/claude-plugins/issues/993)) ([3e18f02](https://github.com/laurigates/claude-plugins/commit/3e18f02590e6889318ec76d1d1126d6567038b5d))
* **hooks-plugin:** prevent false positive on echo inside single-quoted strings ([3e18f02](https://github.com/laurigates/claude-plugins/commit/3e18f02590e6889318ec76d1d1126d6567038b5d))

## [1.15.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.14.2...hooks-plugin-v1.15.0) (2026-03-26)


### Features

* adapt permission guidance and settings for Claude Code auto mode ([#986](https://github.com/laurigates/claude-plugins/issues/986)) ([1203090](https://github.com/laurigates/claude-plugins/commit/120309051938470a5e3c80cc375c0bf7e37247ea)), closes [#983](https://github.com/laurigates/claude-plugins/issues/983)

## [1.14.2](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.14.1...hooks-plugin-v1.14.2) (2026-03-23)


### Code Refactoring

* branch protection hook with tiered permission decisions ([#972](https://github.com/laurigates/claude-plugins/issues/972)) ([9a672b4](https://github.com/laurigates/claude-plugins/commit/9a672b41e4eed381b45452cc7d7b3d48115b9b8f))

## [1.14.1](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.14.0...hooks-plugin-v1.14.1) (2026-03-13)


### Bug Fixes

* **git-repo-agent:** replace AskUserQuestion with two-phase Python-orchestrated interaction ([#939](https://github.com/laurigates/claude-plugins/issues/939)) ([8292e21](https://github.com/laurigates/claude-plugins/commit/8292e217d7b13b85e52240d55ed6f059fb0ace82))

## [1.14.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.13.5...hooks-plugin-v1.14.0) (2026-03-13)


### Features

* hooks-permission-request-hook skill for auto-approval rules ([#937](https://github.com/laurigates/claude-plugins/issues/937)) ([0ab8571](https://github.com/laurigates/claude-plugins/commit/0ab8571dcb5f82e8b88e3db24457c7c55fd8dbfe))
* **hooks-plugin:** add permission-request-hook skill ([0ab8571](https://github.com/laurigates/claude-plugins/commit/0ab8571dcb5f82e8b88e3db24457c7c55fd8dbfe))

## [1.13.5](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.13.4...hooks-plugin-v1.13.5) (2026-03-12)


### Bug Fixes

* cat pipeline regression and improve test runner detection ([#932](https://github.com/laurigates/claude-plugins/issues/932)) ([d51ce4f](https://github.com/laurigates/claude-plugins/commit/d51ce4fda7a3cc71ba024a162eeadb07ea518b6e))
* **hooks-plugin:** fix pytest hook issues and cat pipeline false positive ([d51ce4f](https://github.com/laurigates/claude-plugins/commit/d51ce4fda7a3cc71ba024a162eeadb07ea518b6e))

## [1.13.4](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.13.3...hooks-plugin-v1.13.4) (2026-03-12)


### Bug Fixes

* allow local git merge on protected branches ([#929](https://github.com/laurigates/claude-plugins/issues/929)) ([eb11049](https://github.com/laurigates/claude-plugins/commit/eb11049f8a33d7ed077cbc062759d823908b1209))
* **hooks-plugin:** allow local merge to main in branch protection ([eb11049](https://github.com/laurigates/claude-plugins/commit/eb11049f8a33d7ed077cbc062759d823908b1209)), closes [#42](https://github.com/laurigates/claude-plugins/issues/42)

## [1.13.3](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.13.2...hooks-plugin-v1.13.3) (2026-03-11)


### Bug Fixes

* **hooks-plugin:** fix env var syntax and bun test command ([#926](https://github.com/laurigates/claude-plugins/issues/926)) ([b5a1dd4](https://github.com/laurigates/claude-plugins/commit/b5a1dd48d69e0665de37e408e8484d3acf8221c4))

## [1.13.2](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.13.1...hooks-plugin-v1.13.2) (2026-03-11)


### Bug Fixes

* **hooks-plugin:** fix secret-protection.sh failing on non-sensitive files ([4328a4d](https://github.com/laurigates/claude-plugins/commit/4328a4de045b9188eded91080140f579d87f474c))
* secret protection hook return codes ([#921](https://github.com/laurigates/claude-plugins/issues/921)) ([4328a4d](https://github.com/laurigates/claude-plugins/commit/4328a4de045b9188eded91080140f579d87f474c))

## [1.13.1](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.13.0...hooks-plugin-v1.13.1) (2026-03-09)


### Performance

* **hooks-plugin:** replace agent hook with deterministic test verification script ([#906](https://github.com/laurigates/claude-plugins/issues/906)) ([8a29621](https://github.com/laurigates/claude-plugins/commit/8a296219e31f53cbf7a960c5c15bbdd3fe0cc204))

## [1.13.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.12.2...hooks-plugin-v1.13.0) (2026-03-05)


### Features

* standardize shell script conventions and add linting ([#892](https://github.com/laurigates/claude-plugins/issues/892)) ([0eba700](https://github.com/laurigates/claude-plugins/commit/0eba7009728418bdef6355bd91fc9ee50c6982a8))

## [1.12.2](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.12.1...hooks-plugin-v1.12.2) (2026-03-03)


### Bug Fixes

* **hooks-plugin:** fix UserPromptSubmit hook false-positives and user-facing message ([b8316cf](https://github.com/laurigates/claude-plugins/commit/b8316cff8a0773553e258563dd10117d34feb617))
* **hooks-plugin:** prevent echo false positive when followed by unrelated 2&gt;/dev/null ([e6ca8ab](https://github.com/laurigates/claude-plugins/commit/e6ca8ab305d37cf4551081d617e0821c0dbfe6a8))
* refine safety prompt classification with stricter criteria ([#863](https://github.com/laurigates/claude-plugins/issues/863)) ([b8316cf](https://github.com/laurigates/claude-plugins/commit/b8316cff8a0773553e258563dd10117d34feb617))
* regex false positives in echo/printf file-write detection ([#864](https://github.com/laurigates/claude-plugins/issues/864)) ([e6ca8ab](https://github.com/laurigates/claude-plugins/commit/e6ca8ab305d37cf4551081d617e0821c0dbfe6a8))

## [1.12.1](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.12.0...hooks-plugin-v1.12.1) (2026-03-02)


### Documentation

* **rules:** update rules and skills for Claude Code 2.1.50-2.1.63 ([#859](https://github.com/laurigates/claude-plugins/issues/859)) ([6c66021](https://github.com/laurigates/claude-plugins/commit/6c66021fefa205abfc4f575229e3bbb9cdc6263a))

## [1.12.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.11.1...hooks-plugin-v1.12.0) (2026-03-01)


### Features

* add security, branch protection, and checkpoint hooks ([#852](https://github.com/laurigates/claude-plugins/issues/852)) ([55441bf](https://github.com/laurigates/claude-plugins/commit/55441bf40fcb3b5fa34572fa2c6087e8365b73b7))


### Bug Fixes

* **hooks-plugin:** stop hook should allow Claude confirmation questions ([f6ca9d4](https://github.com/laurigates/claude-plugins/commit/f6ca9d42255a9423391872db712f026ceb8566b3))
* replace test -f/-d with find in context commands ([#850](https://github.com/laurigates/claude-plugins/issues/850)) ([a236ac8](https://github.com/laurigates/claude-plugins/commit/a236ac80ab81ce37878268b2ad76f7ad6d4aa5fb))

## [1.11.1](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.11.0...hooks-plugin-v1.11.1) (2026-03-01)


### Bug Fixes

* bash-antipatterns hook exemptions for find and grep ([#845](https://github.com/laurigates/claude-plugins/issues/845)) ([f618dd6](https://github.com/laurigates/claude-plugins/commit/f618dd6715b1d920f9807ded9b8368ebe3c8f358))
* **hooks-plugin:** correct find and grep exemptions in bash-antipatterns hook ([f618dd6](https://github.com/laurigates/claude-plugins/commit/f618dd6715b1d920f9807ded9b8368ebe3c8f358))

## [1.11.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.10.2...hooks-plugin-v1.11.0) (2026-03-01)


### Features

* add GitHub MCP server configuration ([#846](https://github.com/laurigates/claude-plugins/issues/846)) ([47baa7f](https://github.com/laurigates/claude-plugins/commit/47baa7fcb9605b585148ddf2deabc98652bf58bd))

## [1.10.2](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.10.1...hooks-plugin-v1.10.2) (2026-02-28)


### Bug Fixes

* **hooks-plugin:** narrow git chain check to index-modifying commands ([f8d24e6](https://github.com/laurigates/claude-plugins/commit/f8d24e655960aafaffcc0026064c7e026ef98810))
* refine git chained command check to only flag index-modifying operations ([#843](https://github.com/laurigates/claude-plugins/issues/843)) ([f8d24e6](https://github.com/laurigates/claude-plugins/commit/f8d24e655960aafaffcc0026064c7e026ef98810))

## [1.10.1](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.10.0...hooks-plugin-v1.10.1) (2026-02-28)


### Bug Fixes

* **hooks-plugin:** scope git stash reminder to session-created stashes only ([#841](https://github.com/laurigates/claude-plugins/issues/841)) ([bf35e8d](https://github.com/laurigates/claude-plugins/commit/bf35e8d9ebf755ab429cae647d3bf36cf4fba89e))

## [1.10.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.9.0...hooks-plugin-v1.10.0) (2026-02-27)


### Features

* **hooks-plugin:** add session-end issue hook for deferred todo tracking ([#839](https://github.com/laurigates/claude-plugins/issues/839)) ([3549547](https://github.com/laurigates/claude-plugins/commit/35495473cc93c7828577edc796f50f4ea58443e1))

## [1.9.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.8.0...hooks-plugin-v1.9.0) (2026-02-27)


### Features

* **hooks-plugin:** add LLM-powered prompt and agent hooks documentation and examples ([#834](https://github.com/laurigates/claude-plugins/issues/834)) ([203d1d9](https://github.com/laurigates/claude-plugins/commit/203d1d9494e37771b1186f0e50948c75109c8fe6))

## [1.8.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.7.1...hooks-plugin-v1.8.0) (2026-02-27)


### Features

* add metadata fields to skill definitions across all plugins ([#828](https://github.com/laurigates/claude-plugins/issues/828)) ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))
* add skill invocation control via user-invocable and disable-model-invocation frontmatter ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))

## [1.7.1](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.7.0...hooks-plugin-v1.7.1) (2026-02-27)


### Bug Fixes

* **hooks-plugin:** Skip branch operations in git worktrees during session cleanup ([#826](https://github.com/laurigates/claude-plugins/issues/826)) ([63104c9](https://github.com/laurigates/claude-plugins/commit/63104c9eab8354128e7b6ddc7c7ab11ccae53ffe))
* **hooks-plugin:** skip git switch and pull in worktrees during SessionEnd ([63104c9](https://github.com/laurigates/claude-plugins/commit/63104c9eab8354128e7b6ddc7c7ab11ccae53ffe))

## [1.7.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.6.0...hooks-plugin-v1.7.0) (2026-02-26)


### Features

* **hooks-plugin:** add SessionEnd hook for git session cleanup ([#820](https://github.com/laurigates/claude-plugins/issues/820)) ([0c59ce1](https://github.com/laurigates/claude-plugins/commit/0c59ce1c885a1a798d5daf5ae10922aa6219f46f))


### Bug Fixes

* **scripts:** enhance context command linter with stderr safety checks and fix violations ([#819](https://github.com/laurigates/claude-plugins/issues/819)) ([2975b9b](https://github.com/laurigates/claude-plugins/commit/2975b9b0bf6698bdecf627e3d28bad06fde03cd1))

## [1.6.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.5.8...hooks-plugin-v1.6.0) (2026-02-26)


### Features

* **hooks-plugin:** add git stash reminder Stop hook ([#817](https://github.com/laurigates/claude-plugins/issues/817)) ([1edf2a9](https://github.com/laurigates/claude-plugins/commit/1edf2a97e16eaaa3523f0c4d02d06ea7087816b1))

## [1.5.8](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.5.7...hooks-plugin-v1.5.8) (2026-02-26)


### Documentation

* **hooks-plugin:** document Claude Code 2.1.50 hook system enhancements ([#813](https://github.com/laurigates/claude-plugins/issues/813)) ([92f1b1d](https://github.com/laurigates/claude-plugins/commit/92f1b1dda1ba03918f283f9961c7a161dd3fdf70)), closes [#798](https://github.com/laurigates/claude-plugins/issues/798)

## [1.5.7](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.5.6...hooks-plugin-v1.5.7) (2026-02-23)


### Bug Fixes

* remove 2&gt;/dev/null from context commands across all plugins ([#792](https://github.com/laurigates/claude-plugins/issues/792)) ([c72e67e](https://github.com/laurigates/claude-plugins/commit/c72e67ee37e809449f0e6282c48fac01363a59fd))

## [1.5.6](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.5.5...hooks-plugin-v1.5.6) (2026-02-18)


### Bug Fixes

* **hooks-plugin:** block git push -u on main to differently-named branch ([#746](https://github.com/laurigates/claude-plugins/issues/746)) ([25e3e49](https://github.com/laurigates/claude-plugins/commit/25e3e494e84f676503a52a5ed24e0eb62c467e09))

## [1.5.5](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.5.4...hooks-plugin-v1.5.5) (2026-02-17)


### Bug Fixes

* **hooks-plugin:** allow dotfile staging in bash-antipatterns check ([#703](https://github.com/laurigates/claude-plugins/issues/703)) ([ba387e2](https://github.com/laurigates/claude-plugins/commit/ba387e29f5dd7f122ee6c51af32fcc69f04b67ee)), closes [#595](https://github.com/laurigates/claude-plugins/issues/595)

## [1.5.4](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.5.3...hooks-plugin-v1.5.4) (2026-02-17)


### Bug Fixes

* **hooks-plugin:** exclude quoted strings and || from pipe count in bash-antipatterns hook ([31726b0](https://github.com/laurigates/claude-plugins/commit/31726b025b15cd9a0c2f4ce9a90fbc0c4636634b))
* pipe counting in bash-antipatterns to exclude quoted strings and operators ([#699](https://github.com/laurigates/claude-plugins/issues/699)) ([31726b0](https://github.com/laurigates/claude-plugins/commit/31726b025b15cd9a0c2f4ce9a90fbc0c4636634b))

## [1.5.3](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.5.2...hooks-plugin-v1.5.3) (2026-02-13)


### Bug Fixes

* **hooks-plugin:** exclude heredoc content from pipe count in bash-antipatterns hook ([#597](https://github.com/laurigates/claude-plugins/issues/597)) ([2045bc7](https://github.com/laurigates/claude-plugins/commit/2045bc7ea53deea6709409df066509cb642094de))

## [1.5.2](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.5.1...hooks-plugin-v1.5.2) (2026-02-13)


### Bug Fixes

* **hooks-plugin:** detect broad git staging commands (git add -A, git add .) ([c7f75b6](https://github.com/laurigates/claude-plugins/commit/c7f75b639dc2c59ad9191cb730e459eaf124ec1c))

## [1.5.1](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.5.0...hooks-plugin-v1.5.1) (2026-02-12)


### Bug Fixes

* standardize skill name fields to kebab-case across all plugins ([72c0f83](https://github.com/laurigates/claude-plugins/commit/72c0f837a1b07004850c5906a30d619a79098f69))

## [1.5.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.4.0...hooks-plugin-v1.5.0) (2026-02-11)


### Features

* add required quality sections to refactored skills ([#544](https://github.com/laurigates/claude-plugins/issues/544)) ([342af54](https://github.com/laurigates/claude-plugins/commit/342af54af0f81fa50d239d06b32b353ddb7335fc))

## [1.4.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.3.2...hooks-plugin-v1.4.0) (2026-02-07)


### Features

* **hooks-plugin:** add session-start-hook skill for Claude Code on the web ([#483](https://github.com/laurigates/claude-plugins/issues/483)) ([a9f6651](https://github.com/laurigates/claude-plugins/commit/a9f6651c2d432e7023f778d40aeeb8702e52fa5c))

## [1.3.2](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.3.1...hooks-plugin-v1.3.2) (2026-02-04)


### Bug Fixes

* **hooks-plugin:** update git chaining examples in bash-antipatterns hook ([3c375a0](https://github.com/laurigates/claude-plugins/commit/3c375a0b784114a5e2218db0a9782d402f01015b))

## [1.3.1](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.3.0...hooks-plugin-v1.3.1) (2026-02-01)


### Bug Fixes

* enforce granular Bash permissions across all plugins ([#267](https://github.com/laurigates/claude-plugins/issues/267)) ([afeb507](https://github.com/laurigates/claude-plugins/commit/afeb50754838c2923807c8f2a248b3798fd4281c))

## [1.3.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.2.0...hooks-plugin-v1.3.0) (2026-01-26)


### Features

* **hooks-plugin:** block git reset --hard in bash-antipatterns hook ([d8b770c](https://github.com/laurigates/claude-plugins/commit/d8b770cb3253f052ef8ad560fde1d7f2c06740a8))

## [1.2.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.1.0...hooks-plugin-v1.2.0) (2026-01-23)


### Features

* add model specification to all skills and commands ([#131](https://github.com/laurigates/claude-plugins/issues/131)) ([81f2961](https://github.com/laurigates/claude-plugins/commit/81f296155b50864b8b1687b9eb18a9c2cbb08791))

## [1.1.0](https://github.com/laurigates/claude-plugins/compare/hooks-plugin-v1.0.0...hooks-plugin-v1.1.0) (2026-01-21)


### Features

* **hooks-plugin:** add TaskOutput anti-pattern for task output file access ([#87](https://github.com/laurigates/claude-plugins/issues/87)) ([c4895b3](https://github.com/laurigates/claude-plugins/commit/c4895b3738955ad0c48c818030c79df967e7143d))
* **hooks-plugin:** detect chained git commands that cause lock race conditions ([#105](https://github.com/laurigates/claude-plugins/issues/105)) ([57488b6](https://github.com/laurigates/claude-plugins/commit/57488b6f9c826f9e3e79d21d21333144168db046))
* **hooks-plugin:** detect excessive pipe chains and test output parsing ([#103](https://github.com/laurigates/claude-plugins/issues/103)) ([d893d89](https://github.com/laurigates/claude-plugins/commit/d893d89f05a00ec2cfd996d364c38a3629107960))
* implement Claude Code 2.1.7 changelog review updates (issue [#78](https://github.com/laurigates/claude-plugins/issues/78)) ([#112](https://github.com/laurigates/claude-plugins/issues/112)) ([e28d8de](https://github.com/laurigates/claude-plugins/commit/e28d8deec41d3e5070861a3f1c37e9c43f452cb4))
