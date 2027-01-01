# Changelog

## [1.27.1](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.27.0...evaluate-plugin-v1.27.1) (2027-01-01)


### Bug Fixes

* **evaluate-plugin:** let OpenCode rollouts start at once and keep their commits visible ([4689e96](https://github.com/laurigates/claude-plugins/commit/4689e966a05c55fae28930f834c0ce66d7f48fdb)), refs [#2916](https://github.com/laurigates/claude-plugins/issues/2916)

## [1.27.0](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.26.1...evaluate-plugin-v1.27.0) (2026-12-31)


### Features

* **evaluate-plugin:** run evals in pi and OpenCode with the skill adapter ([bdae4a7](https://github.com/laurigates/claude-plugins/commit/bdae4a7759dcce69aa4801bfcf6492a1daf63b33)), refs [#2916](https://github.com/laurigates/claude-plugins/issues/2916)


### Bug Fixes

* **evaluate-plugin:** let an opencode run with --tools read the skills it finds ([10dcbdf](https://github.com/laurigates/claude-plugins/commit/10dcbdf7a4afd3805c2ce05a83d7e424f9408775)), refs [#2916](https://github.com/laurigates/claude-plugins/issues/2916)

## [1.26.1](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.26.0...evaluate-plugin-v1.26.1) (2026-12-31)


### Documentation

* **rules:** separate a documented trap from public knowledge ([9390f51](https://github.com/laurigates/claude-plugins/commit/9390f514a9f9951617244d04ad1449926ec2e014)), refs [#2144](https://github.com/laurigates/claude-plugins/issues/2144)

## [1.26.0](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.25.1...evaluate-plugin-v1.26.0) (2026-12-27)


### Features

* **evaluate-plugin:** evaluate skills in real Claude sessions by default ([c33e22d](https://github.com/laurigates/claude-plugins/commit/c33e22d523a29505691a49248fbe93b62f87dbbf)), refs [#2917](https://github.com/laurigates/claude-plugins/issues/2917)
* **evaluate-plugin:** run a part of the model comparison by case or arm ([5350686](https://github.com/laurigates/claude-plugins/commit/5350686857452445e2d480b6aad8b2e1c08d0fb2)), refs [#2144](https://github.com/laurigates/claude-plugins/issues/2144)

## [1.25.1](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.25.0...evaluate-plugin-v1.25.1) (2026-12-26)


### Bug Fixes

* **evaluate-plugin:** correct the model comparison and record its result ([#4254](https://github.com/laurigates/claude-plugins/issues/4254)) ([1173771](https://github.com/laurigates/claude-plugins/commit/1173771bd754dad9435d9894644d71c1f737d93b))

## [1.25.0](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.24.0...evaluate-plugin-v1.25.0) (2026-12-26)


### Features

* **evaluate-plugin:** compare Claude models on the golden set under a budget ([#4253](https://github.com/laurigates/claude-plugins/issues/4253)) ([18f4b59](https://github.com/laurigates/claude-plugins/commit/18f4b5900e6fa93c553291ed9ac213ba58126b26)), refs [#3116](https://github.com/laurigates/claude-plugins/issues/3116) [#2917](https://github.com/laurigates/claude-plugins/issues/2917) [#3336](https://github.com/laurigates/claude-plugins/issues/3336)

## [1.24.0](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.23.1...evaluate-plugin-v1.24.0) (2026-12-25)


### Features

* **adapters:** support OpenCode 2 and keep user agents on install ([#4215](https://github.com/laurigates/claude-plugins/issues/4215)) ([dbff0e1](https://github.com/laurigates/claude-plugins/commit/dbff0e11c4957e9b8db4a5620c87addf049eba37))

## [1.23.1](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.23.0...evaluate-plugin-v1.23.1) (2026-12-24)


### Bug Fixes

* **testing-plugin:** keep every edit apart and leave linked files alone in teeth-check.py ([2393206](https://github.com/laurigates/claude-plugins/commit/23932069979b43c40e20677af6eefacb57051d7d))

## [1.23.0](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.22.4...evaluate-plugin-v1.23.0) (2026-12-23)


### Features

* **evaluate-plugin:** hold out a slice of evals from best-of revision ranking ([#4169](https://github.com/laurigates/claude-plugins/issues/4169)) ([6436b82](https://github.com/laurigates/claude-plugins/commit/6436b82869a778c0e9680e26ace6ac2af88d0093))

## [1.22.4](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.22.3...evaluate-plugin-v1.22.4) (2026-12-23)


### Bug Fixes

* **evaluate-plugin:** correct the plugin content against current docs ([2f7479c](https://github.com/laurigates/claude-plugins/commit/2f7479c44ef3327ba345e85c59bde8444e220bdd))

## [1.22.3](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.22.2...evaluate-plugin-v1.22.3) (2026-12-22)


### Bug Fixes

* **evaluate-plugin:** read the source failures from the real benchmark shape ([8c17a18](https://github.com/laurigates/claude-plugins/commit/8c17a18975ff1ccf050719b6584468f3a4525cb1)), closes [#2738](https://github.com/laurigates/claude-plugins/issues/2738)

## [1.22.2](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.22.1...evaluate-plugin-v1.22.2) (2026-12-05)


### Bug Fixes

* issue convergence round 2 (changelog reviews, verifier rollups, blueprint, configure, grants) ([#3983](https://github.com/laurigates/claude-plugins/issues/3983)) ([b4eb15b](https://github.com/laurigates/claude-plugins/commit/b4eb15b425ce1b60fdef1a1c941eef38789b06e5))

## [1.22.1](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.22.0...evaluate-plugin-v1.22.1) (2026-11-26)


### Documentation

* inject workstation secrets per command instead of exporting them ([#3862](https://github.com/laurigates/claude-plugins/issues/3862)) ([30f6b89](https://github.com/laurigates/claude-plugins/commit/30f6b89ebef673a90b0316d0429d6279c5296834))

## [1.22.0](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.21.1...evaluate-plugin-v1.22.0) (2026-11-25)


### Features

* **evaluate-plugin:** register evaluate-skill through plugin.json workflows ([bbae369](https://github.com/laurigates/claude-plugins/commit/bbae36949af1bf8faf0ef0d4af685e75292be93e)), closes [#3684](https://github.com/laurigates/claude-plugins/issues/3684)

## [1.21.1](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.21.0...evaluate-plugin-v1.21.1) (2026-11-15)


### Bug Fixes

* **repo:** drop command substitutions that void bundled-script grants and guard them marketplace-wide ([#3663](https://github.com/laurigates/claude-plugins/issues/3663)) ([7b76407](https://github.com/laurigates/claude-plugins/commit/7b7640740c4dba42bb4e491f7ca44f1df8b1f720))

## [1.21.0](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.20.2...evaluate-plugin-v1.21.0) (2026-11-14)


### Features

* **evaluate-plugin:** diff a passing and a failing run for variable assertions ([79b9466](https://github.com/laurigates/claude-plugins/commit/79b946644b30f4f70b50e28fd5f5a78ead4639c9)), closes [#3150](https://github.com/laurigates/claude-plugins/issues/3150)

## [1.20.2](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.20.1...evaluate-plugin-v1.20.2) (2026-11-10)


### Documentation

* **skills:** cite /health:check scopes instead of hidden health skills ([26c7807](https://github.com/laurigates/claude-plugins/commit/26c7807e4f01df6794aa3bcd3bb58bb77d47c6b0))

## [1.20.1](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.20.0...evaluate-plugin-v1.20.1) (2026-11-10)


### Documentation

* **agent-patterns-plugin:** name Fable 5.2 as the current Fable model ID ([#3559](https://github.com/laurigates/claude-plugins/issues/3559)) ([5c17031](https://github.com/laurigates/claude-plugins/commit/5c17031e24b9cfe4fb14d2a81932be046a6648f1)), closes [#3542](https://github.com/laurigates/claude-plugins/issues/3542)

## [1.20.0](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.19.0...evaluate-plugin-v1.20.0) (2026-11-06)


### Features

* **evaluate-plugin:** generate typed checks for mechanical expectations in --create-evals ([#3428](https://github.com/laurigates/claude-plugins/issues/3428)) ([d089744](https://github.com/laurigates/claude-plugins/commit/d089744a9146a30cf10cf2977da8187e30abc65e)), closes [#3098](https://github.com/laurigates/claude-plugins/issues/3098)

## [1.19.0](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.18.0...evaluate-plugin-v1.19.0) (2026-11-03)


### Features

* **evaluate-plugin:** sync the evaluate-skill workflow at session start ([a4a9167](https://github.com/laurigates/claude-plugins/commit/a4a91672d9f6b321abe783075b821283276e39a4)), closes [#2829](https://github.com/laurigates/claude-plugins/issues/2829)

## [1.18.0](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.17.9...evaluate-plugin-v1.18.0) (2026-10-23)


### Features

* **evaluate-plugin:** add a model-comparison harness with synthetic and real-issue tasks ([#3151](https://github.com/laurigates/claude-plugins/issues/3151)) ([dffe15e](https://github.com/laurigates/claude-plugins/commit/dffe15e6f74423863385fbd442cc85735ef17328))

## [1.17.9](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.17.8...evaluate-plugin-v1.17.9) (2026-10-22)


### Bug Fixes

* **agents:** deliver the report before maxTurns cuts an agent off ([#3158](https://github.com/laurigates/claude-plugins/issues/3158)) ([8dfa0a7](https://github.com/laurigates/claude-plugins/commit/8dfa0a7528bc08825bd4367984e884259cac49d6)), closes [#3152](https://github.com/laurigates/claude-plugins/issues/3152)

## [1.17.8](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.17.7...evaluate-plugin-v1.17.8) (2026-10-14)


### Bug Fixes

* **evaluate-plugin:** gate the drift probe on a plugin-repo marker and bound its timeout ([#3082](https://github.com/laurigates/claude-plugins/issues/3082)) ([6cea9e7](https://github.com/laurigates/claude-plugins/commit/6cea9e7b3456880298c0fbbd5b76d82d712e0015)), closes [#3073](https://github.com/laurigates/claude-plugins/issues/3073)

## [1.17.7](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.17.6...evaluate-plugin-v1.17.7) (2026-10-10)


### Bug Fixes

* **agents-plugin:** drop the inert context: fork key, use tools: in agent examples, and make the pi model pin explicit ([#2969](https://github.com/laurigates/claude-plugins/issues/2969)) ([4b120a7](https://github.com/laurigates/claude-plugins/commit/4b120a76e3eb9d8d5859b8fcf44aec9a25f9d710))

## [1.17.6](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.17.5...evaluate-plugin-v1.17.6) (2026-10-10)


### Bug Fixes

* **evaluate-plugin:** fail apply_fixture on malformed fixture JSON and add a weak-model-gate golden-set suite ([#2974](https://github.com/laurigates/claude-plugins/issues/2974)) ([87ffed0](https://github.com/laurigates/claude-plugins/commit/87ffed035e301e218a4b2f626a850c26df6df5ce))

## [1.17.5](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.17.4...evaluate-plugin-v1.17.5) (2026-10-10)


### Performance

* **skills:** allow Haiku 5.5 within measured limits and run mechanical skills on it ([#3019](https://github.com/laurigates/claude-plugins/issues/3019)) ([21a20f2](https://github.com/laurigates/claude-plugins/commit/21a20f2c8157bdc22ed9ed2d9fb608c9d9136230))


### Documentation

* **skills:** point Context-block references at the Context anchor and lower the positional baseline ([#2973](https://github.com/laurigates/claude-plugins/issues/2973)) ([921b3be](https://github.com/laurigates/claude-plugins/commit/921b3be483a0e8f5cc709dc0369eb659b599bbeb))

## [1.17.4](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.17.3...evaluate-plugin-v1.17.4) (2026-10-10)


### Bug Fixes

* **scripts:** sweep printf|echo "$var" | grep -q from every pipefail suite and widen lint Check 6 ([#2996](https://github.com/laurigates/claude-plugins/issues/2996)) ([32f124d](https://github.com/laurigates/claude-plugins/commit/32f124d41f428967305ef6beb564fd8ebc1f3279))

## [1.17.3](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.17.2...evaluate-plugin-v1.17.3) (2026-10-09)


### Bug Fixes

* **hooks-plugin,blueprint-plugin,configure-plugin,evaluate-plugin,git-plugin,health-plugin,taskwarrior-plugin:** find drift-protocol.sh in the versioned plugin cache ([#2997](https://github.com/laurigates/claude-plugins/issues/2997)) ([45f8cf5](https://github.com/laurigates/claude-plugins/commit/45f8cf5534c8e00e5baadabb5c5f6fa5ec714206))

## [1.17.2](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.17.1...evaluate-plugin-v1.17.2) (2026-10-07)


### Bug Fixes

* **skills:** point at anchors, not directions — ratchet + reference-file guard ([#2941](https://github.com/laurigates/claude-plugins/issues/2941)) ([47b65fa](https://github.com/laurigates/claude-plugins/commit/47b65faf0fd141ca5dff9cf435717196e385b115))

## [1.17.1](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.17.0...evaluate-plugin-v1.17.1) (2026-10-07)


### Code Refactoring

* **skills:** move reference material out of oversized SKILL.md bodies ([#2924](https://github.com/laurigates/claude-plugins/issues/2924)) ([0dc3595](https://github.com/laurigates/claude-plugins/commit/0dc3595ca678565d8944a02d380d6da78caed9ff))

## [1.17.0](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.16.3...evaluate-plugin-v1.17.0) (2026-10-06)


### Features

* **evaluate-plugin:** headless rollouts, trace/workspace checks, trigger evals ([#2909](https://github.com/laurigates/claude-plugins/issues/2909)) ([21b0713](https://github.com/laurigates/claude-plugins/commit/21b0713a1d82f767bb58133f64ca8ec2c6b6a7fa))

## [1.16.3](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.16.2...evaluate-plugin-v1.16.3) (2026-10-02)


### Bug Fixes

* **hooks-plugin,kubernetes-plugin:** decide allow-side hooks on parsed command nodes ([#2880](https://github.com/laurigates/claude-plugins/issues/2880)) ([ae46358](https://github.com/laurigates/claude-plugins/commit/ae46358514b48ef7444dc3ff23e3f7ef0aac71d5))

## [1.16.2](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.16.1...evaluate-plugin-v1.16.2) (2026-09-28)


### Bug Fixes

* **plugins:** quote CLAUDE_PLUGIN_ROOT in hook commands; apply 2.1.279-2.1.283 changelog review ([#2854](https://github.com/laurigates/claude-plugins/issues/2854)) ([3e15bf9](https://github.com/laurigates/claude-plugins/commit/3e15bf961986c0f475785fbac9b777d4f6ec4995))

## [1.16.1](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.16.0...evaluate-plugin-v1.16.1) (2026-09-27)


### Bug Fixes

* **hooks-plugin:** replace workflow-scale estimator with a count-or-ask rule ([#2831](https://github.com/laurigates/claude-plugins/issues/2831)) ([4b934fa](https://github.com/laurigates/claude-plugins/commit/4b934fae9b23416182e5d46cbc7aad376091956f))

## [1.16.0](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.15.0...evaluate-plugin-v1.16.0) (2026-09-24)


### Features

* **evaluate-plugin:** add an impossible-task abstention control to eval grading ([#2778](https://github.com/laurigates/claude-plugins/issues/2778)) ([cde9168](https://github.com/laurigates/claude-plugins/commit/cde9168a9a3352ab36e2d02278cfa68161dd718c))


### Bug Fixes

* **evaluate-plugin:** keep the regression ledger out of eval subagent context ([#2750](https://github.com/laurigates/claude-plugins/issues/2750)) ([ac8a545](https://github.com/laurigates/claude-plugins/commit/ac8a545978f64dd943e889489b9aa8046a5274ac))

## [1.15.0](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.14.5...evaluate-plugin-v1.15.0) (2026-09-20)


### Features

* **evaluate-plugin:** ship the evaluate-plugin-batch capped fan-out template ([3071672](https://github.com/laurigates/claude-plugins/commit/307167206987c63e9ce944a744e8a349a1a2a432)), closes [#2169](https://github.com/laurigates/claude-plugins/issues/2169) [#2174](https://github.com/laurigates/claude-plugins/issues/2174)
* **evaluate-plugin:** ship the evaluate-skill batch workflow template ([a7fc437](https://github.com/laurigates/claude-plugins/commit/a7fc437b04c2c71d05f058f41dc019b8927caadd)), closes [#2172](https://github.com/laurigates/claude-plugins/issues/2172) [#2174](https://github.com/laurigates/claude-plugins/issues/2174)

## [1.14.5](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.14.4...evaluate-plugin-v1.14.5) (2026-09-03)


### Bug Fixes

* **evaluate-plugin:** make context-engineering ordering test deterministic ([#2577](https://github.com/laurigates/claude-plugins/issues/2577)) ([478bd01](https://github.com/laurigates/claude-plugins/commit/478bd01638eb4cd5aedf04ceea25768cdc31473f)), closes [#2563](https://github.com/laurigates/claude-plugins/issues/2563)

## [1.14.4](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.14.3...evaluate-plugin-v1.14.4) (2026-09-03)


### Bug Fixes

* **ci:** restore four scheduled-audit signals that were reporting nothing, or nonsense ([#2576](https://github.com/laurigates/claude-plugins/issues/2576)) ([de4337c](https://github.com/laurigates/claude-plugins/commit/de4337c7776ba7531cbe923fe016df78ef9b7e8c))

## [1.14.3](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.14.2...evaluate-plugin-v1.14.3) (2026-09-02)


### Bug Fixes

* **plugins:** adapt rules, skills, agents, and guards for Claude Fable 5.1 ([#2561](https://github.com/laurigates/claude-plugins/issues/2561)) ([b9e1101](https://github.com/laurigates/claude-plugins/commit/b9e11016b20c42b0ff95c5fef57e98584a4e7c07))

## [1.14.2](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.14.1...evaluate-plugin-v1.14.2) (2026-09-02)


### Bug Fixes

* **evaluate-plugin:** guard the duplicate-basename test's mktemp sandboxes ([30fb6e7](https://github.com/laurigates/claude-plugins/commit/30fb6e78a7465a5b88c69797cec320909a73347a)), closes [#2550](https://github.com/laurigates/claude-plugins/issues/2550)

## [1.14.1](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.14.0...evaluate-plugin-v1.14.1) (2026-09-01)


### Code Refactoring

* **evaluate-plugin:** split evaluate-improve's apply machinery into references/ ([#2552](https://github.com/laurigates/claude-plugins/issues/2552)) ([e9491c0](https://github.com/laurigates/claude-plugins/commit/e9491c0d4d2e4a2d3f33e39ea2e10c7dc951731c))

## [1.14.0](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.13.1...evaluate-plugin-v1.14.0) (2026-08-31)


### Features

* **evaluate-plugin:** sum the always-loaded surface across repos (--also) ([#2550](https://github.com/laurigates/claude-plugins/issues/2550)) ([149b132](https://github.com/laurigates/claude-plugins/commit/149b1322545ee69ad925cffc601511a22459b8bc))

## [1.13.1](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.13.0...evaluate-plugin-v1.13.1) (2026-08-22)


### Documentation

* fix catalog drift after [#2450](https://github.com/laurigates/claude-plugins/issues/2450) and gate it in check-docs-index ([f5e000c](https://github.com/laurigates/claude-plugins/commit/f5e000c8e8532edc0ec0456b594bae753a9e447c)), closes [#2453](https://github.com/laurigates/claude-plugins/issues/2453)

## [1.13.0](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.12.0...evaluate-plugin-v1.13.0) (2026-08-14)


### Features

* **evaluate-plugin:** trigger the Tier-2 golden-set sweep on a cadence ([#2390](https://github.com/laurigates/claude-plugins/issues/2390)) ([d451409](https://github.com/laurigates/claude-plugins/commit/d45140985ab38b626a3385a338c5852f3c207f73)), closes [#2182](https://github.com/laurigates/claude-plugins/issues/2182)

## [1.12.0](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.11.0...evaluate-plugin-v1.12.0) (2026-07-27)


### Features

* **evaluate-plugin:** add /evaluate:context-engineering audit skill ([e55b686](https://github.com/laurigates/claude-plugins/commit/e55b68639ab31f34728a62fdddf66a2390558c44))


### Documentation

* **benchmarks:** publish the 2026-07 context-engineering findings ([47002ab](https://github.com/laurigates/claude-plugins/commit/47002abb6a066d8d1a90ea896f6bbc42b2c9ffff))

## [1.11.0](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.10.0...evaluate-plugin-v1.11.0) (2026-07-05)


### Features

* **repo:** roll out context: fork to single-subagent skills ([#1971](https://github.com/laurigates/claude-plugins/issues/1971)) ([2dfa3a2](https://github.com/laurigates/claude-plugins/commit/2dfa3a239656c688ad55e9b12bd2857bfad63a9b))

## [1.10.0](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.9.1...evaluate-plugin-v1.10.0) (2026-06-23)


### Features

* **evaluate-plugin:** add source-cases delta-verify gate to evaluate-improve ([#1781](https://github.com/laurigates/claude-plugins/issues/1781)) ([c601880](https://github.com/laurigates/claude-plugins/commit/c6018803b079a68d133519ae24ca53b155fa7367))

## [1.9.1](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.9.0...evaluate-plugin-v1.9.1) (2026-06-20)


### Bug Fixes

* **hooks-plugin:** guard test/hook mktemp -d sandboxes against shared-checkout git leak ([#1719](https://github.com/laurigates/claude-plugins/issues/1719)) ([448b212](https://github.com/laurigates/claude-plugins/commit/448b2127a7240136dffd721ad1309c2375cc0814))

## [1.9.0](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.8.0...evaluate-plugin-v1.9.0) (2026-06-18)


### Features

* **scripts:** context-command execution harness + sweep 122 fragile Context commands ([#1690](https://github.com/laurigates/claude-plugins/issues/1690)) ([609342f](https://github.com/laurigates/claude-plugins/commit/609342f2c5b6b5f2ee555f83dbac1f5f3dd1f93d))

## [1.8.0](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.7.0...evaluate-plugin-v1.8.0) (2026-06-13)


### Features

* **evaluate-plugin:** weak-model skill validation — legibility + matrix gates + fixtures ([#1625](https://github.com/laurigates/claude-plugins/issues/1625)) ([ce4e27a](https://github.com/laurigates/claude-plugins/commit/ce4e27ad21737d660f07636cb5838d3aa3f0c7c4))

## [1.7.0](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.6.0...evaluate-plugin-v1.7.0) (2026-06-12)


### Features

* **evaluate-plugin:** adopt RHO verify and best-of-N patterns ([#1593](https://github.com/laurigates/claude-plugins/issues/1593)) ([777755c](https://github.com/laurigates/claude-plugins/commit/777755c64326ab5f55422a0cb5ec5ef69bd11a13))

## [1.6.0](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.5.0...evaluate-plugin-v1.6.0) (2026-05-30)


### Features

* **evaluate-plugin:** add cross-model skill evaluation framework ([#1459](https://github.com/laurigates/claude-plugins/issues/1459)) ([df6cb21](https://github.com/laurigates/claude-plugins/commit/df6cb21b570e6e19628958f112727c8cd0bd27ab))

## [1.5.0](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.4.3...evaluate-plugin-v1.5.0) (2026-05-24)


### Features

* **hooks-plugin:** add SessionStart drift-nudge architecture ([#1401](https://github.com/laurigates/claude-plugins/issues/1401)) ([47815e2](https://github.com/laurigates/claude-plugins/commit/47815e2035923e9c714142597cd6ed4ad43e9f7e))

## [1.4.3](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.4.2...evaluate-plugin-v1.4.3) (2026-05-14)


### Code Refactoring

* **evaluate-plugin:** tighten skill descriptions for listing budget ([8ebbf3a](https://github.com/laurigates/claude-plugins/commit/8ebbf3a651e7a38c9dbf2b9197c3747104d9fcd8))

## [1.4.2](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.4.1...evaluate-plugin-v1.4.2) (2026-05-09)


### Documentation

* trim oversized SKILL.md descriptions across 41 plugins ([#1265](https://github.com/laurigates/claude-plugins/issues/1265)) ([e13d9f4](https://github.com/laurigates/claude-plugins/commit/e13d9f46a010559082c6d5eb61b0cb891843bf97))

## [1.4.1](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.4.0...evaluate-plugin-v1.4.1) (2026-05-07)


### Bug Fixes

* **agents:** bake tool-selection rules into agent definitions ([#1262](https://github.com/laurigates/claude-plugins/issues/1262)) ([a9b128a](https://github.com/laurigates/claude-plugins/commit/a9b128af9238f2c20cc3c4efb92ec86c06a39752))

## [1.4.0](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.3.4...evaluate-plugin-v1.4.0) (2026-04-19)


### Features

* make skills discoverable by Claude's auto-invocation ([#1090](https://github.com/laurigates/claude-plugins/issues/1090)) ([cded1da](https://github.com/laurigates/claude-plugins/commit/cded1da1ebaf350cba1285b58ecadbbaa0eb01f6))

## [1.3.4](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.3.3...evaluate-plugin-v1.3.4) (2026-04-15)


### Documentation

* **plugins:** add flow diagrams for router and pipeline plugins ([#1034](https://github.com/laurigates/claude-plugins/issues/1034)) ([a5e0e08](https://github.com/laurigates/claude-plugins/commit/a5e0e087495f0e835c3ad7e5dcf5bf7f4e61ad02))

## [1.3.3](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.3.2...evaluate-plugin-v1.3.3) (2026-04-12)


### Code Refactoring

* **evaluate-plugin:** extract evaluate skill inline commands to standalone scripts ([#1023](https://github.com/laurigates/claude-plugins/issues/1023)) ([bc0a3dc](https://github.com/laurigates/claude-plugins/commit/bc0a3dc238a611e5102101d507189424f251a225)), closes [#987](https://github.com/laurigates/claude-plugins/issues/987)
* **health-plugin:** extract health-plugins inline commands to standalone scripts ([#1022](https://github.com/laurigates/claude-plugins/issues/1022)) ([b18efb0](https://github.com/laurigates/claude-plugins/commit/b18efb01ca6f47591f054809dbf805e0daa5fcca)), closes [#984](https://github.com/laurigates/claude-plugins/issues/984)

## [1.3.2](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.3.1...evaluate-plugin-v1.3.2) (2026-04-08)


### Bug Fixes

* **blueprint-plugin:** remove model field from skills and fix invocation syntax ([#1007](https://github.com/laurigates/claude-plugins/issues/1007)) ([42e1e5b](https://github.com/laurigates/claude-plugins/commit/42e1e5b6c73d43e5de4b27cdee16e316de44d4c0))

## [1.3.1](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.3.0...evaluate-plugin-v1.3.1) (2026-03-25)


### Bug Fixes

* remove context: fork from all plugin skills to fix rate limit errors ([#981](https://github.com/laurigates/claude-plugins/issues/981)) ([56a90b1](https://github.com/laurigates/claude-plugins/commit/56a90b1464a9b1233a8bdb3d0716f1673bc70ad3))

## [1.3.0](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.2.0...evaluate-plugin-v1.3.0) (2026-03-09)


### Features

* **rules:** update rules for Claude Code 2.1.63-2.1.71 changes ([#917](https://github.com/laurigates/claude-plugins/issues/917)) ([20341e8](https://github.com/laurigates/claude-plugins/commit/20341e871fe7e91eb79d51aa02ad7bc9003a93e1))

## [1.2.0](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.1.0...evaluate-plugin-v1.2.0) (2026-03-04)


### Features

* evaluate-plugin for skill evaluation and benchmarking ([#871](https://github.com/laurigates/claude-plugins/issues/871)) ([22cf97a](https://github.com/laurigates/claude-plugins/commit/22cf97a513245928e2e5b2572758ea0e33e34b90))

## [1.1.0](https://github.com/laurigates/claude-plugins/compare/evaluate-plugin-v1.0.0...evaluate-plugin-v1.1.0) (2026-03-04)


### Features

* evaluate-plugin for skill evaluation and benchmarking ([#871](https://github.com/laurigates/claude-plugins/issues/871)) ([22cf97a](https://github.com/laurigates/claude-plugins/commit/22cf97a513245928e2e5b2572758ea0e33e34b90))

## Changelog
