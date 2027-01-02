# Changelog

## [2.0.1](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v2.0.0...comfyui-plugin-v2.0.1) (2027-01-02)


### Documentation

* **comfyui-plugin:** shorten comfyui-node-scaffold ([bdfc58b](https://github.com/laurigates/claude-plugins/commit/bdfc58b0c6d5250691b8b9bee6112b246469576f)), refs [#3992](https://github.com/laurigates/claude-plugins/issues/3992)

## [2.0.0](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.19.0...comfyui-plugin-v2.0.0) (2027-01-02)


### ⚠ BREAKING CHANGES

* **comfyui-plugin:** `comfyui-node-scaffold/scaffold.py` is gone. Generate a pack with cargo-generate, and audit one with `scripts/verify-pack.py <pack>`.

### Features

* **comfyui-plugin:** generate packs from a cargo-generate template ([#4311](https://github.com/laurigates/claude-plugins/issues/4311)) ([5eb4c5e](https://github.com/laurigates/claude-plugins/commit/5eb4c5e53609dca81641af51b932e3c16c4f1970))

## [1.19.0](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.18.0...comfyui-plugin-v1.19.0) (2027-01-01)


### Features

* **comfyui-plugin:** let the fleet drift report accept a pack's own differences ([ad61dc7](https://github.com/laurigates/claude-plugins/commit/ad61dc7283aab37eb5610d1aac577a50c094eced)), refs [#4270](https://github.com/laurigates/claude-plugins/issues/4270)


### Bug Fixes

* **comfyui-plugin:** report a tag where the template pins a SHA ([0873091](https://github.com/laurigates/claude-plugins/commit/0873091bf5282cc455c5774a10c17d25e6d951c0)), refs [#4299](https://github.com/laurigates/claude-plugins/issues/4299)
* **comfyui-plugin:** report another SHA under the same version comment ([6794f7b](https://github.com/laurigates/claude-plugins/commit/6794f7b6d60793df5d369a3efb0b2f5fd9956b4c)), refs [#4299](https://github.com/laurigates/claude-plugins/issues/4299)

## [1.18.0](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.17.2...comfyui-plugin-v1.18.0) (2026-12-31)


### Features

* **comfyui-plugin:** scaffold packs with job timeouts and small runners ([11fc1b5](https://github.com/laurigates/claude-plugins/commit/11fc1b5655655978c0d66c1f7953b5239e703210))

## [1.17.2](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.17.1...comfyui-plugin-v1.17.2) (2026-12-31)


### Bug Fixes

* **comfyui-plugin:** say in the scaffold when a pack is published and how ([0fb8b75](https://github.com/laurigates/claude-plugins/commit/0fb8b7579df507056b6e1a3074fe1822168b804e)), refs [#4270](https://github.com/laurigates/claude-plugins/issues/4270)
* **comfyui-plugin:** take the fleet's bun and compare managed JSON as data ([6e0898d](https://github.com/laurigates/claude-plugins/commit/6e0898d30646b9c9c6dcb44337197cc23be909b2)), refs [#4270](https://github.com/laurigates/claude-plugins/issues/4270)

## [1.17.1](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.17.0...comfyui-plugin-v1.17.1) (2026-12-31)


### Bug Fixes

* stop routing to skills that are being removed ([db5fbf2](https://github.com/laurigates/claude-plugins/commit/db5fbf247c0f1e340f7a129e6048e7bd087bf2cd))

## [1.17.0](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.16.0...comfyui-plugin-v1.17.0) (2026-12-26)


### Features

* **comfyui-plugin:** scaffold packs with the shared tooling standard ([#4231](https://github.com/laurigates/claude-plugins/issues/4231)) ([d4d80d3](https://github.com/laurigates/claude-plugins/commit/d4d80d3833ce5685c25d4a6fc310c1584af0d9da))

## [1.16.0](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.15.21...comfyui-plugin-v1.16.0) (2026-12-25)


### Features

* **adapters:** support OpenCode 2 and keep user agents on install ([#4215](https://github.com/laurigates/claude-plugins/issues/4215)) ([dbff0e1](https://github.com/laurigates/claude-plugins/commit/dbff0e11c4957e9b8db4a5620c87addf049eba37))

## [1.15.21](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.15.20...comfyui-plugin-v1.15.21) (2026-12-24)


### Bug Fixes

* **blueprint-plugin,code-quality-plugin:** show edit cues as advice and clear the [#3992](https://github.com/laurigates/claude-plugins/issues/3992) follow-ups ([#4221](https://github.com/laurigates/claude-plugins/issues/4221)) ([3d84cb3](https://github.com/laurigates/claude-plugins/commit/3d84cb3815ee085f4310f56cc8e8911c644967a7))

## [1.15.20](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.15.19...comfyui-plugin-v1.15.20) (2026-12-24)


### Bug Fixes

* **comfyui-plugin:** keep registry alerts quiet when /install fails ([#4198](https://github.com/laurigates/claude-plugins/issues/4198)) ([c1e1a50](https://github.com/laurigates/claude-plugins/commit/c1e1a50c314dc3ca4c82fd81e20f3667584c8ef2))

## [1.15.19](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.15.18...comfyui-plugin-v1.15.19) (2026-12-24)


### Bug Fixes

* **configure-plugin:** generate App-token steps with client-id ([#4192](https://github.com/laurigates/claude-plugins/issues/4192)) ([75a877d](https://github.com/laurigates/claude-plugins/commit/75a877d5e1a175132e7bd38b19ccc9ca9bcfcb9c))

## [1.15.18](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.15.17...comfyui-plugin-v1.15.18) (2026-12-24)


### Bug Fixes

* **comfyui-plugin:** stop generated packs pinning the host's frontend ([#4190](https://github.com/laurigates/claude-plugins/issues/4190)) ([5b56bab](https://github.com/laurigates/claude-plugins/commit/5b56bab0f030ee776ed59ea500e5740451246d97))

## [1.15.17](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.15.16...comfyui-plugin-v1.15.17) (2026-12-23)


### Bug Fixes

* **hooks-plugin:** stop blocking chained git add and commit ([c97b817](https://github.com/laurigates/claude-plugins/commit/c97b817ea73469c8531297550cfaa93a69b43f6c)), closes [#4072](https://github.com/laurigates/claude-plugins/issues/4072)

## [1.15.16](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.15.15...comfyui-plugin-v1.15.16) (2026-12-23)


### Bug Fixes

* **comfyui-plugin:** correct the plugin content against current docs ([20aee4c](https://github.com/laurigates/claude-plugins/commit/20aee4cade31a3ae52219429b83cc3034111d9fc))

## [1.15.15](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.15.14...comfyui-plugin-v1.15.15) (2026-12-11)


### Bug Fixes

* **comfyui-plugin:** bundle layout_workflow.py and comfy_run.py with their skills ([#4034](https://github.com/laurigates/claude-plugins/issues/4034)) ([e2a73a4](https://github.com/laurigates/claude-plugins/commit/e2a73a4655779dc97c70bb2bf5b52f2da399254a))

## [1.15.14](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.15.13...comfyui-plugin-v1.15.14) (2026-12-05)


### Bug Fixes

* **comfyui-plugin:** key the registry-health dedupe marker on findings and fallback, trust only the bot ([#3985](https://github.com/laurigates/claude-plugins/issues/3985)) ([0a180aa](https://github.com/laurigates/claude-plugins/commit/0a180aab66d40d27717533d909e073e44c8d5674))

## [1.15.13](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.15.12...comfyui-plugin-v1.15.13) (2026-12-05)


### Bug Fixes

* issue convergence round 2 (changelog reviews, verifier rollups, blueprint, configure, grants) ([#3983](https://github.com/laurigates/claude-plugins/issues/3983)) ([b4eb15b](https://github.com/laurigates/claude-plugins/commit/b4eb15b425ce1b60fdef1a1c941eef38789b06e5))

## [1.15.12](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.15.11...comfyui-plugin-v1.15.12) (2026-12-04)


### Bug Fixes

* **comfyui-plugin:** emit the wrapped-or-unwrapped uv.lock jsonpath ([4697707](https://github.com/laurigates/claude-plugins/commit/46977079d6453fc13728d35e1ec0e1761cf38561))

## [1.15.11](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.15.10...comfyui-plugin-v1.15.11) (2026-12-03)


### Bug Fixes

* **comfyui-plugin:** drop the Active-only listing claim from the hygiene test ([76ee66b](https://github.com/laurigates/claude-plugins/commit/76ee66baf1d5e98abc337c4718ae25cf813c660b)), closes [#3696](https://github.com/laurigates/claude-plugins/issues/3696)

## [1.15.10](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.15.9...comfyui-plugin-v1.15.10) (2026-11-26)


### Bug Fixes

* **comfyui-plugin:** exclude .mcp.json from the scaffold's .comfyignore ([#3840](https://github.com/laurigates/claude-plugins/issues/3840)) ([f913f06](https://github.com/laurigates/claude-plugins/commit/f913f065bfc9e90de929deacd73d7b29a35678a2)), closes [#3838](https://github.com/laurigates/claude-plugins/issues/3838)

## [1.15.9](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.15.8...comfyui-plugin-v1.15.9) (2026-11-23)


### Documentation

* **comfyui-plugin:** describe comfy-cli's own venv instead of the pipx path ([#3764](https://github.com/laurigates/claude-plugins/issues/3764)) ([3f12b37](https://github.com/laurigates/claude-plugins/commit/3f12b379c8ebf34606b4c6b8248625b3e6411c9e)), closes [#3524](https://github.com/laurigates/claude-plugins/issues/3524)

## [1.15.8](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.15.7...comfyui-plugin-v1.15.8) (2026-11-23)


### Documentation

* **comfyui-plugin:** document scripted first-load traps in comfyui-pack-live-smoke ([#3754](https://github.com/laurigates/claude-plugins/issues/3754)) ([7f7b287](https://github.com/laurigates/claude-plugins/commit/7f7b287c44fc20113d635d5ae593e9bc91d6c485)), closes [#3742](https://github.com/laurigates/claude-plugins/issues/3742)

## [1.15.7](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.15.6...comfyui-plugin-v1.15.7) (2026-11-20)


### Bug Fixes

* **comfyui-plugin:** make check-fleet-drift.py executable and guard justfile script modes ([#3720](https://github.com/laurigates/claude-plugins/issues/3720)) ([42a4ec7](https://github.com/laurigates/claude-plugins/commit/42a4ec7c7cf44df994540a994656058fdd20c919)), closes [#3695](https://github.com/laurigates/claude-plugins/issues/3695)
* **comfyui-plugin:** move scaffold frontend-types pin to ^1.60.0 ([#3730](https://github.com/laurigates/claude-plugins/issues/3730)) ([8b0f4c9](https://github.com/laurigates/claude-plugins/commit/8b0f4c92925f02c9157c500cef539e9385d40877)), closes [#3705](https://github.com/laurigates/claude-plugins/issues/3705)


### Documentation

* **comfyui-plugin:** replace maintainer-layout paths in comfy-metadata, banner scripts and prose-check ([#3719](https://github.com/laurigates/claude-plugins/issues/3719)) ([944e1da](https://github.com/laurigates/claude-plugins/commit/944e1da7e67d548d235d422ef380be44de78fc50)), closes [#3709](https://github.com/laurigates/claude-plugins/issues/3709)

## [1.15.6](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.15.5...comfyui-plugin-v1.15.6) (2026-11-17)


### Bug Fixes

* **comfyui-plugin:** keep a phantom version visible behind an unchanged Flagged verdict in registry-health ([#3694](https://github.com/laurigates/claude-plugins/issues/3694)) ([6540029](https://github.com/laurigates/claude-plugins/commit/6540029d89f1c3c157a1752c5eeac612ead38268)), closes [#3675](https://github.com/laurigates/claude-plugins/issues/3675) [#2994](https://github.com/laurigates/claude-plugins/issues/2994)
* **skills:** stop test-loop pattern eval and anchor bundled script paths ([#3708](https://github.com/laurigates/claude-plugins/issues/3708)) ([0658c31](https://github.com/laurigates/claude-plugins/commit/0658c313953478603550b4464f71310221b93ddc))

## [1.15.5](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.15.4...comfyui-plugin-v1.15.5) (2026-11-16)


### Bug Fixes

* **repo:** narrow the bare Bash grant in 221 skills and lint full-shell grants ([#3670](https://github.com/laurigates/claude-plugins/issues/3670)) ([bc95ec9](https://github.com/laurigates/claude-plugins/commit/bc95ec96842b386f5c0ce2ff3e105fd5189c97b1))

## [1.15.4](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.15.3...comfyui-plugin-v1.15.4) (2026-11-14)


### Bug Fixes

* **comfyui-plugin:** report Deleted reason and serialise registry-health runs ([#3672](https://github.com/laurigates/claude-plugins/issues/3672)) ([3aaa56c](https://github.com/laurigates/claude-plugins/commit/3aaa56ce5e317dc26d67bd44b6a0d08949657f8e)), closes [#3671](https://github.com/laurigates/claude-plugins/issues/3671)

## [1.15.3](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.15.2...comfyui-plugin-v1.15.3) (2026-11-09)


### Bug Fixes

* **comfyui-plugin:** constrain the comfy-cli mass-update pip step with a pins file ([59e5678](https://github.com/laurigates/claude-plugins/commit/59e56784d286e92cdfff6c21379b3044b6122060)), closes [#3523](https://github.com/laurigates/claude-plugins/issues/3523)

## [1.15.2](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.15.1...comfyui-plugin-v1.15.2) (2026-11-07)


### Bug Fixes

* **comfyui-plugin:** take repo owner, IaC repo and fleet root from context ([#3513](https://github.com/laurigates/claude-plugins/issues/3513)) ([93b29d7](https://github.com/laurigates/claude-plugins/commit/93b29d75dacc964a0e716e9bd94b242f72289076)), closes [#3308](https://github.com/laurigates/claude-plugins/issues/3308)

## [1.15.1](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.15.0...comfyui-plugin-v1.15.1) (2026-11-07)


### Bug Fixes

* **skills:** separate the pack and module scaffolds from their orchestrators ([#3498](https://github.com/laurigates/claude-plugins/issues/3498)) ([95a9627](https://github.com/laurigates/claude-plugins/commit/95a96278968703d3b84624aea30e67f4aa13edd4)), closes [#2244](https://github.com/laurigates/claude-plugins/issues/2244)

## [1.15.0](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.14.5...comfyui-plugin-v1.15.0) (2026-11-02)


### Features

* **scripts:** guard placement phrases in the positional-reference check ([22be666](https://github.com/laurigates/claude-plugins/commit/22be666dccbff2f319055b78db28d3cdb76b51ae)), closes [#2955](https://github.com/laurigates/claude-plugins/issues/2955)

## [1.14.5](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.14.4...comfyui-plugin-v1.14.5) (2026-10-29)


### Bug Fixes

* **comfyui-plugin:** stop registry-health repeating unchanged alerts ([#3196](https://github.com/laurigates/claude-plugins/issues/3196)) ([0d45506](https://github.com/laurigates/claude-plugins/commit/0d4550675e6ee797c859ff5e86b9ebd1ad909367))

## [1.14.4](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.14.3...comfyui-plugin-v1.14.4) (2026-10-29)


### Documentation

* **comfyui-plugin:** record the gitops dependency of the web/dist gate ([#3210](https://github.com/laurigates/claude-plugins/issues/3210)) ([c52c520](https://github.com/laurigates/claude-plugins/commit/c52c520a224109b66fb4e6d966aad7b93e576374))

## [1.14.3](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.14.2...comfyui-plugin-v1.14.3) (2026-10-20)


### Documentation

* **comfyui-plugin:** use the marketplace name in the install command ([#3133](https://github.com/laurigates/claude-plugins/issues/3133)) ([ac63cac](https://github.com/laurigates/claude-plugins/commit/ac63cacffea2729eb3b75f239ebb6fd74747ad6b))

## [1.14.2](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.14.1...comfyui-plugin-v1.14.2) (2026-10-17)


### Documentation

* **comfyui-plugin:** say Deleted versions are expected to fall back like Banned ([a136bca](https://github.com/laurigates/claude-plugins/commit/a136bca38b0436f007619d33cbd56e6e2d080c3a)), closes [#2994](https://github.com/laurigates/claude-plugins/issues/2994)

## [1.14.1](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.14.0...comfyui-plugin-v1.14.1) (2026-10-13)


### Bug Fixes

* **comfyui-plugin:** report Deleted registry versions and skip empty status reasons ([#3053](https://github.com/laurigates/claude-plugins/issues/3053)) ([4a3f9ad](https://github.com/laurigates/claude-plugins/commit/4a3f9ad90844920a3444a777ad371f7ba786599c))

## [1.14.0](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.13.14...comfyui-plugin-v1.14.0) (2026-10-10)


### Features

* **configure-plugin:** adopt release-please-action v5, scope the Renovate runner requirement, and emit default_stages ([#2985](https://github.com/laurigates/claude-plugins/issues/2985)) ([82ce48a](https://github.com/laurigates/claude-plugins/commit/82ce48a69f940ef4d252e096b05c89e4fe38f73f))

## [1.13.14](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.13.13...comfyui-plugin-v1.13.14) (2026-10-10)


### Bug Fixes

* **comfyui-plugin:** report a shared-file plurality as SHARED_SPLIT, not a fleet majority ([#2971](https://github.com/laurigates/claude-plugins/issues/2971)) ([5194f59](https://github.com/laurigates/claude-plugins/commit/5194f59d629ed8fa518df472ab542366c35e037b))

## [1.13.13](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.13.12...comfyui-plugin-v1.13.13) (2026-10-10)


### Performance

* **skills:** allow Haiku 5.5 within measured limits and run mechanical skills on it ([#3019](https://github.com/laurigates/claude-plugins/issues/3019)) ([21a20f2](https://github.com/laurigates/claude-plugins/commit/21a20f2c8157bdc22ed9ed2d9fb608c9d9136230))

## [1.13.12](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.13.11...comfyui-plugin-v1.13.12) (2026-10-10)


### Bug Fixes

* **scripts:** sweep printf|echo "$var" | grep -q from every pipefail suite and widen lint Check 6 ([#2996](https://github.com/laurigates/claude-plugins/issues/2996)) ([32f124d](https://github.com/laurigates/claude-plugins/commit/32f124d41f428967305ef6beb564fd8ebc1f3279))

## [1.13.11](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.13.10...comfyui-plugin-v1.13.11) (2026-10-09)


### Bug Fixes

* **comfyui-plugin:** separate Banned from Flagged in the registry-health template ([#2965](https://github.com/laurigates/claude-plugins/issues/2965)) ([db26601](https://github.com/laurigates/claude-plugins/commit/db26601cd2ac921fb57c2306d581f69a337c7a3f))

## [1.13.10](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.13.9...comfyui-plugin-v1.13.10) (2026-10-07)


### Bug Fixes

* **skills:** point at anchors, not directions — ratchet + reference-file guard ([#2941](https://github.com/laurigates/claude-plugins/issues/2941)) ([47b65fa](https://github.com/laurigates/claude-plugins/commit/47b65faf0fd141ca5dff9cf435717196e385b115))

## [1.13.9](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.13.8...comfyui-plugin-v1.13.9) (2026-10-07)


### Code Refactoring

* **comfyui-plugin:** move reference material out of oversized SKILL.md bodies ([#2918](https://github.com/laurigates/claude-plugins/issues/2918)) ([03ce4d7](https://github.com/laurigates/claude-plugins/commit/03ce4d74ebd25219e85bc3d3fb71113649faf1bd))

## [1.13.8](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.13.7...comfyui-plugin-v1.13.8) (2026-09-24)


### Bug Fixes

* **comfyui-plugin:** back-port fleet-leading workflows into the pack scaffold ([#2763](https://github.com/laurigates/claude-plugins/issues/2763)) ([b7d4da4](https://github.com/laurigates/claude-plugins/commit/b7d4da4b91937f39be3fb35499b6d13fb74edbc6))

## [1.13.7](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.13.6...comfyui-plugin-v1.13.7) (2026-08-16)


### Bug Fixes

* **comfyui-plugin:** back-port the registry-health Pending guard, stop emitting renovate.yml ([#2416](https://github.com/laurigates/claude-plugins/issues/2416)) ([f137df6](https://github.com/laurigates/claude-plugins/commit/f137df6209f0f51f82c5fc266b5b30878e99fa1a))

## [1.13.6](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.13.5...comfyui-plugin-v1.13.6) (2026-08-14)


### Bug Fixes

* **comfyui-plugin:** rewrite the gesture skeleton onto a first-pointerdown hit test ([#2388](https://github.com/laurigates/claude-plugins/issues/2388)) ([82e42b5](https://github.com/laurigates/claude-plugins/commit/82e42b55423d7840a394813534cc52b1d8f2918d)), closes [#2383](https://github.com/laurigates/claude-plugins/issues/2383)

## [1.13.5](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.13.4...comfyui-plugin-v1.13.5) (2026-08-14)


### Documentation

* **comfyui-plugin:** surface include_status_reason in an agentic-optimization row ([#2387](https://github.com/laurigates/claude-plugins/issues/2387)) ([1306040](https://github.com/laurigates/claude-plugins/commit/1306040b6a971810d0f76259f68dcb9312b1c0a9)), closes [#2346](https://github.com/laurigates/claude-plugins/issues/2346)

## [1.13.4](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.13.3...comfyui-plugin-v1.13.4) (2026-08-13)


### Bug Fixes

* **comfyui-plugin:** scaffold standalone packs onto the Touch Tools hub ([#2381](https://github.com/laurigates/claude-plugins/issues/2381)) ([428f87d](https://github.com/laurigates/claude-plugins/commit/428f87d4acb0e0683caff6063c14e424c81e5f02))


### Documentation

* **comfyui-plugin:** record persistent per-publisher Discord thread convention ([#2378](https://github.com/laurigates/claude-plugins/issues/2378)) ([daa598f](https://github.com/laurigates/claude-plugins/commit/daa598f008d1a4aea4db917409c2d64887b03ffc)), closes [#2348](https://github.com/laurigates/claude-plugins/issues/2348)

## [1.13.3](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.13.2...comfyui-plugin-v1.13.3) (2026-08-07)


### Code Refactoring

* **comfyui-plugin:** split comfyui-node-scaffold across references/ ([#2293](https://github.com/laurigates/claude-plugins/issues/2293)) ([0dca17d](https://github.com/laurigates/claude-plugins/commit/0dca17dc1cde5514d8f0f007e7884ca931c2f97d)), closes [#2143](https://github.com/laurigates/claude-plugins/issues/2143)

## [1.13.2](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.13.1...comfyui-plugin-v1.13.2) (2026-08-07)


### Bug Fixes

* **comfyui-plugin:** back-port the modal-kit pin and uv.lock updater into the scaffold ([#2291](https://github.com/laurigates/claude-plugins/issues/2291)) ([2313db7](https://github.com/laurigates/claude-plugins/commit/2313db7ab937222dbb0487cbf83daf0be851e76f)), closes [#2186](https://github.com/laurigates/claude-plugins/issues/2186) [#2187](https://github.com/laurigates/claude-plugins/issues/2187)

## [1.13.1](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.13.0...comfyui-plugin-v1.13.1) (2026-08-05)


### Documentation

* **comfyui:** a widget name is not proof of its option source ([#2269](https://github.com/laurigates/claude-plugins/issues/2269)) ([923fa57](https://github.com/laurigates/claude-plugins/commit/923fa57731caee06723fd375ab11fefe14357a4b))

## [1.13.0](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.12.0...comfyui-plugin-v1.13.0) (2026-07-31)


### Features

* **scripts:** lint skills that grant Bash without running shell ([#2254](https://github.com/laurigates/claude-plugins/issues/2254)) ([45b827b](https://github.com/laurigates/claude-plugins/commit/45b827b6e0211ae02102e1ddaab54601fc5486f6)), closes [#2250](https://github.com/laurigates/claude-plugins/issues/2250)

## [1.12.0](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.11.0...comfyui-plugin-v1.12.0) (2026-07-30)


### Features

* **comfyui-plugin:** gate the sub-family accent in the fleet-drift checker ([#2247](https://github.com/laurigates/claude-plugins/issues/2247)) ([2aac8e0](https://github.com/laurigates/claude-plugins/commit/2aac8e072a450f2f7af243352aadf431a56d45d8)), closes [#1877](https://github.com/laurigates/claude-plugins/issues/1877)

## [1.11.0](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.10.0...comfyui-plugin-v1.11.0) (2026-07-30)


### Features

* **comfyui-plugin:** let the scaffold emit the documented sub-family accent ([#2243](https://github.com/laurigates/claude-plugins/issues/2243)) ([3611ac2](https://github.com/laurigates/claude-plugins/commit/3611ac2ab63477b026a4896116ab86d3f1da4e43))

## [1.10.0](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.9.8...comfyui-plugin-v1.10.0) (2026-07-30)


### Features

* **comfyui-plugin:** add a deterministic fleet-drift checker for the pack repos ([#2238](https://github.com/laurigates/claude-plugins/issues/2238)) ([065ed95](https://github.com/laurigates/claude-plugins/commit/065ed9571e0517c2c9477227b0db173b6aab5f13))

## [1.9.8](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.9.7...comfyui-plugin-v1.9.8) (2026-07-30)


### Bug Fixes

* **comfyui-plugin:** make the two finishing-pass gates agree on an undeclared Banner ([#2233](https://github.com/laurigates/claude-plugins/issues/2233)) ([769fab2](https://github.com/laurigates/claude-plugins/commit/769fab2dcd18433b01da2d6489dc44825e21b9eb)), closes [#1877](https://github.com/laurigates/claude-plugins/issues/1877)

## [1.9.7](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.9.6...comfyui-plugin-v1.9.7) (2026-07-29)


### Documentation

* **comfyui-plugin:** add a skills index, installation, and the finishing-pass gate ([#2229](https://github.com/laurigates/claude-plugins/issues/2229)) ([953cba1](https://github.com/laurigates/claude-plugins/commit/953cba13d09ebfe449bb21ae83263fa44c03b217))

## [1.9.6](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.9.5...comfyui-plugin-v1.9.6) (2026-07-29)


### Bug Fixes

* **comfyui-plugin:** gate the scaffold finishing pass instead of printing it ([#2226](https://github.com/laurigates/claude-plugins/issues/2226)) ([96bb015](https://github.com/laurigates/claude-plugins/commit/96bb015ae19f9703badeaefdad747e7a6b9f3ac6)), closes [#1877](https://github.com/laurigates/claude-plugins/issues/1877)

## [1.9.5](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.9.4...comfyui-plugin-v1.9.5) (2026-07-28)


### Bug Fixes

* **comfyui-plugin:** remove personal-install details from public skills ([#2180](https://github.com/laurigates/claude-plugins/issues/2180)) ([ce0c91f](https://github.com/laurigates/claude-plugins/commit/ce0c91f54b434a40b1a4a9468fb56f3c667ff9cb))

## [1.9.4](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.9.3...comfyui-plugin-v1.9.4) (2026-07-27)


### Code Refactoring

* **comfyui-plugin,foundryvtt-plugin:** give the gitops adoption procedure one owner ([#2153](https://github.com/laurigates/claude-plugins/issues/2153)) ([b09c500](https://github.com/laurigates/claude-plugins/commit/b09c5000fbcf1a0cc5180332fcb05fcdb316a2b8)), closes [#2137](https://github.com/laurigates/claude-plugins/issues/2137)

## [1.9.3](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.9.2...comfyui-plugin-v1.9.3) (2026-07-27)


### Bug Fixes

* **comfyui-node-scaffold:** unbreak bun install, gate placeholder art, fit the banner tagline ([9c8f5f4](https://github.com/laurigates/claude-plugins/commit/9c8f5f47c2633a4e40d59ecaaea629af0517f59e))

## [1.9.2](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.9.1...comfyui-plugin-v1.9.2) (2026-07-17)


### Bug Fixes

* **comfyui:** scaffold family-spec icon/banner + document the framing gate ([#2096](https://github.com/laurigates/claude-plugins/issues/2096)) ([d5c92eb](https://github.com/laurigates/claude-plugins/commit/d5c92ebc9895c98778c22ff70066fc8221f32b16))

## [1.9.1](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.9.0...comfyui-plugin-v1.9.1) (2026-07-16)


### Bug Fixes

* **comfyui-plugin:** registry security-scan knowledge + scan-surface hardening in scaffold ([#2070](https://github.com/laurigates/claude-plugins/issues/2070)) ([bb5547d](https://github.com/laurigates/claude-plugins/commit/bb5547d3c347020e68e8b988b52e83071fc037ce))

## [1.9.0](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.8.0...comfyui-plugin-v1.9.0) (2026-07-14)


### Features

* **comfyui-plugin:** add comfy-corpus-validation skill ([#2062](https://github.com/laurigates/claude-plugins/issues/2062)) ([cb82302](https://github.com/laurigates/claude-plugins/commit/cb823022396ef160a5d5ce83b3ab5e7ecf085fca))

## [1.8.0](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.7.0...comfyui-plugin-v1.8.0) (2026-07-07)


### Features

* **comfyui-plugin:** add shared ComfyUI reference skills for authoring, registry lifecycle, and live-smoke ([#2025](https://github.com/laurigates/claude-plugins/issues/2025)) ([c887f6e](https://github.com/laurigates/claude-plugins/commit/c887f6e967a5f1954efea57848a2e0e973944274))

## [1.7.0](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.6.1...comfyui-plugin-v1.7.0) (2026-07-04)


### Features

* **comfyui-plugin:** add shim variant to comfyui-node-scaffold ([#1944](https://github.com/laurigates/claude-plugins/issues/1944)) ([d00f061](https://github.com/laurigates/claude-plugins/commit/d00f06174f2b410ae2d395a4cb9355666eeb96b2))

## [1.6.1](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.6.0...comfyui-plugin-v1.6.1) (2026-07-02)


### Documentation

* replace Scalr references with the tofu-in-GitHub-Actions gitops flow ([#1907](https://github.com/laurigates/claude-plugins/issues/1907)) ([be6d80c](https://github.com/laurigates/claude-plugins/commit/be6d80cafeaf29de2ce18cebb1a67819a2f3a2b9))

## [1.6.0](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.5.0...comfyui-plugin-v1.6.0) (2026-07-01)


### Features

* **comfyui-plugin:** emit registry finishing pass in node scaffold ([#1896](https://github.com/laurigates/claude-plugins/issues/1896)) ([7b82106](https://github.com/laurigates/claude-plugins/commit/7b82106d5e3fa7894bea081f5e4c60f14aca3301))

## [1.5.0](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.4.4...comfyui-plugin-v1.5.0) (2026-06-28)


### Features

* **comfyui-plugin:** add standalone-modal scaffold variant for no-widgets packs ([#1857](https://github.com/laurigates/claude-plugins/issues/1857)) ([729d24b](https://github.com/laurigates/claude-plugins/commit/729d24b30ca1a95910dee711378f5dc4c9f22488))

## [1.4.4](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.4.3...comfyui-plugin-v1.4.4) (2026-06-28)


### Bug Fixes

* **comfyui-plugin:** scaffold publish.yml uses native comfy-cli changelog ([#1846](https://github.com/laurigates/claude-plugins/issues/1846)) ([7554d66](https://github.com/laurigates/claude-plugins/commit/7554d6658e63da6f9a987ff3705d6b69669b2381))

## [1.4.3](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.4.2...comfyui-plugin-v1.4.3) (2026-06-27)


### Bug Fixes

* **comfyui-node-scaffold:** track web/dist instead of gitignoring it ([#1834](https://github.com/laurigates/claude-plugins/issues/1834)) ([4f943b3](https://github.com/laurigates/claude-plugins/commit/4f943b3e82a7e32b44f34355c4b7a4287f7fdc50))

## [1.4.2](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.4.1...comfyui-plugin-v1.4.2) (2026-06-20)


### Bug Fixes

* **comfyui-plugin:** scaffold ships .comfyignore + 3-part frontend-package pin ([#1714](https://github.com/laurigates/claude-plugins/issues/1714)) ([9a69849](https://github.com/laurigates/claude-plugins/commit/9a698490ce19d8e69bde63f943725b091aa50588))

## [1.4.1](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.4.0...comfyui-plugin-v1.4.1) (2026-06-12)


### Bug Fixes

* **kubernetes-plugin:** anchor kubectl/helm hook on command position ([#1583](https://github.com/laurigates/claude-plugins/issues/1583)) ([3770104](https://github.com/laurigates/claude-plugins/commit/3770104d345f7985eee55a5b9fb0ee8cc67ca557))

## [1.4.0](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.3.1...comfyui-plugin-v1.4.0) (2026-06-11)


### Features

* cold-read-gate + workflow-verify-before-filing skills ([#1588](https://github.com/laurigates/claude-plugins/issues/1588)) ([cec93b3](https://github.com/laurigates/claude-plugins/commit/cec93b3e4024cb02d29c962e6e809f82bfa08d60))

## [1.3.1](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.3.0...comfyui-plugin-v1.3.1) (2026-06-10)


### Bug Fixes

* **comfyui-plugin:** sync scaffold publish.yml with live packs ([#1579](https://github.com/laurigates/claude-plugins/issues/1579)) ([a3da889](https://github.com/laurigates/claude-plugins/commit/a3da889d89f7804c404d2ab959ec3375026db70b))

## [1.3.0](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.2.0...comfyui-plugin-v1.3.0) (2026-06-06)


### Features

* **comfyui-plugin:** scaffold TypeScript + bun build packs (consume comfy-modal-kit) ([#1528](https://github.com/laurigates/claude-plugins/issues/1528)) ([7ee2a1b](https://github.com/laurigates/claude-plugins/commit/7ee2a1bdf5d1a4a0b09c6441d3d9f6ea2038b873))

## [1.2.0](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.1.0...comfyui-plugin-v1.2.0) (2026-06-06)


### Features

* **comfyui-plugin:** add comfyui-screenshot-pipeline skill ([#1521](https://github.com/laurigates/claude-plugins/issues/1521)) ([9d10996](https://github.com/laurigates/claude-plugins/commit/9d109964da531044ba9ed48d1768e31fd54469cc))

## [1.1.0](https://github.com/laurigates/claude-plugins/compare/comfyui-plugin-v1.0.0...comfyui-plugin-v1.1.0) (2026-06-04)


### Features

* **comfyui-plugin:** add ComfyUI node-pack lifecycle plugin ([#1502](https://github.com/laurigates/claude-plugins/issues/1502)) ([bc0b29e](https://github.com/laurigates/claude-plugins/commit/bc0b29e89204775b15dd887b159d231788cabbd8))
