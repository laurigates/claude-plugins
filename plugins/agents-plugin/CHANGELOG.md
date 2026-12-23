# Changelog

## [1.16.5](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.16.4...agents-plugin-v1.16.5) (2026-12-23)


### Bug Fixes

* **hooks-plugin:** stop blocking chained git add and commit ([c97b817](https://github.com/laurigates/claude-plugins/commit/c97b817ea73469c8531297550cfaa93a69b43f6c)), closes [#4072](https://github.com/laurigates/claude-plugins/issues/4072)

## [1.16.4](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.16.3...agents-plugin-v1.16.4) (2026-12-23)


### Bug Fixes

* **agents-plugin:** correct the plugin content against current docs ([a117993](https://github.com/laurigates/claude-plugins/commit/a117993875f09af31c53bdda9fd340ec1b54ad04))

## [1.16.3](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.16.2...agents-plugin-v1.16.3) (2026-10-29)


### Bug Fixes

* **agents-plugin:** pin the ci agent's Rust toolchain instead of floating stable ([#3206](https://github.com/laurigates/claude-plugins/issues/3206)) ([0b78c5b](https://github.com/laurigates/claude-plugins/commit/0b78c5b0c1ab10e04ee5e0e223736545c288415c))

## [1.16.2](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.16.1...agents-plugin-v1.16.2) (2026-10-22)


### Bug Fixes

* **agents:** deliver the report before maxTurns cuts an agent off ([#3158](https://github.com/laurigates/claude-plugins/issues/3158)) ([8dfa0a7](https://github.com/laurigates/claude-plugins/commit/8dfa0a7528bc08825bd4367984e884259cac49d6)), closes [#3152](https://github.com/laurigates/claude-plugins/issues/3152)

## [1.16.1](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.16.0...agents-plugin-v1.16.1) (2026-10-18)


### Bug Fixes

* **agents-plugin:** audit agents against model tiers, not always-Opus ([#3119](https://github.com/laurigates/claude-plugins/issues/3119)) ([afa58a3](https://github.com/laurigates/claude-plugins/commit/afa58a35aef44c0d35bc0b5a142220801824a14b)), closes [#3116](https://github.com/laurigates/claude-plugins/issues/3116)

## [1.16.0](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.15.0...agents-plugin-v1.16.0) (2026-10-18)


### Features

* **agent-patterns-plugin:** task-shape model tiers for subagents and workflows ([#3117](https://github.com/laurigates/claude-plugins/issues/3117)) ([60564e3](https://github.com/laurigates/claude-plugins/commit/60564e38b0c6ca302d29dfe89abf549d32ae79fe))

## [1.15.0](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.14.4...agents-plugin-v1.15.0) (2026-10-13)


### Features

* **agents-plugin:** lean subagents — document the 124k base and ship a context-free Haiku reader ([#3047](https://github.com/laurigates/claude-plugins/issues/3047)) ([4765455](https://github.com/laurigates/claude-plugins/commit/476545525706e41afa9bc2d57fc79fcc87a62ea8))

## [1.14.4](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.14.3...agents-plugin-v1.14.4) (2026-10-10)


### Bug Fixes

* **agents-plugin:** drop the inert context: fork key, use tools: in agent examples, and make the pi model pin explicit ([#2969](https://github.com/laurigates/claude-plugins/issues/2969)) ([4b120a7](https://github.com/laurigates/claude-plugins/commit/4b120a76e3eb9d8d5859b8fcf44aec9a25f9d710))

## [1.14.3](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.14.2...agents-plugin-v1.14.3) (2026-09-24)


### Bug Fixes

* **project-plugin:** catch bare tool removals and retire TaskOutput ([#2752](https://github.com/laurigates/claude-plugins/issues/2752)) ([2e07766](https://github.com/laurigates/claude-plugins/commit/2e07766617d92e8955e9939014e949836b6356ba))

## [1.14.2](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.14.1...agents-plugin-v1.14.2) (2026-09-03)


### Bug Fixes

* **ci:** restore four scheduled-audit signals that were reporting nothing, or nonsense ([#2576](https://github.com/laurigates/claude-plugins/issues/2576)) ([de4337c](https://github.com/laurigates/claude-plugins/commit/de4337c7776ba7531cbe923fe016df78ef9b7e8c))

## [1.14.1](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.14.0...agents-plugin-v1.14.1) (2026-09-02)


### Bug Fixes

* **plugins:** adapt rules, skills, agents, and guards for Claude Fable 5.1 ([#2561](https://github.com/laurigates/claude-plugins/issues/2561)) ([b9e1101](https://github.com/laurigates/claude-plugins/commit/b9e11016b20c42b0ff95c5fef57e98584a4e7c07))

## [1.14.0](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.13.2...agents-plugin-v1.14.0) (2026-07-05)


### Features

* **repo:** roll out context: fork to single-subagent skills ([#1971](https://github.com/laurigates/claude-plugins/issues/1971)) ([2dfa3a2](https://github.com/laurigates/claude-plugins/commit/2dfa3a239656c688ad55e9b12bd2857bfad63a9b))

## [1.13.2](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.13.1...agents-plugin-v1.13.2) (2026-06-28)


### Bug Fixes

* **agents-plugin:** add completion manifest + batch cap to refactor agent ([#1853](https://github.com/laurigates/claude-plugins/issues/1853)) ([9b690bd](https://github.com/laurigates/claude-plugins/commit/9b690bd0430530eefe7d1224c2f2c1ae853a620e))

## [1.13.1](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.13.0...agents-plugin-v1.13.1) (2026-06-18)


### Bug Fixes

* **hooks-plugin:** stop bash-antipatterns blocking git chains quoted in gh bodies ([#1693](https://github.com/laurigates/claude-plugins/issues/1693)) ([96ed6b0](https://github.com/laurigates/claude-plugins/commit/96ed6b0d440e63cda0be47b8ca8e0880b3381590))


### Code Refactoring

* enforce always-Opus for all plugin agents ([#1691](https://github.com/laurigates/claude-plugins/issues/1691)) ([529397d](https://github.com/laurigates/claude-plugins/commit/529397da8aa6207b86ed96c083b55a1cdfacc641))

## [1.13.0](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.12.1...agents-plugin-v1.13.0) (2026-06-18)


### Features

* **scripts:** context-command execution harness + sweep 122 fragile Context commands ([#1690](https://github.com/laurigates/claude-plugins/issues/1690)) ([609342f](https://github.com/laurigates/claude-plugins/commit/609342f2c5b6b5f2ee555f83dbac1f5f3dd1f93d))

## [1.12.1](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.12.0...agents-plugin-v1.12.1) (2026-06-18)


### Code Refactoring

* **agents-plugin:** reposition ci agent to full-scaffold scope + reconcile model rules ([#1685](https://github.com/laurigates/claude-plugins/issues/1685)) ([b72679c](https://github.com/laurigates/claude-plugins/commit/b72679ce74c030ffe29455e5ec5003bb00c27827))

## [1.12.0](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.11.1...agents-plugin-v1.12.0) (2026-05-27)


### Features

* **agents-plugin:** add checkpoint discipline to refactor/debug/docs ([#1418](https://github.com/laurigates/claude-plugins/issues/1418)) ([b2cc305](https://github.com/laurigates/claude-plugins/commit/b2cc305cdaf20be583fe64d8c87f3e7635b8265c))

## [1.11.1](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.11.0...agents-plugin-v1.11.1) (2026-05-24)


### Code Refactoring

* **hooks-plugin:** merge claude-hooks-configuration into hooks-configuration ([#1384](https://github.com/laurigates/claude-plugins/issues/1384)) ([4ca1afd](https://github.com/laurigates/claude-plugins/commit/4ca1afdcd5af605b1c8e52d2a6ae55d44c83305d))

## [1.11.0](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.10.3...agents-plugin-v1.11.0) (2026-05-14)


### Features

* **agents-plugin:** broaden refactor agent bash perms and mandate audit post-pass ([#1314](https://github.com/laurigates/claude-plugins/issues/1314)) ([f4400d2](https://github.com/laurigates/claude-plugins/commit/f4400d29ef7d84870fafb99279b64497a64d167c))

## [1.10.3](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.10.2...agents-plugin-v1.10.3) (2026-05-14)


### Code Refactoring

* **agents-plugin:** further tighten description under 180 chars ([97184e3](https://github.com/laurigates/claude-plugins/commit/97184e34900c4659261fba317b72d07268c5b76c))
* **agents-plugin:** tighten skill descriptions for listing budget ([17e7e79](https://github.com/laurigates/claude-plugins/commit/17e7e792cc55f855cb058b49b0176048be90f02b))

## [1.10.2](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.10.1...agents-plugin-v1.10.2) (2026-05-09)


### Documentation

* trim oversized SKILL.md descriptions across 41 plugins ([#1265](https://github.com/laurigates/claude-plugins/issues/1265)) ([e13d9f4](https://github.com/laurigates/claude-plugins/commit/e13d9f46a010559082c6d5eb61b0cb891843bf97))

## [1.10.1](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.10.0...agents-plugin-v1.10.1) (2026-05-07)


### Bug Fixes

* **agents:** bake tool-selection rules into agent definitions ([#1262](https://github.com/laurigates/claude-plugins/issues/1262)) ([a9b128a](https://github.com/laurigates/claude-plugins/commit/a9b128af9238f2c20cc3c4efb92ec86c06a39752))

## [1.10.0](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.9.2...agents-plugin-v1.10.0) (2026-05-04)


### Features

* **rules:** re-enable model: parameter for skills at the extremes ([#1232](https://github.com/laurigates/claude-plugins/issues/1232)) ([5abba3a](https://github.com/laurigates/claude-plugins/commit/5abba3aa13a9b7574e6a7aadd1a9dd7ca4dea812))

## [1.9.2](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.9.1...agents-plugin-v1.9.2) (2026-04-25)


### Documentation

* **agents-plugin:** standardise When to Use tables ([#1185](https://github.com/laurigates/claude-plugins/issues/1185)) ([70164ae](https://github.com/laurigates/claude-plugins/commit/70164ae09afd469a255a87b20328cadc56c8524a)), closes [#1156](https://github.com/laurigates/claude-plugins/issues/1156)

## [1.9.1](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.9.0...agents-plugin-v1.9.1) (2026-04-22)


### Bug Fixes

* **agents-plugin:** replace stale BashOutput tool reference with TaskOutput ([407e3b9](https://github.com/laurigates/claude-plugins/commit/407e3b994b74128eef281c721178a0e68c12435e))

## [1.9.0](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.8.0...agents-plugin-v1.9.0) (2026-04-19)


### Features

* make skills discoverable by Claude's auto-invocation ([#1090](https://github.com/laurigates/claude-plugins/issues/1090)) ([cded1da](https://github.com/laurigates/claude-plugins/commit/cded1da1ebaf350cba1285b58ecadbbaa0eb01f6))

## [1.8.0](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.7.3...agents-plugin-v1.8.0) (2026-04-18)


### Features

* **agent-patterns-plugin:** add preflight checklist, refactor case study, and out-of-scope protocol ([#1082](https://github.com/laurigates/claude-plugins/issues/1082)) ([88c52b2](https://github.com/laurigates/claude-plugins/commit/88c52b27c0afd294a970a30b07590e56be2d0700))

## [1.7.3](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.7.2...agents-plugin-v1.7.3) (2026-04-15)


### Documentation

* **plugins:** add flow diagrams for router and pipeline plugins ([#1034](https://github.com/laurigates/claude-plugins/issues/1034)) ([a5e0e08](https://github.com/laurigates/claude-plugins/commit/a5e0e087495f0e835c3ad7e5dcf5bf7f4e61ad02))

## [1.7.2](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.7.1...agents-plugin-v1.7.2) (2026-04-08)


### Bug Fixes

* **blueprint-plugin:** remove model field from skills and fix invocation syntax ([#1007](https://github.com/laurigates/claude-plugins/issues/1007)) ([42e1e5b](https://github.com/laurigates/claude-plugins/commit/42e1e5b6c73d43e5de4b27cdee16e316de44d4c0))

## [1.7.1](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.7.0...agents-plugin-v1.7.1) (2026-03-25)


### Bug Fixes

* remove context: fork from all plugin skills to fix rate limit errors ([#981](https://github.com/laurigates/claude-plugins/issues/981)) ([56a90b1](https://github.com/laurigates/claude-plugins/commit/56a90b1464a9b1233a8bdb3d0716f1673bc70ad3))

## [1.7.0](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.6.0...agents-plugin-v1.7.0) (2026-03-15)


### Features

* structured codebase attributes with severity-based agent routing ([#946](https://github.com/laurigates/claude-plugins/issues/946)) ([87f03c3](https://github.com/laurigates/claude-plugins/commit/87f03c324c774ba3b4ab8189b0d51fd33cc5e651))

## [1.6.0](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.5.0...agents-plugin-v1.6.0) (2026-03-11)


### Features

* **agents-plugin:** add search-replace agent ([3158657](https://github.com/laurigates/claude-plugins/commit/31586572845a31dd8601e26f9855700ccf815308))
* search-replace agent for cross-platform text replacement ([#924](https://github.com/laurigates/claude-plugins/issues/924)) ([3158657](https://github.com/laurigates/claude-plugins/commit/31586572845a31dd8601e26f9855700ccf815308))

## [1.5.0](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.4.0...agents-plugin-v1.5.0) (2026-03-09)


### Features

* **rules:** update rules for Claude Code 2.1.63-2.1.71 changes ([#917](https://github.com/laurigates/claude-plugins/issues/917)) ([20341e8](https://github.com/laurigates/claude-plugins/commit/20341e871fe7e91eb79d51aa02ad7bc9003a93e1))

## [1.4.0](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.3.1...agents-plugin-v1.4.0) (2026-02-27)


### Features

* add `context: fork` guidance and apply to verbose skills ([#833](https://github.com/laurigates/claude-plugins/issues/833)) ([cced641](https://github.com/laurigates/claude-plugins/commit/cced641a953953b97f37528960782cacd75dbcab))
* **skills:** add context: fork to verbose autonomous skills ([cced641](https://github.com/laurigates/claude-plugins/commit/cced641a953953b97f37528960782cacd75dbcab))

## [1.3.1](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.3.0...agents-plugin-v1.3.1) (2026-02-23)


### Bug Fixes

* remove 2&gt;/dev/null from context commands across all plugins ([#792](https://github.com/laurigates/claude-plugins/issues/792)) ([c72e67e](https://github.com/laurigates/claude-plugins/commit/c72e67ee37e809449f0e6282c48fac01363a59fd))

## [1.3.0](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.2.0...agents-plugin-v1.3.0) (2026-02-18)


### Features

* introduce three-tier model palette (opus/sonnet/haiku) ([#709](https://github.com/laurigates/claude-plugins/issues/709)) ([2c1e9cc](https://github.com/laurigates/claude-plugins/commit/2c1e9ccff5d48c2b426beac5b3b38cd4576c79a0))

## [1.2.0](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.1.5...agents-plugin-v1.2.0) (2026-02-16)


### Features

* **configure-plugin:** replace detect-secrets with gitleaks for secret scanning ([#668](https://github.com/laurigates/claude-plugins/issues/668)) ([3fc5bbc](https://github.com/laurigates/claude-plugins/commit/3fc5bbc2f8500f30160cc5dfeb5e3d1253ed0a54))

## [1.2.0](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.1.5...agents-plugin-v1.2.0) (2026-02-16)


### Features

* **configure-plugin:** replace detect-secrets with gitleaks for secret scanning ([#668](https://github.com/laurigates/claude-plugins/issues/668)) ([3fc5bbc](https://github.com/laurigates/claude-plugins/commit/3fc5bbc2f8500f30160cc5dfeb5e3d1253ed0a54))

## [1.1.5](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.1.4...agents-plugin-v1.1.5) (2026-02-08)


### Bug Fixes

* update skill review dates to trigger release sync ([#489](https://github.com/laurigates/claude-plugins/issues/489)) ([ca20d06](https://github.com/laurigates/claude-plugins/commit/ca20d0667baaa31dfa805c7dc775a1828c515223))

## [1.1.4](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.1.3...agents-plugin-v1.1.4) (2026-02-06)


### Bug Fixes

* **frontmatter:** resolve 83 validation errors across 75 files ([#434](https://github.com/laurigates/claude-plugins/issues/434)) ([5beb75e](https://github.com/laurigates/claude-plugins/commit/5beb75ed4b2cb0431d060bd7102903495c03c6c5))

## [1.1.3](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.1.2...agents-plugin-v1.1.3) (2026-02-04)


### Documentation

* **rules, settings:** refactor to emphasize positive guidance patterns ([#360](https://github.com/laurigates/claude-plugins/issues/360)) ([a4ea8a8](https://github.com/laurigates/claude-plugins/commit/a4ea8a8990e2a40bb2331855db5fd68631c14d7e))

## [1.1.3](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.1.2...agents-plugin-v1.1.3) (2026-02-04)


### Documentation

* **rules, settings:** refactor to emphasize positive guidance patterns ([#360](https://github.com/laurigates/claude-plugins/issues/360)) ([a4ea8a8](https://github.com/laurigates/claude-plugins/commit/a4ea8a8990e2a40bb2331855db5fd68631c14d7e))

## [1.1.2](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.1.1...agents-plugin-v1.1.2) (2026-02-03)


### Bug Fixes

* remove shell operators from context commands in multiple plugins ([#326](https://github.com/laurigates/claude-plugins/issues/326)) ([b028f73](https://github.com/laurigates/claude-plugins/commit/b028f7385f66f8f063a95874840c51e553694205))

## [1.1.1](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.1.0...agents-plugin-v1.1.1) (2026-02-02)


### Bug Fixes

* **agent-patterns-plugin:** block git writes for parallel agents to prevent conflicts ([#299](https://github.com/laurigates/claude-plugins/issues/299)) ([a2c2ce0](https://github.com/laurigates/claude-plugins/commit/a2c2ce07d67ead9b30470b398777be355672281b))

## [1.1.0](https://github.com/laurigates/claude-plugins/compare/agents-plugin-v1.0.0...agents-plugin-v1.1.0) (2026-01-24)


### Features

* **agents-plugin:** add 9 specialized sub-agents for context isolation ([#204](https://github.com/laurigates/claude-plugins/issues/204)) ([5809817](https://github.com/laurigates/claude-plugins/commit/5809817cc7aec254fd45ffb07e493088347b7c9c))
