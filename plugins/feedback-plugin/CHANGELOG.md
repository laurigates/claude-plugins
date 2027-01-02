# Changelog

## [1.24.2](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.24.1...feedback-plugin-v1.24.2) (2027-01-02)


### Documentation

* **feedback-plugin:** shorten feedback-session ([777518d](https://github.com/laurigates/claude-plugins/commit/777518dd988f3aa2d54ef73bae56afbb60e251df)), refs [#3992](https://github.com/laurigates/claude-plugins/issues/3992)

## [1.24.1](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.24.0...feedback-plugin-v1.24.1) (2027-01-01)


### Bug Fixes

* **hooks-plugin:** say which runner needs --reporter-outfile ([e246fcf](https://github.com/laurigates/claude-plugins/commit/e246fcfbe25bf9256a5b1852069ca0889016d0a5)), refs [#4299](https://github.com/laurigates/claude-plugins/issues/4299)

## [1.24.0](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.23.0...feedback-plugin-v1.24.0) (2026-12-31)


### Features

* **feedback-plugin:** append the version marker to block messages ([0d2206a](https://github.com/laurigates/claude-plugins/commit/0d2206adfa54f9c909ba5f9e666fe43cd274ac8e)), refs [#3532](https://github.com/laurigates/claude-plugins/issues/3532)


### Bug Fixes

* **feedback-plugin:** classify unstamped commit-heredoc reminder in friction parser ([#4263](https://github.com/laurigates/claude-plugins/issues/4263)) ([9e76037](https://github.com/laurigates/claude-plugins/commit/9e760376c8e3cef3728361a3166f572362d81a47)), refs [#3532](https://github.com/laurigates/claude-plugins/issues/3532)

## [1.23.0](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.22.0...feedback-plugin-v1.23.0) (2026-12-30)


### Features

* **hooks-plugin:** append the version marker to every blocking hook's message ([#4259](https://github.com/laurigates/claude-plugins/issues/4259)) ([8957ce2](https://github.com/laurigates/claude-plugins/commit/8957ce28eedd007af58bf14557a046213055c819))

## [1.22.0](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.21.0...feedback-plugin-v1.22.0) (2026-12-26)


### Features

* **hooks-plugin:** add hook_block version-marker helper and guard ([#4206](https://github.com/laurigates/claude-plugins/issues/4206)) ([bbc41b8](https://github.com/laurigates/claude-plugins/commit/bbc41b8fa4e66bbe90fe3e5b0676e7e0a8b681af))

## [1.21.0](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.20.4...feedback-plugin-v1.21.0) (2026-12-24)


### Features

* **feedback-plugin:** scan feedback drafts for private detail before filing ([07482b7](https://github.com/laurigates/claude-plugins/commit/07482b72a0cca21d4ddb28fbf7ab684bcc4fcc79)), refs [#3681](https://github.com/laurigates/claude-plugins/issues/3681)


### Bug Fixes

* **feedback-plugin:** close the gaps a review found in the leak scan ([eacc566](https://github.com/laurigates/claude-plugins/commit/eacc566fd21ec39f26e6eb189c33159c29427876)), refs [#3681](https://github.com/laurigates/claude-plugins/issues/3681)
* **session-plugin:** flag an email address followed by a colon in issue drafts ([03c95bd](https://github.com/laurigates/claude-plugins/commit/03c95bd1218e5afd42b961d9639b6b1eabc1d7b8)), refs [#3681](https://github.com/laurigates/claude-plugins/issues/3681)
* **session-plugin:** keep example addresses exempt before a colon ([aa354df](https://github.com/laurigates/claude-plugins/commit/aa354df14b09134540ef0ee1632bd216aa431e91)), refs [#3681](https://github.com/laurigates/claude-plugins/issues/3681)

## [1.20.4](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.20.3...feedback-plugin-v1.20.4) (2026-12-23)


### Bug Fixes

* **hooks-plugin:** stop blocking chained git add and commit ([c97b817](https://github.com/laurigates/claude-plugins/commit/c97b817ea73469c8531297550cfaa93a69b43f6c)), closes [#4072](https://github.com/laurigates/claude-plugins/issues/4072)

## [1.20.3](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.20.2...feedback-plugin-v1.20.3) (2026-12-23)


### Bug Fixes

* **feedback-plugin:** correct the plugin content against current docs ([978e560](https://github.com/laurigates/claude-plugins/commit/978e560a9cbdf1ba6278818c1385a5b642ec2466))

## [1.20.2](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.20.1...feedback-plugin-v1.20.2) (2026-12-22)


### Bug Fixes

* **hooks-plugin:** skip the SubagentStop completeness check when stop_hook_active is set ([#4139](https://github.com/laurigates/claude-plugins/issues/4139)) ([4ee4854](https://github.com/laurigates/claude-plugins/commit/4ee48547ef5519501d53491217934121faed1af4))

## [1.20.1](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.20.0...feedback-plugin-v1.20.1) (2026-12-21)


### Bug Fixes

* **feedback-plugin:** key the test-grep-chain and external-PR refusal messages in the friction parser ([#4138](https://github.com/laurigates/claude-plugins/issues/4138)) ([6d1be92](https://github.com/laurigates/claude-plugins/commit/6d1be92ec693f6180d504109d3fcb7c122f6b0fb)), closes [#3532](https://github.com/laurigates/claude-plugins/issues/3532)

## [1.20.0](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.19.4...feedback-plugin-v1.20.0) (2026-12-08)


### Features

* **scripts:** gate skill grants on --check and runner wildcards, bundle generate-image script ([#4009](https://github.com/laurigates/claude-plugins/issues/4009)) ([fd85a19](https://github.com/laurigates/claude-plugins/commit/fd85a192d387d6a1434bd4fe442d27af25d1a5c3))

## [1.19.4](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.19.3...feedback-plugin-v1.19.4) (2026-12-05)


### Bug Fixes

* issue convergence round 2 (changelog reviews, verifier rollups, blueprint, configure, grants) ([#3983](https://github.com/laurigates/claude-plugins/issues/3983)) ([b4eb15b](https://github.com/laurigates/claude-plugins/commit/b4eb15b425ce1b60fdef1a1c941eef38789b06e5))

## [1.19.3](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.19.2...feedback-plugin-v1.19.3) (2026-12-03)


### Bug Fixes

* **feedback-plugin:** key unstamped hook blocks by their message text ([3abfcd6](https://github.com/laurigates/claude-plugins/commit/3abfcd621804b03057da11fd3320c9adbaac6619)), closes [#3532](https://github.com/laurigates/claude-plugins/issues/3532)

## [1.19.2](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.19.1...feedback-plugin-v1.19.2) (2026-12-02)


### Bug Fixes

* **feedback-plugin:** key unauthorized-access denials and merge-method blocks ([#3925](https://github.com/laurigates/claude-plugins/issues/3925)) ([d3c900b](https://github.com/laurigates/claude-plugins/commit/d3c900be0501636a04a8700a6420ed9796c4395e))

## [1.19.1](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.19.0...feedback-plugin-v1.19.1) (2026-11-29)


### Bug Fixes

* **git-plugin:** keep closing keywords out of commit messages ([#3913](https://github.com/laurigates/claude-plugins/issues/3913)) ([c88d9bc](https://github.com/laurigates/claude-plugins/commit/c88d9bcf049004912dd4619fa978fcf4d80c2b6a))

## [1.19.0](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.18.0...feedback-plugin-v1.19.0) (2026-11-29)


### Features

* **git-plugin:** issue-labels task/bare-type routing, apply-audit and backfill ([#3892](https://github.com/laurigates/claude-plugins/issues/3892)) ([49ab200](https://github.com/laurigates/claude-plugins/commit/49ab200cbc60cfb25b98fd4e6e79eb74592df0d8))

## [1.18.0](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.17.1...feedback-plugin-v1.18.0) (2026-11-28)


### Features

* **feedback-plugin:** key auto-mode classifier denials by reason ([67a9605](https://github.com/laurigates/claude-plugins/commit/67a96058fbfa8581ac1d206016a91fd28c4f19dd)), closes [#3365](https://github.com/laurigates/claude-plugins/issues/3365)

## [1.17.1](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.17.0...feedback-plugin-v1.17.1) (2026-11-25)


### Bug Fixes

* **feedback-plugin:** key the harness Edit/Write worktree guard in friction_parse ([#3815](https://github.com/laurigates/claude-plugins/issues/3815)) ([d848b8f](https://github.com/laurigates/claude-plugins/commit/d848b8fe53472f7ac7cfecd5281f64d76809d4d8)), closes [#2371](https://github.com/laurigates/claude-plugins/issues/2371) [#3532](https://github.com/laurigates/claude-plugins/issues/3532)

## [1.17.0](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.16.4...feedback-plugin-v1.17.0) (2026-11-25)


### Features

* **feedback-plugin:** confirm the target repo when origin shares no history ([2871389](https://github.com/laurigates/claude-plugins/commit/2871389e697ddfc0a7bf9db81e6b1492195b42ba)), closes [#3450](https://github.com/laurigates/claude-plugins/issues/3450)

## [1.16.4](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.16.3...feedback-plugin-v1.16.4) (2026-11-23)


### Bug Fixes

* **feedback-plugin:** drop unused feedback-session grants and grant grep -q ([#3753](https://github.com/laurigates/claude-plugins/issues/3753)) ([0ad33ff](https://github.com/laurigates/claude-plugins/commit/0ad33ff2c706a16d33b09b71d0b3e5a1cb330f6a)), closes [#3733](https://github.com/laurigates/claude-plugins/issues/3733)

## [1.16.3](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.16.2...feedback-plugin-v1.16.3) (2026-11-20)


### Bug Fixes

* **feedback-plugin:** file feedback-session bodies with --body-file and grant gh repo view ([#3734](https://github.com/laurigates/claude-plugins/issues/3734)) ([28d90e8](https://github.com/laurigates/claude-plugins/commit/28d90e88167ecbad42b30358ccd75db0a2f33ad6)), closes [#3434](https://github.com/laurigates/claude-plugins/issues/3434)

## [1.16.2](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.16.1...feedback-plugin-v1.16.2) (2026-11-10)


### Documentation

* **skills:** cite /health:check scopes instead of hidden health skills ([26c7807](https://github.com/laurigates/claude-plugins/commit/26c7807e4f01df6794aa3bcd3bb58bb77d47c6b0))

## [1.16.1](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.16.0...feedback-plugin-v1.16.1) (2026-11-09)


### Bug Fixes

* **feedback-plugin:** classify hook blocks under the [command hook N] wrapper ([2bc09d4](https://github.com/laurigates/claude-plugins/commit/2bc09d4ae080ed505fae6138a178b5447c064697))

## [1.16.0](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.15.1...feedback-plugin-v1.16.0) (2026-11-07)


### Features

* **feedback-plugin:** add a build-share row to the weekly friction report ([#3510](https://github.com/laurigates/claude-plugins/issues/3510)) ([ee0a1d2](https://github.com/laurigates/claude-plugins/commit/ee0a1d2147f83bc0bd5bcbe6dfec039122bb05a1))

## [1.15.1](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.15.0...feedback-plugin-v1.15.1) (2026-11-07)


### Bug Fixes

* **feedback-plugin:** create feedback labels at issue-creation time, not in Step 1 ([#3481](https://github.com/laurigates/claude-plugins/issues/3481)) ([fd3fcec](https://github.com/laurigates/claude-plugins/commit/fd3fcec3096a40e0190de06a2b170028602b29a1)), closes [#2360](https://github.com/laurigates/claude-plugins/issues/2360)

## [1.15.0](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.14.1...feedback-plugin-v1.15.0) (2026-11-07)


### Features

* **ci:** state who processes every machine-filed issue and when it closes ([#3475](https://github.com/laurigates/claude-plugins/issues/3475)) ([3281513](https://github.com/laurigates/claude-plugins/commit/32815133df85f830525e57b0a69a78ef06b5e7d9))

## [1.14.1](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.14.0...feedback-plugin-v1.14.1) (2026-11-03)


### Bug Fixes

* **feedback-plugin:** classify bash-safety.sh blocks under their detector keys ([f13c3fa](https://github.com/laurigates/claude-plugins/commit/f13c3fa7de006c8a27afa9f177e957137f57727f)), closes [#2788](https://github.com/laurigates/claude-plugins/issues/2788)

## [1.14.0](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.13.3...feedback-plugin-v1.14.0) (2026-11-02)


### Features

* **hooks-plugin:** tell subagents waiting on a background job to collect its result ([#3369](https://github.com/laurigates/claude-plugins/issues/3369)) ([3585053](https://github.com/laurigates/claude-plugins/commit/35850534b0a45d798a38ad3f18d435c8a58919cb))
* **session-plugin:** run reversible session-end passes first, ask once at the end ([#3371](https://github.com/laurigates/claude-plugins/issues/3371)) ([3a98ae2](https://github.com/laurigates/claude-plugins/commit/3a98ae280c63caf23e7464653e20f0a249d4e632))


### Bug Fixes

* **feedback-plugin:** key awk multibyte crashes and unresolved sed operands in friction_parse ([#3366](https://github.com/laurigates/claude-plugins/issues/3366)) ([7e5c629](https://github.com/laurigates/claude-plugins/commit/7e5c629962ee12263bdcbbb6de5e2f21b780f22d))
* **feedback-plugin:** read positive-feedback issues as stability markers in friction-learner ([#3358](https://github.com/laurigates/claude-plugins/issues/3358)) ([dcbe36c](https://github.com/laurigates/claude-plugins/commit/dcbe36c547ae59c16adfbb0ca45317dd997f648e)), closes [#3346](https://github.com/laurigates/claude-plugins/issues/3346)

## [1.13.3](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.13.2...feedback-plugin-v1.13.3) (2026-10-27)


### Bug Fixes

* **feedback-plugin:** give external-PR merge guard blocks their own friction signature ([#3195](https://github.com/laurigates/claude-plugins/issues/3195)) ([9825e07](https://github.com/laurigates/claude-plugins/commit/9825e075c7675a8b383e832b9810bfac141f0e3d))

## [1.13.2](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.13.1...feedback-plugin-v1.13.2) (2026-10-24)


### Bug Fixes

* **hooks-plugin:** rebalance bash-antipatterns write blocks on measured friction ([#3175](https://github.com/laurigates/claude-plugins/issues/3175)) ([97e8ba8](https://github.com/laurigates/claude-plugins/commit/97e8ba82cc31b1f91e72b1dae10f7f1ede8c69b4))

## [1.13.1](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.13.0...feedback-plugin-v1.13.1) (2026-10-22)


### Bug Fixes

* **agents:** deliver the report before maxTurns cuts an agent off ([#3158](https://github.com/laurigates/claude-plugins/issues/3158)) ([8dfa0a7](https://github.com/laurigates/claude-plugins/commit/8dfa0a7528bc08825bd4367984e884259cac49d6)), closes [#3152](https://github.com/laurigates/claude-plugins/issues/3152)

## [1.13.0](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.12.9...feedback-plugin-v1.13.0) (2026-10-10)


### Features

* **hooks-plugin:** add an external-event restatement branch to no-calendar-estimates ([#2967](https://github.com/laurigates/claude-plugins/issues/2967)) ([8dd344d](https://github.com/laurigates/claude-plugins/commit/8dd344d1e049ab667948427a410860f2db8add25))

## [1.12.9](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.12.8...feedback-plugin-v1.12.9) (2026-10-10)


### Bug Fixes

* **agents-plugin:** drop the inert context: fork key, use tools: in agent examples, and make the pi model pin explicit ([#2969](https://github.com/laurigates/claude-plugins/issues/2969)) ([4b120a7](https://github.com/laurigates/claude-plugins/commit/4b120a76e3eb9d8d5859b8fcf44aec9a25f9d710))

## [1.12.8](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.12.7...feedback-plugin-v1.12.8) (2026-10-10)


### Bug Fixes

* **hooks-plugin:** treat mktemp -d dirs and a git-ignored project tmp/ as scratch for write blocks ([#2984](https://github.com/laurigates/claude-plugins/issues/2984)) ([9dd1182](https://github.com/laurigates/claude-plugins/commit/9dd11820b3f7371c9ce19f764aad7469f2a7c905))

## [1.12.7](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.12.6...feedback-plugin-v1.12.7) (2026-10-10)


### Bug Fixes

* **scripts:** sweep printf|echo "$var" | grep -q from every pipefail suite and widen lint Check 6 ([#2996](https://github.com/laurigates/claude-plugins/issues/2996)) ([32f124d](https://github.com/laurigates/claude-plugins/commit/32f124d41f428967305ef6beb564fd8ebc1f3279))

## [1.12.6](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.12.5...feedback-plugin-v1.12.6) (2026-10-07)


### Bug Fixes

* **skills:** point at anchors, not directions — ratchet + reference-file guard ([#2941](https://github.com/laurigates/claude-plugins/issues/2941)) ([47b65fa](https://github.com/laurigates/claude-plugins/commit/47b65faf0fd141ca5dff9cf435717196e385b115))

## [1.12.5](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.12.4...feedback-plugin-v1.12.5) (2026-10-07)


### Code Refactoring

* **skills:** move reference material out of oversized SKILL.md bodies ([#2924](https://github.com/laurigates/claude-plugins/issues/2924)) ([0dc3595](https://github.com/laurigates/claude-plugins/commit/0dc3595ca678565d8944a02d380d6da78caed9ff))

## [1.12.4](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.12.3...feedback-plugin-v1.12.4) (2026-09-28)


### Bug Fixes

* **plugins:** quote CLAUDE_PLUGIN_ROOT in hook commands; apply 2.1.279-2.1.283 changelog review ([#2854](https://github.com/laurigates/claude-plugins/issues/2854)) ([3e15bf9](https://github.com/laurigates/claude-plugins/commit/3e15bf961986c0f475785fbac9b777d4f6ec4995))

## [1.12.3](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.12.2...feedback-plugin-v1.12.3) (2026-09-24)


### Bug Fixes

* **feedback-plugin:** parse Stop-hook feedback into stop:&lt;hook&gt; friction events ([#2755](https://github.com/laurigates/claude-plugins/issues/2755)) ([a3a7695](https://github.com/laurigates/claude-plugins/commit/a3a7695f2f52a4762242255f0842faa12fecbe7c))

## [1.12.2](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.12.1...feedback-plugin-v1.12.2) (2026-09-16)


### Bug Fixes

* **hooks-plugin:** allow echo/printf writes to /tmp scratch files ([#2660](https://github.com/laurigates/claude-plugins/issues/2660)) ([75b2b51](https://github.com/laurigates/claude-plugins/commit/75b2b51b607eddd6f99dd323b9d3d77e519251a5))

## [1.12.1](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.12.0...feedback-plugin-v1.12.1) (2026-09-10)


### Bug Fixes

* **feedback-plugin:** deny bare force pushes instead of prompting on every push ([#2622](https://github.com/laurigates/claude-plugins/issues/2622)) ([197a135](https://github.com/laurigates/claude-plugins/commit/197a135d31d391c4fd0e744e993d106db93b478e))

## [1.12.0](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.11.1...feedback-plugin-v1.12.0) (2026-08-31)


### Features

* **feedback-plugin:** log skill invocations for the slow loop to target ([bfd17da](https://github.com/laurigates/claude-plugins/commit/bfd17da5a9625405e67df7150299830992a283a2))


### Bug Fixes

* **feedback-plugin:** dissolve the hook:...:other catch-all into eight detector signatures ([#2516](https://github.com/laurigates/claude-plugins/issues/2516)) ([c60f99b](https://github.com/laurigates/claude-plugins/commit/c60f99bb9522228cd4d3e14f0a6323ab3059bafb)), closes [#2420](https://github.com/laurigates/claude-plugins/issues/2420)
* **feedback-plugin:** raise friction parser evidence budget past the hook-message tail ([#2345](https://github.com/laurigates/claude-plugins/issues/2345)) ([3bebebc](https://github.com/laurigates/claude-plugins/commit/3bebebcc878b8da61293d30621a012c8931c6554))
* **feedback-plugin:** split the worktree-isolation refusal out of error:bash ([#2421](https://github.com/laurigates/claude-plugins/issues/2421)) ([733d365](https://github.com/laurigates/claude-plugins/commit/733d36588dc080584997296fb164a2580223a03f)), closes [#2344](https://github.com/laurigates/claude-plugins/issues/2344)
* **feedback-plugin:** stop friction parser over-matching not-found and exit-2 ([#2288](https://github.com/laurigates/claude-plugins/issues/2288)) ([9b64821](https://github.com/laurigates/claude-plugins/commit/9b64821efc58db1d7f927eca189f272f78022c28))


### Code Refactoring

* **feedback-plugin:** drop inert memory: user from friction-learner ([#2125](https://github.com/laurigates/claude-plugins/issues/2125)) ([4339a9e](https://github.com/laurigates/claude-plugins/commit/4339a9e7374f68baa8413e1cb392665a6eea902a))


### Documentation

* archive completed/superseded planning docs under docs/archive/ ([#1940](https://github.com/laurigates/claude-plugins/issues/1940)) ([fe24f13](https://github.com/laurigates/claude-plugins/commit/fe24f1342e5f9370ed75729a86707bc5b66b7052)), closes [#1850](https://github.com/laurigates/claude-plugins/issues/1850) [#1460](https://github.com/laurigates/claude-plugins/issues/1460)

## [1.11.1](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.11.0...feedback-plugin-v1.11.1) (2026-08-30)


### Bug Fixes

* **feedback-plugin:** dissolve the hook:...:other catch-all into eight detector signatures ([#2516](https://github.com/laurigates/claude-plugins/issues/2516)) ([c60f99b](https://github.com/laurigates/claude-plugins/commit/c60f99bb9522228cd4d3e14f0a6323ab3059bafb)), closes [#2420](https://github.com/laurigates/claude-plugins/issues/2420)

## [1.11.0](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.10.5...feedback-plugin-v1.11.0) (2026-08-21)


### Features

* **feedback-plugin:** log skill invocations for the slow loop to target ([bfd17da](https://github.com/laurigates/claude-plugins/commit/bfd17da5a9625405e67df7150299830992a283a2))

## [1.10.5](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.10.4...feedback-plugin-v1.10.5) (2026-08-18)


### Bug Fixes

* **feedback-plugin:** split the worktree-isolation refusal out of error:bash ([#2421](https://github.com/laurigates/claude-plugins/issues/2421)) ([733d365](https://github.com/laurigates/claude-plugins/commit/733d36588dc080584997296fb164a2580223a03f)), closes [#2344](https://github.com/laurigates/claude-plugins/issues/2344)

## [1.10.4](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.10.3...feedback-plugin-v1.10.4) (2026-08-10)


### Bug Fixes

* **feedback-plugin:** raise friction parser evidence budget past the hook-message tail ([#2345](https://github.com/laurigates/claude-plugins/issues/2345)) ([3bebebc](https://github.com/laurigates/claude-plugins/commit/3bebebcc878b8da61293d30621a012c8931c6554))

## [1.10.3](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.10.2...feedback-plugin-v1.10.3) (2026-08-07)


### Bug Fixes

* **feedback-plugin:** stop friction parser over-matching not-found and exit-2 ([#2288](https://github.com/laurigates/claude-plugins/issues/2288)) ([9b64821](https://github.com/laurigates/claude-plugins/commit/9b64821efc58db1d7f927eca189f272f78022c28))

## [1.10.2](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.10.1...feedback-plugin-v1.10.2) (2026-07-21)


### Code Refactoring

* **feedback-plugin:** drop inert memory: user from friction-learner ([#2125](https://github.com/laurigates/claude-plugins/issues/2125)) ([4339a9e](https://github.com/laurigates/claude-plugins/commit/4339a9e7374f68baa8413e1cb392665a6eea902a))

## [1.10.1](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.10.0...feedback-plugin-v1.10.1) (2026-07-04)


### Documentation

* archive completed/superseded planning docs under docs/archive/ ([#1940](https://github.com/laurigates/claude-plugins/issues/1940)) ([fe24f13](https://github.com/laurigates/claude-plugins/commit/fe24f1342e5f9370ed75729a86707bc5b66b7052)), closes [#1850](https://github.com/laurigates/claude-plugins/issues/1850) [#1460](https://github.com/laurigates/claude-plugins/issues/1460)

## [1.10.0](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.9.0...feedback-plugin-v1.10.0) (2026-06-28)


### Features

* **feedback-plugin:** support freeform feedback prose as first-class input ([#1860](https://github.com/laurigates/claude-plugins/issues/1860)) ([9bd3805](https://github.com/laurigates/claude-plugins/commit/9bd38051f69bc4a0a3244cfedcae799e9e1d9dd2))

## [1.9.0](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.8.0...feedback-plugin-v1.9.0) (2026-06-28)


### Features

* **feedback-plugin:** wire friction-learner to fast-loop session-feedback signal ([#1852](https://github.com/laurigates/claude-plugins/issues/1852)) ([019907a](https://github.com/laurigates/claude-plugins/commit/019907a005bc13ded06c2fc880e04f06fb48360c))


### Bug Fixes

* **feedback-plugin:** make feedback-session agent-invocable for session-end ([#1859](https://github.com/laurigates/claude-plugins/issues/1859)) ([d6b78a1](https://github.com/laurigates/claude-plugins/commit/d6b78a1d8d9e4adac2ac754a81af3dc1fba50c8f))

## [1.8.0](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.7.0...feedback-plugin-v1.8.0) (2026-06-12)


### Features

* **evaluate-plugin:** adopt RHO verify and best-of-N patterns ([#1593](https://github.com/laurigates/claude-plugins/issues/1593)) ([777755c](https://github.com/laurigates/claude-plugins/commit/777755c64326ab5f55422a0cb5ec5ef69bd11a13))

## [1.7.0](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.6.8...feedback-plugin-v1.7.0) (2026-06-10)


### Features

* **session-plugin:** add session bookends plugin with end-of-session orchestrator ([#1561](https://github.com/laurigates/claude-plugins/issues/1561)) ([03e10f9](https://github.com/laurigates/claude-plugins/commit/03e10f9c081a0cff6dae306b47d9d514da3e3265))

## [1.6.8](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.6.7...feedback-plugin-v1.6.8) (2026-06-04)


### Bug Fixes

* resolve actionable open issues ([#1424](https://github.com/laurigates/claude-plugins/issues/1424), [#1425](https://github.com/laurigates/claude-plugins/issues/1425), [#1463](https://github.com/laurigates/claude-plugins/issues/1463)) ([#1500](https://github.com/laurigates/claude-plugins/issues/1500)) ([81afcee](https://github.com/laurigates/claude-plugins/commit/81afceeb292fed2feac4a0580f92501564c95866))

## [1.6.7](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.6.6...feedback-plugin-v1.6.7) (2026-05-25)


### Bug Fixes

* **feedback-plugin:** classify new BLOCKED-format hook events into specific signatures ([#1412](https://github.com/laurigates/claude-plugins/issues/1412)) ([48cc787](https://github.com/laurigates/claude-plugins/commit/48cc787f73ddf5b938f060e25978830c2783fe1f))

## [1.6.6](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.6.5...feedback-plugin-v1.6.6) (2026-05-22)


### Documentation

* **project-plugin:** document plan-mode flow in project-distill Step 4 ([#1364](https://github.com/laurigates/claude-plugins/issues/1364)) ([d345dfa](https://github.com/laurigates/claude-plugins/commit/d345dfaef5fe56617ebde5195fc4807fc704d8b2))

## [1.6.5](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.6.4...feedback-plugin-v1.6.5) (2026-05-14)


### Documentation

* **feedback-plugin:** codify dominance heuristic in feedback-session ([#1320](https://github.com/laurigates/claude-plugins/issues/1320)) ([f9fb8aa](https://github.com/laurigates/claude-plugins/commit/f9fb8aadcdbd1aecce3584521285cf1c4bdeaafd))

## [1.6.4](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.6.3...feedback-plugin-v1.6.4) (2026-05-14)


### Code Refactoring

* **feedback-plugin:** tighten skill descriptions for listing budget ([7e9f9a1](https://github.com/laurigates/claude-plugins/commit/7e9f9a16e6d5a20bbffa69e17bb8fc488b2ebc8d))

## [1.6.3](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.6.2...feedback-plugin-v1.6.3) (2026-05-09)


### Bug Fixes

* **feedback-plugin:** tolerate non-git cwd in feedback-session Context ([#1287](https://github.com/laurigates/claude-plugins/issues/1287)) ([a0a5b30](https://github.com/laurigates/claude-plugins/commit/a0a5b3052d446ed75b7c934d8db95f03fa7a4749))

## [1.6.2](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.6.1...feedback-plugin-v1.6.2) (2026-05-09)


### Documentation

* trim oversized SKILL.md descriptions across 41 plugins ([#1265](https://github.com/laurigates/claude-plugins/issues/1265)) ([e13d9f4](https://github.com/laurigates/claude-plugins/commit/e13d9f46a010559082c6d5eb61b0cb891843bf97))

## [1.6.1](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.6.0...feedback-plugin-v1.6.1) (2026-05-07)


### Bug Fixes

* **agents:** bake tool-selection rules into agent definitions ([#1262](https://github.com/laurigates/claude-plugins/issues/1262)) ([a9b128a](https://github.com/laurigates/claude-plugins/commit/a9b128af9238f2c20cc3c4efb92ec86c06a39752))

## [1.6.0](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.5.0...feedback-plugin-v1.6.0) (2026-05-04)


### Features

* **rules:** re-enable model: parameter for skills at the extremes ([#1232](https://github.com/laurigates/claude-plugins/issues/1232)) ([5abba3a](https://github.com/laurigates/claude-plugins/commit/5abba3aa13a9b7574e6a7aadd1a9dd7ca4dea812))

## [1.5.0](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.4.0...feedback-plugin-v1.5.0) (2026-04-28)


### Features

* **project-plugin:** document auto-mode policy for distill/feedback Step 4 ([#1196](https://github.com/laurigates/claude-plugins/issues/1196)) ([ef60a52](https://github.com/laurigates/claude-plugins/commit/ef60a524ef381121391808e6eedbbd0a21586563))


### Bug Fixes

* **feedback-plugin:** require human classification before plan-mode rule lands ([#1200](https://github.com/laurigates/claude-plugins/issues/1200)) ([454c947](https://github.com/laurigates/claude-plugins/commit/454c9471f6bcfc5a468ffd3eb3da017730e2b83e))

## [1.4.0](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.3.3...feedback-plugin-v1.4.0) (2026-04-25)


### Features

* **feedback-plugin:** auto-suggest plugin source repo when cwd has no remote ([#1145](https://github.com/laurigates/claude-plugins/issues/1145)) ([6c811c2](https://github.com/laurigates/claude-plugins/commit/6c811c2e4cc875ffb17620cc59ee6a639ff92f85))

## [1.3.3](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.3.2...feedback-plugin-v1.3.3) (2026-04-24)


### Bug Fixes

* **feedback-plugin,git-plugin,github-actions-plugin:** remove gh list from context ([#1123](https://github.com/laurigates/claude-plugins/issues/1123)) ([8ad0b71](https://github.com/laurigates/claude-plugins/commit/8ad0b7140028a749dd61027f80eb0c75bb6f8bfb))

## [1.3.2](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.3.1...feedback-plugin-v1.3.2) (2026-04-18)


### Bug Fixes

* **feedback-plugin:** resolve the four open friction-learner issues ([#1084](https://github.com/laurigates/claude-plugins/issues/1084)) ([7286bc0](https://github.com/laurigates/claude-plugins/commit/7286bc0740405597ea1b3ec45cd1ba12f10a9c91))

## [1.3.1](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.3.0...feedback-plugin-v1.3.1) (2026-04-17)


### Bug Fixes

* **feedback-plugin:** handle IaC-managed labels and add --target-repo parameter ([#1054](https://github.com/laurigates/claude-plugins/issues/1054)) ([20bdd14](https://github.com/laurigates/claude-plugins/commit/20bdd14c034a05c4c9f13bedaab5f076965bca6f))

## [1.3.0](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.2.1...feedback-plugin-v1.3.0) (2026-04-17)


### Features

* **feedback-plugin:** add friction-learner agent for weekly session analysis ([#1051](https://github.com/laurigates/claude-plugins/issues/1051)) ([b6301a4](https://github.com/laurigates/claude-plugins/commit/b6301a4d5766d07ba5b25c1f059d7de816a47227))

## [1.2.1](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.2.0...feedback-plugin-v1.2.1) (2026-04-08)


### Bug Fixes

* **blueprint-plugin:** remove model field from skills and fix invocation syntax ([#1007](https://github.com/laurigates/claude-plugins/issues/1007)) ([42e1e5b](https://github.com/laurigates/claude-plugins/commit/42e1e5b6c73d43e5de4b27cdee16e316de44d4c0))

## [1.2.0](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.1.2...feedback-plugin-v1.2.0) (2026-02-27)


### Features

* add metadata fields to skill definitions across all plugins ([#828](https://github.com/laurigates/claude-plugins/issues/828)) ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))
* add skill invocation control via user-invocable and disable-model-invocation frontmatter ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))

## [1.1.2](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.1.1...feedback-plugin-v1.1.2) (2026-02-25)


### Bug Fixes

* replace git remote get-url with git remote -v for verbose output ([#804](https://github.com/laurigates/claude-plugins/issues/804)) ([e39407a](https://github.com/laurigates/claude-plugins/commit/e39407a366d2d0ba431df0f456074b847073eea8))
* **skills:** replace git remote get-url origin with git remote -v in context commands ([e39407a](https://github.com/laurigates/claude-plugins/commit/e39407a366d2d0ba431df0f456074b847073eea8))

## [1.1.1](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.1.0...feedback-plugin-v1.1.1) (2026-02-23)


### Bug Fixes

* remove 2&gt;/dev/null from context commands across all plugins ([#792](https://github.com/laurigates/claude-plugins/issues/792)) ([c72e67e](https://github.com/laurigates/claude-plugins/commit/c72e67ee37e809449f0e6282c48fac01363a59fd))

## [1.1.0](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.0.0...feedback-plugin-v1.1.0) (2026-02-18)


### Features

* **feedback-plugin:** add session feedback analysis skill ([#708](https://github.com/laurigates/claude-plugins/issues/708)) ([a25689d](https://github.com/laurigates/claude-plugins/commit/a25689d8e658d4a508f79fad7f1f89f38266141d))

## [1.1.0](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.0.0...feedback-plugin-v1.1.0) (2026-02-18)


### Features

* **feedback-plugin:** add session feedback analysis skill ([#708](https://github.com/laurigates/claude-plugins/issues/708)) ([a25689d](https://github.com/laurigates/claude-plugins/commit/a25689d8e658d4a508f79fad7f1f89f38266141d))

## [1.1.0](https://github.com/laurigates/claude-plugins/compare/feedback-plugin-v1.0.0...feedback-plugin-v1.1.0) (2026-02-18)


### Features

* **feedback-plugin:** add session feedback analysis skill ([#708](https://github.com/laurigates/claude-plugins/issues/708)) ([a25689d](https://github.com/laurigates/claude-plugins/commit/a25689d8e658d4a508f79fad7f1f89f38266141d))
