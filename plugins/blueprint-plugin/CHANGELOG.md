# Changelog

## [3.54.1](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.54.0...blueprint-plugin-v3.54.1) (2027-01-01)


### Bug Fixes

* **blueprint-plugin:** keep missing frontmatter an error in the commit gate ([fc4d70a](https://github.com/laurigates/claude-plugins/commit/fc4d70a3421b1f8ae3478a08994b8a4063938fba)), refs [#4299](https://github.com/laurigates/claude-plugins/issues/4299)
* **blueprint-plugin:** warn on documents that never had frontmatter ([601cc75](https://github.com/laurigates/claude-plugins/commit/601cc753d2ffd487fc0cad91d4d4b36bfd5a4cac)), refs [#3992](https://github.com/laurigates/claude-plugins/issues/3992)


### Documentation

* **blueprint-plugin:** describe --strict in the schema checker's contract ([7e9543b](https://github.com/laurigates/claude-plugins/commit/7e9543bcb582bd847f99507a2620eda8ca711a48)), refs [#4299](https://github.com/laurigates/claude-plugins/issues/4299)

## [3.54.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.53.0...blueprint-plugin-v3.54.0) (2026-12-31)


### Features

* **blueprint-plugin:** append the version marker to block messages ([4cdfe9a](https://github.com/laurigates/claude-plugins/commit/4cdfe9a2614dcd2260ba355657c84787ea7772f8)), refs [#3532](https://github.com/laurigates/claude-plugins/issues/3532)

## [3.53.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.52.14...blueprint-plugin-v3.53.0) (2026-12-25)


### Features

* **adapters:** support OpenCode 2 and keep user agents on install ([#4215](https://github.com/laurigates/claude-plugins/issues/4215)) ([dbff0e1](https://github.com/laurigates/claude-plugins/commit/dbff0e11c4957e9b8db4a5620c87addf049eba37))

## [3.52.14](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.52.13...blueprint-plugin-v3.52.14) (2026-12-24)


### Bug Fixes

* **skills:** stop 34 skills failing to load, and report exec-capable grants ([#4225](https://github.com/laurigates/claude-plugins/issues/4225)) ([5533a8a](https://github.com/laurigates/claude-plugins/commit/5533a8a703338780a47ee6f5d2ff534d80d83823))

## [3.52.13](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.52.12...blueprint-plugin-v3.52.13) (2026-12-24)


### Bug Fixes

* **blueprint-plugin,code-quality-plugin:** show edit cues as advice and clear the [#3992](https://github.com/laurigates/claude-plugins/issues/3992) follow-ups ([#4221](https://github.com/laurigates/claude-plugins/issues/4221)) ([3d84cb3](https://github.com/laurigates/claude-plugins/commit/3d84cb3815ee085f4310f56cc8e8911c644967a7))

## [3.52.12](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.52.11...blueprint-plugin-v3.52.12) (2026-12-23)


### Bug Fixes

* **blueprint-plugin:** name missing sections, skip templates, never pass an unchecked document ([ea554d0](https://github.com/laurigates/claude-plugins/commit/ea554d09ef855b2e417a5382e3c645ba4bedd5b5)), closes [#4141](https://github.com/laurigates/claude-plugins/issues/4141)

## [3.52.11](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.52.10...blueprint-plugin-v3.52.11) (2026-12-23)


### Bug Fixes

* **blueprint-plugin:** correct the plugin content against current docs ([e1c0d58](https://github.com/laurigates/claude-plugins/commit/e1c0d58c96b9a7b5dfff73f9d7cc74a50f8c6ee5))

## [3.52.10](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.52.9...blueprint-plugin-v3.52.10) (2026-12-23)


### Bug Fixes

* **blueprint-plugin:** align the manifest and tracker schemas with real files ([#4158](https://github.com/laurigates/claude-plugins/issues/4158)) ([0bd809c](https://github.com/laurigates/claude-plugins/commit/0bd809c6096491ef05b99bcbda81ee75eb7273bf))

## [3.52.9](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.52.8...blueprint-plugin-v3.52.9) (2026-12-22)


### Bug Fixes

* **blueprint-plugin:** scope curated library rules with paths ([8d9e3f6](https://github.com/laurigates/claude-plugins/commit/8d9e3f6f62bd55303adfe886c8f2903b4c32b030)), closes [#2738](https://github.com/laurigates/claude-plugins/issues/2738)

## [3.52.8](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.52.7...blueprint-plugin-v3.52.8) (2026-12-19)


### Bug Fixes

* **blueprint-plugin:** keep manifest-only issue links when frontmatter omits the key ([#4109](https://github.com/laurigates/claude-plugins/issues/4109)) ([8d679b6](https://github.com/laurigates/claude-plugins/commit/8d679b61fafcb7e54fbb73db3a9c9bdbd58fd9fd)), closes [#4108](https://github.com/laurigates/claude-plugins/issues/4108)

## [3.52.7](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.52.6...blueprint-plugin-v3.52.7) (2026-12-07)


### Bug Fixes

* **blueprint-plugin:** drop the last two repeated report labels ([c8653f9](https://github.com/laurigates/claude-plugins/commit/c8653f96f86435a0988906b54344d7ca040911d9)), closes [#3887](https://github.com/laurigates/claude-plugins/issues/3887)

## [3.52.6](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.52.5...blueprint-plugin-v3.52.6) (2026-12-05)


### Bug Fixes

* issue convergence round 2 (changelog reviews, verifier rollups, blueprint, configure, grants) ([#3983](https://github.com/laurigates/claude-plugins/issues/3983)) ([b4eb15b](https://github.com/laurigates/claude-plugins/commit/b4eb15b425ce1b60fdef1a1c941eef38789b06e5))

## [3.52.5](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.52.4...blueprint-plugin-v3.52.5) (2026-12-03)


### Bug Fixes

* **session-plugin:** stop the end nudge advertising the per-task loop ([d0d0068](https://github.com/laurigates/claude-plugins/commit/d0d0068899f7fcb2d5b145c22eacd78db3940e04)), closes [#2360](https://github.com/laurigates/claude-plugins/issues/2360)

## [3.52.4](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.52.3...blueprint-plugin-v3.52.4) (2026-12-03)


### Bug Fixes

* **skills:** unpin model-loaded sonnet skills, set effort on the rest ([dd535dc](https://github.com/laurigates/claude-plugins/commit/dd535dc43d4bf07572e8a0756b6d1585f9b133fd)), closes [#3957](https://github.com/laurigates/claude-plugins/issues/3957)

## [3.52.3](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.52.2...blueprint-plugin-v3.52.3) (2026-11-29)


### Bug Fixes

* **blueprint-plugin:** keep recorded status and title when the id-registry sweep has none ([#3902](https://github.com/laurigates/claude-plugins/issues/3902)) ([0f690b0](https://github.com/laurigates/claude-plugins/commit/0f690b0eb28610218bc435d5697555a41dae4ce3)), closes [#3865](https://github.com/laurigates/claude-plugins/issues/3865)
* **blueprint-plugin:** silence structural cue without a manifest, mark cues advisory ([#3898](https://github.com/laurigates/claude-plugins/issues/3898)) ([fe9b3e5](https://github.com/laurigates/claude-plugins/commit/fe9b3e5ad30052f673083b9dab9c9c5f87faf89b)), closes [#3799](https://github.com/laurigates/claude-plugins/issues/3799)

## [3.52.2](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.52.1...blueprint-plugin-v3.52.2) (2026-11-28)


### Bug Fixes

* **blueprint-plugin:** drop the literal plugin version in generate-rules and the repeated labels in tracker-status ([#3887](https://github.com/laurigates/claude-plugins/issues/3887)) ([12d0d3f](https://github.com/laurigates/claude-plugins/commit/12d0d3f792585ef8736310cf066374cb84ca22ef)), closes [#3666](https://github.com/laurigates/claude-plugins/issues/3666)

## [3.52.1](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.52.0...blueprint-plugin-v3.52.1) (2026-11-28)


### Bug Fixes

* **blueprint-plugin:** retire structure.has_ai_docs from templates and upgrade ([#3877](https://github.com/laurigates/claude-plugins/issues/3877)) ([8913c3e](https://github.com/laurigates/claude-plugins/commit/8913c3e4373ecec41368f21895fd8527dd663f01)), closes [#3610](https://github.com/laurigates/claude-plugins/issues/3610)

## [3.52.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.51.11...blueprint-plugin-v3.52.0) (2026-11-17)


### Features

* **blueprint-plugin:** one id-registry engine for hook and sweep; sync-ids reports engine drift ([#3697](https://github.com/laurigates/claude-plugins/issues/3697)) ([67eeb28](https://github.com/laurigates/claude-plugins/commit/67eeb289b10ea28f0b27699f6132c4141e3bd002))


### Code Refactoring

* **blueprint-plugin:** give blueprint-generate-rules an Execution spine ([#3698](https://github.com/laurigates/claude-plugins/issues/3698)) ([090b211](https://github.com/laurigates/claude-plugins/commit/090b211db0fa4594f04e06753ef53c7e4d9bbb81)), closes [#3667](https://github.com/laurigates/claude-plugins/issues/3667) [#2779](https://github.com/laurigates/claude-plugins/issues/2779)
* **blueprint-plugin:** give blueprint-promote step headings ([#3700](https://github.com/laurigates/claude-plugins/issues/3700)) ([230dcf7](https://github.com/laurigates/claude-plugins/commit/230dcf7ce1161dfb53deb764cd5b11942a52a214)), closes [#3667](https://github.com/laurigates/claude-plugins/issues/3667) [#2779](https://github.com/laurigates/claude-plugins/issues/2779)
* **blueprint-plugin:** give blueprint-rules an Execution spine ([#3699](https://github.com/laurigates/claude-plugins/issues/3699)) ([ae6bec6](https://github.com/laurigates/claude-plugins/commit/ae6bec647e4a6268f3529b76d1f8aea423e78f9c)), closes [#3667](https://github.com/laurigates/claude-plugins/issues/3667) [#2779](https://github.com/laurigates/claude-plugins/issues/2779)

## [3.51.11](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.51.10...blueprint-plugin-v3.51.11) (2026-11-16)


### Bug Fixes

* **repo:** narrow the bare Bash grant in 221 skills and lint full-shell grants ([#3670](https://github.com/laurigates/claude-plugins/issues/3670)) ([bc95ec9](https://github.com/laurigates/claude-plugins/commit/bc95ec96842b386f5c0ce2ff3e105fd5189c97b1))

## [3.51.10](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.51.9...blueprint-plugin-v3.51.10) (2026-11-15)


### Bug Fixes

* **blueprint-plugin:** fold multi-line plain scalars in the frontmatter parser ([85ea8d9](https://github.com/laurigates/claude-plugins/commit/85ea8d997b25528051ada6f16c2bb7a3bde6bc35)), closes [#3642](https://github.com/laurigates/claude-plugins/issues/3642)
* **repo:** drop command substitutions that void bundled-script grants and guard them marketplace-wide ([#3663](https://github.com/laurigates/claude-plugins/issues/3663)) ([7b76407](https://github.com/laurigates/claude-plugins/commit/7b7640740c4dba42bb4e491f7ca44f1df8b1f720))


### Code Refactoring

* **blueprint-plugin:** give blueprint-feature-tracker-status an Execution spine ([#3664](https://github.com/laurigates/claude-plugins/issues/3664)) ([1767934](https://github.com/laurigates/claude-plugins/commit/1767934c728f3d0824624dd427becffc7fcaff5c)), closes [#2779](https://github.com/laurigates/claude-plugins/issues/2779)
* **blueprint-plugin:** give blueprint-sync an Execution spine with step headings ([#3665](https://github.com/laurigates/claude-plugins/issues/3665)) ([f89ea38](https://github.com/laurigates/claude-plugins/commit/f89ea38d207e2e86f29c17ae8deb330a9b1c9f63)), closes [#2779](https://github.com/laurigates/claude-plugins/issues/2779)

## [3.51.9](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.51.8...blueprint-plugin-v3.51.9) (2026-11-14)


### Bug Fixes

* **blueprint-plugin:** name only manifest-enabled tasks in structural cue ([#3673](https://github.com/laurigates/claude-plugins/issues/3673)) ([aeac3d3](https://github.com/laurigates/claude-plugins/commit/aeac3d37ba87fb9cf7680faa813957e63667dc98)), closes [#3648](https://github.com/laurigates/claude-plugins/issues/3648)

## [3.51.8](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.51.7...blueprint-plugin-v3.51.8) (2026-11-14)


### Bug Fixes

* **testing-plugin,blueprint-plugin,configure-plugin:** add the meta fields bundled workflow templates lacked ([2cfaa15](https://github.com/laurigates/claude-plugins/commit/2cfaa15e81a128f128db2671431a6a9723028a28))

## [3.51.7](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.51.6...blueprint-plugin-v3.51.7) (2026-11-13)


### Bug Fixes

* **code-quality-plugin:** skip preflight cue on version-only manifest edits ([#3636](https://github.com/laurigates/claude-plugins/issues/3636)) ([b3d7454](https://github.com/laurigates/claude-plugins/commit/b3d7454bc1f5f7b6a74132fc0fdff7e26af47ca6))

## [3.51.6](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.51.5...blueprint-plugin-v3.51.6) (2026-11-10)


### Bug Fixes

* **blueprint-plugin:** read frontmatter only when it opens the file in the sync-ids sweep ([#3544](https://github.com/laurigates/claude-plugins/issues/3544)) ([ff56a8a](https://github.com/laurigates/claude-plugins/commit/ff56a8a1624736767719892f51e45cd853dd3e0c))

## [3.51.5](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.51.4...blueprint-plugin-v3.51.5) (2026-11-07)


### Code Refactoring

* **blueprint-plugin:** give blueprint-status an Execution spine with step headings ([#3511](https://github.com/laurigates/claude-plugins/issues/3511)) ([05862f3](https://github.com/laurigates/claude-plugins/commit/05862f30a384bfa95a3fecf6d2ce371a61e7e5d3)), closes [#2779](https://github.com/laurigates/claude-plugins/issues/2779)

## [3.51.4](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.51.3...blueprint-plugin-v3.51.4) (2026-11-07)


### Bug Fixes

* **health-plugin:** config-drift dates content changes, not renames ([#3455](https://github.com/laurigates/claude-plugins/issues/3455)) ([da439c8](https://github.com/laurigates/claude-plugins/commit/da439c883bdc163ee2101f7b70a07603dce33897))

## [3.51.3](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.51.2...blueprint-plugin-v3.51.3) (2026-11-07)


### Code Refactoring

* **blueprint-plugin:** give blueprint-upgrade an Execution spine with step headings ([#3462](https://github.com/laurigates/claude-plugins/issues/3462)) ([bfdc7ff](https://github.com/laurigates/claude-plugins/commit/bfdc7ff9c80c9c1b0555801ccbffa47bb6dd9ca8)), closes [#2779](https://github.com/laurigates/claude-plugins/issues/2779)

## [3.51.2](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.51.1...blueprint-plugin-v3.51.2) (2026-11-06)


### Bug Fixes

* **skills:** unescape quotes in the remaining context find commands ([#3410](https://github.com/laurigates/claude-plugins/issues/3410)) ([ee44ac9](https://github.com/laurigates/claude-plugins/commit/ee44ac94e07a0ca87312918438df708b944f8378)), closes [#3207](https://github.com/laurigates/claude-plugins/issues/3207)

## [3.51.1](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.51.0...blueprint-plugin-v3.51.1) (2026-11-04)


### Code Refactoring

* **blueprint-plugin:** move blueprint-derive-plans detail to REFERENCE.md ([2e90bf9](https://github.com/laurigates/claude-plugins/commit/2e90bf94567d4a27f4e1847b18a99a07bdeb47a3))
* **blueprint-plugin:** move blueprint-story-reconcile detail to REFERENCE.md ([91a382d](https://github.com/laurigates/claude-plugins/commit/91a382df25228689b2b30bbc62e543fd184518d1))
* **blueprint-plugin:** move blueprint-upgrade detail to REFERENCE.md ([a2b2190](https://github.com/laurigates/claude-plugins/commit/a2b21903af584415779fb39f4edfaa1309dc3257))
* **blueprint-plugin:** move blueprint-work-order detail to REFERENCE.md ([e37a830](https://github.com/laurigates/claude-plugins/commit/e37a8305a357f2e60db8cdb2c1e48a2e919fb029))

## [3.51.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.50.0...blueprint-plugin-v3.51.0) (2026-11-03)


### Features

* **blueprint-plugin:** add a structural git merge driver for manifest.json ([#3393](https://github.com/laurigates/claude-plugins/issues/3393)) ([6a129dc](https://github.com/laurigates/claude-plugins/commit/6a129dc86145aca6e1ba36c15ae4ea5a1ab59886))

## [3.50.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.49.0...blueprint-plugin-v3.50.0) (2026-11-03)


### Features

* **blueprint-plugin:** ship a five-section ADR template ([375a679](https://github.com/laurigates/claude-plugins/commit/375a67969b8cf606d9f021ff895c2782a5c9f542)), closes [#2702](https://github.com/laurigates/claude-plugins/issues/2702)


### Bug Fixes

* **blueprint-plugin:** batch the autorun sync-ids sweep and report killed runs ([8866dd4](https://github.com/laurigates/claude-plugins/commit/8866dd492c66e566b7d84254f1eaf990a518b605)), closes [#3169](https://github.com/laurigates/claude-plugins/issues/3169)
* **blueprint-plugin:** read doc frontmatter only when it opens the file ([85c98d1](https://github.com/laurigates/claude-plugins/commit/85c98d1b5033daf60b50b06d52615362517ed365)), closes [#2841](https://github.com/laurigates/claude-plugins/issues/2841)


### Code Refactoring

* **blueprint-plugin:** give blueprint-init an Execution spine with step headings ([8d1d053](https://github.com/laurigates/claude-plugins/commit/8d1d053bb0bedf9993b9115c3b3b55fb360c2d91)), closes [#2779](https://github.com/laurigates/claude-plugins/issues/2779)

## [3.49.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.48.2...blueprint-plugin-v3.49.0) (2026-11-02)


### Features

* **blueprint-plugin:** check PRP content quality with a fresh reader in prp-execute ([5c4e617](https://github.com/laurigates/claude-plugins/commit/5c4e6177c3a4780bdb523e370f7a80489f82435e)), closes [#3002](https://github.com/laurigates/claude-plugins/issues/3002)
* **scripts:** guard placement phrases in the positional-reference check ([22be666](https://github.com/laurigates/claude-plugins/commit/22be666dccbff2f319055b78db28d3cdb76b51ae)), closes [#2955](https://github.com/laurigates/claude-plugins/issues/2955)


### Bug Fixes

* **blueprint-plugin:** record the plugin version in created_by.blueprint_plugin ([4f15218](https://github.com/laurigates/claude-plugins/commit/4f1521868ee069f90cf5212e153453092f49b434)), closes [#2950](https://github.com/laurigates/claude-plugins/issues/2950)
* **blueprint-plugin:** stop check-manifest-schema reporting OK when nothing was validated ([6b222d7](https://github.com/laurigates/claude-plugins/commit/6b222d7590ea52ed95d7e38a5e9c6579eb13c1d7)), closes [#3177](https://github.com/laurigates/claude-plugins/issues/3177)
* **session-plugin:** gate the session-end nudge on the user's own last message ([10ecbb4](https://github.com/laurigates/claude-plugins/commit/10ecbb4c6dca15a8de073f4f54814dc9e15fda3b)), closes [#3180](https://github.com/laurigates/claude-plugins/issues/3180)

## [3.48.2](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.48.1...blueprint-plugin-v3.48.2) (2026-10-29)


### Bug Fixes

* **blueprint-plugin:** keep updated_at in step with last_updated in the tracker sync hook ([#3241](https://github.com/laurigates/claude-plugins/issues/3241)) ([05b26ed](https://github.com/laurigates/claude-plugins/commit/05b26edc12bff6a4780390b12a432007a8938577)), closes [#3232](https://github.com/laurigates/claude-plugins/issues/3232)

## [3.48.1](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.48.0...blueprint-plugin-v3.48.1) (2026-10-23)


### Bug Fixes

* **blueprint-plugin:** remove the sync-ids work copy when autorun is killed ([#3171](https://github.com/laurigates/claude-plugins/issues/3171)) ([02b7265](https://github.com/laurigates/claude-plugins/commit/02b7265923c74a7118021754d2e3a0ae2ca9d6c7)), closes [#3169](https://github.com/laurigates/claude-plugins/issues/3169)

## [3.48.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.47.6...blueprint-plugin-v3.48.0) (2026-10-18)


### Features

* **blueprint-plugin:** add a bounded doc dependency sweep to blueprint-docs-currency ([#2781](https://github.com/laurigates/claude-plugins/issues/2781)) ([6b890f1](https://github.com/laurigates/claude-plugins/commit/6b890f1651f6fc47cfd171789d873d252eb6ea2f))
* **blueprint-plugin:** make the JSON Schemas the single source of truth for document structure ([#2440](https://github.com/laurigates/claude-plugins/issues/2440)) ([98abdb1](https://github.com/laurigates/claude-plugins/commit/98abdb1856d6aacec827148a9ff42d7fd4554bb9)), closes [#2136](https://github.com/laurigates/claude-plugins/issues/2136)
* **blueprint-plugin:** make work-order and prp-execute model-invocable (ADR-0024) ([#2988](https://github.com/laurigates/claude-plugins/issues/2988)) ([85cdcbc](https://github.com/laurigates/claude-plugins/commit/85cdcbc4e30134946ff99636417a4c6a3767cdd0))


### Bug Fixes

* **blueprint-plugin:** accept three-digit ADR ids in adr.schema.json ([#3007](https://github.com/laurigates/claude-plugins/issues/3007)) ([eaf8687](https://github.com/laurigates/claude-plugins/commit/eaf8687cb5e7d4d044110008884bc0c326094732)), closes [#3000](https://github.com/laurigates/claude-plugins/issues/3000)
* **blueprint-plugin:** fire document hooks for absolute paths and Bash edits ([#2999](https://github.com/laurigates/claude-plugins/issues/2999)) ([0c32046](https://github.com/laurigates/claude-plugins/commit/0c32046bcae2a15cf6970f9fb7dfef95e6e1948b))
* **blueprint-plugin:** handle object-shaped features in feature-tracker sync and stop reporting OK on failure ([#2982](https://github.com/laurigates/claude-plugins/issues/2982)) ([0755216](https://github.com/laurigates/claude-plugins/commit/0755216ca8ba6ca9b6305d5e47b2aa2b36958d2a))
* **blueprint-plugin:** match FR-NNN codes and round completion_percentage in sync-feature-tracker ([#3044](https://github.com/laurigates/claude-plugins/issues/3044)) ([4c2cb5b](https://github.com/laurigates/claude-plugins/commit/4c2cb5b8aa80bd1d961356fc65f45d9430a37595)), closes [#3001](https://github.com/laurigates/claude-plugins/issues/3001)
* **blueprint-plugin:** migrate and warn on generated.rules keys missing .md ([#3052](https://github.com/laurigates/claude-plugins/issues/3052)) ([39deb6e](https://github.com/laurigates/claude-plugins/commit/39deb6e482d7127254b051717baad6a27992a065))
* **blueprint-plugin:** narrow ADR required sections to Context/Decision/Consequences ([9f79205](https://github.com/laurigates/claude-plugins/commit/9f79205528da61e9f43db9bf7e771e976f9d517c)), closes [#2446](https://github.com/laurigates/claude-plugins/issues/2446)
* **blueprint-plugin:** recognise ADR-NNN-title.md naming and registry drift in the ADR and ID checks ([#2980](https://github.com/laurigates/claude-plugins/issues/2980)) ([da62647](https://github.com/laurigates/claude-plugins/commit/da626474d4cbfca6c8c7ceacf2b107a227231d7d))
* **blueprint-plugin:** stop claiming an enforced five-section ceiling ([097c9a0](https://github.com/laurigates/claude-plugins/commit/097c9a0e022332e17bad9e963be548bd44cd2be2)), closes [#2446](https://github.com/laurigates/claude-plugins/issues/2446)
* **hooks-plugin,blueprint-plugin,configure-plugin,evaluate-plugin,git-plugin,health-plugin,taskwarrior-plugin:** find drift-protocol.sh in the versioned plugin cache ([#2997](https://github.com/laurigates/claude-plugins/issues/2997)) ([45f8cf5](https://github.com/laurigates/claude-plugins/commit/45f8cf5534c8e00e5baadabb5c5f6fa5ec714206))
* **hooks-plugin:** hook timeouts are seconds, not milliseconds ([#3088](https://github.com/laurigates/claude-plugins/issues/3088)) ([64d7fab](https://github.com/laurigates/claude-plugins/commit/64d7fab1ee5205e3f3fb0bedcd234b60e06527ae))
* **hooks-plugin:** replace workflow-scale estimator with a count-or-ask rule ([#2831](https://github.com/laurigates/claude-plugins/issues/2831)) ([4b934fa](https://github.com/laurigates/claude-plugins/commit/4b934fae9b23416182e5d46cbc7aad376091956f))
* **plugins:** adapt rules, skills, agents, and guards for Claude Fable 5.1 ([#2561](https://github.com/laurigates/claude-plugins/issues/2561)) ([b9e1101](https://github.com/laurigates/claude-plugins/commit/b9e11016b20c42b0ff95c5fef57e98584a4e7c07))
* **plugins:** quote CLAUDE_PLUGIN_ROOT in hook commands; apply 2.1.279-2.1.283 changelog review ([#2854](https://github.com/laurigates/claude-plugins/issues/2854)) ([3e15bf9](https://github.com/laurigates/claude-plugins/commit/3e15bf961986c0f475785fbac9b777d4f6ec4995))
* **scripts:** read captured output from here-strings so grep -q cannot SIGPIPE a pipefail test ([#2992](https://github.com/laurigates/claude-plugins/issues/2992)) ([2e2865c](https://github.com/laurigates/claude-plugins/commit/2e2865c782f1b712c064b06ef8d871f2b1a1caa6))
* **scripts:** sweep printf|echo "$var" | grep -q from every pipefail suite and widen lint Check 6 ([#2996](https://github.com/laurigates/claude-plugins/issues/2996)) ([32f124d](https://github.com/laurigates/claude-plugins/commit/32f124d41f428967305ef6beb564fd8ebc1f3279))
* **skills:** correct sixteen content defects from the split sweep ([#2940](https://github.com/laurigates/claude-plugins/issues/2940)) ([9008c65](https://github.com/laurigates/claude-plugins/commit/9008c6586c27af680b6ee2afe2e238adbe1b2b00))
* **skills:** fix nine defects from the Haiku 5.5 re-evaluation ([#3057](https://github.com/laurigates/claude-plugins/issues/3057)) ([05ccdc1](https://github.com/laurigates/claude-plugins/commit/05ccdc1f98a55607a1c4ee334310b9283ae65b8a)), closes [#3018](https://github.com/laurigates/claude-plugins/issues/3018)
* **skills:** point at anchors, not directions — ratchet + reference-file guard ([#2941](https://github.com/laurigates/claude-plugins/issues/2941)) ([47b65fa](https://github.com/laurigates/claude-plugins/commit/47b65faf0fd141ca5dff9cf435717196e385b115))
* **skills:** resolve slash commands and read references/ sidecars in content guards ([#2945](https://github.com/laurigates/claude-plugins/issues/2945)) ([3057350](https://github.com/laurigates/claude-plugins/commit/305735016549ce5c66f5b4b9803c61bfec46ec75))


### Performance

* **skills:** allow Haiku 5.5 within measured limits and run mechanical skills on it ([#3019](https://github.com/laurigates/claude-plugins/issues/3019)) ([21a20f2](https://github.com/laurigates/claude-plugins/commit/21a20f2c8157bdc22ed9ed2d9fb608c9d9136230))


### Code Refactoring

* **blueprint-plugin:** move reference material out of oversized SKILL.md bodies ([#2921](https://github.com/laurigates/claude-plugins/issues/2921)) ([924485e](https://github.com/laurigates/claude-plugins/commit/924485e8403594705b84132c9cba18e296179ed5))
* **blueprint-plugin:** split blueprint-claude-md's all-inline body into references/ ([#2780](https://github.com/laurigates/claude-plugins/issues/2780)) ([f831af3](https://github.com/laurigates/claude-plugins/commit/f831af38d29d88cb655c4a75d1a9d6da5600430d))
* **skills:** disambiguate the rules-authoring skill descriptions (cluster 3) ([#2797](https://github.com/laurigates/claude-plugins/issues/2797)) ([b0d7d5d](https://github.com/laurigates/claude-plugins/commit/b0d7d5d10dd93378d6193c51cc521bf4f0066979)), closes [#2244](https://github.com/laurigates/claude-plugins/issues/2244)


### Documentation

* repoint promoted-rule references and refresh catalog counts ([e9ad977](https://github.com/laurigates/claude-plugins/commit/e9ad97793e86fd81ba3670ba23d4f9b42ee9ed68)), closes [#353](https://github.com/laurigates/claude-plugins/issues/353)
* **rules:** split agent-development.md and move teams/SDK detail into skills ([#2884](https://github.com/laurigates/claude-plugins/issues/2884)) ([147ed17](https://github.com/laurigates/claude-plugins/commit/147ed1737bd5d72936c6cc02ad3f3f1c92622abe))
* **skills:** point Context-block references at the Context anchor and lower the positional baseline ([#2973](https://github.com/laurigates/claude-plugins/issues/2973)) ([921b3be](https://github.com/laurigates/claude-plugins/commit/921b3be483a0e8f5cc709dc0369eb659b599bbeb))

## [3.47.6](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.47.5...blueprint-plugin-v3.47.6) (2026-10-18)


### Bug Fixes

* **hooks-plugin:** hook timeouts are seconds, not milliseconds ([#3088](https://github.com/laurigates/claude-plugins/issues/3088)) ([64d7fab](https://github.com/laurigates/claude-plugins/commit/64d7fab1ee5205e3f3fb0bedcd234b60e06527ae))

## [3.47.5](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.47.4...blueprint-plugin-v3.47.5) (2026-10-13)


### Bug Fixes

* **blueprint-plugin:** migrate and warn on generated.rules keys missing .md ([#3052](https://github.com/laurigates/claude-plugins/issues/3052)) ([39deb6e](https://github.com/laurigates/claude-plugins/commit/39deb6e482d7127254b051717baad6a27992a065))

## [3.47.4](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.47.3...blueprint-plugin-v3.47.4) (2026-10-12)


### Bug Fixes

* **skills:** fix nine defects from the Haiku 5.5 re-evaluation ([#3057](https://github.com/laurigates/claude-plugins/issues/3057)) ([05ccdc1](https://github.com/laurigates/claude-plugins/commit/05ccdc1f98a55607a1c4ee334310b9283ae65b8a)), closes [#3018](https://github.com/laurigates/claude-plugins/issues/3018)

## [3.47.3](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.47.2...blueprint-plugin-v3.47.3) (2026-10-11)


### Bug Fixes

* **blueprint-plugin:** match FR-NNN codes and round completion_percentage in sync-feature-tracker ([#3044](https://github.com/laurigates/claude-plugins/issues/3044)) ([4c2cb5b](https://github.com/laurigates/claude-plugins/commit/4c2cb5b8aa80bd1d961356fc65f45d9430a37595)), closes [#3001](https://github.com/laurigates/claude-plugins/issues/3001)

## [3.47.2](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.47.1...blueprint-plugin-v3.47.2) (2026-10-10)


### Bug Fixes

* **blueprint-plugin:** recognise ADR-NNN-title.md naming and registry drift in the ADR and ID checks ([#2980](https://github.com/laurigates/claude-plugins/issues/2980)) ([da62647](https://github.com/laurigates/claude-plugins/commit/da626474d4cbfca6c8c7ceacf2b107a227231d7d))

## [3.47.1](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.47.0...blueprint-plugin-v3.47.1) (2026-10-10)


### Bug Fixes

* **blueprint-plugin:** handle object-shaped features in feature-tracker sync and stop reporting OK on failure ([#2982](https://github.com/laurigates/claude-plugins/issues/2982)) ([0755216](https://github.com/laurigates/claude-plugins/commit/0755216ca8ba6ca9b6305d5e47b2aa2b36958d2a))

## [3.47.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.46.12...blueprint-plugin-v3.47.0) (2026-10-10)


### Features

* **blueprint-plugin:** make work-order and prp-execute model-invocable (ADR-0024) ([#2988](https://github.com/laurigates/claude-plugins/issues/2988)) ([85cdcbc](https://github.com/laurigates/claude-plugins/commit/85cdcbc4e30134946ff99636417a4c6a3767cdd0))


### Performance

* **skills:** allow Haiku 5.5 within measured limits and run mechanical skills on it ([#3019](https://github.com/laurigates/claude-plugins/issues/3019)) ([21a20f2](https://github.com/laurigates/claude-plugins/commit/21a20f2c8157bdc22ed9ed2d9fb608c9d9136230))


### Documentation

* **skills:** point Context-block references at the Context anchor and lower the positional baseline ([#2973](https://github.com/laurigates/claude-plugins/issues/2973)) ([921b3be](https://github.com/laurigates/claude-plugins/commit/921b3be483a0e8f5cc709dc0369eb659b599bbeb))

## [3.46.12](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.46.11...blueprint-plugin-v3.46.12) (2026-10-10)


### Bug Fixes

* **scripts:** sweep printf|echo "$var" | grep -q from every pipefail suite and widen lint Check 6 ([#2996](https://github.com/laurigates/claude-plugins/issues/2996)) ([32f124d](https://github.com/laurigates/claude-plugins/commit/32f124d41f428967305ef6beb564fd8ebc1f3279))

## [3.46.11](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.46.10...blueprint-plugin-v3.46.11) (2026-10-10)


### Bug Fixes

* **scripts:** read captured output from here-strings so grep -q cannot SIGPIPE a pipefail test ([#2992](https://github.com/laurigates/claude-plugins/issues/2992)) ([2e2865c](https://github.com/laurigates/claude-plugins/commit/2e2865c782f1b712c064b06ef8d871f2b1a1caa6))

## [3.46.10](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.46.9...blueprint-plugin-v3.46.10) (2026-10-10)


### Bug Fixes

* **blueprint-plugin:** accept three-digit ADR ids in adr.schema.json ([#3007](https://github.com/laurigates/claude-plugins/issues/3007)) ([eaf8687](https://github.com/laurigates/claude-plugins/commit/eaf8687cb5e7d4d044110008884bc0c326094732)), closes [#3000](https://github.com/laurigates/claude-plugins/issues/3000)

## [3.46.9](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.46.8...blueprint-plugin-v3.46.9) (2026-10-09)


### Bug Fixes

* **blueprint-plugin:** fire document hooks for absolute paths and Bash edits ([#2999](https://github.com/laurigates/claude-plugins/issues/2999)) ([0c32046](https://github.com/laurigates/claude-plugins/commit/0c32046bcae2a15cf6970f9fb7dfef95e6e1948b))

## [3.46.8](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.46.7...blueprint-plugin-v3.46.8) (2026-10-09)


### Bug Fixes

* **hooks-plugin,blueprint-plugin,configure-plugin,evaluate-plugin,git-plugin,health-plugin,taskwarrior-plugin:** find drift-protocol.sh in the versioned plugin cache ([#2997](https://github.com/laurigates/claude-plugins/issues/2997)) ([45f8cf5](https://github.com/laurigates/claude-plugins/commit/45f8cf5534c8e00e5baadabb5c5f6fa5ec714206))

## [3.46.7](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.46.6...blueprint-plugin-v3.46.7) (2026-10-07)


### Bug Fixes

* **skills:** resolve slash commands and read references/ sidecars in content guards ([#2945](https://github.com/laurigates/claude-plugins/issues/2945)) ([3057350](https://github.com/laurigates/claude-plugins/commit/305735016549ce5c66f5b4b9803c61bfec46ec75))

## [3.46.6](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.46.5...blueprint-plugin-v3.46.6) (2026-10-07)


### Bug Fixes

* **skills:** point at anchors, not directions — ratchet + reference-file guard ([#2941](https://github.com/laurigates/claude-plugins/issues/2941)) ([47b65fa](https://github.com/laurigates/claude-plugins/commit/47b65faf0fd141ca5dff9cf435717196e385b115))

## [3.46.5](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.46.4...blueprint-plugin-v3.46.5) (2026-10-07)


### Bug Fixes

* **skills:** correct sixteen content defects from the split sweep ([#2940](https://github.com/laurigates/claude-plugins/issues/2940)) ([9008c65](https://github.com/laurigates/claude-plugins/commit/9008c6586c27af680b6ee2afe2e238adbe1b2b00))

## [3.46.4](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.46.3...blueprint-plugin-v3.46.4) (2026-10-07)


### Code Refactoring

* **blueprint-plugin:** move reference material out of oversized SKILL.md bodies ([#2921](https://github.com/laurigates/claude-plugins/issues/2921)) ([924485e](https://github.com/laurigates/claude-plugins/commit/924485e8403594705b84132c9cba18e296179ed5))

## [3.46.3](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.46.2...blueprint-plugin-v3.46.3) (2026-10-05)


### Documentation

* **rules:** split agent-development.md and move teams/SDK detail into skills ([#2884](https://github.com/laurigates/claude-plugins/issues/2884)) ([147ed17](https://github.com/laurigates/claude-plugins/commit/147ed1737bd5d72936c6cc02ad3f3f1c92622abe))

## [3.46.2](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.46.1...blueprint-plugin-v3.46.2) (2026-09-28)


### Bug Fixes

* **plugins:** quote CLAUDE_PLUGIN_ROOT in hook commands; apply 2.1.279-2.1.283 changelog review ([#2854](https://github.com/laurigates/claude-plugins/issues/2854)) ([3e15bf9](https://github.com/laurigates/claude-plugins/commit/3e15bf961986c0f475785fbac9b777d4f6ec4995))

## [3.46.1](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.46.0...blueprint-plugin-v3.46.1) (2026-09-27)


### Bug Fixes

* **hooks-plugin:** replace workflow-scale estimator with a count-or-ask rule ([#2831](https://github.com/laurigates/claude-plugins/issues/2831)) ([4b934fa](https://github.com/laurigates/claude-plugins/commit/4b934fae9b23416182e5d46cbc7aad376091956f))

## [3.46.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.45.3...blueprint-plugin-v3.46.0) (2026-09-24)


### Features

* **blueprint-plugin:** add a bounded doc dependency sweep to blueprint-docs-currency ([#2781](https://github.com/laurigates/claude-plugins/issues/2781)) ([6b890f1](https://github.com/laurigates/claude-plugins/commit/6b890f1651f6fc47cfd171789d873d252eb6ea2f))


### Code Refactoring

* **blueprint-plugin:** split blueprint-claude-md's all-inline body into references/ ([#2780](https://github.com/laurigates/claude-plugins/issues/2780)) ([f831af3](https://github.com/laurigates/claude-plugins/commit/f831af38d29d88cb655c4a75d1a9d6da5600430d))
* **skills:** disambiguate the rules-authoring skill descriptions (cluster 3) ([#2797](https://github.com/laurigates/claude-plugins/issues/2797)) ([b0d7d5d](https://github.com/laurigates/claude-plugins/commit/b0d7d5d10dd93378d6193c51cc521bf4f0066979)), closes [#2244](https://github.com/laurigates/claude-plugins/issues/2244)

## [3.45.3](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.45.2...blueprint-plugin-v3.45.3) (2026-09-20)


### Bug Fixes

* **blueprint-plugin:** narrow ADR required sections to Context/Decision/Consequences ([9f79205](https://github.com/laurigates/claude-plugins/commit/9f79205528da61e9f43db9bf7e771e976f9d517c)), closes [#2446](https://github.com/laurigates/claude-plugins/issues/2446)
* **blueprint-plugin:** stop claiming an enforced five-section ceiling ([097c9a0](https://github.com/laurigates/claude-plugins/commit/097c9a0e022332e17bad9e963be548bd44cd2be2)), closes [#2446](https://github.com/laurigates/claude-plugins/issues/2446)

## [3.45.2](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.45.1...blueprint-plugin-v3.45.2) (2026-09-02)


### Bug Fixes

* **plugins:** adapt rules, skills, agents, and guards for Claude Fable 5.1 ([#2561](https://github.com/laurigates/claude-plugins/issues/2561)) ([b9e1101](https://github.com/laurigates/claude-plugins/commit/b9e11016b20c42b0ff95c5fef57e98584a4e7c07))

## [3.45.1](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.45.0...blueprint-plugin-v3.45.1) (2026-08-20)


### Documentation

* repoint promoted-rule references and refresh catalog counts ([e9ad977](https://github.com/laurigates/claude-plugins/commit/e9ad97793e86fd81ba3670ba23d4f9b42ee9ed68)), closes [#353](https://github.com/laurigates/claude-plugins/issues/353)

## [3.45.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.44.2...blueprint-plugin-v3.45.0) (2026-08-19)


### Features

* **blueprint-plugin:** make the JSON Schemas the single source of truth for document structure ([#2440](https://github.com/laurigates/claude-plugins/issues/2440)) ([98abdb1](https://github.com/laurigates/claude-plugins/commit/98abdb1856d6aacec827148a9ff42d7fd4554bb9)), closes [#2136](https://github.com/laurigates/claude-plugins/issues/2136)

## [3.44.2](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.44.1...blueprint-plugin-v3.44.2) (2026-08-10)


### Bug Fixes

* **blueprint-plugin:** register init-written rules in the manifest ([#2340](https://github.com/laurigates/claude-plugins/issues/2340)) ([5bcec6c](https://github.com/laurigates/claude-plugins/commit/5bcec6ca93affd23a1855c667cb29bb3b6d88738)), closes [#2331](https://github.com/laurigates/claude-plugins/issues/2331)

## [3.44.1](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.44.0...blueprint-plugin-v3.44.1) (2026-08-09)


### Bug Fixes

* **blueprint-plugin:** gate structural-cue code signals on file extension ([#2337](https://github.com/laurigates/claude-plugins/issues/2337)) ([d2fdaaf](https://github.com/laurigates/claude-plugins/commit/d2fdaaf0cf54b3da15006fa8593f6cc238c1f2de)), closes [#2336](https://github.com/laurigates/claude-plugins/issues/2336)

## [3.44.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.43.1...blueprint-plugin-v3.44.0) (2026-08-08)


### Features

* **blueprint-plugin:** ship the story-audit discovery fan-out harness template ([#2311](https://github.com/laurigates/claude-plugins/issues/2311)) ([a5aea97](https://github.com/laurigates/claude-plugins/commit/a5aea979f96b6605fe8aa9b8c6499a0d4b7ca27c)), closes [#2171](https://github.com/laurigates/claude-plugins/issues/2171)

## [3.43.1](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.43.0...blueprint-plugin-v3.43.1) (2026-08-07)


### Bug Fixes

* **session-plugin:** repair five guards that silently did nothing or reported a confident wrong answer ([#2277](https://github.com/laurigates/claude-plugins/issues/2277)) ([fa53f8c](https://github.com/laurigates/claude-plugins/commit/fa53f8c377763faa0166b4d9d340b70d2bc27cca))

## [3.43.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.42.0...blueprint-plugin-v3.43.0) (2026-07-27)


### Features

* **blueprint-plugin:** validate the manifest against a JSON schema ([#2156](https://github.com/laurigates/claude-plugins/issues/2156)) ([2aba801](https://github.com/laurigates/claude-plugins/commit/2aba8019b47a04510c277eacf6077c5b6a994979))

## [3.42.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.41.0...blueprint-plugin-v3.42.0) (2026-07-26)


### Features

* **blueprint-plugin:** add tracker-integrity check and widen ADR collision guard ([#2133](https://github.com/laurigates/claude-plugins/issues/2133)) ([26aa1ad](https://github.com/laurigates/claude-plugins/commit/26aa1adcc0b0c222079e2cea6ab815da3ffdd4c0))

## [3.41.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.40.0...blueprint-plugin-v3.41.0) (2026-07-18)


### Features

* **blueprint-plugin:** implement autonomy level 3 scaffold (ADR-0020) ([0f2df12](https://github.com/laurigates/claude-plugins/commit/0f2df1278384cdd1389c82f45152acebdcdf3b05)), closes [#2005](https://github.com/laurigates/claude-plugins/issues/2005)


### Bug Fixes

* **blueprint-plugin:** harden level-3 executor per adversarial review ([8d002d1](https://github.com/laurigates/claude-plugins/commit/8d002d1195d856d3a4a66cfb451bbd41832e0c13)), closes [#2005](https://github.com/laurigates/claude-plugins/issues/2005)

## [3.40.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.39.1...blueprint-plugin-v3.40.0) (2026-07-05)


### Features

* **blueprint-plugin:** ambient blueprint operations via autonomy levels (ADR-0020) ([#2003](https://github.com/laurigates/claude-plugins/issues/2003)) ([f6ca4f7](https://github.com/laurigates/claude-plugins/commit/f6ca4f7f73003c9d0dcc8cedb46ae4967c7e3680))

## [3.39.1](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.39.0...blueprint-plugin-v3.39.1) (2026-07-05)


### Documentation

* **blueprint-plugin:** cross-reference session-end as a drain-wave trigger ([#1999](https://github.com/laurigates/claude-plugins/issues/1999)) ([85420ff](https://github.com/laurigates/claude-plugins/commit/85420ff15c9a6594ed2bec2ad72517a23b98fae6))

## [3.39.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.38.1...blueprint-plugin-v3.39.0) (2026-07-05)


### Features

* **blueprint-plugin:** guard ADR-number collisions in blueprint-adr-validate ([#1963](https://github.com/laurigates/claude-plugins/issues/1963)) ([52c6e78](https://github.com/laurigates/claude-plugins/commit/52c6e7831fee0027da201957b20dcff7f7fae019))

## [3.38.1](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.38.0...blueprint-plugin-v3.38.1) (2026-07-04)


### Bug Fixes

* **blueprint-plugin:** clarify work-order handoff is user-invocable ([#1946](https://github.com/laurigates/claude-plugins/issues/1946)) ([8d1f86b](https://github.com/laurigates/claude-plugins/commit/8d1f86be516e6c17099fe39e6226da5a3571fd8d)), closes [#1906](https://github.com/laurigates/claude-plugins/issues/1906)

## [3.38.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.37.2...blueprint-plugin-v3.38.0) (2026-07-03)


### Features

* **blueprint-plugin:** retarget curated AI context from ai_docs to .claude/rules/ ([#1927](https://github.com/laurigates/claude-plugins/issues/1927)) ([6e47edd](https://github.com/laurigates/claude-plugins/commit/6e47eddbe5a26f938cb5aae51638c07c5266fc09))

## [3.37.2](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.37.1...blueprint-plugin-v3.37.2) (2026-06-22)


### Bug Fixes

* **blueprint-plugin:** scope blueprint-init rules to generated_rules_path and gate migrate default ([#1739](https://github.com/laurigates/claude-plugins/issues/1739)) ([865601b](https://github.com/laurigates/claude-plugins/commit/865601bcc2ea072dea2f5a2f362d4a6cd30f7265))

## [3.37.1](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.37.0...blueprint-plugin-v3.37.1) (2026-06-20)


### Bug Fixes

* **hooks-plugin:** guard test/hook mktemp -d sandboxes against shared-checkout git leak ([#1719](https://github.com/laurigates/claude-plugins/issues/1719)) ([448b212](https://github.com/laurigates/claude-plugins/commit/448b2127a7240136dffd721ad1309c2375cc0814))

## [3.37.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.36.2...blueprint-plugin-v3.37.0) (2026-06-18)


### Features

* **scripts:** context-command execution harness + sweep 122 fragile Context commands ([#1690](https://github.com/laurigates/claude-plugins/issues/1690)) ([609342f](https://github.com/laurigates/claude-plugins/commit/609342f2c5b6b5f2ee555f83dbac1f5f3dd1f93d))

## [3.36.2](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.36.1...blueprint-plugin-v3.36.2) (2026-06-14)


### Documentation

* **blueprint-plugin:** mark merged cues live in registry ([#1635](https://github.com/laurigates/claude-plugins/issues/1635)) ([a0e1e61](https://github.com/laurigates/claude-plugins/commit/a0e1e6175ac720fc3d2ebd512c86f9601e978df5))

## [3.36.1](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.36.0...blueprint-plugin-v3.36.1) (2026-06-13)


### Documentation

* **blueprint-plugin:** add behavioral-cue registry ([#1624](https://github.com/laurigates/claude-plugins/issues/1624)) ([e967986](https://github.com/laurigates/claude-plugins/commit/e9679862677f3932c6fd4925e5847ccdf1225a6b))

## [3.36.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.35.0...blueprint-plugin-v3.36.0) (2026-06-13)


### Features

* **blueprint-plugin:** widen structural-cue detection beyond manifests + export lines ([#1617](https://github.com/laurigates/claude-plugins/issues/1617)) ([98677a5](https://github.com/laurigates/claude-plugins/commit/98677a5c5990d066cb17eb96e472fa020664d1db))

## [3.35.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.34.3...blueprint-plugin-v3.35.0) (2026-06-13)


### Features

* **blueprint-plugin:** add structural-change cue PostToolUse hook ([#1611](https://github.com/laurigates/claude-plugins/issues/1611)) ([293a27a](https://github.com/laurigates/claude-plugins/commit/293a27a6341fa5cef24723f8c84abbca9be98bf6))

## [3.34.3](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.34.2...blueprint-plugin-v3.34.3) (2026-06-13)


### Bug Fixes

* **skills:** rename 45 skill.md files to canonical SKILL.md ([#1608](https://github.com/laurigates/claude-plugins/issues/1608)) ([786b701](https://github.com/laurigates/claude-plugins/commit/786b701ee78134e31251f8c69dc58c34e4ccbb14))

## [3.34.2](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.34.1...blueprint-plugin-v3.34.2) (2026-06-10)


### Code Refactoring

* **blueprint-plugin:** extract feature-tracker-sync, sync-ids, derive-tests procedures to scripts + regression tests ([#1568](https://github.com/laurigates/claude-plugins/issues/1568)) ([2b15d14](https://github.com/laurigates/claude-plugins/commit/2b15d14a2a1f6bdd70ad9286d22d517628ccc874))

## [3.34.1](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.34.0...blueprint-plugin-v3.34.1) (2026-05-29)


### Code Refactoring

* **blueprint-plugin:** fold derive-prd + derive-adr into derive-plans ([#1453](https://github.com/laurigates/claude-plugins/issues/1453)) ([8777bcb](https://github.com/laurigates/claude-plugins/commit/8777bcbe072a0c0426b6cc38e941f2bb362bb6dd))

## [3.34.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.33.3...blueprint-plugin-v3.34.0) (2026-05-24)


### Features

* **hooks-plugin:** add SessionStart drift-nudge architecture ([#1401](https://github.com/laurigates/claude-plugins/issues/1401)) ([47815e2](https://github.com/laurigates/claude-plugins/commit/47815e2035923e9c714142597cd6ed4ad43e9f7e))

## [3.33.3](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.33.2...blueprint-plugin-v3.33.3) (2026-05-22)


### Bug Fixes

* **blueprint-plugin:** unify ADR/PRD/PRP/TRP layout at top-level docs/ ([#1373](https://github.com/laurigates/claude-plugins/issues/1373)) ([97cbbab](https://github.com/laurigates/claude-plugins/commit/97cbbab49dce3bc8ae94b15916e4ed1f88914441))

## [3.33.2](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.33.1...blueprint-plugin-v3.33.2) (2026-05-22)


### Bug Fixes

* **blueprint-plugin:** infer feature status from working tree and git history ([#1368](https://github.com/laurigates/claude-plugins/issues/1368)) ([852ec61](https://github.com/laurigates/claude-plugins/commit/852ec613d12bf4587bf5729fce3e3a61a7876163))
* **blueprint-plugin:** require paths frontmatter on derived rules ([#1371](https://github.com/laurigates/claude-plugins/issues/1371)) ([71bdb7f](https://github.com/laurigates/claude-plugins/commit/71bdb7f1dc95545091fcd17d029bd8c7e646dda0))

## [3.33.1](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.33.0...blueprint-plugin-v3.33.1) (2026-05-14)


### Code Refactoring

* **blueprint-plugin:** tighten skill descriptions for listing budget ([be877cd](https://github.com/laurigates/claude-plugins/commit/be877cdbb2a97126bd22228f2061ef0604eb1a5f))

## [3.33.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.32.1...blueprint-plugin-v3.33.0) (2026-05-09)


### Features

* **plugins:** add check_skill_size() lint and trim 4 oversized SKILL.md bodies ([#1284](https://github.com/laurigates/claude-plugins/issues/1284)) ([20c97c9](https://github.com/laurigates/claude-plugins/commit/20c97c93337d52e739ab3619a6d6c473a89903b6))

## [3.32.1](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.32.0...blueprint-plugin-v3.32.1) (2026-05-09)


### Documentation

* trim oversized SKILL.md descriptions across 41 plugins ([#1265](https://github.com/laurigates/claude-plugins/issues/1265)) ([e13d9f4](https://github.com/laurigates/claude-plugins/commit/e13d9f46a010559082c6d5eb61b0cb891843bf97))

## [3.32.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.31.2...blueprint-plugin-v3.32.0) (2026-05-04)


### Features

* **rules:** re-enable model: parameter for skills at the extremes ([#1232](https://github.com/laurigates/claude-plugins/issues/1232)) ([5abba3a](https://github.com/laurigates/claude-plugins/commit/5abba3aa13a9b7574e6a7aadd1a9dd7ca4dea812))

## [3.31.2](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.31.1...blueprint-plugin-v3.31.2) (2026-05-04)


### Bug Fixes

* **blueprint-plugin:** hoist Steps content out of dropped headings ([#1230](https://github.com/laurigates/claude-plugins/issues/1230)) ([d16b336](https://github.com/laurigates/claude-plugins/commit/d16b3368e9c95f2cbc4400d30a0e85698f91b3de))

## [3.31.1](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.31.0...blueprint-plugin-v3.31.1) (2026-04-27)


### Documentation

* **blueprint-plugin:** refresh docs to match current skill set ([#1197](https://github.com/laurigates/claude-plugins/issues/1197)) ([97c99e0](https://github.com/laurigates/claude-plugins/commit/97c99e0d95c1a8ca1b4ee69a4053ae07325e6b3d))

## [3.31.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.30.2...blueprint-plugin-v3.31.0) (2026-04-25)


### Features

* **blueprint-plugin:** add story-audit and story-reconcile skills ([#1173](https://github.com/laurigates/claude-plugins/issues/1173)) ([3ea17aa](https://github.com/laurigates/claude-plugins/commit/3ea17aac3a7cad519fdd64fa421823fbc6142c3d))

## [3.30.2](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.30.1...blueprint-plugin-v3.30.2) (2026-04-25)


### Bug Fixes

* **skills:** convert When to Use sections to required table format ([#1192](https://github.com/laurigates/claude-plugins/issues/1192)) ([4a52cb4](https://github.com/laurigates/claude-plugins/commit/4a52cb4f5cbc459e5df78d361891a91bbe1496ec))

## [3.30.1](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.30.0...blueprint-plugin-v3.30.1) (2026-04-25)


### Documentation

* **blueprint-plugin:** standardise When to Use tables ([#1171](https://github.com/laurigates/claude-plugins/issues/1171)) ([f5eec8f](https://github.com/laurigates/claude-plugins/commit/f5eec8f59b43b691a0c1e7840af504c0c2e7c0ce)), closes [#1156](https://github.com/laurigates/claude-plugins/issues/1156)

## [3.30.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.29.0...blueprint-plugin-v3.30.0) (2026-04-25)


### Features

* **blueprint-plugin:** add taskwarrior-sidecar mode to feature-tracker-sync ([#1147](https://github.com/laurigates/claude-plugins/issues/1147)) ([4e8020a](https://github.com/laurigates/claude-plugins/commit/4e8020aad4d14228f8cf7afdfb9333f95da21606))

## [3.29.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.28.1...blueprint-plugin-v3.29.0) (2026-04-24)


### Features

* **blueprint-plugin:** add blueprint-docs-currency skill + claude-plugins docs-currency rule ([#1135](https://github.com/laurigates/claude-plugins/issues/1135)) ([b2e6d9b](https://github.com/laurigates/claude-plugins/commit/b2e6d9bc8e1b7154498b866d0c46f46907a5afd2))

## [3.28.1](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.28.0...blueprint-plugin-v3.28.1) (2026-04-22)


### Bug Fixes

* **git-plugin,blueprint-plugin:** add label pre-check before --add-label calls ([7cbed31](https://github.com/laurigates/claude-plugins/commit/7cbed3146b21034fa749452e4b380324cc0f812c))

## [3.28.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.27.1...blueprint-plugin-v3.28.0) (2026-04-19)


### Features

* make skills discoverable by Claude's auto-invocation ([#1090](https://github.com/laurigates/claude-plugins/issues/1090)) ([cded1da](https://github.com/laurigates/claude-plugins/commit/cded1da1ebaf350cba1285b58ecadbbaa0eb01f6))

## [3.27.1](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.27.0...blueprint-plugin-v3.27.1) (2026-04-18)


### Bug Fixes

* **blueprint-plugin:** canonicalize manifest.json filename across blueprint docs ([#1086](https://github.com/laurigates/claude-plugins/issues/1086)) ([b08a387](https://github.com/laurigates/claude-plugins/commit/b08a3873ab33c336260ff1d5e39fd987e47dcd45))

## [3.27.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.26.1...blueprint-plugin-v3.27.0) (2026-04-17)


### Features

* non-interactive mode to blueprint-upgrade skill ([#1063](https://github.com/laurigates/claude-plugins/issues/1063)) ([0d1bb74](https://github.com/laurigates/claude-plugins/commit/0d1bb74842164fffe7f2ff49bf5cc5302922cf8d))

## [3.26.1](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.26.0...blueprint-plugin-v3.26.1) (2026-04-16)


### Bug Fixes

* **blueprint-plugin:** advertise v3.3.0 as upgrade target ([#1048](https://github.com/laurigates/claude-plugins/issues/1048)) ([ca5db69](https://github.com/laurigates/claude-plugins/commit/ca5db694e975396aa18cbeaa7503675ea2821272)), closes [#1026](https://github.com/laurigates/claude-plugins/issues/1026)

## [3.26.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.25.2...blueprint-plugin-v3.26.0) (2026-04-16)


### Features

* **blueprint-plugin:** configurable output path for generated rules ([#1046](https://github.com/laurigates/claude-plugins/issues/1046)) ([e0b37bf](https://github.com/laurigates/claude-plugins/commit/e0b37bf4c64cca772f450dbb45e81734110bf978)), closes [#1043](https://github.com/laurigates/claude-plugins/issues/1043) [#1040](https://github.com/laurigates/claude-plugins/issues/1040)

## [3.25.2](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.25.1...blueprint-plugin-v3.25.2) (2026-04-15)


### Documentation

* **plugins:** add flow diagrams for router and pipeline plugins ([#1034](https://github.com/laurigates/claude-plugins/issues/1034)) ([a5e0e08](https://github.com/laurigates/claude-plugins/commit/a5e0e087495f0e835c3ad7e5dcf5bf7f4e61ad02))

## [3.25.1](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.25.0...blueprint-plugin-v3.25.1) (2026-04-08)


### Bug Fixes

* **blueprint-plugin:** remove model field from skills and fix invocation syntax ([#1007](https://github.com/laurigates/claude-plugins/issues/1007)) ([42e1e5b](https://github.com/laurigates/claude-plugins/commit/42e1e5b6c73d43e5de4b27cdee16e316de44d4c0))

## [3.25.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.24.1...blueprint-plugin-v3.25.0) (2026-03-12)


### Features

* auto-sync registry and unified ID validation for blueprint docs ([#934](https://github.com/laurigates/claude-plugins/issues/934)) ([5a494c4](https://github.com/laurigates/claude-plugins/commit/5a494c453ac07f81b053549c789a7cc67ba7d9ce))

## [3.24.1](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.24.0...blueprint-plugin-v3.24.1) (2026-03-10)


### Bug Fixes

* **skills:** use find -exec in context commands for missing file resilience ([#919](https://github.com/laurigates/claude-plugins/issues/919)) ([9520d25](https://github.com/laurigates/claude-plugins/commit/9520d250132a293833c3604ade47f5b547de28f1))

## [3.24.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.23.0...blueprint-plugin-v3.24.0) (2026-03-07)


### Features

* **blueprint-plugin:** add path scoping to derive-rules skill ([#902](https://github.com/laurigates/claude-plugins/issues/902)) ([2dc5706](https://github.com/laurigates/claude-plugins/commit/2dc5706c8c31be2a43b15eb3ef9d66e76b9de66c))

## [3.23.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.22.2...blueprint-plugin-v3.23.0) (2026-03-05)


### Features

* standardize shell script conventions and add linting ([#892](https://github.com/laurigates/claude-plugins/issues/892)) ([0eba700](https://github.com/laurigates/claude-plugins/commit/0eba7009728418bdef6355bd91fc9ee50c6982a8))

## [3.22.2](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.22.1...blueprint-plugin-v3.22.2) (2026-03-04)


### Bug Fixes

* haiku model incompatibility with AskUserQuestion tool ([#881](https://github.com/laurigates/claude-plugins/issues/881)) ([c09e400](https://github.com/laurigates/claude-plugins/commit/c09e40031e2eef7fa78640ee1d8327a0f18bbe64))

## [3.22.1](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.22.0...blueprint-plugin-v3.22.1) (2026-03-01)


### Bug Fixes

* replace test -f/-d with find in context commands ([#850](https://github.com/laurigates/claude-plugins/issues/850)) ([a236ac8](https://github.com/laurigates/claude-plugins/commit/a236ac80ab81ce37878268b2ad76f7ad6d4aa5fb))

## [3.22.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.21.0...blueprint-plugin-v3.22.0) (2026-02-27)


### Features

* add safety hooks for Terraform, Kubernetes, Git, and Blueprint plugins ([#835](https://github.com/laurigates/claude-plugins/issues/835)) ([d4d86a0](https://github.com/laurigates/claude-plugins/commit/d4d86a03b96d99642f341effb8f3999df5246c8b))
* **blueprint-plugin:** add PreCompact hook for derivation workflow context ([d4d86a0](https://github.com/laurigates/claude-plugins/commit/d4d86a03b96d99642f341effb8f3999df5246c8b))
* **kubernetes-plugin:** add kubectl dry-run injection hook ([d4d86a0](https://github.com/laurigates/claude-plugins/commit/d4d86a03b96d99642f341effb8f3999df5246c8b))
* **terraform-plugin:** add terraform apply gate hook ([d4d86a0](https://github.com/laurigates/claude-plugins/commit/d4d86a03b96d99642f341effb8f3999df5246c8b))

## [3.21.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.20.0...blueprint-plugin-v3.21.0) (2026-02-27)


### Features

* **hooks-plugin:** add LLM-powered prompt and agent hooks documentation and examples ([#834](https://github.com/laurigates/claude-plugins/issues/834)) ([203d1d9](https://github.com/laurigates/claude-plugins/commit/203d1d9494e37771b1186f0e50948c75109c8fe6))

## [3.20.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.19.3...blueprint-plugin-v3.20.0) (2026-02-27)


### Features

* add metadata fields to skill definitions across all plugins ([#828](https://github.com/laurigates/claude-plugins/issues/828)) ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))
* add skill invocation control via user-invocable and disable-model-invocation frontmatter ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))

## [3.19.3](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.19.2...blueprint-plugin-v3.19.3) (2026-02-26)


### Bug Fixes

* **scripts:** enhance context command linter with stderr safety checks and fix violations ([#819](https://github.com/laurigates/claude-plugins/issues/819)) ([2975b9b](https://github.com/laurigates/claude-plugins/commit/2975b9b0bf6698bdecf627e3d28bad06fde03cd1))

## [3.19.2](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.19.1...blueprint-plugin-v3.19.2) (2026-02-23)


### Bug Fixes

* remove 2&gt;/dev/null from context commands across all plugins ([#792](https://github.com/laurigates/claude-plugins/issues/792)) ([c72e67e](https://github.com/laurigates/claude-plugins/commit/c72e67ee37e809449f0e6282c48fac01363a59fd))

## [3.19.1](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.19.0...blueprint-plugin-v3.19.1) (2026-02-22)


### Bug Fixes

* **ci:** fix version extraction in changelog-review workflow ([#779](https://github.com/laurigates/claude-plugins/issues/779)) ([dfe620c](https://github.com/laurigates/claude-plugins/commit/dfe620c615f74b09c9eb6b408ef0f254ef497450))

## [3.19.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.18.0...blueprint-plugin-v3.19.0) (2026-02-20)


### Features

* **blueprint-plugin:** revise init questions for streamlined onboarding ([1942c1e](https://github.com/laurigates/claude-plugins/commit/1942c1e51d796afbf1225cddf9ab080351bd75e2))


### Code Refactoring

* **blueprint-plugin:** blueprint-init workflow and simplify user prompts ([#768](https://github.com/laurigates/claude-plugins/issues/768)) ([1942c1e](https://github.com/laurigates/claude-plugins/commit/1942c1e51d796afbf1225cddf9ab080351bd75e2))

## [3.18.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.17.0...blueprint-plugin-v3.18.0) (2026-02-18)


### Features

* introduce three-tier model palette (opus/sonnet/haiku) ([#709](https://github.com/laurigates/claude-plugins/issues/709)) ([2c1e9cc](https://github.com/laurigates/claude-plugins/commit/2c1e9ccff5d48c2b426beac5b3b38cd4576c79a0))

## [3.17.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.16.6...blueprint-plugin-v3.17.0) (2026-02-17)


### Features

* **blueprint-plugin:** add task registry for operational metadata tracking ([#706](https://github.com/laurigates/claude-plugins/issues/706)) ([565540d](https://github.com/laurigates/claude-plugins/commit/565540dbfa37c14154b0c23320306089054601b7))

## [3.16.6](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.16.5...blueprint-plugin-v3.16.6) (2026-02-15)


### Bug Fixes

* remove pipe/ls operators from context commands and add CI linting ([#653](https://github.com/laurigates/claude-plugins/issues/653)) ([7a01eef](https://github.com/laurigates/claude-plugins/commit/7a01eef21495ed6243277fbaa88082b7ecabc793))

## [3.16.5](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.16.4...blueprint-plugin-v3.16.5) (2026-02-15)


### Bug Fixes

* replace broken context command patterns in skill files ([#644](https://github.com/laurigates/claude-plugins/issues/644)) ([440ba34](https://github.com/laurigates/claude-plugins/commit/440ba347bcc73a0512f74975cfd6b4af9fe8566e))

## [3.16.4](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.16.3...blueprint-plugin-v3.16.4) (2026-02-14)


### Code Refactoring

* extract detailed content to REFERENCE.md files ([#605](https://github.com/laurigates/claude-plugins/issues/605)) ([7efbd83](https://github.com/laurigates/claude-plugins/commit/7efbd83b9a2b1ef67be702206396ba6d8102684d))

## [3.16.3](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.16.2...blueprint-plugin-v3.16.3) (2026-02-14)


### Documentation

* **git-plugin:** add conventional commits standards ([#616](https://github.com/laurigates/claude-plugins/issues/616)) ([5b74389](https://github.com/laurigates/claude-plugins/commit/5b74389ecdf5223dd62368390ecd9b36ccb1596c))

## [3.16.2](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.16.1...blueprint-plugin-v3.16.2) (2026-02-14)


### Code Refactoring

* restructure 11 skills to execution pattern ([#609](https://github.com/laurigates/claude-plugins/issues/609)) ([0aff44a](https://github.com/laurigates/claude-plugins/commit/0aff44ae5768e3cd3aedfed568137738fc298bbc))

## [3.16.1](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.16.0...blueprint-plugin-v3.16.1) (2026-02-12)


### Bug Fixes

* standardize skill name fields to kebab-case across all plugins ([72c0f83](https://github.com/laurigates/claude-plugins/commit/72c0f837a1b07004850c5906a30d619a79098f69))

## [3.16.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.15.0...blueprint-plugin-v3.16.0) (2026-02-12)


### Features

* **blueprint-plugin:** add v3.0→v3.1 migration and remove work-overview references ([e9849b0](https://github.com/laurigates/claude-plugins/commit/e9849b0a0d3d434432d32e68fee3498696fb09c8))

## [3.15.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.14.2...blueprint-plugin-v3.15.0) (2026-02-09)


### Features

* **blueprint-plugin,documentation-plugin:** adapt skills to Claude Code auto memory and [@import](https://github.com/import) features ([f18e27b](https://github.com/laurigates/claude-plugins/commit/f18e27bb0b2261e2a829659b919ee0f5f4fb1a4e))

## [3.14.2](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.14.1...blueprint-plugin-v3.14.2) (2026-02-08)


### Code Refactoring

* reframe negative guidance as positive guidance across skills ([7e755ee](https://github.com/laurigates/claude-plugins/commit/7e755ee1c32c39c124f3204a0d0a8d1d770e1573))

## [3.14.1](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.14.0...blueprint-plugin-v3.14.1) (2026-02-08)


### Bug Fixes

* update skill review dates to trigger release sync ([#489](https://github.com/laurigates/claude-plugins/issues/489)) ([ca20d06](https://github.com/laurigates/claude-plugins/commit/ca20d0667baaa31dfa805c7dc775a1828c515223))

## [3.14.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.13.1...blueprint-plugin-v3.14.0) (2026-02-07)


### Features

* **blueprint-plugin:** add dry-run/report-only modes to blueprint skills ([#463](https://github.com/laurigates/claude-plugins/issues/463)) ([91bedfc](https://github.com/laurigates/claude-plugins/commit/91bedfc1e75d42da0d0772679a0a8c2f881e46d4))

## [3.14.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.13.1...blueprint-plugin-v3.14.0) (2026-02-07)


### Features

* **blueprint-plugin:** add dry-run/report-only modes to blueprint skills ([#463](https://github.com/laurigates/claude-plugins/issues/463)) ([91bedfc](https://github.com/laurigates/claude-plugins/commit/91bedfc1e75d42da0d0772679a0a8c2f881e46d4))

## [3.13.1](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.13.0...blueprint-plugin-v3.13.1) (2026-02-06)


### Bug Fixes

* **frontmatter:** resolve 83 validation errors across 75 files ([#434](https://github.com/laurigates/claude-plugins/issues/434)) ([5beb75e](https://github.com/laurigates/claude-plugins/commit/5beb75ed4b2cb0431d060bd7102903495c03c6c5))

## [3.13.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.12.0...blueprint-plugin-v3.13.0) (2026-02-06)


### Features

* **blueprint-plugin:** improve ADR/docs commands with programmatic listing pattern ([8d02b54](https://github.com/laurigates/claude-plugins/commit/8d02b54e7cc24e8ecf80b90d3aae25b844b270f5))

## [3.12.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.11.0...blueprint-plugin-v3.12.0) (2026-02-05)


### Features

* **blueprint-plugin:** consolidate tracking files and add work-order auto-creation ([0cb7b59](https://github.com/laurigates/claude-plugins/commit/0cb7b59a95bb67433827ca4700ac57ec8a67db96))

## [3.12.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.11.0...blueprint-plugin-v3.12.0) (2026-02-05)


### Features

* **blueprint-plugin:** consolidate tracking files and add work-order auto-creation ([0cb7b59](https://github.com/laurigates/claude-plugins/commit/0cb7b59a95bb67433827ca4700ac57ec8a67db96))

## [3.12.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.11.0...blueprint-plugin-v3.12.0) (2026-02-05)


### Features

* **blueprint-plugin:** consolidate tracking files and add work-order auto-creation ([0cb7b59](https://github.com/laurigates/claude-plugins/commit/0cb7b59a95bb67433827ca4700ac57ec8a67db96))

## [3.11.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.10.1...blueprint-plugin-v3.11.0) (2026-02-04)


### Features

* Add args and argument-hint parameters to commands ([6f7958e](https://github.com/laurigates/claude-plugins/commit/6f7958e78ba39b91e6d1e918935d58ae7ad376aa))
* **blueprint-plugin:** consolidate tracking files and add work-order auto-creation ([0cb7b59](https://github.com/laurigates/claude-plugins/commit/0cb7b59a95bb67433827ca4700ac57ec8a67db96))

## [3.11.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.10.1...blueprint-plugin-v3.11.0) (2026-02-03)


### Features

* Add args and argument-hint parameters to commands ([6f7958e](https://github.com/laurigates/claude-plugins/commit/6f7958e78ba39b91e6d1e918935d58ae7ad376aa))

## [3.10.1](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.10.0...blueprint-plugin-v3.10.1) (2026-02-01)


### Code Refactoring

* **blueprint-plugin:** remove deprecated generate-commands ([#292](https://github.com/laurigates/claude-plugins/issues/292)) ([438cb35](https://github.com/laurigates/claude-plugins/commit/438cb353127522bc1c96c499d4fcabbb71934969))

## [3.10.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.9.0...blueprint-plugin-v3.10.0) (2026-01-30)


### Features

* **blueprint-plugin:** refactor to derive-* commands and add git-based rule derivation ([ea33c2c](https://github.com/laurigates/claude-plugins/commit/ea33c2c6cc83c05167677022d5524434240a53ad))

## [3.9.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.8.1...blueprint-plugin-v3.9.0) (2026-01-29)


### Features

* **blueprint:** add /blueprint:adr-list command ([#240](https://github.com/laurigates/claude-plugins/issues/240)) ([c80c1ba](https://github.com/laurigates/claude-plugins/commit/c80c1baaecddad401d9d29c02e45fa30fff81795))

## [3.8.1](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.8.0...blueprint-plugin-v3.8.1) (2026-01-25)


### Bug Fixes

* rename marketplace from 'lgates-claude-plugins' to 'laurigates-plugins' ([#195](https://github.com/laurigates/claude-plugins/issues/195)) ([4310935](https://github.com/laurigates/claude-plugins/commit/43109350d121f9c0749af86461daef9849eea133))

## [3.8.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.7.1...blueprint-plugin-v3.8.0) (2026-01-23)


### Features

* add model specification to all skills and commands ([#131](https://github.com/laurigates/claude-plugins/issues/131)) ([81f2961](https://github.com/laurigates/claude-plugins/commit/81f296155b50864b8b1687b9eb18a9c2cbb08791))

## [3.7.1](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.7.0...blueprint-plugin-v3.7.1) (2026-01-22)


### Bug Fixes

* **blueprint-plugin:** wrap hook definitions in hooks key for external file loading ([#127](https://github.com/laurigates/claude-plugins/issues/127)) ([751eb57](https://github.com/laurigates/claude-plugins/commit/751eb57e60aa3d294c517e9d0032e1c59487c6d5))

## [3.7.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.6.0...blueprint-plugin-v3.7.0) (2026-01-21)


### Features

* **blueprint-plugin:** add validation hooks for PRPs and ADRs ([5cd142f](https://github.com/laurigates/claude-plugins/commit/5cd142f1a91f3917d4bca1229e43de9130e62c72))

## [3.6.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.5.0...blueprint-plugin-v3.6.0) (2026-01-20)


### Features

* **blueprint-plugin:** add unified document ID system for traceability ([#110](https://github.com/laurigates/claude-plugins/issues/110)) ([502ad7b](https://github.com/laurigates/claude-plugins/commit/502ad7b73314078f11f28f75b984789fba27930d))

## [3.5.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.4.0...blueprint-plugin-v3.5.0) (2026-01-18)


### Features

* add shell-scripting rule for safe frontmatter extraction ([#101](https://github.com/laurigates/claude-plugins/issues/101)) ([de1ae61](https://github.com/laurigates/claude-plugins/commit/de1ae612228e0ee1a3a88aadac89792e25559aa1))

## [3.4.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.3.0...blueprint-plugin-v3.4.0) (2026-01-17)


### Features

* **blueprint-plugin:** automate feature tracker sync in development loop ([#97](https://github.com/laurigates/claude-plugins/issues/97)) ([0491d9f](https://github.com/laurigates/claude-plugins/commit/0491d9fb5857fd96c5f62ba42c2dc341a7e91c50))

## [3.3.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.2.1...blueprint-plugin-v3.3.0) (2026-01-17)


### Features

* **blueprint-plugin:** add structured logging for deferred PRP items ([#93](https://github.com/laurigates/claude-plugins/issues/93)) ([89e853a](https://github.com/laurigates/claude-plugins/commit/89e853a9170e3b39cd92ec517926af39005e0f2c))
* **blueprint-plugin:** always commit CLAUDE.md and .claude/rules/ ([#94](https://github.com/laurigates/claude-plugins/issues/94)) ([4bf328f](https://github.com/laurigates/claude-plugins/commit/4bf328f961f16cf8ed29d25d8f6e2e5f84775795))

## [3.2.1](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.2.0...blueprint-plugin-v3.2.1) (2026-01-15)


### Documentation

* **blueprint-plugin:** update diagrams with ADR conflict detection ([e14cc65](https://github.com/laurigates/claude-plugins/commit/e14cc657a73c7510897bda1e594f49809bf51e82))

## [3.2.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.1.0...blueprint-plugin-v3.2.0) (2026-01-15)


### Features

* **blueprint-plugin:** add ADR conflict detection and relationship tracking ([aac8b94](https://github.com/laurigates/claude-plugins/commit/aac8b94fe3c5942a06b9366aa8cd2d032d0300a0))

## [3.1.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.0.1...blueprint-plugin-v3.1.0) (2026-01-15)


### Features

* **blueprint-plugin:** add retroactive import command for existing projects ([4b83477](https://github.com/laurigates/claude-plugins/commit/4b83477cff3c55a687d42897d9da37f09d717a61))

## [3.0.1](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v3.0.0...blueprint-plugin-v3.0.1) (2026-01-15)


### Documentation

* **blueprint-plugin:** add comprehensive workflow diagrams ([#73](https://github.com/laurigates/claude-plugins/issues/73)) ([85a610e](https://github.com/laurigates/claude-plugins/commit/85a610e3d85ee16c89e77f2fc373241f23c941fe))

## [3.0.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v2.0.0...blueprint-plugin-v3.0.0) (2026-01-09)


### ⚠ BREAKING CHANGES

* **blueprint-plugin:** Blueprint state moves from .claude/blueprints/ to docs/blueprint/

### Features

* **blueprint-plugin:** add automatic document detection and management ([ecafdfd](https://github.com/laurigates/claude-plugins/commit/ecafdfdf96bca4c78ce6cda099a9a3f14230ce25))
* **blueprint-plugin:** add feature tracking for requirements management ([cba73bc](https://github.com/laurigates/claude-plugins/commit/cba73bcaada9e59a2f973b9fa0cff039ca7a0f68))
* **blueprint-plugin:** implement v3.0 structure migration ([4fde69f](https://github.com/laurigates/claude-plugins/commit/4fde69fcacb5d33180296ce1c30a475c211c066c))


### Bug Fixes

* sync plugin.json versions to match release-please manifest ([1ac44e1](https://github.com/laurigates/claude-plugins/commit/1ac44e1240eed27eb3f829edaaac9bc863634d89))


### Documentation

* **blueprint-plugin:** add ADR-0011 for blueprint state relocation ([87d92a5](https://github.com/laurigates/claude-plugins/commit/87d92a5d61204064a747638ec797efbfd6d41abb))

## [2.0.0](https://github.com/laurigates/claude-plugins/compare/blueprint-plugin-v1.1.0...blueprint-plugin-v2.0.0) (2025-12-28)


### ⚠ BREAKING CHANGES

* **blueprint-plugin:** Blueprint structure has changed significantly:
    - PRDs, ADRs, PRPs now in docs/ instead of .claude/blueprints/
    - Generated skills/commands in .claude/blueprints/generated/
    - Custom overrides in .claude/skills/ and .claude/commands/

### Features

* **blueprint-plugin:** add GitHub issue integration to work orders ([52e10d2](https://github.com/laurigates/claude-plugins/commit/52e10d201fc979e6d6db174854b50ece448e0ba7))
* **blueprint-plugin:** add PRD/ADR onboarding commands and agents ([e80d62f](https://github.com/laurigates/claude-plugins/commit/e80d62fd702b811a45ff4c42d8d1cdfbd494675e))
* **blueprint-plugin:** three-layer architecture with docs/ for PRDs ([e221acd](https://github.com/laurigates/claude-plugins/commit/e221acd34c289d2737b9083a29f8153e0ea28ec8))
* **blueprint:** add version tracking, modular rules, and CLAUDE.md management ([e6fd2c0](https://github.com/laurigates/claude-plugins/commit/e6fd2c01554c474044b88bafe95aef9d534b6b1a))
