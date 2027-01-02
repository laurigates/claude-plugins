# Changelog

## [2.71.2](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.71.1...agent-patterns-plugin-v2.71.2) (2027-01-02)


### Documentation

* **agent-patterns-plugin:** point to test-teeth-check ([20a59ab](https://github.com/laurigates/claude-plugins/commit/20a59ab43d8ceb4b361fcc76774da25d0bcb27f4)), refs [#3992](https://github.com/laurigates/claude-plugins/issues/3992)
* **agent-patterns-plugin:** shorten mcp-server-authoring ([144cbe2](https://github.com/laurigates/claude-plugins/commit/144cbe2e2d86cbedcab4fd8d9fd0c95a735f41ce)), refs [#3992](https://github.com/laurigates/claude-plugins/issues/3992)

## [2.71.1](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.71.0...agent-patterns-plugin-v2.71.1) (2027-01-01)


### Bug Fixes

* **agent-patterns-plugin:** grant verify-before-plan the commands it runs ([bc14576](https://github.com/laurigates/claude-plugins/commit/bc145760738acafc583cbad79b27aff497f1c1d5)), refs [#2853](https://github.com/laurigates/claude-plugins/issues/2853)

## [2.71.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.70.2...agent-patterns-plugin-v2.71.0) (2026-12-31)


### Features

* **agent-patterns-plugin:** add cloud-session-handoff skill ([#4276](https://github.com/laurigates/claude-plugins/issues/4276)) ([bf1e7d2](https://github.com/laurigates/claude-plugins/commit/bf1e7d28aa1e4fecdbb43fae04d776e8158faf8e))

## [2.70.2](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.70.1...agent-patterns-plugin-v2.70.2) (2026-12-31)


### Bug Fixes

* stop routing to skills that are being removed ([db5fbf2](https://github.com/laurigates/claude-plugins/commit/db5fbf247c0f1e340f7a129e6048e7bd087bf2cd))

## [2.70.1](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.70.0...agent-patterns-plugin-v2.70.1) (2026-12-26)


### Bug Fixes

* **evaluate-plugin:** correct the model comparison and record its result ([#4254](https://github.com/laurigates/claude-plugins/issues/4254)) ([1173771](https://github.com/laurigates/claude-plugins/commit/1173771bd754dad9435d9894644d71c1f737d93b))

## [2.70.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.69.0...agent-patterns-plugin-v2.70.0) (2026-12-24)


### Features

* **repo:** apply nine research, changelog and audit reports ([#4229](https://github.com/laurigates/claude-plugins/issues/4229)) ([bb36302](https://github.com/laurigates/claude-plugins/commit/bb36302b3a58007f1e742b41cd8f06ff20e32162))


### Documentation

* **agent-patterns-plugin:** list cleared lint warnings without a contract test as a limitation ([#4203](https://github.com/laurigates/claude-plugins/issues/4203)) ([aa73f52](https://github.com/laurigates/claude-plugins/commit/aa73f52d1885aa1ccc29f62ea041961c65c9820f)), refs [#3974](https://github.com/laurigates/claude-plugins/issues/3974)

## [2.69.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.68.0...agent-patterns-plugin-v2.69.0) (2026-12-24)


### Features

* **agent-patterns-plugin:** warn when a worktree isolates the wrong repository ([26ad0cc](https://github.com/laurigates/claude-plugins/commit/26ad0cc9eae1e29a1eae388b267291b9fddb55f4)), refs [#2371](https://github.com/laurigates/claude-plugins/issues/2371)


### Bug Fixes

* **hooks-plugin:** close the gaps a review found in both warnings ([bd53c82](https://github.com/laurigates/claude-plugins/commit/bd53c8257a06f5450494e739d9dbc5a02a88c68a))

## [2.68.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.67.0...agent-patterns-plugin-v2.68.0) (2026-12-24)


### Features

* **git-plugin:** cover pull conflicts, PR reviews by a named model and upstream issues ([#4209](https://github.com/laurigates/claude-plugins/issues/4209)) ([ee5d233](https://github.com/laurigates/claude-plugins/commit/ee5d2336e4f6e064ea2bc5eacdf3d3a32f1776a4))

## [2.67.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.66.2...agent-patterns-plugin-v2.67.0) (2026-12-24)


### Features

* **agent-patterns-plugin:** teach MCP servers to mark, explain and confirm writes ([7273981](https://github.com/laurigates/claude-plugins/commit/727398149f3ced23b374d89e7e77412c1ad6eac9)), refs [#4060](https://github.com/laurigates/claude-plugins/issues/4060)


### Documentation

* **agent-patterns-plugin:** correct the approval example and annotation facts ([5dd2c41](https://github.com/laurigates/claude-plugins/commit/5dd2c41f6050fef8d54878be8567e0df90ad66a8)), refs [#4060](https://github.com/laurigates/claude-plugins/issues/4060)
* **agent-patterns-plugin:** name MCP prompt commands with placeholders ([34ecb5a](https://github.com/laurigates/claude-plugins/commit/34ecb5a747b807da6a2a8da4720bb778cc827eb7)), refs [#4060](https://github.com/laurigates/claude-plugins/issues/4060)

## [2.66.2](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.66.1...agent-patterns-plugin-v2.66.2) (2026-12-23)


### Bug Fixes

* **typescript-plugin:** correct the Biome skills against the 2.6 docs ([#4159](https://github.com/laurigates/claude-plugins/issues/4159)) ([1225da7](https://github.com/laurigates/claude-plugins/commit/1225da7b1055b8939a9f4ca8aeaa9b0b2d30f6f0))


### Code Refactoring

* **agent-patterns-plugin:** replace mutation-check.sh with teeth-check.py ([fd87df7](https://github.com/laurigates/claude-plugins/commit/fd87df70d8ea20361734229f6862aebb80b0a8f8)), closes [#3043](https://github.com/laurigates/claude-plugins/issues/3043)


### Documentation

* **agent-patterns-plugin:** treat a multi-candidate premise as unverified in verify-before-plan ([#4168](https://github.com/laurigates/claude-plugins/issues/4168)) ([d42acb5](https://github.com/laurigates/claude-plugins/commit/d42acb5d920c39d08074dece0f4246e3af67a4b2)), closes [#3837](https://github.com/laurigates/claude-plugins/issues/3837)

## [2.66.1](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.66.0...agent-patterns-plugin-v2.66.1) (2026-12-23)


### Bug Fixes

* **hooks-plugin:** stop blocking chained git add and commit ([c97b817](https://github.com/laurigates/claude-plugins/commit/c97b817ea73469c8531297550cfaa93a69b43f6c)), closes [#4072](https://github.com/laurigates/claude-plugins/issues/4072)

## [2.66.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.65.2...agent-patterns-plugin-v2.66.0) (2026-12-23)


### Features

* **agent-patterns-plugin:** add user-command-handoff for commands the user runs ([7ab859e](https://github.com/laurigates/claude-plugins/commit/7ab859e5aae7fc1bb9fb62c4380e8b0c797a1714)), closes [#4061](https://github.com/laurigates/claude-plugins/issues/4061)
* **agent-patterns-plugin:** briefs and agents that edit carry the read-before-edit line ([86e5f75](https://github.com/laurigates/claude-plugins/commit/86e5f75cf51a82e3c166d00a1259bf792c809084)), closes [#4073](https://github.com/laurigates/claude-plugins/issues/4073)

## [2.65.2](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.65.1...agent-patterns-plugin-v2.65.2) (2026-12-23)


### Bug Fixes

* **agent-patterns-plugin:** correct the plugin content against current docs ([d967772](https://github.com/laurigates/claude-plugins/commit/d967772e2f78b3c9f5db97aa6c01a376c506d0f6))

## [2.65.1](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.65.0...agent-patterns-plugin-v2.65.1) (2026-12-22)


### Bug Fixes

* **agent-patterns-plugin:** make the settings parser survive a missing field ([9584cbc](https://github.com/laurigates/claude-plugins/commit/9584cbcbe46a253129073f59c7c3b6045236feb9)), closes [#2738](https://github.com/laurigates/claude-plugins/issues/2738)

## [2.65.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.64.0...agent-patterns-plugin-v2.65.0) (2026-12-22)


### Features

* **agent-patterns-plugin:** add the silently-ignored-filter trap to tool-result-traps ([#4152](https://github.com/laurigates/claude-plugins/issues/4152)) ([8fc5116](https://github.com/laurigates/claude-plugins/commit/8fc5116bb52923f515639e63eac2052f66151a39)), closes [#3731](https://github.com/laurigates/claude-plugins/issues/3731)

## [2.64.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.63.0...agent-patterns-plugin-v2.64.0) (2026-12-21)


### Features

* **agent-patterns-plugin:** add in-app-feedback-loop skill ([#4104](https://github.com/laurigates/claude-plugins/issues/4104)) ([ad83d2a](https://github.com/laurigates/claude-plugins/commit/ad83d2a124d4bcd1baa96d01291c2e6552e2abe3))

## [2.63.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.62.2...agent-patterns-plugin-v2.63.0) (2026-12-20)


### Features

* **agent-patterns-plugin:** require an evidence link on each meta-local-notes entry ([#4126](https://github.com/laurigates/claude-plugins/issues/4126)) ([cb0a904](https://github.com/laurigates/claude-plugins/commit/cb0a904318d3edcb5e03814db9a223a16993d485)), closes [#3619](https://github.com/laurigates/claude-plugins/issues/3619)

## [2.62.2](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.62.1...agent-patterns-plugin-v2.62.2) (2026-12-15)


### Bug Fixes

* **hooks-plugin:** create info/ before the worktree exclude hint appends ([#4070](https://github.com/laurigates/claude-plugins/issues/4070)) ([c4d267e](https://github.com/laurigates/claude-plugins/commit/c4d267ee4960ba428cf790e86435374d02d4d9d3)), closes [#4059](https://github.com/laurigates/claude-plugins/issues/4059)

## [2.62.1](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.62.0...agent-patterns-plugin-v2.62.1) (2026-12-14)


### Bug Fixes

* **testing-plugin:** resolve stale agent refs, push tests down in tier selection ([#4062](https://github.com/laurigates/claude-plugins/issues/4062)) ([e167213](https://github.com/laurigates/claude-plugins/commit/e1672131d5bad451e9b7a2da67ed7f9b9f8c75e3))

## [2.62.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.61.0...agent-patterns-plugin-v2.62.0) (2026-12-12)


### Features

* add browser-secret-handoff and web-form-replay skills ([#4039](https://github.com/laurigates/claude-plugins/issues/4039)) ([21fe87b](https://github.com/laurigates/claude-plugins/commit/21fe87bf18974e9c39de64fd25f1ddd079740cb5))

## [2.61.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.60.1...agent-patterns-plugin-v2.61.0) (2026-12-08)


### Features

* **agent-patterns-plugin:** add the empty-identifier trap to probe-input-integrity ([#3995](https://github.com/laurigates/claude-plugins/issues/3995)) ([fc79d53](https://github.com/laurigates/claude-plugins/commit/fc79d53cc47cee25a36bffcd386339e12c6d04b2))

## [2.60.1](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.60.0...agent-patterns-plugin-v2.60.1) (2026-12-05)


### Bug Fixes

* issue convergence round 2 (changelog reviews, verifier rollups, blueprint, configure, grants) ([#3983](https://github.com/laurigates/claude-plugins/issues/3983)) ([b4eb15b](https://github.com/laurigates/claude-plugins/commit/b4eb15b425ce1b60fdef1a1c941eef38789b06e5))

## [2.60.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.59.1...agent-patterns-plugin-v2.60.0) (2026-11-29)


### Features

* **agent-patterns-plugin:** add agy-headless skill for driving Antigravity CLI ([#3916](https://github.com/laurigates/claude-plugins/issues/3916)) ([0ef1ddd](https://github.com/laurigates/claude-plugins/commit/0ef1ddd84518f5ef10264a396592cf893f8cb907))

## [2.59.1](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.59.0...agent-patterns-plugin-v2.59.1) (2026-11-27)


### Documentation

* **agent-patterns-plugin:** bring parallel-agent-dispatch under the size ceiling ([1b336ee](https://github.com/laurigates/claude-plugins/commit/1b336eee7c640f6c68194a61e32d3b10e881acdf)), closes [#3732](https://github.com/laurigates/claude-plugins/issues/3732)

## [2.59.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.58.7...agent-patterns-plugin-v2.59.0) (2026-11-26)


### Features

* **agent-patterns-plugin:** add local-run-handoff skill ([#3852](https://github.com/laurigates/claude-plugins/issues/3852)) ([1cac84e](https://github.com/laurigates/claude-plugins/commit/1cac84e0a7fc8e3652bdedb45375be019fe19706))


### Documentation

* inject workstation secrets per command instead of exporting them ([#3862](https://github.com/laurigates/claude-plugins/issues/3862)) ([30f6b89](https://github.com/laurigates/claude-plugins/commit/30f6b89ebef673a90b0316d0429d6279c5296834))

## [2.58.7](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.58.6...agent-patterns-plugin-v2.58.7) (2026-11-25)


### Bug Fixes

* **configure-plugin:** launch PAL as palaver-mcp-server ([#3825](https://github.com/laurigates/claude-plugins/issues/3825)) ([82ef769](https://github.com/laurigates/claude-plugins/commit/82ef7690b2e7fade05ee0afe8104aaef1aa7859a))

## [2.58.6](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.58.5...agent-patterns-plugin-v2.58.6) (2026-11-24)


### Bug Fixes

* **scripts:** check plugin README links and fix the 15 dead ones ([#3790](https://github.com/laurigates/claude-plugins/issues/3790)) ([2442b2d](https://github.com/laurigates/claude-plugins/commit/2442b2d3fcd0c03a08cb47d135a0ecd60c1da0d8))

## [2.58.5](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.58.4...agent-patterns-plugin-v2.58.5) (2026-11-20)


### Documentation

* **agent-patterns-plugin:** note cloud network secrets in the direct-gateway reference ([#3743](https://github.com/laurigates/claude-plugins/issues/3743)) ([f559045](https://github.com/laurigates/claude-plugins/commit/f559045b5fe63c292dd85b03b8fcf829a7330f13))

## [2.58.4](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.58.3...agent-patterns-plugin-v2.58.4) (2026-11-17)


### Documentation

* **agent-patterns:** cross-check a synthesis against its finders ([#3710](https://github.com/laurigates/claude-plugins/issues/3710)) ([4c0dc2f](https://github.com/laurigates/claude-plugins/commit/4c0dc2fbb53f290b47d932d009b8deff2e87c840))

## [2.58.3](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.58.2...agent-patterns-plugin-v2.58.3) (2026-11-16)


### Bug Fixes

* **repo:** narrow the bare Bash grant in 221 skills and lint full-shell grants ([#3670](https://github.com/laurigates/claude-plugins/issues/3670)) ([bc95ec9](https://github.com/laurigates/claude-plugins/commit/bc95ec96842b386f5c0ce2ff3e105fd5189c97b1))

## [2.58.2](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.58.1...agent-patterns-plugin-v2.58.2) (2026-11-15)


### Documentation

* **agent-patterns-plugin:** make the 6,162 lower bound conditional ([85d9844](https://github.com/laurigates/claude-plugins/commit/85d984431eaf287f5967e8594b1a3dac473ac4d7)), closes [#3642](https://github.com/laurigates/claude-plugins/issues/3642)

## [2.58.1](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.58.0...agent-patterns-plugin-v2.58.1) (2026-11-14)


### Bug Fixes

* **repo:** take maintainer-specific paths and owners in shipped skills from context ([#3656](https://github.com/laurigates/claude-plugins/issues/3656)) ([5f547a1](https://github.com/laurigates/claude-plugins/commit/5f547a1e00fcf7ec31dcea25fcfc1fdd5db02976))

## [2.58.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.57.5...agent-patterns-plugin-v2.58.0) (2026-11-14)


### Features

* **agent-patterns-plugin:** make meta-local-notes re-verify an inferred rule's source ([d5eb355](https://github.com/laurigates/claude-plugins/commit/d5eb355282eea60c883bad159cc1b6c7b15211c0)), closes [#3150](https://github.com/laurigates/claude-plugins/issues/3150)


### Documentation

* **agent-patterns-plugin:** name bundled briefs as a dispatch mistake ([b0110bd](https://github.com/laurigates/claude-plugins/commit/b0110bdc77b35264d5334991a066fe8263d5dc4b)), closes [#3150](https://github.com/laurigates/claude-plugins/issues/3150)

## [2.57.5](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.57.4...agent-patterns-plugin-v2.57.5) (2026-11-13)


### Bug Fixes

* **agent-patterns-plugin:** session-feedback fixes for tool-result-traps, meta-context-diet and multi-model-delegation ([#3637](https://github.com/laurigates/claude-plugins/issues/3637)) ([9c9031f](https://github.com/laurigates/claude-plugins/commit/9c9031fe97654c5caaa4f02ed88b852f2757e37e))

## [2.57.4](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.57.3...agent-patterns-plugin-v2.57.4) (2026-11-10)


### Documentation

* **agent-patterns-plugin:** give each dispatched agent its own scratch directory ([#3561](https://github.com/laurigates/claude-plugins/issues/3561)) ([51ec928](https://github.com/laurigates/claude-plugins/commit/51ec92890cf96027c63683fb933d4ce0f822e8b3))
* **agent-patterns-plugin:** name Fable 5.2 as the current Fable model ID ([#3559](https://github.com/laurigates/claude-plugins/issues/3559)) ([5c17031](https://github.com/laurigates/claude-plugins/commit/5c17031e24b9cfe4fb14d2a81932be046a6648f1)), closes [#3542](https://github.com/laurigates/claude-plugins/issues/3542)

## [2.57.3](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.57.2...agent-patterns-plugin-v2.57.3) (2026-11-09)


### Documentation

* **agent-patterns-plugin:** PAL listmodels trusts placeholder keys; Go monthly limit ([c3e200e](https://github.com/laurigates/claude-plugins/commit/c3e200edc5d5f7fa4490c14d149b327c850772c2))

## [2.57.2](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.57.1...agent-patterns-plugin-v2.57.2) (2026-11-07)


### Bug Fixes

* **agent-patterns-plugin:** state when SendMessage-resume re-enters a worktree ([#3506](https://github.com/laurigates/claude-plugins/issues/3506)) ([5060735](https://github.com/laurigates/claude-plugins/commit/506073594f7e39b7620c172d6731b360647efb61))

## [2.57.1](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.57.0...agent-patterns-plugin-v2.57.1) (2026-11-07)


### Bug Fixes

* **hooks-plugin:** warn when .claude/worktrees/ is not git-ignored ([#3457](https://github.com/laurigates/claude-plugins/issues/3457)) ([d6003c5](https://github.com/laurigates/claude-plugins/commit/d6003c5905389bc2026473a685b8fa7787b69323))

## [2.57.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.56.2...agent-patterns-plugin-v2.57.0) (2026-11-07)


### Features

* **testing-plugin,documentation-plugin,code-quality-plugin:** promote comfyui-nodes measurement rules to skills ([#3476](https://github.com/laurigates/claude-plugins/issues/3476)) ([03293ef](https://github.com/laurigates/claude-plugins/commit/03293efee8a22bfc2a530de315a171602196310a))

## [2.56.2](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.56.1...agent-patterns-plugin-v2.56.2) (2026-11-06)


### Documentation

* **rules:** apply Claude Code 2.1.303–2.1.316 changelog follow-ups ([#3427](https://github.com/laurigates/claude-plugins/issues/3427)) ([2c3fb99](https://github.com/laurigates/claude-plugins/commit/2c3fb99a446c6a59913e67635b33bdad362ff180))

## [2.56.1](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.56.0...agent-patterns-plugin-v2.56.1) (2026-11-03)


### Bug Fixes

* **git-plugin:** tell delegated agents to hand back on a pr-metadata block ([#3391](https://github.com/laurigates/claude-plugins/issues/3391)) ([ec6cd22](https://github.com/laurigates/claude-plugins/commit/ec6cd221382d57ee750dc74ec6f530870991c708))

## [2.56.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.55.1...agent-patterns-plugin-v2.56.0) (2026-11-02)


### Features

* **agent-patterns-plugin:** drafts state why they are drafts ([#3315](https://github.com/laurigates/claude-plugins/issues/3315)) ([ff2681b](https://github.com/laurigates/claude-plugins/commit/ff2681b4997435ed48a6f8ec50e938a6267ac071))
* **configure-plugin:** add machine-readable repo baseline policy and validator ([#3319](https://github.com/laurigates/claude-plugins/issues/3319)) ([8859ee4](https://github.com/laurigates/claude-plugins/commit/8859ee43baffe415cdc6cadf81b23a6427372cce))
* **scripts:** guard placement phrases in the positional-reference check ([22be666](https://github.com/laurigates/claude-plugins/commit/22be666dccbff2f319055b78db28d3cdb76b51ae)), closes [#2955](https://github.com/laurigates/claude-plugins/issues/2955)


### Documentation

* **agent-patterns-plugin:** point mcp-management at the repo-baseline policy ([2777afa](https://github.com/laurigates/claude-plugins/commit/2777afa3fbea9ee9fa0f3da61b3bc5449ad5d3c1)), closes [#3321](https://github.com/laurigates/claude-plugins/issues/3321)

## [2.55.1](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.55.0...agent-patterns-plugin-v2.55.1) (2026-10-29)


### Documentation

* **agent-patterns-plugin:** record PAL review timeouts, the OpenCode Go usage cap and unreliable high findings ([#3240](https://github.com/laurigates/claude-plugins/issues/3240)) ([cc051f3](https://github.com/laurigates/claude-plugins/commit/cc051f39d11d30e285c597bd8ec814146ab3a56b))
* record workflow landing, external-review and merge-pin learnings ([#3267](https://github.com/laurigates/claude-plugins/issues/3267)) ([854cbd6](https://github.com/laurigates/claude-plugins/commit/854cbd6c0f7dab29897c10e8351e5ba6b0133a8a))

## [2.55.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.54.0...agent-patterns-plugin-v2.55.0) (2026-10-27)


### Features

* **agent-patterns-plugin:** add recon-map workflow template to verify-before-plan ([#3245](https://github.com/laurigates/claude-plugins/issues/3245)) ([c45f12b](https://github.com/laurigates/claude-plugins/commit/c45f12bb54969d8490d761c24e79fea24acb92db))

## [2.54.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.53.0...agent-patterns-plugin-v2.54.0) (2026-10-27)


### Features

* **agent-patterns-plugin:** ship find-verify and design-review harnesses for adversarial-review ([#3243](https://github.com/laurigates/claude-plugins/issues/3243)) ([73ad28b](https://github.com/laurigates/claude-plugins/commit/73ad28b444c262c5687f6fdd3448d81f1b20c51a))

## [2.53.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.52.1...agent-patterns-plugin-v2.53.0) (2026-10-23)


### Features

* **workflow-orchestration-plugin:** add --recon pre-wave checks to workflow-preflight ([#3144](https://github.com/laurigates/claude-plugins/issues/3144)) ([c1b94b5](https://github.com/laurigates/claude-plugins/commit/c1b94b5782a24923d3acb6f8d824a38b8fe298d0))


### Documentation

* **agent-patterns-plugin:** record opencode CLI traps for unattended review ([#3154](https://github.com/laurigates/claude-plugins/issues/3154)) ([983633b](https://github.com/laurigates/claude-plugins/commit/983633b146f7b6140005f5dc790822161182b9dd))

## [2.52.1](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.52.0...agent-patterns-plugin-v2.52.1) (2026-10-22)


### Documentation

* **rules:** apply the Claude Code 2.1.296–2.1.303 changelog follow-ups ([#3162](https://github.com/laurigates/claude-plugins/issues/3162)) ([d7ed199](https://github.com/laurigates/claude-plugins/commit/d7ed1997facacc4d2d64c1346d989c1da14e57cc)), closes [#3130](https://github.com/laurigates/claude-plugins/issues/3130)

## [2.52.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.51.0...agent-patterns-plugin-v2.52.0) (2026-10-18)


### Features

* **agent-patterns-plugin:** task-shape model tiers for subagents and workflows ([#3117](https://github.com/laurigates/claude-plugins/issues/3117)) ([60564e3](https://github.com/laurigates/claude-plugins/commit/60564e38b0c6ca302d29dfe89abf549d32ae79fe))

## [2.51.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.50.4...agent-patterns-plugin-v2.51.0) (2026-10-18)


### Features

* **agent-patterns-plugin:** add a mutation-check helper so probes need no raw sed -i ([#3090](https://github.com/laurigates/claude-plugins/issues/3090)) ([f81d380](https://github.com/laurigates/claude-plugins/commit/f81d3801e854962ab4dbebc2308514e5c91f991f))

## [2.50.4](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.50.3...agent-patterns-plugin-v2.50.4) (2026-10-17)


### Documentation

* **agent-patterns-plugin:** diagnose an MCP server running stale argv after a config edit ([#3067](https://github.com/laurigates/claude-plugins/issues/3067)) ([82943bb](https://github.com/laurigates/claude-plugins/commit/82943bb08083effb641d1969cf5393cd577d2449))

## [2.50.3](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.50.2...agent-patterns-plugin-v2.50.3) (2026-10-13)


### Bug Fixes

* **agent-patterns-plugin:** MCP and tool-result facts from Claude Code 2.1.284–2.1.296 ([#3076](https://github.com/laurigates/claude-plugins/issues/3076)) ([453c300](https://github.com/laurigates/claude-plugins/commit/453c300dfbb383d9df6c57bd67053d82abf252fc))

## [2.50.2](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.50.1...agent-patterns-plugin-v2.50.2) (2026-10-10)


### Bug Fixes

* **agents-plugin:** drop the inert context: fork key, use tools: in agent examples, and make the pi model pin explicit ([#2969](https://github.com/laurigates/claude-plugins/issues/2969)) ([4b120a7](https://github.com/laurigates/claude-plugins/commit/4b120a76e3eb9d8d5859b8fcf44aec9a25f9d710))

## [2.50.1](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.50.0...agent-patterns-plugin-v2.50.1) (2026-10-10)


### Bug Fixes

* **agent-patterns-plugin:** meta-context-diet consumer sweep and commit deferral, PAL anchoring and stdio smoke-test notes ([#2978](https://github.com/laurigates/claude-plugins/issues/2978)) ([bdef313](https://github.com/laurigates/claude-plugins/commit/bdef313ee3da9be6caa6ee36bd399650513aaf0c))

## [2.50.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.49.4...agent-patterns-plugin-v2.50.0) (2026-10-10)


### Features

* **agent-patterns-plugin:** scope merge authority per stage and add a context-budget clause to dispatch briefs ([#2990](https://github.com/laurigates/claude-plugins/issues/2990)) ([0f099b3](https://github.com/laurigates/claude-plugins/commit/0f099b3200a2edcf31b4dd1844ddb04f5b3e2527))

## [2.49.4](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.49.3...agent-patterns-plugin-v2.49.4) (2026-10-07)


### Bug Fixes

* **skills:** point at anchors, not directions — ratchet + reference-file guard ([#2941](https://github.com/laurigates/claude-plugins/issues/2941)) ([47b65fa](https://github.com/laurigates/claude-plugins/commit/47b65faf0fd141ca5dff9cf435717196e385b115))

## [2.49.3](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.49.2...agent-patterns-plugin-v2.49.3) (2026-10-07)


### Code Refactoring

* **agent-patterns-plugin:** move reference material out of oversized SKILL.md bodies ([#2920](https://github.com/laurigates/claude-plugins/issues/2920)) ([1350d60](https://github.com/laurigates/claude-plugins/commit/1350d60c6a152daf8cb30b3a26b44efc1723c3fe))

## [2.49.2](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.49.1...agent-patterns-plugin-v2.49.2) (2026-10-05)


### Documentation

* **agent-patterns-plugin:** add the session-header and User-Agent rejections to the direct OpenCode Go route ([#2899](https://github.com/laurigates/claude-plugins/issues/2899)) ([4d4557a](https://github.com/laurigates/claude-plugins/commit/4d4557a1e131cd7d4a09b726bfee2e30192950af))

## [2.49.1](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.49.0...agent-patterns-plugin-v2.49.1) (2026-10-05)


### Documentation

* **rules:** lean agent-coworker-detection.md to its always-on invariants ([#2882](https://github.com/laurigates/claude-plugins/issues/2882)) ([3f29b53](https://github.com/laurigates/claude-plugins/commit/3f29b538ed5eee32bfef6ea22bb0f685aeffda1f)), closes [#2140](https://github.com/laurigates/claude-plugins/issues/2140)
* **rules:** move general glossary out of always-loaded terminology rule ([#2883](https://github.com/laurigates/claude-plugins/issues/2883)) ([3cb106d](https://github.com/laurigates/claude-plugins/commit/3cb106d0d8a42310bceed08a1f4d4b9bd2116bbe)), closes [#2140](https://github.com/laurigates/claude-plugins/issues/2140)
* **rules:** split agent-development.md and move teams/SDK detail into skills ([#2884](https://github.com/laurigates/claude-plugins/issues/2884)) ([147ed17](https://github.com/laurigates/claude-plugins/commit/147ed1737bd5d72936c6cc02ad3f3f1c92622abe))

## [2.49.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.48.0...agent-patterns-plugin-v2.49.0) (2026-10-01)


### Features

* **agent-patterns-plugin:** fail execution-grounded-review only on new regressions ([#2878](https://github.com/laurigates/claude-plugins/issues/2878)) ([8b73ee0](https://github.com/laurigates/claude-plugins/commit/8b73ee0aeaff0bbed9e31d8fe8967996a1bbbec7))

## [2.48.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.47.2...agent-patterns-plugin-v2.48.0) (2026-10-01)


### Features

* **agent-patterns-plugin:** require narrative-changing limitations before the verdict in execution-grounded-review ([#2871](https://github.com/laurigates/claude-plugins/issues/2871)) ([785b0d9](https://github.com/laurigates/claude-plugins/commit/785b0d9802399823dffcda7cfb86f883e2524584)), closes [#2870](https://github.com/laurigates/claude-plugins/issues/2870)

## [2.47.2](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.47.1...agent-patterns-plugin-v2.47.2) (2026-09-28)


### Bug Fixes

* **plugins:** quote CLAUDE_PLUGIN_ROOT in hook commands; apply 2.1.279-2.1.283 changelog review ([#2854](https://github.com/laurigates/claude-plugins/issues/2854)) ([3e15bf9](https://github.com/laurigates/claude-plugins/commit/3e15bf961986c0f475785fbac9b777d4f6ec4995))

## [2.47.1](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.47.0...agent-patterns-plugin-v2.47.1) (2026-09-26)


### Bug Fixes

* **repo:** close the open review items left on [#2814](https://github.com/laurigates/claude-plugins/issues/2814) ([#2825](https://github.com/laurigates/claude-plugins/issues/2825)) ([8c5ed57](https://github.com/laurigates/claude-plugins/commit/8c5ed574c580b6dedd152a0a395c9cb694bdf8bd))

## [2.47.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.46.0...agent-patterns-plugin-v2.47.0) (2026-09-24)


### Features

* **skills:** wave-2 skill homes for promoted always-loaded rules ([#2814](https://github.com/laurigates/claude-plugins/issues/2814)) ([7896233](https://github.com/laurigates/claude-plugins/commit/7896233c7c6c5663725beff7b3f50778eb15d559))

## [2.46.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.45.9...agent-patterns-plugin-v2.46.0) (2026-09-24)


### Features

* **pi:** document the pi extension triad and probe pi-mcp-adapter in pi-adapter-check ([#2799](https://github.com/laurigates/claude-plugins/issues/2799)) ([2ecdd7a](https://github.com/laurigates/claude-plugins/commit/2ecdd7aca8e2d0431246388237ce4f5cd799f272))
* **plugins:** add state-packet ordering fields and bounded trace attribution ([#2775](https://github.com/laurigates/claude-plugins/issues/2775)) ([520d551](https://github.com/laurigates/claude-plugins/commit/520d5517307813405b1c7babd737c20a92715cc2)), closes [#2693](https://github.com/laurigates/claude-plugins/issues/2693) [#2694](https://github.com/laurigates/claude-plugins/issues/2694)

## [2.45.9](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.45.8...agent-patterns-plugin-v2.45.9) (2026-09-24)


### Bug Fixes

* **project-plugin:** catch bare tool removals and retire TaskOutput ([#2752](https://github.com/laurigates/claude-plugins/issues/2752)) ([2e07766](https://github.com/laurigates/claude-plugins/commit/2e07766617d92e8955e9939014e949836b6356ba))

## [2.45.8](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.45.7...agent-patterns-plugin-v2.45.8) (2026-09-24)


### Bug Fixes

* **agent-patterns-plugin:** describe context: fork as a skill field, not an agent field ([#2739](https://github.com/laurigates/claude-plugins/issues/2739)) ([7057211](https://github.com/laurigates/claude-plugins/commit/70572111b1fe66ca7502dc021b0c84ddbac6b772))

## [2.45.7](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.45.6...agent-patterns-plugin-v2.45.7) (2026-09-19)


### Documentation

* **agent-patterns-plugin:** document Workflow agent unreachability and post-run branch pinning ([9fea9a6](https://github.com/laurigates/claude-plugins/commit/9fea9a650fe3c5fd9316847e0d7f9c9f0a9267d0)), closes [#2614](https://github.com/laurigates/claude-plugins/issues/2614)

## [2.45.6](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.45.5...agent-patterns-plugin-v2.45.6) (2026-09-17)


### Documentation

* **rules:** add sandbox credential controls and narrow the parallel-query premise ([#2680](https://github.com/laurigates/claude-plugins/issues/2680)) ([d84627d](https://github.com/laurigates/claude-plugins/commit/d84627dfddf803ff18d5a6b05e3cf5549b5f523c))
* **rules:** apply verified changelog findings for sandbox, workflow, MCP rules ([d84627d](https://github.com/laurigates/claude-plugins/commit/d84627dfddf803ff18d5a6b05e3cf5549b5f523c)), closes [#2623](https://github.com/laurigates/claude-plugins/issues/2623) [#2656](https://github.com/laurigates/claude-plugins/issues/2656)

## [2.45.5](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.45.4...agent-patterns-plugin-v2.45.5) (2026-09-05)


### Documentation

* **multi-model-delegation:** add the direct OpenCode Go gateway mechanics ([#2601](https://github.com/laurigates/claude-plugins/issues/2601)) ([e6ec35f](https://github.com/laurigates/claude-plugins/commit/e6ec35f62d5010b3890ca8219d0c783517e69c7d))

## [2.45.4](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.45.3...agent-patterns-plugin-v2.45.4) (2026-09-03)


### Bug Fixes

* **ci:** restore four scheduled-audit signals that were reporting nothing, or nonsense ([#2576](https://github.com/laurigates/claude-plugins/issues/2576)) ([de4337c](https://github.com/laurigates/claude-plugins/commit/de4337c7776ba7531cbe923fe016df78ef9b7e8c))

## [2.45.3](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.45.2...agent-patterns-plugin-v2.45.3) (2026-09-02)


### Code Refactoring

* promote the two orphaned agent-CLI rules to plugin skills ([#2566](https://github.com/laurigates/claude-plugins/issues/2566)) ([faa979a](https://github.com/laurigates/claude-plugins/commit/faa979ad87aaeb539265c2f07fa98f036570bf44))

## [2.45.2](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.45.1...agent-patterns-plugin-v2.45.2) (2026-09-02)


### Bug Fixes

* **plugins:** adapt rules, skills, agents, and guards for Claude Fable 5.1 ([#2561](https://github.com/laurigates/claude-plugins/issues/2561)) ([b9e1101](https://github.com/laurigates/claude-plugins/commit/b9e11016b20c42b0ff95c5fef57e98584a4e7c07))


### Documentation

* **agent-patterns:** scope the cold-read gate to artifacts published into rendered surfaces ([#2565](https://github.com/laurigates/claude-plugins/issues/2565)) ([6553f37](https://github.com/laurigates/claude-plugins/commit/6553f3715f2470de96e29785504dfd3ab16e3883))

## [2.45.1](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.45.0...agent-patterns-plugin-v2.45.1) (2026-08-29)


### Documentation

* **agent-patterns:** two result traps — pipes eat exit codes, wraps defeat greps ([#2519](https://github.com/laurigates/claude-plugins/issues/2519)) ([3a07ecb](https://github.com/laurigates/claude-plugins/commit/3a07ecb84faaf476a30ee9e85c49676012493b54))

## [2.45.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.44.0...agent-patterns-plugin-v2.45.0) (2026-08-27)


### Features

* **agent-patterns-plugin:** name the stderr-suppression trap in tool-result-traps ([#2505](https://github.com/laurigates/claude-plugins/issues/2505)) ([7a62cce](https://github.com/laurigates/claude-plugins/commit/7a62cceab3fcd0b3fbf5835a83b3f2b9090a1461))

## [2.44.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.43.2...agent-patterns-plugin-v2.44.0) (2026-08-26)


### Features

* **agent-patterns-plugin:** catalogue the two search negatives that produced a false "does not exist" ([#2508](https://github.com/laurigates/claude-plugins/issues/2508)) ([cca7f59](https://github.com/laurigates/claude-plugins/commit/cca7f59ee3c3b2d21f6371bfa2d19e6663fa9cd6))

## [2.43.2](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.43.1...agent-patterns-plugin-v2.43.2) (2026-08-23)


### Documentation

* **agent-patterns-plugin:** document isolation: "remote" dispatch and local-worktree recovery ([#2485](https://github.com/laurigates/claude-plugins/issues/2485)) ([9ec83af](https://github.com/laurigates/claude-plugins/commit/9ec83af34ecc87c5dbdec87f9754bada40d060d5))

## [2.43.1](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.43.0...agent-patterns-plugin-v2.43.1) (2026-08-22)


### Bug Fixes

* **agent-patterns-plugin:** derive PAL's MCP tool prefix instead of hardcoding it ([3f57aca](https://github.com/laurigates/claude-plugins/commit/3f57acab6c7b35ab396a3a7b3a59caec56839b36)), closes [#2437](https://github.com/laurigates/claude-plugins/issues/2437)

## [2.43.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.42.0...agent-patterns-plugin-v2.43.0) (2026-08-21)


### Features

* **agent-patterns-plugin:** add tool-result-traps skill ([#2472](https://github.com/laurigates/claude-plugins/issues/2472)) ([627b0f6](https://github.com/laurigates/claude-plugins/commit/627b0f69b82fccdf182123aaca97bf8b3fc003bd))

## [2.42.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.41.0...agent-patterns-plugin-v2.42.0) (2026-08-20)


### Features

* **agent-patterns-plugin:** fold fan-out burst-limit and usage-limit recovery into parallel-agent-dispatch ([f9b51ae](https://github.com/laurigates/claude-plugins/commit/f9b51aeec41e46872372210278afe441029ff66f)), closes [#353](https://github.com/laurigates/claude-plugins/issues/353)


### Documentation

* repoint promoted-rule references and refresh catalog counts ([e9ad977](https://github.com/laurigates/claude-plugins/commit/e9ad97793e86fd81ba3670ba23d4f9b42ee9ed68)), closes [#353](https://github.com/laurigates/claude-plugins/issues/353)

## [2.41.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.40.0...agent-patterns-plugin-v2.41.0) (2026-08-15)


### Features

* **agent-patterns-plugin:** promote the three critique-quality findings into cold-read-gate ([#2399](https://github.com/laurigates/claude-plugins/issues/2399)) ([0f72751](https://github.com/laurigates/claude-plugins/commit/0f727518ecdf7963ce117983138058d82b0d2459)), closes [#2347](https://github.com/laurigates/claude-plugins/issues/2347)


### Bug Fixes

* **agent-patterns-plugin:** clear the parallel-agent-dispatch size ERROR and document the deleted-worktree hazard ([e3519b8](https://github.com/laurigates/claude-plugins/commit/e3519b81b51462b19f29c773ebb25ba2e3f407d0)), closes [#2143](https://github.com/laurigates/claude-plugins/issues/2143) [#2372](https://github.com/laurigates/claude-plugins/issues/2372)
* **agent-patterns-plugin:** relocate parallel-agent-dispatch material into references/ and document the deleted-worktree hazard ([#2395](https://github.com/laurigates/claude-plugins/issues/2395)) ([e3519b8](https://github.com/laurigates/claude-plugins/commit/e3519b81b51462b19f29c773ebb25ba2e3f407d0))

## [2.40.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.39.0...agent-patterns-plugin-v2.40.0) (2026-08-15)


### Features

* **agent-patterns-plugin:** verify the consolidate destination is current ([#2393](https://github.com/laurigates/claude-plugins/issues/2393)) ([f29be69](https://github.com/laurigates/claude-plugins/commit/f29be6911115c77f9e784500368e989b8538b198)), closes [#2176](https://github.com/laurigates/claude-plugins/issues/2176)

## [2.39.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.38.1...agent-patterns-plugin-v2.39.0) (2026-08-13)


### Features

* **agent-patterns:** meta-local-notes — verify a CLAUDE.local.md before trimming it ([#2380](https://github.com/laurigates/claude-plugins/issues/2380)) ([1bd9efe](https://github.com/laurigates/claude-plugins/commit/1bd9efea908d2fe81a589bfcab599302ed86eefe))

## [2.38.1](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.38.0...agent-patterns-plugin-v2.38.1) (2026-08-12)


### Documentation

* **agent-patterns-plugin:** assign concurrent agents distinct scratchpad paths ([#2370](https://github.com/laurigates/claude-plugins/issues/2370)) ([871c64b](https://github.com/laurigates/claude-plugins/commit/871c64b270e166fa8f89400b2514706ca8389a90))

## [2.38.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.37.5...agent-patterns-plugin-v2.38.0) (2026-08-08)


### Features

* **agent-patterns-plugin:** cover the stale cached git MCP source ([#2326](https://github.com/laurigates/claude-plugins/issues/2326)) ([83f6b74](https://github.com/laurigates/claude-plugins/commit/83f6b74d30ec9128a22f108ecdfd399d7f8e1eca))

## [2.37.5](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.37.4...agent-patterns-plugin-v2.37.5) (2026-08-07)


### Code Refactoring

* **agent-patterns-plugin:** land the Tier C schema and prose deltas, no harness ([#2283](https://github.com/laurigates/claude-plugins/issues/2283)) ([9a1c5e7](https://github.com/laurigates/claude-plugins/commit/9a1c5e70fa0f25467f4b3d8e67c564052c4b3671)), closes [#2173](https://github.com/laurigates/claude-plugins/issues/2173)

## [2.37.4](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.37.3...agent-patterns-plugin-v2.37.4) (2026-07-29)


### Code Refactoring

* **agent-patterns-plugin:** split parallel-agent-dispatch into references/ ([#2207](https://github.com/laurigates/claude-plugins/issues/2207)) ([fae2307](https://github.com/laurigates/claude-plugins/commit/fae230775286f2a4e4d4a509e7e96950bef85b0a)), closes [#2143](https://github.com/laurigates/claude-plugins/issues/2143)

## [2.37.3](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.37.2...agent-patterns-plugin-v2.37.3) (2026-07-29)


### Code Refactoring

* **agent-patterns-plugin:** apply the demoted body-section mandates ([#2201](https://github.com/laurigates/claude-plugins/issues/2201)) ([ccb6457](https://github.com/laurigates/claude-plugins/commit/ccb6457a738ecc27202ecf440b4cd3b13f6fbe28)), closes [#2141](https://github.com/laurigates/claude-plugins/issues/2141)

## [2.37.2](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.37.1...agent-patterns-plugin-v2.37.2) (2026-07-28)


### Code Refactoring

* **agent-patterns-plugin:** extract parallel-agent-dispatch material to REFERENCE.md ([#2189](https://github.com/laurigates/claude-plugins/issues/2189)) ([926814e](https://github.com/laurigates/claude-plugins/commit/926814e6807063b56e0b6f4aa17edbf35473649a)), closes [#2174](https://github.com/laurigates/claude-plugins/issues/2174)

## [2.37.1](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.37.0...agent-patterns-plugin-v2.37.1) (2026-07-28)


### Documentation

* **agent-patterns-plugin:** a refuted model claim can still mark a real gap ([#2177](https://github.com/laurigates/claude-plugins/issues/2177)) ([84de81a](https://github.com/laurigates/claude-plugins/commit/84de81a3f42bfc12b3cb7c9329da3bac737424a2))

## [2.37.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.36.0...agent-patterns-plugin-v2.37.0) (2026-07-27)


### Features

* **agent-patterns-plugin:** encode PAL attachment budgets and the curated-excerpt-bundle pattern ([#2151](https://github.com/laurigates/claude-plugins/issues/2151)) ([fa623b2](https://github.com/laurigates/claude-plugins/commit/fa623b2a8152d51b51f486dc74fa7590d975bdc2))

## [2.36.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.35.1...agent-patterns-plugin-v2.36.0) (2026-07-17)


### Features

* **agent-patterns-plugin:** add multi-model-delegation skill ([#2084](https://github.com/laurigates/claude-plugins/issues/2084)) ([b444da8](https://github.com/laurigates/claude-plugins/commit/b444da8c9dfc44555ff1951e806de8a71ff8837b))

## [2.35.1](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.35.0...agent-patterns-plugin-v2.35.1) (2026-07-17)


### Bug Fixes

* **agent-patterns-plugin:** specify synchronous cold-read-gate reader execution ([#2073](https://github.com/laurigates/claude-plugins/issues/2073)) ([936d378](https://github.com/laurigates/claude-plugins/commit/936d378080a2877af39b899fcdfe7ff53e4bf4e9))

## [2.35.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.34.0...agent-patterns-plugin-v2.35.0) (2026-07-14)


### Features

* **agent-patterns:** teach mcp-server-authoring to report progress ([#2059](https://github.com/laurigates/claude-plugins/issues/2059)) ([882ded2](https://github.com/laurigates/claude-plugins/commit/882ded2305a848a1169e23691125bdba216f54da))

## [2.34.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.33.0...agent-patterns-plugin-v2.34.0) (2026-07-09)


### Features

* **agent-patterns-plugin:** add expose-tunable-knob skill ([#2029](https://github.com/laurigates/claude-plugins/issues/2029)) ([a2fbeac](https://github.com/laurigates/claude-plugins/commit/a2fbeac7c249a4abeb25f5a13dbbb54009f17d8f))

## [2.33.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.32.0...agent-patterns-plugin-v2.33.0) (2026-07-09)


### Features

* **agent-patterns-plugin:** document post-add MCP approval gate in mcp-management ([#2031](https://github.com/laurigates/claude-plugins/issues/2031)) ([a54e0b6](https://github.com/laurigates/claude-plugins/commit/a54e0b6f4fbff11c2c0d8ffc8639aca6f3d9f85a))

## [2.32.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.31.0...agent-patterns-plugin-v2.32.0) (2026-07-05)


### Features

* **agent-patterns-plugin:** add target-branch preflight to parallel-agent-dispatch ([#1991](https://github.com/laurigates/claude-plugins/issues/1991)) ([67d2651](https://github.com/laurigates/claude-plugins/commit/67d265153c406a09c330508961cdf17034af30cd)), closes [#1969](https://github.com/laurigates/claude-plugins/issues/1969)
* **agent-patterns-plugin:** guard operation-sequence divergence in execution-grounded-review ([#1990](https://github.com/laurigates/claude-plugins/issues/1990)) ([86be589](https://github.com/laurigates/claude-plugins/commit/86be589dc226b2e231a500ecb37c7ae9d28e9053)), closes [#1968](https://github.com/laurigates/claude-plugins/issues/1968)

## [2.31.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.30.5...agent-patterns-plugin-v2.31.0) (2026-07-04)


### Features

* **agent-patterns-plugin:** deepen mcp-server-authoring's build path ([#1932](https://github.com/laurigates/claude-plugins/issues/1932)) ([21c0b39](https://github.com/laurigates/claude-plugins/commit/21c0b399cb340476a8dc2e3980be85687d2fea4d)), closes [#1922](https://github.com/laurigates/claude-plugins/issues/1922)

## [2.30.5](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.30.4...agent-patterns-plugin-v2.30.5) (2026-07-02)


### Documentation

* replace Scalr references with the tofu-in-GitHub-Actions gitops flow ([#1907](https://github.com/laurigates/claude-plugins/issues/1907)) ([be6d80c](https://github.com/laurigates/claude-plugins/commit/be6d80cafeaf29de2ce18cebb1a67819a2f3a2b9))

## [2.30.4](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.30.3...agent-patterns-plugin-v2.30.4) (2026-07-01)


### Documentation

* **agent-patterns-plugin:** document Workflow resumeFromRunId worktree re-run hazard ([#1898](https://github.com/laurigates/claude-plugins/issues/1898)) ([e87515b](https://github.com/laurigates/claude-plugins/commit/e87515bac666ca3932857c871a5f3024dd048f17))

## [2.30.3](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.30.2...agent-patterns-plugin-v2.30.3) (2026-06-29)


### Documentation

* **agent-patterns-plugin:** gate waves on a green PR, not just a landed merge ([#1880](https://github.com/laurigates/claude-plugins/issues/1880)) ([cd6a31f](https://github.com/laurigates/claude-plugins/commit/cd6a31f96cf394e4e117a08538c2abaaf6ffb6fb))

## [2.30.2](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.30.1...agent-patterns-plugin-v2.30.2) (2026-06-28)


### Documentation

* **agent-patterns-plugin:** document nested-repo worktree-isolation pitfall ([#1861](https://github.com/laurigates/claude-plugins/issues/1861)) ([c360e6f](https://github.com/laurigates/claude-plugins/commit/c360e6f0b883273c11f1569cbcfaa08a55d5b1e0))

## [2.30.1](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.30.0...agent-patterns-plugin-v2.30.1) (2026-06-28)


### Bug Fixes

* **agents-plugin:** add completion manifest + batch cap to refactor agent ([#1853](https://github.com/laurigates/claude-plugins/issues/1853)) ([9b690bd](https://github.com/laurigates/claude-plugins/commit/9b690bd0430530eefe7d1224c2f2c1ae853a620e))

## [2.30.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.29.2...agent-patterns-plugin-v2.30.0) (2026-06-23)


### Features

* add execution-grounded-review skill and software-design-plugin ([#1770](https://github.com/laurigates/claude-plugins/issues/1770)) ([9df5a28](https://github.com/laurigates/claude-plugins/commit/9df5a28bc766593340699118a5b57de42a558c08))

## [2.29.2](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.29.1...agent-patterns-plugin-v2.29.2) (2026-06-23)


### Bug Fixes

* **agent-patterns-plugin:** rework agent-teams for implicit-team model ([#1772](https://github.com/laurigates/claude-plugins/issues/1772)) ([be9a44e](https://github.com/laurigates/claude-plugins/commit/be9a44ef6d2f83ec7e583fa4a882b37a2cd8b824))

## [2.29.1](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.29.0...agent-patterns-plugin-v2.29.1) (2026-06-22)


### Documentation

* **agent-patterns-plugin:** document GIT_DIR-export worktree leak + burst-retry cleanup ([#1746](https://github.com/laurigates/claude-plugins/issues/1746)) ([37c0972](https://github.com/laurigates/claude-plugins/commit/37c09721c5598f9667bf20b8fc4a17fafdcf9045))

## [2.29.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.28.0...agent-patterns-plugin-v2.29.0) (2026-06-22)


### Features

* **agent-patterns-plugin:** document Skill-less agentType for read-only fan-out ([#1740](https://github.com/laurigates/claude-plugins/issues/1740)) ([7f918c1](https://github.com/laurigates/claude-plugins/commit/7f918c1b7a0f754260f5d34d2969c693bb704e0b))

## [2.28.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.27.0...agent-patterns-plugin-v2.28.0) (2026-06-22)


### Features

* **workflow-orchestration-plugin:** gate checkpoint phases on an independent verifier ([#1737](https://github.com/laurigates/claude-plugins/issues/1737)) ([165d048](https://github.com/laurigates/claude-plugins/commit/165d0486225ef1d58587ef5547611562eaefd2db))

## [2.27.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.26.1...agent-patterns-plugin-v2.27.0) (2026-06-21)


### Features

* **agent-patterns-plugin:** add adversarial-review posture skill ([#1731](https://github.com/laurigates/claude-plugins/issues/1731)) ([a4a5f97](https://github.com/laurigates/claude-plugins/commit/a4a5f9710d3511310646e9e027ad61f30bd603c4))

## [2.26.1](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.26.0...agent-patterns-plugin-v2.26.1) (2026-06-20)


### Documentation

* **agent-patterns-plugin:** warn SendMessage-resume loses worktree isolation ([#1715](https://github.com/laurigates/claude-plugins/issues/1715)) ([020a31b](https://github.com/laurigates/claude-plugins/commit/020a31b94e7751693a6752a11b29ae4d88b70d35))

## [2.26.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.25.0...agent-patterns-plugin-v2.26.0) (2026-06-18)


### Features

* **agent-patterns-plugin:** add mcp-server-authoring skill ([#1697](https://github.com/laurigates/claude-plugins/issues/1697)) ([481704e](https://github.com/laurigates/claude-plugins/commit/481704e05e3fc9e4b18bc49085d57dc77134f492))

## [2.25.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.24.0...agent-patterns-plugin-v2.25.0) (2026-06-18)


### Features

* **scripts:** context-command execution harness + sweep 122 fragile Context commands ([#1690](https://github.com/laurigates/claude-plugins/issues/1690)) ([609342f](https://github.com/laurigates/claude-plugins/commit/609342f2c5b6b5f2ee555f83dbac1f5f3dd1f93d))

## [2.24.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.23.2...agent-patterns-plugin-v2.24.0) (2026-06-16)


### Features

* **agent-patterns-plugin:** add meta-context-diet skill ([#1672](https://github.com/laurigates/claude-plugins/issues/1672)) ([efc8c9f](https://github.com/laurigates/claude-plugins/commit/efc8c9f43992b0e5701081973b0c9da9ebbc7bfb))

## [2.23.2](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.23.1...agent-patterns-plugin-v2.23.2) (2026-06-15)


### Bug Fixes

* **project-plugin:** prune .claude/worktrees/ in analyze-skills.sh ([#1658](https://github.com/laurigates/claude-plugins/issues/1658)) ([56d2425](https://github.com/laurigates/claude-plugins/commit/56d2425362becee180ceb84ebde0206258f89d8f))

## [2.23.1](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.23.0...agent-patterns-plugin-v2.23.1) (2026-06-14)


### Code Refactoring

* **agent-patterns-plugin:** extract oversized SKILL.md bodies to REFERENCE.md ([#1654](https://github.com/laurigates/claude-plugins/issues/1654)) ([d0f6a4f](https://github.com/laurigates/claude-plugins/commit/d0f6a4fb9be6bb9ca9f5d9750b982c70de2be5bc))

## [2.23.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.22.3...agent-patterns-plugin-v2.23.0) (2026-06-11)


### Features

* cold-read-gate + workflow-verify-before-filing skills ([#1588](https://github.com/laurigates/claude-plugins/issues/1588)) ([cec93b3](https://github.com/laurigates/claude-plugins/commit/cec93b3e4024cb02d29c962e6e809f82bfa08d60))

## [2.22.3](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.22.2...agent-patterns-plugin-v2.22.3) (2026-06-08)


### Documentation

* **rules:** sync hook/agent/plugin rules for changelog 2.1.138→2.1.159 ([#1537](https://github.com/laurigates/claude-plugins/issues/1537)) ([f282a48](https://github.com/laurigates/claude-plugins/commit/f282a4813a01de59f94ef185a7bfdbe8adfffb06))

## [2.22.2](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.22.1...agent-patterns-plugin-v2.22.2) (2026-06-07)


### Documentation

* refresh stale plugin-relationships diagram and guard it ([#1523](https://github.com/laurigates/claude-plugins/issues/1523)) ([#1533](https://github.com/laurigates/claude-plugins/issues/1533)) ([924025e](https://github.com/laurigates/claude-plugins/commit/924025eb378c1519b044fb65bbbf7cec922dbbb8))

## [2.22.1](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.22.0...agent-patterns-plugin-v2.22.1) (2026-06-06)


### Bug Fixes

* **agent-patterns:** guard worktree agents against cwd-reset leaking git writes into main repo ([#1480](https://github.com/laurigates/claude-plugins/issues/1480)) ([#1520](https://github.com/laurigates/claude-plugins/issues/1520)) ([156c334](https://github.com/laurigates/claude-plugins/commit/156c3342e0db2a4b24f4665e17c8adce04eb1e99))

## [2.22.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.21.6...agent-patterns-plugin-v2.22.0) (2026-06-06)


### Features

* **agent-patterns-plugin:** salvage worktree WIP when an isolated agent exits before StructuredOutput ([#1517](https://github.com/laurigates/claude-plugins/issues/1517)) ([a40fdd8](https://github.com/laurigates/claude-plugins/commit/a40fdd804cc71e973346f494e5075c9a1eb1d9ba))


### Documentation

* **agent-patterns-plugin:** advise conservative concurrency and rate-limit backoff in parallel-agent-dispatch ([#1518](https://github.com/laurigates/claude-plugins/issues/1518)) ([716c859](https://github.com/laurigates/claude-plugins/commit/716c85952a27ea11d691483ba02497f0d66dc9ad)), closes [#1490](https://github.com/laurigates/claude-plugins/issues/1490)

## [2.21.6](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.21.5...agent-patterns-plugin-v2.21.6) (2026-06-04)


### Bug Fixes

* resolve actionable open issues ([#1424](https://github.com/laurigates/claude-plugins/issues/1424), [#1425](https://github.com/laurigates/claude-plugins/issues/1425), [#1463](https://github.com/laurigates/claude-plugins/issues/1463)) ([#1500](https://github.com/laurigates/claude-plugins/issues/1500)) ([81afcee](https://github.com/laurigates/claude-plugins/commit/81afceeb292fed2feac4a0580f92501564c95866))

## [2.21.5](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.21.4...agent-patterns-plugin-v2.21.5) (2026-06-01)


### Bug Fixes

* **agent-patterns-plugin:** mandate loud-failure contract for dispatched agents ([#1471](https://github.com/laurigates/claude-plugins/issues/1471)) ([1e43509](https://github.com/laurigates/claude-plugins/commit/1e435092f166760fdbae7ac81d276688de64fb6b))

## [2.21.4](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.21.3...agent-patterns-plugin-v2.21.4) (2026-05-31)


### Documentation

* **agent-patterns-plugin:** document killed-agent worktree recovery ([#1465](https://github.com/laurigates/claude-plugins/issues/1465)) ([e8e82c3](https://github.com/laurigates/claude-plugins/commit/e8e82c34acc2ce3f54b8e87f04a21d0fcd3f52f8))

## [2.21.3](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.21.2...agent-patterns-plugin-v2.21.3) (2026-05-24)


### Code Refactoring

* **hooks-plugin:** merge claude-hooks-configuration into hooks-configuration ([#1384](https://github.com/laurigates/claude-plugins/issues/1384)) ([4ca1afd](https://github.com/laurigates/claude-plugins/commit/4ca1afdcd5af605b1c8e52d2a6ae55d44c83305d))

## [2.21.2](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.21.1...agent-patterns-plugin-v2.21.2) (2026-05-19)


### Bug Fixes

* **git-plugin:** detect transient worktree-isolation leaks in coworker check ([#1343](https://github.com/laurigates/claude-plugins/issues/1343)) ([7e7cb0c](https://github.com/laurigates/claude-plugins/commit/7e7cb0c9f002dc07237db45afd467f9c3610e672))

## [2.21.1](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.21.0...agent-patterns-plugin-v2.21.1) (2026-05-19)


### Code Refactoring

* **agent-patterns-plugin:** extract parallel-agent-dispatch reference material to REFERENCE.md ([b6a695b](https://github.com/laurigates/claude-plugins/commit/b6a695b6763fde14b998e5c5466df82bfaabc773)), closes [#1326](https://github.com/laurigates/claude-plugins/issues/1326)

## [2.21.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.20.2...agent-patterns-plugin-v2.21.0) (2026-05-14)


### Features

* **agent-patterns-plugin:** add verify-before-plan skill ([#1315](https://github.com/laurigates/claude-plugins/issues/1315)) ([46e3678](https://github.com/laurigates/claude-plugins/commit/46e3678438ee77095d9eac82c60a570af8b20a6a))

## [2.20.2](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.20.1...agent-patterns-plugin-v2.20.2) (2026-05-14)


### Documentation

* **agent-patterns-plugin:** document pre-commit stalls, rate-limit cascade, and agent self-verification in parallel-dispatch ([#1317](https://github.com/laurigates/claude-plugins/issues/1317)) ([7319709](https://github.com/laurigates/claude-plugins/commit/73197091ea6ff9d25ba3fd34a8ad0a2e292fe1c3))

## [2.20.1](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.20.0...agent-patterns-plugin-v2.20.1) (2026-05-14)


### Code Refactoring

* **agent-patterns-plugin:** tighten skill descriptions for listing budget ([7a5504b](https://github.com/laurigates/claude-plugins/commit/7a5504bc1b33ae1a7460513405b23e96e10bfe65))

## [2.20.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.19.0...agent-patterns-plugin-v2.20.0) (2026-05-09)


### Features

* **agent-patterns-plugin:** add meta-promote skill for cross-scope rule promotion ([#1291](https://github.com/laurigates/claude-plugins/issues/1291)) ([25fee42](https://github.com/laurigates/claude-plugins/commit/25fee4221c7e1f09d85c3a0ef1c50965ae98f585))

## [2.19.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.18.2...agent-patterns-plugin-v2.19.0) (2026-05-09)


### Features

* **plugins:** add check_skill_size() lint and trim 4 oversized SKILL.md bodies ([#1284](https://github.com/laurigates/claude-plugins/issues/1284)) ([20c97c9](https://github.com/laurigates/claude-plugins/commit/20c97c93337d52e739ab3619a6d6c473a89903b6))

## [2.18.2](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.18.1...agent-patterns-plugin-v2.18.2) (2026-05-09)


### Documentation

* trim oversized SKILL.md descriptions across 41 plugins ([#1265](https://github.com/laurigates/claude-plugins/issues/1265)) ([e13d9f4](https://github.com/laurigates/claude-plugins/commit/e13d9f46a010559082c6d5eb61b0cb891843bf97))

## [2.18.1](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.18.0...agent-patterns-plugin-v2.18.1) (2026-05-06)


### Documentation

* **agent-patterns-plugin:** document sub-agent constraint when spawning teams ([#1247](https://github.com/laurigates/claude-plugins/issues/1247)) ([bc49bde](https://github.com/laurigates/claude-plugins/commit/bc49bde048adce60b28966144b4cc90129906107))

## [2.18.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.17.2...agent-patterns-plugin-v2.18.0) (2026-05-04)


### Features

* **rules:** re-enable model: parameter for skills at the extremes ([#1232](https://github.com/laurigates/claude-plugins/issues/1232)) ([5abba3a](https://github.com/laurigates/claude-plugins/commit/5abba3aa13a9b7574e6a7aadd1a9dd7ca4dea812))

## [2.17.2](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.17.1...agent-patterns-plugin-v2.17.2) (2026-04-25)


### Bug Fixes

* **skills:** convert When to Use sections to required table format ([#1192](https://github.com/laurigates/claude-plugins/issues/1192)) ([4a52cb4](https://github.com/laurigates/claude-plugins/commit/4a52cb4f5cbc459e5df78d361891a91bbe1496ec))

## [2.17.1](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.17.0...agent-patterns-plugin-v2.17.1) (2026-04-25)


### Documentation

* **agent-patterns-plugin:** standardise When to Use tables ([#1184](https://github.com/laurigates/claude-plugins/issues/1184)) ([f117dfc](https://github.com/laurigates/claude-plugins/commit/f117dfc807ba57955eccd1b19b474ee59fff3bf2)), closes [#1156](https://github.com/laurigates/claude-plugins/issues/1156)

## [2.17.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.16.0...agent-patterns-plugin-v2.17.0) (2026-04-25)


### Features

* **agent-patterns-plugin:** add wave-based-dispatch skill for sequential WO chains ([#1152](https://github.com/laurigates/claude-plugins/issues/1152)) ([76bb8c7](https://github.com/laurigates/claude-plugins/commit/76bb8c7a46c4280afa2ce9cbbd412372bae30202)), closes [#1128](https://github.com/laurigates/claude-plugins/issues/1128)


### Documentation

* **agent-patterns-plugin:** codify verbatim-patch + agent-authors-prose ([#1150](https://github.com/laurigates/claude-plugins/issues/1150)) ([2b5da94](https://github.com/laurigates/claude-plugins/commit/2b5da94bc6f5cd3d952ed5d55797b6face6b61d9))
* **agent-patterns-plugin:** warn about worktree-isolated Edit/Write path resolution ([#1151](https://github.com/laurigates/claude-plugins/issues/1151)) ([e21d4dd](https://github.com/laurigates/claude-plugins/commit/e21d4dd729cd09155cfb427d9d30bb1eb80a3489)), closes [#1091](https://github.com/laurigates/claude-plugins/issues/1091)

## [2.16.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.15.0...agent-patterns-plugin-v2.16.0) (2026-04-24)


### Features

* **agent-patterns-plugin:** refine parallel-agent-dispatch and add exclusive-lock-dispatch ([#1131](https://github.com/laurigates/claude-plugins/issues/1131)) ([d243b9a](https://github.com/laurigates/claude-plugins/commit/d243b9ab404e468f24bb637256251e17ad934370))

## [2.15.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.14.0...agent-patterns-plugin-v2.15.0) (2026-04-21)


### Features

* **agent-patterns-plugin:** add parallel-agent-dispatch skill ([#1101](https://github.com/laurigates/claude-plugins/issues/1101)) ([e6841b6](https://github.com/laurigates/claude-plugins/commit/e6841b6ca1f0d069ec4f843863dd66e33c54eb40))

## [2.14.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.13.0...agent-patterns-plugin-v2.14.0) (2026-04-19)


### Features

* make skills discoverable by Claude's auto-invocation ([#1090](https://github.com/laurigates/claude-plugins/issues/1090)) ([cded1da](https://github.com/laurigates/claude-plugins/commit/cded1da1ebaf350cba1285b58ecadbbaa0eb01f6))

## [2.13.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.12.2...agent-patterns-plugin-v2.13.0) (2026-04-18)


### Features

* **agent-patterns-plugin:** add preflight checklist, refactor case study, and out-of-scope protocol ([#1082](https://github.com/laurigates/claude-plugins/issues/1082)) ([88c52b2](https://github.com/laurigates/claude-plugins/commit/88c52b27c0afd294a970a30b07590e56be2d0700))

## [2.12.2](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.12.1...agent-patterns-plugin-v2.12.2) (2026-04-17)


### Documentation

* update Claude Opus model references to 4.7 ([#1052](https://github.com/laurigates/claude-plugins/issues/1052)) ([9ffadc5](https://github.com/laurigates/claude-plugins/commit/9ffadc553de069f47efebd4d2c54ff89e47649fd))

## [2.12.1](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.12.0...agent-patterns-plugin-v2.12.1) (2026-04-08)


### Bug Fixes

* **blueprint-plugin:** remove model field from skills and fix invocation syntax ([#1007](https://github.com/laurigates/claude-plugins/issues/1007)) ([42e1e5b](https://github.com/laurigates/claude-plugins/commit/42e1e5b6c73d43e5de4b27cdee16e316de44d4c0))

## [2.12.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.11.0...agent-patterns-plugin-v2.12.0) (2026-03-09)


### Features

* **rules:** update rules for Claude Code 2.1.63-2.1.71 changes ([#917](https://github.com/laurigates/claude-plugins/issues/917)) ([20341e8](https://github.com/laurigates/claude-plugins/commit/20341e871fe7e91eb79d51aa02ad7bc9003a93e1))

## [2.11.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.10.0...agent-patterns-plugin-v2.11.0) (2026-03-08)


### Features

* **agent-patterns-plugin:** add plugin-settings skill ([#897](https://github.com/laurigates/claude-plugins/issues/897)) ([c42e574](https://github.com/laurigates/claude-plugins/commit/c42e574b8f525b79bdd15ceb3fb2b1d75a1e347e))

## [2.10.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.9.0...agent-patterns-plugin-v2.10.0) (2026-03-05)


### Features

* standardize shell script conventions and add linting ([#892](https://github.com/laurigates/claude-plugins/issues/892)) ([0eba700](https://github.com/laurigates/claude-plugins/commit/0eba7009728418bdef6355bd91fc9ee50c6982a8))

## [2.9.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.8.1...agent-patterns-plugin-v2.9.0) (2026-03-03)


### Features

* **agent-patterns-plugin:** add agent-teams skill ([#868](https://github.com/laurigates/claude-plugins/issues/868)) ([9af253e](https://github.com/laurigates/claude-plugins/commit/9af253e36f189a0f9550cfa5f19e38f9435d27cd)), closes [#860](https://github.com/laurigates/claude-plugins/issues/860)

## [2.8.1](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.8.0...agent-patterns-plugin-v2.8.1) (2026-03-02)


### Documentation

* **rules:** update rules and skills for Claude Code 2.1.50-2.1.63 ([#859](https://github.com/laurigates/claude-plugins/issues/859)) ([6c66021](https://github.com/laurigates/claude-plugins/commit/6c66021fefa205abfc4f575229e3bbb9cdc6263a))

## [2.8.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.7.2...agent-patterns-plugin-v2.8.0) (2026-02-27)


### Features

* add metadata fields to skill definitions across all plugins ([#828](https://github.com/laurigates/claude-plugins/issues/828)) ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))
* add skill invocation control via user-invocable and disable-model-invocation frontmatter ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))

## [2.7.2](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.7.1...agent-patterns-plugin-v2.7.2) (2026-02-26)


### Documentation

* **hooks-plugin:** document Claude Code 2.1.50 hook system enhancements ([#813](https://github.com/laurigates/claude-plugins/issues/813)) ([92f1b1d](https://github.com/laurigates/claude-plugins/commit/92f1b1dda1ba03918f283f9961c7a161dd3fdf70)), closes [#798](https://github.com/laurigates/claude-plugins/issues/798)

## [2.7.1](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.7.0...agent-patterns-plugin-v2.7.1) (2026-02-25)


### Bug Fixes

* **skills:** add missing args field to 57 skills with argument-hint ([#812](https://github.com/laurigates/claude-plugins/issues/812)) ([f670423](https://github.com/laurigates/claude-plugins/commit/f670423777d3d0e4edf52a1594ad82efaa13793e)), closes [#805](https://github.com/laurigates/claude-plugins/issues/805)

## [2.7.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.6.2...agent-patterns-plugin-v2.7.0) (2026-02-18)


### Features

* introduce three-tier model palette (opus/sonnet/haiku) ([#709](https://github.com/laurigates/claude-plugins/issues/709)) ([2c1e9cc](https://github.com/laurigates/claude-plugins/commit/2c1e9ccff5d48c2b426beac5b3b38cd4576c79a0))

## [2.6.2](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.6.1...agent-patterns-plugin-v2.6.2) (2026-02-15)


### Bug Fixes

* **agent-patterns-plugin:** use systemMessage for PreCompact hook output ([c887829](https://github.com/laurigates/claude-plugins/commit/c887829f229fdb60e54763f32b56cabf07890b58))
* refactor pre-compact primer hook output format to systemMessage ([#641](https://github.com/laurigates/claude-plugins/issues/641)) ([c887829](https://github.com/laurigates/claude-plugins/commit/c887829f229fdb60e54763f32b56cabf07890b58))

## [2.6.1](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.6.0...agent-patterns-plugin-v2.6.1) (2026-02-12)


### Bug Fixes

* standardize skill name fields to kebab-case across all plugins ([72c0f83](https://github.com/laurigates/claude-plugins/commit/72c0f837a1b07004850c5906a30d619a79098f69))

## [2.6.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.5.6...agent-patterns-plugin-v2.6.0) (2026-02-11)


### Features

* add required quality sections to refactored skills ([#544](https://github.com/laurigates/claude-plugins/issues/544)) ([342af54](https://github.com/laurigates/claude-plugins/commit/342af54af0f81fa50d239d06b32b353ddb7335fc))

## [2.5.6](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.5.5...agent-patterns-plugin-v2.5.6) (2026-02-08)


### Bug Fixes

* update skill review dates to trigger release sync ([#489](https://github.com/laurigates/claude-plugins/issues/489)) ([ca20d06](https://github.com/laurigates/claude-plugins/commit/ca20d0667baaa31dfa805c7dc775a1828c515223))

## [2.5.5](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.5.4...agent-patterns-plugin-v2.5.5) (2026-02-06)


### Bug Fixes

* **frontmatter:** resolve 83 validation errors across 75 files ([#434](https://github.com/laurigates/claude-plugins/issues/434)) ([5beb75e](https://github.com/laurigates/claude-plugins/commit/5beb75ed4b2cb0431d060bd7102903495c03c6c5))

## [2.5.5](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.5.4...agent-patterns-plugin-v2.5.5) (2026-02-06)


### Bug Fixes

* **frontmatter:** resolve 83 validation errors across 75 files ([#434](https://github.com/laurigates/claude-plugins/issues/434)) ([5beb75e](https://github.com/laurigates/claude-plugins/commit/5beb75ed4b2cb0431d060bd7102903495c03c6c5))

## [2.5.4](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.5.3...agent-patterns-plugin-v2.5.4) (2026-02-03)


### Bug Fixes

* remove shell operators from context commands in multiple plugins ([#326](https://github.com/laurigates/claude-plugins/issues/326)) ([b028f73](https://github.com/laurigates/claude-plugins/commit/b028f7385f66f8f063a95874840c51e553694205))

## [2.5.3](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.5.2...agent-patterns-plugin-v2.5.3) (2026-02-02)


### Bug Fixes

* **agent-patterns-plugin:** block git writes for parallel agents to prevent conflicts ([#299](https://github.com/laurigates/claude-plugins/issues/299)) ([a2c2ce0](https://github.com/laurigates/claude-plugins/commit/a2c2ce07d67ead9b30470b398777be355672281b))

## [2.5.2](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.5.1...agent-patterns-plugin-v2.5.2) (2026-02-01)


### Bug Fixes

* **agent-patterns-plugin:** make orchestrator enforcement opt-in instead of opt-out ([f607b7c](https://github.com/laurigates/claude-plugins/commit/f607b7c8141f6d11bef906f5f11b434284083677))

## [2.5.1](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.5.0...agent-patterns-plugin-v2.5.1) (2026-02-01)


### Bug Fixes

* enforce granular Bash permissions across all plugins ([#267](https://github.com/laurigates/claude-plugins/issues/267)) ([afeb507](https://github.com/laurigates/claude-plugins/commit/afeb50754838c2923807c8f2a248b3798fd4281c))

## [2.5.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.4.0...agent-patterns-plugin-v2.5.0) (2026-01-26)


### Features

* **agent-patterns-plugin:** add agentic-patterns.com as source skill ([#229](https://github.com/laurigates/claude-plugins/issues/229)) ([cbac971](https://github.com/laurigates/claude-plugins/commit/cbac97130222c63afb11dd3f7e2b90f057734fc3))

## [2.4.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.3.0...agent-patterns-plugin-v2.4.0) (2026-01-23)


### Features

* add model specification to all skills and commands ([#131](https://github.com/laurigates/claude-plugins/issues/131)) ([81f2961](https://github.com/laurigates/claude-plugins/commit/81f296155b50864b8b1687b9eb18a9c2cbb08791))

## [2.3.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.2.0...agent-patterns-plugin-v2.3.0) (2026-01-21)


### Features

* **agent-patterns-plugin:** add delegation-first skill for automatic task delegation ([76bb2ce](https://github.com/laurigates/claude-plugins/commit/76bb2ce4d5ea444183908c75db18979ce2851acf))

## [2.2.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.1.0...agent-patterns-plugin-v2.2.0) (2026-01-20)


### Features

* implement Claude Code 2.1.7 changelog review updates (issue [#78](https://github.com/laurigates/claude-plugins/issues/78)) ([#112](https://github.com/laurigates/claude-plugins/issues/112)) ([e28d8de](https://github.com/laurigates/claude-plugins/commit/e28d8deec41d3e5070861a3f1c37e9c43f452cb4))

## [2.1.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.0.1...agent-patterns-plugin-v2.1.0) (2026-01-15)


### Features

* **agent-patterns-plugin:** add claude-hooks-configuration skill ([#70](https://github.com/laurigates/claude-plugins/issues/70)) ([d97307a](https://github.com/laurigates/claude-plugins/commit/d97307ac33773792ee9e702916abefa87d2ffc7d))

## [2.0.1](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.0.0...agent-patterns-plugin-v2.0.1) (2026-01-09)


### Bug Fixes

* sync plugin.json versions to match release-please manifest ([1ac44e1](https://github.com/laurigates/claude-plugins/commit/1ac44e1240eed27eb3f829edaaac9bc863634d89))

## [2.0.1](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v2.0.0...agent-patterns-plugin-v2.0.1) (2026-01-09)


### Bug Fixes

* sync plugin.json versions to match release-please manifest ([1ac44e1](https://github.com/laurigates/claude-plugins/commit/1ac44e1240eed27eb3f829edaaac9bc863634d89))

## [2.0.0](https://github.com/laurigates/claude-plugins/compare/agent-patterns-plugin-v1.0.0...agent-patterns-plugin-v2.0.0) (2025-12-28)


### ⚠ BREAKING CHANGES

* **agent-patterns-plugin:** Rename @HANDOFF to @AGENT-HANDOFF-MARKER

### Code Refactoring

* **agent-patterns-plugin:** reorganize handoff markers system ([a0b06f8](https://github.com/laurigates/claude-plugins/commit/a0b06f85e3b3cb7a6ca7926d7940499a7460ef57))
