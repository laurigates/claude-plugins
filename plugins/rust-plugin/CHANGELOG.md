# Changelog

## [4.0.0](https://github.com/laurigates/claude-plugins/compare/rust-plugin-v3.0.0...rust-plugin-v4.0.0) (2027-01-02)


### ⚠ BREAKING CHANGES

* **comfyui-plugin:** `comfyui-node-scaffold/scaffold.py` is gone. Generate a pack with cargo-generate, and audit one with `scripts/verify-pack.py <pack>`.
* **rust-plugin:** rust-plugin:rust-development is gone. Toolchain pinning is in clippy-advanced.

### Features

* **comfyui-plugin:** generate packs from a cargo-generate template ([#4311](https://github.com/laurigates/claude-plugins/issues/4311)) ([5eb4c5e](https://github.com/laurigates/claude-plugins/commit/5eb4c5e53609dca81641af51b932e3c16c4f1970))
* **rust-plugin:** remove the rust-development skill ([dcb270b](https://github.com/laurigates/claude-plugins/commit/dcb270b5211c9aec3dbb410998fe8da87bddd9af))


### Bug Fixes

* **rust-plugin:** correct the plugin content against current docs ([e4a63fe](https://github.com/laurigates/claude-plugins/commit/e4a63fe3d8f6342a2555cf7cfac1d1068781f4e3))
* **skills:** stop 34 skills failing to load, and report exec-capable grants ([#4225](https://github.com/laurigates/claude-plugins/issues/4225)) ([5533a8a](https://github.com/laurigates/claude-plugins/commit/5533a8a703338780a47ee6f5d2ff534d80d83823))

## [3.0.0](https://github.com/laurigates/claude-plugins/compare/rust-plugin-v2.0.0...rust-plugin-v3.0.0) (2027-01-02)


### ⚠ BREAKING CHANGES

* **comfyui-plugin:** `comfyui-node-scaffold/scaffold.py` is gone. Generate a pack with cargo-generate, and audit one with `scripts/verify-pack.py <pack>`.

### Features

* **comfyui-plugin:** generate packs from a cargo-generate template ([#4311](https://github.com/laurigates/claude-plugins/issues/4311)) ([5eb4c5e](https://github.com/laurigates/claude-plugins/commit/5eb4c5e53609dca81641af51b932e3c16c4f1970))

## [2.0.0](https://github.com/laurigates/claude-plugins/compare/rust-plugin-v1.10.3...rust-plugin-v2.0.0) (2026-12-31)


### ⚠ BREAKING CHANGES

* **rust-plugin:** rust-plugin:rust-development is gone. Toolchain pinning is in clippy-advanced.

### Features

* **rust-plugin:** remove the rust-development skill ([dcb270b](https://github.com/laurigates/claude-plugins/commit/dcb270b5211c9aec3dbb410998fe8da87bddd9af))

## [1.10.3](https://github.com/laurigates/claude-plugins/compare/rust-plugin-v1.10.2...rust-plugin-v1.10.3) (2026-12-24)


### Bug Fixes

* **skills:** stop 34 skills failing to load, and report exec-capable grants ([#4225](https://github.com/laurigates/claude-plugins/issues/4225)) ([5533a8a](https://github.com/laurigates/claude-plugins/commit/5533a8a703338780a47ee6f5d2ff534d80d83823))

## [1.10.2](https://github.com/laurigates/claude-plugins/compare/rust-plugin-v1.10.1...rust-plugin-v1.10.2) (2026-12-23)


### Bug Fixes

* **rust-plugin:** correct the plugin content against current docs ([e4a63fe](https://github.com/laurigates/claude-plugins/commit/e4a63fe3d8f6342a2555cf7cfac1d1068781f4e3))

## [1.10.1](https://github.com/laurigates/claude-plugins/compare/rust-plugin-v1.10.0...rust-plugin-v1.10.1) (2026-12-22)


### Bug Fixes

* **rust-plugin:** correct cargo-machete flags and ignore configuration ([06c2cb5](https://github.com/laurigates/claude-plugins/commit/06c2cb5f8494f1b4166d707b6b7f8246dd6b1b4e)), closes [#2738](https://github.com/laurigates/claude-plugins/issues/2738)
* **rust-plugin:** correct clippy lint-group priorities and clippy.toml keys ([4f4ea9c](https://github.com/laurigates/claude-plugins/commit/4f4ea9c03180c5160c77c343590c276f5453d1d7)), closes [#2738](https://github.com/laurigates/claude-plugins/issues/2738)

## [1.10.0](https://github.com/laurigates/claude-plugins/compare/rust-plugin-v1.9.1...rust-plugin-v1.10.0) (2026-12-05)


### Features

* **homebrew-plugin:** add homebrew-plugin for taps, formulas and homebrew-core eligibility ([#3986](https://github.com/laurigates/claude-plugins/issues/3986)) ([0fb4e81](https://github.com/laurigates/claude-plugins/commit/0fb4e81473c44816d9d1b73f170badf9da8cd3db))

## [1.9.1](https://github.com/laurigates/claude-plugins/compare/rust-plugin-v1.9.0...rust-plugin-v1.9.1) (2026-11-16)


### Bug Fixes

* **repo:** narrow the bare Bash grant in 221 skills and lint full-shell grants ([#3670](https://github.com/laurigates/claude-plugins/issues/3670)) ([bc95ec9](https://github.com/laurigates/claude-plugins/commit/bc95ec96842b386f5c0ce2ff3e105fd5189c97b1))

## [1.9.0](https://github.com/laurigates/claude-plugins/compare/rust-plugin-v1.8.3...rust-plugin-v1.9.0) (2026-11-07)


### Features

* **rust-plugin:** add rust-installable-cli skill ([#3461](https://github.com/laurigates/claude-plugins/issues/3461)) ([c3c7641](https://github.com/laurigates/claude-plugins/commit/c3c76419c7bf5459acd587ebadd9c716d53ea512)), closes [#3304](https://github.com/laurigates/claude-plugins/issues/3304)

## [1.8.3](https://github.com/laurigates/claude-plugins/compare/rust-plugin-v1.8.2...rust-plugin-v1.8.3) (2026-11-06)


### Bug Fixes

* **git-plugin,rust-plugin:** bring seven skill descriptions under 200 characters ([f653a3b](https://github.com/laurigates/claude-plugins/commit/f653a3b12c385d8dcbacb2f7761a5382a23b2bbb))

## [1.8.2](https://github.com/laurigates/claude-plugins/compare/rust-plugin-v1.8.1...rust-plugin-v1.8.2) (2026-11-06)


### Bug Fixes

* **skills:** unescape quotes in the remaining context find commands ([#3410](https://github.com/laurigates/claude-plugins/issues/3410)) ([ee44ac9](https://github.com/laurigates/claude-plugins/commit/ee44ac94e07a0ca87312918438df708b944f8378)), closes [#3207](https://github.com/laurigates/claude-plugins/issues/3207)

## [1.8.1](https://github.com/laurigates/claude-plugins/compare/rust-plugin-v1.8.0...rust-plugin-v1.8.1) (2026-11-04)


### Code Refactoring

* **rust-plugin:** move cargo-llvm-cov detail to REFERENCE.md ([51cf61b](https://github.com/laurigates/claude-plugins/commit/51cf61b6fcd2101544f1d8d946647351fd6e4a75))

## [1.8.0](https://github.com/laurigates/claude-plugins/compare/rust-plugin-v1.7.4...rust-plugin-v1.8.0) (2026-11-03)


### Features

* **rust-plugin:** add cargo-dist skill for release binaries ([6bc9f8c](https://github.com/laurigates/claude-plugins/commit/6bc9f8cd3a9ec5ab33b0f95047df0b2a4b17e98f)), closes [#3303](https://github.com/laurigates/claude-plugins/issues/3303)

## [1.7.4](https://github.com/laurigates/claude-plugins/compare/rust-plugin-v1.7.3...rust-plugin-v1.7.4) (2026-11-02)


### Bug Fixes

* **rust-plugin:** stop sharing a target dir when worktrees change a non-leaf crate ([6d905b0](https://github.com/laurigates/claude-plugins/commit/6d905b0ca3548cc9c6b1d60d238d597b5c7a5b99)), closes [#3351](https://github.com/laurigates/claude-plugins/issues/3351)

## [1.7.3](https://github.com/laurigates/claude-plugins/compare/rust-plugin-v1.7.2...rust-plugin-v1.7.3) (2026-10-29)


### Bug Fixes

* **rust-plugin:** pin the CI toolchain in rust-toolchain.toml instead of floating stable ([#3204](https://github.com/laurigates/claude-plugins/issues/3204)) ([19fa291](https://github.com/laurigates/claude-plugins/commit/19fa291ac2a6790946a5caf0d5c0a6c601ec566c))

## [1.7.2](https://github.com/laurigates/claude-plugins/compare/rust-plugin-v1.7.1...rust-plugin-v1.7.2) (2026-10-10)


### Documentation

* **skills:** point Context-block references at the Context anchor and lower the positional baseline ([#2973](https://github.com/laurigates/claude-plugins/issues/2973)) ([921b3be](https://github.com/laurigates/claude-plugins/commit/921b3be483a0e8f5cc709dc0369eb659b599bbeb))

## [1.7.1](https://github.com/laurigates/claude-plugins/compare/rust-plugin-v1.7.0...rust-plugin-v1.7.1) (2026-09-03)


### Bug Fixes

* **ci:** restore four scheduled-audit signals that were reporting nothing, or nonsense ([#2576](https://github.com/laurigates/claude-plugins/issues/2576)) ([de4337c](https://github.com/laurigates/claude-plugins/commit/de4337c7776ba7531cbe923fe016df78ef9b7e8c))

## [1.7.0](https://github.com/laurigates/claude-plugins/compare/rust-plugin-v1.6.0...rust-plugin-v1.7.0) (2026-07-29)


### Features

* **rust-plugin:** add cargo-generate skill and foundryvtt template pilot ([#2205](https://github.com/laurigates/claude-plugins/issues/2205)) ([ca33968](https://github.com/laurigates/claude-plugins/commit/ca33968090643eae701cf5e96acaabfae2e98cbe))

## [1.6.0](https://github.com/laurigates/claude-plugins/compare/rust-plugin-v1.5.0...rust-plugin-v1.6.0) (2026-07-03)


### Features

* **rust-plugin:** add mockito-http-mocking skill ([#1923](https://github.com/laurigates/claude-plugins/issues/1923)) ([ea01521](https://github.com/laurigates/claude-plugins/commit/ea01521d3063d313f1a5d9b0dd337be8d77ead40))

## [1.5.0](https://github.com/laurigates/claude-plugins/compare/rust-plugin-v1.4.0...rust-plugin-v1.5.0) (2026-06-29)


### Features

* **rust-plugin:** add cargo-worktree-builds skill ([#1878](https://github.com/laurigates/claude-plugins/issues/1878)) ([ae77b6f](https://github.com/laurigates/claude-plugins/commit/ae77b6f635f4f22571eeb49cb4da8257152541c8))

## [1.4.0](https://github.com/laurigates/claude-plugins/compare/rust-plugin-v1.3.4...rust-plugin-v1.4.0) (2026-06-18)


### Features

* **scripts:** context-command execution harness + sweep 122 fragile Context commands ([#1690](https://github.com/laurigates/claude-plugins/issues/1690)) ([609342f](https://github.com/laurigates/claude-plugins/commit/609342f2c5b6b5f2ee555f83dbac1f5f3dd1f93d))

## [1.3.4](https://github.com/laurigates/claude-plugins/compare/rust-plugin-v1.3.3...rust-plugin-v1.3.4) (2026-05-14)


### Code Refactoring

* **rust-plugin:** tighten skill descriptions for listing budget ([86b7f3e](https://github.com/laurigates/claude-plugins/commit/86b7f3ea4e4ed0d13f56332dcd38d2045634d70c))

## [1.3.3](https://github.com/laurigates/claude-plugins/compare/rust-plugin-v1.3.2...rust-plugin-v1.3.3) (2026-05-09)


### Documentation

* trim oversized SKILL.md descriptions across 41 plugins ([#1265](https://github.com/laurigates/claude-plugins/issues/1265)) ([e13d9f4](https://github.com/laurigates/claude-plugins/commit/e13d9f46a010559082c6d5eb61b0cb891843bf97))

## [1.3.2](https://github.com/laurigates/claude-plugins/compare/rust-plugin-v1.3.1...rust-plugin-v1.3.2) (2026-04-25)


### Documentation

* **rust-plugin:** standardise When to Use tables ([#1179](https://github.com/laurigates/claude-plugins/issues/1179)) ([8031a68](https://github.com/laurigates/claude-plugins/commit/8031a68c2d967e90e8d6bcbe2b3f58349add73ae)), closes [#1156](https://github.com/laurigates/claude-plugins/issues/1156)

## [1.3.1](https://github.com/laurigates/claude-plugins/compare/rust-plugin-v1.3.0...rust-plugin-v1.3.1) (2026-04-08)


### Bug Fixes

* **blueprint-plugin:** remove model field from skills and fix invocation syntax ([#1007](https://github.com/laurigates/claude-plugins/issues/1007)) ([42e1e5b](https://github.com/laurigates/claude-plugins/commit/42e1e5b6c73d43e5de4b27cdee16e316de44d4c0))

## [1.3.0](https://github.com/laurigates/claude-plugins/compare/rust-plugin-v1.2.4...rust-plugin-v1.3.0) (2026-02-27)


### Features

* add metadata fields to skill definitions across all plugins ([#828](https://github.com/laurigates/claude-plugins/issues/828)) ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))
* add skill invocation control via user-invocable and disable-model-invocation frontmatter ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))

## [1.2.4](https://github.com/laurigates/claude-plugins/compare/rust-plugin-v1.2.3...rust-plugin-v1.2.4) (2026-02-23)


### Bug Fixes

* remove 2&gt;/dev/null from context commands across all plugins ([#792](https://github.com/laurigates/claude-plugins/issues/792)) ([c72e67e](https://github.com/laurigates/claude-plugins/commit/c72e67ee37e809449f0e6282c48fac01363a59fd))

## [1.2.3](https://github.com/laurigates/claude-plugins/compare/rust-plugin-v1.2.2...rust-plugin-v1.2.3) (2026-02-15)


### Bug Fixes

* remove pipe/ls operators from context commands and add CI linting ([#653](https://github.com/laurigates/claude-plugins/issues/653)) ([7a01eef](https://github.com/laurigates/claude-plugins/commit/7a01eef21495ed6243277fbaa88082b7ecabc793))

## [1.2.2](https://github.com/laurigates/claude-plugins/compare/rust-plugin-v1.2.1...rust-plugin-v1.2.2) (2026-02-14)


### Code Refactoring

* extract detailed content to REFERENCE.md files ([#605](https://github.com/laurigates/claude-plugins/issues/605)) ([7efbd83](https://github.com/laurigates/claude-plugins/commit/7efbd83b9a2b1ef67be702206396ba6d8102684d))

## [1.2.1](https://github.com/laurigates/claude-plugins/compare/rust-plugin-v1.2.0...rust-plugin-v1.2.1) (2026-02-06)


### Bug Fixes

* **frontmatter:** resolve 83 validation errors across 75 files ([#434](https://github.com/laurigates/claude-plugins/issues/434)) ([5beb75e](https://github.com/laurigates/claude-plugins/commit/5beb75ed4b2cb0431d060bd7102903495c03c6c5))

## [1.2.0](https://github.com/laurigates/claude-plugins/compare/rust-plugin-v1.1.0...rust-plugin-v1.2.0) (2026-02-06)


### Features

* add agentic optimizations and improve output formats ([3a7414c](https://github.com/laurigates/claude-plugins/commit/3a7414c82bbf1e2f6c507fdf16c6a2c57346b0fb))

## [1.2.0](https://github.com/laurigates/claude-plugins/compare/rust-plugin-v1.1.0...rust-plugin-v1.2.0) (2026-02-05)


### Features

* add agentic optimizations and improve output formats ([3a7414c](https://github.com/laurigates/claude-plugins/commit/3a7414c82bbf1e2f6c507fdf16c6a2c57346b0fb))

## [1.1.0](https://github.com/laurigates/claude-plugins/compare/rust-plugin-v1.0.0...rust-plugin-v1.1.0) (2026-01-24)


### Features

* add model specification to all skills and commands ([#131](https://github.com/laurigates/claude-plugins/issues/131)) ([81f2961](https://github.com/laurigates/claude-plugins/commit/81f296155b50864b8b1687b9eb18a9c2cbb08791))

## [1.1.0](https://github.com/laurigates/claude-plugins/compare/rust-plugin-v1.0.0...rust-plugin-v1.1.0) (2026-01-23)


### Features

* add model specification to all skills and commands ([#131](https://github.com/laurigates/claude-plugins/issues/131)) ([81f2961](https://github.com/laurigates/claude-plugins/commit/81f296155b50864b8b1687b9eb18a9c2cbb08791))

## [1.1.0](https://github.com/laurigates/claude-plugins/compare/rust-plugin-v1.0.0...rust-plugin-v1.1.0) (2026-01-23)


### Features

* add model specification to all skills and commands ([#131](https://github.com/laurigates/claude-plugins/issues/131)) ([81f2961](https://github.com/laurigates/claude-plugins/commit/81f296155b50864b8b1687b9eb18a9c2cbb08791))
