# foundryvtt-plugin templates

## `foundryvtt-module/`

The [cargo-generate](https://cargo-generate.github.io/cargo-generate/) template
behind `skills/foundryvtt-module-scaffold`. It replaced a Python generator in
January 2027, after a module generated from it loaded in FoundryVTT 14.369
(issue #2223).

### Why a template instead of a generator script

The emitted TypeScript, JSON, and YAML live in the template as the files they
will become, so Renovate reads the pins in `package.json` and the workflows
directly, and an editor treats each file as what it is. In the Python generator
the same content was string literals, and every pin existed twice.

### Running it

```bash
cargo install cargo-generate --locked

cargo-generate generate --path plugins/foundryvtt-plugin/templates/foundryvtt-module \
  --name foundryvtt-initiative-tweaks --vcs none \
  --define 'display_name=Initiative Tweaks' \
  --define 'description=Tweaks initiative rolls.' \
  --define variant=app \
  --define 'github_owner=<owner>' \
  --define 'author_name=<author>'
```

In a terminal, leave out a `--define` to be prompted for it. Without a terminal
add `--silent`: optional values then take their default, and a missing required
one is an error. `--vcs none` leaves the tree un-initialised, because the skill
creates the repository itself.

### Tests

`skills/foundryvtt-module-scaffold/scripts/tests/test-template-smoke.sh`
generates all three variants and asserts the file list, the substituted values,
the refused inputs, and that the commands printed in the two skills run as
written. The sibling tests check the manifest, the biome configuration and the
fleet drift report. All of them SKIP on a machine without `cargo-generate` but
**not in CI**: the `Test: Skill scripts` workflow installs the binary, and the
tests are listed in
[`scripts/required-to-run-tests.txt`](../../../scripts/required-to-run-tests.txt),
where a SKIP is an error (issue #2221).

The smoke test uses no default value where it checks substitution. An earlier
test ran on defaults throughout and passed while two fields were hardcoded.

### Template structure

| Path | Role |
|---|---|
| `cargo-generate.toml` | Placeholders, per-variant `[conditional]` blocks, `exclude`d files, the pre-hook |
| `hooks/derive-module-id.rhai` | Derives `module_id` from the repo name; sets the copyright year and ADR date from `system::date()`, which is UTC |
| everything else | The module tree, with Liquid expressions where values vary |

`module_id` is derived rather than prompted because it must byte-match across
`module.json` `id`, the Foundry install folder, and the release zip name.

### Two brace collisions worth knowing

Liquid owns `{{ }}`, and two of the emitted file formats want the same
delimiters. Both are solved in-template, and both are the first thing to check
when a generated file comes out with something missing:

**GitHub Actions `${{ }}`** renders to the empty string if Liquid sees it.

- `ci.yml` carries no template value, so `cargo-generate.toml` `exclude`s it —
  it is copied verbatim and never meets Liquid. This is the
  preferred fix when a file needs no substitution at all.
- `release-please.yml` does carry the module id (the zip name), so it is
  rendered, and each `${{ … }}` is wrapped in `{% raw %}…{% endraw %}`.

**Handlebars `{{ }}`** in `templates/app.hbs`, which needs Liquid interpolation
*and* Handlebars expressions in the same lines. Wrapping the whole file in
`{% raw %}` would block the interpolation, so the file assigns the literal open
brace once and reuses it:

```liquid
{%- assign hb = "{{" -%}
<p>{{ hb }}localize "{{ module_id }}.App.Body"}}</p>
```

Only the opening `{{` needs escaping — a bare `}}` means nothing to Liquid.

### Rhai gotcha

`variable::set` accepts strings only. Passing the `i64` from `system::date()`
straight through fails with `Function not found: variable::set (…, i64)`;
concatenate with `""` first.
