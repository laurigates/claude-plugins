# Changelog

## [2.12.3](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.12.2...container-plugin-v2.12.3) (2026-12-23)


### Bug Fixes

* **hooks-plugin:** stop blocking chained git add and commit ([c97b817](https://github.com/laurigates/claude-plugins/commit/c97b817ea73469c8531297550cfaa93a69b43f6c)), closes [#4072](https://github.com/laurigates/claude-plugins/issues/4072)

## [2.12.2](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.12.1...container-plugin-v2.12.2) (2026-12-23)


### Bug Fixes

* **container-plugin:** correct the plugin content against current docs ([b5ee9b5](https://github.com/laurigates/claude-plugins/commit/b5ee9b5082c02d80921977bf2281aceb8e5fc961))

## [2.12.1](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.12.0...container-plugin-v2.12.1) (2026-12-22)


### Bug Fixes

* **container-plugin:** correct the uv, Alpine and distroless container advice ([a86d50a](https://github.com/laurigates/claude-plugins/commit/a86d50ae5efb0b66ab495e45097344adccfc424c)), closes [#2738](https://github.com/laurigates/claude-plugins/issues/2738)
* **container-plugin:** fix the Skaffold security test template and verify stage ([cd236df](https://github.com/laurigates/claude-plugins/commit/cd236df04c8e2eb193fbe326da4e0e34e71d320c)), closes [#2738](https://github.com/laurigates/claude-plugins/issues/2738)

## [2.12.0](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.11.5...container-plugin-v2.12.0) (2026-11-26)


### Features

* **container-plugin:** route CVE/Trivy base-image fixes to container-development ([#3843](https://github.com/laurigates/claude-plugins/issues/3843)) ([e7a4947](https://github.com/laurigates/claude-plugins/commit/e7a4947cdf9654716e0802ed91c8234af83a7edf)), closes [#3824](https://github.com/laurigates/claude-plugins/issues/3824)

## [2.11.5](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.11.4...container-plugin-v2.11.5) (2026-11-16)


### Bug Fixes

* **repo:** narrow the bare Bash grant in 221 skills and lint full-shell grants ([#3670](https://github.com/laurigates/claude-plugins/issues/3670)) ([bc95ec9](https://github.com/laurigates/claude-plugins/commit/bc95ec96842b386f5c0ce2ff3e105fd5189c97b1))

## [2.11.4](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.11.3...container-plugin-v2.11.4) (2026-11-06)


### Bug Fixes

* **skills:** unescape quotes in the remaining context find commands ([#3410](https://github.com/laurigates/claude-plugins/issues/3410)) ([ee44ac9](https://github.com/laurigates/claude-plugins/commit/ee44ac94e07a0ca87312918438df708b944f8378)), closes [#3207](https://github.com/laurigates/claude-plugins/issues/3207)

## [2.11.3](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.11.2...container-plugin-v2.11.3) (2026-11-04)


### Code Refactoring

* **container-plugin:** move go-containers detail to REFERENCE.md ([0786ec6](https://github.com/laurigates/claude-plugins/commit/0786ec69029cf4fafdbd1cbffb0031250573225b))
* **container-plugin:** move skaffold-filesync detail to REFERENCE.md ([9474957](https://github.com/laurigates/claude-plugins/commit/9474957d3f885459e7ed54e274e9509241c96c20))

## [2.11.2](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.11.1...container-plugin-v2.11.2) (2026-10-23)


### Documentation

* **container-plugin:** add host-side generated assets pattern to skaffold-filesync ([#3141](https://github.com/laurigates/claude-plugins/issues/3141)) ([b0b08d4](https://github.com/laurigates/claude-plugins/commit/b0b08d4a6bb075883dc48a04b608aa1f56968f7e)), closes [#3136](https://github.com/laurigates/claude-plugins/issues/3136)

## [2.11.1](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.11.0...container-plugin-v2.11.1) (2026-10-22)


### Bug Fixes

* **agents:** deliver the report before maxTurns cuts an agent off ([#3158](https://github.com/laurigates/claude-plugins/issues/3158)) ([8dfa0a7](https://github.com/laurigates/claude-plugins/commit/8dfa0a7528bc08825bd4367984e884259cac49d6)), closes [#3152](https://github.com/laurigates/claude-plugins/issues/3152)

## [2.11.0](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.10.2...container-plugin-v2.11.0) (2026-10-10)


### Features

* **configure-plugin:** adopt release-please-action v5, scope the Renovate runner requirement, and emit default_stages ([#2985](https://github.com/laurigates/claude-plugins/issues/2985)) ([82ce48a](https://github.com/laurigates/claude-plugins/commit/82ce48a69f940ef4d252e096b05c89e4fe38f73f))

## [2.10.2](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.10.1...container-plugin-v2.10.2) (2026-10-07)


### Bug Fixes

* **skills:** correct sixteen content defects from the split sweep ([#2940](https://github.com/laurigates/claude-plugins/issues/2940)) ([9008c65](https://github.com/laurigates/claude-plugins/commit/9008c6586c27af680b6ee2afe2e238adbe1b2b00))

## [2.10.1](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.10.0...container-plugin-v2.10.1) (2026-10-07)


### Code Refactoring

* **skills:** move reference material out of oversized SKILL.md bodies ([#2924](https://github.com/laurigates/claude-plugins/issues/2924)) ([0dc3595](https://github.com/laurigates/claude-plugins/commit/0dc3595ca678565d8944a02d380d6da78caed9ff))

## [2.10.0](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.9.4...container-plugin-v2.10.0) (2026-09-24)


### Features

* **documentation-plugin:** add public-export-sanitization; fold generic lessons into seven skills ([#2810](https://github.com/laurigates/claude-plugins/issues/2810)) ([b82ba11](https://github.com/laurigates/claude-plugins/commit/b82ba11afcb46a9055e6d83ca9a0d3da110d2068))

## [2.9.4](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.9.3...container-plugin-v2.9.4) (2026-09-03)


### Bug Fixes

* **ci:** restore four scheduled-audit signals that were reporting nothing, or nonsense ([#2576](https://github.com/laurigates/claude-plugins/issues/2576)) ([de4337c](https://github.com/laurigates/claude-plugins/commit/de4337c7776ba7531cbe923fe016df78ef9b7e8c))

## [2.9.3](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.9.2...container-plugin-v2.9.3) (2026-09-02)


### Documentation

* **container-plugin:** pin both stages to one interpreter in python-containers ([#2571](https://github.com/laurigates/claude-plugins/issues/2571)) ([aa11105](https://github.com/laurigates/claude-plugins/commit/aa11105145c7ccfd4ea6a7698f40cecfddec5493))

## [2.9.2](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.9.1...container-plugin-v2.9.2) (2026-09-02)


### Bug Fixes

* **plugins:** adapt rules, skills, agents, and guards for Claude Fable 5.1 ([#2561](https://github.com/laurigates/claude-plugins/issues/2561)) ([b9e1101](https://github.com/laurigates/claude-plugins/commit/b9e11016b20c42b0ff95c5fef57e98584a4e7c07))

## [2.9.1](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.9.0...container-plugin-v2.9.1) (2026-06-18)


### Bug Fixes

* **hooks-plugin:** stop bash-antipatterns blocking git chains quoted in gh bodies ([#1693](https://github.com/laurigates/claude-plugins/issues/1693)) ([96ed6b0](https://github.com/laurigates/claude-plugins/commit/96ed6b0d440e63cda0be47b8ca8e0880b3381590))


### Code Refactoring

* enforce always-Opus for all plugin agents ([#1691](https://github.com/laurigates/claude-plugins/issues/1691)) ([529397d](https://github.com/laurigates/claude-plugins/commit/529397da8aa6207b86ed96c083b55a1cdfacc641))

## [2.9.0](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.8.6...container-plugin-v2.9.0) (2026-06-18)


### Features

* **scripts:** context-command execution harness + sweep 122 fragile Context commands ([#1690](https://github.com/laurigates/claude-plugins/issues/1690)) ([609342f](https://github.com/laurigates/claude-plugins/commit/609342f2c5b6b5f2ee555f83dbac1f5f3dd1f93d))

## [2.8.6](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.8.5...container-plugin-v2.8.6) (2026-06-13)


### Bug Fixes

* **skills:** rename 45 skill.md files to canonical SKILL.md ([#1608](https://github.com/laurigates/claude-plugins/issues/1608)) ([786b701](https://github.com/laurigates/claude-plugins/commit/786b701ee78134e31251f8c69dc58c34e4ccbb14))

## [2.8.5](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.8.4...container-plugin-v2.8.5) (2026-05-14)


### Code Refactoring

* **container-plugin:** tighten skill descriptions for listing budget ([567c435](https://github.com/laurigates/claude-plugins/commit/567c4352666f0d544ec0cbf7a98e78287b99fafd))

## [2.8.4](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.8.3...container-plugin-v2.8.4) (2026-05-09)


### Documentation

* trim oversized SKILL.md descriptions across 41 plugins ([#1265](https://github.com/laurigates/claude-plugins/issues/1265)) ([e13d9f4](https://github.com/laurigates/claude-plugins/commit/e13d9f46a010559082c6d5eb61b0cb891843bf97))

## [2.8.3](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.8.2...container-plugin-v2.8.3) (2026-05-07)


### Bug Fixes

* **agents:** bake tool-selection rules into agent definitions ([#1262](https://github.com/laurigates/claude-plugins/issues/1262)) ([a9b128a](https://github.com/laurigates/claude-plugins/commit/a9b128af9238f2c20cc3c4efb92ec86c06a39752))

## [2.8.2](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.8.1...container-plugin-v2.8.2) (2026-05-06)


### Bug Fixes

* **plugins:** quote args/argument-hint values to fix skill autocomplete ([#1254](https://github.com/laurigates/claude-plugins/issues/1254)) ([1874cff](https://github.com/laurigates/claude-plugins/commit/1874cfff8b724819bea6d9604b654cadf10b8038))

## [2.8.1](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.8.0...container-plugin-v2.8.1) (2026-04-25)


### Documentation

* **container-plugin:** standardise When to Use tables ([#1167](https://github.com/laurigates/claude-plugins/issues/1167)) ([9541a07](https://github.com/laurigates/claude-plugins/commit/9541a0767d0c7a35830671cd50d4d2ecf2e186c3)), closes [#1156](https://github.com/laurigates/claude-plugins/issues/1156)

## [2.8.0](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.7.1...container-plugin-v2.8.0) (2026-04-19)


### Features

* make skills discoverable by Claude's auto-invocation ([#1090](https://github.com/laurigates/claude-plugins/issues/1090)) ([cded1da](https://github.com/laurigates/claude-plugins/commit/cded1da1ebaf350cba1285b58ecadbbaa0eb01f6))

## [2.7.1](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.7.0...container-plugin-v2.7.1) (2026-04-08)


### Bug Fixes

* **blueprint-plugin:** remove model field from skills and fix invocation syntax ([#1007](https://github.com/laurigates/claude-plugins/issues/1007)) ([42e1e5b](https://github.com/laurigates/claude-plugins/commit/42e1e5b6c73d43e5de4b27cdee16e316de44d4c0))

## [2.7.0](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.6.0...container-plugin-v2.7.0) (2026-03-09)


### Features

* **rules:** update rules for Claude Code 2.1.63-2.1.71 changes ([#917](https://github.com/laurigates/claude-plugins/issues/917)) ([20341e8](https://github.com/laurigates/claude-plugins/commit/20341e871fe7e91eb79d51aa02ad7bc9003a93e1))

## [2.6.0](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.5.3...container-plugin-v2.6.0) (2026-02-27)


### Features

* add metadata fields to skill definitions across all plugins ([#828](https://github.com/laurigates/claude-plugins/issues/828)) ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))
* add skill invocation control via user-invocable and disable-model-invocation frontmatter ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))

## [2.5.3](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.5.2...container-plugin-v2.5.3) (2026-02-25)


### Bug Fixes

* **skills:** add missing args field to 57 skills with argument-hint ([#812](https://github.com/laurigates/claude-plugins/issues/812)) ([f670423](https://github.com/laurigates/claude-plugins/commit/f670423777d3d0e4edf52a1594ad82efaa13793e)), closes [#805](https://github.com/laurigates/claude-plugins/issues/805)

## [2.5.2](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.5.1...container-plugin-v2.5.2) (2026-02-25)


### Bug Fixes

* replace git remote get-url with git remote -v for verbose output ([#804](https://github.com/laurigates/claude-plugins/issues/804)) ([e39407a](https://github.com/laurigates/claude-plugins/commit/e39407a366d2d0ba431df0f456074b847073eea8))
* **skills:** replace git remote get-url origin with git remote -v in context commands ([e39407a](https://github.com/laurigates/claude-plugins/commit/e39407a366d2d0ba431df0f456074b847073eea8))

## [2.5.1](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.5.0...container-plugin-v2.5.1) (2026-02-23)


### Bug Fixes

* remove 2&gt;/dev/null from context commands across all plugins ([#792](https://github.com/laurigates/claude-plugins/issues/792)) ([c72e67e](https://github.com/laurigates/claude-plugins/commit/c72e67ee37e809449f0e6282c48fac01363a59fd))

## [2.5.0](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.4.0...container-plugin-v2.5.0) (2026-02-18)


### Features

* introduce three-tier model palette (opus/sonnet/haiku) ([#709](https://github.com/laurigates/claude-plugins/issues/709)) ([2c1e9cc](https://github.com/laurigates/claude-plugins/commit/2c1e9ccff5d48c2b426beac5b3b38cd4576c79a0))

## [2.4.0](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.3.5...container-plugin-v2.4.0) (2026-02-16)


### Features

* **configure-plugin:** replace detect-secrets with gitleaks for secret scanning ([#668](https://github.com/laurigates/claude-plugins/issues/668)) ([3fc5bbc](https://github.com/laurigates/claude-plugins/commit/3fc5bbc2f8500f30160cc5dfeb5e3d1253ed0a54))

## [2.3.5](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.3.4...container-plugin-v2.3.5) (2026-02-15)


### Bug Fixes

* replace broken context command patterns in skill files ([#644](https://github.com/laurigates/claude-plugins/issues/644)) ([440ba34](https://github.com/laurigates/claude-plugins/commit/440ba347bcc73a0512f74975cfd6b4af9fe8566e))

## [2.3.4](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.3.3...container-plugin-v2.3.4) (2026-02-14)


### Code Refactoring

* extract detailed content to REFERENCE.md files ([#605](https://github.com/laurigates/claude-plugins/issues/605)) ([7efbd83](https://github.com/laurigates/claude-plugins/commit/7efbd83b9a2b1ef67be702206396ba6d8102684d))

## [2.3.3](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.3.2...container-plugin-v2.3.3) (2026-02-12)


### Bug Fixes

* standardize skill name fields to kebab-case across all plugins ([72c0f83](https://github.com/laurigates/claude-plugins/commit/72c0f837a1b07004850c5906a30d619a79098f69))

## [2.3.2](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.3.1...container-plugin-v2.3.2) (2026-02-06)


### Bug Fixes

* **frontmatter:** resolve 83 validation errors across 75 files ([#434](https://github.com/laurigates/claude-plugins/issues/434)) ([5beb75e](https://github.com/laurigates/claude-plugins/commit/5beb75ed4b2cb0431d060bd7102903495c03c6c5))

## [2.3.1](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.3.0...container-plugin-v2.3.1) (2026-02-02)


### Bug Fixes

* **agent-patterns-plugin:** block git writes for parallel agents to prevent conflicts ([#299](https://github.com/laurigates/claude-plugins/issues/299)) ([a2c2ce0](https://github.com/laurigates/claude-plugins/commit/a2c2ce07d67ead9b30470b398777be355672281b))

## [2.3.0](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.2.0...container-plugin-v2.3.0) (2026-01-23)


### Features

* add model specification to all skills and commands ([#131](https://github.com/laurigates/claude-plugins/issues/131)) ([81f2961](https://github.com/laurigates/claude-plugins/commit/81f296155b50864b8b1687b9eb18a9c2cbb08791))

## [2.2.0](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.1.0...container-plugin-v2.2.0) (2026-01-21)


### Features

* **container-plugin:** add skaffold-filesync skill ([#121](https://github.com/laurigates/claude-plugins/issues/121)) ([1113703](https://github.com/laurigates/claude-plugins/commit/111370326a19e8c82fe7d45fdc7d406027e281e6))

## [2.1.0](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.0.1...container-plugin-v2.1.0) (2026-01-19)


### Features

* **container:** add OCI container labels support for GHCR integration ([#104](https://github.com/laurigates/claude-plugins/issues/104)) ([6fb88b2](https://github.com/laurigates/claude-plugins/commit/6fb88b278571ac76a11a40ae55d648b6f4320c1a))

## [2.0.1](https://github.com/laurigates/claude-plugins/compare/container-plugin-v2.0.0...container-plugin-v2.0.1) (2026-01-09)


### Bug Fixes

* sync plugin.json versions to match release-please manifest ([1ac44e1](https://github.com/laurigates/claude-plugins/commit/1ac44e1240eed27eb3f829edaaac9bc863634d89))

## [2.0.0](https://github.com/laurigates/claude-plugins/compare/container-plugin-v1.0.0...container-plugin-v2.0.0) (2025-12-28)


### ⚠ BREAKING CHANGES

* **agent-patterns-plugin:** Rename @HANDOFF to @AGENT-HANDOFF-MARKER

### Features

* **container-plugin:** add skaffold-testing skill for image validation ([29a25cb](https://github.com/laurigates/claude-plugins/commit/29a25cbb0be50d95b4dd47f1ff6ddd6cb0799cf1))


### Code Refactoring

* **agent-patterns-plugin:** reorganize handoff markers system ([a0b06f8](https://github.com/laurigates/claude-plugins/commit/a0b06f85e3b3cb7a6ca7926d7940499a7460ef57))
