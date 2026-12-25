# Following a Release With release-follow.sh

Read this when `scripts/release-follow.sh` stopped on a `RESULT=` that needs a
decision, or when choosing its `--artifact` values. `--help` lists every option.

## Starting point

| `--pr` is | The script starts at |
|---|---|
| A merged change | The release run of its merge commit, then the release PR |
| An open release PR | The author, file and CI checks of that PR |
| A merged release PR | The release and its artifacts; nothing is merged |

## Results

| `RESULT=` | Meaning | Next step |
|---|---|---|
| `RELEASE_PR_READY` | Stopped before the merge | Run `NEXT=` once the user wants the release merged. After `--merge` this means `change_not_listed` ([What the script merges](#what-the-script-merges)) |
| `SHIPPED` | Every checked address serves the release | Report it, with the `ARTIFACT=` lines |
| `RELEASED` | The release exists and no address was checked | Run again with `--artifact` if the repository publishes a package |
| `STILL_RUNNING` | A deadline passed while a run or check had not finished | Run `NEXT=`; do not report a failure |
| `MISSING` | Nothing is running, and the release PR, release or artifact is absent | Read `REASON=`. A registry can lag, so run `NEXT=` once more before calling the publish broken |
| `FAILED` | A run or check failed, the release PR conflicts, or the release run is green with no release | Open the run named in `REASON=` |
| `REFUSED` | The release PR must not be merged by the script | Show the reason to the user; do not merge it another way |
| `UNREADABLE` | GitHub or a registry gave no usable answer | Try again later; it says nothing about the release. `window_exceeded` does not pass by waiting ([Window exceeded](#window-exceeded)) |

`STATUS=` is `WARN` for `RELEASED` and `STILL_RUNNING`, and those exit 0, so a
caller that chains on the exit code must read `RESULT=` as well.

### Window exceeded

With `REASON=window_exceeded` the list is longer than what the script reads. It
reads up to 3000 entries (1000 workflow runs or checks, 30 tags) and cannot say
whether the release exists. For `closed PRs`, pass the release PR's own number as
`--pr`. As a warning beside `SHIPPED`, it means the release was found and tags after
the first 30 were not looked up, so another release of the same commit may be
missing from `RELEASES=`. For `releases` or `tags`, look at the tag with `gh release view <tag>`.

## Artifacts

| `--artifact` | Address checked |
|---|---|
| `asset:tool_{version}_linux_amd64.tar.gz` | `github.com/<repo>/releases/download/<tag>/…` |
| `npm:@scope/pkg` | The version's manifest on `registry.npmjs.org` |
| `pypi:pkg` | The version in the PyPI simple index |
| `ghcr:owner/image` | The image manifest, with an anonymous token |
| `ghcr:owner/image@{tag}` | The same, for images tagged `v1.2.3` |
| `tofu:namespace/type` | The version list, then the download of every platform it lists or the release has a zip for |

- `{version}` and `{tag}` come from the release. When one release PR makes several
  releases, the one whose component equals the artifact's name is used; otherwise
  add `@<version>`. An `asset:` takes no `@<version>`; leave out `--artifact` to
  check every asset.
- An `asset:` name without `{version}` also works for a tag that has no x.y.z
  version, such as `nightly`.
- PyPI rewrites pre-release versions (`1.0.0-beta.1` becomes `1.0.0b1`), so give
  those as `pypi:pkg@1.0.0b1`.
- A private GHCR image reads as `MISSING`: a stranger cannot pull it. New GHCR
  packages start private.
- The script confirms the address. It does not install the package or start the
  image; `github-actions-plugin:release-artifact-verification` covers those checks.

## What the script merges

It merges with a squash, pinned to the head whose checks it read, and only when:

- the author is `github-actions` or a bot whose login contains `release-please`,
  or is the bot named by `--release-bot`. A release PR opened with a personal
  token belongs to a person and is refused;
- the branch is in the same repository;
- every changed file is a changelog, a version manifest, a lockfile, or a file that
  `release-please-config.json` on the base branch names (`extra-files`,
  `changelog-path`, `version-file`);
- no check failed, and branch protection allows it;
- its changelog links the change given as `--pr`, by merge commit or PR number (not
  asked when `--pr` is the release PR itself).

When the last one fails (`change_not_listed`), the script stops before the merge,
also with `--merge`. The change is usually a docs, chore or test commit, or a
rebase-merged PR whose last commit is one. Tell the user, and run `NEXT=`, which
names the release PR itself, only when they want that release anyway. A rebase
merge like that is also not recognised in a release PR that is already merged and
reads as `release_pr_missing`; pass the release PR's number instead.

The check on files is by name, so the content of a changed manifest is not read.
The hooks-plugin `external-pr-merge-guard` hook sees the script's command line and
not the merge inside it; the author check in the script is what applies its rule.
