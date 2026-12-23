# Bulk Sweep — Across Repositories

For a tool, package, path or resource that other repositories or this user's
machines still use. To prove that a replacement tool works before the old one is
removed, use `migration-patterns-plugin:tool-migration-cutover`.

1. **Inventory.** Run `find-consumers.sh` with every term: identifiers and claims
   ([Step 1](../SKILL.md#step-1-enumerate-every-match-deduped-before-touching-anything)).
   Give every owner that could have a consumer, employer and client organizations
   included, and every directory that holds clones.
2. **Classify** each row into the four categories. Read the line yourself: the
   script prints only where it is. A config line can hold a secret, so read that
   file with the value masked, or ask the user.
3. **One PR per repository.** Change the consumers before the name goes away, and
   name the source change in each PR.
4. **Machine cleanup.** Fix the `config` rows at their source when a dotfile
   manager owns the file. Every other machine needs the same cleanup, so record it
   where the user keeps per-machine migrations.
5. **Sweep again** after the PRs merge, with the same terms and controls. Only the
   rows you decided to keep may remain. Code search indexes a merge with a delay,
   so a stale `code-search` row is checked against the file on GitHub.

## Reading the result

| Output | Means |
|---|---|
| `TIER_…=not_searched` | You gave no `--owner` or `--root`, or no config file exists. Say so when you report the list |
| `TYPE=control_missing` | That owner, root or config tier shows no control term, so its lack of matches proves nothing. Add a `--control` known to be used there (the flag repeats), or fix the access |
| `TYPE=tier_failed` | `gh` failed, often on the limit of 10 code searches a minute. Run it again later |
| `TYPE=truncated` | GitHub counted more matches than it listed (100 at most), or stopped early. Use a longer term, or run it again |
| `TYPE=unreadable` | Files or directories that could not be read. Fix the access and run it again, or name them when you report the list |
| `TYPE=not_followed` | Links that lead out of every `--root`, one `NOT_FOLLOWED=<link>\|<target>` line each. Give a target that could hold a consumer as another `--root` |
| `CLONES_EXCLUDED=`, `CONFIG_EXCLUDED=` | Paths left out on purpose. Each is a claim to check, like any other exclusion |

More than 10 owner and term combinations are spaced 7 seconds apart, so run a
large inventory in the background.

## What it does not see

- Code search covers default branches only, skips large files and most forks, and
  ignores punctuation: `foo-bar` also matches `foo bar`.
- It reads file contents, not file or directory names, and leaves out files that
  `grep` takes for binary, UTF-16 text among them.
- In the home directory it reads only the entries in `CONFIG_SEARCHED=`. Others,
  such as `~/.npmrc`, `~/.ssh/config` or `~/.kube/config`, are not searched.
- Other machines, CI secrets and variables, registries and deployed services are
  not searched. Check those by hand when the name could be there.
