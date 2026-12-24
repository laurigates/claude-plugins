# Filing an Issue Tree

Read when writing the manifest for `scripts/file-issue-tree.py`, or when a run
stops with an error. `--help` lists the flags.

## Manifest

A JSON array with one object per issue, in any order:

```json
[
  {"slug": "epic", "title": "Storage rework", "body_file": "epic.md", "labels": ["epic"]},
  {"slug": "schema", "title": "Add the schema", "body_file": "schema.md", "parent": "epic"},
  {"slug": "api", "title": "Add the API", "body_file": "api.md", "parent": "epic", "blocked_by": ["schema"]}
]
```

| Field | Meaning |
|---|---|
| `slug` | Name used inside the manifest; starts with a letter |
| `title` | Issue title, unique in the manifest |
| `body_file` | Body, relative to the manifest. Leave it out for an issue that must already be open under this title, such as an existing epic |
| `labels` | Labels that exist in the repository |
| `type` | Issue type; needs an organization that defines it |
| `parent` | Slug of the issue this one is a sub-issue of |
| `blocked_by` | Slugs of the issues that must close first |

`{{issue:schema}}` in a body becomes that issue's number, such as `#12`. The
issue it names is created first, so an epic's body cannot list its own
sub-issues: that is a cycle. GitHub shows the list on the epic already.

## What a run does

- **Checks first.** A cycle, an unknown slug, field or label, a duplicate title
  or a missing body file stops the run before anything is created.
- **Reuses.** An open issue with the same title, ignoring case and spacing, is
  taken as is and only gets the missing links. Similar titles are not matched;
  search for near-duplicates before writing the manifest.
- **Resumes.** `tree.issues.json` next to `tree.json` (or `--map <file>`) holds
  each number and title from the moment the issue exists. Keep it until the
  tree is done. A new tree needs a new manifest name or `--map` file.
- **Checks the map.** It must fit the manifest and the issues on GitHub, or the
  run stops before any write. See the next section.
- **Paces.** The defaults of `file-wave.sh` in `workflow-verify-before-filing`:
  70 s between creates, 130 s before a retry, 4 attempts. Links wait 2 s. A
  retry first looks for the issue the failed attempt may have created.

## Errors about the map

| `TYPE=` | Meaning |
|---|---|
| `map_manifest_mismatch` | The manifest has other slugs than the one the map was written for |
| `map_title_mismatch` | The titles in the manifest, in the map and on GitHub differ |
| `map_issue_closed` | A mapped issue is closed |
| `map_repo_mismatch`, `map_issue_moved` | The numbers belong to another repository |
| `bad_map` | The file is not a map this script wrote |

If the map is from another tree, pass a new `--map` file. If it is the same
tree and the difference is intended (an entry added, an issue renamed or already
done), show the user the rows and add `--accept-map` once they agree. The rows
then become warnings, and `--apply` rewrites the map for the current manifest.
The flag does not apply to the last two rows of the table.

## Errors after filing started

| `TYPE=` | Meaning | Next step |
|---|---|---|
| `create_failed` | The run stopped; `PENDING_COUNT` issues are left | Fix the cause, run again |
| `link_failed` | The issues exist, one link does not. A 422 usually means the sub-issue has another parent, a 404 that the feature is off ([commands.md](commands.md#error-handling)) | Fix the cause, run again |
| `type_not_set` (warning) | GitHub accepted the issue without its type | Set the type by hand, or leave it |
