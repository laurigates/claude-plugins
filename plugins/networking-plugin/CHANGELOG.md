# Changelog

## [2.0.1](https://github.com/laurigates/claude-plugins/compare/networking-plugin-v2.0.0...networking-plugin-v2.0.1) (2027-01-02)


### Documentation

* **networking-plugin:** shorten network-diagnostics ([3477c56](https://github.com/laurigates/claude-plugins/commit/3477c561095a9ac7acedbb1ea40343ec26e8d89b)), refs [#3992](https://github.com/laurigates/claude-plugins/issues/3992)

## [2.0.0](https://github.com/laurigates/claude-plugins/compare/networking-plugin-v1.5.2...networking-plugin-v2.0.0) (2026-12-31)


### ⚠ BREAKING CHANGES

* **networking-plugin:** networking-plugin:interface-state is gone. Use the ip command.

### Features

* **networking-plugin:** remove the interface-state skill ([4907132](https://github.com/laurigates/claude-plugins/commit/490713276002b29f53ef277c0f9d8403790c7792))


### Documentation

* name alternatives without showing commands the skills cannot run ([076543e](https://github.com/laurigates/claude-plugins/commit/076543e518eb199af347358a2ca368cb41ef1717))

## [1.5.2](https://github.com/laurigates/claude-plugins/compare/networking-plugin-v1.5.1...networking-plugin-v1.5.2) (2026-12-24)


### Bug Fixes

* **networking-plugin:** compare a changed DHCP server with the last one used ([81dc544](https://github.com/laurigates/claude-plugins/commit/81dc544ee566164fe5ea9c2f29cfb1cc4d401409)), refs [#4112](https://github.com/laurigates/claude-plugins/issues/4112)
* **networking-plugin:** drop unused grants and document bandwhich on macOS ([e216aaf](https://github.com/laurigates/claude-plugins/commit/e216aaf4f9a3b3b4806f3b2621fb4adf3f885d63)), refs [#4112](https://github.com/laurigates/claude-plugins/issues/4112)
* **networking-plugin:** parse on stock macOS bash and explain the DHCP alarm ([3fad9d8](https://github.com/laurigates/claude-plugins/commit/3fad9d8eb8c333e10994e12a1e480c1828469f07)), refs [#4112](https://github.com/laurigates/claude-plugins/issues/4112)
* **networking-plugin:** report a changed DHCP server instead of a first run ([df96b70](https://github.com/laurigates/claude-plugins/commit/df96b70f3a9568d1affff0006c89dcbc00411906)), refs [#4112](https://github.com/laurigates/claude-plugins/issues/4112)
* **networking-plugin:** skip the speed history while a baseline is held ([cd21f18](https://github.com/laurigates/claude-plugins/commit/cd21f18092b83d7c3c9dbc822825c7afa76b8d4d)), refs [#4112](https://github.com/laurigates/claude-plugins/issues/4112)

## [1.5.1](https://github.com/laurigates/claude-plugins/compare/networking-plugin-v1.5.0...networking-plugin-v1.5.1) (2026-12-23)


### Bug Fixes

* **networking-plugin:** correct the plugin content against current docs ([e05b6f0](https://github.com/laurigates/claude-plugins/commit/e05b6f0679e1a1983b5bab9a52672a4b4f026ebd))

## [1.5.0](https://github.com/laurigates/claude-plugins/compare/networking-plugin-v1.4.5...networking-plugin-v1.5.0) (2026-12-18)


### Features

* **networking-plugin:** add network-health-check skill ([#4110](https://github.com/laurigates/claude-plugins/issues/4110)) ([72879e8](https://github.com/laurigates/claude-plugins/commit/72879e8f522776aa7b575dddbd0ec21b70fc642e))

## [1.4.5](https://github.com/laurigates/claude-plugins/compare/networking-plugin-v1.4.4...networking-plugin-v1.4.5) (2026-12-18)


### Bug Fixes

* **networking-plugin:** correct tool usage in the networking skills ([#4111](https://github.com/laurigates/claude-plugins/issues/4111)) ([1e6bfda](https://github.com/laurigates/claude-plugins/commit/1e6bfda8e72b879e46689dcb3c06cfcd5552b2c7))

## [1.4.4](https://github.com/laurigates/claude-plugins/compare/networking-plugin-v1.4.3...networking-plugin-v1.4.4) (2026-11-24)


### Bug Fixes

* **scripts:** check plugin README links and fix the 15 dead ones ([#3790](https://github.com/laurigates/claude-plugins/issues/3790)) ([2442b2d](https://github.com/laurigates/claude-plugins/commit/2442b2d3fcd0c03a08cb47d135a0ecd60c1da0d8))

## [1.4.3](https://github.com/laurigates/claude-plugins/compare/networking-plugin-v1.4.2...networking-plugin-v1.4.3) (2026-10-12)


### Bug Fixes

* **skills:** fix nine defects from the Haiku 5.5 re-evaluation ([#3057](https://github.com/laurigates/claude-plugins/issues/3057)) ([05ccdc1](https://github.com/laurigates/claude-plugins/commit/05ccdc1f98a55607a1c4ee334310b9283ae65b8a)), closes [#3018](https://github.com/laurigates/claude-plugins/issues/3018)

## [1.4.2](https://github.com/laurigates/claude-plugins/compare/networking-plugin-v1.4.1...networking-plugin-v1.4.2) (2026-10-07)


### Bug Fixes

* **skills:** point at anchors, not directions — ratchet + reference-file guard ([#2941](https://github.com/laurigates/claude-plugins/issues/2941)) ([47b65fa](https://github.com/laurigates/claude-plugins/commit/47b65faf0fd141ca5dff9cf435717196e385b115))

## [1.4.1](https://github.com/laurigates/claude-plugins/compare/networking-plugin-v1.4.0...networking-plugin-v1.4.1) (2026-10-07)


### Code Refactoring

* **skills:** move reference material out of oversized SKILL.md bodies ([#2922](https://github.com/laurigates/claude-plugins/issues/2922)) ([79fd4ae](https://github.com/laurigates/claude-plugins/commit/79fd4ae75f7c9260a71e92b6ecf16e0a735eed6f))

## [1.4.0](https://github.com/laurigates/claude-plugins/compare/networking-plugin-v1.3.5...networking-plugin-v1.4.0) (2026-07-12)


### Features

* **networking-plugin:** add interface-state skill for iproute2 (ip) ([#2044](https://github.com/laurigates/claude-plugins/issues/2044)) ([ddb31be](https://github.com/laurigates/claude-plugins/commit/ddb31be42ca6f51339162e25ef4cb57d37ae6a5f))

## [1.3.5](https://github.com/laurigates/claude-plugins/compare/networking-plugin-v1.3.4...networking-plugin-v1.3.5) (2026-06-13)


### Bug Fixes

* **skills:** rename 45 skill.md files to canonical SKILL.md ([#1608](https://github.com/laurigates/claude-plugins/issues/1608)) ([786b701](https://github.com/laurigates/claude-plugins/commit/786b701ee78134e31251f8c69dc58c34e4ccbb14))

## [1.3.4](https://github.com/laurigates/claude-plugins/compare/networking-plugin-v1.3.3...networking-plugin-v1.3.4) (2026-05-14)


### Code Refactoring

* **networking-plugin:** tighten skill descriptions for listing budget ([c5a508d](https://github.com/laurigates/claude-plugins/commit/c5a508d470d52aced620afced1b745ed22d5cc58))

## [1.3.3](https://github.com/laurigates/claude-plugins/compare/networking-plugin-v1.3.2...networking-plugin-v1.3.3) (2026-05-09)


### Documentation

* trim oversized SKILL.md descriptions across 41 plugins ([#1265](https://github.com/laurigates/claude-plugins/issues/1265)) ([e13d9f4](https://github.com/laurigates/claude-plugins/commit/e13d9f46a010559082c6d5eb61b0cb891843bf97))

## [1.3.2](https://github.com/laurigates/claude-plugins/compare/networking-plugin-v1.3.1...networking-plugin-v1.3.2) (2026-04-25)


### Documentation

* **networking-plugin:** standardise When to Use tables ([#1159](https://github.com/laurigates/claude-plugins/issues/1159)) ([106370a](https://github.com/laurigates/claude-plugins/commit/106370a6d2158e11603e2735069cdab9e307446c)), closes [#1156](https://github.com/laurigates/claude-plugins/issues/1156)

## [1.3.1](https://github.com/laurigates/claude-plugins/compare/networking-plugin-v1.3.0...networking-plugin-v1.3.1) (2026-04-08)


### Bug Fixes

* **blueprint-plugin:** remove model field from skills and fix invocation syntax ([#1007](https://github.com/laurigates/claude-plugins/issues/1007)) ([42e1e5b](https://github.com/laurigates/claude-plugins/commit/42e1e5b6c73d43e5de4b27cdee16e316de44d4c0))

## [1.3.0](https://github.com/laurigates/claude-plugins/compare/networking-plugin-v1.2.2...networking-plugin-v1.3.0) (2026-02-27)


### Features

* add metadata fields to skill definitions across all plugins ([#828](https://github.com/laurigates/claude-plugins/issues/828)) ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))
* add skill invocation control via user-invocable and disable-model-invocation frontmatter ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))

## [1.2.2](https://github.com/laurigates/claude-plugins/compare/networking-plugin-v1.2.1...networking-plugin-v1.2.2) (2026-02-12)


### Bug Fixes

* standardize skill name fields to kebab-case across all plugins ([72c0f83](https://github.com/laurigates/claude-plugins/commit/72c0f837a1b07004850c5906a30d619a79098f69))

## [1.2.1](https://github.com/laurigates/claude-plugins/compare/networking-plugin-v1.2.0...networking-plugin-v1.2.1) (2026-02-01)


### Bug Fixes

* enforce granular Bash permissions across all plugins ([#267](https://github.com/laurigates/claude-plugins/issues/267)) ([afeb507](https://github.com/laurigates/claude-plugins/commit/afeb50754838c2923807c8f2a248b3798fd4281c))

## [1.2.0](https://github.com/laurigates/claude-plugins/compare/networking-plugin-v1.1.0...networking-plugin-v1.2.0) (2026-01-23)


### Features

* add model specification to all skills and commands ([#131](https://github.com/laurigates/claude-plugins/issues/131)) ([81f2961](https://github.com/laurigates/claude-plugins/commit/81f296155b50864b8b1687b9eb18a9c2cbb08791))

## [1.1.0](https://github.com/laurigates/claude-plugins/compare/networking-plugin-v1.0.0...networking-plugin-v1.1.0) (2026-01-01)


### Features

* **networking-plugin:** add network discovery and analysis skills ([4a3ad64](https://github.com/laurigates/claude-plugins/commit/4a3ad64896b49a8d8ae3b3a1c2f60d964832a11c))
