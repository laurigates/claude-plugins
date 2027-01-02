# comfyui-plugin templates

## `comfyui-node-pack/`

The [cargo-generate](https://cargo-generate.github.io/cargo-generate/) template
behind `skills/comfyui-node-scaffold`. It replaced a Python generator in January
2027, after every pack shape came out byte-identical from both (issue #2224).

### Why a template instead of a generator script

The emitted TypeScript, Python, JSON and YAML live here as the files they will
become, so an editor treats each file as what it is and Renovate reads the
workflow pins directly. In the Python generator the same content was 4,000 lines
of string literals.

`package.json` and `pyproject.toml` carry Liquid and are valid only once
rendered. Renovate reads the npm ranges through a custom manager in the
repository's `renovate.json`, and Ruff, `check-json` and `check-yaml` skip this
directory. `test-generated-packs-pass-checks.sh` runs a generated pack's own
checks instead.

### Running it

```bash
cargo install cargo-generate --locked

cargo-generate generate --path plugins/comfyui-plugin/templates/comfyui-node-pack \
  --name comfyui-touch-numeric --vcs none \
  --define 'display_name=Touch Numeric' \
  --define 'description=Touch-friendly keypad for seed and INT/FLOAT widgets.' \
  --define variant=frontend --define widgets=seed,cfg \
  --define 'publisher=<owner>' \
  --define 'author_name=<author>'
```

In a terminal, leave out a `--define` to be prompted for it. Without a terminal
add `--silent`: optional values then take their default, and a missing required
one is an error. Every value is described in the skill's
[`references/invocation.md`](../skills/comfyui-node-scaffold/references/invocation.md).

### Tests

They live in `skills/comfyui-node-scaffold/scripts/tests/`:

| Test | Asserts |
|---|---|
| `test-template-smoke.sh` | File list per shape, substituted values, refused inputs, and that every command printed in the skills runs as written |
| `test-generated-packs-pass-checks.sh` | A generated pack passes its own lint, type check, build and tests, for every shape |
| the others | One generated file or rule each |

All of them SKIP on a machine without `cargo-generate` but **not in CI**: the
`Test: Skill scripts` workflow installs the binary, and the tests are listed in
[`scripts/required-to-run-tests.txt`](../../../scripts/required-to-run-tests.txt),
where a SKIP is an error (issue #2221).

### Template structure

| Path | Role |
|---|---|
| `cargo-generate.toml` | Placeholders, `exclude`d files, the `[conditional]` block, the pre-hook |
| `hooks/derive-pack.rhai` | Validates the input, derives names, colours and the banner tagline, and keeps the source and test file that fit the pack's shape |
| `src/index.{widget,standalone,gesture,shim}.ts`, `tests/js/index.*.test.js` | One is kept and renamed to `index.ts` / `index.test.js` |
| everything else | The pack tree, with Liquid expressions where values vary |

**GitHub Actions `${{ }}`** renders to the empty string if Liquid sees it. Four
workflows carry no template value, so `cargo-generate.toml` `exclude`s them.
`clear-autorelease-labels.yml` names the reusable-workflow repository, so it is
rendered, with each expression wrapped in `{% raw %}…{% endraw %}`.

**Rhai:** `variable::set` accepts strings only, and there is no `file::read`.

### Why the versions are what they are

| Where | Reason |
|---|---|
| `@laurigates/comfy-modal-kit` | 0.11.0 is the floor: the standalone modal registers with the Touch Tools hub, which landed there. A caret range on 0.x is locked to the minor, so a kit minor is a deliberate bump |
| `@comfyorg/comfyui-frontend-types` | 1.60 is the floor (#3705). npm's `latest` was 1.57.6, a publish without `index.d.ts`, and bun prefers `latest` whenever it satisfies the range, so a lower floor fails `tsc` with TS2688. From 1.59 on `SettingParams.id` admits core keys only, hence the cast in the shim source. 1.48.x peer-depended on a package that was never published. Before moving the floor, check `npm view '@comfyorg/comfyui-frontend-types@<range>' peerDependencies` and that the tarball ships `index.d.ts` |
| `jsdom` | Only for the standalone and shim shapes, whose tests need a DOM (#1806) |
| `@biomejs/biome` | Named in `package.json` and the `biome.json` schema only. The pre-commit hook, CI and the justfile run the version `bun.lock` resolves; when each had its own pin, packs ended up with three |
| `.bun-version` | `web/dist` is committed and CI compares it with a fresh build, so the bundler must be pinned: bun 1.3.14 to 1.4.2 renamed bundled identifiers and failed every pull request in the fleet. Whoever lands a bump rebuilds `web/dist` in the same commit |

### Why some files look odd

- **`release-please-config.json`, the `uv.lock` entry.** release-please's
  `python` type does not update `uv.lock`, so the lock's own version trailed
  every release (#2187). `$.version` throws, and is the lockfile format revision
  anyway. `@.name==` alone matches nothing without an error, because
  release-please wraps each TOML value in an object; the `.name.value` arm
  matches today, and the plain arm keeps working if the wrapping goes away.
- **`renovate.json`, `rangeStrategy: replace` for `project.dependencies`.** The
  only runtime dependency belongs to ComfyUI core. Pinned to `==x.y.z` it makes
  an installer downgrade the host's frontend
  (laurigates/comfyui-touch-manager#111).
- **`registry-health.yml`.** The early `exit 0` while a version is Pending must
  stay before the block that closes the tracking issue: the registry scan is
  asynchronous, and without it a Pending version closed the issue as Active. The
  hidden `<!-- registry-health … -->` marker stops a daily run from repeating an
  unchanged alert (#3704); only markers written by the github-actions bot count.
  A Flagged version still installs, so an unchanged Flagged verdict is a
  warning. A Banned one is skipped by the installer, so it keeps failing.
- **`icon.svg`, `banner.svg`.** The dark tile is the outermost element, so a
  correctly framed 400x400 icon always trims to `346x346+27+27`; `just assets`
  checks that. Only the accent colours vary with `subfamily`; the tile, its
  stroke and the wordmark are the same in both. The banner subtitle has room for
  46 characters.
