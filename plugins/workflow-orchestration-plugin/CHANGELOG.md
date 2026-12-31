# Changelog

## [1.23.3](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.23.2...workflow-orchestration-plugin-v1.23.3) (2026-12-31)


### Bug Fixes

* **workflow-orchestration-plugin:** do not land a commit the verifier did not check ([2b5316a](https://github.com/laurigates/claude-plugins/commit/2b5316aa848cbdadceff8a5f794849139a4669da)), refs [#4243](https://github.com/laurigates/claude-plugins/issues/4243)
* **workflow-orchestration-plugin:** land only named commits and tell the repairer every reason ([80803b7](https://github.com/laurigates/claude-plugins/commit/80803b7b3a1c0e53d3ba1d0e89408fa8791d86b3)), refs [#4243](https://github.com/laurigates/claude-plugins/issues/4243)

## [1.23.2](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.23.1...workflow-orchestration-plugin-v1.23.2) (2026-12-31)


### Bug Fixes

* stop routing to skills that are being removed ([db5fbf2](https://github.com/laurigates/claude-plugins/commit/db5fbf247c0f1e340f7a129e6048e7bd087bf2cd))

## [1.23.1](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.23.0...workflow-orchestration-plugin-v1.23.1) (2026-12-26)


### Bug Fixes

* **workflow-orchestration-plugin:** own scratch dirs, cross-repo and open-item repair rounds ([7a79cca](https://github.com/laurigates/claude-plugins/commit/7a79cca8aeed7085db3bd93a50bcb28609214e1e)), refs [#4235](https://github.com/laurigates/claude-plugins/issues/4235) [#4237](https://github.com/laurigates/claude-plugins/issues/4237)

## [1.23.0](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.22.0...workflow-orchestration-plugin-v1.23.0) (2026-12-25)


### Features

* **adapters:** support OpenCode 2 and keep user agents on install ([#4215](https://github.com/laurigates/claude-plugins/issues/4215)) ([dbff0e1](https://github.com/laurigates/claude-plugins/commit/dbff0e11c4957e9b8db4a5620c87addf049eba37))

## [1.22.0](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.21.0...workflow-orchestration-plugin-v1.22.0) (2026-12-24)


### Features

* **workflow-orchestration-plugin:** report workflow runs and land held units ([#4208](https://github.com/laurigates/claude-plugins/issues/4208)) ([2cc633a](https://github.com/laurigates/claude-plugins/commit/2cc633a427bb86178bbaa9d2a6fe333509229c6b))

## [1.21.0](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.20.5...workflow-orchestration-plugin-v1.21.0) (2026-12-23)


### Features

* **workflow-orchestration-plugin:** report-only defects no longer hold a correct unit ([25d2680](https://github.com/laurigates/claude-plugins/commit/25d2680993568c7e094c94a2157f8b7088fd9591)), closes [#4123](https://github.com/laurigates/claude-plugins/issues/4123)

## [1.20.5](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.20.4...workflow-orchestration-plugin-v1.20.5) (2026-12-23)


### Bug Fixes

* **workflow-orchestration-plugin:** correct the plugin content against current docs ([a65adb4](https://github.com/laurigates/claude-plugins/commit/a65adb4014e211ae3757b85b6b7e31d8817f944b))

## [1.20.4](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.20.3...workflow-orchestration-plugin-v1.20.4) (2026-12-22)


### Bug Fixes

* **workflow-orchestration-plugin:** resume an interrupted phase and commit new files ([128d89e](https://github.com/laurigates/claude-plugins/commit/128d89e2db6e380bdf0e10c104868f7769448c5d)), closes [#2738](https://github.com/laurigates/claude-plugins/issues/2738)

## [1.20.3](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.20.2...workflow-orchestration-plugin-v1.20.3) (2026-12-05)


### Bug Fixes

* issue convergence round 2 (changelog reviews, verifier rollups, blueprint, configure, grants) ([#3983](https://github.com/laurigates/claude-plugins/issues/3983)) ([b4eb15b](https://github.com/laurigates/claude-plugins/commit/b4eb15b425ce1b60fdef1a1c941eef38789b06e5))

## [1.20.2](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.20.1...workflow-orchestration-plugin-v1.20.2) (2026-11-28)


### Bug Fixes

* **workflow-orchestration-plugin:** rewrite the PR body after a repair and hold a stale one ([#3884](https://github.com/laurigates/claude-plugins/issues/3884)) ([dd152fb](https://github.com/laurigates/claude-plugins/commit/dd152fb8b5d07f9b0f22fc54cabb1da868c1fd5c)), closes [#3650](https://github.com/laurigates/claude-plugins/issues/3650)

## [1.20.1](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.20.0...workflow-orchestration-plugin-v1.20.1) (2026-11-25)


### Bug Fixes

* **workflow-orchestration-plugin:** give repair-round stages distinct worktree paths ([e2824f6](https://github.com/laurigates/claude-plugins/commit/e2824f6320b3f56a1fbbb1df315656e4bcc4e0b8)), closes [#3749](https://github.com/laurigates/claude-plugins/issues/3749)

## [1.20.0](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.19.2...workflow-orchestration-plugin-v1.20.0) (2026-11-17)


### Features

* **workflow-orchestration-plugin:** take the issue-reading instruction from args in implement-verify ([#3693](https://github.com/laurigates/claude-plugins/issues/3693)) ([8c6644f](https://github.com/laurigates/claude-plugins/commit/8c6644f5081fd91152e6d8c1b6e0fe8e2458669e)), closes [#3649](https://github.com/laurigates/claude-plugins/issues/3649)

## [1.19.2](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.19.1...workflow-orchestration-plugin-v1.19.2) (2026-11-16)


### Bug Fixes

* **repo:** narrow the bare Bash grant in 221 skills and lint full-shell grants ([#3670](https://github.com/laurigates/claude-plugins/issues/3670)) ([bc95ec9](https://github.com/laurigates/claude-plugins/commit/bc95ec96842b386f5c0ce2ff3e105fd5189c97b1))

## [1.19.1](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.19.0...workflow-orchestration-plugin-v1.19.1) (2026-11-15)


### Bug Fixes

* **repo:** drop command substitutions that void bundled-script grants and guard them marketplace-wide ([#3663](https://github.com/laurigates/claude-plugins/issues/3663)) ([7b76407](https://github.com/laurigates/claude-plugins/commit/7b7640740c4dba42bb4e491f7ca44f1df8b1f720))
* **workflow-orchestration-plugin:** fetch the PR head before the ancestry test ([2d261c0](https://github.com/laurigates/claude-plugins/commit/2d261c0aacbba494e52b56b8709c78934b2c0216)), closes [#3642](https://github.com/laurigates/claude-plugins/issues/3642)

## [1.19.0](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.18.0...workflow-orchestration-plugin-v1.19.0) (2026-11-13)


### Features

* **workflow-orchestration-plugin:** act on four implement-verify session-feedback issues ([#3638](https://github.com/laurigates/claude-plugins/issues/3638)) ([580cfa7](https://github.com/laurigates/claude-plugins/commit/580cfa7b004a3b43063fa088ba0c4fc4306cf571))

## [1.18.0](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.17.2...workflow-orchestration-plugin-v1.18.0) (2026-11-07)


### Features

* save the issue-sweep workflows as reusable templates ([#3508](https://github.com/laurigates/claude-plugins/issues/3508)) ([27376ec](https://github.com/laurigates/claude-plugins/commit/27376ec964fb8a8d7e79fc18c1c478a19fe32eac))

## [1.17.2](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.17.1...workflow-orchestration-plugin-v1.17.2) (2026-11-06)


### Documentation

* **workflow-orchestration-plugin:** read every verifier defect, including on PASS ([8f7447f](https://github.com/laurigates/claude-plugins/commit/8f7447ffa727bc5aeca84ed7d84f82310288b61a))

## [1.17.1](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.17.0...workflow-orchestration-plugin-v1.17.1) (2026-11-02)


### Bug Fixes

* **workflow-orchestration-plugin:** run preflight --issue gh calls from --project-dir ([0d21b98](https://github.com/laurigates/claude-plugins/commit/0d21b98efe7f92eff9353f6cd773d2b183fa2d35)), closes [#3148](https://github.com/laurigates/claude-plugins/issues/3148)

## [1.17.0](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.16.0...workflow-orchestration-plugin-v1.17.0) (2026-10-27)


### Features

* **workflow-orchestration-plugin:** add workflow-bake-off compete-and-judge template ([#3250](https://github.com/laurigates/claude-plugins/issues/3250)) ([658ac20](https://github.com/laurigates/claude-plugins/commit/658ac2073e4596a938c638e6c4d4f52569fa5ac3))

## [1.16.0](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.15.0...workflow-orchestration-plugin-v1.16.0) (2026-10-26)


### Features

* **workflow-orchestration-plugin:** add implement-verify and repair-round workflow templates ([#3230](https://github.com/laurigates/claude-plugins/issues/3230)) ([85ac3c9](https://github.com/laurigates/claude-plugins/commit/85ac3c9ba76ac4d065b259eb231c0ef12d21b24f))

## [1.15.0](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.14.1...workflow-orchestration-plugin-v1.15.0) (2026-10-23)


### Features

* **workflow-orchestration-plugin:** add --recon pre-wave checks to workflow-preflight ([#3144](https://github.com/laurigates/claude-plugins/issues/3144)) ([c1b94b5](https://github.com/laurigates/claude-plugins/commit/c1b94b5782a24923d3acb6f8d824a38b8fe298d0))

## [1.14.1](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.14.0...workflow-orchestration-plugin-v1.14.1) (2026-10-22)


### Documentation

* **repo:** drop phantom skill rows from plugin READMEs and gate them in check-docs-index ([#3159](https://github.com/laurigates/claude-plugins/issues/3159)) ([fcdefa7](https://github.com/laurigates/claude-plugins/commit/fcdefa7e890e578770da63858f8f5cb3e303a92d)), closes [#3149](https://github.com/laurigates/claude-plugins/issues/3149)

## [1.14.0](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.13.4...workflow-orchestration-plugin-v1.14.0) (2026-10-17)


### Features

* **workflow-orchestration-plugin:** tally a finished Workflow run's agents and tokens ([2aa3f93](https://github.com/laurigates/claude-plugins/commit/2aa3f9328c5c109d07bf18f8fc552d69de7ec02a)), closes [#2783](https://github.com/laurigates/claude-plugins/issues/2783) [#2670](https://github.com/laurigates/claude-plugins/issues/2670)


### Documentation

* **workflow-orchestration-plugin:** add an agentic optimizations table to workflow-scale-budget ([cc21e26](https://github.com/laurigates/claude-plugins/commit/cc21e26f1028163beae1b8d9deed0aee80dd5e9c)), closes [#2783](https://github.com/laurigates/claude-plugins/issues/2783)

## [1.13.4](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.13.3...workflow-orchestration-plugin-v1.13.4) (2026-10-10)


### Bug Fixes

* **scripts:** sweep printf|echo "$var" | grep -q from every pipefail suite and widen lint Check 6 ([#2996](https://github.com/laurigates/claude-plugins/issues/2996)) ([32f124d](https://github.com/laurigates/claude-plugins/commit/32f124d41f428967305ef6beb564fd8ebc1f3279))

## [1.13.3](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.13.2...workflow-orchestration-plugin-v1.13.3) (2026-10-07)


### Bug Fixes

* **skills:** point at anchors, not directions — ratchet + reference-file guard ([#2941](https://github.com/laurigates/claude-plugins/issues/2941)) ([47b65fa](https://github.com/laurigates/claude-plugins/commit/47b65faf0fd141ca5dff9cf435717196e385b115))

## [1.13.2](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.13.1...workflow-orchestration-plugin-v1.13.2) (2026-10-07)


### Code Refactoring

* **skills:** move reference material out of oversized SKILL.md bodies ([#2922](https://github.com/laurigates/claude-plugins/issues/2922)) ([79fd4ae](https://github.com/laurigates/claude-plugins/commit/79fd4ae75f7c9260a71e92b6ecf16e0a735eed6f))

## [1.13.1](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.13.0...workflow-orchestration-plugin-v1.13.1) (2026-10-05)


### Documentation

* **workflow-orchestration-plugin:** note that follow-up-filing issue sweeps do not converge ([#2898](https://github.com/laurigates/claude-plugins/issues/2898)) ([44b26e0](https://github.com/laurigates/claude-plugins/commit/44b26e09e6ba58b6571169bec6345ca4ee90751c))

## [1.13.0](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.12.1...workflow-orchestration-plugin-v1.13.0) (2026-09-29)


### Features

* promote licence-position and workflow-scale rules to skills ([#2860](https://github.com/laurigates/claude-plugins/issues/2860)) ([a6ec7d0](https://github.com/laurigates/claude-plugins/commit/a6ec7d0caefff29b6f46cc76e1c3f5bba064b5c6))

## [1.12.1](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.12.0...workflow-orchestration-plugin-v1.12.1) (2026-09-27)


### Bug Fixes

* **hooks-plugin:** replace workflow-scale estimator with a count-or-ask rule ([#2831](https://github.com/laurigates/claude-plugins/issues/2831)) ([4b934fa](https://github.com/laurigates/claude-plugins/commit/4b934fae9b23416182e5d46cbc7aad376091956f))

## [1.12.0](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.11.1...workflow-orchestration-plugin-v1.12.0) (2026-09-24)


### Features

* **plugins:** add state-packet ordering fields and bounded trace attribution ([#2775](https://github.com/laurigates/claude-plugins/issues/2775)) ([520d551](https://github.com/laurigates/claude-plugins/commit/520d5517307813405b1c7babd737c20a92715cc2)), closes [#2693](https://github.com/laurigates/claude-plugins/issues/2693) [#2694](https://github.com/laurigates/claude-plugins/issues/2694)

## [1.11.1](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.11.0...workflow-orchestration-plugin-v1.11.1) (2026-09-19)


### Bug Fixes

* **workflow-orchestration-plugin:** quote the frontmatter description so it parses as YAML ([3932967](https://github.com/laurigates/claude-plugins/commit/39329678af7b8364c313f1568628585b52a36415))


### Documentation

* **agent-patterns-plugin:** document Workflow agent unreachability and post-run branch pinning ([9fea9a6](https://github.com/laurigates/claude-plugins/commit/9fea9a650fe3c5fd9316847e0d7f9c9f0a9267d0)), closes [#2614](https://github.com/laurigates/claude-plugins/issues/2614)

## [1.11.0](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.10.1...workflow-orchestration-plugin-v1.11.0) (2026-09-10)


### Features

* **workflow-orchestration-plugin:** recover an interrupted Workflow run ([#2626](https://github.com/laurigates/claude-plugins/issues/2626)) ([df1857f](https://github.com/laurigates/claude-plugins/commit/df1857f08f8f3b314c8771db83a548f1cc6de995))

## [1.10.1](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.10.0...workflow-orchestration-plugin-v1.10.1) (2026-09-02)


### Bug Fixes

* **plugins:** adapt rules, skills, agents, and guards for Claude Fable 5.1 ([#2561](https://github.com/laurigates/claude-plugins/issues/2561)) ([b9e1101](https://github.com/laurigates/claude-plugins/commit/b9e11016b20c42b0ff95c5fef57e98584a4e7c07))

## [1.10.0](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.9.3...workflow-orchestration-plugin-v1.10.0) (2026-08-08)


### Features

* **workflow-orchestration-plugin:** ship the verify-before-filing workflow harness template ([#2313](https://github.com/laurigates/claude-plugins/issues/2313)) ([0ea94ee](https://github.com/laurigates/claude-plugins/commit/0ea94ee4128612a7442a6f259fdd9485a2428f64)), closes [#2167](https://github.com/laurigates/claude-plugins/issues/2167)

## [1.9.3](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.9.2...workflow-orchestration-plugin-v1.9.3) (2026-08-07)


### Code Refactoring

* **agent-patterns-plugin:** land the Tier C schema and prose deltas, no harness ([#2283](https://github.com/laurigates/claude-plugins/issues/2283)) ([9a1c5e7](https://github.com/laurigates/claude-plugins/commit/9a1c5e70fa0f25467f4b3d8e67c564052c4b3671)), closes [#2173](https://github.com/laurigates/claude-plugins/issues/2173)

## [1.9.2](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.9.1...workflow-orchestration-plugin-v1.9.2) (2026-07-29)


### Code Refactoring

* **agent-patterns-plugin:** split parallel-agent-dispatch into references/ ([#2207](https://github.com/laurigates/claude-plugins/issues/2207)) ([fae2307](https://github.com/laurigates/claude-plugins/commit/fae230775286f2a4e4d4a509e7e96950bef85b0a)), closes [#2143](https://github.com/laurigates/claude-plugins/issues/2143)

## [1.9.1](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.9.0...workflow-orchestration-plugin-v1.9.1) (2026-07-29)


### Code Refactoring

* **workflow-orchestration-plugin:** extract file-wave.sh with gh|glab dispatch ([#2206](https://github.com/laurigates/claude-plugins/issues/2206)) ([41934fd](https://github.com/laurigates/claude-plugins/commit/41934fdd714429a0832747fcd61ba575530a9cc9)), closes [#2166](https://github.com/laurigates/claude-plugins/issues/2166) [#2174](https://github.com/laurigates/claude-plugins/issues/2174)

## [1.9.0](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.8.1...workflow-orchestration-plugin-v1.9.0) (2026-06-23)


### Features

* add execution-grounded-review skill and software-design-plugin ([#1770](https://github.com/laurigates/claude-plugins/issues/1770)) ([9df5a28](https://github.com/laurigates/claude-plugins/commit/9df5a28bc766593340699118a5b57de42a558c08))

## [1.8.1](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.8.0...workflow-orchestration-plugin-v1.8.1) (2026-06-23)


### Bug Fixes

* **agent-patterns-plugin:** rework agent-teams for implicit-team model ([#1772](https://github.com/laurigates/claude-plugins/issues/1772)) ([be9a44e](https://github.com/laurigates/claude-plugins/commit/be9a44ef6d2f83ec7e583fa4a882b37a2cd8b824))

## [1.8.0](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.7.1...workflow-orchestration-plugin-v1.8.0) (2026-06-22)


### Features

* **workflow-orchestration-plugin:** gate checkpoint phases on an independent verifier ([#1737](https://github.com/laurigates/claude-plugins/issues/1737)) ([165d048](https://github.com/laurigates/claude-plugins/commit/165d0486225ef1d58587ef5547611562eaefd2db))

## [1.7.1](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.7.0...workflow-orchestration-plugin-v1.7.1) (2026-06-20)


### Bug Fixes

* **hooks-plugin:** guard test/hook mktemp -d sandboxes against shared-checkout git leak ([#1719](https://github.com/laurigates/claude-plugins/issues/1719)) ([448b212](https://github.com/laurigates/claude-plugins/commit/448b2127a7240136dffd721ad1309c2375cc0814))

## [1.7.0](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.6.0...workflow-orchestration-plugin-v1.7.0) (2026-06-18)


### Features

* **scripts:** context-command execution harness + sweep 122 fragile Context commands ([#1690](https://github.com/laurigates/claude-plugins/issues/1690)) ([609342f](https://github.com/laurigates/claude-plugins/commit/609342f2c5b6b5f2ee555f83dbac1f5f3dd1f93d))

## [1.6.0](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.5.6...workflow-orchestration-plugin-v1.6.0) (2026-06-11)


### Features

* cold-read-gate + workflow-verify-before-filing skills ([#1588](https://github.com/laurigates/claude-plugins/issues/1588)) ([cec93b3](https://github.com/laurigates/claude-plugins/commit/cec93b3e4024cb02d29c962e6e809f82bfa08d60))

## [1.5.6](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.5.5...workflow-orchestration-plugin-v1.5.6) (2026-06-10)


### Code Refactoring

* **workflow-orchestration-plugin:** extract workflow-preflight procedure to scripts + regression test ([#1567](https://github.com/laurigates/claude-plugins/issues/1567)) ([0cbe02a](https://github.com/laurigates/claude-plugins/commit/0cbe02aff2ba37c793dce4820bc0af5b784b378b))

## [1.5.5](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.5.4...workflow-orchestration-plugin-v1.5.5) (2026-06-10)


### Performance

* **workflow-orchestration-plugin:** extract workflow-preflight state-gathering into preflight.sh ([#1562](https://github.com/laurigates/claude-plugins/issues/1562)) ([03abec0](https://github.com/laurigates/claude-plugins/commit/03abec0d396a0c503bb7c8697f5f6339996aa82f))

## [1.5.4](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.5.3...workflow-orchestration-plugin-v1.5.4) (2026-06-04)


### Bug Fixes

* resolve actionable open issues ([#1424](https://github.com/laurigates/claude-plugins/issues/1424), [#1425](https://github.com/laurigates/claude-plugins/issues/1425), [#1463](https://github.com/laurigates/claude-plugins/issues/1463)) ([#1500](https://github.com/laurigates/claude-plugins/issues/1500)) ([81afcee](https://github.com/laurigates/claude-plugins/commit/81afceeb292fed2feac4a0580f92501564c95866))

## [1.5.3](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.5.2...workflow-orchestration-plugin-v1.5.3) (2026-05-29)


### Code Refactoring

* **workflow-orchestration-plugin:** dedupe wave-dispatch against agent-patterns ([#1448](https://github.com/laurigates/claude-plugins/issues/1448)) ([f18d2c6](https://github.com/laurigates/claude-plugins/commit/f18d2c61d05a2e9069b353de313aa51c8727db17))

## [1.5.2](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.5.1...workflow-orchestration-plugin-v1.5.2) (2026-05-14)


### Code Refactoring

* **workflow-orchestration-plugin:** further tighten descriptions under 180 chars ([85c010a](https://github.com/laurigates/claude-plugins/commit/85c010af5e728b9495b59e97bc1a6b8d8139abeb))
* **workflow-orchestration-plugin:** tighten skill descriptions (continuation) ([107ce55](https://github.com/laurigates/claude-plugins/commit/107ce55cdcee6f0825d3447fcc6cdcb69ed02633))
* **workflow-orchestration-plugin:** tighten skill descriptions for listing budget ([e2f8058](https://github.com/laurigates/claude-plugins/commit/e2f8058026d3e9760e79a52a44d767011b4be141))

## [1.5.1](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.5.0...workflow-orchestration-plugin-v1.5.1) (2026-05-09)


### Documentation

* trim oversized SKILL.md descriptions across 41 plugins ([#1265](https://github.com/laurigates/claude-plugins/issues/1265)) ([e13d9f4](https://github.com/laurigates/claude-plugins/commit/e13d9f46a010559082c6d5eb61b0cb891843bf97))

## [1.5.0](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.4.3...workflow-orchestration-plugin-v1.5.0) (2026-04-24)


### Features

* **workflow-orchestration-plugin:** add workflow-wave-dispatch skill ([#1132](https://github.com/laurigates/claude-plugins/issues/1132)) ([d21bc24](https://github.com/laurigates/claude-plugins/commit/d21bc2412826f89d4c5ea1abda011632edbe713f))

## [1.4.3](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.4.2...workflow-orchestration-plugin-v1.4.3) (2026-04-15)


### Documentation

* **plugins:** add flow diagrams for router and pipeline plugins ([#1034](https://github.com/laurigates/claude-plugins/issues/1034)) ([a5e0e08](https://github.com/laurigates/claude-plugins/commit/a5e0e087495f0e835c3ad7e5dcf5bf7f4e61ad02))

## [1.4.2](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.4.1...workflow-orchestration-plugin-v1.4.2) (2026-04-08)


### Bug Fixes

* **blueprint-plugin:** remove model field from skills and fix invocation syntax ([#1007](https://github.com/laurigates/claude-plugins/issues/1007)) ([42e1e5b](https://github.com/laurigates/claude-plugins/commit/42e1e5b6c73d43e5de4b27cdee16e316de44d4c0))

## [1.4.1](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.4.0...workflow-orchestration-plugin-v1.4.1) (2026-03-09)


### Bug Fixes

* **finops-plugin,git-plugin:** replace gh repo view with git remote in context commands ([#913](https://github.com/laurigates/claude-plugins/issues/913)) ([f4cf31a](https://github.com/laurigates/claude-plugins/commit/f4cf31aebdc00d6a6d7ca911db3cf1534b13ce75))

## [1.4.0](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.3.0...workflow-orchestration-plugin-v1.4.0) (2026-02-27)


### Features

* integrate worktree isolation into agent framework ([#830](https://github.com/laurigates/claude-plugins/issues/830)) ([564ffcf](https://github.com/laurigates/claude-plugins/commit/564ffcf8f34cf9d672816b42dabcf1280c701589))

## [1.3.0](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.2.1...workflow-orchestration-plugin-v1.3.0) (2026-02-25)


### Features

* **python-plugin:** replace mypy with ty for type checking ([96a1aaa](https://github.com/laurigates/claude-plugins/commit/96a1aaa9c5f7e07725c72ce0a6f99f7fbf222d57))
* replace mypy with ty for Python type checking ([#808](https://github.com/laurigates/claude-plugins/issues/808)) ([96a1aaa](https://github.com/laurigates/claude-plugins/commit/96a1aaa9c5f7e07725c72ce0a6f99f7fbf222d57))

## [1.2.1](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.2.0...workflow-orchestration-plugin-v1.2.1) (2026-02-23)


### Bug Fixes

* remove 2&gt;/dev/null from context commands across all plugins ([#792](https://github.com/laurigates/claude-plugins/issues/792)) ([c72e67e](https://github.com/laurigates/claude-plugins/commit/c72e67ee37e809449f0e6282c48fac01363a59fd))

## [1.2.0](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.1.4...workflow-orchestration-plugin-v1.2.0) (2026-02-18)


### Features

* introduce three-tier model palette (opus/sonnet/haiku) ([#709](https://github.com/laurigates/claude-plugins/issues/709)) ([2c1e9cc](https://github.com/laurigates/claude-plugins/commit/2c1e9ccff5d48c2b426beac5b3b38cd4576c79a0))

## [1.1.4](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.1.3...workflow-orchestration-plugin-v1.1.4) (2026-02-16)


### Bug Fixes

* remove pipe/ls operators from context commands and add CI linting ([#653](https://github.com/laurigates/claude-plugins/issues/653)) ([7a01eef](https://github.com/laurigates/claude-plugins/commit/7a01eef21495ed6243277fbaa88082b7ecabc793))

## [1.1.4](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.1.3...workflow-orchestration-plugin-v1.1.4) (2026-02-15)


### Bug Fixes

* remove pipe/ls operators from context commands and add CI linting ([#653](https://github.com/laurigates/claude-plugins/issues/653)) ([7a01eef](https://github.com/laurigates/claude-plugins/commit/7a01eef21495ed6243277fbaa88082b7ecabc793))

## [1.1.3](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.1.2...workflow-orchestration-plugin-v1.1.3) (2026-02-15)


### Bug Fixes

* replace broken context command patterns in skill files ([#644](https://github.com/laurigates/claude-plugins/issues/644)) ([440ba34](https://github.com/laurigates/claude-plugins/commit/440ba347bcc73a0512f74975cfd6b4af9fe8566e))

## [1.1.2](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.1.1...workflow-orchestration-plugin-v1.1.2) (2026-02-14)


### Documentation

* **git-plugin:** add conventional commits standards ([#616](https://github.com/laurigates/claude-plugins/issues/616)) ([5b74389](https://github.com/laurigates/claude-plugins/commit/5b74389ecdf5223dd62368390ecd9b36ccb1596c))

## [1.1.1](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.1.0...workflow-orchestration-plugin-v1.1.1) (2026-02-14)


### Code Refactoring

* restructure 11 skills to execution pattern ([#609](https://github.com/laurigates/claude-plugins/issues/609)) ([0aff44a](https://github.com/laurigates/claude-plugins/commit/0aff44ae5768e3cd3aedfed568137738fc298bbc))

## [1.1.0](https://github.com/laurigates/claude-plugins/compare/workflow-orchestration-plugin-v1.0.0...workflow-orchestration-plugin-v1.1.0) (2026-02-08)


### Features

* **workflow-orchestration-plugin:** add workflow orchestration plugin ([#514](https://github.com/laurigates/claude-plugins/issues/514)) ([676a485](https://github.com/laurigates/claude-plugins/commit/676a485b9a9b127bc34655021a15ab0b55784fb1))
