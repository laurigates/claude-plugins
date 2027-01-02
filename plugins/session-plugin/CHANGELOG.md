# Changelog

## [1.27.2](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.27.1...session-plugin-v1.27.2) (2027-01-02)


### Documentation

* **session-plugin:** shorten session-distill ([e1cb462](https://github.com/laurigates/claude-plugins/commit/e1cb462d75eb4d595a6b80c71905aa6a6e3b8178)), refs [#3992](https://github.com/laurigates/claude-plugins/issues/3992)

## [1.27.1](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.27.0...session-plugin-v1.27.1) (2027-01-01)


### Bug Fixes

* **session-plugin:** grant session-wrap the gh pr edit it runs ([fb2a2dd](https://github.com/laurigates/claude-plugins/commit/fb2a2ddcdbd2a60345ee61e495d3dc84840c30f9)), refs [#3992](https://github.com/laurigates/claude-plugins/issues/3992)

## [1.27.0](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.26.1...session-plugin-v1.27.0) (2026-12-31)


### Features

* **session-plugin:** append the version marker to block messages ([d7197a8](https://github.com/laurigates/claude-plugins/commit/d7197a80c3bb9278c361f0a0bdbea9829ace6773)), refs [#3532](https://github.com/laurigates/claude-plugins/issues/3532)


### Bug Fixes

* **session-plugin:** pass the build:&lt;plugin&gt; label in session-distill's PR hand-off ([#4286](https://github.com/laurigates/claude-plugins/issues/4286)) ([26262aa](https://github.com/laurigates/claude-plugins/commit/26262aaea6dbe1c4b36b10d614375c7764523bac))

## [1.26.1](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.26.0...session-plugin-v1.26.1) (2026-12-26)


### Bug Fixes

* **evaluate-plugin:** correct the model comparison and record its result ([#4254](https://github.com/laurigates/claude-plugins/issues/4254)) ([1173771](https://github.com/laurigates/claude-plugins/commit/1173771bd754dad9435d9894644d71c1f737d93b))
* **session-plugin:** keep a promote clone that holds local tags or nested repos ([5773795](https://github.com/laurigates/claude-plugins/commit/5773795804411b02f095030a4985ef2c1587ae32)), refs [#4237](https://github.com/laurigates/claude-plugins/issues/4237)

## [1.26.0](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.25.1...session-plugin-v1.26.0) (2026-12-25)


### Features

* **adapters:** support OpenCode 2 and keep user agents on install ([#4215](https://github.com/laurigates/claude-plugins/issues/4215)) ([dbff0e1](https://github.com/laurigates/claude-plugins/commit/dbff0e11c4957e9b8db4a5620c87addf049eba37))

## [1.25.1](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.25.0...session-plugin-v1.25.1) (2026-12-24)


### Bug Fixes

* **skills:** stop 34 skills failing to load, and report exec-capable grants ([#4225](https://github.com/laurigates/claude-plugins/issues/4225)) ([5533a8a](https://github.com/laurigates/claude-plugins/commit/5533a8a703338780a47ee6f5d2ff534d80d83823))

## [1.25.0](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.24.0...session-plugin-v1.25.0) (2026-12-24)


### Features

* gate promote hand-offs and find consumers of a name across repos ([#4210](https://github.com/laurigates/claude-plugins/issues/4210)) ([4ce6929](https://github.com/laurigates/claude-plugins/commit/4ce6929e3ff2818cd3879a810b354fc1a680f9a8))

## [1.24.0](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.23.1...session-plugin-v1.24.0) (2026-12-24)


### Features

* **feedback-plugin:** scan feedback drafts for private detail before filing ([07482b7](https://github.com/laurigates/claude-plugins/commit/07482b72a0cca21d4ddb28fbf7ab684bcc4fcc79)), refs [#3681](https://github.com/laurigates/claude-plugins/issues/3681)


### Bug Fixes

* **feedback-plugin:** close the gaps a review found in the leak scan ([eacc566](https://github.com/laurigates/claude-plugins/commit/eacc566fd21ec39f26e6eb189c33159c29427876)), refs [#3681](https://github.com/laurigates/claude-plugins/issues/3681)
* **session-plugin:** flag an email address followed by a colon in issue drafts ([03c95bd](https://github.com/laurigates/claude-plugins/commit/03c95bd1218e5afd42b961d9639b6b1eabc1d7b8)), refs [#3681](https://github.com/laurigates/claude-plugins/issues/3681)
* **session-plugin:** keep example addresses exempt before a colon ([aa354df](https://github.com/laurigates/claude-plugins/commit/aa354df14b09134540ef0ee1632bd216aa431e91)), refs [#3681](https://github.com/laurigates/claude-plugins/issues/3681)

## [1.23.1](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.23.0...session-plugin-v1.23.1) (2026-12-24)


### Bug Fixes

* **session-plugin:** say how to ask in a harness without AskUserQuestion ([0af86b0](https://github.com/laurigates/claude-plugins/commit/0af86b04684e38e2d11109a29f66b6503316da08)), refs [#4006](https://github.com/laurigates/claude-plugins/issues/4006)

## [1.23.0](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.22.1...session-plugin-v1.23.0) (2026-12-23)


### Features

* **session-plugin:** read workflow runs from pi session files ([0d9fd91](https://github.com/laurigates/claude-plugins/commit/0d9fd91b4c80bd9d74134e64ee3341980c3615a7)), closes [#4003](https://github.com/laurigates/claude-plugins/issues/4003)


### Bug Fixes

* **session-plugin:** keep pi workflow runs after a malformed argument ([b6fa2b3](https://github.com/laurigates/claude-plugins/commit/b6fa2b3fa53697848b6fa45d4b67dc94a3d0ad8b)), closes [#4003](https://github.com/laurigates/claude-plugins/issues/4003)

## [1.22.1](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.22.0...session-plugin-v1.22.1) (2026-12-23)


### Bug Fixes

* **session-plugin:** drop heredoc bodies from the distill digest, name the main checkout ([770a537](https://github.com/laurigates/claude-plugins/commit/770a537f038011d33773487f042c2701b40c3e94)), closes [#4160](https://github.com/laurigates/claude-plugins/issues/4160)

## [1.22.0](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.21.6...session-plugin-v1.22.0) (2026-12-23)


### Features

* **session-plugin:** check every session-end for operations no skill covers ([#4177](https://github.com/laurigates/claude-plugins/issues/4177)) ([f098692](https://github.com/laurigates/claude-plugins/commit/f098692be4b315886ae4e953323f3229a49cd763))

## [1.21.6](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.21.5...session-plugin-v1.21.6) (2026-12-23)


### Bug Fixes

* **session-plugin:** correct the plugin content against current docs ([bae21fb](https://github.com/laurigates/claude-plugins/commit/bae21fbbb6981ec2bc0d34a7cb310b4c92baed75))

## [1.21.5](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.21.4...session-plugin-v1.21.5) (2026-12-10)


### Bug Fixes

* **session-plugin:** name formats tried when workflow-capture-survey skips ([#4033](https://github.com/laurigates/claude-plugins/issues/4033)) ([b5ca811](https://github.com/laurigates/claude-plugins/commit/b5ca811baecec0ef8d03c4a84db0f2bec103f480)), closes [#4003](https://github.com/laurigates/claude-plugins/issues/4003)

## [1.21.4](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.21.3...session-plugin-v1.21.4) (2026-12-08)


### Bug Fixes

* **session-plugin:** resolve pi transcripts in workflow-capture-survey ([#4015](https://github.com/laurigates/claude-plugins/issues/4015)) ([ac41c5f](https://github.com/laurigates/claude-plugins/commit/ac41c5fd999ef3d5ca46e64771f79df6fc8223e1)), closes [#4003](https://github.com/laurigates/claude-plugins/issues/4003)

## [1.21.3](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.21.2...session-plugin-v1.21.3) (2026-12-05)


### Bug Fixes

* issue convergence round 2 (changelog reviews, verifier rollups, blueprint, configure, grants) ([#3983](https://github.com/laurigates/claude-plugins/issues/3983)) ([b4eb15b](https://github.com/laurigates/claude-plugins/commit/b4eb15b425ce1b60fdef1a1c941eef38789b06e5))

## [1.21.2](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.21.1...session-plugin-v1.21.2) (2026-12-03)


### Bug Fixes

* **session-plugin:** stop the end nudge advertising the per-task loop ([d0d0068](https://github.com/laurigates/claude-plugins/commit/d0d0068899f7fcb2d5b145c22eacd78db3940e04)), closes [#2360](https://github.com/laurigates/claude-plugins/issues/2360)

## [1.21.1](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.21.0...session-plugin-v1.21.1) (2026-11-28)


### Bug Fixes

* **session-plugin:** warn on an unrecognised workflow layout and skip version quads ([#3888](https://github.com/laurigates/claude-plugins/issues/3888)) ([85d1dcb](https://github.com/laurigates/claude-plugins/commit/85d1dcbbe57d17b0920a6d6827d0f77262bd5e60))

## [1.21.0](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.20.1...session-plugin-v1.21.0) (2026-11-26)


### Features

* **session-plugin:** end session-end with a handoff prompt ([#3861](https://github.com/laurigates/claude-plugins/issues/3861)) ([cf0b7a7](https://github.com/laurigates/claude-plugins/commit/cf0b7a76db822df120fd5f985aa3bbe53f8f288e))

## [1.20.1](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.20.0...session-plugin-v1.20.1) (2026-11-25)


### Bug Fixes

* **session-plugin:** make session-end's Step 4 question survive a worker restart ([#3739](https://github.com/laurigates/claude-plugins/issues/3739)) ([39b768f](https://github.com/laurigates/claude-plugins/commit/39b768fd596531c734c70f154ffd014399498521)), closes [#3689](https://github.com/laurigates/claude-plugins/issues/3689)

## [1.20.0](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.19.0...session-plugin-v1.20.0) (2026-11-25)


### Features

* **session-plugin:** flag an origin remote that shares no history with the checkout ([17254fd](https://github.com/laurigates/claude-plugins/commit/17254fd3956b6f72c221c914b47af2b0acfe31b0)), closes [#3450](https://github.com/laurigates/claude-plugins/issues/3450)

## [1.19.0](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.18.3...session-plugin-v1.19.0) (2026-11-25)


### Features

* **session-plugin:** keep a ledger of sessions closed without session-end ([6b758f4](https://github.com/laurigates/claude-plugins/commit/6b758f459b13e195a073a41463e3a0bceb9e6511))

## [1.18.3](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.18.2...session-plugin-v1.18.3) (2026-11-20)


### Bug Fixes

* **session-plugin:** replace two stale references in session-wrap and the session-end nudge ([#3736](https://github.com/laurigates/claude-plugins/issues/3736)) ([de92819](https://github.com/laurigates/claude-plugins/commit/de928199021424172bf142ca98b802c75cbc477f)), closes [#3682](https://github.com/laurigates/claude-plugins/issues/3682)

## [1.18.2](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.18.1...session-plugin-v1.18.2) (2026-11-16)


### Bug Fixes

* **session-plugin:** count only installed plugin versions in the workflow-capture survey ([#3711](https://github.com/laurigates/claude-plugins/issues/3711)) ([e92de12](https://github.com/laurigates/claude-plugins/commit/e92de12374c816df5e09535a6f8694415d36b8bd)), closes [#3685](https://github.com/laurigates/claude-plugins/issues/3685)

## [1.18.1](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.18.0...session-plugin-v1.18.1) (2026-11-15)


### Bug Fixes

* **repo:** drop command substitutions that void bundled-script grants and guard them marketplace-wide ([#3663](https://github.com/laurigates/claude-plugins/issues/3663)) ([7b76407](https://github.com/laurigates/claude-plugins/commit/7b7640740c4dba42bb4e491f7ca44f1df8b1f720))

## [1.18.0](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.17.2...session-plugin-v1.18.0) (2026-11-14)


### Features

* **session-plugin:** add session-workflow-capture skill ([85f5aa8](https://github.com/laurigates/claude-plugins/commit/85f5aa87a41c2d28838e09219a5d227103fee7d2))
* **session-plugin:** run workflow capture as a session-end pass ([f8d53d2](https://github.com/laurigates/claude-plugins/commit/f8d53d2c467b8e151c7b62f6a43bee8f5bf074e8))

## [1.17.2](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.17.1...session-plugin-v1.17.2) (2026-11-11)


### Bug Fixes

* **session-plugin:** print session-survey GHID as an integer ([#3599](https://github.com/laurigates/claude-plugins/issues/3599)) ([21c8b3d](https://github.com/laurigates/claude-plugins/commit/21c8b3dd093e02200e66e61a017962a9672e486c)), closes [#3592](https://github.com/laurigates/claude-plugins/issues/3592)

## [1.17.1](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.17.0...session-plugin-v1.17.1) (2026-11-07)


### Bug Fixes

* **session-plugin:** report cloud-restricted, not auth, behind the cloud proxy ([#3502](https://github.com/laurigates/claude-plugins/issues/3502)) ([8a3e5e3](https://github.com/laurigates/claude-plugins/commit/8a3e5e3ee9b41dc37565bb0d5a094b03d6205e17)), closes [#3488](https://github.com/laurigates/claude-plugins/issues/3488)

## [1.17.0](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.16.0...session-plugin-v1.17.0) (2026-11-07)


### Features

* **session-plugin:** survey each child checkout of a workspace root ([#3456](https://github.com/laurigates/claude-plugins/issues/3456)) ([59b731e](https://github.com/laurigates/claude-plugins/commit/59b731ef531670a2ef08cacceb50882e64db92f6))

## [1.16.0](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.15.0...session-plugin-v1.16.0) (2026-11-07)


### Features

* **adapters:** OpenCode transcript source for session-distill and session nudges ([#3463](https://github.com/laurigates/claude-plugins/issues/3463)) ([99e40d4](https://github.com/laurigates/claude-plugins/commit/99e40d4e8cdb1ba2feaa14fdbcdb250605131fe6))

## [1.15.0](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.14.2...session-plugin-v1.15.0) (2026-11-02)


### Features

* **session-plugin:** run reversible session-end passes first, ask once at the end ([#3371](https://github.com/laurigates/claude-plugins/issues/3371)) ([3a98ae2](https://github.com/laurigates/claude-plugins/commit/3a98ae280c63caf23e7464653e20f0a249d4e632))


### Bug Fixes

* **session-plugin:** gate the session-end nudge on the user's own last message ([10ecbb4](https://github.com/laurigates/claude-plugins/commit/10ecbb4c6dca15a8de073f4f54814dc9e15fda3b)), closes [#3180](https://github.com/laurigates/claude-plugins/issues/3180)
* **session-plugin:** name the project after the main checkout in a linked worktree ([#3324](https://github.com/laurigates/claude-plugins/issues/3324)) ([c5fd8b5](https://github.com/laurigates/claude-plugins/commit/c5fd8b55209336351db5fc846aac73da8db5c996)), closes [#3314](https://github.com/laurigates/claude-plugins/issues/3314)

## [1.14.2](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.14.1...session-plugin-v1.14.2) (2026-10-24)


### Bug Fixes

* **session-plugin:** keep a work order out of the drain list while its bpid has pending tasks ([#3187](https://github.com/laurigates/claude-plugins/issues/3187)) ([3a8494a](https://github.com/laurigates/claude-plugins/commit/3a8494a9afd8f8a6d478e32a6a044dd27af375fc))

## [1.14.1](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.14.0...session-plugin-v1.14.1) (2026-10-23)


### Bug Fixes

* **session-plugin:** flag an unparseable feature tracker with TRACKER_PARSE_OK ([#3170](https://github.com/laurigates/claude-plugins/issues/3170)) ([cbee3b8](https://github.com/laurigates/claude-plugins/commit/cbee3b8d65c5861b4e0b1dfbeeee874a8a583c01))

## [1.14.0](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.13.8...session-plugin-v1.14.0) (2026-10-22)


### Features

* **session-plugin:** emit availability and linkage keys in session-survey.sh ([#3161](https://github.com/laurigates/claude-plugins/issues/3161)) ([7e1a31a](https://github.com/laurigates/claude-plugins/commit/7e1a31af897ecd473fc6f73a09616cb7cbc555dd)), closes [#2360](https://github.com/laurigates/claude-plugins/issues/2360)

## [1.13.8](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.13.7...session-plugin-v1.13.8) (2026-10-17)


### Bug Fixes

* **session-plugin:** keep the discussions query out of GH_FAIL_REASON and summary mode ([fb946c1](https://github.com/laurigates/claude-plugins/commit/fb946c1f6b8499dd50a0224e6c916a2fe115e52f)), closes [#2569](https://github.com/laurigates/claude-plugins/issues/2569)

## [1.13.7](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.13.6...session-plugin-v1.13.7) (2026-10-10)


### Bug Fixes

* **session-plugin:** report an unreachable task store and surface unanswered Discussions in spinup ([#2987](https://github.com/laurigates/claude-plugins/issues/2987)) ([3364bda](https://github.com/laurigates/claude-plugins/commit/3364bda1f591b5411395690e87840dcd41d28e10))

## [1.13.6](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.13.5...session-plugin-v1.13.6) (2026-10-10)


### Bug Fixes

* **scripts:** sweep printf|echo "$var" | grep -q from every pipefail suite and widen lint Check 6 ([#2996](https://github.com/laurigates/claude-plugins/issues/2996)) ([32f124d](https://github.com/laurigates/claude-plugins/commit/32f124d41f428967305ef6beb564fd8ebc1f3279))

## [1.13.5](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.13.4...session-plugin-v1.13.5) (2026-10-10)


### Bug Fixes

* **scripts:** read captured output from here-strings so grep -q cannot SIGPIPE a pipefail test ([#2992](https://github.com/laurigates/claude-plugins/issues/2992)) ([2e2865c](https://github.com/laurigates/claude-plugins/commit/2e2865c782f1b712c064b06ef8d871f2b1a1caa6))

## [1.13.4](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.13.3...session-plugin-v1.13.4) (2026-10-07)


### Bug Fixes

* **skills:** resolve slash commands and read references/ sidecars in content guards ([#2945](https://github.com/laurigates/claude-plugins/issues/2945)) ([3057350](https://github.com/laurigates/claude-plugins/commit/305735016549ce5c66f5b4b9803c61bfec46ec75))

## [1.13.3](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.13.2...session-plugin-v1.13.3) (2026-10-07)


### Bug Fixes

* **skills:** point at anchors, not directions — ratchet + reference-file guard ([#2941](https://github.com/laurigates/claude-plugins/issues/2941)) ([47b65fa](https://github.com/laurigates/claude-plugins/commit/47b65faf0fd141ca5dff9cf435717196e385b115))

## [1.13.2](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.13.1...session-plugin-v1.13.2) (2026-10-07)


### Bug Fixes

* **skills:** correct sixteen content defects from the split sweep ([#2940](https://github.com/laurigates/claude-plugins/issues/2940)) ([9008c65](https://github.com/laurigates/claude-plugins/commit/9008c6586c27af680b6ee2afe2e238adbe1b2b00))

## [1.13.1](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.13.0...session-plugin-v1.13.1) (2026-10-07)


### Code Refactoring

* **skills:** move reference material out of oversized SKILL.md bodies ([#2925](https://github.com/laurigates/claude-plugins/issues/2925)) ([90e0e93](https://github.com/laurigates/claude-plugins/commit/90e0e93315e4728630a3c370e4018a4698e2c594))

## [1.13.0](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.12.1...session-plugin-v1.13.0) (2026-10-06)


### Features

* **testing-plugin:** add test-tripwire skill and route code-triggered deferrals to it ([#2911](https://github.com/laurigates/claude-plugins/issues/2911)) ([5c91e79](https://github.com/laurigates/claude-plugins/commit/5c91e7963ff6c0bad740479b8d85f31a90fd1afe))

## [1.12.1](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.12.0...session-plugin-v1.12.1) (2026-09-28)


### Bug Fixes

* **plugins:** quote CLAUDE_PLUGIN_ROOT in hook commands; apply 2.1.279-2.1.283 changelog review ([#2854](https://github.com/laurigates/claude-plugins/issues/2854)) ([3e15bf9](https://github.com/laurigates/claude-plugins/commit/3e15bf961986c0f475785fbac9b777d4f6ec4995))

## [1.12.0](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.11.1...session-plugin-v1.12.0) (2026-09-24)


### Features

* **adapters:** resolve Claude Code variables in OpenCode bash calls ([#2728](https://github.com/laurigates/claude-plugins/issues/2728)) ([990b091](https://github.com/laurigates/claude-plugins/commit/990b091e3d9d166e4a2757439a4ea094424a74cd))
* **adapters:** run session-plugin's spinup and end nudges under pi ([#2803](https://github.com/laurigates/claude-plugins/issues/2803)) ([adf469c](https://github.com/laurigates/claude-plugins/commit/adf469c6fd002bf0cc55f104078e1c4a8a03d3bb))
* **session-plugin:** surface unanswered Discussions in the session survey ([#2762](https://github.com/laurigates/claude-plugins/issues/2762)) ([794cdb8](https://github.com/laurigates/claude-plugins/commit/794cdb80a93e396e0d76d681a3458acfa0133d3c))


### Code Refactoring

* **skills:** disambiguate the rules-authoring skill descriptions (cluster 3) ([#2797](https://github.com/laurigates/claude-plugins/issues/2797)) ([b0d7d5d](https://github.com/laurigates/claude-plugins/commit/b0d7d5d10dd93378d6193c51cc521bf4f0066979)), closes [#2244](https://github.com/laurigates/claude-plugins/issues/2244)

## [1.11.1](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.11.0...session-plugin-v1.11.1) (2026-09-19)


### Bug Fixes

* **session-plugin:** gate distill recipe candidates on argument stability ([7861f3f](https://github.com/laurigates/claude-plugins/commit/7861f3fabc8dbb46c4fe4f2758052f6e38f70ea7)), closes [#2683](https://github.com/laurigates/claude-plugins/issues/2683)

## [1.11.0](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.10.5...session-plugin-v1.11.0) (2026-09-16)


### Features

* **session-plugin:** expose session skills to pi and read pi transcripts ([#2664](https://github.com/laurigates/claude-plugins/issues/2664)) ([1bf0762](https://github.com/laurigates/claude-plugins/commit/1bf07627c506a15a902b50fa5122845e5e0c4a75)), closes [#2661](https://github.com/laurigates/claude-plugins/issues/2661) [#2662](https://github.com/laurigates/claude-plugins/issues/2662)

## [1.10.5](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.10.4...session-plugin-v1.10.5) (2026-09-10)


### Bug Fixes

* **session-plugin:** resolve pack worktree to pack scope and correct comments ([#2602](https://github.com/laurigates/claude-plugins/issues/2602), [#2604](https://github.com/laurigates/claude-plugins/issues/2604)) ([#2640](https://github.com/laurigates/claude-plugins/issues/2640)) ([c881671](https://github.com/laurigates/claude-plugins/commit/c881671433d6b63010798abd0244baab2b06836f))

## [1.10.4](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.10.3...session-plugin-v1.10.4) (2026-09-05)


### Bug Fixes

* **session-plugin:** resolve GIT and PRS from the workspace root ([#2594](https://github.com/laurigates/claude-plugins/issues/2594)) ([67cf1a8](https://github.com/laurigates/claude-plugins/commit/67cf1a8dcd81590af0a25323c90066f62d0e505a))

## [1.10.3](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.10.2...session-plugin-v1.10.3) (2026-08-26)


### Bug Fixes

* **session-plugin:** report how far HEAD trails upstream in the GIT section ([bf9bc0d](https://github.com/laurigates/claude-plugins/commit/bf9bc0d29ccfeec4799943975cd1094a5fdfadef)), closes [#2500](https://github.com/laurigates/claude-plugins/issues/2500)
* **session-plugin:** report how far HEAD trails upstream via a BEHIND key ([#2502](https://github.com/laurigates/claude-plugins/issues/2502)) ([bf9bc0d](https://github.com/laurigates/claude-plugins/commit/bf9bc0d29ccfeec4799943975cd1094a5fdfadef))

## [1.10.2](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.10.1...session-plugin-v1.10.2) (2026-08-20)


### Bug Fixes

* **session-plugin:** stop piping into grep -q in test-session-survey's check() to avoid SIGPIPE-induced false failures ([c91ecca](https://github.com/laurigates/claude-plugins/commit/c91ecca432dbcb7e2ca90f787b849dcd4e52affc)), closes [#2452](https://github.com/laurigates/claude-plugins/issues/2452)

## [1.10.1](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.10.0...session-plugin-v1.10.1) (2026-08-20)


### Documentation

* repoint promoted-rule references and refresh catalog counts ([e9ad977](https://github.com/laurigates/claude-plugins/commit/e9ad97793e86fd81ba3670ba23d4f9b42ee9ed68)), closes [#353](https://github.com/laurigates/claude-plugins/issues/353)

## [1.10.0](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.9.9...session-plugin-v1.10.0) (2026-08-19)


### Features

* **session-plugin:** give GH_READY=false a reason code and an 8s budget ([#2433](https://github.com/laurigates/claude-plugins/issues/2433)) ([b52f695](https://github.com/laurigates/claude-plugins/commit/b52f69592e765c8af28d53c1e7cecf36631e25fb)), closes [#2425](https://github.com/laurigates/claude-plugins/issues/2425)

## [1.9.9](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.9.8...session-plugin-v1.9.9) (2026-08-15)


### Code Refactoring

* **skills:** disambiguate cluster-6 skill descriptions ([#2401](https://github.com/laurigates/claude-plugins/issues/2401)) ([08aee60](https://github.com/laurigates/claude-plugins/commit/08aee609a6308f4e53692229ea1177f69800c5ea)), closes [#2244](https://github.com/laurigates/claude-plugins/issues/2244)

## [1.9.8](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.9.7...session-plugin-v1.9.8) (2026-08-13)


### Bug Fixes

* **session-plugin:** catch separator-variant project slugs in session-survey ([#2377](https://github.com/laurigates/claude-plugins/issues/2377)) ([0ba4ef3](https://github.com/laurigates/claude-plugins/commit/0ba4ef3af0f6845b7d6b18c15c9031aed01b8b5a)), closes [#2355](https://github.com/laurigates/claude-plugins/issues/2355)

## [1.9.7](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.9.6...session-plugin-v1.9.7) (2026-08-11)


### Bug Fixes

* **session-plugin:** session-end and session-wrap request GITHUB_DRIFT via --with-dedup ([#2365](https://github.com/laurigates/claude-plugins/issues/2365)) ([e0eb470](https://github.com/laurigates/claude-plugins/commit/e0eb470fd02e19211d37ca1aeef2e42b51482d54)), closes [#2357](https://github.com/laurigates/claude-plugins/issues/2357)

## [1.9.6](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.9.5...session-plugin-v1.9.6) (2026-08-11)


### Bug Fixes

* **session-plugin:** blueprint auto-drain gate honors task_registry .enabled ([#2364](https://github.com/laurigates/claude-plugins/issues/2364)) ([d3f863a](https://github.com/laurigates/claude-plugins/commit/d3f863a0faea997c9c98b89861dce9a78b8946d6)), closes [#2358](https://github.com/laurigates/claude-plugins/issues/2358)
* **session-plugin:** session-end-nudge uses the collector's scope ladder ([#2363](https://github.com/laurigates/claude-plugins/issues/2363)) ([174b6c1](https://github.com/laurigates/claude-plugins/commit/174b6c124f50baa75eda5d795ffcf8d419375f7c)), closes [#2359](https://github.com/laurigates/claude-plugins/issues/2359)

## [1.9.5](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.9.4...session-plugin-v1.9.5) (2026-08-10)


### Bug Fixes

* **session-plugin:** distinguish exact-project task counts from prefix matches ([#2339](https://github.com/laurigates/claude-plugins/issues/2339)) ([a7cdf62](https://github.com/laurigates/claude-plugins/commit/a7cdf624914d69fa30506a4dc833042f4a295e38)), closes [#2323](https://github.com/laurigates/claude-plugins/issues/2323)

## [1.9.4](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.9.3...session-plugin-v1.9.4) (2026-08-08)


### Bug Fixes

* **repo:** correct five misfiring guards across hooks, session and CI ([#2308](https://github.com/laurigates/claude-plugins/issues/2308)) ([22612fd](https://github.com/laurigates/claude-plugins/commit/22612fdfd74d76fd6698e970763948a9714e9d2a)), closes [#2307](https://github.com/laurigates/claude-plugins/issues/2307) [#2306](https://github.com/laurigates/claude-plugins/issues/2306) [#2301](https://github.com/laurigates/claude-plugins/issues/2301) [#2304](https://github.com/laurigates/claude-plugins/issues/2304) [#2285](https://github.com/laurigates/claude-plugins/issues/2285)

## [1.9.3](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.9.2...session-plugin-v1.9.3) (2026-08-07)


### Bug Fixes

* **session-plugin:** repair five guards that silently did nothing or reported a confident wrong answer ([#2277](https://github.com/laurigates/claude-plugins/issues/2277)) ([fa53f8c](https://github.com/laurigates/claude-plugins/commit/fa53f8c377763faa0166b4d9d340b70d2bc27cca))

## [1.9.2](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.9.1...session-plugin-v1.9.2) (2026-07-30)


### Bug Fixes

* **session-plugin:** stop creating tasks an open PR or issue already tracks ([#2237](https://github.com/laurigates/claude-plugins/issues/2237)) ([418e210](https://github.com/laurigates/claude-plugins/commit/418e210c6acd82b5a2812a2166987cbe5a0231f0))

## [1.9.1](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.9.0...session-plugin-v1.9.1) (2026-07-27)


### Bug Fixes

* **session-plugin:** isolate session-distill promote from the shared checkout ([298fdca](https://github.com/laurigates/claude-plugins/commit/298fdcaf3899017ed117f52d712753d04c8f6375)), closes [#2113](https://github.com/laurigates/claude-plugins/issues/2113)

## [1.9.0](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.8.0...session-plugin-v1.9.0) (2026-07-14)


### Features

* **session-plugin:** add distill-survey.sh deterministic collector ([#2065](https://github.com/laurigates/claude-plugins/issues/2065)) ([e29353c](https://github.com/laurigates/claude-plugins/commit/e29353ca3e73ce0be47e13dfc99bcd80b99a373f))

## [1.8.0](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.7.0...session-plugin-v1.8.0) (2026-07-12)


### Features

* **session-plugin:** add upstream issue/PR candidate pass to wrap/end ([#2045](https://github.com/laurigates/claude-plugins/issues/2045)) ([af78c00](https://github.com/laurigates/claude-plugins/commit/af78c00b25becd45cfd5f3d0847c9d39f524bb25))

## [1.7.0](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.6.1...session-plugin-v1.7.0) (2026-07-05)


### Features

* **blueprint-plugin:** ambient blueprint operations via autonomy levels (ADR-0020) ([#2003](https://github.com/laurigates/claude-plugins/issues/2003)) ([f6ca4f7](https://github.com/laurigates/claude-plugins/commit/f6ca4f7f73003c9d0dcc8cedb46ae4967c7e3680))

## [1.6.1](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.6.0...session-plugin-v1.6.1) (2026-07-05)


### Bug Fixes

* **session-plugin:** surface gh availability so spinup retrieves GitHub issues ([#2001](https://github.com/laurigates/claude-plugins/issues/2001)) ([4a236f3](https://github.com/laurigates/claude-plugins/commit/4a236f3c196ea64a8abc26416b40de6cb0754dbe))

## [1.6.0](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.5.2...session-plugin-v1.6.0) (2026-07-05)


### Features

* **session-plugin:** surface blueprint tracker state in survey and offer drain pass at session-end ([#1998](https://github.com/laurigates/claude-plugins/issues/1998)) ([9a4b7a9](https://github.com/laurigates/claude-plugins/commit/9a4b7a9fa413d4c5442c108786750e08f54fa4b1))

## [1.5.2](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.5.1...session-plugin-v1.5.2) (2026-07-04)


### Bug Fixes

* **session-plugin:** base session-survey PRS on --author, not local branch ([#1941](https://github.com/laurigates/claude-plugins/issues/1941)) ([378b34c](https://github.com/laurigates/claude-plugins/commit/378b34c4f7584da0dd82a84c69b7ec5f85777600)), closes [#1915](https://github.com/laurigates/claude-plugins/issues/1915)

## [1.5.1](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.5.0...session-plugin-v1.5.1) (2026-07-04)


### Documentation

* archive completed/superseded planning docs under docs/archive/ ([#1940](https://github.com/laurigates/claude-plugins/issues/1940)) ([fe24f13](https://github.com/laurigates/claude-plugins/commit/fe24f1342e5f9370ed75729a86707bc5b66b7052)), closes [#1850](https://github.com/laurigates/claude-plugins/issues/1850) [#1460](https://github.com/laurigates/claude-plugins/issues/1460)

## [1.5.0](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.4.2...session-plugin-v1.5.0) (2026-06-29)


### Features

* **session-plugin:** add [PROMOTE] cross-repo promotion to session-distill ([#1881](https://github.com/laurigates/claude-plugins/issues/1881)) ([5b277cc](https://github.com/laurigates/claude-plugins/commit/5b277ccb76ed6ab2f26e753cccd3807adb4849d9))

## [1.4.2](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.4.1...session-plugin-v1.4.2) (2026-06-25)


### Bug Fixes

* **session-plugin:** session-end uses working UUID-capture command ([#1822](https://github.com/laurigates/claude-plugins/issues/1822)) ([18a5d24](https://github.com/laurigates/claude-plugins/commit/18a5d2495b50cf3511cc65276a04fa83f05d25ac))

## [1.4.1](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.4.0...session-plugin-v1.4.1) (2026-06-24)


### Code Refactoring

* **session-plugin:** extract shared read-only survey collector ([#1799](https://github.com/laurigates/claude-plugins/issues/1799)) ([57a10c2](https://github.com/laurigates/claude-plugins/commit/57a10c277d9666cfc8306be5803952705a9d6856))

## [1.4.0](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.3.3...session-plugin-v1.4.0) (2026-06-22)


### Features

* **session-plugin:** surface untracked assigned GitHub issues in spinup ([#1761](https://github.com/laurigates/claude-plugins/issues/1761)) ([6066c14](https://github.com/laurigates/claude-plugins/commit/6066c148512fdde1bb8411b26426e448690fc744))

## [1.3.3](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.3.2...session-plugin-v1.3.3) (2026-06-20)


### Bug Fixes

* **hooks-plugin:** guard test/hook mktemp -d sandboxes against shared-checkout git leak ([#1719](https://github.com/laurigates/claude-plugins/issues/1719)) ([448b212](https://github.com/laurigates/claude-plugins/commit/448b2127a7240136dffd721ad1309c2375cc0814))

## [1.3.2](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.3.1...session-plugin-v1.3.2) (2026-06-19)


### Bug Fixes

* **session-plugin:** prevent cross-project bleed in session-spinup ([#1705](https://github.com/laurigates/claude-plugins/issues/1705)) ([8d7312c](https://github.com/laurigates/claude-plugins/commit/8d7312ce6405692122f5ead89212e1968e91811a))

## [1.3.1](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.3.0...session-plugin-v1.3.1) (2026-06-18)


### Code Refactoring

* make Obsidian vault skills and vault-agent vault-agnostic ([#1698](https://github.com/laurigates/claude-plugins/issues/1698)) ([1e95452](https://github.com/laurigates/claude-plugins/commit/1e95452d966cbe8dcedb807a0717d2d1778c86af))

## [1.3.0](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.2.0...session-plugin-v1.3.0) (2026-06-18)


### Features

* **scripts:** context-command execution harness + sweep 122 fragile Context commands ([#1690](https://github.com/laurigates/claude-plugins/issues/1690)) ([609342f](https://github.com/laurigates/claude-plugins/commit/609342f2c5b6b5f2ee555f83dbac1f5f3dd1f93d))

## [1.2.0](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.1.0...session-plugin-v1.2.0) (2026-06-13)


### Features

* **session-plugin:** chain taskwarrior state sync into session teardown ([#1618](https://github.com/laurigates/claude-plugins/issues/1618)) ([f2c8cae](https://github.com/laurigates/claude-plugins/commit/f2c8cae82bbcf9c8c4ebb433068de21f491a082b))

## [1.1.0](https://github.com/laurigates/claude-plugins/compare/session-plugin-v1.0.0...session-plugin-v1.1.0) (2026-06-10)


### Features

* **session-plugin:** add session bookends plugin with end-of-session orchestrator ([#1561](https://github.com/laurigates/claude-plugins/issues/1561)) ([03e10f9](https://github.com/laurigates/claude-plugins/commit/03e10f9c081a0cff6dae306b47d9d514da3e3265))
