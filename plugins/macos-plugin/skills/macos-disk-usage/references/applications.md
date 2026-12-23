# macOS Disk Usage — Applications and Games

Removing installed applications and Steam games, for [SKILL.md](../SKILL.md) Step 4's user-data tier. Every removal here is the user's pick; present the list with sizes and let them choose.

## Sizing applications

```bash
du -sk /Applications/*.app 2>/dev/null | sort -rn | head -40
```

**Do not call an app unused from its last-used date.** Spotlight's `kMDItemLastUsedDate` (`mdls -raw -name kMDItemLastUsedDate <app>`) came back null for most of `/Applications` in one session, including apps in daily use. Show the date where it exists, label the list as a guess, and let the user say what they use.

## Removing an application

| App owner | How | Notes |
|---|---|---|
| The user (`ls -ld` shows the user) | Move to the Trash, or `rm -rf "/Applications/<App>.app"` | Then remove its `~/Library/Containers/<bundle-id>*` data folders if the user wants the space |
| `root` (typical for apps installed by device management or a `.pkg`) | Hand `sudo rm -rf "/Applications/<App>.app"` to the user for their own terminal | A plain `rm` fails with `Permission denied`, possibly after deleting part of the bundle. A Finder `delete` through `osascript` waits on an admin prompt and times out (`AppleEvent timed out`, -1712). `sudo` needs a TTY, so it cannot run through the agent's shell |

If `sudo rm` reports `Operation not permitted`, macOS App Management protection is blocking the terminal app: the user allows it under System Settings › Privacy & Security › App Management.

On a managed Mac (Company Portal or another MDM agent installed), the management service may reinstall removed apps. Check the bundle's modification time after removal; in one session Excel and PowerPoint were back minutes after a `sudo rm`. Leave shared updaters (Microsoft AutoUpdate) in place when another kept app still uses them.

## Steam games

Installed games live in Steam's `steamapps/common/<Game>` folder under Application Support, each with an `appmanifest_<id>.acf` beside `common/`. The manifest's `LastPlayed` field is the last-played time as a Unix epoch (`0` means never):

```bash
grep -h '"name"\|LastPlayed' ~/Library/Application\ Support/Steam/steamapps/appmanifest_*.acf
```

To remove a game, quit Steam first (`pgrep -x steam_osx` prints nothing), then delete both `steamapps/common/<Game>` and its `appmanifest_<id>.acf`. Steam then lists the game as not installed. Before deleting, check the game folder for saves: most games keep them under Application Support in the user's Library folder or in Steam Cloud, but some write them inside `common/<Game>`, and those go with the folder. Ask the user when unsure. With Steam running it may rewrite the manifest, so use Steam's own Uninstall instead.
