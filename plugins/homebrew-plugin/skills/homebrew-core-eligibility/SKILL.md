---
created: 2026-12-04
modified: 2026-12-04
reviewed: 2026-12-04
name: homebrew-core-eligibility
description: "Check a project against homebrew-core acceptance rules: notability, stable releases, licence, source build. Use when asking homebrew-core or a tap."
user-invocable: false
allowed-tools: Bash(gh repo view *), Bash(gh release list *), Read, Grep, Glob
---

# homebrew-core Eligibility

homebrew-core accepts software Homebrew can verify, build and support for a
broad user base. Everything else belongs in a third-party tap, which is a
normal outcome rather than a failure. This skill answers "would core take
this?" with evidence, and says when a tap is the right answer.

The rules come from Homebrew's
[Acceptable Formulae](https://docs.brew.sh/Acceptable-Formulae) and
[Package Acceptance Policy](https://docs.brew.sh/Package-Acceptance-Policy)
pages. Thresholds change; re-read both before quoting a number to a user.

## When to Use This Skill

| Use this skill when... | Use instead when... |
|------------------------|---------------------|
| Deciding between a homebrew-core submission and a tap | Creating the tap: `homebrew-plugin:homebrew-tap` |
| Preparing a project so it can qualify later | Writing the formula itself: `homebrew-plugin:homebrew-formula-authoring` |
| Explaining a rejected core pull request | Shipping release binaries: `rust-plugin:cargo-dist` |

## Gather the facts

Take the repository from the git remote and read its numbers rather than
estimating them:

```bash
gh repo view <owner>/<repo> --json stargazerCount,forkCount,watchers,createdAt,licenseInfo,isFork,homepageUrl
gh release list --repo <owner>/<repo> --limit 5 --json tagName,isPrerelease,isDraft,publishedAt
```

Ask the user one question the API cannot answer: **who would submit it?** The
repository owner, or a commit author whose email is at the project's domain,
counts as a self-submission and faces the higher bar.

## The checklist

| Rule | Passes when | Evidence |
|------|-------------|----------|
| **Notability** | At least 30 forks, 30 watchers or 75 stars | `gh repo view` counts on the canonical repo, not a mirror or fork |
| **Notability, self-submitted** | At least 90 forks, 90 watchers or 225 stars | Same counts, when the owner or a project-domain author submits |
| **Repository age** | More than 30 days old | `createdAt` |
| **Stable release** | Upstream marks a version stable and publishes an immutable tag or release | A non-prerelease, non-draft release; a release archive with the version in its filename is preferred to a git checkout |
| **Open-source licence** | DFSG-compatible licence | `licenseInfo`, and the `LICENSE` file agrees |
| **Builds from source** | The formula builds from source (or installs portable output such as bytecode) with current Apple Clang on supported macOS | A source build without downstream-only patches. Prebuilt binary-only software goes to a cask or a tap |
| **Dependencies in core** | Every runtime dependency is a homebrew-core formula; nothing depends on a cask or proprietary software | Walk the build and run dependencies |
| **Versioned sources** | Downloads and dependency sets are immutable and checksummed; nothing fetches a moving branch during the build | Lockfile shipped in the tag (`Cargo.lock`, `go.sum`); `resource` blocks with `sha256` |
| **Works out of the box** | No extensive manual pre- or post-install steps | The `test do` block passes on a clean machine |
| **Maintained** | Active upstream, no known unpatched vulnerabilities, a working `livecheck` | Recent commits and releases |
| **Not self-updating** | Self-update can be disabled without an invasive patch | Read the code for update-on-launch logic |
| **Not a macOS `.app`** | Primary output is a CLI or library | An app bundle goes to homebrew-cask |

Also consider vendored libraries: core prefers a dependency on an existing
formula over a bundled copy, unless upstream's supported build cannot unbundle
it.

## Verdict

Report one of these, with the failing rows quoted:

| Verdict | When | Recommendation |
|---------|------|----------------|
| **Eligible** | Every row passes | Submit to homebrew-core with a source formula. Someone other than the author submitting keeps the lower notability bar |
| **Not yet** | Only notability or repository age fails | Ship a tap now; revisit when the counts pass. Keep the formula source-buildable so the move is a copy |
| **Tap** | A structural rule fails: binary-only, proprietary dependency, no stable releases, non-free licence | A tap is the right home. Say which rule decides it |
| **Cask** | The output is a macOS app or a proprietary binary | homebrew-cask, or a tap with a cask |

Two consequences to state when recommending core: once a formula is in core,
Homebrew will not remove it in favour of an upstream tap, and will not point
core users at the tap. Release cadence and packaging choices then sit with
Homebrew's maintainers.
