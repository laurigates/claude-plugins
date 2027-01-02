# Changelog

## [4.1.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v4.1.1...git-plugin-v4.1.2) (2027-01-02)


### Documentation

* **git-plugin:** shorten upstream-pr-contribution ([0240867](https://github.com/laurigates/claude-plugins/commit/024086723561d5d9a711df69115c90cf1ad5c321)), refs [#3992](https://github.com/laurigates/claude-plugins/issues/3992)

## [4.1.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v4.1.0...git-plugin-v4.1.1) (2027-01-01)


### Bug Fixes

* **git-plugin:** describe the squash body setting as it is now ([432d7f9](https://github.com/laurigates/claude-plugins/commit/432d7f9258b7be10582cdeec1a585d59efb482ba)), refs [#2853](https://github.com/laurigates/claude-plugins/issues/2853)

## [4.1.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v4.0.1...git-plugin-v4.1.0) (2026-12-31)


### Features

* **git-plugin:** append the version marker to block messages ([33d9300](https://github.com/laurigates/claude-plugins/commit/33d93001052b2826bf6fdf9a4de4ae07b7f19dee)), refs [#3532](https://github.com/laurigates/claude-plugins/issues/3532)

## [4.0.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v4.0.0...git-plugin-v4.0.1) (2026-12-31)


### Bug Fixes

* **git-plugin:** give pr-fix's repairer every reason of a fix-needed verdict ([fba3b3b](https://github.com/laurigates/claude-plugins/commit/fba3b3b60420dba1968c9401483522d63baeb3ae)), refs [#4243](https://github.com/laurigates/claude-plugins/issues/4243)
* **workflow-orchestration-plugin:** do not land a commit the verifier did not check ([2b5316a](https://github.com/laurigates/claude-plugins/commit/2b5316aa848cbdadceff8a5f794849139a4669da)), refs [#4243](https://github.com/laurigates/claude-plugins/issues/4243)

## [4.0.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v3.9.2...git-plugin-v4.0.0) (2026-12-31)


### ⚠ BREAKING CHANGES

* **git-plugin:** git-plugin:github-issue-search is gone. Use gh search issues.

### Features

* **git-plugin:** remove the github-issue-search skill ([450d9b1](https://github.com/laurigates/claude-plugins/commit/450d9b13df20aa421def09859d431e38827532c8))


### Documentation

* name alternatives without showing commands the skills cannot run ([076543e](https://github.com/laurigates/claude-plugins/commit/076543e518eb199af347358a2ca368cb41ef1717))

## [3.9.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v3.9.1...git-plugin-v3.9.2) (2026-12-30)


### Bug Fixes

* **git-plugin:** hold needs:* labelled PRs in git-pr-sweep ([#4262](https://github.com/laurigates/claude-plugins/issues/4262)) ([3c54295](https://github.com/laurigates/claude-plugins/commit/3c54295b0067d1df62f005fa50cf387025c7f5a3))
* **git-plugin:** make the untracked-files check independent of user config ([a7adee7](https://github.com/laurigates/claude-plugins/commit/a7adee720ab85b624a6cfa3c0b4f23712717bb60)), refs [#2144](https://github.com/laurigates/claude-plugins/issues/2144)


### Performance

* **git-plugin:** load half as much text with git-cli-agentic ([b7b50b6](https://github.com/laurigates/claude-plugins/commit/b7b50b6af60fdee93c28b0b48d0bc4888efe317b)), refs [#2144](https://github.com/laurigates/claude-plugins/issues/2144)


### Code Refactoring

* **git-plugin:** cut git-cli-agentic to what is easy to get wrong ([61f3f42](https://github.com/laurigates/claude-plugins/commit/61f3f42e8fede0ecb19ed73336a28384ccf31e4c)), refs [#2144](https://github.com/laurigates/claude-plugins/issues/2144)

## [3.9.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v3.9.0...git-plugin-v3.9.1) (2026-12-27)


### Bug Fixes

* **evaluate-plugin:** make the script cases ask for a file on disk ([c63b63b](https://github.com/laurigates/claude-plugins/commit/c63b63b94e135a313cfae522d4681035a593d6c0)), refs [#2144](https://github.com/laurigates/claude-plugins/issues/2144)

## [3.9.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v3.8.0...git-plugin-v3.9.0) (2026-12-26)


### Features

* **git-plugin:** let merge-chain ignore a named advisory check ([2bbbea2](https://github.com/laurigates/claude-plugins/commit/2bbbea2608796441b6c3bc5e9c7141071d5d1577)), refs [#4234](https://github.com/laurigates/claude-plugins/issues/4234)


### Bug Fixes

* **evaluate-plugin:** correct the model comparison and record its result ([#4254](https://github.com/laurigates/claude-plugins/issues/4254)) ([1173771](https://github.com/laurigates/claude-plugins/commit/1173771bd754dad9435d9894644d71c1f737d93b))
* **git-plugin:** report skipped tags and check versionless assets ([99fedce](https://github.com/laurigates/claude-plugins/commit/99fedce2b15752238666510ecbd5f6dfc4edc2d5)), refs [#4237](https://github.com/laurigates/claude-plugins/issues/4237)
* **git-plugin:** see a worktree in use under another path spelling ([5b95332](https://github.com/laurigates/claude-plugins/commit/5b953326a511629c72c90db392cb8aff01125520)), refs [#4237](https://github.com/laurigates/claude-plugins/issues/4237)
* **workflow-orchestration-plugin:** own scratch dirs, cross-repo and open-item repair rounds ([7a79cca](https://github.com/laurigates/claude-plugins/commit/7a79cca8aeed7085db3bd93a50bcb28609214e1e)), refs [#4235](https://github.com/laurigates/claude-plugins/issues/4235) [#4237](https://github.com/laurigates/claude-plugins/issues/4237)

## [3.8.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v3.7.0...git-plugin-v3.8.0) (2026-12-26)


### Features

* **evaluate-plugin:** compare Claude models on the golden set under a budget ([#4253](https://github.com/laurigates/claude-plugins/issues/4253)) ([18f4b59](https://github.com/laurigates/claude-plugins/commit/18f4b5900e6fa93c553291ed9ac213ba58126b26)), refs [#3116](https://github.com/laurigates/claude-plugins/issues/3116) [#2917](https://github.com/laurigates/claude-plugins/issues/2917) [#3336](https://github.com/laurigates/claude-plugins/issues/3336)

## [3.7.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v3.6.2...git-plugin-v3.7.0) (2026-12-25)


### Features

* **adapters:** support OpenCode 2 and keep user agents on install ([#4215](https://github.com/laurigates/claude-plugins/issues/4215)) ([dbff0e1](https://github.com/laurigates/claude-plugins/commit/dbff0e11c4957e9b8db4a5620c87addf049eba37))

## [3.6.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v3.6.1...git-plugin-v3.6.2) (2026-12-24)


### Bug Fixes

* **skills:** stop 34 skills failing to load, and report exec-capable grants ([#4225](https://github.com/laurigates/claude-plugins/issues/4225)) ([5533a8a](https://github.com/laurigates/claude-plugins/commit/5533a8a703338780a47ee6f5d2ff534d80d83823))

## [3.6.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v3.6.0...git-plugin-v3.6.1) (2026-12-24)


### Bug Fixes

* **blueprint-plugin,code-quality-plugin:** show edit cues as advice and clear the [#3992](https://github.com/laurigates/claude-plugins/issues/3992) follow-ups ([#4221](https://github.com/laurigates/claude-plugins/issues/4221)) ([3d84cb3](https://github.com/laurigates/claude-plugins/commit/3d84cb3815ee085f4310f56cc8e8911c644967a7))

## [3.6.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v3.5.1...git-plugin-v3.6.0) (2026-12-24)


### Features

* **git-plugin:** clean up after merged PRs and report jobs that never ran ([#4193](https://github.com/laurigates/claude-plugins/issues/4193)) ([8b17edd](https://github.com/laurigates/claude-plugins/commit/8b17edda25fb326150076a73c9cd1a2671fb1c86))
* **git-plugin:** cover pull conflicts, PR reviews by a named model and upstream issues ([#4209](https://github.com/laurigates/claude-plugins/issues/4209)) ([ee5d233](https://github.com/laurigates/claude-plugins/commit/ee5d2336e4f6e064ea2bc5eacdf3d3a32f1776a4))
* **git-plugin:** file an issue tree from a manifest ([#4195](https://github.com/laurigates/claude-plugins/issues/4195)) ([5b4aa85](https://github.com/laurigates/claude-plugins/commit/5b4aa858d51f92f785a4a0b419966456a8c5582e))
* **git-plugin:** release-follow takes a merged PR to its public artifact ([#4194](https://github.com/laurigates/claude-plugins/issues/4194)) ([c42baae](https://github.com/laurigates/claude-plugins/commit/c42baae63721166749451ce41022c2726443ed54))

## [3.5.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v3.5.0...git-plugin-v3.5.1) (2026-12-23)


### Bug Fixes

* **git-plugin:** report preflight context names separately from claims ([#4170](https://github.com/laurigates/claude-plugins/issues/4170)) ([eb65a06](https://github.com/laurigates/claude-plugins/commit/eb65a060d41c418f3f5937d22ed1f971694f5f54))

## [3.5.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v3.4.0...git-plugin-v3.5.0) (2026-12-23)


### Features

* **git-plugin:** merge Renovate PRs in merge-chain with --include-bot-deps ([6a58906](https://github.com/laurigates/claude-plugins/commit/6a58906f6711bec5133c59890cc93733f9cee2bc)), closes [#4113](https://github.com/laurigates/claude-plugins/issues/4113)


### Bug Fixes

* **git-plugin:** skip PRs stacked on a dependency PR merge-chain left open ([5a11e30](https://github.com/laurigates/claude-plugins/commit/5a11e30e8c2db80eb3e6397cd939bc4f7c333a9b)), closes [#4113](https://github.com/laurigates/claude-plugins/issues/4113) [#4072](https://github.com/laurigates/claude-plugins/issues/4072)
* **hooks-plugin:** stop blocking chained git add and commit ([c97b817](https://github.com/laurigates/claude-plugins/commit/c97b817ea73469c8531297550cfaa93a69b43f6c)), closes [#4072](https://github.com/laurigates/claude-plugins/issues/4072)

## [3.4.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v3.3.2...git-plugin-v3.4.0) (2026-12-23)


### Features

* **git-plugin:** .github/merge-method overrides the merge rule, docs commits count as corrections ([ce57fc9](https://github.com/laurigates/claude-plugins/commit/ce57fc9285fe6580159f5a256babcbd5d54b9aff)), closes [#4127](https://github.com/laurigates/claude-plugins/issues/4127)
* **tools-plugin:** Claude can start generate-image, social preview uses it ([088e84a](https://github.com/laurigates/claude-plugins/commit/088e84ab66466f8dc17d00c28b7b138cc80daacb)), closes [#3800](https://github.com/laurigates/claude-plugins/issues/3800)
* **workflow-orchestration-plugin:** report-only defects no longer hold a correct unit ([25d2680](https://github.com/laurigates/claude-plugins/commit/25d2680993568c7e094c94a2157f8b7088fd9591)), closes [#4123](https://github.com/laurigates/claude-plugins/issues/4123)

## [3.3.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v3.3.1...git-plugin-v3.3.2) (2026-12-23)


### Bug Fixes

* **git-plugin:** correct the plugin content against current docs ([c9cac79](https://github.com/laurigates/claude-plugins/commit/c9cac79cae1741ac398844e24f2e13fa32dbc28e))

## [3.3.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v3.3.0...git-plugin-v3.3.1) (2026-12-22)


### Bug Fixes

* **git-plugin:** scan for secrets after staging, not before ([75431dc](https://github.com/laurigates/claude-plugins/commit/75431dcdb061ac00d70482fb13a9c863f875aed2)), closes [#2738](https://github.com/laurigates/claude-plugins/issues/2738)

## [3.3.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v3.2.0...git-plugin-v3.3.0) (2026-12-15)


### Features

* **git-plugin:** add github-review-suggestions skill ([#4089](https://github.com/laurigates/claude-plugins/issues/4089)) ([0e5534f](https://github.com/laurigates/claude-plugins/commit/0e5534f1244344f659453a05073aa9dcd7151ec0))

## [3.2.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v3.1.1...git-plugin-v3.2.0) (2026-12-15)


### Features

* **git-plugin:** label lockfile-only PRs mechanical in issue-labels classify ([74682ca](https://github.com/laurigates/claude-plugins/commit/74682ca14271bfbcf15a0045ebff4d367a5b6266))


### Documentation

* **git-plugin:** label a draft PR for what holds it in git-pr ([9cf8e85](https://github.com/laurigates/claude-plugins/commit/9cf8e85135ba78253b630bfc7b83d47196cf2c21))

## [3.1.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v3.1.0...git-plugin-v3.1.1) (2026-12-15)


### Documentation

* **git-plugin:** draft upstream PR text when the template restricts LLM writing ([#4071](https://github.com/laurigates/claude-plugins/issues/4071)) ([740da13](https://github.com/laurigates/claude-plugins/commit/740da136248fabb01f54be4a064021a48e69e7dd)), closes [#4056](https://github.com/laurigates/claude-plugins/issues/4056)

## [3.1.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v3.0.1...git-plugin-v3.1.0) (2026-12-08)


### Features

* **git-plugin:** add maintainer-lens skill ([#4028](https://github.com/laurigates/claude-plugins/issues/4028)) ([409e0c7](https://github.com/laurigates/claude-plugins/commit/409e0c7edb460c823a40cdfb5a5f6ef0572ad898))

## [3.0.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v3.0.0...git-plugin-v3.0.1) (2026-12-08)


### Documentation

* **git-plugin:** no-force route for a child of a rebase-merged base ([#4011](https://github.com/laurigates/claude-plugins/issues/4011)) ([a616e49](https://github.com/laurigates/claude-plugins/commit/a616e495ca9002c7ad694e0f72acba7079e0ed38))
* **git-plugin:** say a deleted stack base closes the dependent PR for good ([#4014](https://github.com/laurigates/claude-plugins/issues/4014)) ([6d1c71b](https://github.com/laurigates/claude-plugins/commit/6d1c71bd6bd37a95423d0ddd89b40ef1ef654866)), closes [#4010](https://github.com/laurigates/claude-plugins/issues/4010)
* **git-plugin:** warn that checks --watch returns early after update-branch ([#4024](https://github.com/laurigates/claude-plugins/issues/4024)) ([27b5fdf](https://github.com/laurigates/claude-plugins/commit/27b5fdf535273e0db2beaab5543fffcf8c8cf77f)), closes [#4019](https://github.com/laurigates/claude-plugins/issues/4019)

## [3.0.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.80.0...git-plugin-v3.0.0) (2026-12-07)


### ⚠ BREAKING CHANGES

* **git-plugin:** gh-workflow-monitoring is now in github-actions-plugin (github-actions-plugin:gh-workflow-monitoring). Install github-actions-plugin to keep using it.

### Features

* **git-plugin:** move gh-workflow-monitoring to github-actions-plugin ([9ff2999](https://github.com/laurigates/claude-plugins/commit/9ff2999299042811c511621036180cc5a346060c)), closes [#3899](https://github.com/laurigates/claude-plugins/issues/3899)

## [2.80.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.79.4...git-plugin-v2.80.0) (2026-12-05)


### Features

* **git-plugin:** add git-recover for work that left the index ([#4001](https://github.com/laurigates/claude-plugins/issues/4001)) ([3bf7cc3](https://github.com/laurigates/claude-plugins/commit/3bf7cc306b34417e2dc8bc5e9db0cc388714fa88))

## [2.79.4](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.79.3...git-plugin-v2.79.4) (2026-12-05)


### Bug Fixes

* issue convergence round 2 (changelog reviews, verifier rollups, blueprint, configure, grants) ([#3983](https://github.com/laurigates/claude-plugins/issues/3983)) ([b4eb15b](https://github.com/laurigates/claude-plugins/commit/b4eb15b425ce1b60fdef1a1c941eef38789b06e5))

## [2.79.3](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.79.2...git-plugin-v2.79.3) (2026-12-04)


### Documentation

* **git-plugin:** standardize the uv.lock jsonpath and record why not a relock workflow ([082e460](https://github.com/laurigates/claude-plugins/commit/082e4604b9f5afb8a369fc679f0bef1b8ad426e5))

## [2.79.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.79.1...git-plugin-v2.79.2) (2026-12-04)


### Bug Fixes

* **hooks-plugin:** refuse quoted variable merge-chain.sh paths except the plugin variables ([#3972](https://github.com/laurigates/claude-plugins/issues/3972)) ([10cebed](https://github.com/laurigates/claude-plugins/commit/10cebed97404efd91b2eeb1073568325fa4ac1d9))

## [2.79.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.79.0...git-plugin-v2.79.1) (2026-12-03)


### Bug Fixes

* **hooks-plugin:** let git-chain allow chains made only of git add ([7916b25](https://github.com/laurigates/claude-plugins/commit/7916b2515dc86d089aea273c8dca80a37791979c)), closes [#3042](https://github.com/laurigates/claude-plugins/issues/3042)

## [2.79.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.78.3...git-plugin-v2.79.0) (2026-12-03)


### Features

* **git-plugin:** upstream PR preflight and review-reply checks ([#3973](https://github.com/laurigates/claude-plugins/issues/3973)) ([acad255](https://github.com/laurigates/claude-plugins/commit/acad2554616a40ca616c061ad0dec7df284ddce2))

## [2.78.3](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.78.2...git-plugin-v2.78.3) (2026-12-02)


### Bug Fixes

* **git-plugin:** recover unstaged edits stranded by an interrupted pre-commit run ([#3959](https://github.com/laurigates/claude-plugins/issues/3959)) ([f067e2c](https://github.com/laurigates/claude-plugins/commit/f067e2c208a4b7b2c141d03372d75b1774d1eb12))

## [2.78.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.78.1...git-plugin-v2.78.2) (2026-11-29)


### Bug Fixes

* **git-plugin:** keep closing keywords out of commit messages ([#3913](https://github.com/laurigates/claude-plugins/issues/3913)) ([c88d9bc](https://github.com/laurigates/claude-plugins/commit/c88d9bcf049004912dd4619fa978fcf4d80c2b6a))

## [2.78.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.78.0...git-plugin-v2.78.1) (2026-11-29)


### Code Refactoring

* **git-plugin:** move misplaced GitHub skills between git and actions plugins ([#3899](https://github.com/laurigates/claude-plugins/issues/3899)) ([71a33ca](https://github.com/laurigates/claude-plugins/commit/71a33cad09774727a29fa98c154e6c1618351984))

## [2.78.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.77.3...git-plugin-v2.78.0) (2026-11-29)


### Features

* **git-plugin:** issue-labels task/bare-type routing, apply-audit and backfill ([#3892](https://github.com/laurigates/claude-plugins/issues/3892)) ([49ab200](https://github.com/laurigates/claude-plugins/commit/49ab200cbc60cfb25b98fd4e6e79eb74592df0d8))


### Bug Fixes

* **git-plugin:** stop merge-chain.sh in cloud sessions; head check before each chain ([#3896](https://github.com/laurigates/claude-plugins/issues/3896)) ([1009310](https://github.com/laurigates/claude-plugins/commit/1009310094287a72a665c2ca43ef4dee660131f5))

## [2.77.3](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.77.2...git-plugin-v2.77.3) (2026-11-28)


### Bug Fixes

* **workflow-orchestration-plugin:** rewrite the PR body after a repair and hold a stale one ([#3884](https://github.com/laurigates/claude-plugins/issues/3884)) ([dd152fb](https://github.com/laurigates/claude-plugins/commit/dd152fb8b5d07f9b0f22fc54cabb1da868c1fd5c)), closes [#3650](https://github.com/laurigates/claude-plugins/issues/3650)

## [2.77.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.77.1...git-plugin-v2.77.2) (2026-11-28)


### Bug Fixes

* **hooks-plugin:** accept $HOME paths and inert heredocs in external-pr-merge-guard ([#3881](https://github.com/laurigates/claude-plugins/issues/3881)) ([a545099](https://github.com/laurigates/claude-plugins/commit/a5450999aa26490f001d1d14a4e5860fcc3863ff)), closes [#3533](https://github.com/laurigates/claude-plugins/issues/3533)

## [2.77.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.77.0...git-plugin-v2.77.1) (2026-11-27)


### Documentation

* **git-plugin:** add merge-over-red triage to git-merge-hazards ([992afd2](https://github.com/laurigates/claude-plugins/commit/992afd25bcd4007c157a7a2439cb47924bdb3206)), closes [#3844](https://github.com/laurigates/claude-plugins/issues/3844)
* **git-plugin:** document merging a BEHIND release-please PR ([84567bc](https://github.com/laurigates/claude-plugins/commit/84567bca5aed11f83f524e7165df628b99dd985c)), closes [#3841](https://github.com/laurigates/claude-plugins/issues/3841)
* **git-plugin:** document scripted multi-repo PRs in git-pr ([0a69aad](https://github.com/laurigates/claude-plugins/commit/0a69aadb8f69df8a90ae3519667e626e46010e00)), closes [#3845](https://github.com/laurigates/claude-plugins/issues/3845)
* **git-plugin:** guard gh-workflow-monitoring watches against early return ([fbf73ed](https://github.com/laurigates/claude-plugins/commit/fbf73eda531b63a3063369150c2070b71b994cfc)), closes [#3846](https://github.com/laurigates/claude-plugins/issues/3846)
* **git-plugin:** keep two SKILL.md bodies under their 10,000-char pins ([8abae2e](https://github.com/laurigates/claude-plugins/commit/8abae2e0192dd40655ab965bea44638d7e043891)), closes [#3844](https://github.com/laurigates/claude-plugins/issues/3844) [#3841](https://github.com/laurigates/claude-plugins/issues/3841)

## [2.77.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.76.3...git-plugin-v2.77.0) (2026-11-26)


### Features

* **git-plugin:** add git-issue-converge skill for shrinking issue backlogs ([#3864](https://github.com/laurigates/claude-plugins/issues/3864)) ([4805670](https://github.com/laurigates/claude-plugins/commit/48056705e4a46e186ce9a4509a2669d4752c8e4e))

## [2.76.3](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.76.2...git-plugin-v2.76.3) (2026-11-26)


### Documentation

* inject workstation secrets per command instead of exporting them ([#3862](https://github.com/laurigates/claude-plugins/issues/3862)) ([30f6b89](https://github.com/laurigates/claude-plugins/commit/30f6b89ebef673a90b0316d0429d6279c5296834))

## [2.76.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.76.1...git-plugin-v2.76.2) (2026-11-26)


### Bug Fixes

* **git-plugin:** name the release-please flow in merge-chain's skip reason ([#3842](https://github.com/laurigates/claude-plugins/issues/3842)) ([ab81d40](https://github.com/laurigates/claude-plugins/commit/ab81d40511e49af7e9ab428bd4f6167f012fb899)), closes [#3802](https://github.com/laurigates/claude-plugins/issues/3802)

## [2.76.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.76.0...git-plugin-v2.76.1) (2026-11-25)


### Bug Fixes

* **git-plugin:** move single-package release-please trap to troubleshooting reference ([#3834](https://github.com/laurigates/claude-plugins/issues/3834)) ([bf35c33](https://github.com/laurigates/claude-plugins/commit/bf35c331e0f971e4d9682d2183a6462eb2d9f63d))

## [2.76.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.75.5...git-plugin-v2.76.0) (2026-11-25)


### Features

* **git-plugin:** classify a local branch with pr-merge-method --local ([#3785](https://github.com/laurigates/claude-plugins/issues/3785)) ([1ce252f](https://github.com/laurigates/claude-plugins/commit/1ce252ffa44e7919555625b995c19a44e8591913)), closes [#3686](https://github.com/laurigates/claude-plugins/issues/3686)


### Bug Fixes

* **git-plugin:** treat only SUCCESS/NEUTRAL/SKIPPED as passing in merge-chain.sh ([31a778c](https://github.com/laurigates/claude-plugins/commit/31a778caa2e31093850ec0f78496a45b9b72684d)), closes [#3771](https://github.com/laurigates/claude-plugins/issues/3771)


### Documentation

* **git-plugin:** name the single_concern squash case in git-merge-hazards ([#3811](https://github.com/laurigates/claude-plugins/issues/3811)) ([77a7e8e](https://github.com/laurigates/claude-plugins/commit/77a7e8ec4bc9d676a886ee1e97d72548ee518037)), closes [#3644](https://github.com/laurigates/claude-plugins/issues/3644)
* **git-plugin:** single-package separate-pull-requests:false trap in release-please-configuration ([#3804](https://github.com/laurigates/claude-plugins/issues/3804)) ([1ab46e2](https://github.com/laurigates/claude-plugins/commit/1ab46e29223aeae5eabfb4f51ba112a3577b80b0))

## [2.75.5](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.75.4...git-plugin-v2.75.5) (2026-11-25)


### Documentation

* **git-plugin:** correct issue-field endpoints and add field guidance ([#3828](https://github.com/laurigates/claude-plugins/issues/3828)) ([2b7cbc9](https://github.com/laurigates/claude-plugins/commit/2b7cbc9ff37e82aceabd2f79366f32351601715b))

## [2.75.4](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.75.3...git-plugin-v2.75.4) (2026-11-23)


### Bug Fixes

* **git-plugin:** close issue-labels.py gaps and route by bracketed title prefix ([#3769](https://github.com/laurigates/claude-plugins/issues/3769)) ([de8d48f](https://github.com/laurigates/claude-plugins/commit/de8d48fb8635c9b31c923b8ab9ba72fc56af7399))

## [2.75.3](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.75.2...git-plugin-v2.75.3) (2026-11-23)


### Bug Fixes

* **git-plugin:** let merge-sync pushes past the PR-metadata gate ([#3767](https://github.com/laurigates/claude-plugins/issues/3767)) ([185fb4d](https://github.com/laurigates/claude-plugins/commit/185fb4dc2a9e96b33e31255c7c017d3fac7edd76)), closes [#3331](https://github.com/laurigates/claude-plugins/issues/3331)

## [2.75.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.75.1...git-plugin-v2.75.2) (2026-11-23)


### Bug Fixes

* **git-plugin:** fall back to REST in git-triage collector when GraphQL is blocked ([#3765](https://github.com/laurigates/claude-plugins/issues/3765)) ([2a4b09b](https://github.com/laurigates/claude-plugins/commit/2a4b09bb7bc083fefc9038e6affcb4c782e93a7e)), closes [#3362](https://github.com/laurigates/claude-plugins/issues/3362)

## [2.75.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.75.0...git-plugin-v2.75.1) (2026-11-23)


### Documentation

* **git-plugin:** compare failing tests, not check names, before merging red ([#3756](https://github.com/laurigates/claude-plugins/issues/3756)) ([bc41c76](https://github.com/laurigates/claude-plugins/commit/bc41c766c6a884fc5d3c5b340645e0c22f2db362))

## [2.75.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.74.4...git-plugin-v2.75.0) (2026-11-23)


### Features

* **git-plugin:** add git-pr-sweep review, fix and merge workflows ([#3752](https://github.com/laurigates/claude-plugins/issues/3752)) ([e468a4b](https://github.com/laurigates/claude-plugins/commit/e468a4bdaf66a8fdcba3cd35b7f04037b5dfe42a))

## [2.74.4](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.74.3...git-plugin-v2.74.4) (2026-11-20)


### Documentation

* **git-plugin:** show pr-merge-method.py invocation in git-merge-hazards ([#3721](https://github.com/laurigates/claude-plugins/issues/3721)) ([e414137](https://github.com/laurigates/claude-plugins/commit/e414137bf15c7e8c148c5f0a6dc711faa4ded07b))

## [2.74.3](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.74.2...git-plugin-v2.74.3) (2026-11-16)


### Bug Fixes

* **repo:** narrow the bare Bash grant in 221 skills and lint full-shell grants ([#3670](https://github.com/laurigates/claude-plugins/issues/3670)) ([bc95ec9](https://github.com/laurigates/claude-plugins/commit/bc95ec96842b386f5c0ce2ff3e105fd5189c97b1))

## [2.74.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.74.1...git-plugin-v2.74.2) (2026-11-15)


### Bug Fixes

* **repo:** drop command substitutions that void bundled-script grants and guard them marketplace-wide ([#3663](https://github.com/laurigates/claude-plugins/issues/3663)) ([7b76407](https://github.com/laurigates/claude-plugins/commit/7b7640740c4dba42bb4e491f7ca44f1df8b1f720))


### Documentation

* **git-plugin:** scope the gh --app createdBy claim and drop "verbatim" ([5c8c27d](https://github.com/laurigates/claude-plugins/commit/5c8c27df4146bdf5c30d707b97a547338287e04a)), closes [#3642](https://github.com/laurigates/claude-plugins/issues/3642)

## [2.74.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.74.0...git-plugin-v2.74.1) (2026-11-14)


### Bug Fixes

* **git-plugin:** name git-triage's harness after its meta.name ([2ff559b](https://github.com/laurigates/claude-plugins/commit/2ff559b60579eb606210b84971fa5c0c51d79863))
* **testing-plugin,blueprint-plugin,configure-plugin:** add the meta fields bundled workflow templates lacked ([2cfaa15](https://github.com/laurigates/claude-plugins/commit/2cfaa15e81a128f128db2671431a6a9723028a28))

## [2.74.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.73.3...git-plugin-v2.74.0) (2026-11-13)


### Features

* **git-plugin:** apply five session-feedback fixes to git-plugin skills ([#3632](https://github.com/laurigates/claude-plugins/issues/3632)) ([532637e](https://github.com/laurigates/claude-plugins/commit/532637e0077e593716a617dd616e51b85f745896))

## [2.73.3](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.73.2...git-plugin-v2.73.3) (2026-11-11)


### Documentation

* **git-plugin:** stop a run-id wait loop on the first API error ([#3597](https://github.com/laurigates/claude-plugins/issues/3597)) ([10b8508](https://github.com/laurigates/claude-plugins/commit/10b8508af9a7fb60eedda4bda0205ba5b4488690))

## [2.73.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.73.1...git-plugin-v2.73.2) (2026-11-10)


### Bug Fixes

* **git-plugin:** treat an already-removed blocked label as done in unblock ([f0dc8d6](https://github.com/laurigates/claude-plugins/commit/f0dc8d6cac9a7fc59b41ff6b14414683ef246f25))

## [2.73.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.73.0...git-plugin-v2.73.1) (2026-11-10)


### Bug Fixes

* **git-plugin:** stop issue-labels reading body words as repo paths ([#3569](https://github.com/laurigates/claude-plugins/issues/3569)) ([2a46797](https://github.com/laurigates/claude-plugins/commit/2a46797490f5fe50e3f56ccc7818c839e4cf838c))

## [2.73.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.72.0...git-plugin-v2.73.0) (2026-11-10)


### Features

* **git-plugin:** add issue-labels.py and document the label taxonomy ([#3567](https://github.com/laurigates/claude-plugins/issues/3567)) ([34263a7](https://github.com/laurigates/claude-plugins/commit/34263a70b0cb03ce5fe6cb0c87a3e2d9e2b689f9))


### Documentation

* **git-plugin:** add uv.lock extra-file recipe to release-please-configuration ([#3560](https://github.com/laurigates/claude-plugins/issues/3560)) ([7146bda](https://github.com/laurigates/claude-plugins/commit/7146bda8be003ce6bde5afae9a33de459da53bdd)), closes [#3557](https://github.com/laurigates/claude-plugins/issues/3557)

## [2.72.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.71.1...git-plugin-v2.72.0) (2026-11-09)


### Features

* **git-plugin:** route Renovate/Dependabot fixes off the bot branch in git-fix-pr ([90f2c39](https://github.com/laurigates/claude-plugins/commit/90f2c39f9a239aa7fe06f0f7ed785ff18ef6bbd1)), closes [#3520](https://github.com/laurigates/claude-plugins/issues/3520)


### Bug Fixes

* **git-plugin:** ignore squash-merged commits in git-drift-probe branch_behind ([efd4dfe](https://github.com/laurigates/claude-plugins/commit/efd4dfed048399fa0ca909e69e862e7728fb33e7)), closes [#3527](https://github.com/laurigates/claude-plugins/issues/3527)


### Documentation

* **git-plugin:** describe the stale_remote_ref drift finding ([f250251](https://github.com/laurigates/claude-plugins/commit/f25025181f80eb7277eac80f18b06e13f42fb9da)), closes [#3527](https://github.com/laurigates/claude-plugins/issues/3527)

## [2.71.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.71.0...git-plugin-v2.71.1) (2026-11-07)


### Bug Fixes

* **git-plugin:** take squash and merge settings from the repo, not the maintainer's IaC ([#3514](https://github.com/laurigates/claude-plugins/issues/3514)) ([98647c6](https://github.com/laurigates/claude-plugins/commit/98647c622897d6bbc5c065c27d08c5016ed5ecb5)), closes [#3308](https://github.com/laurigates/claude-plugins/issues/3308)

## [2.71.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.70.1...git-plugin-v2.71.0) (2026-11-07)


### Features

* save the issue-sweep workflows as reusable templates ([#3508](https://github.com/laurigates/claude-plugins/issues/3508)) ([27376ec](https://github.com/laurigates/claude-plugins/commit/27376ec964fb8a8d7e79fc18c1c478a19fe32eac))

## [2.70.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.70.0...git-plugin-v2.70.1) (2026-11-07)


### Bug Fixes

* **git-plugin:** disambiguate the commit, push and PR skill descriptions ([#3474](https://github.com/laurigates/claude-plugins/issues/3474)) ([726774e](https://github.com/laurigates/claude-plugins/commit/726774ed6b1f474c3797e927214cf3c2e94cabf9)), closes [#2244](https://github.com/laurigates/claude-plugins/issues/2244)

## [2.70.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.69.10...git-plugin-v2.70.0) (2026-11-07)


### Features

* **git-plugin:** nudge when .claude/worktrees/ is not git-ignored ([#3477](https://github.com/laurigates/claude-plugins/issues/3477)) ([174417f](https://github.com/laurigates/claude-plugins/commit/174417f55d3db6dcf2de88724f3ee6009074a7d3))

## [2.69.10](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.69.9...git-plugin-v2.69.10) (2026-11-07)


### Bug Fixes

* **git-plugin:** merge-chain.sh stale-head CI read and fork upstream-PR base ([#3453](https://github.com/laurigates/claude-plugins/issues/3453)) ([a28e90b](https://github.com/laurigates/claude-plugins/commit/a28e90be91b26a23170b56aa2afb94dc59025dca))

## [2.69.9](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.69.8...git-plugin-v2.69.9) (2026-11-07)


### Bug Fixes

* **git-plugin:** say to run gh pr edit as a separate command in the PR-metadata block ([#3452](https://github.com/laurigates/claude-plugins/issues/3452)) ([d95c5d6](https://github.com/laurigates/claude-plugins/commit/d95c5d6caebe9c3c2cd25a3306094c25d8f9b700))

## [2.69.8](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.69.7...git-plugin-v2.69.8) (2026-11-07)


### Code Refactoring

* **git-plugin:** split git-issue-scoping incidents into REFERENCE.md ([#3458](https://github.com/laurigates/claude-plugins/issues/3458)) ([7b024c9](https://github.com/laurigates/claude-plugins/commit/7b024c96ae4a2250c0ba93f3b27425e06132f0ec)), closes [#3437](https://github.com/laurigates/claude-plugins/issues/3437)

## [2.69.7](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.69.6...git-plugin-v2.69.7) (2026-11-06)


### Bug Fixes

* **git-plugin:** accept non-closing issue references in the PR issue-link prompt hook ([#3418](https://github.com/laurigates/claude-plugins/issues/3418)) ([a42bd4b](https://github.com/laurigates/claude-plugins/commit/a42bd4bc48a04162987314f3a802a04ed436164c)), closes [#3413](https://github.com/laurigates/claude-plugins/issues/3413)

## [2.69.6](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.69.5...git-plugin-v2.69.6) (2026-11-06)


### Bug Fixes

* **git-plugin,rust-plugin:** bring seven skill descriptions under 200 characters ([f653a3b](https://github.com/laurigates/claude-plugins/commit/f653a3b12c385d8dcbacb2f7761a5382a23b2bbb))
* **git-plugin:** refuse a future --review-ts in merge-chain.sh ([#3409](https://github.com/laurigates/claude-plugins/issues/3409)) ([cde2d21](https://github.com/laurigates/claude-plugins/commit/cde2d2134f23a80531a8579de6637d29085c8ac9)), closes [#3400](https://github.com/laurigates/claude-plugins/issues/3400)


### Documentation

* **git-plugin:** add When to Use tables to three skills ([4822b79](https://github.com/laurigates/claude-plugins/commit/4822b79327c7509ce8be395c304514ecc9dd28d7))

## [2.69.5](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.69.4...git-plugin-v2.69.5) (2026-11-06)


### Documentation

* **git-plugin:** warn that a COMMIT_MESSAGES squash body keeps reverted commits footers ([5e56691](https://github.com/laurigates/claude-plugins/commit/5e5669181bbc07d6241cf89e4b4fa54483563c9d))

## [2.69.4](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.69.3...git-plugin-v2.69.4) (2026-11-06)


### Documentation

* **git-plugin:** document release-please App workflow-diff release failure ([#3432](https://github.com/laurigates/claude-plugins/issues/3432)) ([7f776bd](https://github.com/laurigates/claude-plugins/commit/7f776bd7221a816f84428210157900b6f369dd71)), closes [#3364](https://github.com/laurigates/claude-plugins/issues/3364)
* **git-plugin:** split 405 by body and read PR state before retrying a failed merge ([#3426](https://github.com/laurigates/claude-plugins/issues/3426)) ([c191526](https://github.com/laurigates/claude-plugins/commit/c19152616c1bf8dc57cf089f968779a098c31344)), closes [#3425](https://github.com/laurigates/claude-plugins/issues/3425)

## [2.69.3](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.69.2...git-plugin-v2.69.3) (2026-11-05)


### Bug Fixes

* **git-plugin:** require the full SHA for --match-head-commit in git-merge-hazards ([#3408](https://github.com/laurigates/claude-plugins/issues/3408)) ([f600c4a](https://github.com/laurigates/claude-plugins/commit/f600c4a29f98fd6b3dde6a4f934fe14930ecaf33)), closes [#3396](https://github.com/laurigates/claude-plugins/issues/3396)

## [2.69.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.69.1...git-plugin-v2.69.2) (2026-11-04)


### Code Refactoring

* **git-plugin:** move git-commit-push-pr detail to REFERENCE.md ([fd9f65f](https://github.com/laurigates/claude-plugins/commit/fd9f65fb34b01809632611aef959b44bd2955bed))
* **git-plugin:** move git-commit-workflow detail to REFERENCE.md ([a887e3e](https://github.com/laurigates/claude-plugins/commit/a887e3ef9eebfc68d0dd6f133a6bbafdec19384d))
* **git-plugin:** move git-conflicts detail to REFERENCE.md ([f36f304](https://github.com/laurigates/claude-plugins/commit/f36f3044249236de361363f2efdc43d98a373170))
* **git-plugin:** move git-coworker-check detail to REFERENCE.md ([d3495e1](https://github.com/laurigates/claude-plugins/commit/d3495e14a6dcf066740f31c3cbc6d97627f3402b))
* **git-plugin:** move git-fork-workflow detail to REFERENCE.md ([db33e58](https://github.com/laurigates/claude-plugins/commit/db33e582e9fcba3cd95907c209eb2eea18b5c480))
* **git-plugin:** move git-local-hazards detail to REFERENCE.md ([dfe75cd](https://github.com/laurigates/claude-plugins/commit/dfe75cdc8f1c80d381b8bdbab94381fdba57a402))
* **git-plugin:** move git-merge-driver detail to REFERENCE.md ([34b8b53](https://github.com/laurigates/claude-plugins/commit/34b8b530cc5decff4ecd7e968f2157a607461adc))
* **git-plugin:** move git-pr detail to REFERENCE.md ([dfac39e](https://github.com/laurigates/claude-plugins/commit/dfac39e59abcd08c2481a62b3ed18b4b7122618f))
* **git-plugin:** move git-triage detail to REFERENCE.md ([f80b86c](https://github.com/laurigates/claude-plugins/commit/f80b86c5559a1e714b5d1563ffb377f412861165))
* **git-plugin:** move git-upstream-pr-diverged detail to REFERENCE.md ([899ec5d](https://github.com/laurigates/claude-plugins/commit/899ec5d3fa00b8b671944d050d85d7f8abaebcda))

## [2.69.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.69.0...git-plugin-v2.69.1) (2026-11-04)


### Bug Fixes

* **git-plugin,taskwarrior-plugin:** auto-merge reporting, PR issue-link opt-out, reconcile --all refs, skill portability check ([#3412](https://github.com/laurigates/claude-plugins/issues/3412)) ([d4ae41b](https://github.com/laurigates/claude-plugins/commit/d4ae41b4160b1f6f946e2d969de7c198004d6e3b)), closes [#3401](https://github.com/laurigates/claude-plugins/issues/3401) [#3404](https://github.com/laurigates/claude-plugins/issues/3404) [#3387](https://github.com/laurigates/claude-plugins/issues/3387) [#3308](https://github.com/laurigates/claude-plugins/issues/3308)

## [2.69.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.68.4...git-plugin-v2.69.0) (2026-11-03)


### Features

* **git-plugin:** add git-merge-driver skill for custom structural merge drivers ([4814ed7](https://github.com/laurigates/claude-plugins/commit/4814ed78dbc90b6843a40d7e503e30aae4d7410f))


### Bug Fixes

* **git-plugin:** state which python3 a merge driver runs under ([17c2be2](https://github.com/laurigates/claude-plugins/commit/17c2be2397b9d3f8059741e28a640e28f14f187c))

## [2.68.4](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.68.3...git-plugin-v2.68.4) (2026-11-03)


### Bug Fixes

* **git-plugin:** tell delegated agents to hand back on a pr-metadata block ([#3391](https://github.com/laurigates/claude-plugins/issues/3391)) ([ec6cd22](https://github.com/laurigates/claude-plugins/commit/ec6cd221382d57ee750dc74ec6f530870991c708))

## [2.68.3](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.68.2...git-plugin-v2.68.3) (2026-11-03)


### Bug Fixes

* **git-plugin:** exclude convention files from rule 8 overlap ([5dcfa2a](https://github.com/laurigates/claude-plugins/commit/5dcfa2a048481afbde6c7229802acb7a89d63fe7)), closes [#3373](https://github.com/laurigates/claude-plugins/issues/3373)

## [2.68.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.68.1...git-plugin-v2.68.2) (2026-11-03)


### Bug Fixes

* **git-plugin:** point the stacked-chain CI wait at merge-chain.sh ([#3388](https://github.com/laurigates/claude-plugins/issues/3388)) ([b614216](https://github.com/laurigates/claude-plugins/commit/b614216d5f1face79ea0949f9b312569761352a6))

## [2.68.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.68.0...git-plugin-v2.68.1) (2026-11-02)


### Bug Fixes

* **git-plugin:** ignore superseded cancelled runs in merge-chain CI gate ([#3380](https://github.com/laurigates/claude-plugins/issues/3380)) ([6af7938](https://github.com/laurigates/claude-plugins/commit/6af7938f5856163133d6ee884bc737c243115f7c))

## [2.68.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.67.4...git-plugin-v2.68.0) (2026-11-02)


### Features

* **agent-patterns-plugin:** drafts state why they are drafts ([#3315](https://github.com/laurigates/claude-plugins/issues/3315)) ([ff2681b](https://github.com/laurigates/claude-plugins/commit/ff2681b4997435ed48a6f8ec50e938a6267ac071))


### Bug Fixes

* **git-plugin:** point worktree examples at &lt;repo&gt;/.claude/worktrees/ ([32d3577](https://github.com/laurigates/claude-plugins/commit/32d3577955f8b20fbbda9bcfcae88dfcfa2fc3d4))


### Documentation

* **git-plugin:** route multi-PR merges under a strict ruleset to the serial chain ([d4f2c16](https://github.com/laurigates/claude-plugins/commit/d4f2c16ea0f25f1567719d912daf5ce4148092e0)), closes [#3285](https://github.com/laurigates/claude-plugins/issues/3285)

## [2.67.4](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.67.3...git-plugin-v2.67.4) (2026-10-29)


### Bug Fixes

* **git-plugin:** flag a zero-rule .gitleaks.toml and extend defaults in every snippet ([#3202](https://github.com/laurigates/claude-plugins/issues/3202)) ([3d332bf](https://github.com/laurigates/claude-plugins/commit/3d332bf036e712ac9367d1a90aa53e586bdca2ae))

## [2.67.3](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.67.2...git-plugin-v2.67.3) (2026-10-29)


### Bug Fixes

* **git-plugin:** prescribe one git add call in git-local-hazards ([#3218](https://github.com/laurigates/claude-plugins/issues/3218)) ([f096ac9](https://github.com/laurigates/claude-plugins/commit/f096ac92d3e70c55b91c74e113bed8f819dff289)), closes [#3042](https://github.com/laurigates/claude-plugins/issues/3042)

## [2.67.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.67.1...git-plugin-v2.67.2) (2026-10-29)


### Documentation

* **git-plugin:** match the merge-chain late-commit exemption in git-merge-hazards ([#3270](https://github.com/laurigates/claude-plugins/issues/3270)) ([b24d028](https://github.com/laurigates/claude-plugins/commit/b24d028d42bbdda46aaa4027ff2c7f951bb35b8d))

## [2.67.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.67.0...git-plugin-v2.67.1) (2026-10-29)


### Documentation

* **git-plugin:** quote owner/repo#N in fork-internal review PRs ([#3282](https://github.com/laurigates/claude-plugins/issues/3282)) ([bec83bc](https://github.com/laurigates/claude-plugins/commit/bec83bcc3356d8eee9360339a30eb1a9a3553bce))
* record workflow landing, external-review and merge-pin learnings ([#3267](https://github.com/laurigates/claude-plugins/issues/3267)) ([854cbd6](https://github.com/laurigates/claude-plugins/commit/854cbd6c0f7dab29897c10e8351e5ba6b0133a8a))

## [2.67.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.66.0...git-plugin-v2.67.0) (2026-10-27)


### Features

* **git-plugin:** add merge-chain.sh merge shepherd to git-merge-hazards ([#3251](https://github.com/laurigates/claude-plugins/issues/3251)) ([dfa3ea4](https://github.com/laurigates/claude-plugins/commit/dfa3ea489ad0979f0b3805da582676d2099904fa))

## [2.66.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.65.0...git-plugin-v2.66.0) (2026-10-27)


### Features

* **git-plugin:** add issue-triage workflow template to git-issue ([#3249](https://github.com/laurigates/claude-plugins/issues/3249)) ([2cb8d23](https://github.com/laurigates/claude-plugins/commit/2cb8d231d401540ead7d62d532e363de6e2d64d6))

## [2.65.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.64.1...git-plugin-v2.65.0) (2026-10-26)


### Features

* **workflow-orchestration-plugin:** add implement-verify and repair-round workflow templates ([#3230](https://github.com/laurigates/claude-plugins/issues/3230)) ([85ac3c9](https://github.com/laurigates/claude-plugins/commit/85ac3c9ba76ac4d065b259eb231c0ef12d21b24f))

## [2.64.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.64.0...git-plugin-v2.64.1) (2026-10-26)


### Documentation

* **git-plugin:** drop checklists, headings and HTML comments from PR body templates ([033348d](https://github.com/laurigates/claude-plugins/commit/033348d5085977b1eb0108925d8171394b58feb9))
* **git-plugin:** make merge-strategies.md the single source for merge method ([f923057](https://github.com/laurigates/claude-plugins/commit/f9230579bc985755154f290f272ac2c9c1dbd6f2))
* **git-plugin:** state rule 4's reason without the rebase claim ([5c145c6](https://github.com/laurigates/claude-plugins/commit/5c145c6bdc740ba581e645ab40c3be87228848fa))
* **git-plugin:** sync PR branches by rebase in git-conflicts ([3631dfd](https://github.com/laurigates/claude-plugins/commit/3631dfdbe759c33992ae2c5ed796cc8f658d278a))

## [2.64.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.63.4...git-plugin-v2.64.0) (2026-10-26)


### Features

* **git-plugin:** add rebase-vs-squash decision script and gh pr merge hook ([#3227](https://github.com/laurigates/claude-plugins/issues/3227)) ([8dded82](https://github.com/laurigates/claude-plugins/commit/8dded82e45a5723f823164b031430359ce4ff451))

## [2.63.4](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.63.3...git-plugin-v2.63.4) (2026-10-23)


### Documentation

* **git-plugin:** add failed-call handling to gh-cli-agentic ([#3142](https://github.com/laurigates/claude-plugins/issues/3142)) ([cabedc6](https://github.com/laurigates/claude-plugins/commit/cabedc6b2bbab60d56e031d38b03e64f5a0784d8))
* **git-plugin:** add the delta-apply route for stacked and overlapping PRs ([#3155](https://github.com/laurigates/claude-plugins/issues/3155)) ([96d89ea](https://github.com/laurigates/claude-plugins/commit/96d89ea6d43cb485f023ebe94a34bf9c684b0cbf))

## [2.63.3](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.63.2...git-plugin-v2.63.3) (2026-10-22)


### Bug Fixes

* **agents:** deliver the report before maxTurns cuts an agent off ([#3158](https://github.com/laurigates/claude-plugins/issues/3158)) ([8dfa0a7](https://github.com/laurigates/claude-plugins/commit/8dfa0a7528bc08825bd4367984e884259cac49d6)), closes [#3152](https://github.com/laurigates/claude-plugins/issues/3152)

## [2.63.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.63.1...git-plugin-v2.63.2) (2026-10-20)


### Bug Fixes

* **git-plugin:** select PRs with top-level comment or COMMENTED review feedback ([#3135](https://github.com/laurigates/claude-plugins/issues/3135)) ([3cd3724](https://github.com/laurigates/claude-plugins/commit/3cd37240f8bcaaf7868c4cec6feace3cdede8ab4)), closes [#3129](https://github.com/laurigates/claude-plugins/issues/3129)


### Documentation

* **git-plugin:** warn that non-TTY gh issue view --comments omits the body ([#3134](https://github.com/laurigates/claude-plugins/issues/3134)) ([bbc6a89](https://github.com/laurigates/claude-plugins/commit/bbc6a8977566072ae6c224e6246a955ce1aaf803)), closes [#3125](https://github.com/laurigates/claude-plugins/issues/3125)

## [2.63.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.63.0...git-plugin-v2.63.1) (2026-10-18)


### Bug Fixes

* **hooks-plugin:** decide four hook triggers on parsed commands, not raw text ([#3106](https://github.com/laurigates/claude-plugins/issues/3106)) ([6464253](https://github.com/laurigates/claude-plugins/commit/646425359b9d3f228174c44afd96a3bed571f3e8))

## [2.63.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.62.0...git-plugin-v2.63.0) (2026-10-18)


### Features

* **git-plugin:** add a verification-only path to git-issue ([#3071](https://github.com/laurigates/claude-plugins/issues/3071)) ([40d2745](https://github.com/laurigates/claude-plugins/commit/40d27459501794fd2bb57d7f1c6ca79cca2830cc))

## [2.62.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.61.3...git-plugin-v2.62.0) (2026-10-17)


### Features

* **git-plugin:** add a no-force stacked-merge path to git-merge-hazards ([3c633c5](https://github.com/laurigates/claude-plugins/commit/3c633c56dd9ba57b2351c926abb8bcdaf2506c81)), closes [#2826](https://github.com/laurigates/claude-plugins/issues/2826)

## [2.61.3](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.61.2...git-plugin-v2.61.3) (2026-10-12)


### Bug Fixes

* **skills:** fix nine defects from the Haiku 5.5 re-evaluation ([#3057](https://github.com/laurigates/claude-plugins/issues/3057)) ([05ccdc1](https://github.com/laurigates/claude-plugins/commit/05ccdc1f98a55607a1c4ee334310b9283ae65b8a)), closes [#3018](https://github.com/laurigates/claude-plugins/issues/3018)

## [2.61.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.61.1...git-plugin-v2.61.2) (2026-10-10)


### Bug Fixes

* **git-plugin:** state the required commit scope in three more skills and document the merge-endpoint 500 control ([#2976](https://github.com/laurigates/claude-plugins/issues/2976)) ([59c5b87](https://github.com/laurigates/claude-plugins/commit/59c5b87d315ee4d5368b6a26c599a9b4e933de50))

## [2.61.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.61.0...git-plugin-v2.61.1) (2026-10-10)


### Bug Fixes

* **scripts:** stop flagging git refspecs as slash commands and drop the duplicate [#2700](https://github.com/laurigates/claude-plugins/issues/2700) forward-link check ([#2981](https://github.com/laurigates/claude-plugins/issues/2981)) ([6a3c595](https://github.com/laurigates/claude-plugins/commit/6a3c5953d2e83e74b10b9e5f1dd067675e983c76))

## [2.61.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.60.7...git-plugin-v2.61.0) (2026-10-10)


### Features

* **git-plugin:** report checkbox, sub-issue and merged-PR progress per issue in git-triage ([#2977](https://github.com/laurigates/claude-plugins/issues/2977)) ([746085c](https://github.com/laurigates/claude-plugins/commit/746085ca762e66a369c43373e50e1d8724d43566))

## [2.60.7](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.60.6...git-plugin-v2.60.7) (2026-10-10)


### Bug Fixes

* **scripts:** sweep printf|echo "$var" | grep -q from every pipefail suite and widen lint Check 6 ([#2996](https://github.com/laurigates/claude-plugins/issues/2996)) ([32f124d](https://github.com/laurigates/claude-plugins/commit/32f124d41f428967305ef6beb564fd8ebc1f3279))

## [2.60.6](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.60.5...git-plugin-v2.60.6) (2026-10-09)


### Bug Fixes

* **hooks-plugin,blueprint-plugin,configure-plugin,evaluate-plugin,git-plugin,health-plugin,taskwarrior-plugin:** find drift-protocol.sh in the versioned plugin cache ([#2997](https://github.com/laurigates/claude-plugins/issues/2997)) ([45f8cf5](https://github.com/laurigates/claude-plugins/commit/45f8cf5534c8e00e5baadabb5c5f6fa5ec714206))

## [2.60.5](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.60.4...git-plugin-v2.60.5) (2026-10-08)


### Documentation

* **git-plugin:** add serial merge chain hazard to git-merge-hazards ([#2957](https://github.com/laurigates/claude-plugins/issues/2957)) ([57d9eeb](https://github.com/laurigates/claude-plugins/commit/57d9eeb01fb19e99031bc7e50b630045f7e6b00e))

## [2.60.4](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.60.3...git-plugin-v2.60.4) (2026-10-07)


### Bug Fixes

* **skills:** resolve slash commands and read references/ sidecars in content guards ([#2945](https://github.com/laurigates/claude-plugins/issues/2945)) ([3057350](https://github.com/laurigates/claude-plugins/commit/305735016549ce5c66f5b4b9803c61bfec46ec75))

## [2.60.3](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.60.2...git-plugin-v2.60.3) (2026-10-07)


### Bug Fixes

* **skills:** point at anchors, not directions — ratchet + reference-file guard ([#2941](https://github.com/laurigates/claude-plugins/issues/2941)) ([47b65fa](https://github.com/laurigates/claude-plugins/commit/47b65faf0fd141ca5dff9cf435717196e385b115))

## [2.60.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.60.1...git-plugin-v2.60.2) (2026-10-07)


### Bug Fixes

* **skills:** correct sixteen content defects from the split sweep ([#2940](https://github.com/laurigates/claude-plugins/issues/2940)) ([9008c65](https://github.com/laurigates/claude-plugins/commit/9008c6586c27af680b6ee2afe2e238adbe1b2b00))

## [2.60.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.60.0...git-plugin-v2.60.1) (2026-10-07)


### Code Refactoring

* **git-plugin:** move reference material out of oversized SKILL.md bodies ([#2927](https://github.com/laurigates/claude-plugins/issues/2927)) ([54faeb9](https://github.com/laurigates/claude-plugins/commit/54faeb96e7f714cde33a7834927ee364833a6ec2))

## [2.60.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.59.0...git-plugin-v2.60.0) (2026-10-06)


### Features

* **evaluate-plugin:** headless rollouts, trace/workspace checks, trigger evals ([#2909](https://github.com/laurigates/claude-plugins/issues/2909)) ([21b0713](https://github.com/laurigates/claude-plugins/commit/21b0713a1d82f767bb58133f64ca8ec2c6b6a7fa))

## [2.59.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.58.4...git-plugin-v2.59.0) (2026-10-06)


### Features

* **testing-plugin:** add test-tripwire skill and route code-triggered deferrals to it ([#2911](https://github.com/laurigates/claude-plugins/issues/2911)) ([5c91e79](https://github.com/laurigates/claude-plugins/commit/5c91e7963ff6c0bad740479b8d85f31a90fd1afe))

## [2.58.4](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.58.3...git-plugin-v2.58.4) (2026-10-05)


### Documentation

* **rules:** lean agent-coworker-detection.md to its always-on invariants ([#2882](https://github.com/laurigates/claude-plugins/issues/2882)) ([3f29b53](https://github.com/laurigates/claude-plugins/commit/3f29b538ed5eee32bfef6ea22bb0f685aeffda1f)), closes [#2140](https://github.com/laurigates/claude-plugins/issues/2140)

## [2.58.3](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.58.2...git-plugin-v2.58.3) (2026-09-28)


### Bug Fixes

* **plugins:** quote CLAUDE_PLUGIN_ROOT in hook commands; apply 2.1.279-2.1.283 changelog review ([#2854](https://github.com/laurigates/claude-plugins/issues/2854)) ([3e15bf9](https://github.com/laurigates/claude-plugins/commit/3e15bf961986c0f475785fbac9b777d4f6ec4995))

## [2.58.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.58.1...git-plugin-v2.58.2) (2026-09-27)


### Bug Fixes

* **hooks-plugin:** replace workflow-scale estimator with a count-or-ask rule ([#2831](https://github.com/laurigates/claude-plugins/issues/2831)) ([4b934fa](https://github.com/laurigates/claude-plugins/commit/4b934fae9b23416182e5d46cbc7aad376091956f))

## [2.58.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.58.0...git-plugin-v2.58.1) (2026-09-26)


### Bug Fixes

* **repo:** close the open review items left on [#2814](https://github.com/laurigates/claude-plugins/issues/2814) ([#2825](https://github.com/laurigates/claude-plugins/issues/2825)) ([8c5ed57](https://github.com/laurigates/claude-plugins/commit/8c5ed574c580b6dedd152a0a395c9cb694bdf8bd))

## [2.58.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.57.0...git-plugin-v2.58.0) (2026-09-24)


### Features

* **skills:** wave-2 skill homes for promoted always-loaded rules ([#2814](https://github.com/laurigates/claude-plugins/issues/2814)) ([7896233](https://github.com/laurigates/claude-plugins/commit/7896233c7c6c5663725beff7b3f50778eb15d559))

## [2.57.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.56.1...git-plugin-v2.57.0) (2026-09-24)


### Features

* **documentation-plugin:** add public-export-sanitization; fold generic lessons into seven skills ([#2810](https://github.com/laurigates/claude-plugins/issues/2810)) ([b82ba11](https://github.com/laurigates/claude-plugins/commit/b82ba11afcb46a9055e6d83ca9a0d3da110d2068))
* **evaluate-plugin:** add an impossible-task abstention control to eval grading ([#2778](https://github.com/laurigates/claude-plugins/issues/2778)) ([cde9168](https://github.com/laurigates/claude-plugins/commit/cde9168a9a3352ab36e2d02278cfa68161dd718c))

## [2.56.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.56.0...git-plugin-v2.56.1) (2026-09-24)


### Bug Fixes

* **git-plugin:** report git-triage batch coverage and stop reading diagnostics as issues ([#2740](https://github.com/laurigates/claude-plugins/issues/2740)) ([d206af0](https://github.com/laurigates/claude-plugins/commit/d206af0c3684e75fed53e6c8fa59b78c5c642c44))

## [2.56.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.55.1...git-plugin-v2.56.0) (2026-09-20)


### Features

* **git-plugin:** ship the git-issue --parallel workflow template ([986d893](https://github.com/laurigates/claude-plugins/commit/986d89391d8ff188e68fc8d69300a272306a221e)), closes [#2172](https://github.com/laurigates/claude-plugins/issues/2172) [#2174](https://github.com/laurigates/claude-plugins/issues/2174)
* **git-plugin:** ship the git-pr-feedback --all workflow template ([2c756ff](https://github.com/laurigates/claude-plugins/commit/2c756ff9088266970b2098d98826b549dc9ff7ff)), closes [#2172](https://github.com/laurigates/claude-plugins/issues/2172) [#2174](https://github.com/laurigates/claude-plugins/issues/2174)


### Code Refactoring

* **split:** extract reference content from git-issue ([31e7f65](https://github.com/laurigates/claude-plugins/commit/31e7f6587888854de629214bddd44710736ffaa6))

## [2.55.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.55.0...git-plugin-v2.55.1) (2026-09-19)


### Bug Fixes

* **git-plugin:** stop branch-sync hook misreading a lease-pinned force-push as a coworker push ([f3dad07](https://github.com/laurigates/claude-plugins/commit/f3dad07a713aade452166ab158fa9ba4c2418235)), closes [#2672](https://github.com/laurigates/claude-plugins/issues/2672)

## [2.55.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.54.2...git-plugin-v2.55.0) (2026-09-12)


### Features

* **git-plugin:** adopt five portfolio skills into the marketplace ([#2651](https://github.com/laurigates/claude-plugins/issues/2651)) ([3401005](https://github.com/laurigates/claude-plugins/commit/34010056c02cbd2e302c5cab4908807389068183))

## [2.54.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.54.1...git-plugin-v2.54.2) (2026-09-10)


### Documentation

* **git-plugin:** gitleaks ignores --files, so an unstaged scan passes empty ([#2625](https://github.com/laurigates/claude-plugins/issues/2625)) ([32c9335](https://github.com/laurigates/claude-plugins/commit/32c9335e99551382e748867ad3827240d4a9f7e4))

## [2.54.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.54.0...git-plugin-v2.54.1) (2026-09-05)


### Documentation

* **git-plugin:** name the bot-recommendation-as-decision trap, and measure self-review ([#2613](https://github.com/laurigates/claude-plugins/issues/2613)) ([cb79af7](https://github.com/laurigates/claude-plugins/commit/cb79af78d467c6897e2dc6d61445eea38a86ab8f))

## [2.54.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.53.0...git-plugin-v2.54.0) (2026-09-04)


### Features

* **scripts:** audit every marketplace skill for unreachable delegation ([#2591](https://github.com/laurigates/claude-plugins/issues/2591)) ([40d4f13](https://github.com/laurigates/claude-plugins/commit/40d4f13068d25b3c87469cfd6b7208a465c0899e)), closes [#2483](https://github.com/laurigates/claude-plugins/issues/2483)

## [2.53.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.52.3...git-plugin-v2.53.0) (2026-09-04)


### Features

* **git-plugin:** add git-stacked-prs skill for GitHub native stacks ([#2585](https://github.com/laurigates/claude-plugins/issues/2585)) ([28ac661](https://github.com/laurigates/claude-plugins/commit/28ac66133817be239db4b4b5e9e9540fef7ee8f9))

## [2.52.3](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.52.2...git-plugin-v2.52.3) (2026-09-03)


### Bug Fixes

* **ci:** restore four scheduled-audit signals that were reporting nothing, or nonsense ([#2576](https://github.com/laurigates/claude-plugins/issues/2576)) ([de4337c](https://github.com/laurigates/claude-plugins/commit/de4337c7776ba7531cbe923fe016df78ef9b7e8c))

## [2.52.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.52.1...git-plugin-v2.52.2) (2026-09-02)


### Bug Fixes

* **plugins:** adapt rules, skills, agents, and guards for Claude Fable 5.1 ([#2561](https://github.com/laurigates/claude-plugins/issues/2561)) ([b9e1101](https://github.com/laurigates/claude-plugins/commit/b9e11016b20c42b0ff95c5fef57e98584a4e7c07))

## [2.52.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.52.0...git-plugin-v2.52.1) (2026-09-01)


### Bug Fixes

* **git-plugin:** skip PR metadata check when the branch's only PR is closed ([#2549](https://github.com/laurigates/claude-plugins/issues/2549)) ([42c4d70](https://github.com/laurigates/claude-plugins/commit/42c4d70b859d9cd7590302683ed7490cc5e8ee68)), closes [#2545](https://github.com/laurigates/claude-plugins/issues/2545)

## [2.52.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.51.2...git-plugin-v2.52.0) (2026-08-22)


### Features

* **git-plugin:** emit issue titles from git-triage collector ([1dcaf96](https://github.com/laurigates/claude-plugins/commit/1dcaf96c48c046eae4f837052f3c2dcb95cdda08)), closes [#2480](https://github.com/laurigates/claude-plugins/issues/2480)


### Bug Fixes

* **git-plugin:** recommend gated siblings to the user instead of delegating to them ([4ee9206](https://github.com/laurigates/claude-plugins/commit/4ee9206e8e141a25f5c809ff1cca9871e2139be2)), closes [#2442](https://github.com/laurigates/claude-plugins/issues/2442)
* **git-plugin:** use the full refs/heads/ refname in every push-by-SHA prescription ([9d0c960](https://github.com/laurigates/claude-plugins/commit/9d0c9600a2f81d67b866c76dfd31a24a9328d3bf)), closes [#2478](https://github.com/laurigates/claude-plugins/issues/2478)


### Code Refactoring

* **hooks-plugin:** report preflight findings instead of restating git-repo-delete-check's options ([dae0ca2](https://github.com/laurigates/claude-plugins/commit/dae0ca278add7f3578aab5901ef08448f69c1427)), closes [#2454](https://github.com/laurigates/claude-plugins/issues/2454)


### Documentation

* fix catalog drift after [#2450](https://github.com/laurigates/claude-plugins/issues/2450) and gate it in check-docs-index ([f5e000c](https://github.com/laurigates/claude-plugins/commit/f5e000c8e8532edc0ec0456b594bae753a9e447c)), closes [#2453](https://github.com/laurigates/claude-plugins/issues/2453)
* **git-plugin:** note that git commit -F is an accepted message path ([38f2584](https://github.com/laurigates/claude-plugins/commit/38f2584a41fc7ef7d8d6b1ba5d7c14b69779acf2)), closes [#2462](https://github.com/laurigates/claude-plugins/issues/2462)

## [2.51.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.51.1...git-plugin-v2.51.2) (2026-08-21)


### Documentation

* **git-plugin:** cover the inverse direction in release-please-protection ([#2461](https://github.com/laurigates/claude-plugins/issues/2461)) ([0db2dad](https://github.com/laurigates/claude-plugins/commit/0db2dad8b68ed88652fd413005a2ee25ff5e081f))

## [2.51.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.51.0...git-plugin-v2.51.1) (2026-08-21)


### Documentation

* **git-plugin:** extend merge-hazards with the zsh refspec trap and two closing-keyword forms ([#2468](https://github.com/laurigates/claude-plugins/issues/2468)) ([15783cf](https://github.com/laurigates/claude-plugins/commit/15783cfde43dccf73c56324af558f6dec6d11fc8))

## [2.51.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.50.10...git-plugin-v2.51.0) (2026-08-20)


### Features

* **git-plugin:** add four skills promoted from always-loaded user rules ([9110111](https://github.com/laurigates/claude-plugins/commit/91101113fea94259d49c54f1ef118e955b36fac2)), closes [#353](https://github.com/laurigates/claude-plugins/issues/353)


### Bug Fixes

* **git-plugin:** fetch the issue comment thread in git-issue ([98eb9aa](https://github.com/laurigates/claude-plugins/commit/98eb9aa88b50e0f52b0713c07de1540adc33329b)), closes [#353](https://github.com/laurigates/claude-plugins/issues/353)


### Documentation

* repoint promoted-rule references and refresh catalog counts ([e9ad977](https://github.com/laurigates/claude-plugins/commit/e9ad97793e86fd81ba3670ba23d4f9b42ee9ed68)), closes [#353](https://github.com/laurigates/claude-plugins/issues/353)

## [2.50.10](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.50.9...git-plugin-v2.50.10) (2026-08-19)


### Documentation

* **git-plugin:** record the disable-model-invocation audit ([#2439](https://github.com/laurigates/claude-plugins/issues/2439)) ([0117fdd](https://github.com/laurigates/claude-plugins/commit/0117fdd1e60015ec5df051c7a05828c7eb49738a))

## [2.50.9](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.50.8...git-plugin-v2.50.9) (2026-08-19)


### Bug Fixes

* **git-plugin:** let git-conflicts and git-fix-pr auto-invoke ([bac2030](https://github.com/laurigates/claude-plugins/commit/bac2030190b37070fa8f6536606f825def759a89)), closes [#1843](https://github.com/laurigates/claude-plugins/issues/1843)
* **git-plugin:** stop hiding reactive skills from the model catalog ([#2434](https://github.com/laurigates/claude-plugins/issues/2434)) ([bac2030](https://github.com/laurigates/claude-plugins/commit/bac2030190b37070fa8f6536606f825def759a89))

## [2.50.8](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.50.7...git-plugin-v2.50.8) (2026-08-18)


### Documentation

* **git-plugin:** scope the branch-audit warning to pre-repair copies ([#2429](https://github.com/laurigates/claude-plugins/issues/2429)) ([90bfa84](https://github.com/laurigates/claude-plugins/commit/90bfa846e9ffa84f2cb10b6d3256d1051c793d5d)), closes [#2268](https://github.com/laurigates/claude-plugins/issues/2268)

## [2.50.7](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.50.6...git-plugin-v2.50.7) (2026-08-15)


### Code Refactoring

* **skills:** disambiguate cluster-6 skill descriptions ([#2401](https://github.com/laurigates/claude-plugins/issues/2401)) ([08aee60](https://github.com/laurigates/claude-plugins/commit/08aee609a6308f4e53692229ea1177f69800c5ea)), closes [#2244](https://github.com/laurigates/claude-plugins/issues/2244)

## [2.50.6](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.50.5...git-plugin-v2.50.6) (2026-08-13)


### Bug Fixes

* **git-plugin:** cut branches from origin/main in git-issue, not local main ([#2376](https://github.com/laurigates/claude-plugins/issues/2376)) ([4768eda](https://github.com/laurigates/claude-plugins/commit/4768edaf5bbbffcbc523ab087cc4b08b90fd6508)), closes [#2375](https://github.com/laurigates/claude-plugins/issues/2375)
* **git-plugin:** exit early on branch-deletion pushes in pr-metadata hook ([#2373](https://github.com/laurigates/claude-plugins/issues/2373)) ([975635d](https://github.com/laurigates/claude-plugins/commit/975635d8c8707c08848d209dbc14fea0e690e071)), closes [#2351](https://github.com/laurigates/claude-plugins/issues/2351)

## [2.50.5](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.50.4...git-plugin-v2.50.5) (2026-08-07)


### Bug Fixes

* **git-plugin:** route branch containment to the authority ladder, not branch-audit ([#2281](https://github.com/laurigates/claude-plugins/issues/2281)) ([76f13e1](https://github.com/laurigates/claude-plugins/commit/76f13e1b20d1c5322c5b2036dd010fda238e6490)), closes [#2268](https://github.com/laurigates/claude-plugins/issues/2268)

## [2.50.4](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.50.3...git-plugin-v2.50.4) (2026-07-31)


### Bug Fixes

* **git-plugin:** stop git-ops instructing ancestry-based branch deletion ([#2249](https://github.com/laurigates/claude-plugins/issues/2249)) ([01fbdd8](https://github.com/laurigates/claude-plugins/commit/01fbdd82bfec2e2557ab951fed50d090becf09bd))

## [2.50.3](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.50.2...git-plugin-v2.50.3) (2026-07-16)


### Documentation

* **git-plugin:** teach gh-workflow-monitoring to de-column a step's log output ([#2067](https://github.com/laurigates/claude-plugins/issues/2067)) ([a66ce89](https://github.com/laurigates/claude-plugins/commit/a66ce895f90151dfd7f99abc69ed6c1a3a6ff38e))

## [2.50.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.50.1...git-plugin-v2.50.2) (2026-07-06)


### Bug Fixes

* **git-plugin:** resolve --head branch in validate-pr-issue-links hook range ([#2007](https://github.com/laurigates/claude-plugins/issues/2007)) ([ead06f3](https://github.com/laurigates/claude-plugins/commit/ead06f3c5d938db997e483a785a85c042e41fda4))

## [2.50.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.50.0...git-plugin-v2.50.1) (2026-07-05)


### Code Refactoring

* **configure-plugin:** merge standards reference skills into configure siblings ([#1978](https://github.com/laurigates/claude-plugins/issues/1978)) ([473de7b](https://github.com/laurigates/claude-plugins/commit/473de7ba9bc3ccf5f61610ac1088a763bfd48ae2))

## [2.50.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.49.3...git-plugin-v2.50.0) (2026-07-04)


### Features

* **git-plugin:** modernize git-maintain with git maintenance and geometric repacking ([#1943](https://github.com/laurigates/claude-plugins/issues/1943)) ([f29f852](https://github.com/laurigates/claude-plugins/commit/f29f852c31e7f0a6e35d67fbea4e5febcce20537))

## [2.49.3](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.49.2...git-plugin-v2.49.3) (2026-07-04)


### Bug Fixes

* **git-plugin:** honor -F body-file alias and defer on unreadable body in pr-issue-link hook ([#1945](https://github.com/laurigates/claude-plugins/issues/1945)) ([25e8b6a](https://github.com/laurigates/claude-plugins/commit/25e8b6a5e0d9c36818a805acd7bf987b1e1d2914)), closes [#1913](https://github.com/laurigates/claude-plugins/issues/1913)

## [2.49.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.49.1...git-plugin-v2.49.2) (2026-07-04)


### Bug Fixes

* **git-plugin:** normalize issue refs in git-issue-hierarchy ([#1942](https://github.com/laurigates/claude-plugins/issues/1942)) ([fd92664](https://github.com/laurigates/claude-plugins/commit/fd926647fc9b89308d7cfdc19caed491366bc64c)), closes [#1660](https://github.com/laurigates/claude-plugins/issues/1660)

## [2.49.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.49.0...git-plugin-v2.49.1) (2026-07-04)


### Documentation

* **git-plugin:** document grouped-PR title-pattern tagging wedge + recovery ([#1933](https://github.com/laurigates/claude-plugins/issues/1933)) ([bba1965](https://github.com/laurigates/claude-plugins/commit/bba19654e7c3f2b094adb12208d3c5ec400b9928)), closes [#1911](https://github.com/laurigates/claude-plugins/issues/1911)

## [2.49.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.48.1...git-plugin-v2.49.0) (2026-06-30)


### Features

* **git-plugin:** add squash-merge awareness to deadbranch skill ([#1891](https://github.com/laurigates/claude-plugins/issues/1891)) ([946aaf8](https://github.com/laurigates/claude-plugins/commit/946aaf8e3c468fbe3c099b1b7fa3cad404ec969b))

## [2.48.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.48.0...git-plugin-v2.48.1) (2026-06-29)


### Documentation

* **git-plugin:** complete stacked-PR choreography + trial-integration ([#1879](https://github.com/laurigates/claude-plugins/issues/1879)) ([4c1561f](https://github.com/laurigates/claude-plugins/commit/4c1561f3e8e49ab58ca6c17a220d2081b949c2b6))

## [2.48.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.47.0...git-plugin-v2.48.0) (2026-06-22)


### Features

* **git-plugin:** detect bare-checkout flip + wiped-untracked recovery in coworker-check ([#1742](https://github.com/laurigates/claude-plugins/issues/1742)) ([7e1649b](https://github.com/laurigates/claude-plugins/commit/7e1649b2c9c1fbcb331cef5d3372f70ddc630d2f))

## [2.47.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.46.2...git-plugin-v2.47.0) (2026-06-22)


### Features

* **git-plugin:** verify automated-reviewer claims in git-pr-feedback ([#1738](https://github.com/laurigates/claude-plugins/issues/1738)) ([5396fd8](https://github.com/laurigates/claude-plugins/commit/5396fd8adda2bf6f3a08a30c94df5b1318a6e996))

## [2.46.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.46.1...git-plugin-v2.46.2) (2026-06-20)


### Bug Fixes

* **hooks-plugin:** guard test/hook mktemp -d sandboxes against shared-checkout git leak ([#1719](https://github.com/laurigates/claude-plugins/issues/1719)) ([448b212](https://github.com/laurigates/claude-plugins/commit/448b2127a7240136dffd721ad1309c2375cc0814))

## [2.46.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.46.0...git-plugin-v2.46.1) (2026-06-18)


### Bug Fixes

* **hooks-plugin:** stop bash-antipatterns blocking git chains quoted in gh bodies ([#1693](https://github.com/laurigates/claude-plugins/issues/1693)) ([96ed6b0](https://github.com/laurigates/claude-plugins/commit/96ed6b0d440e63cda0be47b8ca8e0880b3381590))


### Code Refactoring

* enforce always-Opus for all plugin agents ([#1691](https://github.com/laurigates/claude-plugins/issues/1691)) ([529397d](https://github.com/laurigates/claude-plugins/commit/529397da8aa6207b86ed96c083b55a1cdfacc641))

## [2.46.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.45.0...git-plugin-v2.46.0) (2026-06-18)


### Features

* **scripts:** context-command execution harness + sweep 122 fragile Context commands ([#1690](https://github.com/laurigates/claude-plugins/issues/1690)) ([609342f](https://github.com/laurigates/claude-plugins/commit/609342f2c5b6b5f2ee555f83dbac1f5f3dd1f93d))

## [2.45.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.44.1...git-plugin-v2.45.0) (2026-06-18)


### Features

* **git-plugin:** add PR-branch-sync guards and PR-watch ([#1687](https://github.com/laurigates/claude-plugins/issues/1687)) ([e53ac7e](https://github.com/laurigates/claude-plugins/commit/e53ac7ee32355bd098ba490b0afbf88b7e6cb6b8))

## [2.44.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.44.0...git-plugin-v2.44.1) (2026-06-15)


### Bug Fixes

* **git-plugin:** accept issue URLs and #N refs; add arg-handling sweep rule ([#1661](https://github.com/laurigates/claude-plugins/issues/1661)) ([22a9b9c](https://github.com/laurigates/claude-plugins/commit/22a9b9c83c82c3b20483225f7795960e030cbf07))

## [2.44.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.43.0...git-plugin-v2.44.0) (2026-06-14)


### Features

* **git-plugin:** surface systematic CI failure across bot PRs in git-triage ([#1647](https://github.com/laurigates/claude-plugins/issues/1647)) ([1e8ba84](https://github.com/laurigates/claude-plugins/commit/1e8ba848668f816908c55197f043f94fdb09d00a))

## [2.43.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.42.2...git-plugin-v2.43.0) (2026-06-14)


### Features

* **git-plugin:** document fork-main upstream staging workflow ([#1644](https://github.com/laurigates/claude-plugins/issues/1644)) ([f57f2cf](https://github.com/laurigates/claude-plugins/commit/f57f2cf9a187f8c0013e9e37925c1a17565760a9))

## [2.42.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.42.1...git-plugin-v2.42.2) (2026-06-14)


### Bug Fixes

* **git-plugin:** stop git-triage packing PR body into categorization TSV ([#1640](https://github.com/laurigates/claude-plugins/issues/1640)) ([9c2ee9a](https://github.com/laurigates/claude-plugins/commit/9c2ee9ace401036cae93e49a9c506554960485a1))

## [2.42.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.42.0...git-plugin-v2.42.1) (2026-06-13)


### Bug Fixes

* **skills:** rename 45 skill.md files to canonical SKILL.md ([#1608](https://github.com/laurigates/claude-plugins/issues/1608)) ([786b701](https://github.com/laurigates/claude-plugins/commit/786b701ee78134e31251f8c69dc58c34e4ccbb14))

## [2.42.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.41.2...git-plugin-v2.42.0) (2026-06-10)


### Features

* **git-plugin:** add deadbranch stale-branch cleanup skill ([#1575](https://github.com/laurigates/claude-plugins/issues/1575)) ([e5d9f5a](https://github.com/laurigates/claude-plugins/commit/e5d9f5acc426d0b0db45127ba5edf2fdc6d60f1b))

## [2.41.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.41.1...git-plugin-v2.41.2) (2026-06-10)


### Code Refactoring

* **git-plugin:** extract triage, derive-docs, pr, fork-workflow data-gathering to scripts + regression tests ([#1571](https://github.com/laurigates/claude-plugins/issues/1571)) ([1f6612c](https://github.com/laurigates/claude-plugins/commit/1f6612cc876271224f0c113378c4ec16a8a3e6e7))

## [2.41.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.41.0...git-plugin-v2.41.1) (2026-06-06)


### Bug Fixes

* **agent-patterns:** guard worktree agents against cwd-reset leaking git writes into main repo ([#1480](https://github.com/laurigates/claude-plugins/issues/1480)) ([#1520](https://github.com/laurigates/claude-plugins/issues/1520)) ([156c334](https://github.com/laurigates/claude-plugins/commit/156c3342e0db2a4b24f4665e17c8adce04eb1e99))

## [2.41.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.40.2...git-plugin-v2.41.0) (2026-06-03)


### Features

* exclude automation PRs + warn on chezmoi-managed registry fixes ([#1498](https://github.com/laurigates/claude-plugins/issues/1498)) ([e302078](https://github.com/laurigates/claude-plugins/commit/e302078be87370f810b38102a36f18a3e98fbf10))

## [2.40.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.40.1...git-plugin-v2.40.2) (2026-06-03)


### Bug Fixes

* resolve actionable open issues (perf + Context-probe robustness) ([#1496](https://github.com/laurigates/claude-plugins/issues/1496)) ([73429d4](https://github.com/laurigates/claude-plugins/commit/73429d4021969914dce60f0f09756759cc44e380))

## [2.40.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.40.0...git-plugin-v2.40.1) (2026-05-31)


### Bug Fixes

* **git-plugin:** clarify check-pr-metadata-on-push bypass message ([#1464](https://github.com/laurigates/claude-plugins/issues/1464)) ([f0b3403](https://github.com/laurigates/claude-plugins/commit/f0b3403f4eeed999d8f7a45949997ad34a6ca475))

## [2.40.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.39.11...git-plugin-v2.40.0) (2026-05-30)


### Features

* **evaluate-plugin:** add cross-model skill evaluation framework ([#1459](https://github.com/laurigates/claude-plugins/issues/1459)) ([df6cb21](https://github.com/laurigates/claude-plugins/commit/df6cb21b570e6e19628958f112727c8cd0bd27ab))

## [2.39.11](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.39.10...git-plugin-v2.39.11) (2026-05-30)


### Documentation

* **skills:** stop escaping backticks/$ inside quoted heredoc examples ([#1457](https://github.com/laurigates/claude-plugins/issues/1457)) ([c15d81b](https://github.com/laurigates/claude-plugins/commit/c15d81b3df44db5bb1b2989e705cc2bc445f9ac1))

## [2.39.10](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.39.9...git-plugin-v2.39.10) (2026-05-29)


### Bug Fixes

* **git-plugin:** make resolving review threads the default after reply ([#1444](https://github.com/laurigates/claude-plugins/issues/1444)) ([a4e6450](https://github.com/laurigates/claude-plugins/commit/a4e645020489daa0699de992ff8589ca701205d0))

## [2.39.9](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.39.8...git-plugin-v2.39.9) (2026-05-29)


### Bug Fixes

* **git-plugin:** replace unavailable mcp__github__resolve_review_thread ([#1443](https://github.com/laurigates/claude-plugins/issues/1443)) ([2c1eff2](https://github.com/laurigates/claude-plugins/commit/2c1eff24d27052aea509e055161f66ad3db99f16)), closes [#1429](https://github.com/laurigates/claude-plugins/issues/1429)


### Code Refactoring

* **release-please:** dedupe config skills — git-plugin owns monorepo strategy ([#1447](https://github.com/laurigates/claude-plugins/issues/1447)) ([d40e8b5](https://github.com/laurigates/claude-plugins/commit/d40e8b52c548467efdc053aca5f9055f71466c29))

## [2.39.8](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.39.7...git-plugin-v2.39.8) (2026-05-28)


### Bug Fixes

* **git-plugin:** use pushed branch ref for PR-metadata bypass timestamp ([#1438](https://github.com/laurigates/claude-plugins/issues/1438)) ([e46aa13](https://github.com/laurigates/claude-plugins/commit/e46aa13825c0996d38634e4ed0c011a0a09f0153))

## [2.39.7](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.39.6...git-plugin-v2.39.7) (2026-05-24)


### Bug Fixes

* **git-plugin:** check-pr-metadata-on-push bypass uses author date ([#1406](https://github.com/laurigates/claude-plugins/issues/1406)) ([2452605](https://github.com/laurigates/claude-plugins/commit/2452605efad7b357b316652e3cd6910908d1efe3))

## [2.39.6](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.39.5...git-plugin-v2.39.6) (2026-05-24)


### Code Refactoring

* move upstream-pr-plugin skill into git-plugin as git-upstream-pr-diverged ([#1388](https://github.com/laurigates/claude-plugins/issues/1388)) ([47856ea](https://github.com/laurigates/claude-plugins/commit/47856ea51c828d225dc867501dd2923fc2418879))

## [2.39.5](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.39.4...git-plugin-v2.39.5) (2026-05-24)


### Code Refactoring

* **git-plugin:** merge git-resolve-conflicts into git-conflicts ([#1383](https://github.com/laurigates/claude-plugins/issues/1383)) ([9845a3e](https://github.com/laurigates/claude-plugins/commit/9845a3e44848ef0cc708463bb04c7a228e833e2b))

## [2.39.4](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.39.3...git-plugin-v2.39.4) (2026-05-19)


### Bug Fixes

* **git-plugin:** detect transient worktree-isolation leaks in coworker check ([#1343](https://github.com/laurigates/claude-plugins/issues/1343)) ([7e7cb0c](https://github.com/laurigates/claude-plugins/commit/7e7cb0c9f002dc07237db45afd467f9c3610e672))

## [2.39.3](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.39.2...git-plugin-v2.39.3) (2026-05-14)


### Documentation

* **git-plugin:** add coworker-check success example from [#1277](https://github.com/laurigates/claude-plugins/issues/1277) ([#1324](https://github.com/laurigates/claude-plugins/issues/1324)) ([e7c4d78](https://github.com/laurigates/claude-plugins/commit/e7c4d78b75a1b989868082788c1fb61a46f9fea1))

## [2.39.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.39.1...git-plugin-v2.39.2) (2026-05-14)


### Documentation

* **git-plugin:** document commit-loop pattern and front-load coworker-check ([#1316](https://github.com/laurigates/claude-plugins/issues/1316)) ([f7c2e33](https://github.com/laurigates/claude-plugins/commit/f7c2e33de3a571f8fe5a19bb787bc75501abe7a0))

## [2.39.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.39.0...git-plugin-v2.39.1) (2026-05-14)


### Code Refactoring

* **git-plugin:** tighten skill descriptions for listing budget ([17e70ad](https://github.com/laurigates/claude-plugins/commit/17e70ad902d58bfef212606c8b6756cb909c0a3f))

## [2.39.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.38.0...git-plugin-v2.39.0) (2026-05-10)


### Features

* **taskwarrior-plugin:** add agent identity claims via task-claim/task-release ([#1296](https://github.com/laurigates/claude-plugins/issues/1296)) ([e1d0df2](https://github.com/laurigates/claude-plugins/commit/e1d0df2adeac0d2704884fc9c7ebc1968b8c85fb))

## [2.38.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.37.0...git-plugin-v2.38.0) (2026-05-09)


### Features

* **git-plugin:** enforce closing keywords and stacked-PR safety in git-pr ([#1289](https://github.com/laurigates/claude-plugins/issues/1289)) ([c7d068b](https://github.com/laurigates/claude-plugins/commit/c7d068b112ac12f3ba93103dfe62a149cf3c0df0))

## [2.37.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.36.2...git-plugin-v2.37.0) (2026-05-09)


### Features

* **plugins:** add check_skill_size() lint and trim 4 oversized SKILL.md bodies ([#1284](https://github.com/laurigates/claude-plugins/issues/1284)) ([20c97c9](https://github.com/laurigates/claude-plugins/commit/20c97c93337d52e739ab3619a6d6c473a89903b6))

## [2.36.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.36.1...git-plugin-v2.36.2) (2026-05-09)


### Documentation

* trim oversized SKILL.md descriptions across 41 plugins ([#1265](https://github.com/laurigates/claude-plugins/issues/1265)) ([e13d9f4](https://github.com/laurigates/claude-plugins/commit/e13d9f46a010559082c6d5eb61b0cb891843bf97))

## [2.36.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.36.0...git-plugin-v2.36.1) (2026-05-07)


### Bug Fixes

* **agents:** bake tool-selection rules into agent definitions ([#1262](https://github.com/laurigates/claude-plugins/issues/1262)) ([a9b128a](https://github.com/laurigates/claude-plugins/commit/a9b128af9238f2c20cc3c4efb92ec86c06a39752))

## [2.36.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.35.1...git-plugin-v2.36.0) (2026-05-07)


### Features

* **git-plugin:** add --all/--dry-run/--limit flags to git-pr-feedback ([#1257](https://github.com/laurigates/claude-plugins/issues/1257)) ([b4feafd](https://github.com/laurigates/claude-plugins/commit/b4feafd761720d874f74b6c76c02df1bb4b8ba6e))

## [2.35.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.35.0...git-plugin-v2.35.1) (2026-05-06)


### Bug Fixes

* **plugins:** quote args/argument-hint values to fix skill autocomplete ([#1254](https://github.com/laurigates/claude-plugins/issues/1254)) ([1874cff](https://github.com/laurigates/claude-plugins/commit/1874cfff8b724819bea6d9604b654cadf10b8038))

## [2.35.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.34.5...git-plugin-v2.35.0) (2026-05-05)


### Features

* **git-plugin:** align git-pr-feedback with GitHub's documented PR-feedback workflow ([#1240](https://github.com/laurigates/claude-plugins/issues/1240)) ([baa1bff](https://github.com/laurigates/claude-plugins/commit/baa1bff63c4bf575d665b5326c00b7f09642a146))

## [2.34.5](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.34.4...git-plugin-v2.34.5) (2026-04-29)


### Documentation

* **git-plugin:** mandate --body-file for gh issue/pr bodies ([#1211](https://github.com/laurigates/claude-plugins/issues/1211)) ([b14b3ea](https://github.com/laurigates/claude-plugins/commit/b14b3ead58b722de3c9b71c6ae94a7ede8d76a78))

## [2.34.4](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.34.3...git-plugin-v2.34.4) (2026-04-25)


### Documentation

* **git-plugin:** standardise When to Use tables ([#1172](https://github.com/laurigates/claude-plugins/issues/1172)) ([ffc0718](https://github.com/laurigates/claude-plugins/commit/ffc0718655a7a94aa34ede8a772a6cb69fbce0bb)), closes [#1156](https://github.com/laurigates/claude-plugins/issues/1156)

## [2.34.3](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.34.2...git-plugin-v2.34.3) (2026-04-25)


### Documentation

* **git-plugin,github-actions-plugin:** add When to Use tables to 3 skills ([#1144](https://github.com/laurigates/claude-plugins/issues/1144)) ([aa5a803](https://github.com/laurigates/claude-plugins/commit/aa5a8032ba06b299fb0dfa18d5e65c6b4d3ee851))

## [2.34.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.34.1...git-plugin-v2.34.2) (2026-04-24)


### Bug Fixes

* **feedback-plugin,git-plugin,github-actions-plugin:** remove gh list from context ([#1123](https://github.com/laurigates/claude-plugins/issues/1123)) ([8ad0b71](https://github.com/laurigates/claude-plugins/commit/8ad0b7140028a749dd61027f80eb0c75bb6f8bfb))

## [2.34.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.34.0...git-plugin-v2.34.1) (2026-04-22)


### Bug Fixes

* **git-plugin,blueprint-plugin:** add label pre-check before --add-label calls ([7cbed31](https://github.com/laurigates/claude-plugins/commit/7cbed3146b21034fa749452e4b380324cc0f812c))

## [2.34.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.33.0...git-plugin-v2.34.0) (2026-04-21)


### Features

* **git-plugin:** add git-coworker-check skill and coworker-detection rule ([5e427f0](https://github.com/laurigates/claude-plugins/commit/5e427f03ffd7c2d4614ef805c7931cc3a011e23b))


### Bug Fixes

* **git-plugin:** add args field to git-coworker-check frontmatter ([d548ade](https://github.com/laurigates/claude-plugins/commit/d548adee04adc917425c39ca0ec0ad979fb05d01))

## [2.33.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.32.0...git-plugin-v2.33.0) (2026-04-21)


### Features

* **git-plugin:** support native GitHub issue dependencies ([#1104](https://github.com/laurigates/claude-plugins/issues/1104)) ([22f43b5](https://github.com/laurigates/claude-plugins/commit/22f43b55cccf2a884ba523889529380321a29366))

## [2.32.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.31.0...git-plugin-v2.32.0) (2026-04-19)


### Features

* make skills discoverable by Claude's auto-invocation ([#1090](https://github.com/laurigates/claude-plugins/issues/1090)) ([cded1da](https://github.com/laurigates/claude-plugins/commit/cded1da1ebaf350cba1285b58ecadbbaa0eb01f6))

## [2.31.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.30.1...git-plugin-v2.31.0) (2026-04-17)


### Features

* fallback PR selector for git-pr-feedback skill ([#1066](https://github.com/laurigates/claude-plugins/issues/1066)) ([3d958e9](https://github.com/laurigates/claude-plugins/commit/3d958e9c5a168c3941eee2e6a09843f3a684ef4d))

## [2.30.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.30.0...git-plugin-v2.30.1) (2026-04-17)


### Documentation

* update Claude Opus model references to 4.7 ([#1052](https://github.com/laurigates/claude-plugins/issues/1052)) ([9ffadc5](https://github.com/laurigates/claude-plugins/commit/9ffadc553de069f47efebd4d2c54ff89e47649fd))

## [2.30.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.29.7...git-plugin-v2.30.0) (2026-04-16)


### Features

* **blueprint-plugin:** configurable output path for generated rules ([#1046](https://github.com/laurigates/claude-plugins/issues/1046)) ([e0b37bf](https://github.com/laurigates/claude-plugins/commit/e0b37bf4c64cca772f450dbb45e81734110bf978)), closes [#1043](https://github.com/laurigates/claude-plugins/issues/1043) [#1040](https://github.com/laurigates/claude-plugins/issues/1040)

## [2.29.7](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.29.6...git-plugin-v2.29.7) (2026-04-15)


### Documentation

* **plugins:** add flow diagrams for router and pipeline plugins ([#1034](https://github.com/laurigates/claude-plugins/issues/1034)) ([a5e0e08](https://github.com/laurigates/claude-plugins/commit/a5e0e087495f0e835c3ad7e5dcf5bf7f4e61ad02))

## [2.29.6](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.29.5...git-plugin-v2.29.6) (2026-04-08)


### Bug Fixes

* **blueprint-plugin:** remove model field from skills and fix invocation syntax ([#1007](https://github.com/laurigates/claude-plugins/issues/1007)) ([42e1e5b](https://github.com/laurigates/claude-plugins/commit/42e1e5b6c73d43e5de4b27cdee16e316de44d4c0))

## [2.29.5](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.29.4...git-plugin-v2.29.5) (2026-04-03)


### Documentation

* **git-plugin:** improve github-labels skill discoverability ([#1003](https://github.com/laurigates/claude-plugins/issues/1003)) ([688ea5e](https://github.com/laurigates/claude-plugins/commit/688ea5eff2083d32c38dccb22fcd5a6bdbeb69e6)), closes [#992](https://github.com/laurigates/claude-plugins/issues/992)

## [2.29.4](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.29.3...git-plugin-v2.29.4) (2026-03-25)


### Bug Fixes

* remove context: fork from all plugin skills to fix rate limit errors ([#981](https://github.com/laurigates/claude-plugins/issues/981)) ([56a90b1](https://github.com/laurigates/claude-plugins/commit/56a90b1464a9b1233a8bdb3d0716f1673bc70ad3))

## [2.29.3](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.29.2...git-plugin-v2.29.3) (2026-03-25)


### Bug Fixes

* **git-plugin,project-plugin:** upgrade skills to opus to fix rate limit errors ([#978](https://github.com/laurigates/claude-plugins/issues/978)) ([a8fb9ba](https://github.com/laurigates/claude-plugins/commit/a8fb9baf492cbe79dd635b9bcc6f957c77ddcd82))

## [2.29.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.29.1...git-plugin-v2.29.2) (2026-03-24)


### Performance

* **git-plugin,project-plugin:** reduce skill token consumption by 54% ([#976](https://github.com/laurigates/claude-plugins/issues/976)) ([26b67d8](https://github.com/laurigates/claude-plugins/commit/26b67d8a5dac2a3ef8f85f9a6d7972ccb2cce89d))

## [2.29.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.29.0...git-plugin-v2.29.1) (2026-03-20)


### Performance

* **git-plugin:** consolidate PR feedback API calls into single GraphQL query ([6fefc82](https://github.com/laurigates/claude-plugins/commit/6fefc82b9b51f6b0ea705eea0da81480463f82b7))
* git-pr-feedback skill with single GraphQL query ([#967](https://github.com/laurigates/claude-plugins/issues/967)) ([6fefc82](https://github.com/laurigates/claude-plugins/commit/6fefc82b9b51f6b0ea705eea0da81480463f82b7))

## [2.29.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.28.0...git-plugin-v2.29.0) (2026-03-19)


### Features

* issue hierarchy and management skills for GitHub issues ([#960](https://github.com/laurigates/claude-plugins/issues/960)) ([dd1d736](https://github.com/laurigates/claude-plugins/commit/dd1d736d5b7714097bb4a85382a0b8bf3da6093a))

## [2.28.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.27.1...git-plugin-v2.28.0) (2026-03-16)


### Features

* rate limit handling and caching to git-pr-feedback skill ([#951](https://github.com/laurigates/claude-plugins/issues/951)) ([6811132](https://github.com/laurigates/claude-plugins/commit/6811132f44791068bb023c78958ba2ebcbe1c69c))


### Bug Fixes

* **git-plugin:** add rate limit handling to git-pr-feedback skill ([6811132](https://github.com/laurigates/claude-plugins/commit/6811132f44791068bb023c78958ba2ebcbe1c69c))

## [2.27.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.27.0...git-plugin-v2.27.1) (2026-03-15)


### Bug Fixes

* **git-plugin:** resolve git-commit-push-pr failures on Sonnet and Haiku ([#944](https://github.com/laurigates/claude-plugins/issues/944)) ([c1645f0](https://github.com/laurigates/claude-plugins/commit/c1645f015ea746034840dadd579a4f8f4aa240bc))

## [2.27.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.26.2...git-plugin-v2.27.0) (2026-03-09)


### Features

* **rules:** update rules for Claude Code 2.1.63-2.1.71 changes ([#917](https://github.com/laurigates/claude-plugins/issues/917)) ([20341e8](https://github.com/laurigates/claude-plugins/commit/20341e871fe7e91eb79d51aa02ad7bc9003a93e1))

## [2.26.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.26.1...git-plugin-v2.26.2) (2026-03-09)


### Bug Fixes

* **finops-plugin,git-plugin:** replace gh repo view with git remote in context commands ([#913](https://github.com/laurigates/claude-plugins/issues/913)) ([f4cf31a](https://github.com/laurigates/claude-plugins/commit/f4cf31aebdc00d6a6d7ca911db3cf1534b13ce75))

## [2.26.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.26.0...git-plugin-v2.26.1) (2026-03-09)


### Bug Fixes

* **git-plugin:** fix multi-line PR body parsing in issue link hook ([78ce925](https://github.com/laurigates/claude-plugins/commit/78ce9259f5137f8471ac12dbe71afe8fffc6a933))
* multi-line body parsing in PR validation hook ([#911](https://github.com/laurigates/claude-plugins/issues/911)) ([78ce925](https://github.com/laurigates/claude-plugins/commit/78ce9259f5137f8471ac12dbe71afe8fffc6a933))

## [2.26.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.25.2...git-plugin-v2.26.0) (2026-03-05)


### Features

* standardize shell script conventions and add linting ([#892](https://github.com/laurigates/claude-plugins/issues/892)) ([0eba700](https://github.com/laurigates/claude-plugins/commit/0eba7009728418bdef6355bd91fc9ee50c6982a8))

## [2.25.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.25.1...git-plugin-v2.25.2) (2026-03-04)


### Bug Fixes

* haiku model incompatibility with AskUserQuestion tool ([#881](https://github.com/laurigates/claude-plugins/issues/881)) ([c09e400](https://github.com/laurigates/claude-plugins/commit/c09e40031e2eef7fa78640ee1d8327a0f18bbe64))

## [2.25.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.25.0...git-plugin-v2.25.1) (2026-03-04)


### Bug Fixes

* **git-plugin:** compare PR branches against origin/main instead of local main ([989ae89](https://github.com/laurigates/claude-plugins/commit/989ae89ae49e1e8d1c9b61ec31daac1ce58ee507))
* PR context comparison to always use origin/main ([#877](https://github.com/laurigates/claude-plugins/issues/877)) ([989ae89](https://github.com/laurigates/claude-plugins/commit/989ae89ae49e1e8d1c9b61ec31daac1ce58ee507))

## [2.25.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.24.0...git-plugin-v2.25.0) (2026-03-04)


### Features

* add `context: fork` guidance and apply to verbose skills ([#833](https://github.com/laurigates/claude-plugins/issues/833)) ([cced641](https://github.com/laurigates/claude-plugins/commit/cced641a953953b97f37528960782cacd75dbcab))
* add metadata fields to skill definitions across all plugins ([#828](https://github.com/laurigates/claude-plugins/issues/828)) ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))
* add safety hooks for Terraform, Kubernetes, Git, and Blueprint plugins ([#835](https://github.com/laurigates/claude-plugins/issues/835)) ([d4d86a0](https://github.com/laurigates/claude-plugins/commit/d4d86a03b96d99642f341effb8f3999df5246c8b))
* add skill invocation control via user-invocable and disable-model-invocation frontmatter ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))
* **blueprint-plugin:** add PreCompact hook for derivation workflow context ([d4d86a0](https://github.com/laurigates/claude-plugins/commit/d4d86a03b96d99642f341effb8f3999df5246c8b))
* **configure-plugin:** replace detect-secrets with gitleaks for secret scanning ([#668](https://github.com/laurigates/claude-plugins/issues/668)) ([3fc5bbc](https://github.com/laurigates/claude-plugins/commit/3fc5bbc2f8500f30160cc5dfeb5e3d1253ed0a54))
* evaluate-plugin for skill evaluation and benchmarking ([#871](https://github.com/laurigates/claude-plugins/issues/871)) ([22cf97a](https://github.com/laurigates/claude-plugins/commit/22cf97a513245928e2e5b2572758ea0e33e34b90))
* **git-plugin:** add fork-to-upstream PR workflow skills ([#856](https://github.com/laurigates/claude-plugins/issues/856)) ([cb7ec04](https://github.com/laurigates/claude-plugins/commit/cb7ec046c2d37a109f384a5670e7f6310d9cbbb9))
* **git-plugin:** add git-api-pr skill for server-side PR creation ([#667](https://github.com/laurigates/claude-plugins/issues/667)) ([e8a3380](https://github.com/laurigates/claude-plugins/commit/e8a338017c697ce6f231e2d089f35cc252b829eb))
* **git-plugin:** add git-conflicts skill for merge conflict resolution ([#849](https://github.com/laurigates/claude-plugins/issues/849)) ([ce62049](https://github.com/laurigates/claude-plugins/commit/ce62049ce6405cfb3930e7f94f5228866e3f4b16))
* **git-plugin:** add GitHub URL resolution patterns to gh-cli-agentic ([9c8420b](https://github.com/laurigates/claude-plugins/commit/9c8420b5542dd4fadd5b7ff607afe8b9387c14d2))
* **git-plugin:** track post-merge follow-ups as issues, not PR checklists ([ebce835](https://github.com/laurigates/claude-plugins/commit/ebce835f10cd11361c378f20bb0da572eb458117))
* **git-plugin:** use ./worktrees/ directory for agent worktree workflows ([a97db86](https://github.com/laurigates/claude-plugins/commit/a97db8613d879db4c06cefc6f94edcfca95f9043))
* integrate worktree isolation into agent framework ([#830](https://github.com/laurigates/claude-plugins/issues/830)) ([564ffcf](https://github.com/laurigates/claude-plugins/commit/564ffcf8f34cf9d672816b42dabcf1280c701589))
* introduce three-tier model palette (opus/sonnet/haiku) ([#709](https://github.com/laurigates/claude-plugins/issues/709)) ([2c1e9cc](https://github.com/laurigates/claude-plugins/commit/2c1e9ccff5d48c2b426beac5b3b38cd4576c79a0))
* **kubernetes-plugin:** add kubectl dry-run injection hook ([d4d86a0](https://github.com/laurigates/claude-plugins/commit/d4d86a03b96d99642f341effb8f3999df5246c8b))
* Refactor PR workflow to track post-merge actions as GitHub issues ([#769](https://github.com/laurigates/claude-plugins/issues/769)) ([ebce835](https://github.com/laurigates/claude-plugins/commit/ebce835f10cd11361c378f20bb0da572eb458117))
* **skills:** add context: fork to verbose autonomous skills ([cced641](https://github.com/laurigates/claude-plugins/commit/cced641a953953b97f37528960782cacd75dbcab))
* **terraform-plugin:** add terraform apply gate hook ([d4d86a0](https://github.com/laurigates/claude-plugins/commit/d4d86a03b96d99642f341effb8f3999df5246c8b))


### Bug Fixes

* **frontmatter:** resolve 83 validation errors across 75 files ([#434](https://github.com/laurigates/claude-plugins/issues/434)) ([5beb75e](https://github.com/laurigates/claude-plugins/commit/5beb75ed4b2cb0431d060bd7102903495c03c6c5))
* **git-ops:** enable git write permissions and clarify configuration ([#430](https://github.com/laurigates/claude-plugins/issues/430)) ([3448890](https://github.com/laurigates/claude-plugins/commit/3448890b00d1feb40a4d6e86ae5850d4cdb97b90))
* **git-plugin:** remove backticks from status codes to prevent parsing bug ([373023c](https://github.com/laurigates/claude-plugins/commit/373023ce8a292211890240612785e41641563c4d))
* **git-plugin:** remove pipe operator from worktree skill context command ([#695](https://github.com/laurigates/claude-plugins/issues/695)) ([38884b1](https://github.com/laurigates/claude-plugins/commit/38884b170286289b7d31261967071bfae58c4f73))
* **hooks-plugin:** block git push -u on main to differently-named branch ([#746](https://github.com/laurigates/claude-plugins/issues/746)) ([25e3e49](https://github.com/laurigates/claude-plugins/commit/25e3e494e84f676503a52a5ed24e0eb62c467e09))
* remove 2&gt;/dev/null from context commands across all plugins ([#792](https://github.com/laurigates/claude-plugins/issues/792)) ([c72e67e](https://github.com/laurigates/claude-plugins/commit/c72e67ee37e809449f0e6282c48fac01363a59fd))
* remove pipe/ls operators from context commands and add CI linting ([#653](https://github.com/laurigates/claude-plugins/issues/653)) ([7a01eef](https://github.com/laurigates/claude-plugins/commit/7a01eef21495ed6243277fbaa88082b7ecabc793))
* replace broken context command patterns in skill files ([#644](https://github.com/laurigates/claude-plugins/issues/644)) ([440ba34](https://github.com/laurigates/claude-plugins/commit/440ba347bcc73a0512f74975cfd6b4af9fe8566e))
* replace git remote get-url with git remote -v for verbose output ([#804](https://github.com/laurigates/claude-plugins/issues/804)) ([e39407a](https://github.com/laurigates/claude-plugins/commit/e39407a366d2d0ba431df0f456074b847073eea8))
* **scripts:** enhance context command linter with stderr safety checks and fix violations ([#819](https://github.com/laurigates/claude-plugins/issues/819)) ([2975b9b](https://github.com/laurigates/claude-plugins/commit/2975b9b0bf6698bdecf627e3d28bad06fde03cd1))
* **skills:** replace git remote get-url origin with git remote -v in context commands ([e39407a](https://github.com/laurigates/claude-plugins/commit/e39407a366d2d0ba431df0f456074b847073eea8))
* standardize skill name fields to kebab-case across all plugins ([72c0f83](https://github.com/laurigates/claude-plugins/commit/72c0f837a1b07004850c5906a30d619a79098f69))


### Code Refactoring

* consolidate skill documentation and remove reference files ([#758](https://github.com/laurigates/claude-plugins/issues/758)) ([3d1e8cc](https://github.com/laurigates/claude-plugins/commit/3d1e8ccd9becba5faec5b1df1fa06f410eca7437))
* extract detailed content to REFERENCE.md files ([#605](https://github.com/laurigates/claude-plugins/issues/605)) ([7efbd83](https://github.com/laurigates/claude-plugins/commit/7efbd83b9a2b1ef67be702206396ba6d8102684d))
* git-worktree workflow to worktree-first implementation model ([#693](https://github.com/laurigates/claude-plugins/issues/693)) ([16d46e5](https://github.com/laurigates/claude-plugins/commit/16d46e559bbf0daa2874c11ecbf6483e6be29bc2))
* reframe negative guidance as positive guidance across skills ([7e755ee](https://github.com/laurigates/claude-plugins/commit/7e755ee1c32c39c124f3204a0d0a8d1d770e1573))


### Documentation

* **git-plugin:** add conventional commits standards ([#616](https://github.com/laurigates/claude-plugins/issues/616)) ([5b74389](https://github.com/laurigates/claude-plugins/commit/5b74389ecdf5223dd62368390ecd9b36ccb1596c))
* **git-plugin:** add GitHub URL resolution patterns to gh-cli-agentic ([#687](https://github.com/laurigates/claude-plugins/issues/687)) ([9c8420b](https://github.com/laurigates/claude-plugins/commit/9c8420b5542dd4fadd5b7ff607afe8b9387c14d2))
* **git-plugin:** document PR check watching workflow ([24116de](https://github.com/laurigates/claude-plugins/commit/24116de12541b7af7677d5e1ed195628bf4599eb))
* **git-plugin:** improve worktree documentation and migration notes ([03d04ef](https://github.com/laurigates/claude-plugins/commit/03d04ef1035d3a9f8675342c5c79ad163bc6edee))
* **git-plugin:** remove exclusive git permissions claims from git-ops agent ([0f92846](https://github.com/laurigates/claude-plugins/commit/0f928466543e7a302c11ff9d51ae481c8bf887eb))
* **git-plugin:** remove obsolete orchestrator mode documentation ([#685](https://github.com/laurigates/claude-plugins/issues/685)) ([9e4e794](https://github.com/laurigates/claude-plugins/commit/9e4e794fce72c4daec7fdd8fccfc16ae9ad43bac))
* **git-plugin:** update git-pr-feedback skill documentation and metadata ([#823](https://github.com/laurigates/claude-plugins/issues/823)) ([aa3fba5](https://github.com/laurigates/claude-plugins/commit/aa3fba56b82a3192a3d73ab34eb8024978398076))
* improve skill documentation with decision guides and references ([#426](https://github.com/laurigates/claude-plugins/issues/426)) ([24116de](https://github.com/laurigates/claude-plugins/commit/24116de12541b7af7677d5e1ed195628bf4599eb))
* **rules:** update rules and skills for Claude Code 2.1.50-2.1.63 ([#859](https://github.com/laurigates/claude-plugins/issues/859)) ([6c66021](https://github.com/laurigates/claude-plugins/commit/6c66021fefa205abfc4f575229e3bbb9cdc6263a))

## [2.24.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.23.1...git-plugin-v2.24.0) (2026-03-04)


### Features

* evaluate-plugin for skill evaluation and benchmarking ([#871](https://github.com/laurigates/claude-plugins/issues/871)) ([22cf97a](https://github.com/laurigates/claude-plugins/commit/22cf97a513245928e2e5b2572758ea0e33e34b90))

## [2.23.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.23.0...git-plugin-v2.23.1) (2026-03-02)


### Documentation

* **rules:** update rules and skills for Claude Code 2.1.50-2.1.63 ([#859](https://github.com/laurigates/claude-plugins/issues/859)) ([6c66021](https://github.com/laurigates/claude-plugins/commit/6c66021fefa205abfc4f575229e3bbb9cdc6263a))

## [2.23.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.22.0...git-plugin-v2.23.0) (2026-03-02)


### Features

* **git-plugin:** add fork-to-upstream PR workflow skills ([#856](https://github.com/laurigates/claude-plugins/issues/856)) ([cb7ec04](https://github.com/laurigates/claude-plugins/commit/cb7ec046c2d37a109f384a5670e7f6310d9cbbb9))

## [2.22.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.21.0...git-plugin-v2.22.0) (2026-03-01)


### Features

* add safety hooks for Terraform, Kubernetes, Git, and Blueprint plugins ([#835](https://github.com/laurigates/claude-plugins/issues/835)) ([d4d86a0](https://github.com/laurigates/claude-plugins/commit/d4d86a03b96d99642f341effb8f3999df5246c8b))
* **blueprint-plugin:** add PreCompact hook for derivation workflow context ([d4d86a0](https://github.com/laurigates/claude-plugins/commit/d4d86a03b96d99642f341effb8f3999df5246c8b))
* **git-plugin:** add git-conflicts skill for merge conflict resolution ([#849](https://github.com/laurigates/claude-plugins/issues/849)) ([ce62049](https://github.com/laurigates/claude-plugins/commit/ce62049ce6405cfb3930e7f94f5228866e3f4b16))
* **kubernetes-plugin:** add kubectl dry-run injection hook ([d4d86a0](https://github.com/laurigates/claude-plugins/commit/d4d86a03b96d99642f341effb8f3999df5246c8b))
* **terraform-plugin:** add terraform apply gate hook ([d4d86a0](https://github.com/laurigates/claude-plugins/commit/d4d86a03b96d99642f341effb8f3999df5246c8b))

## [2.21.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.20.0...git-plugin-v2.21.0) (2026-02-27)


### Features

* add `context: fork` guidance and apply to verbose skills ([#833](https://github.com/laurigates/claude-plugins/issues/833)) ([cced641](https://github.com/laurigates/claude-plugins/commit/cced641a953953b97f37528960782cacd75dbcab))
* integrate worktree isolation into agent framework ([#830](https://github.com/laurigates/claude-plugins/issues/830)) ([564ffcf](https://github.com/laurigates/claude-plugins/commit/564ffcf8f34cf9d672816b42dabcf1280c701589))
* **skills:** add context: fork to verbose autonomous skills ([cced641](https://github.com/laurigates/claude-plugins/commit/cced641a953953b97f37528960782cacd75dbcab))

## [2.20.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.19.4...git-plugin-v2.20.0) (2026-02-27)


### Features

* add metadata fields to skill definitions across all plugins ([#828](https://github.com/laurigates/claude-plugins/issues/828)) ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))
* add skill invocation control via user-invocable and disable-model-invocation frontmatter ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))

## [2.19.4](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.19.3...git-plugin-v2.19.4) (2026-02-26)


### Documentation

* **git-plugin:** update git-pr-feedback skill documentation and metadata ([#823](https://github.com/laurigates/claude-plugins/issues/823)) ([aa3fba5](https://github.com/laurigates/claude-plugins/commit/aa3fba56b82a3192a3d73ab34eb8024978398076))

## [2.19.3](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.19.2...git-plugin-v2.19.3) (2026-02-26)


### Bug Fixes

* **scripts:** enhance context command linter with stderr safety checks and fix violations ([#819](https://github.com/laurigates/claude-plugins/issues/819)) ([2975b9b](https://github.com/laurigates/claude-plugins/commit/2975b9b0bf6698bdecf627e3d28bad06fde03cd1))

## [2.19.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.19.1...git-plugin-v2.19.2) (2026-02-25)


### Bug Fixes

* replace git remote get-url with git remote -v for verbose output ([#804](https://github.com/laurigates/claude-plugins/issues/804)) ([e39407a](https://github.com/laurigates/claude-plugins/commit/e39407a366d2d0ba431df0f456074b847073eea8))
* **skills:** replace git remote get-url origin with git remote -v in context commands ([e39407a](https://github.com/laurigates/claude-plugins/commit/e39407a366d2d0ba431df0f456074b847073eea8))

## [2.19.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.19.0...git-plugin-v2.19.1) (2026-02-23)


### Bug Fixes

* remove 2&gt;/dev/null from context commands across all plugins ([#792](https://github.com/laurigates/claude-plugins/issues/792)) ([c72e67e](https://github.com/laurigates/claude-plugins/commit/c72e67ee37e809449f0e6282c48fac01363a59fd))

## [2.19.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.18.2...git-plugin-v2.19.0) (2026-02-20)


### Features

* **git-plugin:** track post-merge follow-ups as issues, not PR checklists ([ebce835](https://github.com/laurigates/claude-plugins/commit/ebce835f10cd11361c378f20bb0da572eb458117))
* Refactor PR workflow to track post-merge actions as GitHub issues ([#769](https://github.com/laurigates/claude-plugins/issues/769)) ([ebce835](https://github.com/laurigates/claude-plugins/commit/ebce835f10cd11361c378f20bb0da572eb458117))

## [2.18.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.18.1...git-plugin-v2.18.2) (2026-02-20)


### Code Refactoring

* consolidate skill documentation and remove reference files ([#758](https://github.com/laurigates/claude-plugins/issues/758)) ([3d1e8cc](https://github.com/laurigates/claude-plugins/commit/3d1e8ccd9becba5faec5b1df1fa06f410eca7437))

## [2.18.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.18.0...git-plugin-v2.18.1) (2026-02-18)


### Bug Fixes

* **hooks-plugin:** block git push -u on main to differently-named branch ([#746](https://github.com/laurigates/claude-plugins/issues/746)) ([25e3e49](https://github.com/laurigates/claude-plugins/commit/25e3e494e84f676503a52a5ed24e0eb62c467e09))

## [2.18.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.17.0...git-plugin-v2.18.0) (2026-02-18)


### Features

* introduce three-tier model palette (opus/sonnet/haiku) ([#709](https://github.com/laurigates/claude-plugins/issues/709)) ([2c1e9cc](https://github.com/laurigates/claude-plugins/commit/2c1e9ccff5d48c2b426beac5b3b38cd4576c79a0))

## [2.17.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.16.2...git-plugin-v2.17.0) (2026-02-16)


### Features

* **git-plugin:** add GitHub URL resolution patterns to gh-cli-agentic ([9c8420b](https://github.com/laurigates/claude-plugins/commit/9c8420b5542dd4fadd5b7ff607afe8b9387c14d2))


### Bug Fixes

* **git-plugin:** remove pipe operator from worktree skill context command ([#695](https://github.com/laurigates/claude-plugins/issues/695)) ([38884b1](https://github.com/laurigates/claude-plugins/commit/38884b170286289b7d31261967071bfae58c4f73))


### Documentation

* **git-plugin:** add GitHub URL resolution patterns to gh-cli-agentic ([#687](https://github.com/laurigates/claude-plugins/issues/687)) ([9c8420b](https://github.com/laurigates/claude-plugins/commit/9c8420b5542dd4fadd5b7ff607afe8b9387c14d2))

## [2.16.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.16.1...git-plugin-v2.16.2) (2026-02-16)


### Code Refactoring

* git-worktree workflow to worktree-first implementation model ([#693](https://github.com/laurigates/claude-plugins/issues/693)) ([16d46e5](https://github.com/laurigates/claude-plugins/commit/16d46e559bbf0daa2874c11ecbf6483e6be29bc2))

## [2.16.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.16.0...git-plugin-v2.16.1) (2026-02-16)


### Documentation

* **git-plugin:** remove obsolete orchestrator mode documentation ([#685](https://github.com/laurigates/claude-plugins/issues/685)) ([9e4e794](https://github.com/laurigates/claude-plugins/commit/9e4e794fce72c4daec7fdd8fccfc16ae9ad43bac))

## [2.16.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.15.0...git-plugin-v2.16.0) (2026-02-16)


### Features

* **git-plugin:** add git-api-pr skill for server-side PR creation ([#667](https://github.com/laurigates/claude-plugins/issues/667)) ([e8a3380](https://github.com/laurigates/claude-plugins/commit/e8a338017c697ce6f231e2d089f35cc252b829eb))

## [2.15.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.14.4...git-plugin-v2.15.0) (2026-02-16)


### Features

* **configure-plugin:** replace detect-secrets with gitleaks for secret scanning ([#668](https://github.com/laurigates/claude-plugins/issues/668)) ([3fc5bbc](https://github.com/laurigates/claude-plugins/commit/3fc5bbc2f8500f30160cc5dfeb5e3d1253ed0a54))

## [2.14.4](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.14.3...git-plugin-v2.14.4) (2026-02-15)


### Bug Fixes

* remove pipe/ls operators from context commands and add CI linting ([#653](https://github.com/laurigates/claude-plugins/issues/653)) ([7a01eef](https://github.com/laurigates/claude-plugins/commit/7a01eef21495ed6243277fbaa88082b7ecabc793))

## [2.14.3](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.14.2...git-plugin-v2.14.3) (2026-02-15)


### Bug Fixes

* replace broken context command patterns in skill files ([#644](https://github.com/laurigates/claude-plugins/issues/644)) ([440ba34](https://github.com/laurigates/claude-plugins/commit/440ba347bcc73a0512f74975cfd6b4af9fe8566e))

## [2.14.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.14.1...git-plugin-v2.14.2) (2026-02-14)


### Code Refactoring

* extract detailed content to REFERENCE.md files ([#605](https://github.com/laurigates/claude-plugins/issues/605)) ([7efbd83](https://github.com/laurigates/claude-plugins/commit/7efbd83b9a2b1ef67be702206396ba6d8102684d))

## [2.14.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.14.0...git-plugin-v2.14.1) (2026-02-14)


### Documentation

* **git-plugin:** add conventional commits standards ([#616](https://github.com/laurigates/claude-plugins/issues/616)) ([5b74389](https://github.com/laurigates/claude-plugins/commit/5b74389ecdf5223dd62368390ecd9b36ccb1596c))

## [2.14.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.13.2...git-plugin-v2.14.0) (2026-02-12)


### Features

* **git-plugin:** use ./worktrees/ directory for agent worktree workflows ([a97db86](https://github.com/laurigates/claude-plugins/commit/a97db8613d879db4c06cefc6f94edcfca95f9043))


### Bug Fixes

* standardize skill name fields to kebab-case across all plugins ([72c0f83](https://github.com/laurigates/claude-plugins/commit/72c0f837a1b07004850c5906a30d619a79098f69))


### Code Refactoring

* reframe negative guidance as positive guidance across skills ([7e755ee](https://github.com/laurigates/claude-plugins/commit/7e755ee1c32c39c124f3204a0d0a8d1d770e1573))


### Documentation

* **git-plugin:** improve worktree documentation and migration notes ([03d04ef](https://github.com/laurigates/claude-plugins/commit/03d04ef1035d3a9f8675342c5c79ad163bc6edee))
* **git-plugin:** remove exclusive git permissions claims from git-ops agent ([0f92846](https://github.com/laurigates/claude-plugins/commit/0f928466543e7a302c11ff9d51ae481c8bf887eb))

## [2.13.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.13.1...git-plugin-v2.13.2) (2026-02-12)


### Documentation

* **git-plugin:** remove exclusive git permissions claims from git-ops agent ([0f92846](https://github.com/laurigates/claude-plugins/commit/0f928466543e7a302c11ff9d51ae481c8bf887eb))

## [2.13.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.13.0...git-plugin-v2.13.1) (2026-02-12)


### Bug Fixes

* standardize skill name fields to kebab-case across all plugins ([72c0f83](https://github.com/laurigates/claude-plugins/commit/72c0f837a1b07004850c5906a30d619a79098f69))

## [2.13.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.12.4...git-plugin-v2.13.0) (2026-02-10)


### Features

* **git-plugin:** use ./worktrees/ directory for agent worktree workflows ([a97db86](https://github.com/laurigates/claude-plugins/commit/a97db8613d879db4c06cefc6f94edcfca95f9043))

### Migration Notes

**git-worktree-agent-workflow**: Worktree paths have changed from `../project-wt-issue-N` to `./worktrees/issue-N`. If you're using the worktree skill from v2.11.0-v2.12.4, existing worktrees will need to be recreated with the new path structure. This eliminates the need for `additionalDirectories` configuration. See the [skill documentation](git-plugin/skills/git-worktree-agent-workflow/SKILL.md) for details.

## [2.12.4](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.12.3...git-plugin-v2.12.4) (2026-02-08)


### Code Refactoring

* reframe negative guidance as positive guidance across skills ([7e755ee](https://github.com/laurigates/claude-plugins/commit/7e755ee1c32c39c124f3204a0d0a8d1d770e1573))

## [2.12.3](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.12.2...git-plugin-v2.12.3) (2026-02-07)


### Bug Fixes

* **frontmatter:** resolve 83 validation errors across 75 files ([#434](https://github.com/laurigates/claude-plugins/issues/434)) ([5beb75e](https://github.com/laurigates/claude-plugins/commit/5beb75ed4b2cb0431d060bd7102903495c03c6c5))

## [2.12.3](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.12.2...git-plugin-v2.12.3) (2026-02-07)


### Bug Fixes

* **frontmatter:** resolve 83 validation errors across 75 files ([#434](https://github.com/laurigates/claude-plugins/issues/434)) ([5beb75e](https://github.com/laurigates/claude-plugins/commit/5beb75ed4b2cb0431d060bd7102903495c03c6c5))

## [2.12.3](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.12.2...git-plugin-v2.12.3) (2026-02-06)


### Bug Fixes

* **frontmatter:** resolve 83 validation errors across 75 files ([#434](https://github.com/laurigates/claude-plugins/issues/434)) ([5beb75e](https://github.com/laurigates/claude-plugins/commit/5beb75ed4b2cb0431d060bd7102903495c03c6c5))

## [2.12.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.12.1...git-plugin-v2.12.2) (2026-02-06)


### Bug Fixes

* **git-ops:** enable git write permissions and clarify configuration ([#430](https://github.com/laurigates/claude-plugins/issues/430)) ([3448890](https://github.com/laurigates/claude-plugins/commit/3448890b00d1feb40a4d6e86ae5850d4cdb97b90))

## [2.12.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.12.0...git-plugin-v2.12.1) (2026-02-06)


### Documentation

* **git-plugin:** document PR check watching workflow ([24116de](https://github.com/laurigates/claude-plugins/commit/24116de12541b7af7677d5e1ed195628bf4599eb))
* improve skill documentation with decision guides and references ([#426](https://github.com/laurigates/claude-plugins/issues/426)) ([24116de](https://github.com/laurigates/claude-plugins/commit/24116de12541b7af7677d5e1ed195628bf4599eb))

## [2.12.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.11.3...git-plugin-v2.12.0) (2026-02-05)


### Features

* **git-plugin,code-quality-plugin,project-plugin:** add supporting scripts to skills ([#206](https://github.com/laurigates/claude-plugins/issues/206)) ([0b33d50](https://github.com/laurigates/claude-plugins/commit/0b33d502e18584b264c7c4a99dddda54dc573d08))
* **git-plugin:** add git-branch-naming skill ([#244](https://github.com/laurigates/claude-plugins/issues/244)) ([c9e60cc](https://github.com/laurigates/claude-plugins/commit/c9e60ccba19099545064a18ec85c37e2950cd375))
* **git-plugin:** add git-log-documentation skill and /git:derive-docs command ([#187](https://github.com/laurigates/claude-plugins/issues/187)) ([9cc4a0f](https://github.com/laurigates/claude-plugins/commit/9cc4a0fd22656d2316f179260f70089d69a2fbff))
* **git-plugin:** add git-worktree-agent-workflow skill ([#298](https://github.com/laurigates/claude-plugins/issues/298)) ([f225ee9](https://github.com/laurigates/claude-plugins/commit/f225ee9c301a978b008eea2c7a4340f4a4e8e3e3))
* **git-plugin:** add github-issue-writing and github-pr-title skills ([#246](https://github.com/laurigates/claude-plugins/issues/246)) ([9590acb](https://github.com/laurigates/claude-plugins/commit/9590acb7c36819c5735a7cdbf974617627594e94))
* **git-plugin:** add pr-feedback command for reviewing and addressing PR comments ([e343b9c](https://github.com/laurigates/claude-plugins/commit/e343b9cb2c2c71732fb97a50087af70be0de1e84))
* **git-plugin:** auto-create PR from main without local branch checkout ([#175](https://github.com/laurigates/claude-plugins/issues/175)) ([ca7a7bb](https://github.com/laurigates/claude-plugins/commit/ca7a7bb7d337dfebd3d5a2a3094896af3453399e))


### Bug Fixes

* **agent-patterns-plugin:** block git writes for parallel agents to prevent conflicts ([#299](https://github.com/laurigates/claude-plugins/issues/299)) ([a2c2ce0](https://github.com/laurigates/claude-plugins/commit/a2c2ce07d67ead9b30470b398777be355672281b))
* enforce granular Bash permissions across all plugins ([#267](https://github.com/laurigates/claude-plugins/issues/267)) ([afeb507](https://github.com/laurigates/claude-plugins/commit/afeb50754838c2923807c8f2a248b3798fd4281c))
* **git-plugin:** add guidance to avoid unnecessary -C flag ([#263](https://github.com/laurigates/claude-plugins/issues/263)) ([35b8950](https://github.com/laurigates/claude-plugins/commit/35b8950b992be58ebd7eb4503f1603219a3df8ef))
* **git-plugin:** remove backticks from status codes to prevent parsing bug ([373023c](https://github.com/laurigates/claude-plugins/commit/373023ce8a292211890240612785e41641563c4d))
* remove shell operators from context commands across all plugins ([#316](https://github.com/laurigates/claude-plugins/issues/316)) ([ecabe72](https://github.com/laurigates/claude-plugins/commit/ecabe72ebd100af1219f97012832d8ba500965b5))
* remove shell operators from context commands in multiple plugins ([#326](https://github.com/laurigates/claude-plugins/issues/326)) ([b028f73](https://github.com/laurigates/claude-plugins/commit/b028f7385f66f8f063a95874840c51e553694205))
* rename marketplace from 'lgates-claude-plugins' to 'laurigates-plugins' ([#195](https://github.com/laurigates/claude-plugins/issues/195)) ([4310935](https://github.com/laurigates/claude-plugins/commit/43109350d121f9c0749af86461daef9849eea133))

## [2.11.3](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.11.2...git-plugin-v2.11.3) (2026-02-05)


### Bug Fixes

* **git-plugin:** remove backticks from status codes to prevent parsing bug ([373023c](https://github.com/laurigates/claude-plugins/commit/373023ce8a292211890240612785e41641563c4d))

## [2.11.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.11.1...git-plugin-v2.11.2) (2026-02-03)


### Bug Fixes

* remove shell operators from context commands in multiple plugins ([#326](https://github.com/laurigates/claude-plugins/issues/326)) ([b028f73](https://github.com/laurigates/claude-plugins/commit/b028f7385f66f8f063a95874840c51e553694205))

## [2.11.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.11.0...git-plugin-v2.11.1) (2026-02-03)


### Bug Fixes

* remove shell operators from context commands across all plugins ([#316](https://github.com/laurigates/claude-plugins/issues/316)) ([ecabe72](https://github.com/laurigates/claude-plugins/commit/ecabe72ebd100af1219f97012832d8ba500965b5))

## [2.11.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.10.2...git-plugin-v2.11.0) (2026-02-02)


### Features

* **git-plugin:** add git-worktree-agent-workflow skill ([#298](https://github.com/laurigates/claude-plugins/issues/298)) ([f225ee9](https://github.com/laurigates/claude-plugins/commit/f225ee9c301a978b008eea2c7a4340f4a4e8e3e3))


### Bug Fixes

* **agent-patterns-plugin:** block git writes for parallel agents to prevent conflicts ([#299](https://github.com/laurigates/claude-plugins/issues/299)) ([a2c2ce0](https://github.com/laurigates/claude-plugins/commit/a2c2ce07d67ead9b30470b398777be355672281b))

## [2.11.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.10.2...git-plugin-v2.11.0) (2026-02-02)


### Features

* **git-plugin:** add git-worktree-agent-workflow skill ([#298](https://github.com/laurigates/claude-plugins/issues/298)) ([f225ee9](https://github.com/laurigates/claude-plugins/commit/f225ee9c301a978b008eea2c7a4340f4a4e8e3e3))


### Bug Fixes

* **agent-patterns-plugin:** block git writes for parallel agents to prevent conflicts ([#299](https://github.com/laurigates/claude-plugins/issues/299)) ([a2c2ce0](https://github.com/laurigates/claude-plugins/commit/a2c2ce07d67ead9b30470b398777be355672281b))

## [2.10.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.10.1...git-plugin-v2.10.2) (2026-02-01)


### Bug Fixes

* enforce granular Bash permissions across all plugins ([#267](https://github.com/laurigates/claude-plugins/issues/267)) ([afeb507](https://github.com/laurigates/claude-plugins/commit/afeb50754838c2923807c8f2a248b3798fd4281c))

## [2.10.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.10.1...git-plugin-v2.10.2) (2026-02-01)


### Bug Fixes

* enforce granular Bash permissions across all plugins ([#267](https://github.com/laurigates/claude-plugins/issues/267)) ([afeb507](https://github.com/laurigates/claude-plugins/commit/afeb50754838c2923807c8f2a248b3798fd4281c))

## [2.10.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.10.0...git-plugin-v2.10.1) (2026-02-01)


### Bug Fixes

* **git-plugin:** add guidance to avoid unnecessary -C flag ([#263](https://github.com/laurigates/claude-plugins/issues/263)) ([35b8950](https://github.com/laurigates/claude-plugins/commit/35b8950b992be58ebd7eb4503f1603219a3df8ef))

## [2.10.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.9.0...git-plugin-v2.10.0) (2026-01-30)


### Features

* **git-plugin:** add pr-feedback command for reviewing and addressing PR comments ([e343b9c](https://github.com/laurigates/claude-plugins/commit/e343b9cb2c2c71732fb97a50087af70be0de1e84))

## [2.9.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.8.0...git-plugin-v2.9.0) (2026-01-30)


### Features

* **git-plugin:** add github-issue-writing and github-pr-title skills ([#246](https://github.com/laurigates/claude-plugins/issues/246)) ([9590acb](https://github.com/laurigates/claude-plugins/commit/9590acb7c36819c5735a7cdbf974617627594e94))

## [2.8.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.7.0...git-plugin-v2.8.0) (2026-01-30)


### Features

* **git-plugin:** add git-branch-naming skill ([#244](https://github.com/laurigates/claude-plugins/issues/244)) ([c9e60cc](https://github.com/laurigates/claude-plugins/commit/c9e60ccba19099545064a18ec85c37e2950cd375))

## [2.7.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.6.0...git-plugin-v2.7.0) (2026-01-24)


### Features

* **git-plugin,code-quality-plugin,project-plugin:** add supporting scripts to skills ([#206](https://github.com/laurigates/claude-plugins/issues/206)) ([0b33d50](https://github.com/laurigates/claude-plugins/commit/0b33d502e18584b264c7c4a99dddda54dc573d08))


### Bug Fixes

* rename marketplace from 'lgates-claude-plugins' to 'laurigates-plugins' ([#195](https://github.com/laurigates/claude-plugins/issues/195)) ([4310935](https://github.com/laurigates/claude-plugins/commit/43109350d121f9c0749af86461daef9849eea133))

## [2.6.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.5.0...git-plugin-v2.6.0) (2026-01-24)


### Features

* **git-plugin:** add git-log-documentation skill and /git:derive-docs command ([#187](https://github.com/laurigates/claude-plugins/issues/187)) ([9cc4a0f](https://github.com/laurigates/claude-plugins/commit/9cc4a0fd22656d2316f179260f70089d69a2fbff))

## [2.5.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.4.0...git-plugin-v2.5.0) (2026-01-23)


### Features

* **git-plugin:** auto-create PR from main without local branch checkout ([#175](https://github.com/laurigates/claude-plugins/issues/175)) ([ca7a7bb](https://github.com/laurigates/claude-plugins/commit/ca7a7bb7d337dfebd3d5a2a3094896af3453399e))

## [2.4.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.3.0...git-plugin-v2.4.0) (2026-01-23)


### Features

* add model specification to all skills and commands ([#131](https://github.com/laurigates/claude-plugins/issues/131)) ([81f2961](https://github.com/laurigates/claude-plugins/commit/81f296155b50864b8b1687b9eb18a9c2cbb08791))

## [2.3.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.2.1...git-plugin-v2.3.0) (2026-01-21)


### Features

* **git-plugin:** add layered composable git workflow skills ([dd0b909](https://github.com/laurigates/claude-plugins/commit/dd0b909a907dabe8eae4b97da42db490fc4d30cc))

## [2.2.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.2.0...git-plugin-v2.2.1) (2026-01-18)


### Bug Fixes

* **git-plugin:** remove jq expressions with pipes from context commands ([#99](https://github.com/laurigates/claude-plugins/issues/99)) ([e96a37c](https://github.com/laurigates/claude-plugins/commit/e96a37c27f2d6dac0da5a2ceeba0f9a26dcf5a20))

## [2.2.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.1.1...git-plugin-v2.2.0) (2026-01-17)


### Features

* **git-plugin:** add advanced rebase patterns section ([#91](https://github.com/laurigates/claude-plugins/issues/91)) ([798c65e](https://github.com/laurigates/claude-plugins/commit/798c65e6b4c713e60c7032e36a9d392b51ca3700))

## [2.1.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.1.0...git-plugin-v2.1.1) (2026-01-17)


### Bug Fixes

* **git-plugin:** remove piped commands from context sections ([#89](https://github.com/laurigates/claude-plugins/issues/89)) ([f5215e9](https://github.com/laurigates/claude-plugins/commit/f5215e9bea6ffd1a5fb12b485c1b55e0cebf620c))

## [2.1.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v2.0.0...git-plugin-v2.1.0) (2026-01-16)


### Features

* **git-plugin:** add gh-workflow-monitoring skill ([97bee1b](https://github.com/laurigates/claude-plugins/commit/97bee1ba517e0c021e00183be5ffe35521f7e138))

## [2.0.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v1.3.0...git-plugin-v2.0.0) (2026-01-16)


### ⚠ BREAKING CHANGES

* **git-plugin:** /git:issues is removed, use /git:issue instead

### Features

* **git-plugin:** add agentic optimizations with granular permissions ([e5e3ddb](https://github.com/laurigates/claude-plugins/commit/e5e3ddb6b74c64fdf3b1644d9eeb19e6220f73e6))
* **git-plugin:** unify /git:issue and /git:issues into single command ([c3b00ec](https://github.com/laurigates/claude-plugins/commit/c3b00ec7b5ab73f9452f5eb63652a9004da02cd4))

## [1.3.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v1.2.0...git-plugin-v1.3.0) (2026-01-15)


### Features

* **git-plugin:** add automatic GitHub issue detection for commits ([#82](https://github.com/laurigates/claude-plugins/issues/82)) ([09be6fb](https://github.com/laurigates/claude-plugins/commit/09be6fb0d1428825f596d6319103abb06d0c3fad))

## [1.2.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v1.1.2...git-plugin-v1.2.0) (2026-01-09)


### Features

* **git-plugin:** add release-please-pr-workflow skill ([376af27](https://github.com/laurigates/claude-plugins/commit/376af27cec41dac0769f9eaab182ba809355cd96))

## [1.1.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v1.1.1...git-plugin-v1.1.2) (2026-01-09)


### Bug Fixes

* **git-plugin:** handle missing git remote in command context ([#50](https://github.com/laurigates/claude-plugins/issues/50)) ([3ea701f](https://github.com/laurigates/claude-plugins/commit/3ea701f60537146e92808c63dfd90db8be2c7ae9))

## [1.1.2](https://github.com/laurigates/claude-plugins/compare/git-plugin-v1.1.1...git-plugin-v1.1.2) (2026-01-09)


### Bug Fixes

* **git-plugin:** handle missing git remote in command context ([#50](https://github.com/laurigates/claude-plugins/issues/50)) ([3ea701f](https://github.com/laurigates/claude-plugins/commit/3ea701f60537146e92808c63dfd90db8be2c7ae9))

## [1.1.1](https://github.com/laurigates/claude-plugins/compare/git-plugin-v1.1.0...git-plugin-v1.1.1) (2025-12-28)


### Bug Fixes

* use JSON updater format for extra-files in release-please config ([ec1fac9](https://github.com/laurigates/claude-plugins/commit/ec1fac989e0028874e409dd808c95adff19c6edc))
* use package-relative paths for extra-files in release-please ([e1c9dcf](https://github.com/laurigates/claude-plugins/commit/e1c9dcf9828178b8b74cf3bc8e92778f144c5a5c))

## [1.1.0](https://github.com/laurigates/claude-plugins/compare/git-plugin-v1.0.0...git-plugin-v1.1.0) (2025-12-28)


### Features

* **git-plugin:** add label discovery and application to PR workflows ([8438ea3](https://github.com/laurigates/claude-plugins/commit/8438ea359271cc3bb62bc9874233f6f8ca705110))
* **git-plugin:** add release-please-configuration skill ([7c31670](https://github.com/laurigates/claude-plugins/commit/7c3167081b6f4fc64cd42bbdd822023363a23e9f))
