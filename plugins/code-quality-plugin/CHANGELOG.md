# Changelog

## [2.0.1](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v2.0.0...code-quality-plugin-v2.0.1) (2027-01-01)


### Documentation

* **code-quality-plugin:** record the code-lint review ([92c4e25](https://github.com/laurigates/claude-plugins/commit/92c4e251252f2b718e19b97e31850bd90380ed6a)), refs [#2853](https://github.com/laurigates/claude-plugins/issues/2853)

## [2.0.0](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.32.1...code-quality-plugin-v2.0.0) (2026-12-31)


### ⚠ BREAKING CHANGES

* **code-quality-plugin:** code-dead-code, code-review-checklist and code-test-quality are gone. Use typescript-plugin:knip-dead-code, python-plugin:vulture-dead-code or rust-plugin:cargo-machete, code-review, and testing-plugin:test-quality-analysis.

### Features

* **code-quality-plugin:** add design-diy-vs-dependency, moved from software-design-plugin ([86970fa](https://github.com/laurigates/claude-plugins/commit/86970fa141614d6562ccecc650e20ac433fbc32f))
* **code-quality-plugin:** remove three review skills ([6ce2e2b](https://github.com/laurigates/claude-plugins/commit/6ce2e2bf02d0b5161d49288154110fb1df15d3c7))

## [1.32.1](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.32.0...code-quality-plugin-v1.32.1) (2026-12-24)


### Bug Fixes

* **blueprint-plugin,code-quality-plugin:** show edit cues as advice and clear the [#3992](https://github.com/laurigates/claude-plugins/issues/3992) follow-ups ([#4221](https://github.com/laurigates/claude-plugins/issues/4221)) ([3d84cb3](https://github.com/laurigates/claude-plugins/commit/3d84cb3815ee085f4310f56cc8e8911c644967a7))

## [1.32.0](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.31.6...code-quality-plugin-v1.32.0) (2026-12-24)


### Features

* gate promote hand-offs and find consumers of a name across repos ([#4210](https://github.com/laurigates/claude-plugins/issues/4210)) ([4ce6929](https://github.com/laurigates/claude-plugins/commit/4ce6929e3ff2818cd3879a810b354fc1a680f9a8))

## [1.31.6](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.31.5...code-quality-plugin-v1.31.6) (2026-12-24)


### Bug Fixes

* **code-quality-plugin:** use the ty flag that exists in code-lint ([c8b7c7a](https://github.com/laurigates/claude-plugins/commit/c8b7c7a809e2d8e5a64c2bc150df400ed359573b))

## [1.31.5](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.31.4...code-quality-plugin-v1.31.5) (2026-12-23)


### Bug Fixes

* **typescript-plugin:** correct the Biome skills against the 2.6 docs ([#4159](https://github.com/laurigates/claude-plugins/issues/4159)) ([1225da7](https://github.com/laurigates/claude-plugins/commit/1225da7b1055b8939a9f4ca8aeaa9b0b2d30f6f0))

## [1.31.4](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.31.3...code-quality-plugin-v1.31.4) (2026-12-23)


### Bug Fixes

* **code-quality-plugin:** correct the plugin content against current docs ([4f7455b](https://github.com/laurigates/claude-plugins/commit/4f7455b4c74a2ee50bd003a4d79c5bfc28eea9d6))

## [1.31.3](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.31.2...code-quality-plugin-v1.31.3) (2026-12-19)


### Bug Fixes

* **code-quality-plugin:** find nested lockfiles and skip bundler caches in vibe-check ([#4121](https://github.com/laurigates/claude-plugins/issues/4121)) ([b24d2a4](https://github.com/laurigates/claude-plugins/commit/b24d2a4f25d528e20e48d84c646626c5d2d17647))

## [1.31.2](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.31.1...code-quality-plugin-v1.31.2) (2026-12-05)


### Bug Fixes

* issue convergence round 2 (changelog reviews, verifier rollups, blueprint, configure, grants) ([#3983](https://github.com/laurigates/claude-plugins/issues/3983)) ([b4eb15b](https://github.com/laurigates/claude-plugins/commit/b4eb15b425ce1b60fdef1a1c941eef38789b06e5))

## [1.31.1](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.31.0...code-quality-plugin-v1.31.1) (2026-12-03)


### Bug Fixes

* **skills:** unpin model-loaded sonnet skills, set effort on the rest ([dd535dc](https://github.com/laurigates/claude-plugins/commit/dd535dc43d4bf07572e8a0756b6d1585f9b133fd)), closes [#3957](https://github.com/laurigates/claude-plugins/issues/3957)

## [1.31.0](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.30.5...code-quality-plugin-v1.31.0) (2026-12-01)


### Features

* **code-quality-plugin:** add code-vibe-check skill ([#3942](https://github.com/laurigates/claude-plugins/issues/3942)) ([afed301](https://github.com/laurigates/claude-plugins/commit/afed301f3509ce6f5a2af4766fd16951e15ad7a0)), closes [#3941](https://github.com/laurigates/claude-plugins/issues/3941)

## [1.30.5](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.30.4...code-quality-plugin-v1.30.5) (2026-11-29)


### Bug Fixes

* **blueprint-plugin:** silence structural cue without a manifest, mark cues advisory ([#3898](https://github.com/laurigates/claude-plugins/issues/3898)) ([fe9b3e5](https://github.com/laurigates/claude-plugins/commit/fe9b3e5ad30052f673083b9dab9c9c5f87faf89b)), closes [#3799](https://github.com/laurigates/claude-plugins/issues/3799)

## [1.30.4](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.30.3...code-quality-plugin-v1.30.4) (2026-11-16)


### Bug Fixes

* **repo:** narrow the bare Bash grant in 221 skills and lint full-shell grants ([#3670](https://github.com/laurigates/claude-plugins/issues/3670)) ([bc95ec9](https://github.com/laurigates/claude-plugins/commit/bc95ec96842b386f5c0ce2ff3e105fd5189c97b1))

## [1.30.3](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.30.2...code-quality-plugin-v1.30.3) (2026-11-15)


### Bug Fixes

* **code-quality-plugin:** stop the version mask matching ports, flags and IPs ([74e7631](https://github.com/laurigates/claude-plugins/commit/74e7631448c0bc5f94536c19d7516f412bb643da)), closes [#3642](https://github.com/laurigates/claude-plugins/issues/3642)
* **repo:** drop command substitutions that void bundled-script grants and guard them marketplace-wide ([#3663](https://github.com/laurigates/claude-plugins/issues/3663)) ([7b76407](https://github.com/laurigates/claude-plugins/commit/7b7640740c4dba42bb4e491f7ca44f1df8b1f720))

## [1.30.2](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.30.1...code-quality-plugin-v1.30.2) (2026-11-14)


### Bug Fixes

* **code-quality-plugin:** replace eslint --format=unix with the core stylish formatter ([#3647](https://github.com/laurigates/claude-plugins/issues/3647)) ([99a8dc4](https://github.com/laurigates/claude-plugins/commit/99a8dc405f43573539bd2356c3fe7a9d4136737c)), closes [#3641](https://github.com/laurigates/claude-plugins/issues/3641)
* **code-quality-plugin:** skip tests/test-* files in the preflight cue hook ([#3625](https://github.com/laurigates/claude-plugins/issues/3625)) ([27960e0](https://github.com/laurigates/claude-plugins/commit/27960e0c282788eceff1e7e14b78de24fd7f5e24)), closes [#3615](https://github.com/laurigates/claude-plugins/issues/3615)

## [1.30.1](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.30.0...code-quality-plugin-v1.30.1) (2026-11-13)


### Bug Fixes

* **code-quality-plugin:** skip preflight cue on version-only manifest edits ([#3636](https://github.com/laurigates/claude-plugins/issues/3636)) ([b3d7454](https://github.com/laurigates/claude-plugins/commit/b3d7454bc1f5f7b6a74132fc0fdff7e26af47ca6))

## [1.30.0](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.29.0...code-quality-plugin-v1.30.0) (2026-11-07)


### Features

* **code-quality-plugin:** add code-context-leakage audit skill ([#3460](https://github.com/laurigates/claude-plugins/issues/3460)) ([2c97534](https://github.com/laurigates/claude-plugins/commit/2c97534ef8e7bc03ffb173b7fdbb64f9803d4bc8))

## [1.29.0](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.28.2...code-quality-plugin-v1.29.0) (2026-11-07)


### Features

* **testing-plugin,documentation-plugin,code-quality-plugin:** promote comfyui-nodes measurement rules to skills ([#3476](https://github.com/laurigates/claude-plugins/issues/3476)) ([03293ef](https://github.com/laurigates/claude-plugins/commit/03293efee8a22bfc2a530de315a171602196310a))

## [1.28.2](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.28.1...code-quality-plugin-v1.28.2) (2026-11-03)


### Documentation

* **code-quality-plugin:** spread a reproducer's threads across partitions in blocking diagnosis ([#3381](https://github.com/laurigates/claude-plugins/issues/3381)) ([e741a79](https://github.com/laurigates/claude-plugins/commit/e741a795c9e3833f69a6c014836d3b225ca84044))

## [1.28.1](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.28.0...code-quality-plugin-v1.28.1) (2026-10-29)


### Documentation

* **code-quality-plugin:** add blocking diagnosis to debugging-methodology ([#3283](https://github.com/laurigates/claude-plugins/issues/3283)) ([9c5745e](https://github.com/laurigates/claude-plugins/commit/9c5745ec428f846f1342855fd3fc2af030a27fbc))

## [1.28.0](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.27.8...code-quality-plugin-v1.28.0) (2026-10-18)


### Features

* **code-quality-plugin:** add code-scaffold-backport promoted from a user rule ([722eae0](https://github.com/laurigates/claude-plugins/commit/722eae00e904f7e99c8756f3d3fb36423a764c5f)), closes [#353](https://github.com/laurigates/claude-plugins/issues/353)
* **code-quality-plugin:** cover term-set derivation and exclusion justification in bulk-sweep-classify ([#2486](https://github.com/laurigates/claude-plugins/issues/2486)) ([7d7e569](https://github.com/laurigates/claude-plugins/commit/7d7e569dfdcdfa9029300b413c542cf121fbe44d))
* promote licence-position and workflow-scale rules to skills ([#2860](https://github.com/laurigates/claude-plugins/issues/2860)) ([a6ec7d0](https://github.com/laurigates/claude-plugins/commit/a6ec7d0caefff29b6f46cc76e1c3f5bba064b5c6))
* **skills:** wave-2 skill homes for promoted always-loaded rules ([#2814](https://github.com/laurigates/claude-plugins/issues/2814)) ([7896233](https://github.com/laurigates/claude-plugins/commit/7896233c7c6c5663725beff7b3f50778eb15d559))


### Bug Fixes

* **ci:** restore four scheduled-audit signals that were reporting nothing, or nonsense ([#2576](https://github.com/laurigates/claude-plugins/issues/2576)) ([de4337c](https://github.com/laurigates/claude-plugins/commit/de4337c7776ba7531cbe923fe016df78ef9b7e8c))
* **code-quality-plugin:** name resolvable plugin-qualified skill IDs in the preflight cue ([b41251d](https://github.com/laurigates/claude-plugins/commit/b41251d58145e58e67faf7689dd3952e40252f8b)), closes [#2682](https://github.com/laurigates/claude-plugins/issues/2682)
* **configure-plugin:** accept bun.lock alongside legacy bun.lockb ([#2501](https://github.com/laurigates/claude-plugins/issues/2501)) ([0496a7e](https://github.com/laurigates/claude-plugins/commit/0496a7eff6a4a3c39d698bd1af6fbad1efd77bcc)), closes [#2496](https://github.com/laurigates/claude-plugins/issues/2496)
* **hooks-plugin:** hook timeouts are seconds, not milliseconds ([#3088](https://github.com/laurigates/claude-plugins/issues/3088)) ([64d7fab](https://github.com/laurigates/claude-plugins/commit/64d7fab1ee5205e3f3fb0bedcd234b60e06527ae))
* **plugins:** adapt rules, skills, agents, and guards for Claude Fable 5.1 ([#2561](https://github.com/laurigates/claude-plugins/issues/2561)) ([b9e1101](https://github.com/laurigates/claude-plugins/commit/b9e11016b20c42b0ff95c5fef57e98584a4e7c07))
* **plugins:** quote CLAUDE_PLUGIN_ROOT in hook commands; apply 2.1.279-2.1.283 changelog review ([#2854](https://github.com/laurigates/claude-plugins/issues/2854)) ([3e15bf9](https://github.com/laurigates/claude-plugins/commit/3e15bf961986c0f475785fbac9b777d4f6ec4995))
* **repo:** close the open review items left on [#2814](https://github.com/laurigates/claude-plugins/issues/2814) ([#2825](https://github.com/laurigates/claude-plugins/issues/2825)) ([8c5ed57](https://github.com/laurigates/claude-plugins/commit/8c5ed574c580b6dedd152a0a395c9cb694bdf8bd))
* **scripts:** read captured output from here-strings so grep -q cannot SIGPIPE a pipefail test ([#2992](https://github.com/laurigates/claude-plugins/issues/2992)) ([2e2865c](https://github.com/laurigates/claude-plugins/commit/2e2865c782f1b712c064b06ef8d871f2b1a1caa6))
* **scripts:** sweep printf|echo "$var" | grep -q from every pipefail suite and widen lint Check 6 ([#2996](https://github.com/laurigates/claude-plugins/issues/2996)) ([32f124d](https://github.com/laurigates/claude-plugins/commit/32f124d41f428967305ef6beb564fd8ebc1f3279))
* **skills:** correct sixteen content defects from the split sweep ([#2940](https://github.com/laurigates/claude-plugins/issues/2940)) ([9008c65](https://github.com/laurigates/claude-plugins/commit/9008c6586c27af680b6ee2afe2e238adbe1b2b00))
* **skills:** point at anchors, not directions — ratchet + reference-file guard ([#2941](https://github.com/laurigates/claude-plugins/issues/2941)) ([47b65fa](https://github.com/laurigates/claude-plugins/commit/47b65faf0fd141ca5dff9cf435717196e385b115))
* **skills:** resolve slash commands and read references/ sidecars in content guards ([#2945](https://github.com/laurigates/claude-plugins/issues/2945)) ([3057350](https://github.com/laurigates/claude-plugins/commit/305735016549ce5c66f5b4b9803c61bfec46ec75))


### Code Refactoring

* **skills:** disambiguate the lint-run and lint-setup skill descriptions (cluster 2) ([#2796](https://github.com/laurigates/claude-plugins/issues/2796)) ([cf92f1c](https://github.com/laurigates/claude-plugins/commit/cf92f1c80410fa66023350a8c0597da45db0a838))
* **skills:** move reference material out of oversized SKILL.md bodies ([#2925](https://github.com/laurigates/claude-plugins/issues/2925)) ([90e0e93](https://github.com/laurigates/claude-plugins/commit/90e0e93315e4728630a3c370e4018a4698e2c594))


### Documentation

* fix catalog drift after [#2450](https://github.com/laurigates/claude-plugins/issues/2450) and gate it in check-docs-index ([f5e000c](https://github.com/laurigates/claude-plugins/commit/f5e000c8e8532edc0ec0456b594bae753a9e447c)), closes [#2453](https://github.com/laurigates/claude-plugins/issues/2453)
* **skills:** point Context-block references at the Context anchor and lower the positional baseline ([#2973](https://github.com/laurigates/claude-plugins/issues/2973)) ([921b3be](https://github.com/laurigates/claude-plugins/commit/921b3be483a0e8f5cc709dc0369eb659b599bbeb))

## [1.27.8](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.27.7...code-quality-plugin-v1.27.8) (2026-10-18)


### Bug Fixes

* **hooks-plugin:** hook timeouts are seconds, not milliseconds ([#3088](https://github.com/laurigates/claude-plugins/issues/3088)) ([64d7fab](https://github.com/laurigates/claude-plugins/commit/64d7fab1ee5205e3f3fb0bedcd234b60e06527ae))

## [1.27.7](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.27.6...code-quality-plugin-v1.27.7) (2026-10-10)


### Documentation

* **skills:** point Context-block references at the Context anchor and lower the positional baseline ([#2973](https://github.com/laurigates/claude-plugins/issues/2973)) ([921b3be](https://github.com/laurigates/claude-plugins/commit/921b3be483a0e8f5cc709dc0369eb659b599bbeb))

## [1.27.6](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.27.5...code-quality-plugin-v1.27.6) (2026-10-10)


### Bug Fixes

* **scripts:** sweep printf|echo "$var" | grep -q from every pipefail suite and widen lint Check 6 ([#2996](https://github.com/laurigates/claude-plugins/issues/2996)) ([32f124d](https://github.com/laurigates/claude-plugins/commit/32f124d41f428967305ef6beb564fd8ebc1f3279))

## [1.27.5](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.27.4...code-quality-plugin-v1.27.5) (2026-10-10)


### Bug Fixes

* **scripts:** read captured output from here-strings so grep -q cannot SIGPIPE a pipefail test ([#2992](https://github.com/laurigates/claude-plugins/issues/2992)) ([2e2865c](https://github.com/laurigates/claude-plugins/commit/2e2865c782f1b712c064b06ef8d871f2b1a1caa6))

## [1.27.4](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.27.3...code-quality-plugin-v1.27.4) (2026-10-07)


### Bug Fixes

* **skills:** resolve slash commands and read references/ sidecars in content guards ([#2945](https://github.com/laurigates/claude-plugins/issues/2945)) ([3057350](https://github.com/laurigates/claude-plugins/commit/305735016549ce5c66f5b4b9803c61bfec46ec75))

## [1.27.3](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.27.2...code-quality-plugin-v1.27.3) (2026-10-07)


### Bug Fixes

* **skills:** point at anchors, not directions — ratchet + reference-file guard ([#2941](https://github.com/laurigates/claude-plugins/issues/2941)) ([47b65fa](https://github.com/laurigates/claude-plugins/commit/47b65faf0fd141ca5dff9cf435717196e385b115))

## [1.27.2](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.27.1...code-quality-plugin-v1.27.2) (2026-10-07)


### Bug Fixes

* **skills:** correct sixteen content defects from the split sweep ([#2940](https://github.com/laurigates/claude-plugins/issues/2940)) ([9008c65](https://github.com/laurigates/claude-plugins/commit/9008c6586c27af680b6ee2afe2e238adbe1b2b00))

## [1.27.1](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.27.0...code-quality-plugin-v1.27.1) (2026-10-07)


### Code Refactoring

* **skills:** move reference material out of oversized SKILL.md bodies ([#2925](https://github.com/laurigates/claude-plugins/issues/2925)) ([90e0e93](https://github.com/laurigates/claude-plugins/commit/90e0e93315e4728630a3c370e4018a4698e2c594))

## [1.27.0](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.26.2...code-quality-plugin-v1.27.0) (2026-09-29)


### Features

* promote licence-position and workflow-scale rules to skills ([#2860](https://github.com/laurigates/claude-plugins/issues/2860)) ([a6ec7d0](https://github.com/laurigates/claude-plugins/commit/a6ec7d0caefff29b6f46cc76e1c3f5bba064b5c6))

## [1.26.2](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.26.1...code-quality-plugin-v1.26.2) (2026-09-28)


### Bug Fixes

* **plugins:** quote CLAUDE_PLUGIN_ROOT in hook commands; apply 2.1.279-2.1.283 changelog review ([#2854](https://github.com/laurigates/claude-plugins/issues/2854)) ([3e15bf9](https://github.com/laurigates/claude-plugins/commit/3e15bf961986c0f475785fbac9b777d4f6ec4995))

## [1.26.1](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.26.0...code-quality-plugin-v1.26.1) (2026-09-26)


### Bug Fixes

* **repo:** close the open review items left on [#2814](https://github.com/laurigates/claude-plugins/issues/2814) ([#2825](https://github.com/laurigates/claude-plugins/issues/2825)) ([8c5ed57](https://github.com/laurigates/claude-plugins/commit/8c5ed574c580b6dedd152a0a395c9cb694bdf8bd))

## [1.26.0](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.25.5...code-quality-plugin-v1.26.0) (2026-09-24)


### Features

* **skills:** wave-2 skill homes for promoted always-loaded rules ([#2814](https://github.com/laurigates/claude-plugins/issues/2814)) ([7896233](https://github.com/laurigates/claude-plugins/commit/7896233c7c6c5663725beff7b3f50778eb15d559))

## [1.25.5](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.25.4...code-quality-plugin-v1.25.5) (2026-09-24)


### Code Refactoring

* **skills:** disambiguate the lint-run and lint-setup skill descriptions (cluster 2) ([#2796](https://github.com/laurigates/claude-plugins/issues/2796)) ([cf92f1c](https://github.com/laurigates/claude-plugins/commit/cf92f1c80410fa66023350a8c0597da45db0a838))

## [1.25.4](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.25.3...code-quality-plugin-v1.25.4) (2026-09-19)


### Bug Fixes

* **code-quality-plugin:** name resolvable plugin-qualified skill IDs in the preflight cue ([b41251d](https://github.com/laurigates/claude-plugins/commit/b41251d58145e58e67faf7689dd3952e40252f8b)), closes [#2682](https://github.com/laurigates/claude-plugins/issues/2682)

## [1.25.3](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.25.2...code-quality-plugin-v1.25.3) (2026-09-03)


### Bug Fixes

* **ci:** restore four scheduled-audit signals that were reporting nothing, or nonsense ([#2576](https://github.com/laurigates/claude-plugins/issues/2576)) ([de4337c](https://github.com/laurigates/claude-plugins/commit/de4337c7776ba7531cbe923fe016df78ef9b7e8c))

## [1.25.2](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.25.1...code-quality-plugin-v1.25.2) (2026-09-02)


### Bug Fixes

* **plugins:** adapt rules, skills, agents, and guards for Claude Fable 5.1 ([#2561](https://github.com/laurigates/claude-plugins/issues/2561)) ([b9e1101](https://github.com/laurigates/claude-plugins/commit/b9e11016b20c42b0ff95c5fef57e98584a4e7c07))

## [1.25.1](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.25.0...code-quality-plugin-v1.25.1) (2026-08-26)


### Bug Fixes

* **configure-plugin:** accept bun.lock alongside legacy bun.lockb ([#2501](https://github.com/laurigates/claude-plugins/issues/2501)) ([0496a7e](https://github.com/laurigates/claude-plugins/commit/0496a7eff6a4a3c39d698bd1af6fbad1efd77bcc)), closes [#2496](https://github.com/laurigates/claude-plugins/issues/2496)

## [1.25.0](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.24.1...code-quality-plugin-v1.25.0) (2026-08-23)


### Features

* **code-quality-plugin:** cover term-set derivation and exclusion justification in bulk-sweep-classify ([#2486](https://github.com/laurigates/claude-plugins/issues/2486)) ([7d7e569](https://github.com/laurigates/claude-plugins/commit/7d7e569dfdcdfa9029300b413c542cf121fbe44d))

## [1.24.1](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.24.0...code-quality-plugin-v1.24.1) (2026-08-22)


### Documentation

* fix catalog drift after [#2450](https://github.com/laurigates/claude-plugins/issues/2450) and gate it in check-docs-index ([f5e000c](https://github.com/laurigates/claude-plugins/commit/f5e000c8e8532edc0ec0456b594bae753a9e447c)), closes [#2453](https://github.com/laurigates/claude-plugins/issues/2453)

## [1.24.0](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.23.0...code-quality-plugin-v1.24.0) (2026-08-20)


### Features

* **code-quality-plugin:** add code-scaffold-backport promoted from a user rule ([722eae0](https://github.com/laurigates/claude-plugins/commit/722eae00e904f7e99c8756f3d3fb36423a764c5f)), closes [#353](https://github.com/laurigates/claude-plugins/issues/353)

## [1.23.0](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.22.3...code-quality-plugin-v1.23.0) (2026-08-10)


### Features

* **code-quality-plugin:** add parallel-sweep rename map and auditor briefing to bulk-sweep-classify ([#2317](https://github.com/laurigates/claude-plugins/issues/2317)) ([7e4363b](https://github.com/laurigates/claude-plugins/commit/7e4363b8d49c30fc32a55cce96fdf17795b72c04))


### Documentation

* **code-quality-plugin:** add parallel-sweep rename map and auditor briefing to bulk-sweep-classify ([7e4363b](https://github.com/laurigates/claude-plugins/commit/7e4363b8d49c30fc32a55cce96fdf17795b72c04))

## [1.22.3](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.22.2...code-quality-plugin-v1.22.3) (2026-08-07)


### Bug Fixes

* **session-plugin:** repair five guards that silently did nothing or reported a confident wrong answer ([#2277](https://github.com/laurigates/claude-plugins/issues/2277)) ([fa53f8c](https://github.com/laurigates/claude-plugins/commit/fa53f8c377763faa0166b4d9d340b70d2bc27cca))

## [1.22.2](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.22.1...code-quality-plugin-v1.22.2) (2026-08-07)


### Bug Fixes

* **code-quality-plugin:** replace unrendered template conditionals with a detection step and lookup table ([#2289](https://github.com/laurigates/claude-plugins/issues/2289)) ([a743cff](https://github.com/laurigates/claude-plugins/commit/a743cff9fc9a1650218a5d357937e5f90149435f)), closes [#2265](https://github.com/laurigates/claude-plugins/issues/2265)

## [1.22.1](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.22.0...code-quality-plugin-v1.22.1) (2026-07-28)


### Bug Fixes

* **testing-plugin:** route test-analyze to agent types that exist ([#2196](https://github.com/laurigates/claude-plugins/issues/2196)) ([3f586bf](https://github.com/laurigates/claude-plugins/commit/3f586bf05306968e4edde675c2d47e898e65e546)), closes [#2170](https://github.com/laurigates/claude-plugins/issues/2170) [#2174](https://github.com/laurigates/claude-plugins/issues/2174)

## [1.22.0](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.21.0...code-quality-plugin-v1.22.0) (2026-07-06)


### Features

* **code-quality-plugin:** offload code-complexity metrics to lizard ([#2018](https://github.com/laurigates/claude-plugins/issues/2018)) ([b3fe0ae](https://github.com/laurigates/claude-plugins/commit/b3fe0ae6ddbbc336cca3fb265f694e5917e53585)), closes [#2011](https://github.com/laurigates/claude-plugins/issues/2011)

## [1.21.0](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.20.0...code-quality-plugin-v1.21.0) (2026-07-06)


### Features

* **code-quality-plugin:** route code-targeted bulk sweeps through ast-grep ([#2016](https://github.com/laurigates/claude-plugins/issues/2016)) ([0ce56e8](https://github.com/laurigates/claude-plugins/commit/0ce56e8c28c8acd22f61c60f2a4f86cc0529d06f))

## [1.20.0](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.19.0...code-quality-plugin-v1.20.0) (2026-07-05)


### Features

* **repo:** roll out context: fork to single-subagent skills ([#1971](https://github.com/laurigates/claude-plugins/issues/1971)) ([2dfa3a2](https://github.com/laurigates/claude-plugins/commit/2dfa3a239656c688ad55e9b12bd2857bfad63a9b))

## [1.19.0](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.18.0...code-quality-plugin-v1.19.0) (2026-07-05)


### Features

* **code-quality-plugin:** add bulk-sweep-classify skill ([#1986](https://github.com/laurigates/claude-plugins/issues/1986)) ([9403146](https://github.com/laurigates/claude-plugins/commit/94031462f3d157a10c6c6bba24d72c93f71a7ba2))

## [1.18.0](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.17.4...code-quality-plugin-v1.18.0) (2026-07-04)


### Features

* **code-quality-plugin:** adopt rubric-style instruction depth in code-review ([#1939](https://github.com/laurigates/claude-plugins/issues/1939)) ([82cd8cc](https://github.com/laurigates/claude-plugins/commit/82cd8cc5d9a684bd6044f0538b5a587b41989323)), closes [#1921](https://github.com/laurigates/claude-plugins/issues/1921)

## [1.17.4](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.17.3...code-quality-plugin-v1.17.4) (2026-07-04)


### Bug Fixes

* **code-quality-plugin:** exempt session-scratchpad/tmp paths from preflight cue ([#1936](https://github.com/laurigates/claude-plugins/issues/1936)) ([3e3167e](https://github.com/laurigates/claude-plugins/commit/3e3167e1caaca9bb0859451121f2bd80e63d5ab7)), closes [#1905](https://github.com/laurigates/claude-plugins/issues/1905)

## [1.17.3](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.17.2...code-quality-plugin-v1.17.3) (2026-06-26)


### Bug Fixes

* **code-quality-plugin:** gate preflight-cue Signal 3 on lintable source extensions ([#1829](https://github.com/laurigates/claude-plugins/issues/1829)) ([66498f5](https://github.com/laurigates/claude-plugins/commit/66498f547035d25894363dab6420836064ec70f5))

## [1.17.2](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.17.1...code-quality-plugin-v1.17.2) (2026-06-24)


### Bug Fixes

* **code-quality-plugin:** stop preflight-cue over-firing on small shell scripts ([#1784](https://github.com/laurigates/claude-plugins/issues/1784)) ([720457b](https://github.com/laurigates/claude-plugins/commit/720457bd56e5b8292c2635dd968901f9d40bdbb6))

## [1.17.1](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.17.0...code-quality-plugin-v1.17.1) (2026-06-22)


### Bug Fixes

* **code-quality-plugin:** skip preflight cue for diagram files ([#1735](https://github.com/laurigates/claude-plugins/issues/1735)) ([50f58ac](https://github.com/laurigates/claude-plugins/commit/50f58ac7aceba25c6ea9f118352135ac8b176aea)), closes [#1730](https://github.com/laurigates/claude-plugins/issues/1730)

## [1.17.0](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.16.0...code-quality-plugin-v1.17.0) (2026-06-18)


### Features

* **scripts:** context-command execution harness + sweep 122 fragile Context commands ([#1690](https://github.com/laurigates/claude-plugins/issues/1690)) ([609342f](https://github.com/laurigates/claude-plugins/commit/609342f2c5b6b5f2ee555f83dbac1f5f3dd1f93d))

## [1.16.0](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.15.0...code-quality-plugin-v1.16.0) (2026-06-16)


### Features

* **code-quality-plugin:** canary context: fork restoration after [#16803](https://github.com/laurigates/claude-plugins/issues/16803) fix ([#1666](https://github.com/laurigates/claude-plugins/issues/1666)) ([c2271a2](https://github.com/laurigates/claude-plugins/commit/c2271a2c17d204c26b13820e1ecb32900b47c81a))

## [1.15.0](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.14.7...code-quality-plugin-v1.15.0) (2026-06-13)


### Features

* **code-quality-plugin:** add PostToolUse pre-flight cue for structural edits ([#1623](https://github.com/laurigates/claude-plugins/issues/1623)) ([2264975](https://github.com/laurigates/claude-plugins/commit/2264975aa377bb4db00593a24be9a5a0893dc07b))

## [1.14.7](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.14.6...code-quality-plugin-v1.14.7) (2026-06-10)


### Code Refactoring

* **code-quality-plugin:** extract code-dep-audit procedure to scripts + regression test ([#1564](https://github.com/laurigates/claude-plugins/issues/1564)) ([3e37110](https://github.com/laurigates/claude-plugins/commit/3e371107f950c54a52e47d251f45711b62257038))

## [1.14.6](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.14.5...code-quality-plugin-v1.14.6) (2026-05-29)


### Code Refactoring

* **code-quality-plugin:** merge error-swallowing + silent-degradation into code-hidden-failures ([#1451](https://github.com/laurigates/claude-plugins/issues/1451)) ([d7db142](https://github.com/laurigates/claude-plugins/commit/d7db14221f39078e24244c1bf18897be6bd25f89))

## [1.14.5](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.14.4...code-quality-plugin-v1.14.5) (2026-05-24)


### Code Refactoring

* **code-quality-plugin:** merge code-lint-fix into code-lint ([#1386](https://github.com/laurigates/claude-plugins/issues/1386)) ([831a3d4](https://github.com/laurigates/claude-plugins/commit/831a3d4baec59d4946813093039c7b75f8d4b520))

## [1.14.4](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.14.3...code-quality-plugin-v1.14.4) (2026-05-24)


### Code Refactoring

* **code-quality-plugin:** merge code-antipatterns-analysis into code-antipatterns ([#1381](https://github.com/laurigates/claude-plugins/issues/1381)) ([a0f240d](https://github.com/laurigates/claude-plugins/commit/a0f240d1bdaa656418a73ec0dd15158bcc9987da))

## [1.14.3](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.14.2...code-quality-plugin-v1.14.3) (2026-05-14)


### Code Refactoring

* **code-quality-plugin:** tighten skill descriptions for listing budget ([a53db55](https://github.com/laurigates/claude-plugins/commit/a53db552f41c30c7422963079426072d696eb16d))

## [1.14.2](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.14.1...code-quality-plugin-v1.14.2) (2026-05-09)


### Documentation

* trim oversized SKILL.md descriptions across 41 plugins ([#1265](https://github.com/laurigates/claude-plugins/issues/1265)) ([e13d9f4](https://github.com/laurigates/claude-plugins/commit/e13d9f46a010559082c6d5eb61b0cb891843bf97))

## [1.14.1](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.14.0...code-quality-plugin-v1.14.1) (2026-05-06)


### Bug Fixes

* **plugins:** quote args/argument-hint values to fix skill autocomplete ([#1254](https://github.com/laurigates/claude-plugins/issues/1254)) ([1874cff](https://github.com/laurigates/claude-plugins/commit/1874cfff8b724819bea6d9604b654cadf10b8038))

## [1.14.0](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.13.1...code-quality-plugin-v1.14.0) (2026-05-04)


### Features

* **rules:** re-enable model: parameter for skills at the extremes ([#1232](https://github.com/laurigates/claude-plugins/issues/1232)) ([5abba3a](https://github.com/laurigates/claude-plugins/commit/5abba3aa13a9b7574e6a7aadd1a9dd7ca4dea812))

## [1.13.1](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.13.0...code-quality-plugin-v1.13.1) (2026-04-25)


### Documentation

* **code-quality-plugin:** standardise When to Use tables ([#1162](https://github.com/laurigates/claude-plugins/issues/1162)) ([d3fe167](https://github.com/laurigates/claude-plugins/commit/d3fe1678b251b97084548e768407e6b2b28100a4)), closes [#1156](https://github.com/laurigates/claude-plugins/issues/1156)

## [1.13.0](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.12.0...code-quality-plugin-v1.13.0) (2026-04-19)


### Features

* make skills discoverable by Claude's auto-invocation ([#1090](https://github.com/laurigates/claude-plugins/issues/1090)) ([cded1da](https://github.com/laurigates/claude-plugins/commit/cded1da1ebaf350cba1285b58ecadbbaa0eb01f6))

## [1.12.0](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.11.2...code-quality-plugin-v1.12.0) (2026-04-14)


### Features

* /code:error-swallowing skill for detecting syntactic error suppression ([#1030](https://github.com/laurigates/claude-plugins/issues/1030)) ([186e062](https://github.com/laurigates/claude-plugins/commit/186e062e25bb8df4264b438899bdfcbbaf7670e6))

## [1.11.2](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.11.1...code-quality-plugin-v1.11.2) (2026-04-08)


### Bug Fixes

* **blueprint-plugin:** remove model field from skills and fix invocation syntax ([#1007](https://github.com/laurigates/claude-plugins/issues/1007)) ([42e1e5b](https://github.com/laurigates/claude-plugins/commit/42e1e5b6c73d43e5de4b27cdee16e316de44d4c0))

## [1.11.1](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.11.0...code-quality-plugin-v1.11.1) (2026-03-25)


### Bug Fixes

* remove context: fork from all plugin skills to fix rate limit errors ([#981](https://github.com/laurigates/claude-plugins/issues/981)) ([56a90b1](https://github.com/laurigates/claude-plugins/commit/56a90b1464a9b1233a8bdb3d0716f1673bc70ad3))

## [1.11.0](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.10.1...code-quality-plugin-v1.11.0) (2026-03-09)


### Features

* **rules:** update rules for Claude Code 2.1.63-2.1.71 changes ([#917](https://github.com/laurigates/claude-plugins/issues/917)) ([20341e8](https://github.com/laurigates/claude-plugins/commit/20341e871fe7e91eb79d51aa02ad7bc9003a93e1))

## [1.10.1](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.10.0...code-quality-plugin-v1.10.1) (2026-03-01)


### Bug Fixes

* replace test -f/-d with find in context commands ([#850](https://github.com/laurigates/claude-plugins/issues/850)) ([a236ac8](https://github.com/laurigates/claude-plugins/commit/a236ac80ab81ce37878268b2ad76f7ad6d4aa5fb))

## [1.10.0](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.9.0...code-quality-plugin-v1.10.0) (2026-02-27)


### Features

* add `context: fork` guidance and apply to verbose skills ([#833](https://github.com/laurigates/claude-plugins/issues/833)) ([cced641](https://github.com/laurigates/claude-plugins/commit/cced641a953953b97f37528960782cacd75dbcab))
* **skills:** add context: fork to verbose autonomous skills ([cced641](https://github.com/laurigates/claude-plugins/commit/cced641a953953b97f37528960782cacd75dbcab))

## [1.9.0](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.8.1...code-quality-plugin-v1.9.0) (2026-02-27)


### Features

* add metadata fields to skill definitions across all plugins ([#828](https://github.com/laurigates/claude-plugins/issues/828)) ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))
* add skill invocation control via user-invocable and disable-model-invocation frontmatter ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))

## [1.8.1](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.8.0...code-quality-plugin-v1.8.1) (2026-02-26)


### Bug Fixes

* **scripts:** enhance context command linter with stderr safety checks and fix violations ([#819](https://github.com/laurigates/claude-plugins/issues/819)) ([2975b9b](https://github.com/laurigates/claude-plugins/commit/2975b9b0bf6698bdecf627e3d28bad06fde03cd1))

## [1.8.0](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.7.2...code-quality-plugin-v1.8.0) (2026-02-25)


### Features

* **python-plugin:** replace mypy with ty for type checking ([96a1aaa](https://github.com/laurigates/claude-plugins/commit/96a1aaa9c5f7e07725c72ce0a6f99f7fbf222d57))
* refocus code-refactor skill on functional programming principles ([#807](https://github.com/laurigates/claude-plugins/issues/807)) ([a9fa79b](https://github.com/laurigates/claude-plugins/commit/a9fa79b16aac2ecf014e8f74d5cbafaeb9df9f0f))
* replace mypy with ty for Python type checking ([#808](https://github.com/laurigates/claude-plugins/issues/808)) ([96a1aaa](https://github.com/laurigates/claude-plugins/commit/96a1aaa9c5f7e07725c72ce0a6f99f7fbf222d57))


### Code Refactoring

* **code-quality-plugin:** replace /refactor with FP-oriented /code:refactor ([a9fa79b](https://github.com/laurigates/claude-plugins/commit/a9fa79b16aac2ecf014e8f74d5cbafaeb9df9f0f))

## [1.7.2](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.7.1...code-quality-plugin-v1.7.2) (2026-02-23)


### Bug Fixes

* remove 2&gt;/dev/null from context commands across all plugins ([#792](https://github.com/laurigates/claude-plugins/issues/792)) ([c72e67e](https://github.com/laurigates/claude-plugins/commit/c72e67ee37e809449f0e6282c48fac01363a59fd))

## [1.7.1](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.7.0...code-quality-plugin-v1.7.1) (2026-02-23)


### Bug Fixes

* **project-plugin:** remove shell operators from context commands ([#790](https://github.com/laurigates/claude-plugins/issues/790)) ([99769b5](https://github.com/laurigates/claude-plugins/commit/99769b57f7c373a6cc280571561b06dd9f1a54ef))

## [1.7.0](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.6.1...code-quality-plugin-v1.7.0) (2026-02-22)


### Features

* **code-quality-plugin:** add silent degradation detection skill ([#785](https://github.com/laurigates/claude-plugins/issues/785)) ([49d7cb1](https://github.com/laurigates/claude-plugins/commit/49d7cb15c2befe59d434619a306651deaf927311))

## [1.6.1](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.6.0...code-quality-plugin-v1.6.1) (2026-02-20)


### Code Refactoring

* consolidate skill documentation and remove reference files ([#758](https://github.com/laurigates/claude-plugins/issues/758)) ([3d1e8cc](https://github.com/laurigates/claude-plugins/commit/3d1e8ccd9becba5faec5b1df1fa06f410eca7437))

## [1.6.0](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.5.6...code-quality-plugin-v1.6.0) (2026-02-18)


### Features

* introduce three-tier model palette (opus/sonnet/haiku) ([#709](https://github.com/laurigates/claude-plugins/issues/709)) ([2c1e9cc](https://github.com/laurigates/claude-plugins/commit/2c1e9ccff5d48c2b426beac5b3b38cd4576c79a0))

## [1.5.6](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.5.5...code-quality-plugin-v1.5.6) (2026-02-15)


### Bug Fixes

* remove pipe/ls operators from context commands and add CI linting ([#653](https://github.com/laurigates/claude-plugins/issues/653)) ([7a01eef](https://github.com/laurigates/claude-plugins/commit/7a01eef21495ed6243277fbaa88082b7ecabc793))

## [1.5.5](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.5.4...code-quality-plugin-v1.5.5) (2026-02-14)


### Code Refactoring

* extract detailed content to REFERENCE.md files ([#605](https://github.com/laurigates/claude-plugins/issues/605)) ([7efbd83](https://github.com/laurigates/claude-plugins/commit/7efbd83b9a2b1ef67be702206396ba6d8102684d))

## [1.5.4](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.5.3...code-quality-plugin-v1.5.4) (2026-02-12)


### Bug Fixes

* standardize skill name fields to kebab-case across all plugins ([72c0f83](https://github.com/laurigates/claude-plugins/commit/72c0f837a1b07004850c5906a30d619a79098f69))

## [1.5.3](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.5.2...code-quality-plugin-v1.5.3) (2026-02-08)


### Code Refactoring

* reframe negative guidance as positive guidance across skills ([7e755ee](https://github.com/laurigates/claude-plugins/commit/7e755ee1c32c39c124f3204a0d0a8d1d770e1573))

## [1.5.2](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.5.1...code-quality-plugin-v1.5.2) (2026-02-08)


### Bug Fixes

* update skill review dates to trigger release sync ([#489](https://github.com/laurigates/claude-plugins/issues/489)) ([ca20d06](https://github.com/laurigates/claude-plugins/commit/ca20d0667baaa31dfa805c7dc775a1828c515223))

## [1.5.1](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.5.0...code-quality-plugin-v1.5.1) (2026-02-06)


### Bug Fixes

* **frontmatter:** resolve 83 validation errors across 75 files ([#434](https://github.com/laurigates/claude-plugins/issues/434)) ([5beb75e](https://github.com/laurigates/claude-plugins/commit/5beb75ed4b2cb0431d060bd7102903495c03c6c5))

## [1.5.0](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.4.0...code-quality-plugin-v1.5.0) (2026-02-06)


### Features

* **code-quality-plugin:** add dry-consolidation skill ([47f7218](https://github.com/laurigates/claude-plugins/commit/47f7218ae70a59ca24a0523461df5e94620194d8))

## [1.4.0](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.3.7...code-quality-plugin-v1.4.0) (2026-02-05)


### Features

* add agentic optimizations and improve output formats ([3a7414c](https://github.com/laurigates/claude-plugins/commit/3a7414c82bbf1e2f6c507fdf16c6a2c57346b0fb))

## [1.3.7](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.3.6...code-quality-plugin-v1.3.7) (2026-02-04)


### Bug Fixes

* **code-quality-plugin:** handle missing argument in refactor command ([c627bdb](https://github.com/laurigates/claude-plugins/commit/c627bdb774f3afb6d9120195813f47104eaa0ba0))

## [1.3.6](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.3.5...code-quality-plugin-v1.3.6) (2026-02-04)


### Bug Fixes

* **code-quality-plugin:** handle missing argument in refactor command ([c627bdb](https://github.com/laurigates/claude-plugins/commit/c627bdb774f3afb6d9120195813f47104eaa0ba0))


### Documentation

* **rules, settings:** refactor to emphasize positive guidance patterns ([#360](https://github.com/laurigates/claude-plugins/issues/360)) ([a4ea8a8](https://github.com/laurigates/claude-plugins/commit/a4ea8a8990e2a40bb2331855db5fd68631c14d7e))

## [1.3.6](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.3.5...code-quality-plugin-v1.3.6) (2026-02-04)


### Documentation

* **rules, settings:** refactor to emphasize positive guidance patterns ([#360](https://github.com/laurigates/claude-plugins/issues/360)) ([a4ea8a8](https://github.com/laurigates/claude-plugins/commit/a4ea8a8990e2a40bb2331855db5fd68631c14d7e))

## [1.3.5](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.3.4...code-quality-plugin-v1.3.5) (2026-02-03)


### Bug Fixes

* **code-quality-plugin:** remove parameter substitution from context commands ([5171301](https://github.com/laurigates/claude-plugins/commit/5171301b8ee6168cc7241509057efa37fa709c9d))

## [1.3.4](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.3.3...code-quality-plugin-v1.3.4) (2026-02-03)


### Bug Fixes

* remove shell operators from context commands in multiple plugins ([#326](https://github.com/laurigates/claude-plugins/issues/326)) ([b028f73](https://github.com/laurigates/claude-plugins/commit/b028f7385f66f8f063a95874840c51e553694205))

## [1.3.3](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.3.2...code-quality-plugin-v1.3.3) (2026-02-03)


### Bug Fixes

* remove shell operators from context commands across all plugins ([#316](https://github.com/laurigates/claude-plugins/issues/316)) ([ecabe72](https://github.com/laurigates/claude-plugins/commit/ecabe72ebd100af1219f97012832d8ba500965b5))

## [1.3.2](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.3.1...code-quality-plugin-v1.3.2) (2026-02-01)


### Bug Fixes

* enforce granular Bash permissions across all plugins ([#267](https://github.com/laurigates/claude-plugins/issues/267)) ([afeb507](https://github.com/laurigates/claude-plugins/commit/afeb50754838c2923807c8f2a248b3798fd4281c))

## [1.3.1](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.3.0...code-quality-plugin-v1.3.1) (2026-01-25)


### Bug Fixes

* resolve claude-code-review workflow permission denials ([08b034c](https://github.com/laurigates/claude-plugins/commit/08b034c817430787e63d79234a92c622c415182f))

## [1.3.0](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.2.1...code-quality-plugin-v1.3.0) (2026-01-25)


### Features

* **git-plugin,code-quality-plugin,project-plugin:** add supporting scripts to skills ([#206](https://github.com/laurigates/claude-plugins/issues/206)) ([0b33d50](https://github.com/laurigates/claude-plugins/commit/0b33d502e18584b264c7c4a99dddda54dc573d08))

## [1.2.1](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.2.0...code-quality-plugin-v1.2.1) (2026-01-24)


### Bug Fixes

* rename marketplace from 'lgates-claude-plugins' to 'laurigates-plugins' ([#195](https://github.com/laurigates/claude-plugins/issues/195)) ([4310935](https://github.com/laurigates/claude-plugins/commit/43109350d121f9c0749af86461daef9849eea133))


### Code Refactoring

* **code-quality-plugin:** improve ast-grep skill discoverability and reduce size ([#189](https://github.com/laurigates/claude-plugins/issues/189)) ([11f6fa5](https://github.com/laurigates/claude-plugins/commit/11f6fa561c3a57204fb4388a04ecd8f3ffc19f5b))

## [1.2.0](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.1.0...code-quality-plugin-v1.2.0) (2026-01-23)


### Features

* add model specification to all skills and commands ([#131](https://github.com/laurigates/claude-plugins/issues/131)) ([81f2961](https://github.com/laurigates/claude-plugins/commit/81f296155b50864b8b1687b9eb18a9c2cbb08791))

## [1.1.0](https://github.com/laurigates/claude-plugins/compare/code-quality-plugin-v1.0.0...code-quality-plugin-v1.1.0) (2026-01-09)


### Features

* **code-quality-plugin:** add documentation quality check command and skill ([#53](https://github.com/laurigates/claude-plugins/issues/53)) ([db5893b](https://github.com/laurigates/claude-plugins/commit/db5893baaa267168cc0343a84fd6a2557ad47327))
