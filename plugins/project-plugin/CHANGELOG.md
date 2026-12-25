# Changelog

## [1.22.0](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.21.20...project-plugin-v1.22.0) (2026-12-25)


### Features

* **adapters:** support OpenCode 2 and keep user agents on install ([#4215](https://github.com/laurigates/claude-plugins/issues/4215)) ([dbff0e1](https://github.com/laurigates/claude-plugins/commit/dbff0e11c4957e9b8db4a5620c87addf049eba37))

## [1.21.20](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.21.19...project-plugin-v1.21.20) (2026-12-23)


### Bug Fixes

* **project-plugin:** correct the plugin content against current docs ([666aa98](https://github.com/laurigates/claude-plugins/commit/666aa98a6d128e444a9a3c0d2956e49d20d5eaa6))

## [1.21.19](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.21.18...project-plugin-v1.21.19) (2026-12-14)


### Bug Fixes

* **testing-plugin:** resolve stale agent refs, push tests down in tier selection ([#4062](https://github.com/laurigates/claude-plugins/issues/4062)) ([e167213](https://github.com/laurigates/claude-plugins/commit/e1672131d5bad451e9b7a2da67ed7f9b9f8c75e3))

## [1.21.18](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.21.17...project-plugin-v1.21.18) (2026-12-05)


### Bug Fixes

* issue convergence round 2 (changelog reviews, verifier rollups, blueprint, configure, grants) ([#3983](https://github.com/laurigates/claude-plugins/issues/3983)) ([b4eb15b](https://github.com/laurigates/claude-plugins/commit/b4eb15b425ce1b60fdef1a1c941eef38789b06e5))

## [1.21.17](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.21.16...project-plugin-v1.21.17) (2026-11-17)


### Bug Fixes

* **skills:** stop test-loop pattern eval and anchor bundled script paths ([#3708](https://github.com/laurigates/claude-plugins/issues/3708)) ([0658c31](https://github.com/laurigates/claude-plugins/commit/0658c313953478603550b4464f71310221b93ddc))

## [1.21.16](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.21.15...project-plugin-v1.21.16) (2026-11-16)


### Bug Fixes

* **repo:** narrow the bare Bash grant in 221 skills and lint full-shell grants ([#3670](https://github.com/laurigates/claude-plugins/issues/3670)) ([bc95ec9](https://github.com/laurigates/claude-plugins/commit/bc95ec96842b386f5c0ce2ff3e105fd5189c97b1))

## [1.21.15](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.21.14...project-plugin-v1.21.15) (2026-11-15)


### Bug Fixes

* **repo:** drop command substitutions that void bundled-script grants and guard them marketplace-wide ([#3663](https://github.com/laurigates/claude-plugins/issues/3663)) ([7b76407](https://github.com/laurigates/claude-plugins/commit/7b7640740c4dba42bb4e491f7ca44f1df8b1f720))

## [1.21.14](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.21.13...project-plugin-v1.21.14) (2026-11-14)


### Bug Fixes

* **repo:** take maintainer-specific paths and owners in shipped skills from context ([#3656](https://github.com/laurigates/claude-plugins/issues/3656)) ([5f547a1](https://github.com/laurigates/claude-plugins/commit/5f547a1e00fcf7ec31dcea25fcfc1fdd5db02976))

## [1.21.13](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.21.12...project-plugin-v1.21.13) (2026-11-07)


### Bug Fixes

* **skills:** match Context probes with -path and repair Claude workflow templates ([#3454](https://github.com/laurigates/claude-plugins/issues/3454)) ([6dad0a9](https://github.com/laurigates/claude-plugins/commit/6dad0a9a686de0f1386093a6d86d88b90fb74691))

## [1.21.12](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.21.11...project-plugin-v1.21.12) (2026-10-12)


### Code Refactoring

* **project-plugin:** read blueprint state via /blueprint:status in project-continue ([#3056](https://github.com/laurigates/claude-plugins/issues/3056)) ([e01d959](https://github.com/laurigates/claude-plugins/commit/e01d9599ee12b8f2d39457d4de71b61543a8decf)), closes [#2184](https://github.com/laurigates/claude-plugins/issues/2184)

## [1.21.11](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.21.10...project-plugin-v1.21.11) (2026-10-10)


### Documentation

* **skills:** point Context-block references at the Context anchor and lower the positional baseline ([#2973](https://github.com/laurigates/claude-plugins/issues/2973)) ([921b3be](https://github.com/laurigates/claude-plugins/commit/921b3be483a0e8f5cc709dc0369eb659b599bbeb))

## [1.21.10](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.21.9...project-plugin-v1.21.10) (2026-10-10)


### Bug Fixes

* **scripts:** sweep printf|echo "$var" | grep -q from every pipefail suite and widen lint Check 6 ([#2996](https://github.com/laurigates/claude-plugins/issues/2996)) ([32f124d](https://github.com/laurigates/claude-plugins/commit/32f124d41f428967305ef6beb564fd8ebc1f3279))

## [1.21.9](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.21.8...project-plugin-v1.21.9) (2026-10-07)


### Bug Fixes

* **skills:** resolve slash commands and read references/ sidecars in content guards ([#2945](https://github.com/laurigates/claude-plugins/issues/2945)) ([3057350](https://github.com/laurigates/claude-plugins/commit/305735016549ce5c66f5b4b9803c61bfec46ec75))

## [1.21.8](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.21.7...project-plugin-v1.21.8) (2026-09-26)


### Bug Fixes

* **project-plugin:** record that changelog triage publishes from a bash step ([#2771](https://github.com/laurigates/claude-plugins/issues/2771)) ([19414e2](https://github.com/laurigates/claude-plugins/commit/19414e2e045d0299f7a1a7d457d1d3ae37061ebb))

## [1.21.7](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.21.6...project-plugin-v1.21.7) (2026-09-24)


### Bug Fixes

* **project-plugin:** catch bare tool removals and retire TaskOutput ([#2752](https://github.com/laurigates/claude-plugins/issues/2752)) ([2e07766](https://github.com/laurigates/claude-plugins/commit/2e07766617d92e8955e9939014e949836b6356ba))

## [1.21.6](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.21.5...project-plugin-v1.21.6) (2026-09-05)


### Code Refactoring

* **testing-plugin:** disambiguate the test-runner skill descriptions (cluster 1) ([#2607](https://github.com/laurigates/claude-plugins/issues/2607)) ([746e349](https://github.com/laurigates/claude-plugins/commit/746e34930840804cbac0ed7b91d1d914898269af))

## [1.21.5](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.21.4...project-plugin-v1.21.5) (2026-09-02)


### Bug Fixes

* **plugins:** adapt rules, skills, agents, and guards for Claude Fable 5.1 ([#2561](https://github.com/laurigates/claude-plugins/issues/2561)) ([b9e1101](https://github.com/laurigates/claude-plugins/commit/b9e11016b20c42b0ff95c5fef57e98584a4e7c07))

## [1.21.4](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.21.3...project-plugin-v1.21.4) (2026-08-26)


### Bug Fixes

* **configure-plugin:** accept bun.lock alongside legacy bun.lockb ([#2501](https://github.com/laurigates/claude-plugins/issues/2501)) ([0496a7e](https://github.com/laurigates/claude-plugins/commit/0496a7eff6a4a3c39d698bd1af6fbad1efd77bcc)), closes [#2496](https://github.com/laurigates/claude-plugins/issues/2496)

## [1.21.3](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.21.2...project-plugin-v1.21.3) (2026-08-15)


### Code Refactoring

* **skills:** disambiguate cluster-6 skill descriptions ([#2401](https://github.com/laurigates/claude-plugins/issues/2401)) ([08aee60](https://github.com/laurigates/claude-plugins/commit/08aee609a6308f4e53692229ea1177f69800c5ea)), closes [#2244](https://github.com/laurigates/claude-plugins/issues/2244)

## [1.21.2](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.21.1...project-plugin-v1.21.2) (2026-08-07)


### Bug Fixes

* **code-quality-plugin:** replace unrendered template conditionals with a detection step and lookup table ([#2289](https://github.com/laurigates/claude-plugins/issues/2289)) ([a743cff](https://github.com/laurigates/claude-plugins/commit/a743cff9fc9a1650218a5d357937e5f90149435f)), closes [#2265](https://github.com/laurigates/claude-plugins/issues/2265)

## [1.21.1](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.21.0...project-plugin-v1.21.1) (2026-07-27)


### Bug Fixes

* **project-plugin:** stop project-init aborting when gh is absent ([#2155](https://github.com/laurigates/claude-plugins/issues/2155)) ([49a3e36](https://github.com/laurigates/claude-plugins/commit/49a3e3638cb262848988a6e519eba19a27fd38d0))

## [1.21.0](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.20.0...project-plugin-v1.21.0) (2026-07-04)


### Features

* **project-plugin:** add a deterministic loop driver to project-test-loop ([#1937](https://github.com/laurigates/claude-plugins/issues/1937)) ([e4eb2d1](https://github.com/laurigates/claude-plugins/commit/e4eb2d195e3e4b8728def6f700a52ba57b1e864c)), closes [#1920](https://github.com/laurigates/claude-plugins/issues/1920)

## [1.20.0](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.19.1...project-plugin-v1.20.0) (2026-06-29)


### Features

* **project-plugin:** add deterministic --funnel pre-filter to analyze-skills ([#1884](https://github.com/laurigates/claude-plugins/issues/1884)) ([d091d53](https://github.com/laurigates/claude-plugins/commit/d091d53a259112f9a1ab7ca156b9992021260316))

## [1.19.1](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.19.0...project-plugin-v1.19.1) (2026-06-23)


### Documentation

* **rules:** review Claude Code changelog 2.1.138 → 2.1.185 ([#1771](https://github.com/laurigates/claude-plugins/issues/1771)) ([d53bfdd](https://github.com/laurigates/claude-plugins/commit/d53bfddeaa132a8326f33edf69b37d542f00d926))

## [1.19.0](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.18.4...project-plugin-v1.19.0) (2026-06-22)


### Features

* **workflow-orchestration-plugin:** gate checkpoint phases on an independent verifier ([#1737](https://github.com/laurigates/claude-plugins/issues/1737)) ([165d048](https://github.com/laurigates/claude-plugins/commit/165d0486225ef1d58587ef5547611562eaefd2db))

## [1.18.4](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.18.3...project-plugin-v1.18.4) (2026-06-15)


### Bug Fixes

* **git-plugin:** accept issue URLs and #N refs; add arg-handling sweep rule ([#1661](https://github.com/laurigates/claude-plugins/issues/1661)) ([22a9b9c](https://github.com/laurigates/claude-plugins/commit/22a9b9c83c82c3b20483225f7795960e030cbf07))

## [1.18.3](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.18.2...project-plugin-v1.18.3) (2026-06-15)


### Bug Fixes

* **project-plugin:** prune .claude/worktrees/ in analyze-skills.sh ([#1658](https://github.com/laurigates/claude-plugins/issues/1658)) ([56d2425](https://github.com/laurigates/claude-plugins/commit/56d2425362becee180ceb84ebde0206258f89d8f))

## [1.18.2](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.18.1...project-plugin-v1.18.2) (2026-06-14)


### Bug Fixes

* **project-plugin:** anchor changelog deprecation extraction to the verb; refresh removed env-var note ([#1651](https://github.com/laurigates/claude-plugins/issues/1651)) ([8338987](https://github.com/laurigates/claude-plugins/commit/8338987c38e378b77315d5e7a08f317ce6863c1e))

## [1.18.1](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.18.0...project-plugin-v1.18.1) (2026-06-14)


### Bug Fixes

* **project-plugin:** catch tool deprecations in changelog-review + drift-proof skip guard ([#1639](https://github.com/laurigates/claude-plugins/issues/1639)) ([8bdc485](https://github.com/laurigates/claude-plugins/commit/8bdc4859e4dcfab92250da53cb5b19ce2111798a))

## [1.18.0](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.17.0...project-plugin-v1.18.0) (2026-06-10)


### Features

* **session-plugin:** add session bookends plugin with end-of-session orchestrator ([#1561](https://github.com/laurigates/claude-plugins/issues/1561)) ([03e10f9](https://github.com/laurigates/claude-plugins/commit/03e10f9c081a0cff6dae306b47d9d514da3e3265))

## [1.17.0](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.16.2...project-plugin-v1.17.0) (2026-06-08)


### Features

* **project-plugin:** add refocus skill for plan refresh ([#1538](https://github.com/laurigates/claude-plugins/issues/1538)) ([518de12](https://github.com/laurigates/claude-plugins/commit/518de12279eb4a83f4f819cf1690432bf76b8ea8))

## [1.16.2](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.16.1...project-plugin-v1.16.2) (2026-06-06)


### Bug Fixes

* **project-plugin:** remediate audit drift — broken blueprint paths, dead docs, broad Bash ([#1513](https://github.com/laurigates/claude-plugins/issues/1513)) ([b34bf7e](https://github.com/laurigates/claude-plugins/commit/b34bf7e0b0ca41dceb3b4f5cc288515320d51148))

## [1.16.1](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.16.0...project-plugin-v1.16.1) (2026-05-27)


### Bug Fixes

* **project-plugin:** use shell command form for Stop hook ([#1434](https://github.com/laurigates/claude-plugins/issues/1434)) ([f809551](https://github.com/laurigates/claude-plugins/commit/f8095510c3f3ba9511a9a54bd3b599686d21373c))

## [1.16.0](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.15.2...project-plugin-v1.16.0) (2026-05-24)


### Features

* **project-plugin:** add Stop-hook nudge for /project:distill ([#1402](https://github.com/laurigates/claude-plugins/issues/1402)) ([abd823d](https://github.com/laurigates/claude-plugins/commit/abd823d1b68f1ffbf7ba0f2a1aa46726ebf896b1))

## [1.15.2](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.15.1...project-plugin-v1.15.2) (2026-05-22)


### Documentation

* **project-plugin:** document plan-mode flow in project-distill Step 4 ([#1364](https://github.com/laurigates/claude-plugins/issues/1364)) ([d345dfa](https://github.com/laurigates/claude-plugins/commit/d345dfaef5fe56617ebde5195fc4807fc704d8b2))

## [1.15.1](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.15.0...project-plugin-v1.15.1) (2026-05-14)


### Code Refactoring

* **project-plugin:** tighten skill descriptions for listing budget ([e4ff932](https://github.com/laurigates/claude-plugins/commit/e4ff932b9ef9fbdaf88be90db345dbee97655a88))

## [1.15.0](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.14.1...project-plugin-v1.15.0) (2026-05-09)


### Features

* **plugins:** add check_skill_size() lint and trim 4 oversized SKILL.md bodies ([#1284](https://github.com/laurigates/claude-plugins/issues/1284)) ([20c97c9](https://github.com/laurigates/claude-plugins/commit/20c97c93337d52e739ab3619a6d6c473a89903b6))

## [1.14.1](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.14.0...project-plugin-v1.14.1) (2026-05-09)


### Documentation

* trim oversized SKILL.md descriptions across 41 plugins ([#1265](https://github.com/laurigates/claude-plugins/issues/1265)) ([e13d9f4](https://github.com/laurigates/claude-plugins/commit/e13d9f46a010559082c6d5eb61b0cb891843bf97))

## [1.14.0](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.13.2...project-plugin-v1.14.0) (2026-04-28)


### Features

* **project-plugin:** document auto-mode policy for distill/feedback Step 4 ([#1196](https://github.com/laurigates/claude-plugins/issues/1196)) ([ef60a52](https://github.com/laurigates/claude-plugins/commit/ef60a524ef381121391808e6eedbbd0a21586563))

## [1.13.2](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.13.1...project-plugin-v1.13.2) (2026-04-25)


### Documentation

* **project-plugin:** standardise When to Use tables ([#1165](https://github.com/laurigates/claude-plugins/issues/1165)) ([08ba27d](https://github.com/laurigates/claude-plugins/commit/08ba27d76c74d76d8a7068174d10ba6ad758e244)), closes [#1156](https://github.com/laurigates/claude-plugins/issues/1156)

## [1.13.1](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.13.0...project-plugin-v1.13.1) (2026-04-25)


### Documentation

* **project-plugin:** broaden project-distill triggers for codify-workflow ([#1148](https://github.com/laurigates/claude-plugins/issues/1148)) ([d9b3dc7](https://github.com/laurigates/claude-plugins/commit/d9b3dc70a6c2fd557add92e540810be7c2da0cd4)), closes [#1130](https://github.com/laurigates/claude-plugins/issues/1130)

## [1.13.0](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.12.4...project-plugin-v1.13.0) (2026-04-19)


### Features

* make skills discoverable by Claude's auto-invocation ([#1090](https://github.com/laurigates/claude-plugins/issues/1090)) ([cded1da](https://github.com/laurigates/claude-plugins/commit/cded1da1ebaf350cba1285b58ecadbbaa0eb01f6))

## [1.12.4](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.12.3...project-plugin-v1.12.4) (2026-04-08)


### Bug Fixes

* **blueprint-plugin:** remove model field from skills and fix invocation syntax ([#1007](https://github.com/laurigates/claude-plugins/issues/1007)) ([42e1e5b](https://github.com/laurigates/claude-plugins/commit/42e1e5b6c73d43e5de4b27cdee16e316de44d4c0))

## [1.12.3](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.12.2...project-plugin-v1.12.3) (2026-03-25)


### Bug Fixes

* **git-plugin,project-plugin:** upgrade skills to opus to fix rate limit errors ([#978](https://github.com/laurigates/claude-plugins/issues/978)) ([a8fb9ba](https://github.com/laurigates/claude-plugins/commit/a8fb9baf492cbe79dd635b9bcc6f957c77ddcd82))

## [1.12.2](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.12.1...project-plugin-v1.12.2) (2026-03-24)


### Performance

* **git-plugin,project-plugin:** reduce skill token consumption by 54% ([#976](https://github.com/laurigates/claude-plugins/issues/976)) ([26b67d8](https://github.com/laurigates/claude-plugins/commit/26b67d8a5dac2a3ef8f85f9a6d7972ccb2cce89d))

## [1.12.1](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.12.0...project-plugin-v1.12.1) (2026-03-19)


### Bug Fixes

* **project-plugin:** reduce API rate limit hits in project-distill --all ([9f1a868](https://github.com/laurigates/claude-plugins/commit/9f1a868cdc18963f8dbe09748cdc7aec5425a926))


### Performance

* project-distill skill for batch API calls and efficiency ([#965](https://github.com/laurigates/claude-plugins/issues/965)) ([9f1a868](https://github.com/laurigates/claude-plugins/commit/9f1a868cdc18963f8dbe09748cdc7aec5425a926))

## [1.12.0](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.11.1...project-plugin-v1.12.0) (2026-03-05)


### Features

* standardize shell script conventions and add linting ([#892](https://github.com/laurigates/claude-plugins/issues/892)) ([0eba700](https://github.com/laurigates/claude-plugins/commit/0eba7009728418bdef6355bd91fc9ee50c6982a8))

## [1.11.1](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.11.0...project-plugin-v1.11.1) (2026-03-01)


### Bug Fixes

* replace test -f/-d with find in context commands ([#850](https://github.com/laurigates/claude-plugins/issues/850)) ([a236ac8](https://github.com/laurigates/claude-plugins/commit/a236ac80ab81ce37878268b2ad76f7ad6d4aa5fb))

## [1.11.0](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.10.2...project-plugin-v1.11.0) (2026-02-27)


### Features

* add metadata fields to skill definitions across all plugins ([#828](https://github.com/laurigates/claude-plugins/issues/828)) ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))
* add skill invocation control via user-invocable and disable-model-invocation frontmatter ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))

## [1.10.2](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.10.1...project-plugin-v1.10.2) (2026-02-26)


### Bug Fixes

* **scripts:** enhance context command linter with stderr safety checks and fix violations ([#819](https://github.com/laurigates/claude-plugins/issues/819)) ([2975b9b](https://github.com/laurigates/claude-plugins/commit/2975b9b0bf6698bdecf627e3d28bad06fde03cd1))

## [1.10.1](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.10.0...project-plugin-v1.10.1) (2026-02-25)


### Bug Fixes

* **skills:** add missing args field to 57 skills with argument-hint ([#812](https://github.com/laurigates/claude-plugins/issues/812)) ([f670423](https://github.com/laurigates/claude-plugins/commit/f670423777d3d0e4edf52a1594ad82efaa13793e)), closes [#805](https://github.com/laurigates/claude-plugins/issues/805)

## [1.10.0](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.9.5...project-plugin-v1.10.0) (2026-02-25)


### Features

* **python-plugin:** replace mypy with ty for type checking ([96a1aaa](https://github.com/laurigates/claude-plugins/commit/96a1aaa9c5f7e07725c72ce0a6f99f7fbf222d57))
* replace mypy with ty for Python type checking ([#808](https://github.com/laurigates/claude-plugins/issues/808)) ([96a1aaa](https://github.com/laurigates/claude-plugins/commit/96a1aaa9c5f7e07725c72ce0a6f99f7fbf222d57))

## [1.9.5](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.9.4...project-plugin-v1.9.5) (2026-02-23)


### Bug Fixes

* remove 2&gt;/dev/null from context commands across all plugins ([#792](https://github.com/laurigates/claude-plugins/issues/792)) ([c72e67e](https://github.com/laurigates/claude-plugins/commit/c72e67ee37e809449f0e6282c48fac01363a59fd))

## [1.9.4](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.9.3...project-plugin-v1.9.4) (2026-02-23)


### Bug Fixes

* **project-plugin:** remove shell operators from context commands ([#790](https://github.com/laurigates/claude-plugins/issues/790)) ([99769b5](https://github.com/laurigates/claude-plugins/commit/99769b57f7c373a6cc280571561b06dd9f1a54ef))

## [1.9.3](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.9.2...project-plugin-v1.9.3) (2026-02-23)


### Bug Fixes

* **project-plugin:** make project-distill work without git repo ([#788](https://github.com/laurigates/claude-plugins/issues/788)) ([53647bb](https://github.com/laurigates/claude-plugins/commit/53647bb10fb20e0d293c98c7c193a04e3da6164d))

## [1.9.2](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.9.1...project-plugin-v1.9.2) (2026-02-20)


### Bug Fixes

* **git-plugin:** Improve git command reliability in project-distill skill ([#765](https://github.com/laurigates/claude-plugins/issues/765)) ([96befca](https://github.com/laurigates/claude-plugins/commit/96befcaa949131b03a9d610cb9712a7eaa24c47f))
* **project-plugin:** use git log instead of HEAD~10 range in project-distill ([96befca](https://github.com/laurigates/claude-plugins/commit/96befcaa949131b03a9d610cb9712a7eaa24c47f))

## [1.9.1](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.9.0...project-plugin-v1.9.1) (2026-02-19)


### Bug Fixes

* **project-plugin:** remove redirect operators from context commands in project-distill ([aa6c87a](https://github.com/laurigates/claude-plugins/commit/aa6c87a4d0cf875e4adf32fd82261beaf9199dcd))

## [1.9.0](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.8.5...project-plugin-v1.9.0) (2026-02-18)


### Features

* introduce three-tier model palette (opus/sonnet/haiku) ([#709](https://github.com/laurigates/claude-plugins/issues/709)) ([2c1e9cc](https://github.com/laurigates/claude-plugins/commit/2c1e9ccff5d48c2b426beac5b3b38cd4576c79a0))

## [1.8.5](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.8.4...project-plugin-v1.8.5) (2026-02-15)


### Bug Fixes

* remove pipe/ls operators from context commands and add CI linting ([#653](https://github.com/laurigates/claude-plugins/issues/653)) ([7a01eef](https://github.com/laurigates/claude-plugins/commit/7a01eef21495ed6243277fbaa88082b7ecabc793))

## [1.8.4](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.8.3...project-plugin-v1.8.4) (2026-02-15)


### Bug Fixes

* replace broken context command patterns in skill files ([#644](https://github.com/laurigates/claude-plugins/issues/644)) ([440ba34](https://github.com/laurigates/claude-plugins/commit/440ba347bcc73a0512f74975cfd6b4af9fe8566e))

## [1.8.3](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.8.2...project-plugin-v1.8.3) (2026-02-14)


### Documentation

* **git-plugin:** add conventional commits standards ([#616](https://github.com/laurigates/claude-plugins/issues/616)) ([5b74389](https://github.com/laurigates/claude-plugins/commit/5b74389ecdf5223dd62368390ecd9b36ccb1596c))

## [1.8.2](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.8.1...project-plugin-v1.8.2) (2026-02-14)


### Code Refactoring

* restructure 11 skills to execution pattern ([#609](https://github.com/laurigates/claude-plugins/issues/609)) ([0aff44a](https://github.com/laurigates/claude-plugins/commit/0aff44ae5768e3cd3aedfed568137738fc298bbc))

## [1.8.1](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.8.0...project-plugin-v1.8.1) (2026-02-13)


### Documentation

* improve skill documentation, standards, and context patterns ([#599](https://github.com/laurigates/claude-plugins/issues/599)) ([4a351dc](https://github.com/laurigates/claude-plugins/commit/4a351dcfac7229dd26586cdf7c8cbd51fec451d2))
* **skills:** improve documentation, standards, and context patterns ([4a351dc](https://github.com/laurigates/claude-plugins/commit/4a351dcfac7229dd26586cdf7c8cbd51fec451d2)), closes [#596](https://github.com/laurigates/claude-plugins/issues/596)

## [1.8.0](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.7.0...project-plugin-v1.8.0) (2026-02-12)


### Features

* **blueprint-plugin:** add v3.0→v3.1 migration and remove work-overview references ([e9849b0](https://github.com/laurigates/claude-plugins/commit/e9849b0a0d3d434432d32e68fee3498696fb09c8))

## [1.7.0](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.6.2...project-plugin-v1.7.0) (2026-02-11)


### Features

* **project-plugin:** add /project:distill skill for session knowledge capture ([f2b9f7e](https://github.com/laurigates/claude-plugins/commit/f2b9f7e51cbaf7a7656e0dfd505bc75f6662ac29))


### Code Refactoring

* **project-plugin:** improve project-distill skill discoverability and robustness ([002a8c8](https://github.com/laurigates/claude-plugins/commit/002a8c8feb6e6ab0c943509689375aba95b15abd))

## [1.6.2](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.6.1...project-plugin-v1.6.2) (2026-02-08)


### Bug Fixes

* update skill review dates to trigger release sync ([#489](https://github.com/laurigates/claude-plugins/issues/489)) ([ca20d06](https://github.com/laurigates/claude-plugins/commit/ca20d0667baaa31dfa805c7dc775a1828c515223))

## [1.6.1](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.6.0...project-plugin-v1.6.1) (2026-02-05)


### Code Refactoring

* move plugin root scripts to scripts/ subdirectory ([d7344f8](https://github.com/laurigates/claude-plugins/commit/d7344f8f567ee5640aba182049f7aada5e8f4134))

## [1.6.0](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.5.2...project-plugin-v1.6.0) (2026-02-03)


### Features

* Add args and argument-hint parameters to commands ([6f7958e](https://github.com/laurigates/claude-plugins/commit/6f7958e78ba39b91e6d1e918935d58ae7ad376aa))

## [1.5.2](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.5.1...project-plugin-v1.5.2) (2026-02-01)


### Code Refactoring

* **blueprint-plugin:** remove deprecated generate-commands ([#292](https://github.com/laurigates/claude-plugins/issues/292)) ([438cb35](https://github.com/laurigates/claude-plugins/commit/438cb353127522bc1c96c499d4fcabbb71934969))

## [1.5.1](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.5.0...project-plugin-v1.5.1) (2026-02-01)


### Bug Fixes

* enforce granular Bash permissions across all plugins ([#267](https://github.com/laurigates/claude-plugins/issues/267)) ([afeb507](https://github.com/laurigates/claude-plugins/commit/afeb50754838c2923807c8f2a248b3798fd4281c))

## [1.5.0](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.4.0...project-plugin-v1.5.0) (2026-01-24)


### Features

* **git-plugin,code-quality-plugin,project-plugin:** add supporting scripts to skills ([#206](https://github.com/laurigates/claude-plugins/issues/206)) ([0b33d50](https://github.com/laurigates/claude-plugins/commit/0b33d502e18584b264c7c4a99dddda54dc573d08))

## [1.4.0](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.3.0...project-plugin-v1.4.0) (2026-01-23)


### Features

* add model specification to all skills and commands ([#131](https://github.com/laurigates/claude-plugins/issues/131)) ([81f2961](https://github.com/laurigates/claude-plugins/commit/81f296155b50864b8b1687b9eb18a9c2cbb08791))

## [1.3.0](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.2.1...project-plugin-v1.3.0) (2026-01-15)


### Features

* **changelog-plugin:** add automated Claude Code changelog tracking ([#74](https://github.com/laurigates/claude-plugins/issues/74)) ([0e24de9](https://github.com/laurigates/claude-plugins/commit/0e24de982762a515929e05e1f260ff4daf46278a))

## [1.2.1](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.2.0...project-plugin-v1.2.1) (2026-01-09)


### Bug Fixes

* sync plugin.json versions to match release-please manifest ([1ac44e1](https://github.com/laurigates/claude-plugins/commit/1ac44e1240eed27eb3f829edaaac9bc863634d89))

## [1.2.1](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.2.0...project-plugin-v1.2.1) (2026-01-09)


### Bug Fixes

* sync plugin.json versions to match release-please manifest ([1ac44e1](https://github.com/laurigates/claude-plugins/commit/1ac44e1240eed27eb3f829edaaac9bc863634d89))

## [1.2.0](https://github.com/laurigates/claude-plugins/compare/project-plugin-v1.1.0...project-plugin-v1.2.0) (2025-12-28)


### Features

* **blueprint:** add version tracking, modular rules, and CLAUDE.md management ([e6fd2c0](https://github.com/laurigates/claude-plugins/commit/e6fd2c01554c474044b88bafe95aef9d534b6b1a))
