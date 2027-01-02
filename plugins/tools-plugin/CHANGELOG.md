# Changelog

## [4.0.1](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v4.0.0...tools-plugin-v4.0.1) (2027-01-02)


### Documentation

* shorten two skill descriptions to 200 characters ([52666c7](https://github.com/laurigates/claude-plugins/commit/52666c716619405dc65add2ade679f799337cfa0)), refs [#3992](https://github.com/laurigates/claude-plugins/issues/3992)
* **tools-plugin:** shorten zsh-gotchas ([e6c044d](https://github.com/laurigates/claude-plugins/commit/e6c044d3bd34d237e27c9cdd08047b5bfe01f390)), refs [#3992](https://github.com/laurigates/claude-plugins/issues/3992)

## [4.0.0](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v3.0.0...tools-plugin-v4.0.0) (2026-12-31)


### ⚠ BREAKING CHANGES

* **tools-plugin:** tools-plugin:imagemagick-conversion is gone. Use magick directly.

### Features

* **tools-plugin:** remove the imagemagick-conversion skill ([638b07c](https://github.com/laurigates/claude-plugins/commit/638b07ceb29cda136a5cad8280aae0cd25ddc047))


### Documentation

* **rules:** separate a documented trap from public knowledge ([9390f51](https://github.com/laurigates/claude-plugins/commit/9390f514a9f9951617244d04ad1449926ec2e014)), refs [#2144](https://github.com/laurigates/claude-plugins/issues/2144)

## [3.0.0](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.19.3...tools-plugin-v3.0.0) (2026-12-30)


### ⚠ BREAKING CHANGES

* **tools-plugin:** tools-plugin:jq-json-processing is gone. Use jq directly, or

### Features

* **tools-plugin:** remove the jq-json-processing skill ([51e7b17](https://github.com/laurigates/claude-plugins/commit/51e7b17e44e1e6c210567a1f6de860450faad910)), refs [#2144](https://github.com/laurigates/claude-plugins/issues/2144)

## [2.19.3](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.19.2...tools-plugin-v2.19.3) (2026-12-27)


### Bug Fixes

* **evaluate-plugin:** make the script cases ask for a file on disk ([c63b63b](https://github.com/laurigates/claude-plugins/commit/c63b63b94e135a313cfae522d4681035a593d6c0)), refs [#2144](https://github.com/laurigates/claude-plugins/issues/2144)

## [2.19.2](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.19.1...tools-plugin-v2.19.2) (2026-12-26)


### Bug Fixes

* **evaluate-plugin:** correct the model comparison and record its result ([#4254](https://github.com/laurigates/claude-plugins/issues/4254)) ([1173771](https://github.com/laurigates/claude-plugins/commit/1173771bd754dad9435d9894644d71c1f737d93b))

## [2.19.1](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.19.0...tools-plugin-v2.19.1) (2026-12-24)


### Bug Fixes

* **skills:** stop 34 skills failing to load, and report exec-capable grants ([#4225](https://github.com/laurigates/claude-plugins/issues/4225)) ([5533a8a](https://github.com/laurigates/claude-plugins/commit/5533a8a703338780a47ee6f5d2ff534d80d83823))

## [2.19.0](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.18.3...tools-plugin-v2.19.0) (2026-12-23)


### Features

* **tools-plugin:** Claude can start generate-image, social preview uses it ([088e84a](https://github.com/laurigates/claude-plugins/commit/088e84ab66466f8dc17d00c28b7b138cc80daacb)), closes [#3800](https://github.com/laurigates/claude-plugins/issues/3800)


### Bug Fixes

* **tools-plugin:** FORCE_COLOR=0 no longer turns colour on in the styling snippet ([f5d0933](https://github.com/laurigates/claude-plugins/commit/f5d0933b2c5a17939d6972488a282a1457ede7fb)), closes [#4175](https://github.com/laurigates/claude-plugins/issues/4175)

## [2.18.3](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.18.2...tools-plugin-v2.18.3) (2026-12-23)


### Bug Fixes

* **tools-plugin:** correct the plugin content against current docs ([b35b92c](https://github.com/laurigates/claude-plugins/commit/b35b92c3bea548abebd42ba28db6d40b2af1c8ed))

## [2.18.2](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.18.1...tools-plugin-v2.18.2) (2026-12-22)


### Bug Fixes

* **tools-plugin:** correct ripgrep type names, case and hidden-file flags ([ffaa2db](https://github.com/laurigates/claude-plugins/commit/ffaa2db59b91ea748d232171da87b04d37a1f381)), closes [#2738](https://github.com/laurigates/claude-plugins/issues/2738)
* **tools-plugin:** drop the npm just-mcp config and correct just functions ([a1d4f91](https://github.com/laurigates/claude-plugins/commit/a1d4f91205b3527b5c78887a55f0d1e3538c5e62)), closes [#2738](https://github.com/laurigates/claude-plugins/issues/2738)
* **tools-plugin:** separate jq-only syntax from yq v4 expressions ([33a09e7](https://github.com/laurigates/claude-plugins/commit/33a09e765c354a36e42bd76675c7034a42cb17ba)), closes [#2738](https://github.com/laurigates/claude-plugins/issues/2738)

## [2.18.1](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.18.0...tools-plugin-v2.18.1) (2026-12-14)


### Bug Fixes

* **tools-plugin:** align justfile-expert templates with configure-justfile ([baeeeac](https://github.com/laurigates/claude-plugins/commit/baeeeac24ad0d9f985cbf17083c14e2495bbe68e))

## [2.18.0](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.17.3...tools-plugin-v2.18.0) (2026-12-08)


### Features

* **scripts:** gate skill grants on --check and runner wildcards, bundle generate-image script ([#4009](https://github.com/laurigates/claude-plugins/issues/4009)) ([fd85a19](https://github.com/laurigates/claude-plugins/commit/fd85a192d387d6a1434bd4fe442d27af25d1a5c3))

## [2.17.3](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.17.2...tools-plugin-v2.17.3) (2026-12-03)


### Bug Fixes

* **configure-plugin:** correct four detector and loader false results seen on a Django repo ([f97f0c9](https://github.com/laurigates/claude-plugins/commit/f97f0c9b2775220e7d56ec6abad227c8347b1093)), closes [#3873](https://github.com/laurigates/claude-plugins/issues/3873)


### Documentation

* **tools-plugin:** add extendedglob ^ negation to zsh-gotchas ([c4c0c4f](https://github.com/laurigates/claude-plugins/commit/c4c0c4fbee71cf2e47deee7ae8514703977ac06e)), closes [#3859](https://github.com/laurigates/claude-plugins/issues/3859)

## [2.17.2](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.17.1...tools-plugin-v2.17.2) (2026-12-03)


### Bug Fixes

* **skills:** unpin model-loaded sonnet skills, set effort on the rest ([dd535dc](https://github.com/laurigates/claude-plugins/commit/dd535dc43d4bf07572e8a0756b6d1585f9b133fd)), closes [#3957](https://github.com/laurigates/claude-plugins/issues/3957)

## [2.17.1](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.17.0...tools-plugin-v2.17.1) (2026-12-02)


### Bug Fixes

* **tools-plugin:** clear ambient colour variables in terminal-output-styling tests ([#3960](https://github.com/laurigates/claude-plugins/issues/3960)) ([afb634f](https://github.com/laurigates/claude-plugins/commit/afb634fb1d76fb3a202d73075c6a12233a6ca1f3)), closes [#3929](https://github.com/laurigates/claude-plugins/issues/3929)

## [2.17.0](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.16.4...tools-plugin-v2.17.0) (2026-11-30)


### Features

* **tools-plugin:** add terminal-output-styling skill ([#3927](https://github.com/laurigates/claude-plugins/issues/3927)) ([c95f7aa](https://github.com/laurigates/claude-plugins/commit/c95f7aadca066d31e94b62a5c28449f7fe401970))

## [2.16.4](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.16.3...tools-plugin-v2.16.4) (2026-11-29)


### Code Refactoring

* **git-plugin:** move misplaced GitHub skills between git and actions plugins ([#3899](https://github.com/laurigates/claude-plugins/issues/3899)) ([71a33ca](https://github.com/laurigates/claude-plugins/commit/71a33cad09774727a29fa98c154e6c1618351984))

## [2.16.3](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.16.2...tools-plugin-v2.16.3) (2026-11-26)


### Documentation

* inject workstation secrets per command instead of exporting them ([#3862](https://github.com/laurigates/claude-plugins/issues/3862)) ([30f6b89](https://github.com/laurigates/claude-plugins/commit/30f6b89ebef673a90b0316d0429d6279c5296834))

## [2.16.2](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.16.1...tools-plugin-v2.16.2) (2026-11-16)


### Bug Fixes

* **repo:** narrow the bare Bash grant in 221 skills and lint full-shell grants ([#3670](https://github.com/laurigates/claude-plugins/issues/3670)) ([bc95ec9](https://github.com/laurigates/claude-plugins/commit/bc95ec96842b386f5c0ce2ff3e105fd5189c97b1))

## [2.16.1](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.16.0...tools-plugin-v2.16.1) (2026-11-13)


### Bug Fixes

* **tools-plugin:** prescribe capture-then-grep for pipefail membership tests ([#3635](https://github.com/laurigates/claude-plugins/issues/3635)) ([d6f3bb4](https://github.com/laurigates/claude-plugins/commit/d6f3bb472844fc630c73e3c2616848cff89d28b8))

## [2.16.0](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.15.1...tools-plugin-v2.16.0) (2026-11-12)


### Features

* **tools-plugin:** add the bare-declaration gotcha to zsh-gotchas ([0a18e5e](https://github.com/laurigates/claude-plugins/commit/0a18e5e27325ae8a244839366188233010b2e456))

## [2.15.1](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.15.0...tools-plugin-v2.15.1) (2026-11-03)


### Bug Fixes

* **adapters:** mirror the session-end offer text [#3371](https://github.com/laurigates/claude-plugins/issues/3371) changed in the pi nudge ([fbaf9b8](https://github.com/laurigates/claude-plugins/commit/fbaf9b82c553bfc705ffb5536cdc65ec5be5a29b))

## [2.15.0](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.14.0...tools-plugin-v2.15.0) (2026-10-24)


### Features

* **tools-plugin:** zsh-gotchas covers commands sent over ssh to a zsh login shell ([#3184](https://github.com/laurigates/claude-plugins/issues/3184)) ([c107f54](https://github.com/laurigates/claude-plugins/commit/c107f54689f467a6e431e5f1582e9b1b781e3269))

## [2.14.0](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.13.6...tools-plugin-v2.14.0) (2026-10-24)


### Features

* **tools-plugin:** add apptainer skill ([#3182](https://github.com/laurigates/claude-plugins/issues/3182)) ([2b5a4c8](https://github.com/laurigates/claude-plugins/commit/2b5a4c8a9220aa8e81f450ad77d164e5b37078cd))

## [2.13.6](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.13.5...tools-plugin-v2.13.6) (2026-10-14)


### Bug Fixes

* **tools-plugin:** use source_directory() for module-relative paths in justfile-expert ([#3068](https://github.com/laurigates/claude-plugins/issues/3068)) ([8f04011](https://github.com/laurigates/claude-plugins/commit/8f04011c820299a8afd374efb522a8131a0e4ec7))

## [2.13.5](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.13.4...tools-plugin-v2.13.5) (2026-10-12)


### Bug Fixes

* **skills:** fix nine defects from the Haiku 5.5 re-evaluation ([#3057](https://github.com/laurigates/claude-plugins/issues/3057)) ([05ccdc1](https://github.com/laurigates/claude-plugins/commit/05ccdc1f98a55607a1c4ee334310b9283ae65b8a)), closes [#3018](https://github.com/laurigates/claude-plugins/issues/3018)

## [2.13.4](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.13.3...tools-plugin-v2.13.4) (2026-10-10)


### Bug Fixes

* **tools-plugin:** port recipe-help's scope fixes from the lab copy ([#3012](https://github.com/laurigates/claude-plugins/issues/3012)) ([c3fb9e0](https://github.com/laurigates/claude-plugins/commit/c3fb9e02ebeaf434273bc397e6a8d6556f42ce14))


### Performance

* **skills:** allow Haiku 5.5 within measured limits and run mechanical skills on it ([#3019](https://github.com/laurigates/claude-plugins/issues/3019)) ([21a20f2](https://github.com/laurigates/claude-plugins/commit/21a20f2c8157bdc22ed9ed2d9fb608c9d9136230))


### Documentation

* **skills:** point Context-block references at the Context anchor and lower the positional baseline ([#2973](https://github.com/laurigates/claude-plugins/issues/2973)) ([921b3be](https://github.com/laurigates/claude-plugins/commit/921b3be483a0e8f5cc709dc0369eb659b599bbeb))

## [2.13.3](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.13.2...tools-plugin-v2.13.3) (2026-10-10)


### Bug Fixes

* **scripts:** sweep printf|echo "$var" | grep -q from every pipefail suite and widen lint Check 6 ([#2996](https://github.com/laurigates/claude-plugins/issues/2996)) ([32f124d](https://github.com/laurigates/claude-plugins/commit/32f124d41f428967305ef6beb564fd8ebc1f3279))

## [2.13.2](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.13.1...tools-plugin-v2.13.2) (2026-10-07)


### Bug Fixes

* **skills:** resolve slash commands and read references/ sidecars in content guards ([#2945](https://github.com/laurigates/claude-plugins/issues/2945)) ([3057350](https://github.com/laurigates/claude-plugins/commit/305735016549ce5c66f5b4b9803c61bfec46ec75))

## [2.13.1](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.13.0...tools-plugin-v2.13.1) (2026-10-07)


### Bug Fixes

* **skills:** correct sixteen content defects from the split sweep ([#2940](https://github.com/laurigates/claude-plugins/issues/2940)) ([9008c65](https://github.com/laurigates/claude-plugins/commit/9008c6586c27af680b6ee2afe2e238adbe1b2b00))

## [2.13.0](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.12.2...tools-plugin-v2.13.0) (2026-10-07)


### Features

* **agent-patterns-plugin:** catalogue the two search negatives that produced a false "does not exist" ([#2508](https://github.com/laurigates/claude-plugins/issues/2508)) ([cca7f59](https://github.com/laurigates/claude-plugins/commit/cca7f59ee3c3b2d21f6371bfa2d19e6663fa9cd6))
* **tools-plugin:** add zsh-gotchas skill ([#2709](https://github.com/laurigates/claude-plugins/issues/2709)) ([96bb075](https://github.com/laurigates/claude-plugins/commit/96bb075500cbb87b92bd1d57de180ecd2aed6122))
* **tools-plugin:** document what `just --list` renders, and a tool that reads it ([#2616](https://github.com/laurigates/claude-plugins/issues/2616)) ([936c2c8](https://github.com/laurigates/claude-plugins/commit/936c2c82c55873661b83aa32b33d45e3c7c21c39))


### Bug Fixes

* **ci:** restore four scheduled-audit signals that were reporting nothing, or nonsense ([#2576](https://github.com/laurigates/claude-plugins/issues/2576)) ([de4337c](https://github.com/laurigates/claude-plugins/commit/de4337c7776ba7531cbe923fe016df78ef9b7e8c))
* **code-quality-plugin:** replace unrendered template conditionals with a detection step and lookup table ([#2289](https://github.com/laurigates/claude-plugins/issues/2289)) ([a743cff](https://github.com/laurigates/claude-plugins/commit/a743cff9fc9a1650218a5d357937e5f90149435f)), closes [#2265](https://github.com/laurigates/claude-plugins/issues/2265)
* **tools-plugin:** resolve or name a non-literal `help=` instead of dropping it ([#2620](https://github.com/laurigates/claude-plugins/issues/2620)) ([d6d2607](https://github.com/laurigates/claude-plugins/commit/d6d2607281da794e5fae91e0d9ea18ca30aa507c))


### Code Refactoring

* **skills:** move reference material out of oversized SKILL.md bodies ([#2919](https://github.com/laurigates/claude-plugins/issues/2919)) ([765f0a9](https://github.com/laurigates/claude-plugins/commit/765f0a99487f222a1b5ea18f0fa5f001b2d435b4))
* **tools-plugin:** apply the demoted body-section mandates ([#2397](https://github.com/laurigates/claude-plugins/issues/2397)) ([04ffb23](https://github.com/laurigates/claude-plugins/commit/04ffb2378533a52544deb64615edb3560d456a1d)), closes [#2141](https://github.com/laurigates/claude-plugins/issues/2141)


### Documentation

* **tools-plugin:** warn about pipefail with readers that exit early in shell-expert ([#2812](https://github.com/laurigates/claude-plugins/issues/2812)) ([3920a6e](https://github.com/laurigates/claude-plugins/commit/3920a6e9fdf01a2a8c7fc5939558d5d0313a7fb6))
* **tools-plugin:** warn that bare hf download fetches the whole repo ([#2414](https://github.com/laurigates/claude-plugins/issues/2414)) ([4b01453](https://github.com/laurigates/claude-plugins/commit/4b014534f27f0fe8ce607a09c201123894256b40)), closes [#2409](https://github.com/laurigates/claude-plugins/issues/2409)
* **tools-plugin:** warn that just's {{...}} interpolates unquoted ([#2264](https://github.com/laurigates/claude-plugins/issues/2264)) ([6ae573a](https://github.com/laurigates/claude-plugins/commit/6ae573a1747ae42db6dd36cad2d586bea87d6610))

## [2.12.2](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.12.1...tools-plugin-v2.12.2) (2026-10-07)


### Code Refactoring

* **skills:** move reference material out of oversized SKILL.md bodies ([#2919](https://github.com/laurigates/claude-plugins/issues/2919)) ([765f0a9](https://github.com/laurigates/claude-plugins/commit/765f0a99487f222a1b5ea18f0fa5f001b2d435b4))

## [2.12.1](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.12.0...tools-plugin-v2.12.1) (2026-09-24)


### Documentation

* **tools-plugin:** warn about pipefail with readers that exit early in shell-expert ([#2812](https://github.com/laurigates/claude-plugins/issues/2812)) ([3920a6e](https://github.com/laurigates/claude-plugins/commit/3920a6e9fdf01a2a8c7fc5939558d5d0313a7fb6))

## [2.12.0](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.11.1...tools-plugin-v2.12.0) (2026-09-21)


### Features

* **tools-plugin:** add zsh-gotchas skill ([#2709](https://github.com/laurigates/claude-plugins/issues/2709)) ([96bb075](https://github.com/laurigates/claude-plugins/commit/96bb075500cbb87b92bd1d57de180ecd2aed6122))

## [2.11.1](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.11.0...tools-plugin-v2.11.1) (2026-09-06)


### Bug Fixes

* **tools-plugin:** resolve or name a non-literal `help=` instead of dropping it ([#2620](https://github.com/laurigates/claude-plugins/issues/2620)) ([d6d2607](https://github.com/laurigates/claude-plugins/commit/d6d2607281da794e5fae91e0d9ea18ca30aa507c))

## [2.11.0](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.10.1...tools-plugin-v2.11.0) (2026-09-06)


### Features

* **tools-plugin:** document what `just --list` renders, and a tool that reads it ([#2616](https://github.com/laurigates/claude-plugins/issues/2616)) ([936c2c8](https://github.com/laurigates/claude-plugins/commit/936c2c82c55873661b83aa32b33d45e3c7c21c39))

## [2.10.1](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.10.0...tools-plugin-v2.10.1) (2026-09-03)


### Bug Fixes

* **ci:** restore four scheduled-audit signals that were reporting nothing, or nonsense ([#2576](https://github.com/laurigates/claude-plugins/issues/2576)) ([de4337c](https://github.com/laurigates/claude-plugins/commit/de4337c7776ba7531cbe923fe016df78ef9b7e8c))

## [2.10.0](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.9.6...tools-plugin-v2.10.0) (2026-08-26)


### Features

* **agent-patterns-plugin:** catalogue the two search negatives that produced a false "does not exist" ([#2508](https://github.com/laurigates/claude-plugins/issues/2508)) ([cca7f59](https://github.com/laurigates/claude-plugins/commit/cca7f59ee3c3b2d21f6371bfa2d19e6663fa9cd6))

## [2.9.6](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.9.5...tools-plugin-v2.9.6) (2026-08-16)


### Documentation

* **tools-plugin:** warn that bare hf download fetches the whole repo ([#2414](https://github.com/laurigates/claude-plugins/issues/2414)) ([4b01453](https://github.com/laurigates/claude-plugins/commit/4b014534f27f0fe8ce607a09c201123894256b40)), closes [#2409](https://github.com/laurigates/claude-plugins/issues/2409)

## [2.9.5](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.9.4...tools-plugin-v2.9.5) (2026-08-15)


### Code Refactoring

* **tools-plugin:** apply the demoted body-section mandates ([#2397](https://github.com/laurigates/claude-plugins/issues/2397)) ([04ffb23](https://github.com/laurigates/claude-plugins/commit/04ffb2378533a52544deb64615edb3560d456a1d)), closes [#2141](https://github.com/laurigates/claude-plugins/issues/2141)

## [2.9.4](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.9.3...tools-plugin-v2.9.4) (2026-08-07)


### Bug Fixes

* **code-quality-plugin:** replace unrendered template conditionals with a detection step and lookup table ([#2289](https://github.com/laurigates/claude-plugins/issues/2289)) ([a743cff](https://github.com/laurigates/claude-plugins/commit/a743cff9fc9a1650218a5d357937e5f90149435f)), closes [#2265](https://github.com/laurigates/claude-plugins/issues/2265)

## [2.9.3](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.9.2...tools-plugin-v2.9.3) (2026-08-03)


### Documentation

* **tools-plugin:** warn that just's {{...}} interpolates unquoted ([#2264](https://github.com/laurigates/claude-plugins/issues/2264)) ([6ae573a](https://github.com/laurigates/claude-plugins/commit/6ae573a1747ae42db6dd36cad2d586bea87d6610))

## [2.9.2](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.9.1...tools-plugin-v2.9.2) (2026-07-18)


### Documentation

* **tools-plugin:** justfile shared-import + module parameter gotcha ([#2110](https://github.com/laurigates/claude-plugins/issues/2110)) ([74c0b95](https://github.com/laurigates/claude-plugins/commit/74c0b958cda5a31fa2fe71cdea9cf58f27b4e4dd))

## [2.9.1](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.9.0...tools-plugin-v2.9.1) (2026-07-18)


### Bug Fixes

* **tools-plugin:** correct d2-config keys in d2-diagrams in-file config example ([#2102](https://github.com/laurigates/claude-plugins/issues/2102)) ([e7444f7](https://github.com/laurigates/claude-plugins/commit/e7444f7b07e0ba6e5aefa4ad9fba64a2fe458afa))

## [2.9.0](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.8.5...tools-plugin-v2.9.0) (2026-07-05)


### Features

* **tools-plugin:** add hf-downloads skill ([#1982](https://github.com/laurigates/claude-plugins/issues/1982)) ([bdfe0e2](https://github.com/laurigates/claude-plugins/commit/bdfe0e211213bf2ed850da4f196b50259d0e01e8))

## [2.8.5](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.8.4...tools-plugin-v2.8.5) (2026-06-13)


### Bug Fixes

* **skills:** rename 45 skill.md files to canonical SKILL.md ([#1608](https://github.com/laurigates/claude-plugins/issues/1608)) ([786b701](https://github.com/laurigates/claude-plugins/commit/786b701ee78134e31251f8c69dc58c34e4ccbb14))

## [2.8.4](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.8.3...tools-plugin-v2.8.4) (2026-06-04)


### Documentation

* add session-plugin workflow design, diagram, and project-plugin audit ([#1505](https://github.com/laurigates/claude-plugins/issues/1505)) ([f5dd11b](https://github.com/laurigates/claude-plugins/commit/f5dd11bca36fb3619aa2981b1a24618424067579))

## [2.8.3](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.8.2...tools-plugin-v2.8.3) (2026-05-14)


### Code Refactoring

* **tools-plugin:** tighten skill descriptions for listing budget ([c1e7ffd](https://github.com/laurigates/claude-plugins/commit/c1e7ffdd6a421abe2e61f158a20a29b5ec4d457c))

## [2.8.2](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.8.1...tools-plugin-v2.8.2) (2026-05-09)


### Documentation

* trim oversized SKILL.md descriptions across 41 plugins ([#1265](https://github.com/laurigates/claude-plugins/issues/1265)) ([e13d9f4](https://github.com/laurigates/claude-plugins/commit/e13d9f46a010559082c6d5eb61b0cb891843bf97))

## [2.8.1](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.8.0...tools-plugin-v2.8.1) (2026-05-06)


### Bug Fixes

* **plugins:** quote args/argument-hint values to fix skill autocomplete ([#1254](https://github.com/laurigates/claude-plugins/issues/1254)) ([1874cff](https://github.com/laurigates/claude-plugins/commit/1874cfff8b724819bea6d9604b654cadf10b8038))

## [2.8.0](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.7.2...tools-plugin-v2.8.0) (2026-05-04)


### Features

* **rules:** re-enable model: parameter for skills at the extremes ([#1232](https://github.com/laurigates/claude-plugins/issues/1232)) ([5abba3a](https://github.com/laurigates/claude-plugins/commit/5abba3aa13a9b7574e6a7aadd1a9dd7ca4dea812))

## [2.7.2](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.7.1...tools-plugin-v2.7.2) (2026-04-25)


### Bug Fixes

* **skills:** convert When to Use sections to required table format ([#1192](https://github.com/laurigates/claude-plugins/issues/1192)) ([4a52cb4](https://github.com/laurigates/claude-plugins/commit/4a52cb4f5cbc459e5df78d361891a91bbe1496ec))

## [2.7.1](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.7.0...tools-plugin-v2.7.1) (2026-04-25)


### Documentation

* **tools-plugin:** standardise When to Use tables ([#1168](https://github.com/laurigates/claude-plugins/issues/1168)) ([9fe92d9](https://github.com/laurigates/claude-plugins/commit/9fe92d94e152f4a04cad2096f705eb8191e06ecf)), closes [#1156](https://github.com/laurigates/claude-plugins/issues/1156)

## [2.7.0](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.6.0...tools-plugin-v2.7.0) (2026-04-24)


### Features

* **tools-plugin:** add cli-smoke-recipes skill ([#1137](https://github.com/laurigates/claude-plugins/issues/1137)) ([ce5b70c](https://github.com/laurigates/claude-plugins/commit/ce5b70c3326bb4fe6e9b32ba46a9bdd5ba7e73df))

## [2.6.0](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.5.1...tools-plugin-v2.6.0) (2026-04-19)


### Features

* make skills discoverable by Claude's auto-invocation ([#1090](https://github.com/laurigates/claude-plugins/issues/1090)) ([cded1da](https://github.com/laurigates/claude-plugins/commit/cded1da1ebaf350cba1285b58ecadbbaa0eb01f6))

## [2.5.1](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.5.0...tools-plugin-v2.5.1) (2026-04-08)


### Bug Fixes

* **blueprint-plugin:** remove model field from skills and fix invocation syntax ([#1007](https://github.com/laurigates/claude-plugins/issues/1007)) ([42e1e5b](https://github.com/laurigates/claude-plugins/commit/42e1e5b6c73d43e5de4b27cdee16e316de44d4c0))

## [2.5.0](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.4.8...tools-plugin-v2.5.0) (2026-02-27)


### Features

* add metadata fields to skill definitions across all plugins ([#828](https://github.com/laurigates/claude-plugins/issues/828)) ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))
* add skill invocation control via user-invocable and disable-model-invocation frontmatter ([59b3d1f](https://github.com/laurigates/claude-plugins/commit/59b3d1fadd8fd888f95ced8b071fb66cf6f9c825))

## [2.4.8](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.4.7...tools-plugin-v2.4.8) (2026-02-25)


### Bug Fixes

* **skills:** add missing args field to 57 skills with argument-hint ([#812](https://github.com/laurigates/claude-plugins/issues/812)) ([f670423](https://github.com/laurigates/claude-plugins/commit/f670423777d3d0e4edf52a1594ad82efaa13793e)), closes [#805](https://github.com/laurigates/claude-plugins/issues/805)

## [2.4.7](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.4.6...tools-plugin-v2.4.7) (2026-02-15)


### Bug Fixes

* remove pipe/ls operators from context commands and add CI linting ([#653](https://github.com/laurigates/claude-plugins/issues/653)) ([7a01eef](https://github.com/laurigates/claude-plugins/commit/7a01eef21495ed6243277fbaa88082b7ecabc793))

## [2.4.6](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.4.5...tools-plugin-v2.4.6) (2026-02-14)


### Code Refactoring

* extract detailed content to REFERENCE.md files ([#605](https://github.com/laurigates/claude-plugins/issues/605)) ([7efbd83](https://github.com/laurigates/claude-plugins/commit/7efbd83b9a2b1ef67be702206396ba6d8102684d))

## [2.4.5](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.4.4...tools-plugin-v2.4.5) (2026-02-12)


### Bug Fixes

* standardize skill name fields to kebab-case across all plugins ([72c0f83](https://github.com/laurigates/claude-plugins/commit/72c0f837a1b07004850c5906a30d619a79098f69))

## [2.4.4](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.4.3...tools-plugin-v2.4.4) (2026-02-09)


### Code Refactoring

* reframe negative guidance as positive guidance across skills ([7e755ee](https://github.com/laurigates/claude-plugins/commit/7e755ee1c32c39c124f3204a0d0a8d1d770e1573))

## [2.4.3](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.4.2...tools-plugin-v2.4.3) (2026-02-08)


### Bug Fixes

* update skill review dates to trigger release sync ([#489](https://github.com/laurigates/claude-plugins/issues/489)) ([ca20d06](https://github.com/laurigates/claude-plugins/commit/ca20d0667baaa31dfa805c7dc775a1828c515223))

## [2.4.2](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.4.1...tools-plugin-v2.4.2) (2026-02-06)


### Bug Fixes

* **frontmatter:** resolve 83 validation errors across 75 files ([#434](https://github.com/laurigates/claude-plugins/issues/434)) ([5beb75e](https://github.com/laurigates/claude-plugins/commit/5beb75ed4b2cb0431d060bd7102903495c03c6c5))

## [2.4.1](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.4.0...tools-plugin-v2.4.1) (2026-02-06)


### Documentation

* **git-plugin:** document PR check watching workflow ([24116de](https://github.com/laurigates/claude-plugins/commit/24116de12541b7af7677d5e1ed195628bf4599eb))
* improve skill documentation with decision guides and references ([#426](https://github.com/laurigates/claude-plugins/issues/426)) ([24116de](https://github.com/laurigates/claude-plugins/commit/24116de12541b7af7677d5e1ed195628bf4599eb))

## [2.4.0](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.3.1...tools-plugin-v2.4.0) (2026-02-06)


### Features

* **tools-plugin:** add justfile naming conventions and golden template ([#424](https://github.com/laurigates/claude-plugins/issues/424)) ([75e915d](https://github.com/laurigates/claude-plugins/commit/75e915d2a31cad89854c2ce73cd0877d0990100f))

## [2.3.1](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.3.0...tools-plugin-v2.3.1) (2026-02-01)


### Bug Fixes

* enforce granular Bash permissions across all plugins ([#267](https://github.com/laurigates/claude-plugins/issues/267)) ([afeb507](https://github.com/laurigates/claude-plugins/commit/afeb50754838c2923807c8f2a248b3798fd4281c))

## [2.3.0](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.2.1...tools-plugin-v2.3.0) (2026-02-01)


### Features

* **tools-plugin:** enhance justfile skill with MCP, shebang, and dotenv features ([#265](https://github.com/laurigates/claude-plugins/issues/265)) ([772b610](https://github.com/laurigates/claude-plugins/commit/772b610baac131c60e3c37c663d5daef341b9a07))

## [2.2.1](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.2.0...tools-plugin-v2.2.1) (2026-01-25)


### Bug Fixes

* rename marketplace from 'lgates-claude-plugins' to 'laurigates-plugins' ([#195](https://github.com/laurigates/claude-plugins/issues/195)) ([4310935](https://github.com/laurigates/claude-plugins/commit/43109350d121f9c0749af86461daef9849eea133))

## [2.2.1](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.2.0...tools-plugin-v2.2.1) (2026-01-25)


### Bug Fixes

* rename marketplace from 'lgates-claude-plugins' to 'laurigates-plugins' ([#195](https://github.com/laurigates/claude-plugins/issues/195)) ([4310935](https://github.com/laurigates/claude-plugins/commit/43109350d121f9c0749af86461daef9849eea133))

## [2.2.0](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.1.0...tools-plugin-v2.2.0) (2026-01-23)


### Features

* add model specification to all skills and commands ([#131](https://github.com/laurigates/claude-plugins/issues/131)) ([81f2961](https://github.com/laurigates/claude-plugins/commit/81f296155b50864b8b1687b9eb18a9c2cbb08791))

## [2.1.0](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.0.1...tools-plugin-v2.1.0) (2026-01-21)


### Features

* **tools-plugin:** add --format option and improve fd patterns ([#119](https://github.com/laurigates/claude-plugins/issues/119)) ([06937a9](https://github.com/laurigates/claude-plugins/commit/06937a9402484d346bf67ca92b26c2782aab93de))

## [2.0.1](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.0.0...tools-plugin-v2.0.1) (2026-01-09)


### Bug Fixes

* sync plugin.json versions to match release-please manifest ([1ac44e1](https://github.com/laurigates/claude-plugins/commit/1ac44e1240eed27eb3f829edaaac9bc863634d89))

## [2.0.1](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v2.0.0...tools-plugin-v2.0.1) (2026-01-09)


### Bug Fixes

* sync plugin.json versions to match release-please manifest ([1ac44e1](https://github.com/laurigates/claude-plugins/commit/1ac44e1240eed27eb3f829edaaac9bc863634d89))

## [2.0.0](https://github.com/laurigates/claude-plugins/compare/tools-plugin-v1.1.0...tools-plugin-v2.0.0) (2025-12-28)


### ⚠ BREAKING CHANGES

* **agent-patterns-plugin:** Rename @HANDOFF to @AGENT-HANDOFF-MARKER

### Features

* add justfile support to configure and tools plugins ([781bebf](https://github.com/laurigates/claude-plugins/commit/781bebfab3673c02ea3c704048cd22b9923b0890))
* **tools-plugin:** add mermaid and d2 diagram skills ([687ee0c](https://github.com/laurigates/claude-plugins/commit/687ee0cbfe55946b2717db67bad06df053b0ca63))
* **tools-plugin:** add nushell-data-processing skill ([285f74f](https://github.com/laurigates/claude-plugins/commit/285f74fc50a3bda8b4b03bd26d465189835d1219))


### Code Refactoring

* **agent-patterns-plugin:** reorganize handoff markers system ([a0b06f8](https://github.com/laurigates/claude-plugins/commit/a0b06f85e3b3cb7a6ca7926d7940499a7460ef57))

## [1.1.0](https://github.com/laurigates/claude-plugins/compare/v1.0.0...v1.1.0) (2025-12-23)


### Features

* add justfile support to configure and tools plugins ([781bebf](https://github.com/laurigates/claude-plugins/commit/781bebfab3673c02ea3c704048cd22b9923b0890))
