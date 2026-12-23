# foundryvtt-module-scaffold: generated repo contents and notes

## What you get

A repo where `just check` passes from the first commit: a real `module.json`
manifest, `package.json` (bun scripts), `vite.config.ts`, strict `tsconfig.json`,
`biome.json`, `vitest.config.ts` + a green Vitest smoke test (Foundry globals
stubbed in `tests/setup.ts`) and `tests/manifest.test.ts` (the manifest-vs-build
gate in [SKILL.md § Verifying a module](../SKILL.md#verifying-a-module---verify)), `.github/workflows/` (`ci.yml`,
`release-please.yml`), `release-please-config.json` + manifest,
`renovate.json`, a `justfile`, `src/module.ts` + `src/settings.ts` +
`src/constants.ts` + `src/foundry-shims.d.ts`, `lang/en.json`,
`styles/<id>.css`, `CLAUDE.md`, `README.md`, `LICENSE`, and an ADR recording the
toolchain decision. The `app` variant adds `src/app.ts` + `templates/app.hbs`;
`libwrapper` adds `src/patches.ts`.

## Notes & deferrals

- The generated repo pins biome once, in `package.json`. `biome.json` reads its
  `$schema` from `node_modules`, and the CI lint job runs `bun run lint` after
  `bun install`, so a Renovate biome bump changes the only copy and CI lints
  with the bumped version.
- `biome.json` turns biome's Markdown formatter and linter off. Biome 2.6 enabled
  them by default; with `files.includes: ["**"]` they reach `CLAUDE.md` and want
  its Layout table padded to a width that depends on the module id, and they
  mangle YAML frontmatter (#3374).
- Action/tool versions in the generated workflows are current as of scaffolding;
  the account-wide gitops Renovate App reads the emitted `renovate.json` and
  bumps them. No repo-local `renovate.yml` is emitted: a second runner kept a
  second dependency dashboard under a second bot identity (#2708).
- The generated module uses **local ambient shims**, not `fvtt-types`. This keeps
  the build green and self-contained. For full API types, `bun add -d fvtt-types`
  (npm carries 13.x and 14.x betas; `npm view fvtt-types dist-tags`), set
  `tsconfig` `types` to `["fvtt-types"]` and delete the shims.
- Quench (in-Foundry Mocha runner) and Playwright integration tests against the
  harness are **not** scaffolded — add them when the module warrants runtime
  coverage.
