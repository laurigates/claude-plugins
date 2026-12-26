# Changelog

## [1.19.0](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.18.0...taskwarrior-plugin-v1.19.0) (2026-12-25)


### Features

* **adapters:** support OpenCode 2 and keep user agents on install ([#4215](https://github.com/laurigates/claude-plugins/issues/4215)) ([dbff0e1](https://github.com/laurigates/claude-plugins/commit/dbff0e11c4957e9b8db4a5620c87addf049eba37))

## [1.18.0](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.17.2...taskwarrior-plugin-v1.18.0) (2026-12-24)


### Features

* **repo:** apply nine research, changelog and audit reports ([#4229](https://github.com/laurigates/claude-plugins/issues/4229)) ([bb36302](https://github.com/laurigates/claude-plugins/commit/bb36302b3a58007f1e742b41cd8f06ff20e32162))

## [1.17.2](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.17.1...taskwarrior-plugin-v1.17.2) (2026-12-23)


### Bug Fixes

* **taskwarrior-plugin:** correct the plugin content against current docs ([350dfa7](https://github.com/laurigates/claude-plugins/commit/350dfa7337b0dd04243b8bd802cdbd48b914bd25))

## [1.17.1](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.17.0...taskwarrior-plugin-v1.17.1) (2026-12-05)


### Bug Fixes

* issue convergence round 2 (changelog reviews, verifier rollups, blueprint, configure, grants) ([#3983](https://github.com/laurigates/claude-plugins/issues/3983)) ([b4eb15b](https://github.com/laurigates/claude-plugins/commit/b4eb15b425ce1b60fdef1a1c941eef38789b06e5))

## [1.17.0](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.16.5...taskwarrior-plugin-v1.17.0) (2026-11-30)


### Features

* **taskwarrior-plugin:** fall back to the remote name and list nearest slugs in task-status ([88cd5fc](https://github.com/laurigates/claude-plugins/commit/88cd5fcd7ebac9dd3df6cf912e20d92dab8be4cc)), closes [#3817](https://github.com/laurigates/claude-plugins/issues/3817)

## [1.16.5](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.16.4...taskwarrior-plugin-v1.16.5) (2026-11-24)


### Documentation

* **claude:** context diet 2026-11-24 ([#3788](https://github.com/laurigates/claude-plugins/issues/3788)) ([a4e0432](https://github.com/laurigates/claude-plugins/commit/a4e04323190f5e81715ed2a843ff7afdb916b971))

## [1.16.4](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.16.3...taskwarrior-plugin-v1.16.4) (2026-11-15)


### Bug Fixes

* **repo:** drop command substitutions that void bundled-script grants and guard them marketplace-wide ([#3663](https://github.com/laurigates/claude-plugins/issues/3663)) ([7b76407](https://github.com/laurigates/claude-plugins/commit/7b7640740c4dba42bb4e491f7ca44f1df8b1f720))

## [1.16.3](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.16.2...taskwarrior-plugin-v1.16.3) (2026-11-14)


### Bug Fixes

* **repo:** take maintainer-specific paths and owners in shipped skills from context ([#3656](https://github.com/laurigates/claude-plugins/issues/3656)) ([5f547a1](https://github.com/laurigates/claude-plugins/commit/5f547a1e00fcf7ec31dcea25fcfc1fdd5db02976))

## [1.16.2](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.16.1...taskwarrior-plugin-v1.16.2) (2026-11-04)


### Code Refactoring

* **taskwarrior-plugin:** move task-done detail to REFERENCE.md ([790f7dc](https://github.com/laurigates/claude-plugins/commit/790f7dc0387f4fd28ec2e7812cc678ce9536fa8f))

## [1.16.1](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.16.0...taskwarrior-plugin-v1.16.1) (2026-11-04)


### Bug Fixes

* **git-plugin,taskwarrior-plugin:** auto-merge reporting, PR issue-link opt-out, reconcile --all refs, skill portability check ([#3412](https://github.com/laurigates/claude-plugins/issues/3412)) ([d4ae41b](https://github.com/laurigates/claude-plugins/commit/d4ae41b4160b1f6f946e2d969de7c198004d6e3b)), closes [#3401](https://github.com/laurigates/claude-plugins/issues/3401) [#3404](https://github.com/laurigates/claude-plugins/issues/3404) [#3387](https://github.com/laurigates/claude-plugins/issues/3387) [#3308](https://github.com/laurigates/claude-plugins/issues/3308)

## [1.16.0](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.15.1...taskwarrior-plugin-v1.16.0) (2026-11-03)


### Features

* **taskwarrior-plugin:** add task-triage for evidence-backed queue triage ([#3389](https://github.com/laurigates/claude-plugins/issues/3389)) ([8151415](https://github.com/laurigates/claude-plugins/commit/81514158a3f314c497d69fac07b0476c20cd6760))

## [1.15.1](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.15.0...taskwarrior-plugin-v1.15.1) (2026-11-03)


### Bug Fixes

* **taskwarrior-plugin:** report text-ref-only reconcile matches as review ([011e9dd](https://github.com/laurigates/claude-plugins/commit/011e9dd1a2174cb0d10d8ac654bc78c05c42c989)), closes [#3126](https://github.com/laurigates/claude-plugins/issues/3126)

## [1.15.0](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.14.9...taskwarrior-plugin-v1.15.0) (2026-10-18)


### Features

* **taskwarrior-plugin:** fold the project-slug prefix-match trap into task-add ([d26be4b](https://github.com/laurigates/claude-plugins/commit/d26be4bca6990b8b148d43ffe548d0adae8babf2)), closes [#353](https://github.com/laurigates/claude-plugins/issues/353)


### Bug Fixes

* **evaluate-plugin:** keep the regression ledger out of eval subagent context ([#2750](https://github.com/laurigates/claude-plugins/issues/2750)) ([ac8a545](https://github.com/laurigates/claude-plugins/commit/ac8a545978f64dd943e889489b9aa8046a5274ac))
* **hooks-plugin,blueprint-plugin,configure-plugin,evaluate-plugin,git-plugin,health-plugin,taskwarrior-plugin:** find drift-protocol.sh in the versioned plugin cache ([#2997](https://github.com/laurigates/claude-plugins/issues/2997)) ([45f8cf5](https://github.com/laurigates/claude-plugins/commit/45f8cf5534c8e00e5baadabb5c5f6fa5ec714206))
* **hooks-plugin:** hook timeouts are seconds, not milliseconds ([#3088](https://github.com/laurigates/claude-plugins/issues/3088)) ([64d7fab](https://github.com/laurigates/claude-plugins/commit/64d7fab1ee5205e3f3fb0bedcd234b60e06527ae))
* **plugins:** quote CLAUDE_PLUGIN_ROOT in hook commands; apply 2.1.279-2.1.283 changelog review ([#2854](https://github.com/laurigates/claude-plugins/issues/2854)) ([3e15bf9](https://github.com/laurigates/claude-plugins/commit/3e15bf961986c0f475785fbac9b777d4f6ec4995))
* **scripts:** sweep printf|echo "$var" | grep -q from every pipefail suite and widen lint Check 6 ([#2996](https://github.com/laurigates/claude-plugins/issues/2996)) ([32f124d](https://github.com/laurigates/claude-plugins/commit/32f124d41f428967305ef6beb564fd8ebc1f3279))
* **skills:** correct sixteen content defects from the split sweep ([#2940](https://github.com/laurigates/claude-plugins/issues/2940)) ([9008c65](https://github.com/laurigates/claude-plugins/commit/9008c6586c27af680b6ee2afe2e238adbe1b2b00))
* **taskwarrior-plugin:** match the task-add duplicate check on the exact project ([#2986](https://github.com/laurigates/claude-plugins/issues/2986)) ([0535079](https://github.com/laurigates/claude-plugins/commit/05350795de44ca8df68742171e2a091bcb4f4155))
* **taskwarrior-plugin:** prune repo copies from the citation-drift walk ([#2407](https://github.com/laurigates/claude-plugins/issues/2407)) ([616776d](https://github.com/laurigates/claude-plugins/commit/616776da9ec577efde1928c69127cf1dbf60155e))


### Code Refactoring

* **skills:** move reference material out of oversized SKILL.md bodies ([#2922](https://github.com/laurigates/claude-plugins/issues/2922)) ([79fd4ae](https://github.com/laurigates/claude-plugins/commit/79fd4ae75f7c9260a71e92b6ecf16e0a735eed6f))


### Documentation

* **rules:** lean agent-coworker-detection.md to its always-on invariants ([#2882](https://github.com/laurigates/claude-plugins/issues/2882)) ([3f29b53](https://github.com/laurigates/claude-plugins/commit/3f29b538ed5eee32bfef6ea22bb0f685aeffda1f)), closes [#2140](https://github.com/laurigates/claude-plugins/issues/2140)

## [1.14.9](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.14.8...taskwarrior-plugin-v1.14.9) (2026-10-18)


### Bug Fixes

* **hooks-plugin:** hook timeouts are seconds, not milliseconds ([#3088](https://github.com/laurigates/claude-plugins/issues/3088)) ([64d7fab](https://github.com/laurigates/claude-plugins/commit/64d7fab1ee5205e3f3fb0bedcd234b60e06527ae))

## [1.14.8](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.14.7...taskwarrior-plugin-v1.14.8) (2026-10-10)


### Bug Fixes

* **taskwarrior-plugin:** match the task-add duplicate check on the exact project ([#2986](https://github.com/laurigates/claude-plugins/issues/2986)) ([0535079](https://github.com/laurigates/claude-plugins/commit/05350795de44ca8df68742171e2a091bcb4f4155))

## [1.14.7](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.14.6...taskwarrior-plugin-v1.14.7) (2026-10-10)


### Bug Fixes

* **scripts:** sweep printf|echo "$var" | grep -q from every pipefail suite and widen lint Check 6 ([#2996](https://github.com/laurigates/claude-plugins/issues/2996)) ([32f124d](https://github.com/laurigates/claude-plugins/commit/32f124d41f428967305ef6beb564fd8ebc1f3279))

## [1.14.6](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.14.5...taskwarrior-plugin-v1.14.6) (2026-10-09)


### Bug Fixes

* **hooks-plugin,blueprint-plugin,configure-plugin,evaluate-plugin,git-plugin,health-plugin,taskwarrior-plugin:** find drift-protocol.sh in the versioned plugin cache ([#2997](https://github.com/laurigates/claude-plugins/issues/2997)) ([45f8cf5](https://github.com/laurigates/claude-plugins/commit/45f8cf5534c8e00e5baadabb5c5f6fa5ec714206))

## [1.14.5](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.14.4...taskwarrior-plugin-v1.14.5) (2026-10-07)


### Bug Fixes

* **skills:** correct sixteen content defects from the split sweep ([#2940](https://github.com/laurigates/claude-plugins/issues/2940)) ([9008c65](https://github.com/laurigates/claude-plugins/commit/9008c6586c27af680b6ee2afe2e238adbe1b2b00))

## [1.14.4](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.14.3...taskwarrior-plugin-v1.14.4) (2026-10-07)


### Code Refactoring

* **skills:** move reference material out of oversized SKILL.md bodies ([#2922](https://github.com/laurigates/claude-plugins/issues/2922)) ([79fd4ae](https://github.com/laurigates/claude-plugins/commit/79fd4ae75f7c9260a71e92b6ecf16e0a735eed6f))

## [1.14.3](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.14.2...taskwarrior-plugin-v1.14.3) (2026-10-05)


### Documentation

* **rules:** lean agent-coworker-detection.md to its always-on invariants ([#2882](https://github.com/laurigates/claude-plugins/issues/2882)) ([3f29b53](https://github.com/laurigates/claude-plugins/commit/3f29b538ed5eee32bfef6ea22bb0f685aeffda1f)), closes [#2140](https://github.com/laurigates/claude-plugins/issues/2140)

## [1.14.2](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.14.1...taskwarrior-plugin-v1.14.2) (2026-09-28)


### Bug Fixes

* **plugins:** quote CLAUDE_PLUGIN_ROOT in hook commands; apply 2.1.279-2.1.283 changelog review ([#2854](https://github.com/laurigates/claude-plugins/issues/2854)) ([3e15bf9](https://github.com/laurigates/claude-plugins/commit/3e15bf961986c0f475785fbac9b777d4f6ec4995))

## [1.14.1](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.14.0...taskwarrior-plugin-v1.14.1) (2026-09-24)


### Bug Fixes

* **evaluate-plugin:** keep the regression ledger out of eval subagent context ([#2750](https://github.com/laurigates/claude-plugins/issues/2750)) ([ac8a545](https://github.com/laurigates/claude-plugins/commit/ac8a545978f64dd943e889489b9aa8046a5274ac))

## [1.14.0](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.13.5...taskwarrior-plugin-v1.14.0) (2026-08-20)


### Features

* **taskwarrior-plugin:** fold the project-slug prefix-match trap into task-add ([d26be4b](https://github.com/laurigates/claude-plugins/commit/d26be4bca6990b8b148d43ffe548d0adae8babf2)), closes [#353](https://github.com/laurigates/claude-plugins/issues/353)

## [1.13.5](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.13.4...taskwarrior-plugin-v1.13.5) (2026-08-15)


### Bug Fixes

* **taskwarrior-plugin:** prune repo copies from the citation-drift walk ([#2407](https://github.com/laurigates/claude-plugins/issues/2407)) ([616776d](https://github.com/laurigates/claude-plugins/commit/616776da9ec577efde1928c69127cf1dbf60155e))

## [1.13.4](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.13.3...taskwarrior-plugin-v1.13.4) (2026-08-07)


### Bug Fixes

* **ci:** build Taskwarrior 3.x on the runner so the UUID-capture gate runs ([#2294](https://github.com/laurigates/claude-plugins/issues/2294)) ([4010568](https://github.com/laurigates/claude-plugins/commit/401056898bf6af8b6b7e6ffbb21d86e8bce7ad79))

## [1.13.3](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.13.2...taskwarrior-plugin-v1.13.3) (2026-07-31)


### Documentation

* **taskwarrior-plugin:** analyze taskwarrior + Claude Code hook composition ([#2262](https://github.com/laurigates/claude-plugins/issues/2262)) ([7461513](https://github.com/laurigates/claude-plugins/commit/7461513dfcb0f07e2a67e4ed331eca544ef25322))

## [1.13.2](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.13.1...taskwarrior-plugin-v1.13.2) (2026-07-17)


### Bug Fixes

* **taskwarrior-plugin:** reject unknown reconcile.sh arguments instead of silently ignoring them ([#2075](https://github.com/laurigates/claude-plugins/issues/2075)) ([8a0876c](https://github.com/laurigates/claude-plugins/commit/8a0876c55346e34c3a0163c462d670d49ad32645))

## [1.13.1](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.13.0...taskwarrior-plugin-v1.13.1) (2026-07-16)


### Bug Fixes

* **taskwarrior-plugin:** resolve UUID once, mutate by UUID within a single task's lifecycle ([#2068](https://github.com/laurigates/claude-plugins/issues/2068)) ([96dd37f](https://github.com/laurigates/claude-plugins/commit/96dd37f2ee27172733e75355bb5f1fd69180961a))

## [1.13.0](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.12.0...taskwarrior-plugin-v1.13.0) (2026-07-05)


### Features

* **taskwarrior-plugin:** add task-bulk-ops skill ([#1981](https://github.com/laurigates/claude-plugins/issues/1981)) ([e4e44d7](https://github.com/laurigates/claude-plugins/commit/e4e44d74b53ad4837f5c3e0ea6a53fafcf8e7d0e))

## [1.12.0](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.11.0...taskwarrior-plugin-v1.12.0) (2026-07-02)


### Features

* **taskwarrior-plugin:** reconcile description-text and cross-repo refs ([#1902](https://github.com/laurigates/claude-plugins/issues/1902)) ([a9f8cc7](https://github.com/laurigates/claude-plugins/commit/a9f8cc785c494aaffa8cdbe50c6cc672917388c6))

## [1.11.0](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.10.0...taskwarrior-plugin-v1.11.0) (2026-06-28)


### Features

* **taskwarrior-plugin:** deterministic stale-claim auto-release (dead-PID +ACTIVE) ([#1855](https://github.com/laurigates/claude-plugins/issues/1855)) ([0c3b60f](https://github.com/laurigates/claude-plugins/commit/0c3b60f74ba9d25d3b19ca8125bebf83669f9993))

## [1.10.0](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.9.1...taskwarrior-plugin-v1.10.0) (2026-06-28)


### Features

* **taskwarrior-plugin:** add on-exit native hook for batch gh-sync + marker upkeep ([#1841](https://github.com/laurigates/claude-plugins/issues/1841)) ([88054de](https://github.com/laurigates/claude-plugins/commit/88054de528ef33842e1348d4716177cb3c3c7072))

## [1.9.1](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.9.0...taskwarrior-plugin-v1.9.1) (2026-06-25)


### Bug Fixes

* **taskwarrior-plugin:** task-add captures UUID via working command ([#1819](https://github.com/laurigates/claude-plugins/issues/1819)) ([3f7ca1b](https://github.com/laurigates/claude-plugins/commit/3f7ca1b1d022c42d4b27ba67624f0ee14d58ac84))

## [1.9.0](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.8.0...taskwarrior-plugin-v1.9.0) (2026-06-25)


### Features

* **taskwarrior-plugin:** on-add hook auto-links ghid from trailing #N ([#1816](https://github.com/laurigates/claude-plugins/issues/1816)) ([fb2b14c](https://github.com/laurigates/claude-plugins/commit/fb2b14c8a8d96318290baed2f2aed5c121f13c61))

## [1.8.0](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.7.0...taskwarrior-plugin-v1.8.0) (2026-06-25)


### Features

* **taskwarrior-plugin:** on-modify native hook enforces claim invariant + auto-expires stale claims ([#1814](https://github.com/laurigates/claude-plugins/issues/1814)) ([052089a](https://github.com/laurigates/claude-plugins/commit/052089af0c0ff182c417d11827b2fcedeb0bdce5))

## [1.7.0](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.6.0...taskwarrior-plugin-v1.7.0) (2026-06-24)


### Features

* **taskwarrior-plugin:** surface stale linked-task drift at session start ([#1794](https://github.com/laurigates/claude-plugins/issues/1794)) ([d51f874](https://github.com/laurigates/claude-plugins/commit/d51f8746d212795f05959e8d71d3dfe18d934407))

## [1.6.0](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.5.0...taskwarrior-plugin-v1.6.0) (2026-06-20)


### Features

* **taskwarrior-plugin:** reconcile issue/PR drift, adopt native scheduling, dedup shared logic ([#1720](https://github.com/laurigates/claude-plugins/issues/1720)) ([78fc1bf](https://github.com/laurigates/claude-plugins/commit/78fc1bf378a7aeb52e58074f6199e1eef02dce21))

## [1.5.0](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.4.0...taskwarrior-plugin-v1.5.0) (2026-06-02)


### Features

* **taskwarrior-plugin:** emit stable UUID from task-add to prevent numeric-ID-shift footgun ([#1478](https://github.com/laurigates/claude-plugins/issues/1478)) ([4e40758](https://github.com/laurigates/claude-plugins/commit/4e40758d7f1deaa72c6d29f294ee5bfe74db0297))

## [1.4.0](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.3.2...taskwarrior-plugin-v1.4.0) (2026-05-24)


### Features

* **hooks-plugin:** add SessionStart drift-nudge architecture ([#1401](https://github.com/laurigates/claude-plugins/issues/1401)) ([47815e2](https://github.com/laurigates/claude-plugins/commit/47815e2035923e9c714142597cd6ed4ad43e9f7e))

## [1.3.2](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.3.1...taskwarrior-plugin-v1.3.2) (2026-05-22)


### Documentation

* **taskwarrior-plugin:** document bulk-close patterns in task-done ([#1370](https://github.com/laurigates/claude-plugins/issues/1370)) ([39321ac](https://github.com/laurigates/claude-plugins/commit/39321ac6d2fefcf21e28ba777ae6de0ca62faecb))

## [1.3.1](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.3.0...taskwarrior-plugin-v1.3.1) (2026-05-14)


### Code Refactoring

* **taskwarrior-plugin:** further tighten descriptions under 180 chars ([629fad9](https://github.com/laurigates/claude-plugins/commit/629fad936158464f7435c603ecdf4a0312e3784a))
* **taskwarrior-plugin:** tighten skill descriptions (continuation) ([d7ae5ad](https://github.com/laurigates/claude-plugins/commit/d7ae5ad40dce72db789e058834a1ba25cceb8a10))
* **taskwarrior-plugin:** tighten skill descriptions for listing budget ([f574fe0](https://github.com/laurigates/claude-plugins/commit/f574fe0495428f4ca8b47bdf099304249e6612b6))

## [1.3.0](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.2.5...taskwarrior-plugin-v1.3.0) (2026-05-10)


### Features

* **taskwarrior-plugin:** add agent identity claims via task-claim/task-release ([#1296](https://github.com/laurigates/claude-plugins/issues/1296)) ([e1d0df2](https://github.com/laurigates/claude-plugins/commit/e1d0df2adeac0d2704884fc9c7ebc1968b8c85fb))

## [1.2.5](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.2.4...taskwarrior-plugin-v1.2.5) (2026-05-09)


### Documentation

* **taskwarrior-plugin:** add task-tracking lifecycle doc (resolves [#1293](https://github.com/laurigates/claude-plugins/issues/1293) conflicts) ([#1294](https://github.com/laurigates/claude-plugins/issues/1294)) ([53feabc](https://github.com/laurigates/claude-plugins/commit/53feabcf605aea12544c248fa3e09ca0f94b9e2a))

## [1.2.4](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.2.3...taskwarrior-plugin-v1.2.4) (2026-05-09)


### Documentation

* trim oversized SKILL.md descriptions across 41 plugins ([#1265](https://github.com/laurigates/claude-plugins/issues/1265)) ([e13d9f4](https://github.com/laurigates/claude-plugins/commit/e13d9f46a010559082c6d5eb61b0cb891843bf97))

## [1.2.3](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.2.2...taskwarrior-plugin-v1.2.3) (2026-05-06)


### Bug Fixes

* **taskwarrior-plugin:** document hyphen tag-parser quirk and switch to underscores ([#1248](https://github.com/laurigates/claude-plugins/issues/1248)) ([5b3ba02](https://github.com/laurigates/claude-plugins/commit/5b3ba024caf0e2baa1ea9331adc81598427f47e9))

## [1.2.2](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.2.1...taskwarrior-plugin-v1.2.2) (2026-04-29)


### Bug Fixes

* **taskwarrior-plugin:** use task --version and git remote in Context probes ([#1210](https://github.com/laurigates/claude-plugins/issues/1210)) ([294bd08](https://github.com/laurigates/claude-plugins/commit/294bd08a59dda24c1a0d0afe13731b157b0d7e8a))

## [1.2.1](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.2.0...taskwarrior-plugin-v1.2.1) (2026-04-25)


### Documentation

* **taskwarrior-plugin:** standardise When to Use tables ([#1175](https://github.com/laurigates/claude-plugins/issues/1175)) ([835035f](https://github.com/laurigates/claude-plugins/commit/835035fe38d7fff9c6da04fa6702c1790c2a0fc8)), closes [#1156](https://github.com/laurigates/claude-plugins/issues/1156)

## [1.2.0](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.1.0...taskwarrior-plugin-v1.2.0) (2026-04-25)


### Features

* **taskwarrior-plugin:** scope queries to current project by default ([#1149](https://github.com/laurigates/claude-plugins/issues/1149)) ([bbf2ab9](https://github.com/laurigates/claude-plugins/commit/bbf2ab9eb82761501daefc84d0a14eb6264f8583))

## [1.1.0](https://github.com/laurigates/claude-plugins/compare/taskwarrior-plugin-v1.0.0...taskwarrior-plugin-v1.1.0) (2026-04-24)


### Features

* **taskwarrior-plugin:** add coordination layer for multi-agent work ([#1134](https://github.com/laurigates/claude-plugins/issues/1134)) ([ab5e111](https://github.com/laurigates/claude-plugins/commit/ab5e1116272068e7d36692c815e411e84f48bf83))
