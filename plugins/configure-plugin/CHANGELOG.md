# Changelog

## [2.0.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.55.4...configure-plugin-v2.0.0) (2027-01-02)


### ⚠ BREAKING CHANGES

* **configure-plugin:** the skill claude-security-settings is gone. Use

### Features

* **configure-plugin:** remove claude-security-settings ([e87e7b5](https://github.com/laurigates/claude-plugins/commit/e87e7b572dcb69956f70aacdf1d7dca0a97ddb01)), refs [#3992](https://github.com/laurigates/claude-plugins/issues/3992)


### Documentation

* **configure-plugin:** shorten configure-claude-plugins ([9492077](https://github.com/laurigates/claude-plugins/commit/9492077b771c655a2e7707451e3f8e9eeee62b6c)), refs [#3992](https://github.com/laurigates/claude-plugins/issues/3992)

## [1.55.4](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.55.3...configure-plugin-v1.55.4) (2026-12-31)


### Bug Fixes

* **configure-plugin:** skip git-ignored files in check-readme-links ([0d5fd43](https://github.com/laurigates/claude-plugins/commit/0d5fd4398aa46a467bb9514ffeb387c8988aba21)), refs [#4266](https://github.com/laurigates/claude-plugins/issues/4266)
* **configure-plugin:** sync feature-flag skills with upstream releases (a31013b025b6) ([#4290](https://github.com/laurigates/claude-plugins/issues/4290)) ([19198ca](https://github.com/laurigates/claude-plugins/commit/19198caeeee40e8906e5c19e5759fa8dd4c5662e))


### Documentation

* **configure-plugin:** describe the git file list without showing the command ([751032c](https://github.com/laurigates/claude-plugins/commit/751032c2681ff74e6a7625639d9d4c8750333683)), refs [#4266](https://github.com/laurigates/claude-plugins/issues/4266)

## [1.55.3](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.55.2...configure-plugin-v1.55.3) (2026-12-31)


### Bug Fixes

* stop routing to skills that are being removed ([db5fbf2](https://github.com/laurigates/claude-plugins/commit/db5fbf247c0f1e340f7a129e6048e7bd087bf2cd))

## [1.55.2](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.55.1...configure-plugin-v1.55.2) (2026-12-26)


### Bug Fixes

* **evaluate-plugin:** correct the model comparison and record its result ([#4254](https://github.com/laurigates/claude-plugins/issues/4254)) ([1173771](https://github.com/laurigates/claude-plugins/commit/1173771bd754dad9435d9894644d71c1f737d93b))

## [1.55.1](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.55.0...configure-plugin-v1.55.1) (2026-12-25)


### Bug Fixes

* **configure-plugin:** narrow the package-manager permission baseline ([#4239](https://github.com/laurigates/claude-plugins/issues/4239)) ([9003db2](https://github.com/laurigates/claude-plugins/commit/9003db2a4d396f949bf0ec86648666ff5a29fefe))
* **configure-plugin:** run the GO Feature Flag examples on v1.60.0 ([#4241](https://github.com/laurigates/claude-plugins/issues/4241)) ([b01773b](https://github.com/laurigates/claude-plugins/commit/b01773b47e00f5622e628c506830af35bf8d4330))
* **configure-plugin:** sync feature-flag skills with upstream releases (d00e3f178f7f) ([#4222](https://github.com/laurigates/claude-plugins/issues/4222)) ([4ed768d](https://github.com/laurigates/claude-plugins/commit/4ed768deb8d390eb09238c8695f0ea8d69da9c5d))

## [1.55.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.54.3...configure-plugin-v1.55.0) (2026-12-25)


### Features

* **adapters:** support OpenCode 2 and keep user agents on install ([#4215](https://github.com/laurigates/claude-plugins/issues/4215)) ([dbff0e1](https://github.com/laurigates/claude-plugins/commit/dbff0e11c4957e9b8db4a5620c87addf049eba37))

## [1.54.3](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.54.2...configure-plugin-v1.54.3) (2026-12-24)


### Bug Fixes

* **skills:** stop 34 skills failing to load, and report exec-capable grants ([#4225](https://github.com/laurigates/claude-plugins/issues/4225)) ([5533a8a](https://github.com/laurigates/claude-plugins/commit/5533a8a703338780a47ee6f5d2ff534d80d83823))

## [1.54.2](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.54.1...configure-plugin-v1.54.2) (2026-12-24)


### Bug Fixes

* **configure-plugin:** generate App-token steps with client-id ([#4192](https://github.com/laurigates/claude-plugins/issues/4192)) ([75a877d](https://github.com/laurigates/claude-plugins/commit/75a877d5e1a175132e7bd38b19ccc9ca9bcfcb9c))

## [1.54.1](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.54.0...configure-plugin-v1.54.1) (2026-12-23)


### Bug Fixes

* **typescript-plugin:** correct the Biome skills against the 2.6 docs ([#4159](https://github.com/laurigates/claude-plugins/issues/4159)) ([1225da7](https://github.com/laurigates/claude-plugins/commit/1225da7b1055b8939a9f4ca8aeaa9b0b2d30f6f0))

## [1.54.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.53.2...configure-plugin-v1.54.0) (2026-12-23)


### Features

* **configure-plugin:** check file-presence components with one script ([c1b0304](https://github.com/laurigates/claude-plugins/commit/c1b0304c077e45eaa8b34736cf53392f5aab2b14)), closes [#3829](https://github.com/laurigates/claude-plugins/issues/3829)


### Bug Fixes

* **configure-plugin:** match quick-check findings to the skills' own tables ([23dadc7](https://github.com/laurigates/claude-plugins/commit/23dadc760209787b68e5496ec3bedd0403fc936f)), closes [#3829](https://github.com/laurigates/claude-plugins/issues/3829)
* **hooks-plugin:** stop blocking chained git add and commit ([c97b817](https://github.com/laurigates/claude-plugins/commit/c97b817ea73469c8531297550cfaa93a69b43f6c)), closes [#4072](https://github.com/laurigates/claude-plugins/issues/4072)

## [1.53.2](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.53.1...configure-plugin-v1.53.2) (2026-12-23)


### Bug Fixes

* **configure-plugin:** correct the plugin content against current docs ([2b44cf6](https://github.com/laurigates/claude-plugins/commit/2b44cf6a7e1f64cf844ee5567be99b14cc5f80ae))

## [1.53.1](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.53.0...configure-plugin-v1.53.1) (2026-12-22)


### Bug Fixes

* **configure-plugin:** correct Justfile checks and recipes ([f9e88c6](https://github.com/laurigates/claude-plugins/commit/f9e88c67da9c1ca08c5888afedb54fedbcc34a15)), closes [#2738](https://github.com/laurigates/claude-plugins/issues/2738)
* **configure-plugin:** correct test and coverage templates that enforced nothing ([6bd2c34](https://github.com/laurigates/claude-plugins/commit/6bd2c34b6d94c957d5ff20c197a104be0c66805a)), closes [#2738](https://github.com/laurigates/claude-plugins/issues/2738)
* **configure-plugin:** correct the dead-code tool templates ([11e7f2f](https://github.com/laurigates/claude-plugins/commit/11e7f2f8dfbc3aa66de3732ab0f6d4aa94798d17)), closes [#2738](https://github.com/laurigates/claude-plugins/issues/2738)
* **configure-plugin:** fix the Makefile template colours, tabs and clean target ([e159911](https://github.com/laurigates/claude-plugins/commit/e15991155d194a61aaf7237aee0f5200e4825367)), closes [#2738](https://github.com/laurigates/claude-plugins/issues/2738)
* **configure-plugin:** make the documentation checks fail on problems ([2a3d260](https://github.com/laurigates/claude-plugins/commit/2a3d26007aaa551ca3b612608480d603f6b2d453)), closes [#2738](https://github.com/laurigates/claude-plugins/issues/2738)
* **configure-plugin:** rebuild the cache-busting templates for Next.js 16 and Vite 8 ([7f9d6cc](https://github.com/laurigates/claude-plugins/commit/7f9d6cc44603bf1dfec955cad4ff17a4ac7acccf)), closes [#2738](https://github.com/laurigates/claude-plugins/issues/2738)
* **configure-plugin:** repair the integration-test templates ([1dce4e7](https://github.com/laurigates/claude-plugins/commit/1dce4e7ca970f60ce1eca4bb17e216b6e4178777)), closes [#2738](https://github.com/laurigates/claude-plugins/issues/2738)
* **configure-plugin:** replace invented pytest-memray options ([5eb9536](https://github.com/laurigates/claude-plugins/commit/5eb9536e26a79df67e39fbe90b3d6d19c308c88b)), closes [#2738](https://github.com/laurigates/claude-plugins/issues/2738)
* **configure-plugin:** replace superseded VS Code extensions and settings ([efb59b7](https://github.com/laurigates/claude-plugins/commit/efb59b726cf8874002c9aa1d0c6e7cf7354ce245)), closes [#2738](https://github.com/laurigates/claude-plugins/issues/2738)
* **configure-plugin:** rewrite the contract-test templates for current Pact, Zod and OpenAPI tools ([503710d](https://github.com/laurigates/claude-plugins/commit/503710d3c8397f66dfab1498831fd43167b71eac)), closes [#2738](https://github.com/laurigates/claude-plugins/issues/2738)
* **configure-plugin:** update the linting templates and ESLint migration to Biome 2 ([a77473c](https://github.com/laurigates/claude-plugins/commit/a77473c3bef9707b9be713e210a66f8388d4d619)), closes [#2738](https://github.com/laurigates/claude-plugins/issues/2738)
* **git-plugin:** scan for secrets after staging, not before ([75431dc](https://github.com/laurigates/claude-plugins/commit/75431dcdb061ac00d70482fb13a9c863f875aed2)), closes [#2738](https://github.com/laurigates/claude-plugins/issues/2738)
* **skills:** match the tool grants to the corrected examples ([2c4c791](https://github.com/laurigates/claude-plugins/commit/2c4c791772c27f7913dd9ec163b1d887a1bc5ef1)), closes [#2738](https://github.com/laurigates/claude-plugins/issues/2738)
* **typescript-plugin:** update Sentry setup for SDK v11 ([4cae2ad](https://github.com/laurigates/claude-plugins/commit/4cae2adf0a2882a38371c064d1005361ce2e24b7)), closes [#2738](https://github.com/laurigates/claude-plugins/issues/2738)


### Documentation

* **configure-plugin:** refresh the README badge examples ([6676b00](https://github.com/laurigates/claude-plugins/commit/6676b00c1b9bf6a8c65005232d8a317617cd46e4)), closes [#2738](https://github.com/laurigates/claude-plugins/issues/2738)

## [1.53.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.52.0...configure-plugin-v1.53.0) (2026-12-19)


### Features

* **configure-plugin:** track per-component check dates and project plugins in the drift probe ([#4107](https://github.com/laurigates/claude-plugins/issues/4107)) ([0e86299](https://github.com/laurigates/claude-plugins/commit/0e862993356e81f251a8a7dfb9798de784dde377))

## [1.52.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.51.1...configure-plugin-v1.52.0) (2026-12-16)


### Features

* **configure-plugin:** configure-gitignore adds an OS-metadata block with .DS_Store ([#4095](https://github.com/laurigates/claude-plugins/issues/4095)) ([b515353](https://github.com/laurigates/claude-plugins/commit/b51535322b3bd2a8b7b397b3fc988d72ab308091))

## [1.51.1](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.51.0...configure-plugin-v1.51.1) (2026-12-14)


### Bug Fixes

* **configure-plugin:** forward "$@" and make help optional in configure-justfile ([734f5e3](https://github.com/laurigates/claude-plugins/commit/734f5e31d062d476e4d016d1cfa5da5ac0f66c5f))

## [1.51.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.50.0...configure-plugin-v1.51.0) (2026-12-14)


### Features

* **testing-plugin:** add contract-fixture-mirror skill and cross-repo Pact flow ([#4064](https://github.com/laurigates/claude-plugins/issues/4064)) ([f807ea6](https://github.com/laurigates/claude-plugins/commit/f807ea6e2aca518f04d3e5f8517e1413ed538a00))

## [1.50.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.49.1...configure-plugin-v1.50.0) (2026-12-14)


### Features

* **configure-plugin:** stage the canonical test workflow by pyramid tier ([#4066](https://github.com/laurigates/claude-plugins/issues/4066)) ([765e5cd](https://github.com/laurigates/claude-plugins/commit/765e5cda39e32935abadde40e2a36b3b427a7576))


### Bug Fixes

* **configure-plugin:** drop five false positives in configure checks ([#4052](https://github.com/laurigates/claude-plugins/issues/4052)) ([03d6443](https://github.com/laurigates/claude-plugins/commit/03d6443180220343d30ecf98c41d89b0a47fc963))
* **configure-plugin:** launch pal without fnox when no provider key is declared ([#4075](https://github.com/laurigates/claude-plugins/issues/4075)) ([31d4941](https://github.com/laurigates/claude-plugins/commit/31d49415b927c1d9cfc593c56e8be0afd47df90c))
* **testing-plugin:** resolve stale agent refs, push tests down in tier selection ([#4062](https://github.com/laurigates/claude-plugins/issues/4062)) ([e167213](https://github.com/laurigates/claude-plugins/commit/e1672131d5bad451e9b7a2da67ed7f9b9f8c75e3))

## [1.49.1](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.49.0...configure-plugin-v1.49.1) (2026-12-13)


### Bug Fixes

* **configure-plugin:** sync feature-flag skills with upstream releases (6db102732166) ([#4042](https://github.com/laurigates/claude-plugins/issues/4042)) ([d509d4b](https://github.com/laurigates/claude-plugins/commit/d509d4b00238555f73f562928a2f0fbee48b7c4c))

## [1.49.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.48.1...configure-plugin-v1.49.0) (2026-12-12)


### Features

* **configure-plugin:** add blueprint format version to the repo baseline ([#4048](https://github.com/laurigates/claude-plugins/issues/4048)) ([150b9db](https://github.com/laurigates/claude-plugins/commit/150b9dbcd6f1937358583a9b0a4e2cc6ecccf94f))

## [1.48.1](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.48.0...configure-plugin-v1.48.1) (2026-12-05)


### Bug Fixes

* issue convergence round 2 (changelog reviews, verifier rollups, blueprint, configure, grants) ([#3983](https://github.com/laurigates/claude-plugins/issues/3983)) ([b4eb15b](https://github.com/laurigates/claude-plugins/commit/b4eb15b425ce1b60fdef1a1c941eef38789b06e5))

## [1.48.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.47.1...configure-plugin-v1.48.0) (2026-12-04)


### Features

* **configure-plugin:** check and fix the uv.lock updater in configure-release-please ([7998c85](https://github.com/laurigates/claude-plugins/commit/7998c85b2f9fe4bbd010785af59cf2d0e9c2f9b6))

## [1.47.1](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.47.0...configure-plugin-v1.47.1) (2026-12-04)


### Bug Fixes

* **configure-plugin:** standards version mismatch warning, cache-busting types and fan-out gate ([#3971](https://github.com/laurigates/claude-plugins/issues/3971)) ([5898fcd](https://github.com/laurigates/claude-plugins/commit/5898fcd79ee96d37e19fba8ee0fe90cf225d729d))

## [1.47.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.46.3...configure-plugin-v1.47.0) (2026-12-03)


### Features

* **configure-plugin:** launch the policy pal entry through fnox instead of ${VAR} keys ([b6c0298](https://github.com/laurigates/claude-plugins/commit/b6c0298a82511a29f9881ab5d923ddc6841b7003)), closes [#3797](https://github.com/laurigates/claude-plugins/issues/3797)


### Bug Fixes

* **configure-plugin:** correct four detector and loader false results seen on a Django repo ([f97f0c9](https://github.com/laurigates/claude-plugins/commit/f97f0c9b2775220e7d56ec6abad227c8347b1093)), closes [#3873](https://github.com/laurigates/claude-plugins/issues/3873)

## [1.46.3](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.46.2...configure-plugin-v1.46.3) (2026-12-02)


### Bug Fixes

* **configure-plugin:** sync feature-flag skills with upstream releases (cb3cbe9ceac5) ([#3965](https://github.com/laurigates/claude-plugins/issues/3965)) ([5c3a1e5](https://github.com/laurigates/claude-plugins/commit/5c3a1e52330a94b4d95b5b94dd4982261c4840b3))

## [1.46.2](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.46.1...configure-plugin-v1.46.2) (2026-12-02)


### Bug Fixes

* **configure-plugin:** review configure-repo against the claude.yml effort default ([#3964](https://github.com/laurigates/claude-plugins/issues/3964)) ([e343580](https://github.com/laurigates/claude-plugins/commit/e3435806246c49f0c7f0668b3f24d42168ee237c)), closes [#3944](https://github.com/laurigates/claude-plugins/issues/3944)

## [1.46.1](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.46.0...configure-plugin-v1.46.1) (2026-12-02)


### Bug Fixes

* **configure-plugin:** correct GO Feature Flag and OpenFeature skill facts ([#3945](https://github.com/laurigates/claude-plugins/issues/3945)) ([09b1c17](https://github.com/laurigates/claude-plugins/commit/09b1c17734f490c5d4df1f9f07938711dc8108a0))

## [1.46.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.45.0...configure-plugin-v1.46.0) (2026-11-30)


### Features

* **configure-plugin:** typescript project type, more relevance fixtures, effort low in workflow templates ([#3905](https://github.com/laurigates/claude-plugins/issues/3905)) ([3168683](https://github.com/laurigates/claude-plugins/commit/316868392c54761bba6e06453e6f8299ca4bdb30))

## [1.45.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.44.2...configure-plugin-v1.45.0) (2026-11-28)


### Features

* **configure-plugin:** report stacks one directory down as candidate stacks ([7bbc06f](https://github.com/laurigates/claude-plugins/commit/7bbc06f7761437dfb7be80f835265af7c8fb7813)), closes [#3728](https://github.com/laurigates/claude-plugins/issues/3728)


### Bug Fixes

* **configure-plugin:** choose the review workflow layout by probing &lt;owner&gt;/.github ([643f003](https://github.com/laurigates/claude-plugins/commit/643f003fb0a79f116b85d0e8dfe8704171786ad6)), closes [#3536](https://github.com/laurigates/claude-plugins/issues/3536)
* **configure-plugin:** resolve CI failure in Plugin: PR checks ([3fef44a](https://github.com/laurigates/claude-plugins/commit/3fef44a549159bb36b1daae763bba6f4ba18b912))


### Documentation

* **configure-plugin:** correct the auto-mode claim and the reusable-workflow gotcha ([8315afd](https://github.com/laurigates/claude-plugins/commit/8315afdfe8bb8feff2f05ef425de32a8fdfcccf8)), closes [#3536](https://github.com/laurigates/claude-plugins/issues/3536)

## [1.44.2](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.44.1...configure-plugin-v1.44.2) (2026-11-26)


### Documentation

* inject workstation secrets per command instead of exporting them ([#3862](https://github.com/laurigates/claude-plugins/issues/3862)) ([30f6b89](https://github.com/laurigates/claude-plugins/commit/30f6b89ebef673a90b0316d0429d6279c5296834))

## [1.44.1](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.44.0...configure-plugin-v1.44.1) (2026-11-25)


### Bug Fixes

* **configure-plugin:** launch PAL as palaver-mcp-server ([#3825](https://github.com/laurigates/claude-plugins/issues/3825)) ([82ef769](https://github.com/laurigates/claude-plugins/commit/82ef7690b2e7fade05ee0afe8104aaef1aa7859a))

## [1.44.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.43.13...configure-plugin-v1.44.0) (2026-11-25)


### Features

* **configure-plugin:** rank configure-all components by relevance, fix sibling templates ([#3820](https://github.com/laurigates/claude-plugins/issues/3820)) ([0358f4f](https://github.com/laurigates/claude-plugins/commit/0358f4f035fdf7123609825e5ed96b9a57a86750))

## [1.43.13](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.43.12...configure-plugin-v1.43.13) (2026-11-25)


### Documentation

* **rules:** drop the ignored :ask suffix from allowed-tools guidance ([135d89d](https://github.com/laurigates/claude-plugins/commit/135d89d8c0d839a09db6ddb1d76d073c063c0cce)), closes [#3583](https://github.com/laurigates/claude-plugins/issues/3583)

## [1.43.12](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.43.11...configure-plugin-v1.43.12) (2026-11-20)


### Bug Fixes

* **configure-plugin:** skip bot-authored PRs in the review workflow template ([#3735](https://github.com/laurigates/claude-plugins/issues/3735)) ([b15f761](https://github.com/laurigates/claude-plugins/commit/b15f761ffac8cb3ac1013b775880912dadf3b31e)), closes [#3726](https://github.com/laurigates/claude-plugins/issues/3726)

## [1.43.11](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.43.10...configure-plugin-v1.43.11) (2026-11-16)


### Bug Fixes

* **repo:** narrow the bare Bash grant in 221 skills and lint full-shell grants ([#3670](https://github.com/laurigates/claude-plugins/issues/3670)) ([bc95ec9](https://github.com/laurigates/claude-plugins/commit/bc95ec96842b386f5c0ce2ff3e105fd5189c97b1))

## [1.43.10](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.43.9...configure-plugin-v1.43.10) (2026-11-15)


### Bug Fixes

* **repo:** drop command substitutions that void bundled-script grants and guard them marketplace-wide ([#3663](https://github.com/laurigates/claude-plugins/issues/3663)) ([7b76407](https://github.com/laurigates/claude-plugins/commit/7b7640740c4dba42bb4e491f7ca44f1df8b1f720))

## [1.43.9](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.43.8...configure-plugin-v1.43.9) (2026-11-14)


### Bug Fixes

* **repo:** take maintainer-specific paths and owners in shipped skills from context ([#3656](https://github.com/laurigates/claude-plugins/issues/3656)) ([5f547a1](https://github.com/laurigates/claude-plugins/commit/5f547a1e00fcf7ec31dcea25fcfc1fdd5db02976))

## [1.43.8](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.43.7...configure-plugin-v1.43.8) (2026-11-14)


### Bug Fixes

* **testing-plugin,blueprint-plugin,configure-plugin:** add the meta fields bundled workflow templates lacked ([2cfaa15](https://github.com/laurigates/claude-plugins/commit/2cfaa15e81a128f128db2671431a6a9723028a28))

## [1.43.7](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.43.6...configure-plugin-v1.43.7) (2026-11-13)


### Bug Fixes

* **health-plugin:** script check 1e, trim health-check, and fix its voided script grants ([#3634](https://github.com/laurigates/claude-plugins/issues/3634)) ([0dbf67d](https://github.com/laurigates/claude-plugins/commit/0dbf67d8afcdb8b4cc8c0a161eaec4fb1c3575d7))

## [1.43.6](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.43.5...configure-plugin-v1.43.6) (2026-11-11)


### Bug Fixes

* **configure-plugin:** correct claude-security-settings hierarchy and Bash grant ([db54885](https://github.com/laurigates/claude-plugins/commit/db548852ea94764bbdde011155150b6c79ad0b94)), closes [#3572](https://github.com/laurigates/claude-plugins/issues/3572)

## [1.43.5](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.43.4...configure-plugin-v1.43.5) (2026-11-11)


### Documentation

* **configure-plugin:** upgrade Debian packages when a Trivy gate flags a fixed CVE ([#3598](https://github.com/laurigates/claude-plugins/issues/3598)) ([1b58fda](https://github.com/laurigates/claude-plugins/commit/1b58fda8273815824e73e69dd4949dd1fbfd891a))

## [1.43.4](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.43.3...configure-plugin-v1.43.4) (2026-11-10)


### Documentation

* **skills:** cite /health:check scopes instead of hidden health skills ([26c7807](https://github.com/laurigates/claude-plugins/commit/26c7807e4f01df6794aa3bcd3bb58bb77d47c6b0))

## [1.43.3](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.43.2...configure-plugin-v1.43.3) (2026-11-10)


### Documentation

* **kubernetes-plugin:** check the audit log before removing an on-demand component ([#3541](https://github.com/laurigates/claude-plugins/issues/3541)) ([64da184](https://github.com/laurigates/claude-plugins/commit/64da1849d42492abb16ba67b94383471a7b7918d))

## [1.43.2](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.43.1...configure-plugin-v1.43.2) (2026-11-07)


### Bug Fixes

* **health-plugin:** config-drift dates content changes, not renames ([#3455](https://github.com/laurigates/claude-plugins/issues/3455)) ([da439c8](https://github.com/laurigates/claude-plugins/commit/da439c883bdc163ee2101f7b70a07603dce33897))

## [1.43.1](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.43.0...configure-plugin-v1.43.1) (2026-11-07)


### Bug Fixes

* **skills:** match Context probes with -path and repair Claude workflow templates ([#3454](https://github.com/laurigates/claude-plugins/issues/3454)) ([6dad0a9](https://github.com/laurigates/claude-plugins/commit/6dad0a9a686de0f1386093a6d86d88b90fb74691))

## [1.43.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.42.2...configure-plugin-v1.43.0) (2026-11-06)


### Features

* **configure-plugin:** make the slim README with docs/ pages the configure-readme default ([#3420](https://github.com/laurigates/claude-plugins/issues/3420)) ([67bea78](https://github.com/laurigates/claude-plugins/commit/67bea78f399efc10b9465bb0867ccc00f1b2da09)), closes [#3307](https://github.com/laurigates/claude-plugins/issues/3307)

## [1.42.2](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.42.1...configure-plugin-v1.42.2) (2026-11-03)


### Documentation

* **configure-plugin:** point configure-gitattributes at git-merge-driver ([6fc088d](https://github.com/laurigates/claude-plugins/commit/6fc088d5e7c09ec4bec96f009703e0e7fbc6f850))

## [1.42.1](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.42.0...configure-plugin-v1.42.1) (2026-11-03)


### Bug Fixes

* **configure-plugin:** unescape quotes in context find commands ([#3392](https://github.com/laurigates/claude-plugins/issues/3392)) ([5d950aa](https://github.com/laurigates/claude-plugins/commit/5d950aa11ebede9e168c1bad0f5b14008aac334c))

## [1.42.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.41.1...configure-plugin-v1.42.0) (2026-11-02)


### Features

* **configure-plugin:** add configure-completions standard ([#3316](https://github.com/laurigates/claude-plugins/issues/3316)) ([e993740](https://github.com/laurigates/claude-plugins/commit/e99374083e5f46e1fd7472fa4705e2ec40191e2b))
* **configure-plugin:** add machine-readable repo baseline policy and validator ([#3319](https://github.com/laurigates/claude-plugins/issues/3319)) ([8859ee4](https://github.com/laurigates/claude-plugins/commit/8859ee43baffe415cdc6cadf81b23a6427372cce))
* **health-plugin:** flag project-scope plugin installs that lag user scope ([e5e26a2](https://github.com/laurigates/claude-plugins/commit/e5e26a2c3f6aa38897dd0b7eba0aed05e1e5000f)), closes [#3220](https://github.com/laurigates/claude-plugins/issues/3220)


### Bug Fixes

* **configure-plugin:** pin the rustdoc Pages example toolchain instead of floating stable ([#3349](https://github.com/laurigates/claude-plugins/issues/3349)) ([39a0eb9](https://github.com/laurigates/claude-plugins/commit/39a0eb9d648397862fcac12064841460f49f9f62))
* **configure-plugin:** set initial-version when bootstrapping a release-please manifest ([2cb3f84](https://github.com/laurigates/claude-plugins/commit/2cb3f84826cc7b27d7cad31345670ecf0a6b7e7a)), closes [#3301](https://github.com/laurigates/claude-plugins/issues/3301)

## [1.41.1](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.41.0...configure-plugin-v1.41.1) (2026-10-29)


### Bug Fixes

* **configure-plugin:** report a zero-rule .gitleaks.toml as inert secret detection ([#3197](https://github.com/laurigates/claude-plugins/issues/3197)) ([8216b76](https://github.com/laurigates/claude-plugins/commit/8216b76e312a8b0d74f697d3d5983bd5453695b1))

## [1.41.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.40.2...configure-plugin-v1.41.0) (2026-10-26)


### Features

* **configure-plugin:** add merge-method caller to configure-reusable-workflows ([b2fad50](https://github.com/laurigates/claude-plugins/commit/b2fad507246a2e41059cd6369ec4a2c85dfb2083))

## [1.40.2](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.40.1...configure-plugin-v1.40.2) (2026-10-22)


### Documentation

* **rules:** apply the Claude Code 2.1.296–2.1.303 changelog follow-ups ([#3162](https://github.com/laurigates/claude-plugins/issues/3162)) ([d7ed199](https://github.com/laurigates/claude-plugins/commit/d7ed1997facacc4d2d64c1346d989c1da14e57cc)), closes [#3130](https://github.com/laurigates/claude-plugins/issues/3130)

## [1.40.1](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.40.0...configure-plugin-v1.40.1) (2026-10-20)


### Bug Fixes

* **configure-plugin:** key the marketplace as laurigates-claude-plugins ([#3132](https://github.com/laurigates/claude-plugins/issues/3132)) ([57f96da](https://github.com/laurigates/claude-plugins/commit/57f96da5b1f9496952e1a6d3518c0738782c56d8))

## [1.40.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.39.3...configure-plugin-v1.40.0) (2026-10-18)


### Features

* **configure-plugin:** adopt release-please-action v5, scope the Renovate runner requirement, and emit default_stages ([#2985](https://github.com/laurigates/claude-plugins/issues/2985)) ([82ce48a](https://github.com/laurigates/claude-plugins/commit/82ce48a69f940ef4d252e096b05c89e4fe38f73f))
* **health-plugin:** audit history.jsonl and cleanupPeriodDays retention ([#2958](https://github.com/laurigates/claude-plugins/issues/2958)) ([fd73bdd](https://github.com/laurigates/claude-plugins/commit/fd73bddf9b8b7b6fa7714eddff8914bef227642f))
* **pi:** document the pi extension triad and probe pi-mcp-adapter in pi-adapter-check ([#2799](https://github.com/laurigates/claude-plugins/issues/2799)) ([2ecdd7a](https://github.com/laurigates/claude-plugins/commit/2ecdd7aca8e2d0431246388237ce4f5cd799f272))
* promote licence-position and workflow-scale rules to skills ([#2860](https://github.com/laurigates/claude-plugins/issues/2860)) ([a6ec7d0](https://github.com/laurigates/claude-plugins/commit/a6ec7d0caefff29b6f46cc76e1c3f5bba064b5c6))
* **scripts:** resolve every plugin:skill citation against disk ([#2627](https://github.com/laurigates/claude-plugins/issues/2627)) ([3d2747f](https://github.com/laurigates/claude-plugins/commit/3d2747f563c2465d20dd62e2cd92a44d3e6c253a))


### Bug Fixes

* **agent-patterns-plugin:** MCP and tool-result facts from Claude Code 2.1.284–2.1.296 ([#3076](https://github.com/laurigates/claude-plugins/issues/3076)) ([453c300](https://github.com/laurigates/claude-plugins/commit/453c300dfbb383d9df6c57bd67053d82abf252fc))
* **configure-plugin:** accept bun.lock alongside legacy bun.lockb ([#2501](https://github.com/laurigates/claude-plugins/issues/2501)) ([0496a7e](https://github.com/laurigates/claude-plugins/commit/0496a7eff6a4a3c39d698bd1af6fbad1efd77bcc)), closes [#2496](https://github.com/laurigates/claude-plugins/issues/2496)
* **configure-plugin:** audit what `just --list` renders, not whether a comment exists ([#2617](https://github.com/laurigates/claude-plugins/issues/2617)) ([b6edb62](https://github.com/laurigates/claude-plugins/commit/b6edb62d129f5d6b4f6d3643af268e1e64b61ae1))
* **configure-plugin:** detect biome check and one level of script indirection for CI_FORMAT ([#2503](https://github.com/laurigates/claude-plugins/issues/2503)) ([b93f041](https://github.com/laurigates/claude-plugins/commit/b93f041dffe6c3019c740452097f3208a4a06c01))
* **configure-plugin:** detect biome check/ci and one hop of script indirection ([b93f041](https://github.com/laurigates/claude-plugins/commit/b93f041dffe6c3019c740452097f3208a4a06c01)), closes [#2497](https://github.com/laurigates/claude-plugins/issues/2497)
* **configure-plugin:** drop Vitest coverage.all, pin the denominator with include ([#2844](https://github.com/laurigates/claude-plugins/issues/2844)) ([0709e3b](https://github.com/laurigates/claude-plugins/commit/0709e3bef1af0c0987038fc05b17fcff41089e5d))
* **configure-plugin:** gate the missing-CodeQL warning on whether CodeQL can run ([#2593](https://github.com/laurigates/claude-plugins/issues/2593)) ([0e55c25](https://github.com/laurigates/claude-plugins/commit/0e55c25cce399fc2df725098f94658ea3a473d76)), closes [#2498](https://github.com/laurigates/claude-plugins/issues/2498)
* **configure-plugin:** treat Renovate as satisfying the dependency layer ([#2510](https://github.com/laurigates/claude-plugins/issues/2510)) ([9d97471](https://github.com/laurigates/claude-plugins/commit/9d9747184df73214930c37a2ae4973049db7edcf)), closes [#2495](https://github.com/laurigates/claude-plugins/issues/2495)
* **hooks-plugin,blueprint-plugin,configure-plugin,evaluate-plugin,git-plugin,health-plugin,taskwarrior-plugin:** find drift-protocol.sh in the versioned plugin cache ([#2997](https://github.com/laurigates/claude-plugins/issues/2997)) ([45f8cf5](https://github.com/laurigates/claude-plugins/commit/45f8cf5534c8e00e5baadabb5c5f6fa5ec714206))
* **hooks-plugin:** hook timeouts are seconds, not milliseconds ([#3088](https://github.com/laurigates/claude-plugins/issues/3088)) ([64d7fab](https://github.com/laurigates/claude-plugins/commit/64d7fab1ee5205e3f3fb0bedcd234b60e06527ae))
* **hooks-plugin:** replace workflow-scale estimator with a count-or-ask rule ([#2831](https://github.com/laurigates/claude-plugins/issues/2831)) ([4b934fa](https://github.com/laurigates/claude-plugins/commit/4b934fae9b23416182e5d46cbc7aad376091956f))
* **plugins:** adapt rules, skills, agents, and guards for Claude Fable 5.1 ([#2561](https://github.com/laurigates/claude-plugins/issues/2561)) ([b9e1101](https://github.com/laurigates/claude-plugins/commit/b9e11016b20c42b0ff95c5fef57e98584a4e7c07))
* **plugins:** quote CLAUDE_PLUGIN_ROOT in hook commands; apply 2.1.279-2.1.283 changelog review ([#2854](https://github.com/laurigates/claude-plugins/issues/2854)) ([3e15bf9](https://github.com/laurigates/claude-plugins/commit/3e15bf961986c0f475785fbac9b777d4f6ec4995))
* **project-plugin:** catch bare tool removals and retire TaskOutput ([#2752](https://github.com/laurigates/claude-plugins/issues/2752)) ([2e07766](https://github.com/laurigates/claude-plugins/commit/2e07766617d92e8955e9939014e949836b6356ba))
* **scripts:** sweep printf|echo "$var" | grep -q from every pipefail suite and widen lint Check 6 ([#2996](https://github.com/laurigates/claude-plugins/issues/2996)) ([32f124d](https://github.com/laurigates/claude-plugins/commit/32f124d41f428967305ef6beb564fd8ebc1f3279))
* **skills:** fix nine defects from the Haiku 5.5 re-evaluation ([#3057](https://github.com/laurigates/claude-plugins/issues/3057)) ([05ccdc1](https://github.com/laurigates/claude-plugins/commit/05ccdc1f98a55607a1c4ee334310b9283ae65b8a)), closes [#3018](https://github.com/laurigates/claude-plugins/issues/3018)
* **skills:** point at anchors, not directions — ratchet + reference-file guard ([#2941](https://github.com/laurigates/claude-plugins/issues/2941)) ([47b65fa](https://github.com/laurigates/claude-plugins/commit/47b65faf0fd141ca5dff9cf435717196e385b115))
* **skills:** resolve slash commands and read references/ sidecars in content guards ([#2945](https://github.com/laurigates/claude-plugins/issues/2945)) ([3057350](https://github.com/laurigates/claude-plugins/commit/305735016549ce5c66f5b4b9803c61bfec46ec75))


### Performance

* **skills:** allow Haiku 5.5 within measured limits and run mechanical skills on it ([#3019](https://github.com/laurigates/claude-plugins/issues/3019)) ([21a20f2](https://github.com/laurigates/claude-plugins/commit/21a20f2c8157bdc22ed9ed2d9fb608c9d9136230))


### Code Refactoring

* **configure-plugin:** disambiguate the workflow skill descriptions (cluster 5) ([#2800](https://github.com/laurigates/claude-plugins/issues/2800)) ([99f5e6e](https://github.com/laurigates/claude-plugins/commit/99f5e6eb26b1c3c96b31331cc0484c5bb8c2e000)), closes [#2244](https://github.com/laurigates/claude-plugins/issues/2244)
* **configure-plugin:** split oversized skill bodies into references/ ([#2896](https://github.com/laurigates/claude-plugins/issues/2896)) ([b05a664](https://github.com/laurigates/claude-plugins/commit/b05a664ba6212aa7f9c0b9d40fd67f3bbd4e95ed))
* **health-plugin:** disambiguate the health-check and skill-audit descriptions ([#2801](https://github.com/laurigates/claude-plugins/issues/2801)) ([2276e82](https://github.com/laurigates/claude-plugins/commit/2276e82912efebdb2e535418603108911ed4b4ee)), closes [#2244](https://github.com/laurigates/claude-plugins/issues/2244)
* **skills:** disambiguate cluster-6 skill descriptions ([#2401](https://github.com/laurigates/claude-plugins/issues/2401)) ([08aee60](https://github.com/laurigates/claude-plugins/commit/08aee609a6308f4e53692229ea1177f69800c5ea)), closes [#2244](https://github.com/laurigates/claude-plugins/issues/2244)
* **skills:** disambiguate the lint-run and lint-setup skill descriptions (cluster 2) ([#2796](https://github.com/laurigates/claude-plugins/issues/2796)) ([cf92f1c](https://github.com/laurigates/claude-plugins/commit/cf92f1c80410fa66023350a8c0597da45db0a838))


### Documentation

* **configure-plugin:** add Agentic Optimizations table to go-feature-flag ([#2905](https://github.com/laurigates/claude-plugins/issues/2905)) ([18fbeb0](https://github.com/laurigates/claude-plugins/commit/18fbeb09b7998ef9da6b1a24371a884ed9e9bb79)), closes [#2894](https://github.com/laurigates/claude-plugins/issues/2894)
* **configure-plugin:** document .worktreeinclude scope and pattern caveats ([#2894](https://github.com/laurigates/claude-plugins/issues/2894)) ([ef7e0c5](https://github.com/laurigates/claude-plugins/commit/ef7e0c56134cfd879bf4c87d4792398a658afafd))
* **configure-plugin:** release-please under GitHub immutable releases ([#2846](https://github.com/laurigates/claude-plugins/issues/2846)) ([0f19c19](https://github.com/laurigates/claude-plugins/commit/0f19c19b22a15bf1334783a5427978475b9e33b4))
* **skills:** point Context-block references at the Context anchor and lower the positional baseline ([#2973](https://github.com/laurigates/claude-plugins/issues/2973)) ([921b3be](https://github.com/laurigates/claude-plugins/commit/921b3be483a0e8f5cc709dc0369eb659b599bbeb))

## [1.39.3](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.39.2...configure-plugin-v1.39.3) (2026-10-18)


### Bug Fixes

* **hooks-plugin:** hook timeouts are seconds, not milliseconds ([#3088](https://github.com/laurigates/claude-plugins/issues/3088)) ([64d7fab](https://github.com/laurigates/claude-plugins/commit/64d7fab1ee5205e3f3fb0bedcd234b60e06527ae))

## [1.39.2](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.39.1...configure-plugin-v1.39.2) (2026-10-13)


### Bug Fixes

* **agent-patterns-plugin:** MCP and tool-result facts from Claude Code 2.1.284–2.1.296 ([#3076](https://github.com/laurigates/claude-plugins/issues/3076)) ([453c300](https://github.com/laurigates/claude-plugins/commit/453c300dfbb383d9df6c57bd67053d82abf252fc))

## [1.39.1](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.39.0...configure-plugin-v1.39.1) (2026-10-12)


### Bug Fixes

* **skills:** fix nine defects from the Haiku 5.5 re-evaluation ([#3057](https://github.com/laurigates/claude-plugins/issues/3057)) ([05ccdc1](https://github.com/laurigates/claude-plugins/commit/05ccdc1f98a55607a1c4ee334310b9283ae65b8a)), closes [#3018](https://github.com/laurigates/claude-plugins/issues/3018)

## [1.39.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.38.3...configure-plugin-v1.39.0) (2026-10-10)


### Features

* **configure-plugin:** adopt release-please-action v5, scope the Renovate runner requirement, and emit default_stages ([#2985](https://github.com/laurigates/claude-plugins/issues/2985)) ([82ce48a](https://github.com/laurigates/claude-plugins/commit/82ce48a69f940ef4d252e096b05c89e4fe38f73f))

## [1.38.3](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.38.2...configure-plugin-v1.38.3) (2026-10-10)


### Performance

* **skills:** allow Haiku 5.5 within measured limits and run mechanical skills on it ([#3019](https://github.com/laurigates/claude-plugins/issues/3019)) ([21a20f2](https://github.com/laurigates/claude-plugins/commit/21a20f2c8157bdc22ed9ed2d9fb608c9d9136230))


### Documentation

* **skills:** point Context-block references at the Context anchor and lower the positional baseline ([#2973](https://github.com/laurigates/claude-plugins/issues/2973)) ([921b3be](https://github.com/laurigates/claude-plugins/commit/921b3be483a0e8f5cc709dc0369eb659b599bbeb))

## [1.38.2](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.38.1...configure-plugin-v1.38.2) (2026-10-10)


### Bug Fixes

* **scripts:** sweep printf|echo "$var" | grep -q from every pipefail suite and widen lint Check 6 ([#2996](https://github.com/laurigates/claude-plugins/issues/2996)) ([32f124d](https://github.com/laurigates/claude-plugins/commit/32f124d41f428967305ef6beb564fd8ebc1f3279))

## [1.38.1](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.38.0...configure-plugin-v1.38.1) (2026-10-09)


### Bug Fixes

* **hooks-plugin,blueprint-plugin,configure-plugin,evaluate-plugin,git-plugin,health-plugin,taskwarrior-plugin:** find drift-protocol.sh in the versioned plugin cache ([#2997](https://github.com/laurigates/claude-plugins/issues/2997)) ([45f8cf5](https://github.com/laurigates/claude-plugins/commit/45f8cf5534c8e00e5baadabb5c5f6fa5ec714206))

## [1.38.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.37.5...configure-plugin-v1.38.0) (2026-10-08)


### Features

* **health-plugin:** audit history.jsonl and cleanupPeriodDays retention ([#2958](https://github.com/laurigates/claude-plugins/issues/2958)) ([fd73bdd](https://github.com/laurigates/claude-plugins/commit/fd73bddf9b8b7b6fa7714eddff8914bef227642f))

## [1.37.5](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.37.4...configure-plugin-v1.37.5) (2026-10-07)


### Bug Fixes

* **skills:** resolve slash commands and read references/ sidecars in content guards ([#2945](https://github.com/laurigates/claude-plugins/issues/2945)) ([3057350](https://github.com/laurigates/claude-plugins/commit/305735016549ce5c66f5b4b9803c61bfec46ec75))

## [1.37.4](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.37.3...configure-plugin-v1.37.4) (2026-10-07)


### Bug Fixes

* **skills:** point at anchors, not directions — ratchet + reference-file guard ([#2941](https://github.com/laurigates/claude-plugins/issues/2941)) ([47b65fa](https://github.com/laurigates/claude-plugins/commit/47b65faf0fd141ca5dff9cf435717196e385b115))

## [1.37.3](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.37.2...configure-plugin-v1.37.3) (2026-10-05)


### Documentation

* **configure-plugin:** add Agentic Optimizations table to go-feature-flag ([#2905](https://github.com/laurigates/claude-plugins/issues/2905)) ([18fbeb0](https://github.com/laurigates/claude-plugins/commit/18fbeb09b7998ef9da6b1a24371a884ed9e9bb79)), closes [#2894](https://github.com/laurigates/claude-plugins/issues/2894)

## [1.37.2](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.37.1...configure-plugin-v1.37.2) (2026-10-05)


### Code Refactoring

* **configure-plugin:** split oversized skill bodies into references/ ([#2896](https://github.com/laurigates/claude-plugins/issues/2896)) ([b05a664](https://github.com/laurigates/claude-plugins/commit/b05a664ba6212aa7f9c0b9d40fd67f3bbd4e95ed))

## [1.37.1](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.37.0...configure-plugin-v1.37.1) (2026-10-05)


### Documentation

* **configure-plugin:** document .worktreeinclude scope and pattern caveats ([#2894](https://github.com/laurigates/claude-plugins/issues/2894)) ([ef7e0c5](https://github.com/laurigates/claude-plugins/commit/ef7e0c56134cfd879bf4c87d4792398a658afafd))

## [1.37.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.36.3...configure-plugin-v1.37.0) (2026-09-29)


### Features

* promote licence-position and workflow-scale rules to skills ([#2860](https://github.com/laurigates/claude-plugins/issues/2860)) ([a6ec7d0](https://github.com/laurigates/claude-plugins/commit/a6ec7d0caefff29b6f46cc76e1c3f5bba064b5c6))

## [1.36.3](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.36.2...configure-plugin-v1.36.3) (2026-09-28)


### Bug Fixes

* **plugins:** quote CLAUDE_PLUGIN_ROOT in hook commands; apply 2.1.279-2.1.283 changelog review ([#2854](https://github.com/laurigates/claude-plugins/issues/2854)) ([3e15bf9](https://github.com/laurigates/claude-plugins/commit/3e15bf961986c0f475785fbac9b777d4f6ec4995))

## [1.36.2](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.36.1...configure-plugin-v1.36.2) (2026-09-28)


### Bug Fixes

* **configure-plugin:** drop Vitest coverage.all, pin the denominator with include ([#2844](https://github.com/laurigates/claude-plugins/issues/2844)) ([0709e3b](https://github.com/laurigates/claude-plugins/commit/0709e3bef1af0c0987038fc05b17fcff41089e5d))


### Documentation

* **configure-plugin:** release-please under GitHub immutable releases ([#2846](https://github.com/laurigates/claude-plugins/issues/2846)) ([0f19c19](https://github.com/laurigates/claude-plugins/commit/0f19c19b22a15bf1334783a5427978475b9e33b4))

## [1.36.1](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.36.0...configure-plugin-v1.36.1) (2026-09-27)


### Bug Fixes

* **hooks-plugin:** replace workflow-scale estimator with a count-or-ask rule ([#2831](https://github.com/laurigates/claude-plugins/issues/2831)) ([4b934fa](https://github.com/laurigates/claude-plugins/commit/4b934fae9b23416182e5d46cbc7aad376091956f))

## [1.36.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.35.1...configure-plugin-v1.36.0) (2026-09-24)


### Features

* **pi:** document the pi extension triad and probe pi-mcp-adapter in pi-adapter-check ([#2799](https://github.com/laurigates/claude-plugins/issues/2799)) ([2ecdd7a](https://github.com/laurigates/claude-plugins/commit/2ecdd7aca8e2d0431246388237ce4f5cd799f272))


### Code Refactoring

* **configure-plugin:** disambiguate the workflow skill descriptions (cluster 5) ([#2800](https://github.com/laurigates/claude-plugins/issues/2800)) ([99f5e6e](https://github.com/laurigates/claude-plugins/commit/99f5e6eb26b1c3c96b31331cc0484c5bb8c2e000)), closes [#2244](https://github.com/laurigates/claude-plugins/issues/2244)
* **health-plugin:** disambiguate the health-check and skill-audit descriptions ([#2801](https://github.com/laurigates/claude-plugins/issues/2801)) ([2276e82](https://github.com/laurigates/claude-plugins/commit/2276e82912efebdb2e535418603108911ed4b4ee)), closes [#2244](https://github.com/laurigates/claude-plugins/issues/2244)
* **skills:** disambiguate the lint-run and lint-setup skill descriptions (cluster 2) ([#2796](https://github.com/laurigates/claude-plugins/issues/2796)) ([cf92f1c](https://github.com/laurigates/claude-plugins/commit/cf92f1c80410fa66023350a8c0597da45db0a838))

## [1.35.1](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.35.0...configure-plugin-v1.35.1) (2026-09-24)


### Bug Fixes

* **project-plugin:** catch bare tool removals and retire TaskOutput ([#2752](https://github.com/laurigates/claude-plugins/issues/2752)) ([2e07766](https://github.com/laurigates/claude-plugins/commit/2e07766617d92e8955e9939014e949836b6356ba))

## [1.35.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.34.6...configure-plugin-v1.35.0) (2026-09-08)


### Features

* **scripts:** resolve every plugin:skill citation against disk ([#2627](https://github.com/laurigates/claude-plugins/issues/2627)) ([3d2747f](https://github.com/laurigates/claude-plugins/commit/3d2747f563c2465d20dd62e2cd92a44d3e6c253a))

## [1.34.6](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.34.5...configure-plugin-v1.34.6) (2026-09-06)


### Bug Fixes

* **configure-plugin:** audit what `just --list` renders, not whether a comment exists ([#2617](https://github.com/laurigates/claude-plugins/issues/2617)) ([b6edb62](https://github.com/laurigates/claude-plugins/commit/b6edb62d129f5d6b4f6d3643af268e1e64b61ae1))

## [1.34.5](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.34.4...configure-plugin-v1.34.5) (2026-09-04)


### Bug Fixes

* **configure-plugin:** gate the missing-CodeQL warning on whether CodeQL can run ([#2593](https://github.com/laurigates/claude-plugins/issues/2593)) ([0e55c25](https://github.com/laurigates/claude-plugins/commit/0e55c25cce399fc2df725098f94658ea3a473d76)), closes [#2498](https://github.com/laurigates/claude-plugins/issues/2498)

## [1.34.4](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.34.3...configure-plugin-v1.34.4) (2026-09-02)


### Bug Fixes

* **plugins:** adapt rules, skills, agents, and guards for Claude Fable 5.1 ([#2561](https://github.com/laurigates/claude-plugins/issues/2561)) ([b9e1101](https://github.com/laurigates/claude-plugins/commit/b9e11016b20c42b0ff95c5fef57e98584a4e7c07))

## [1.34.3](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.34.2...configure-plugin-v1.34.3) (2026-08-26)


### Bug Fixes

* **configure-plugin:** treat Renovate as satisfying the dependency layer ([#2510](https://github.com/laurigates/claude-plugins/issues/2510)) ([9d97471](https://github.com/laurigates/claude-plugins/commit/9d9747184df73214930c37a2ae4973049db7edcf)), closes [#2495](https://github.com/laurigates/claude-plugins/issues/2495)

## [1.34.2](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.34.1...configure-plugin-v1.34.2) (2026-08-26)


### Bug Fixes

* **configure-plugin:** accept bun.lock alongside legacy bun.lockb ([#2501](https://github.com/laurigates/claude-plugins/issues/2501)) ([0496a7e](https://github.com/laurigates/claude-plugins/commit/0496a7eff6a4a3c39d698bd1af6fbad1efd77bcc)), closes [#2496](https://github.com/laurigates/claude-plugins/issues/2496)
* **configure-plugin:** detect biome check and one level of script indirection for CI_FORMAT ([#2503](https://github.com/laurigates/claude-plugins/issues/2503)) ([b93f041](https://github.com/laurigates/claude-plugins/commit/b93f041dffe6c3019c740452097f3208a4a06c01))
* **configure-plugin:** detect biome check/ci and one hop of script indirection ([b93f041](https://github.com/laurigates/claude-plugins/commit/b93f041dffe6c3019c740452097f3208a4a06c01)), closes [#2497](https://github.com/laurigates/claude-plugins/issues/2497)

## [1.34.1](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.34.0...configure-plugin-v1.34.1) (2026-08-15)


### Code Refactoring

* **skills:** disambiguate cluster-6 skill descriptions ([#2401](https://github.com/laurigates/claude-plugins/issues/2401)) ([08aee60](https://github.com/laurigates/claude-plugins/commit/08aee609a6308f4e53692229ea1177f69800c5ea)), closes [#2244](https://github.com/laurigates/claude-plugins/issues/2244)

## [1.34.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.33.5...configure-plugin-v1.34.0) (2026-08-08)


### Features

* **configure-plugin:** ship the configure-all parallel check harness template ([#2310](https://github.com/laurigates/claude-plugins/issues/2310)) ([5b20833](https://github.com/laurigates/claude-plugins/commit/5b208332383c4624e7c55337b7d37cccaa627ab9)), closes [#2168](https://github.com/laurigates/claude-plugins/issues/2168)

## [1.33.5](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.33.4...configure-plugin-v1.33.5) (2026-07-28)


### Bug Fixes

* **configure-plugin:** pin the installed binary version in configure-surface's Action example ([#2190](https://github.com/laurigates/claude-plugins/issues/2190)) ([c1b385c](https://github.com/laurigates/claude-plugins/commit/c1b385c2cde3d6e1e28e1a3998a2b20c895a8e66)), closes [#2175](https://github.com/laurigates/claude-plugins/issues/2175)

## [1.33.4](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.33.3...configure-plugin-v1.33.4) (2026-07-17)


### Bug Fixes

* **configure-plugin:** warn that colon-form deny rules widen to longer flags ([#2074](https://github.com/laurigates/claude-plugins/issues/2074)) ([e8f4c70](https://github.com/laurigates/claude-plugins/commit/e8f4c70ee6f1eb18a4f8f48a3c90756c0259613b))

## [1.33.3](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.33.2...configure-plugin-v1.33.3) (2026-07-05)


### Code Refactoring

* **configure-plugin:** sharpen cross-plugin skill boundaries ([#1987](https://github.com/laurigates/claude-plugins/issues/1987)) ([3c68b74](https://github.com/laurigates/claude-plugins/commit/3c68b74a6507977f74414dff2e901e99d96db334))

## [1.33.2](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.33.1...configure-plugin-v1.33.2) (2026-07-05)


### Bug Fixes

* **configure-plugin:** derive configure-all component list from components manifest ([#1976](https://github.com/laurigates/claude-plugins/issues/1976)) ([b0019b4](https://github.com/laurigates/claude-plugins/commit/b0019b400922eda9a60d94557fcddbb47d07a177))

## [1.33.1](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.33.0...configure-plugin-v1.33.1) (2026-07-04)


### Code Refactoring

* **configure-plugin:** rebuild configure-security along security-guidance's shape ([#1934](https://github.com/laurigates/claude-plugins/issues/1934)) ([b5d897f](https://github.com/laurigates/claude-plugins/commit/b5d897fe1e64b213eeba23c6548f413663c896dd)), closes [#1919](https://github.com/laurigates/claude-plugins/issues/1919)

## [1.33.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.32.0...configure-plugin-v1.33.0) (2026-06-25)


### Features

* **configure-plugin:** add configure-worktreeinclude skill ([#1818](https://github.com/laurigates/claude-plugins/issues/1818)) ([96a3939](https://github.com/laurigates/claude-plugins/commit/96a3939fa428dea6a2bfb9d94f0207024e5121a1))

## [1.32.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.31.0...configure-plugin-v1.32.0) (2026-06-24)


### Features

* **configure-plugin:** add configure-gitignore skill ([#1802](https://github.com/laurigates/claude-plugins/issues/1802)) ([fc3ac2a](https://github.com/laurigates/claude-plugins/commit/fc3ac2a19fba588f2f3843736b28f024730728f1))

## [1.31.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.30.0...configure-plugin-v1.31.0) (2026-06-24)


### Features

* **configure-plugin:** document GitHub App-token pattern for release-please ([#1790](https://github.com/laurigates/claude-plugins/issues/1790)) ([c51efae](https://github.com/laurigates/claude-plugins/commit/c51efaee28d6d5b39cc2b2ba40d2128db04fad12))

## [1.30.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.29.0...configure-plugin-v1.30.0) (2026-06-24)


### Features

* **configure-plugin:** add configure-mise skill ([#1795](https://github.com/laurigates/claude-plugins/issues/1795)) ([b1fe258](https://github.com/laurigates/claude-plugins/commit/b1fe258ecfbc2f972c14aed4e4ee5663ed24aaff))

## [1.29.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.28.0...configure-plugin-v1.29.0) (2026-06-22)


### Features

* **configure-plugin:** configure-gitattributes skill + additive-conflict auto-resolution ([#1759](https://github.com/laurigates/claude-plugins/issues/1759)) ([9f9a5e0](https://github.com/laurigates/claude-plugins/commit/9f9a5e01cac955330cec334711a7b646c878c758))

## [1.28.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.27.0...configure-plugin-v1.28.0) (2026-06-22)


### Features

* **configure-plugin:** add drift signal to configure-web-session ([#1743](https://github.com/laurigates/claude-plugins/issues/1743)) ([cb62667](https://github.com/laurigates/claude-plugins/commit/cb626671bb65bc07b5ff668432df7427cc86b961))

## [1.27.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.26.0...configure-plugin-v1.27.0) (2026-06-18)


### Features

* **scripts:** context-command execution harness + sweep 122 fragile Context commands ([#1690](https://github.com/laurigates/claude-plugins/issues/1690)) ([609342f](https://github.com/laurigates/claude-plugins/commit/609342f2c5b6b5f2ee555f83dbac1f5f3dd1f93d))

## [1.26.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.25.0...configure-plugin-v1.26.0) (2026-06-14)


### Features

* **configure-plugin:** add configure-surface doc-drift gate skill ([#1641](https://github.com/laurigates/claude-plugins/issues/1641)) ([da77d9b](https://github.com/laurigates/claude-plugins/commit/da77d9b0eb3c8a59766980ba6a58b2eb7b228fce))

## [1.25.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.24.6...configure-plugin-v1.25.0) (2026-06-10)


### Features

* **configure-plugin:** absorb pin-plugins exhaustive pinning mode into configure-claude-plugins ([#1576](https://github.com/laurigates/claude-plugins/issues/1576)) ([480786d](https://github.com/laurigates/claude-plugins/commit/480786d08d729710fdeeec872012ed561391eb2f))

## [1.24.6](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.24.5...configure-plugin-v1.24.6) (2026-06-10)


### Code Refactoring

* **configure-plugin:** extract security, formatting, ux-testing detection to scripts + regression tests ([#1569](https://github.com/laurigates/claude-plugins/issues/1569)) ([395acfb](https://github.com/laurigates/claude-plugins/commit/395acfbc3f73b04d5bdb5b0b095026e03486ff8b))

## [1.24.5](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.24.4...configure-plugin-v1.24.5) (2026-06-03)


### Bug Fixes

* **configure-plugin:** refresh stale version pins across configure skills ([#1476](https://github.com/laurigates/claude-plugins/issues/1476)) ([63bda34](https://github.com/laurigates/claude-plugins/commit/63bda34d51b0f2ca437ab3aaff530d574ea0ed24))

## [1.24.4](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.24.3...configure-plugin-v1.24.4) (2026-06-03)


### Code Refactoring

* **configure-plugin:** standardize configure-formatting on Biome, drop Prettier ([#1488](https://github.com/laurigates/claude-plugins/issues/1488)) ([2e46318](https://github.com/laurigates/claude-plugins/commit/2e4631890569a08935a6d17dc0ce5d6f09dca28c))

## [1.24.3](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.24.2...configure-plugin-v1.24.3) (2026-06-03)


### Documentation

* **configure-plugin:** point pal MCP example at laurigates fork via uv tool ([#1485](https://github.com/laurigates/claude-plugins/issues/1485)) ([98a2b10](https://github.com/laurigates/claude-plugins/commit/98a2b103434291e4f31a9eef289952537f88f030))

## [1.24.2](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.24.1...configure-plugin-v1.24.2) (2026-05-30)


### Documentation

* **skills:** stop escaping backticks/$ inside quoted heredoc examples ([#1457](https://github.com/laurigates/claude-plugins/issues/1457)) ([c15d81b](https://github.com/laurigates/claude-plugins/commit/c15d81b3df44db5bb1b2989e705cc2bc445f9ac1))

## [1.24.1](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.24.0...configure-plugin-v1.24.1) (2026-05-29)


### Code Refactoring

* **release-please:** dedupe config skills — git-plugin owns monorepo strategy ([#1447](https://github.com/laurigates/claude-plugins/issues/1447)) ([d40e8b5](https://github.com/laurigates/claude-plugins/commit/d40e8b52c548467efdc053aca5f9055f71466c29))

## [1.24.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.23.0...configure-plugin-v1.24.0) (2026-05-24)


### Features

* **hooks-plugin:** add SessionStart drift-nudge architecture ([#1401](https://github.com/laurigates/claude-plugins/issues/1401)) ([47815e2](https://github.com/laurigates/claude-plugins/commit/47815e2035923e9c714142597cd6ed4ad43e9f7e))

## [1.23.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.22.0...configure-plugin-v1.23.0) (2026-05-22)


### Features

* **configure-plugin:** add C/C++ row to stack-aware permissions ([#1363](https://github.com/laurigates/claude-plugins/issues/1363)) ([703af5f](https://github.com/laurigates/claude-plugins/commit/703af5f4b3eb926cfa85715be76259fddfe026a4))
* **configure-plugin:** default-skip workflow scaffolding when no git remote ([#1365](https://github.com/laurigates/claude-plugins/issues/1365)) ([15fa8fb](https://github.com/laurigates/claude-plugins/commit/15fa8fbedade88ed59f46dc1d3cca97f7050fb79))

## [1.22.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.21.4...configure-plugin-v1.22.0) (2026-05-22)


### Features

* **configure-plugin:** add CMakeLists.txt row to recommended-plugins table ([#1360](https://github.com/laurigates/claude-plugins/issues/1360)) ([97fa1eb](https://github.com/laurigates/claude-plugins/commit/97fa1eb203573438c535adbacc1202321c01ec4e)), closes [#1334](https://github.com/laurigates/claude-plugins/issues/1334) [#1335](https://github.com/laurigates/claude-plugins/issues/1335)

## [1.21.4](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.21.3...configure-plugin-v1.21.4) (2026-05-21)


### Bug Fixes

* **configure-plugin:** annotate two marketplace suffix forms inline ([#1348](https://github.com/laurigates/claude-plugins/issues/1348)) ([feae78c](https://github.com/laurigates/claude-plugins/commit/feae78c1c0eb34569afd179689cdb16a0ead41eb))

## [1.21.3](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.21.2...configure-plugin-v1.21.3) (2026-05-14)


### Bug Fixes

* **configure-plugin:** handle missing .mcp.json gracefully in /configure-mcp ([#1313](https://github.com/laurigates/claude-plugins/issues/1313)) ([c1fce74](https://github.com/laurigates/claude-plugins/commit/c1fce7443a6357bdebb26208556386ae9f76a4ef))

## [1.21.2](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.21.1...configure-plugin-v1.21.2) (2026-05-14)


### Code Refactoring

* **configure-plugin:** tighten skill descriptions for listing budget ([de02d91](https://github.com/laurigates/claude-plugins/commit/de02d91e9250112e2ffcc2624537360153ec456d))

## [1.21.1](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.21.0...configure-plugin-v1.21.1) (2026-05-09)


### Documentation

* trim oversized SKILL.md descriptions across 41 plugins ([#1265](https://github.com/laurigates/claude-plugins/issues/1265)) ([e13d9f4](https://github.com/laurigates/claude-plugins/commit/e13d9f46a010559082c6d5eb61b0cb891843bf97))

## [1.21.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.20.2...configure-plugin-v1.21.0) (2026-05-06)


### Features

* **configure-plugin:** add --exhaustive flag to configure-claude-plugins ([#1251](https://github.com/laurigates/claude-plugins/issues/1251)) ([ba25a76](https://github.com/laurigates/claude-plugins/commit/ba25a76b2b9097bba951f4e8635d15f01863c126))


### Documentation

* **agent-patterns-plugin:** document sub-agent constraint when spawning teams ([#1247](https://github.com/laurigates/claude-plugins/issues/1247)) ([bc49bde](https://github.com/laurigates/claude-plugins/commit/bc49bde048adce60b28966144b4cc90129906107))

## [1.20.2](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.20.1...configure-plugin-v1.20.2) (2026-04-29)


### Bug Fixes

* **taskwarrior-plugin:** use task --version and git remote in Context probes ([#1210](https://github.com/laurigates/claude-plugins/issues/1210)) ([294bd08](https://github.com/laurigates/claude-plugins/commit/294bd08a59dda24c1a0d0afe13731b157b0d7e8a))

## [1.20.1](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.20.0...configure-plugin-v1.20.1) (2026-04-25)


### Documentation

* **configure-plugin:** standardise When to Use tables ([#1166](https://github.com/laurigates/claude-plugins/issues/1166)) ([dfd9762](https://github.com/laurigates/claude-plugins/commit/dfd97623cd7356c2febab6241c6e29716c585f93)), closes [#1156](https://github.com/laurigates/claude-plugins/issues/1156)

## [1.20.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.19.0...configure-plugin-v1.20.0) (2026-04-24)


### Features

* **configure-plugin:** add multi-repo-discipline skill ([#1136](https://github.com/laurigates/claude-plugins/issues/1136)) ([98fde82](https://github.com/laurigates/claude-plugins/commit/98fde82e21c479ca35edce1df6233af72ba93941))

## [1.19.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.18.1...configure-plugin-v1.19.0) (2026-04-19)


### Features

* make skills discoverable by Claude's auto-invocation ([#1090](https://github.com/laurigates/claude-plugins/issues/1090)) ([cded1da](https://github.com/laurigates/claude-plugins/commit/cded1da1ebaf350cba1285b58ecadbbaa0eb01f6))

## [1.18.1](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.18.0...configure-plugin-v1.18.1) (2026-04-17)


### Documentation

* update Claude Opus model references to 4.7 ([#1052](https://github.com/laurigates/claude-plugins/issues/1052)) ([9ffadc5](https://github.com/laurigates/claude-plugins/commit/9ffadc553de069f47efebd4d2c54ff89e47649fd))

## [1.18.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.17.0...configure-plugin-v1.18.0) (2026-04-16)


### Features

* **health-plugin:** refactor /health:check into scope-routed diagnostic command ([#1038](https://github.com/laurigates/claude-plugins/issues/1038)) ([4807628](https://github.com/laurigates/claude-plugins/commit/48076287178e243fb1b6589989730eba766ea241))

## [1.17.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.16.2...configure-plugin-v1.17.0) (2026-04-15)


### Features

* **configure-plugin:** add /configure:repo driver, marketplace enrollment, stack-aware permissions ([#1036](https://github.com/laurigates/claude-plugins/issues/1036)) ([2952cea](https://github.com/laurigates/claude-plugins/commit/2952cea59db59c88a2c61d1d87da36598a3516a9))

## [1.16.2](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.16.1...configure-plugin-v1.16.2) (2026-04-15)


### Documentation

* **plugins:** add flow diagrams for router and pipeline plugins ([#1034](https://github.com/laurigates/claude-plugins/issues/1034)) ([a5e0e08](https://github.com/laurigates/claude-plugins/commit/a5e0e087495f0e835c3ad7e5dcf5bf7f4e61ad02))

## [1.16.1](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.16.0...configure-plugin-v1.16.1) (2026-04-08)


### Bug Fixes

* **blueprint-plugin:** remove model field from skills and fix invocation syntax ([#1007](https://github.com/laurigates/claude-plugins/issues/1007)) ([42e1e5b](https://github.com/laurigates/claude-plugins/commit/42e1e5b6c73d43e5de4b27cdee16e316de44d4c0))

## [1.16.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.15.0...configure-plugin-v1.16.0) (2026-03-27)


### Features

* **configure-plugin,typescript-plugin:** add Next.js Sentry patterns from theme-management ([#990](https://github.com/laurigates/claude-plugins/issues/990)) ([7dcfb2a](https://github.com/laurigates/claude-plugins/commit/7dcfb2a6878fe30963471cbd0b92ee5bf62c0a7e))

## [1.15.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.14.3...configure-plugin-v1.15.0) (2026-03-19)


### Features

* playwright CLI skill for token-efficient browser automation ([#963](https://github.com/laurigates/claude-plugins/issues/963)) ([73a9705](https://github.com/laurigates/claude-plugins/commit/73a970526524f8bacf28b406ae02938ce96f2ff7))

## [1.14.3](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.14.2...configure-plugin-v1.14.3) (2026-03-10)


### Bug Fixes

* **skills:** use find -exec in context commands for missing file resilience ([#919](https://github.com/laurigates/claude-plugins/issues/919)) ([9520d25](https://github.com/laurigates/claude-plugins/commit/9520d250132a293833c3604ade47f5b547de28f1))

## [1.14.2](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.14.1...configure-plugin-v1.14.2) (2026-03-05)


### Bug Fixes

* **configure-plugin:** suppress grep errors when .project-standards.yaml is missing ([be9add9](https://github.com/laurigates/claude-plugins/commit/be9add9530ffa161543a0c8c266746b6ffbabdd5))

## [1.14.1](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.14.0...configure-plugin-v1.14.1) (2026-03-04)


### Bug Fixes

* haiku model incompatibility with AskUserQuestion tool ([#881](https://github.com/laurigates/claude-plugins/issues/881)) ([c09e400](https://github.com/laurigates/claude-plugins/commit/c09e40031e2eef7fa78640ee1d8327a0f18bbe64))

## [1.14.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.13.0...configure-plugin-v1.14.0) (2026-03-04)


### Features

* **configure:** add renovate workflow checks and caller template ([#870](https://github.com/laurigates/claude-plugins/issues/870)) ([91146d7](https://github.com/laurigates/claude-plugins/commit/91146d7ff2c5703fddb31bcb0851128a1cc2741f))

## [1.13.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.12.2...configure-plugin-v1.13.0) (2026-03-04)


### Features

* **configure-plugin:** add Claude auto-fix workflow template ([#872](https://github.com/laurigates/claude-plugins/issues/872)) ([3b983eb](https://github.com/laurigates/claude-plugins/commit/3b983ebd78f34f680a66733700385b8e5f8af96a))

## [1.12.2](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.12.1...configure-plugin-v1.12.2) (2026-03-02)


### Documentation

* **rules:** update rules and skills for Claude Code 2.1.50-2.1.63 ([#859](https://github.com/laurigates/claude-plugins/issues/859)) ([6c66021](https://github.com/laurigates/claude-plugins/commit/6c66021fefa205abfc4f575229e3bbb9cdc6263a))

## [1.12.1](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.12.0...configure-plugin-v1.12.1) (2026-03-01)


### Bug Fixes

* replace test -f/-d with find in context commands ([#850](https://github.com/laurigates/claude-plugins/issues/850)) ([a236ac8](https://github.com/laurigates/claude-plugins/commit/a236ac80ab81ce37878268b2ad76f7ad6d4aa5fb))

## [1.12.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.11.3...configure-plugin-v1.12.0) (2026-02-27)


### Features

* add metadata fields to skill definitions across all plugins ([#828](https://github.com/laurigates/claude-plugins/issues/828)) ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))
* add skill invocation control via user-invocable and disable-model-invocation frontmatter ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))

## [1.11.3](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.11.2...configure-plugin-v1.11.3) (2026-02-26)


### Bug Fixes

* **scripts:** enhance context command linter with stderr safety checks and fix violations ([#819](https://github.com/laurigates/claude-plugins/issues/819)) ([2975b9b](https://github.com/laurigates/claude-plugins/commit/2975b9b0bf6698bdecf627e3d28bad06fde03cd1))

## [1.11.2](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.11.1...configure-plugin-v1.11.2) (2026-02-25)


### Bug Fixes

* **configure-plugin:** extract go-feature-flag SKILL.md to under 500 lines ([#810](https://github.com/laurigates/claude-plugins/issues/810)) ([80ba44f](https://github.com/laurigates/claude-plugins/commit/80ba44f6f932cca6a307353ae7e082a8c9484cb9)), closes [#802](https://github.com/laurigates/claude-plugins/issues/802)
* **skills:** add missing args field to 57 skills with argument-hint ([#812](https://github.com/laurigates/claude-plugins/issues/812)) ([f670423](https://github.com/laurigates/claude-plugins/commit/f670423777d3d0e4edf52a1594ad82efaa13793e)), closes [#805](https://github.com/laurigates/claude-plugins/issues/805)

## [1.11.1](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.11.0...configure-plugin-v1.11.1) (2026-02-25)


### Bug Fixes

* replace git remote get-url with git remote -v for verbose output ([#804](https://github.com/laurigates/claude-plugins/issues/804)) ([e39407a](https://github.com/laurigates/claude-plugins/commit/e39407a366d2d0ba431df0f456074b847073eea8))
* **skills:** replace git remote get-url origin with git remote -v in context commands ([e39407a](https://github.com/laurigates/claude-plugins/commit/e39407a366d2d0ba431df0f456074b847073eea8))

## [1.11.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.10.1...configure-plugin-v1.11.0) (2026-02-25)


### Features

* **configure-plugin:** add configure-web-session skill for Claude Code on the web ([#801](https://github.com/laurigates/claude-plugins/issues/801)) ([9f1f0fd](https://github.com/laurigates/claude-plugins/commit/9f1f0fd3ea4587fe6642199046f79d037f5a9431))

## [1.10.1](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.10.0...configure-plugin-v1.10.1) (2026-02-23)


### Bug Fixes

* remove 2&gt;/dev/null from context commands across all plugins ([#792](https://github.com/laurigates/claude-plugins/issues/792)) ([c72e67e](https://github.com/laurigates/claude-plugins/commit/c72e67ee37e809449f0e6282c48fac01363a59fd))

## [1.10.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.9.0...configure-plugin-v1.10.0) (2026-02-21)


### Features

* **configure-plugin:** add config-sync skill for cross-repo tooling propagation ([#775](https://github.com/laurigates/claude-plugins/issues/775)) ([9cc1502](https://github.com/laurigates/claude-plugins/commit/9cc1502aeef2fa90c6909881d2a745c337148c85))

## [1.9.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.8.0...configure-plugin-v1.9.0) (2026-02-18)


### Features

* introduce three-tier model palette (opus/sonnet/haiku) ([#709](https://github.com/laurigates/claude-plugins/issues/709)) ([2c1e9cc](https://github.com/laurigates/claude-plugins/commit/2c1e9ccff5d48c2b426beac5b3b38cd4576c79a0))

## [1.8.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.7.3...configure-plugin-v1.8.0) (2026-02-16)


### Features

* **configure-plugin:** replace detect-secrets with gitleaks for secret scanning ([#668](https://github.com/laurigates/claude-plugins/issues/668)) ([3fc5bbc](https://github.com/laurigates/claude-plugins/commit/3fc5bbc2f8500f30160cc5dfeb5e3d1253ed0a54))

## [1.8.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.7.3...configure-plugin-v1.8.0) (2026-02-16)


### Features

* **configure-plugin:** replace detect-secrets with gitleaks for secret scanning ([#668](https://github.com/laurigates/claude-plugins/issues/668)) ([3fc5bbc](https://github.com/laurigates/claude-plugins/commit/3fc5bbc2f8500f30160cc5dfeb5e3d1253ed0a54))

## [1.7.3](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.7.2...configure-plugin-v1.7.3) (2026-02-15)


### Bug Fixes

* remove pipe/ls operators from context commands and add CI linting ([#653](https://github.com/laurigates/claude-plugins/issues/653)) ([7a01eef](https://github.com/laurigates/claude-plugins/commit/7a01eef21495ed6243277fbaa88082b7ecabc793))

## [1.7.2](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.7.1...configure-plugin-v1.7.2) (2026-02-15)


### Bug Fixes

* replace broken context command patterns in skill files ([#644](https://github.com/laurigates/claude-plugins/issues/644)) ([440ba34](https://github.com/laurigates/claude-plugins/commit/440ba347bcc73a0512f74975cfd6b4af9fe8566e))

## [1.7.1](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.7.0...configure-plugin-v1.7.1) (2026-02-13)


### Documentation

* improve skill documentation, standards, and context patterns ([#599](https://github.com/laurigates/claude-plugins/issues/599)) ([4a351dc](https://github.com/laurigates/claude-plugins/commit/4a351dcfac7229dd26586cdf7c8cbd51fec451d2))
* **skills:** improve documentation, standards, and context patterns ([4a351dc](https://github.com/laurigates/claude-plugins/commit/4a351dcfac7229dd26586cdf7c8cbd51fec451d2)), closes [#596](https://github.com/laurigates/claude-plugins/issues/596)

## [1.7.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.6.6...configure-plugin-v1.7.0) (2026-02-11)


### Features

* add required quality sections to refactored skills ([#544](https://github.com/laurigates/claude-plugins/issues/544)) ([342af54](https://github.com/laurigates/claude-plugins/commit/342af54af0f81fa50d239d06b32b353ddb7335fc))

## [1.7.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.6.6...configure-plugin-v1.7.0) (2026-02-11)


### Features

* add required quality sections to refactored skills ([#544](https://github.com/laurigates/claude-plugins/issues/544)) ([342af54](https://github.com/laurigates/claude-plugins/commit/342af54af0f81fa50d239d06b32b353ddb7335fc))

## [1.7.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.6.6...configure-plugin-v1.7.0) (2026-02-11)


### Features

* add required quality sections to refactored skills ([#544](https://github.com/laurigates/claude-plugins/issues/544)) ([342af54](https://github.com/laurigates/claude-plugins/commit/342af54af0f81fa50d239d06b32b353ddb7335fc))

## [1.6.6](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.6.5...configure-plugin-v1.6.6) (2026-02-09)


### Bug Fixes

* **configure-plugin:** add cclsp server configuration to configure-mcp skill ([c9bfcd0](https://github.com/laurigates/claude-plugins/commit/c9bfcd0fc81a75206ec593ccbf7c1b01df8e4df3))

## [1.6.5](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.6.4...configure-plugin-v1.6.5) (2026-02-08)


### Code Refactoring

* reframe negative guidance as positive guidance across skills ([7e755ee](https://github.com/laurigates/claude-plugins/commit/7e755ee1c32c39c124f3204a0d0a8d1d770e1573))

## [1.6.4](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.6.3...configure-plugin-v1.6.4) (2026-02-08)


### Bug Fixes

* update skill review dates to trigger release sync ([#489](https://github.com/laurigates/claude-plugins/issues/489)) ([ca20d06](https://github.com/laurigates/claude-plugins/commit/ca20d0667baaa31dfa805c7dc775a1828c515223))

## [1.6.3](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.6.2...configure-plugin-v1.6.3) (2026-02-06)


### Bug Fixes

* **frontmatter:** resolve 83 validation errors across 75 files ([#434](https://github.com/laurigates/claude-plugins/issues/434)) ([5beb75e](https://github.com/laurigates/claude-plugins/commit/5beb75ed4b2cb0431d060bd7102903495c03c6c5))

## [1.6.3](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.6.2...configure-plugin-v1.6.3) (2026-02-06)


### Bug Fixes

* **frontmatter:** resolve 83 validation errors across 75 files ([#434](https://github.com/laurigates/claude-plugins/issues/434)) ([5beb75e](https://github.com/laurigates/claude-plugins/commit/5beb75ed4b2cb0431d060bd7102903495c03c6c5))

## [1.6.2](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.6.1...configure-plugin-v1.6.2) (2026-02-05)


### Bug Fixes

* replace ls -la with find in context commands to prevent false errors ([de8ce95](https://github.com/laurigates/claude-plugins/commit/de8ce954b4095b6c46e9326588b3fe632e87bffb))

## [1.6.2](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.6.1...configure-plugin-v1.6.2) (2026-02-05)


### Bug Fixes

* replace ls -la with find in context commands to prevent false errors ([de8ce95](https://github.com/laurigates/claude-plugins/commit/de8ce954b4095b6c46e9326588b3fe632e87bffb))

## [1.6.1](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.6.0...configure-plugin-v1.6.1) (2026-02-04)


### Documentation

* **rules, settings:** refactor to emphasize positive guidance patterns ([#360](https://github.com/laurigates/claude-plugins/issues/360)) ([a4ea8a8](https://github.com/laurigates/claude-plugins/commit/a4ea8a8990e2a40bb2331855db5fd68631c14d7e))

## [1.6.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.5.1...configure-plugin-v1.6.0) (2026-02-03)


### Features

* **configure-plugin:** add ArgoCD Image Updater auto-merge workflow ([8624928](https://github.com/laurigates/claude-plugins/commit/86249282d89555fe4b90c08a56f3be2bcf098220))

## [1.5.1](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.5.0...configure-plugin-v1.5.1) (2026-02-03)


### Bug Fixes

* remove shell operators from context commands across all plugins ([#316](https://github.com/laurigates/claude-plugins/issues/316)) ([ecabe72](https://github.com/laurigates/claude-plugins/commit/ecabe72ebd100af1219f97012832d8ba500965b5))

## [1.5.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.4.2...configure-plugin-v1.5.0) (2026-02-03)


### Features

* **configure-plugin:** add reusable-workflows installer command ([#310](https://github.com/laurigates/claude-plugins/issues/310)) ([839a63b](https://github.com/laurigates/claude-plugins/commit/839a63b30f3a27cf862fcff86adcb0d6f4492e6d))


### Bug Fixes

* **configure-plugin:** remove shell operators from context commands ([18baf15](https://github.com/laurigates/claude-plugins/commit/18baf158a12f821e3f73a7b03c29e4d4b39f527c))

## [1.4.2](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.4.1...configure-plugin-v1.4.2) (2026-01-25)


### Bug Fixes

* rename marketplace from 'lgates-claude-plugins' to 'laurigates-plugins' ([#195](https://github.com/laurigates/claude-plugins/issues/195)) ([4310935](https://github.com/laurigates/claude-plugins/commit/43109350d121f9c0749af86461daef9849eea133))

## [1.4.2](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.4.1...configure-plugin-v1.4.2) (2026-01-25)


### Bug Fixes

* rename marketplace from 'lgates-claude-plugins' to 'laurigates-plugins' ([#195](https://github.com/laurigates/claude-plugins/issues/195)) ([4310935](https://github.com/laurigates/claude-plugins/commit/43109350d121f9c0749af86461daef9849eea133))

## [1.4.1](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.4.0...configure-plugin-v1.4.1) (2026-01-23)


### Bug Fixes

* **configure-plugin:** use CLAUDE_CODE_OAUTH_TOKEN in configure:claude-plugins command ([54f43a9](https://github.com/laurigates/claude-plugins/commit/54f43a9962532e3b87e88237111e5dba3f8adbc2))

## [1.4.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.3.0...configure-plugin-v1.4.0) (2026-01-23)


### Features

* add model specification to all skills and commands ([#131](https://github.com/laurigates/claude-plugins/issues/131)) ([81f2961](https://github.com/laurigates/claude-plugins/commit/81f296155b50864b8b1687b9eb18a9c2cbb08791))
* **configure-plugin:** add /configure:claude-plugins command ([#158](https://github.com/laurigates/claude-plugins/issues/158)) ([e932de3](https://github.com/laurigates/claude-plugins/commit/e932de30983525ade0609ec85a331d183c28af54))

## [1.3.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.2.0...configure-plugin-v1.3.0) (2026-01-21)


### Features

* implement Claude Code 2.1.7 changelog review updates (issue [#78](https://github.com/laurigates/claude-plugins/issues/78)) ([#112](https://github.com/laurigates/claude-plugins/issues/112)) ([e28d8de](https://github.com/laurigates/claude-plugins/commit/e28d8deec41d3e5070861a3f1c37e9c43f452cb4))

## [1.2.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.1.1...configure-plugin-v1.2.0) (2026-01-19)


### Features

* **container:** add OCI container labels support for GHCR integration ([#104](https://github.com/laurigates/claude-plugins/issues/104)) ([6fb88b2](https://github.com/laurigates/claude-plugins/commit/6fb88b278571ac76a11a40ae55d648b6f4320c1a))

## [1.1.1](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.1.0...configure-plugin-v1.1.1) (2026-01-09)


### Bug Fixes

* sync plugin.json versions to match release-please manifest ([1ac44e1](https://github.com/laurigates/claude-plugins/commit/1ac44e1240eed27eb3f829edaaac9bc863634d89))

## [1.1.0](https://github.com/laurigates/claude-plugins/compare/configure-plugin-v1.0.0...configure-plugin-v1.1.0) (2025-12-28)


### Features

* add justfile support to configure and tools plugins ([781bebf](https://github.com/laurigates/claude-plugins/commit/781bebfab3673c02ea3c704048cd22b9923b0890))
* **configure-plugin:** add interactive component selection command ([3ec62df](https://github.com/laurigates/claude-plugins/commit/3ec62df60e93713b70838522aca62938a2049bcd))
* **configure-plugin:** add memory profiling configure command ([7c664b5](https://github.com/laurigates/claude-plugins/commit/7c664b59557e6a730342f294219fef0f31a0a23d))
* **configure-plugin:** add README.md configure command ([d2243ce](https://github.com/laurigates/claude-plugins/commit/d2243ce318a23c4e410f6103692c11a26dffab2c))
