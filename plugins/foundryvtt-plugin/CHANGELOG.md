# Changelog

## [2.0.0](https://github.com/laurigates/claude-plugins/compare/foundryvtt-plugin-v1.6.6...foundryvtt-plugin-v2.0.0) (2027-01-02)


### ⚠ BREAKING CHANGES

* **foundryvtt-plugin:** generating a FoundryVTT module needs cargo-generate, and the `--id` override is gone.

### Features

* **foundryvtt-plugin:** generate modules from the cargo-generate template ([#4307](https://github.com/laurigates/claude-plugins/issues/4307)) ([0c8560d](https://github.com/laurigates/claude-plugins/commit/0c8560d6f20d40f911c3c0d9ebe53fefc711d9e0))

## [1.6.6](https://github.com/laurigates/claude-plugins/compare/foundryvtt-plugin-v1.6.5...foundryvtt-plugin-v1.6.6) (2026-12-24)


### Bug Fixes

* **configure-plugin:** generate App-token steps with client-id ([#4192](https://github.com/laurigates/claude-plugins/issues/4192)) ([75a877d](https://github.com/laurigates/claude-plugins/commit/75a877d5e1a175132e7bd38b19ccc9ca9bcfcb9c))

## [1.6.5](https://github.com/laurigates/claude-plugins/compare/foundryvtt-plugin-v1.6.4...foundryvtt-plugin-v1.6.5) (2026-12-23)


### Bug Fixes

* **foundryvtt-plugin:** correct the plugin content against current docs ([9189a9a](https://github.com/laurigates/claude-plugins/commit/9189a9a4819c74f4bc1524fed3d71679c8d33595))

## [1.6.4](https://github.com/laurigates/claude-plugins/compare/foundryvtt-plugin-v1.6.3...foundryvtt-plugin-v1.6.4) (2026-11-16)


### Bug Fixes

* **repo:** narrow the bare Bash grant in 221 skills and lint full-shell grants ([#3670](https://github.com/laurigates/claude-plugins/issues/3670)) ([bc95ec9](https://github.com/laurigates/claude-plugins/commit/bc95ec96842b386f5c0ce2ff3e105fd5189c97b1))

## [1.6.3](https://github.com/laurigates/claude-plugins/compare/foundryvtt-plugin-v1.6.2...foundryvtt-plugin-v1.6.3) (2026-11-14)


### Bug Fixes

* **repo:** take maintainer-specific paths and owners in shipped skills from context ([#3656](https://github.com/laurigates/claude-plugins/issues/3656)) ([5f547a1](https://github.com/laurigates/claude-plugins/commit/5f547a1e00fcf7ec31dcea25fcfc1fdd5db02976))

## [1.6.2](https://github.com/laurigates/claude-plugins/compare/foundryvtt-plugin-v1.6.1...foundryvtt-plugin-v1.6.2) (2026-11-07)


### Bug Fixes

* **skills:** separate the pack and module scaffolds from their orchestrators ([#3498](https://github.com/laurigates/claude-plugins/issues/3498)) ([95a9627](https://github.com/laurigates/claude-plugins/commit/95a96278968703d3b84624aea30e67f4aa13edd4)), closes [#2244](https://github.com/laurigates/claude-plugins/issues/2244)

## [1.6.1](https://github.com/laurigates/claude-plugins/compare/foundryvtt-plugin-v1.6.0...foundryvtt-plugin-v1.6.1) (2026-11-03)


### Bug Fixes

* **foundryvtt-plugin:** disable biome markdown in generated modules ([#3390](https://github.com/laurigates/claude-plugins/issues/3390)) ([af256b0](https://github.com/laurigates/claude-plugins/commit/af256b0c677d77f0aa7b900466e281a12709e68c))

## [1.6.0](https://github.com/laurigates/claude-plugins/compare/foundryvtt-plugin-v1.5.0...foundryvtt-plugin-v1.6.0) (2026-11-03)


### Features

* **foundryvtt-plugin:** add fleet-drift checker for foundryvtt-module-scaffold ([bee0f80](https://github.com/laurigates/claude-plugins/commit/bee0f80ff5bae0fcb09ea338532c1733c2f9bbb4)), closes [#2761](https://github.com/laurigates/claude-plugins/issues/2761)

## [1.5.0](https://github.com/laurigates/claude-plugins/compare/foundryvtt-plugin-v1.4.0...foundryvtt-plugin-v1.5.0) (2026-11-02)


### Features

* **scripts:** guard placement phrases in the positional-reference check ([22be666](https://github.com/laurigates/claude-plugins/commit/22be666dccbff2f319055b78db28d3cdb76b51ae)), closes [#2955](https://github.com/laurigates/claude-plugins/issues/2955)


### Bug Fixes

* **foundryvtt-plugin:** pin biome once, in package.json, in generated modules ([#3327](https://github.com/laurigates/claude-plugins/issues/3327)) ([d64c905](https://github.com/laurigates/claude-plugins/commit/d64c905979fee0ac946c53bcc5ad3ba27c1158d5))

## [1.4.0](https://github.com/laurigates/claude-plugins/compare/foundryvtt-plugin-v1.3.5...foundryvtt-plugin-v1.4.0) (2026-10-10)


### Features

* **configure-plugin:** adopt release-please-action v5, scope the Renovate runner requirement, and emit default_stages ([#2985](https://github.com/laurigates/claude-plugins/issues/2985)) ([82ce48a](https://github.com/laurigates/claude-plugins/commit/82ce48a69f940ef4d252e096b05c89e4fe38f73f))

## [1.3.5](https://github.com/laurigates/claude-plugins/compare/foundryvtt-plugin-v1.3.4...foundryvtt-plugin-v1.3.5) (2026-10-10)


### Bug Fixes

* **foundryvtt-plugin:** use UTC dates and a biome-stable #onRefresh signature in the module scaffold ([#2968](https://github.com/laurigates/claude-plugins/issues/2968)) ([54e788e](https://github.com/laurigates/claude-plugins/commit/54e788e4c304da767a52fd386dd6bdab32b2d299))

## [1.3.4](https://github.com/laurigates/claude-plugins/compare/foundryvtt-plugin-v1.3.3...foundryvtt-plugin-v1.3.4) (2026-10-07)


### Bug Fixes

* **skills:** point at anchors, not directions — ratchet + reference-file guard ([#2941](https://github.com/laurigates/claude-plugins/issues/2941)) ([47b65fa](https://github.com/laurigates/claude-plugins/commit/47b65faf0fd141ca5dff9cf435717196e385b115))

## [1.3.3](https://github.com/laurigates/claude-plugins/compare/foundryvtt-plugin-v1.3.2...foundryvtt-plugin-v1.3.3) (2026-10-07)


### Code Refactoring

* **skills:** move reference material out of oversized SKILL.md bodies ([#2924](https://github.com/laurigates/claude-plugins/issues/2924)) ([0dc3595](https://github.com/laurigates/claude-plugins/commit/0dc3595ca678565d8944a02d380d6da78caed9ff))

## [1.3.2](https://github.com/laurigates/claude-plugins/compare/foundryvtt-plugin-v1.3.1...foundryvtt-plugin-v1.3.2) (2026-09-24)


### Bug Fixes

* **foundryvtt-plugin:** stop emitting a repo-local Renovate runner ([#2754](https://github.com/laurigates/claude-plugins/issues/2754)) ([21d1272](https://github.com/laurigates/claude-plugins/commit/21d127240ce3eea4b0fc5a60b62b5b5283488d1b))

## [1.3.1](https://github.com/laurigates/claude-plugins/compare/foundryvtt-plugin-v1.3.0...foundryvtt-plugin-v1.3.1) (2026-08-07)


### Bug Fixes

* **ci:** make the template-parity gate actually run, and stop skips reading as passes ([#2282](https://github.com/laurigates/claude-plugins/issues/2282)) ([f738254](https://github.com/laurigates/claude-plugins/commit/f73825434d94cf3b95d9be11da2c5b115545c38e))

## [1.3.0](https://github.com/laurigates/claude-plugins/compare/foundryvtt-plugin-v1.2.0...foundryvtt-plugin-v1.3.0) (2026-07-30)


### Features

* **foundryvtt-plugin:** gate the manifest against the build and the release ([#2235](https://github.com/laurigates/claude-plugins/issues/2235)) ([0a1c305](https://github.com/laurigates/claude-plugins/commit/0a1c305a54e8b39e5336c272efd1d8f488e61f10)), closes [#1877](https://github.com/laurigates/claude-plugins/issues/1877)

## [1.2.0](https://github.com/laurigates/claude-plugins/compare/foundryvtt-plugin-v1.1.2...foundryvtt-plugin-v1.2.0) (2026-07-29)


### Features

* **rust-plugin:** add cargo-generate skill and foundryvtt template pilot ([#2205](https://github.com/laurigates/claude-plugins/issues/2205)) ([ca33968](https://github.com/laurigates/claude-plugins/commit/ca33968090643eae701cf5e96acaabfae2e98cbe))

## [1.1.2](https://github.com/laurigates/claude-plugins/compare/foundryvtt-plugin-v1.1.1...foundryvtt-plugin-v1.1.2) (2026-07-27)


### Code Refactoring

* **comfyui-plugin,foundryvtt-plugin:** give the gitops adoption procedure one owner ([#2153](https://github.com/laurigates/claude-plugins/issues/2153)) ([b09c500](https://github.com/laurigates/claude-plugins/commit/b09c5000fbcf1a0cc5180332fcb05fcdb316a2b8)), closes [#2137](https://github.com/laurigates/claude-plugins/issues/2137)

## [1.1.1](https://github.com/laurigates/claude-plugins/compare/foundryvtt-plugin-v1.1.0...foundryvtt-plugin-v1.1.1) (2026-07-02)


### Documentation

* replace Scalr references with the tofu-in-GitHub-Actions gitops flow ([#1907](https://github.com/laurigates/claude-plugins/issues/1907)) ([be6d80c](https://github.com/laurigates/claude-plugins/commit/be6d80cafeaf29de2ce18cebb1a67819a2f3a2b9))

## [1.1.0](https://github.com/laurigates/claude-plugins/compare/foundryvtt-plugin-v1.0.0...foundryvtt-plugin-v1.1.0) (2026-06-26)


### Features

* **foundryvtt-plugin:** add FoundryVTT module scaffold + orchestrator ([#1831](https://github.com/laurigates/claude-plugins/issues/1831)) ([bb80af0](https://github.com/laurigates/claude-plugins/commit/bb80af0462535196455106d38d426e1dd3ba1eee))
