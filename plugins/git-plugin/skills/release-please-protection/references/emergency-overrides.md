# Emergency Override Steps

These steps are for the human operator to run in their own editor/shell — surface them, never perform them.

### Temporary Permission Override

1. Open the settings file that carries the rule (`~/.claude/settings.json` or the
   project's `.claude/settings.json`).
2. Cut these entries out of `permissions.deny` and keep them somewhere. JSON has no
   comments, so `//` in front of a line makes the whole file invalid:

   ```json
   "Edit(**/CHANGELOG.md)",
   "Write(**/CHANGELOG.md)"
   ```

3. Make the edit.
4. Put the entries back, and check the file with `jq . <settings-file>`.

If a dotfiles manager generates the settings file, restoring its version does step 4.

### The Skill Itself

The skill only advises and blocks nothing, so there is nothing to bypass.
