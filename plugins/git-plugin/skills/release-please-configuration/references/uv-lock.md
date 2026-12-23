# `uv.lock` Beside a `pyproject.toml` Version

Read when a release bumps `pyproject.toml` and the repo also commits a `uv.lock`.

## The failure

`uv.lock` records the project's own version in its `[[package]]` entry:

```toml
[[package]]
name = "<project>"
version = "1.2.3"
source = { editable = "." }
```

release-please bumps `pyproject.toml` but leaves this entry at the old version.
After every release, `uv sync --locked` (or `uv lock --check`) fails in CI because
the lock no longer matches `pyproject.toml`.

## The extra-file

Add a `toml` extra-file that selects the project's own `[[package]]` entry by name:

```json
{
  "packages": {
    ".": {
      "release-type": "python",
      "extra-files": [
        {
          "type": "toml",
          "path": "uv.lock",
          "jsonpath": "$.package[?(@.name==='<project>' || @.name.value==='<project>')].version"
        }
      ]
    }
  }
}
```

Keep `uv lock --check` (or `uv sync --locked`) in CI beside it. That check is
what fails the release PR if the jsonpath ever stops matching; `uv run` and a
bare `uv sync` re-lock a stale lock silently.

Replace `<project>` with the `name` from `pyproject.toml`'s `[project]` table, as
uv writes it in the lock. As with any extra-file in a monorepo package, `path` is
relative to the package directory.

### The filter compares `@.name.value`, and `@.name` as a fallback

release-please's TOML updater (`GenericToml`, built on a toml-edit parser) wraps
every parsed value as `{start, end, value}` so it can rewrite the value in place
and keep the file's formatting. A filter on `@.name` alone compares that wrapper
object against the string and never matches; the updater logs
`No entries modified` and the lock stays behind. The `@.name.value` arm is the
one that matches under release-please 17. The `@.name` arm costs nothing and
keeps the filter matching if a later release stops wrapping values, where a
`.value`-only filter would quietly match nothing. Both forms were checked with
release-please 17.12.0: each changes the one line.

The updater rewrites only the matched `version` line. On a real ~3,700-line
`uv.lock`, `GenericToml` changed exactly one line and kept the file's formatting
under release-please 17.3.0 (the floor that release-please-action
v4.4.1 declares) and 17.11.2.

For a project installed from its own source tree (`source = { editable = "." }`
or `{ virtual = "." }`) that line is the only version-dependent field: no hash,
`revision` or dependency entry records the project's version. Bumping it by hand
is therefore byte-identical to a real `uv lock`, which was confirmed on two
repositories (2026-12). In a uv workspace each versioned member needs its own
extra-file; references between members carry no version.

## Alternatives, and why this is the default

| Approach | What it costs |
|----------|---------------|
| **toml extra-file** (this page) | Nothing at run time. A stale lock on `main` still fails `--locked` on the release PR, which is correct |
| A relock workflow (`release-lock.yml` running `uv lock` on the release branch and pushing) | A second commit per release PR, an App private key in a `pull_request` workflow, CI twice, concurrency guards against release-please's force-pushes, and it folds unrelated lock drift into the release |
| Dynamic version (`hatch-vcs`, `uv-dynamic-versioning`) | `uv.lock` then omits the root version, so nothing drifts. But every build needs git tags (`fetch-depth: 0`); a source tree without `.git` (Docker context, an MCPB bundle, ComfyUI registry publishing, which reads `[project].version`) fails or builds `0.0.0`; and release-please must move to the `simple` release type. Fits only a library that is never built without git |
| `uv version --bump` in a workflow | Duplicates release-please's version calculation, or is the relock workflow under another name |

Replace an existing relock workflow with the extra-file, and update the CI
comments that pointed at it.

## Check the release PR

On the next release PR, confirm the lock's project entry moved with
`pyproject.toml`:

```bash
gh pr checkout <release-pr-number>
grep -A1 'name = "<project>"' uv.lock
```

The line after `name` must carry the new version. Without a checkout,
`gh pr diff <release-pr-number> | grep -A2 'name = "<project>"'` shows the
`-version`/`+version` pair. If `uv.lock` is absent from the PR's diff, see
[An open release PR keeps its old files](#an-open-release-pr-keeps-its-old-files)
before suspecting the jsonpath.

## An open release PR keeps its old files

release-please rewrites an existing release PR only when that PR's release notes
change. A change to `extra-files` (or any other config) alone does not alter the
notes, so the already-open release PR keeps its old file set and does not gain
the `uv.lock` bump. The workflow log reports the PR as unchanged (`PR ... remained
the same`).

After changing `extra-files`:

1. Close the open release PR (its branch is regenerated, nothing is lost).
2. Run the release workflow by hand:

```bash
gh pr close <release-pr-number>
gh workflow run release-please.yml
```

The new run opens a fresh release PR built from the current config, including
the `uv.lock` change. This applies to every extra-file added or corrected while
a release PR is open, not only `uv.lock`.
