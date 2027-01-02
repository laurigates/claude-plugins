# Changelog

## [1.28.0](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.27.1...health-plugin-v1.28.0) (2027-01-02)


### Features

* **health-plugin:** cover settings hardening in settings-configuration ([4b32a89](https://github.com/laurigates/claude-plugins/commit/4b32a895431468f27c23f4a601f4e0a36acfbb91)), refs [#3992](https://github.com/laurigates/claude-plugins/issues/3992)

## [1.27.1](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.27.0...health-plugin-v1.27.1) (2027-01-01)


### Documentation

* **health-plugin:** renew the config drift waivers ([85dd8d2](https://github.com/laurigates/claude-plugins/commit/85dd8d297cf217fc2843ff3826196ef0b2d382a8)), refs [#2853](https://github.com/laurigates/claude-plugins/issues/2853)

## [1.27.0](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.26.2...health-plugin-v1.27.0) (2026-12-31)


### Features

* **health-plugin:** share one embedding index with the pi and OpenCode adapters ([2acacf1](https://github.com/laurigates/claude-plugins/commit/2acacf1cd918b8af51728a72425cb4ed3b52421c)), refs [#2529](https://github.com/laurigates/claude-plugins/issues/2529)


### Bug Fixes

* **health-plugin:** keep a document edited during an index build stale ([c949b7a](https://github.com/laurigates/claude-plugins/commit/c949b7a5918b41016748586ae7fbed7b6a6aab3c)), refs [#2529](https://github.com/laurigates/claude-plugins/issues/2529)

## [1.26.2](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.26.1...health-plugin-v1.26.2) (2026-12-31)


### Bug Fixes

* stop routing to skills that are being removed ([db5fbf2](https://github.com/laurigates/claude-plugins/commit/db5fbf247c0f1e340f7a129e6048e7bd087bf2cd))

## [1.26.1](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.26.0...health-plugin-v1.26.1) (2026-12-26)


### Bug Fixes

* **health-plugin:** inventory plugins synced from claude.ai ([5a5001d](https://github.com/laurigates/claude-plugins/commit/5a5001d459c478465d32647e57934dfde692f266)), refs [#3581](https://github.com/laurigates/claude-plugins/issues/3581)

## [1.26.0](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.25.0...health-plugin-v1.26.0) (2026-12-25)


### Features

* **adapters:** support OpenCode 2 and keep user agents on install ([#4215](https://github.com/laurigates/claude-plugins/issues/4215)) ([dbff0e1](https://github.com/laurigates/claude-plugins/commit/dbff0e11c4957e9b8db4a5620c87addf049eba37))

## [1.25.0](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.24.18...health-plugin-v1.25.0) (2026-12-24)


### Features

* **repo:** apply nine research, changelog and audit reports ([#4229](https://github.com/laurigates/claude-plugins/issues/4229)) ([bb36302](https://github.com/laurigates/claude-plugins/commit/bb36302b3a58007f1e742b41cd8f06ff20e32162))

## [1.24.18](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.24.17...health-plugin-v1.24.18) (2026-12-24)


### Bug Fixes

* **skills:** stop 34 skills failing to load, and report exec-capable grants ([#4225](https://github.com/laurigates/claude-plugins/issues/4225)) ([5533a8a](https://github.com/laurigates/claude-plugins/commit/5533a8a703338780a47ee6f5d2ff534d80d83823))

## [1.24.17](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.24.16...health-plugin-v1.24.17) (2026-12-24)


### Bug Fixes

* **blueprint-plugin,code-quality-plugin:** show edit cues as advice and clear the [#3992](https://github.com/laurigates/claude-plugins/issues/3992) follow-ups ([#4221](https://github.com/laurigates/claude-plugins/issues/4221)) ([3d84cb3](https://github.com/laurigates/claude-plugins/commit/3d84cb3815ee085f4310f56cc8e8911c644967a7))

## [1.24.16](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.24.15...health-plugin-v1.24.16) (2026-12-24)


### Bug Fixes

* **health-plugin:** accept the Interrupt hook event in the hook check ([636e543](https://github.com/laurigates/claude-plugins/commit/636e5435b05d8353ba19a04c7c965ad7f51755ad)), refs [#4020](https://github.com/laurigates/claude-plugins/issues/4020)

## [1.24.15](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.24.14...health-plugin-v1.24.15) (2026-12-23)


### Bug Fixes

* **health-plugin:** correct the plugin content against current docs ([9ea1b56](https://github.com/laurigates/claude-plugins/commit/9ea1b56a6bfca3d4df981b9d7cfd1e679893262f))

## [1.24.14](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.24.13...health-plugin-v1.24.14) (2026-12-05)


### Bug Fixes

* issue convergence round 2 (changelog reviews, verifier rollups, blueprint, configure, grants) ([#3983](https://github.com/laurigates/claude-plugins/issues/3983)) ([b4eb15b](https://github.com/laurigates/claude-plugins/commit/b4eb15b425ce1b60fdef1a1c941eef38789b06e5))

## [1.24.13](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.24.12...health-plugin-v1.24.13) (2026-11-30)


### Bug Fixes

* **health-plugin:** exit 1 when check-settings and check-mcp report STATUS=ERROR ([99d1cba](https://github.com/laurigates/claude-plugins/commit/99d1cbad8ddaa699d8c1cb80688305cfb545df70)), closes [#3880](https://github.com/laurigates/claude-plugins/issues/3880)

## [1.24.12](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.24.11...health-plugin-v1.24.12) (2026-11-29)


### Code Refactoring

* **git-plugin:** move misplaced GitHub skills between git and actions plugins ([#3899](https://github.com/laurigates/claude-plugins/issues/3899)) ([71a33ca](https://github.com/laurigates/claude-plugins/commit/71a33cad09774727a29fa98c154e6c1618351984))

## [1.24.11](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.24.10...health-plugin-v1.24.11) (2026-11-28)


### Bug Fixes

* **health-plugin:** align health-check scripts with the structured-output contract ([#3879](https://github.com/laurigates/claude-plugins/issues/3879)) ([0ccabfd](https://github.com/laurigates/claude-plugins/commit/0ccabfd63b543e27687439937223c1d3093d9527))

## [1.24.10](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.24.9...health-plugin-v1.24.10) (2026-11-28)


### Bug Fixes

* **health-plugin:** cap missing allow rules at WARN in permissions coverage check ([#3878](https://github.com/laurigates/claude-plugins/issues/3878)) ([54c5acb](https://github.com/laurigates/claude-plugins/commit/54c5acb3828bcb8f3fd7347c90fa4e9cf7903da5)), closes [#3578](https://github.com/laurigates/claude-plugins/issues/3578)

## [1.24.9](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.24.8...health-plugin-v1.24.9) (2026-11-15)


### Bug Fixes

* **repo:** drop command substitutions that void bundled-script grants and guard them marketplace-wide ([#3663](https://github.com/laurigates/claude-plugins/issues/3663)) ([7b76407](https://github.com/laurigates/claude-plugins/commit/7b7640740c4dba42bb4e491f7ca44f1df8b1f720))

## [1.24.8](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.24.7...health-plugin-v1.24.8) (2026-11-14)


### Bug Fixes

* **code-quality-plugin:** replace eslint --format=unix with the core stylish formatter ([#3647](https://github.com/laurigates/claude-plugins/issues/3647)) ([99a8dc4](https://github.com/laurigates/claude-plugins/commit/99a8dc405f43573539bd2356c3fe7a9d4136737c)), closes [#3641](https://github.com/laurigates/claude-plugins/issues/3641)

## [1.24.7](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.24.6...health-plugin-v1.24.7) (2026-11-13)


### Bug Fixes

* **health-plugin:** script check 1e, trim health-check, and fix its voided script grants ([#3634](https://github.com/laurigates/claude-plugins/issues/3634)) ([0dbf67d](https://github.com/laurigates/claude-plugins/commit/0dbf67d8afcdb8b4cc8c0a161eaec4fb1c3575d7))

## [1.24.6](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.24.5...health-plugin-v1.24.6) (2026-11-11)


### Bug Fixes

* **configure-plugin:** correct claude-security-settings hierarchy and Bash grant ([db54885](https://github.com/laurigates/claude-plugins/commit/db548852ea94764bbdde011155150b6c79ad0b94)), closes [#3572](https://github.com/laurigates/claude-plugins/issues/3572)

## [1.24.5](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.24.4...health-plugin-v1.24.5) (2026-11-10)


### Bug Fixes

* **health-plugin:** bring skills and checks in line with current Claude Code ([b298d33](https://github.com/laurigates/claude-plugins/commit/b298d33dcb0712d890b344506cbacc59c3ef337c))

## [1.24.4](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.24.3...health-plugin-v1.24.4) (2026-11-07)


### Bug Fixes

* **health-plugin:** walk config-drift's content log on the first parent ([#3503](https://github.com/laurigates/claude-plugins/issues/3503)) ([6bd9eea](https://github.com/laurigates/claude-plugins/commit/6bd9eea3ae9d1407f0165d316e29ba8545dfbe26)), closes [#3491](https://github.com/laurigates/claude-plugins/issues/3491)

## [1.24.3](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.24.2...health-plugin-v1.24.3) (2026-11-07)


### Bug Fixes

* **health-plugin:** config-drift dates content changes, not renames ([#3455](https://github.com/laurigates/claude-plugins/issues/3455)) ([da439c8](https://github.com/laurigates/claude-plugins/commit/da439c883bdc163ee2101f7b70a07603dce33897))

## [1.24.2](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.24.1...health-plugin-v1.24.2) (2026-11-07)


### Bug Fixes

* **skills:** match Context probes with -path and repair Claude workflow templates ([#3454](https://github.com/laurigates/claude-plugins/issues/3454)) ([6dad0a9](https://github.com/laurigates/claude-plugins/commit/6dad0a9a686de0f1386093a6d86d88b90fb74691))

## [1.24.1](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.24.0...health-plugin-v1.24.1) (2026-11-04)


### Code Refactoring

* **component-patterns-plugin:** move version-badge-pattern detail to REFERENCE.md ([e573cb3](https://github.com/laurigates/claude-plugins/commit/e573cb3375e050adf2f87620ea48ae80e5c57dad))
* **health-plugin:** move health-check summary table to REFERENCE.md ([5c3db28](https://github.com/laurigates/claude-plugins/commit/5c3db280a0eb74528c161dbc61c7a7510d5105c5))

## [1.24.0](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.23.6...health-plugin-v1.24.0) (2026-11-02)


### Features

* **health-plugin:** flag project-scope plugin installs that lag user scope ([e5e26a2](https://github.com/laurigates/claude-plugins/commit/e5e26a2c3f6aa38897dd0b7eba0aed05e1e5000f)), closes [#3220](https://github.com/laurigates/claude-plugins/issues/3220)


### Bug Fixes

* **health-plugin:** read enabledMcpjsonServers as an array in check-mcp.sh ([#3350](https://github.com/laurigates/claude-plugins/issues/3350)) ([261db07](https://github.com/laurigates/claude-plugins/commit/261db074c77a690205653a2f3a86730769ee20cd)), closes [#3320](https://github.com/laurigates/claude-plugins/issues/3320)

## [1.23.6](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.23.5...health-plugin-v1.23.6) (2026-10-20)


### Bug Fixes

* **health-plugin:** read hook timeouts as seconds in check-hooks.sh ([#3122](https://github.com/laurigates/claude-plugins/issues/3122)) ([12a012d](https://github.com/laurigates/claude-plugins/commit/12a012d1f642229c9a32f5d9b24e64f8e0adfaf3))

## [1.23.5](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.23.4...health-plugin-v1.23.5) (2026-10-19)


### Bug Fixes

* **health-plugin:** resolve user-global stubs against installed plugin skills ([#3124](https://github.com/laurigates/claude-plugins/issues/3124)) ([ce213b8](https://github.com/laurigates/claude-plugins/commit/ce213b829d24907b6d7f2f3715baab8d30c19bd7))

## [1.23.4](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.23.3...health-plugin-v1.23.4) (2026-10-18)


### Bug Fixes

* **health-plugin:** skip review_staleness for shallow-boundary dates in config-drift ([#3113](https://github.com/laurigates/claude-plugins/issues/3113)) ([5eae99b](https://github.com/laurigates/claude-plugins/commit/5eae99b29f262342fbfaf49b97a271635d75d41a))

## [1.23.3](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.23.2...health-plugin-v1.23.3) (2026-10-10)


### Documentation

* **skills:** point Context-block references at the Context anchor and lower the positional baseline ([#2973](https://github.com/laurigates/claude-plugins/issues/2973)) ([921b3be](https://github.com/laurigates/claude-plugins/commit/921b3be483a0e8f5cc709dc0369eb659b599bbeb))

## [1.23.2](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.23.1...health-plugin-v1.23.2) (2026-10-10)


### Bug Fixes

* **scripts:** sweep printf|echo "$var" | grep -q from every pipefail suite and widen lint Check 6 ([#2996](https://github.com/laurigates/claude-plugins/issues/2996)) ([32f124d](https://github.com/laurigates/claude-plugins/commit/32f124d41f428967305ef6beb564fd8ebc1f3279))

## [1.23.1](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.23.0...health-plugin-v1.23.1) (2026-10-09)


### Bug Fixes

* **hooks-plugin,blueprint-plugin,configure-plugin,evaluate-plugin,git-plugin,health-plugin,taskwarrior-plugin:** find drift-protocol.sh in the versioned plugin cache ([#2997](https://github.com/laurigates/claude-plugins/issues/2997)) ([45f8cf5](https://github.com/laurigates/claude-plugins/commit/45f8cf5534c8e00e5baadabb5c5f6fa5ec714206))

## [1.23.0](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.22.4...health-plugin-v1.23.0) (2026-10-08)


### Features

* **health-plugin:** audit history.jsonl and cleanupPeriodDays retention ([#2958](https://github.com/laurigates/claude-plugins/issues/2958)) ([fd73bdd](https://github.com/laurigates/claude-plugins/commit/fd73bddf9b8b7b6fa7714eddff8914bef227642f))

## [1.22.4](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.22.3...health-plugin-v1.22.4) (2026-10-07)


### Bug Fixes

* **skills:** resolve slash commands and read references/ sidecars in content guards ([#2945](https://github.com/laurigates/claude-plugins/issues/2945)) ([3057350](https://github.com/laurigates/claude-plugins/commit/305735016549ce5c66f5b4b9803c61bfec46ec75))

## [1.22.3](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.22.2...health-plugin-v1.22.3) (2026-10-07)


### Bug Fixes

* **skills:** point at anchors, not directions — ratchet + reference-file guard ([#2941](https://github.com/laurigates/claude-plugins/issues/2941)) ([47b65fa](https://github.com/laurigates/claude-plugins/commit/47b65faf0fd141ca5dff9cf435717196e385b115))

## [1.22.2](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.22.1...health-plugin-v1.22.2) (2026-10-07)


### Code Refactoring

* **skills:** move reference material out of oversized SKILL.md bodies ([#2924](https://github.com/laurigates/claude-plugins/issues/2924)) ([0dc3595](https://github.com/laurigates/claude-plugins/commit/0dc3595ca678565d8944a02d380d6da78caed9ff))

## [1.22.1](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.22.0...health-plugin-v1.22.1) (2026-09-28)


### Bug Fixes

* **plugins:** quote CLAUDE_PLUGIN_ROOT in hook commands; apply 2.1.279-2.1.283 changelog review ([#2854](https://github.com/laurigates/claude-plugins/issues/2854)) ([3e15bf9](https://github.com/laurigates/claude-plugins/commit/3e15bf961986c0f475785fbac9b777d4f6ec4995))

## [1.22.0](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.21.0...health-plugin-v1.22.0) (2026-09-24)


### Features

* **skills:** wave-2 skill homes for promoted always-loaded rules ([#2814](https://github.com/laurigates/claude-plugins/issues/2814)) ([7896233](https://github.com/laurigates/claude-plugins/commit/7896233c7c6c5663725beff7b3f50778eb15d559))

## [1.21.0](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.20.0...health-plugin-v1.21.0) (2026-09-24)


### Features

* **health-plugin:** add config-drift probe for rules/skills corpus hygiene ([#2318](https://github.com/laurigates/claude-plugins/issues/2318)) ([ae812d0](https://github.com/laurigates/claude-plugins/commit/ae812d0081c32399f8f8a0da88d3c33140b57343))
* **health-plugin:** add the cross-scope promotion_candidate verdict ([#2543](https://github.com/laurigates/claude-plugins/issues/2543)) ([50cb2fa](https://github.com/laurigates/claude-plugins/commit/50cb2fa1f1920674f1e1e1416306b1e231cd81f4)), closes [#2528](https://github.com/laurigates/claude-plugins/issues/2528)
* **health-plugin:** waive single-path config-drift findings and flag lost baselines ([#2749](https://github.com/laurigates/claude-plugins/issues/2749)) ([5fd77c6](https://github.com/laurigates/claude-plugins/commit/5fd77c62e501d1eeaedb0cad75645b9c39089c80))
* **health-plugin:** widen the config-drift corpus to agents and CLAUDE.md ([#2541](https://github.com/laurigates/claude-plugins/issues/2541)) ([d5b521a](https://github.com/laurigates/claude-plugins/commit/d5b521a54cbe3387321f73ad2b4a3449249a89b9))


### Bug Fixes

* **health-plugin:** normalize path to paths, ship the conformant status block, delete emit_probe ([#2538](https://github.com/laurigates/claude-plugins/issues/2538)) ([3fd3c90](https://github.com/laurigates/claude-plugins/commit/3fd3c90a20a9b491df437397f1347fe3a6b06a64)), closes [#2527](https://github.com/laurigates/claude-plugins/issues/2527) [#2319](https://github.com/laurigates/claude-plugins/issues/2319)
* **health-plugin:** parse block scalars, widened keys and the closing fence in frontmatter() ([#2531](https://github.com/laurigates/claude-plugins/issues/2531)) ([1e05852](https://github.com/laurigates/claude-plugins/commit/1e0585293bd676c9454c9a9b12855736ef943e3d))
* **health-plugin:** resolve a stub's target by its invoke phrase, not the first backtick ([#2328](https://github.com/laurigates/claude-plugins/issues/2328)) ([f5a9c80](https://github.com/laurigates/claude-plugins/commit/f5a9c80f4214479afc1c9c19597525aaf81a7129))
* **health-plugin:** walk ancestor directories for .mcp.json ([89a9eca](https://github.com/laurigates/claude-plugins/commit/89a9eca2a99827ecb747a48ee34683d81f34b018)), closes [#2666](https://github.com/laurigates/claude-plugins/issues/2666)


### Code Refactoring

* **health-plugin:** disambiguate the health-check and skill-audit descriptions ([#2801](https://github.com/laurigates/claude-plugins/issues/2801)) ([2276e82](https://github.com/laurigates/claude-plugins/commit/2276e82912efebdb2e535418603108911ed4b4ee)), closes [#2244](https://github.com/laurigates/claude-plugins/issues/2244)
* **health-plugin:** extract the finding/waiver/delta contract into lib/probe.py ([#2536](https://github.com/laurigates/claude-plugins/issues/2536)) ([c55f62c](https://github.com/laurigates/claude-plugins/commit/c55f62c2b7f4140fb9eae1376277ca04df05adca))


### Documentation

* **health-plugin:** record how a project-scope entry pins an old plugin version ([#2681](https://github.com/laurigates/claude-plugins/issues/2681)) ([50f0a17](https://github.com/laurigates/claude-plugins/commit/50f0a175785c573a36219f12fa812bbc552d07ee))
* **health-plugin:** record that pluginUsage.usageCount counts hook fires ([#2396](https://github.com/laurigates/claude-plugins/issues/2396)) ([2422407](https://github.com/laurigates/claude-plugins/commit/2422407fcc28ff075c455092ca93c793dd75a0e8)), closes [#2245](https://github.com/laurigates/claude-plugins/issues/2245)

## [1.20.0](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.19.2...health-plugin-v1.20.0) (2026-09-24)


### Features

* **health-plugin:** waive single-path config-drift findings and flag lost baselines ([#2749](https://github.com/laurigates/claude-plugins/issues/2749)) ([5fd77c6](https://github.com/laurigates/claude-plugins/commit/5fd77c62e501d1eeaedb0cad75645b9c39089c80))

## [1.19.2](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.19.1...health-plugin-v1.19.2) (2026-09-19)


### Bug Fixes

* **health-plugin:** walk ancestor directories for .mcp.json ([89a9eca](https://github.com/laurigates/claude-plugins/commit/89a9eca2a99827ecb747a48ee34683d81f34b018)), closes [#2666](https://github.com/laurigates/claude-plugins/issues/2666)

## [1.19.1](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.19.0...health-plugin-v1.19.1) (2026-09-18)


### Documentation

* **health-plugin:** record how a project-scope entry pins an old plugin version ([#2681](https://github.com/laurigates/claude-plugins/issues/2681)) ([50f0a17](https://github.com/laurigates/claude-plugins/commit/50f0a175785c573a36219f12fa812bbc552d07ee))

## [1.19.0](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.18.0...health-plugin-v1.19.0) (2026-08-29)


### Features

* **health-plugin:** add the cross-scope promotion_candidate verdict ([#2543](https://github.com/laurigates/claude-plugins/issues/2543)) ([50cb2fa](https://github.com/laurigates/claude-plugins/commit/50cb2fa1f1920674f1e1e1416306b1e231cd81f4)), closes [#2528](https://github.com/laurigates/claude-plugins/issues/2528)

## [1.18.0](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.17.5...health-plugin-v1.18.0) (2026-08-29)


### Features

* **health-plugin:** widen the config-drift corpus to agents and CLAUDE.md ([#2541](https://github.com/laurigates/claude-plugins/issues/2541)) ([d5b521a](https://github.com/laurigates/claude-plugins/commit/d5b521a54cbe3387321f73ad2b4a3449249a89b9))

## [1.17.5](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.17.4...health-plugin-v1.17.5) (2026-08-29)


### Bug Fixes

* **health-plugin:** normalize path to paths, ship the conformant status block, delete emit_probe ([#2538](https://github.com/laurigates/claude-plugins/issues/2538)) ([3fd3c90](https://github.com/laurigates/claude-plugins/commit/3fd3c90a20a9b491df437397f1347fe3a6b06a64)), closes [#2527](https://github.com/laurigates/claude-plugins/issues/2527) [#2319](https://github.com/laurigates/claude-plugins/issues/2319)

## [1.17.4](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.17.3...health-plugin-v1.17.4) (2026-08-29)


### Code Refactoring

* **health-plugin:** extract the finding/waiver/delta contract into lib/probe.py ([#2536](https://github.com/laurigates/claude-plugins/issues/2536)) ([c55f62c](https://github.com/laurigates/claude-plugins/commit/c55f62c2b7f4140fb9eae1376277ca04df05adca))

## [1.17.3](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.17.2...health-plugin-v1.17.3) (2026-08-29)


### Bug Fixes

* **health-plugin:** parse block scalars, widened keys and the closing fence in frontmatter() ([#2531](https://github.com/laurigates/claude-plugins/issues/2531)) ([1e05852](https://github.com/laurigates/claude-plugins/commit/1e0585293bd676c9454c9a9b12855736ef943e3d))

## [1.17.2](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.17.1...health-plugin-v1.17.2) (2026-08-15)


### Documentation

* **health-plugin:** record that pluginUsage.usageCount counts hook fires ([#2396](https://github.com/laurigates/claude-plugins/issues/2396)) ([2422407](https://github.com/laurigates/claude-plugins/commit/2422407fcc28ff075c455092ca93c793dd75a0e8)), closes [#2245](https://github.com/laurigates/claude-plugins/issues/2245)

## [1.17.1](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.17.0...health-plugin-v1.17.1) (2026-08-08)


### Bug Fixes

* **health-plugin:** resolve a stub's target by its invoke phrase, not the first backtick ([#2328](https://github.com/laurigates/claude-plugins/issues/2328)) ([f5a9c80](https://github.com/laurigates/claude-plugins/commit/f5a9c80f4214479afc1c9c19597525aaf81a7129))

## [1.17.0](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.16.0...health-plugin-v1.17.0) (2026-08-08)


### Features

* **health-plugin:** add config-drift probe for rules/skills corpus hygiene ([#2318](https://github.com/laurigates/claude-plugins/issues/2318)) ([ae812d0](https://github.com/laurigates/claude-plugins/commit/ae812d0081c32399f8f8a0da88d3c33140b57343))

## [1.16.0](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.15.0...health-plugin-v1.16.0) (2026-06-18)


### Features

* **scripts:** context-command execution harness + sweep 122 fragile Context commands ([#1690](https://github.com/laurigates/claude-plugins/issues/1690)) ([609342f](https://github.com/laurigates/claude-plugins/commit/609342f2c5b6b5f2ee555f83dbac1f5f3dd1f93d))

## [1.15.0](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.14.0...health-plugin-v1.15.0) (2026-06-17)


### Features

* **health-plugin:** extend usage telemetry to plugin agents ([#1684](https://github.com/laurigates/claude-plugins/issues/1684)) ([dd7f1ab](https://github.com/laurigates/claude-plugins/commit/dd7f1abfe244977d261566706054de1388c13048))

## [1.14.0](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.13.0...health-plugin-v1.14.0) (2026-06-17)


### Features

* **health-plugin:** add --scope=usage session-telemetry audit ([#1676](https://github.com/laurigates/claude-plugins/issues/1676)) ([10e60d5](https://github.com/laurigates/claude-plugins/commit/10e60d58713ea9c46fb46956e3ce4ebf794189f5))

## [1.13.0](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.12.0...health-plugin-v1.13.0) (2026-06-06)


### Features

* **health-plugin:** resolve nested .claude/ when workspace root lacks one ([#1519](https://github.com/laurigates/claude-plugins/issues/1519)) ([47d82e1](https://github.com/laurigates/claude-plugins/commit/47d82e1bdd19d06d7a4642052a4369884d4d60cb)), closes [#1483](https://github.com/laurigates/claude-plugins/issues/1483)

## [1.12.0](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.11.1...health-plugin-v1.12.0) (2026-06-03)


### Features

* exclude automation PRs + warn on chezmoi-managed registry fixes ([#1498](https://github.com/laurigates/claude-plugins/issues/1498)) ([e302078](https://github.com/laurigates/claude-plugins/commit/e302078be87370f810b38102a36f18a3e98fbf10))

## [1.11.1](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.11.0...health-plugin-v1.11.1) (2026-06-03)


### Bug Fixes

* resolve actionable open issues (perf + Context-probe robustness) ([#1496](https://github.com/laurigates/claude-plugins/issues/1496)) ([73429d4](https://github.com/laurigates/claude-plugins/commit/73429d4021969914dce60f0f09756759cc44e380))

## [1.11.0](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.10.1...health-plugin-v1.11.0) (2026-05-24)


### Features

* **hooks-plugin:** add SessionStart drift-nudge architecture ([#1401](https://github.com/laurigates/claude-plugins/issues/1401)) ([47815e2](https://github.com/laurigates/claude-plugins/commit/47815e2035923e9c714142597cd6ed4ad43e9f7e))

## [1.10.1](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.10.0...health-plugin-v1.10.1) (2026-05-19)


### Bug Fixes

* **health-plugin:** strip CRLF from jq output for Windows compatibility ([#1332](https://github.com/laurigates/claude-plugins/issues/1332)) ([d39b624](https://github.com/laurigates/claude-plugins/commit/d39b6244fa9f0a32a39f0da1f989580d7881d3e9))

## [1.10.0](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.9.3...health-plugin-v1.10.0) (2026-05-14)


### Features

* **health-plugin:** add --scope=runtime to audit ~/.claude.json bloat ([#1318](https://github.com/laurigates/claude-plugins/issues/1318)) ([0b6d36c](https://github.com/laurigates/claude-plugins/commit/0b6d36c8e20b3e28c4b51e854dd85015c71e0c44))

## [1.9.3](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.9.2...health-plugin-v1.9.3) (2026-05-14)


### Code Refactoring

* **health-plugin:** tighten skill descriptions for listing budget ([1905692](https://github.com/laurigates/claude-plugins/commit/19056926889d88a0ed4fdd2c3774383e5effb316))

## [1.9.2](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.9.1...health-plugin-v1.9.2) (2026-05-09)


### Bug Fixes

* **health-plugin:** match marketplace by source.repo, not local key ([#1288](https://github.com/laurigates/claude-plugins/issues/1288)) ([3dc40fb](https://github.com/laurigates/claude-plugins/commit/3dc40fbaf71fdff4969f8b7abad011ee734a624c))

## [1.9.1](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.9.0...health-plugin-v1.9.1) (2026-05-09)


### Documentation

* trim oversized SKILL.md descriptions across 41 plugins ([#1265](https://github.com/laurigates/claude-plugins/issues/1265)) ([e13d9f4](https://github.com/laurigates/claude-plugins/commit/e13d9f46a010559082c6d5eb61b0cb891843bf97))

## [1.9.0](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.8.0...health-plugin-v1.9.0) (2026-04-24)


### Features

* **health-plugin:** add skill-audit ([#1139](https://github.com/laurigates/claude-plugins/issues/1139)) ([79b68f1](https://github.com/laurigates/claude-plugins/commit/79b68f1b1cffea81fce29f64eb80d9ff7e236413))

## [1.8.0](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.7.0...health-plugin-v1.8.0) (2026-04-19)


### Features

* make skills discoverable by Claude's auto-invocation ([#1090](https://github.com/laurigates/claude-plugins/issues/1090)) ([cded1da](https://github.com/laurigates/claude-plugins/commit/cded1da1ebaf350cba1285b58ecadbbaa0eb01f6))

## [1.7.0](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.6.0...health-plugin-v1.7.0) (2026-04-16)


### Features

* **health-plugin:** refactor /health:check into scope-routed diagnostic command ([#1038](https://github.com/laurigates/claude-plugins/issues/1038)) ([4807628](https://github.com/laurigates/claude-plugins/commit/48076287178e243fb1b6589989730eba766ea241))

## [1.6.0](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.5.3...health-plugin-v1.6.0) (2026-04-15)


### Features

* **configure-plugin:** add /configure:repo driver, marketplace enrollment, stack-aware permissions ([#1036](https://github.com/laurigates/claude-plugins/issues/1036)) ([2952cea](https://github.com/laurigates/claude-plugins/commit/2952cea59db59c88a2c61d1d87da36598a3516a9))

## [1.5.3](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.5.2...health-plugin-v1.5.3) (2026-04-12)


### Code Refactoring

* **health-plugin:** extract health-plugins inline commands to standalone scripts ([#1022](https://github.com/laurigates/claude-plugins/issues/1022)) ([b18efb0](https://github.com/laurigates/claude-plugins/commit/b18efb01ca6f47591f054809dbf805e0daa5fcca)), closes [#984](https://github.com/laurigates/claude-plugins/issues/984)

## [1.5.2](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.5.1...health-plugin-v1.5.2) (2026-04-08)


### Bug Fixes

* **blueprint-plugin:** remove model field from skills and fix invocation syntax ([#1007](https://github.com/laurigates/claude-plugins/issues/1007)) ([42e1e5b](https://github.com/laurigates/claude-plugins/commit/42e1e5b6c73d43e5de4b27cdee16e316de44d4c0))

## [1.5.1](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.5.0...health-plugin-v1.5.1) (2026-03-30)


### Code Refactoring

* **health-plugin:** extract health-check inline commands to standalone scripts ([#988](https://github.com/laurigates/claude-plugins/issues/988)) ([66640b2](https://github.com/laurigates/claude-plugins/commit/66640b24993f12d039e8c7cea370abd0d2b12f86))

## [1.5.0](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.4.0...health-plugin-v1.5.0) (2026-03-19)


### Features

* sandbox security regression checks for home-dir and optional file access ([#957](https://github.com/laurigates/claude-plugins/issues/957)) ([b8f99e9](https://github.com/laurigates/claude-plugins/commit/b8f99e93513d1915db98a4aee32585245f3473a4))


### Bug Fixes

* **health-plugin:** remove context commands blocked by sandbox security ([b8f99e9](https://github.com/laurigates/claude-plugins/commit/b8f99e93513d1915db98a4aee32585245f3473a4))

## [1.4.0](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.3.2...health-plugin-v1.4.0) (2026-02-27)


### Features

* add metadata fields to skill definitions across all plugins ([#828](https://github.com/laurigates/claude-plugins/issues/828)) ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))
* add skill invocation control via user-invocable and disable-model-invocation frontmatter ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))

## [1.3.2](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.3.1...health-plugin-v1.3.2) (2026-02-25)


### Bug Fixes

* **skills:** add missing args field to 57 skills with argument-hint ([#812](https://github.com/laurigates/claude-plugins/issues/812)) ([f670423](https://github.com/laurigates/claude-plugins/commit/f670423777d3d0e4edf52a1594ad82efaa13793e)), closes [#805](https://github.com/laurigates/claude-plugins/issues/805)

## [1.3.1](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.3.0...health-plugin-v1.3.1) (2026-02-23)


### Bug Fixes

* remove 2&gt;/dev/null from context commands across all plugins ([#792](https://github.com/laurigates/claude-plugins/issues/792)) ([c72e67e](https://github.com/laurigates/claude-plugins/commit/c72e67ee37e809449f0e6282c48fac01363a59fd))

## [1.3.0](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.2.0...health-plugin-v1.3.0) (2026-02-18)


### Features

* introduce three-tier model palette (opus/sonnet/haiku) ([#709](https://github.com/laurigates/claude-plugins/issues/709)) ([2c1e9cc](https://github.com/laurigates/claude-plugins/commit/2c1e9ccff5d48c2b426beac5b3b38cd4576c79a0))

## [1.2.0](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.1.5...health-plugin-v1.2.0) (2026-02-16)


### Features

* **configure-plugin:** replace detect-secrets with gitleaks for secret scanning ([#668](https://github.com/laurigates/claude-plugins/issues/668)) ([3fc5bbc](https://github.com/laurigates/claude-plugins/commit/3fc5bbc2f8500f30160cc5dfeb5e3d1253ed0a54))

## [1.1.5](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.1.4...health-plugin-v1.1.5) (2026-02-12)


### Bug Fixes

* standardize skill name fields to kebab-case across all plugins ([72c0f83](https://github.com/laurigates/claude-plugins/commit/72c0f837a1b07004850c5906a30d619a79098f69))

## [1.1.4](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.1.3...health-plugin-v1.1.4) (2026-02-08)


### Bug Fixes

* update skill review dates to trigger release sync ([#489](https://github.com/laurigates/claude-plugins/issues/489)) ([ca20d06](https://github.com/laurigates/claude-plugins/commit/ca20d0667baaa31dfa805c7dc775a1828c515223))

## [1.1.3](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.1.2...health-plugin-v1.1.3) (2026-02-07)


### Bug Fixes

* **health-plugin:** replace jq context commands with test -f checks ([#480](https://github.com/laurigates/claude-plugins/issues/480)) ([24636d6](https://github.com/laurigates/claude-plugins/commit/24636d69acf1158cee151e647f126cf18c91661d))

## [1.1.2](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.1.1...health-plugin-v1.1.2) (2026-02-05)


### Bug Fixes

* **health-plugin:** remove blocked shell operators from context commands ([#409](https://github.com/laurigates/claude-plugins/issues/409)) ([3b85bbd](https://github.com/laurigates/claude-plugins/commit/3b85bbdbec166f6a5e30ab7afcf478a64be68546))

## [1.1.1](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.1.0...health-plugin-v1.1.1) (2026-02-05)


### Bug Fixes

* **health-plugin:** remove shell operators from context commands ([d908b24](https://github.com/laurigates/claude-plugins/commit/d908b24964e528901edd1d267043c62486c3be64))

## [1.1.0](https://github.com/laurigates/claude-plugins/compare/health-plugin-v1.0.0...health-plugin-v1.1.0) (2026-02-05)


### Features

* **health-plugin:** add /health:audit command for plugin relevance auditing ([#381](https://github.com/laurigates/claude-plugins/issues/381)) ([fa9bf80](https://github.com/laurigates/claude-plugins/commit/fa9bf8022c23bb03d2f4753989a4a00a6fbd7673))
