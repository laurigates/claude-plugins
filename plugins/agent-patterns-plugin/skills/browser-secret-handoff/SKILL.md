---
name: browser-secret-handoff
description: Move a token a web UI shows once into the secret store via the page's Copy button and the clipboard, never through the transcript. Use when creating an API token in a browser.
allowed-tools: Read, Bash(pbpaste *), Bash(pbcopy *), Bash(rg *), Bash(fnox set *), Bash(fnox exec --redact *)
created: 2026-12-08
modified: 2026-12-23
reviewed: 2026-12-23
---

# Browser Secret Handoff — Token From a Web UI Into the Secret Store

A web UI (Cloudflare, GitHub, a cloud console) shows a newly created token
once, in a dialog. Move it into the user's secret store through the clipboard
so the value never enters the transcript: not in a tool result, a command
line, or a screenshot.

Promoted from an always-loaded user rule; that rule keeps the one-line
invariant ("never read the reveal dialog") and points here.

## When to Use This Skill

| Use this skill when... | Use something else when... |
|---|---|
| Creating an API token, key or secret in a browser UI that shows it once | The token already sits in the secret store and a command needs it → run the command through the store's exec wrapper |
| Rotating a token and storing the new value | Wiring a stored token into an MCP server → `agent-patterns-plugin:mcp-management` |
| A reveal dialog is open and its value must reach the store | The browser task acts in a signed-in account → check which browser profile is in use first |

## Steps

1. **Check the browser profile first.** Several profiles can run the browser
   extension at once, each signed into a different account; a token created
   in the wrong account is a token for the wrong account. Use whatever
   profile check the user's setup provides.
2. **Create the token with the narrowest scope** the consumer needs, and give
   it a name that says what uses it (`pfsense-acme-dns01-example.com`). Name
   the secret-store entry after the consumer too
   (`PFSENSE_ACME_CLOUDFLARE_DNS_TOKEN`), not after the vendor alone, so it is
   not confused with other tokens from the same vendor.
3. **Do not read the reveal dialog.** `get_page_text`, `read_page`, `find` and
   screenshots all return the token: an accessibility label carries the value.
   Locate the copy button with `javascript_tool` returning only the centre of
   its bounding rect. That centre is in CSS pixels, while `computer` clicks in
   the coordinate frame the latest screenshot reports, which is downscaled
   when the viewport exceeds the image budget. Take a screenshot before the
   dialog opens and scale the centre by its reported ratio; an unscaled click
   can land on a neighbouring Roll or Delete button.
4. **Click the page's own Copy button** with `computer` `left_click`. A real
   click is a user gesture, so the page may write the clipboard; a script
   `.click()` or `navigator.clipboard.writeText` from `javascript_tool` lacks
   that permission and fails.
5. **Check the clipboard by shape, then store it over stdin**, never argv:
   `pbpaste | rg -q --multiline '\A<prefix>[A-Za-z0-9_-]{30,}\n?\z' && echo ok`,
   then pipe it into the store's set command, naming the user's secret config
   explicitly (fnox: `pbpaste | fnox set -c <config> NAME`, or `--global`).
   Without either, `fnox set` writes `fnox.toml` in the current directory,
   which in a project repo leaves an untracked file (plain text when no
   provider resolves) and a secret that resolves only from that directory.
   The `\A`/`\z` anchors reject a clipboard holding more than the token (a
   label line, a curl example); `fnox set` trims surrounding whitespace from
   stdin itself.
6. **Clear the clipboard** (`pbcopy < /dev/null`) and close the dialog and
   tab. This replaces the current pasteboard entry only: a clipboard-history
   app keeps the token, and Universal Clipboard may already have synced it.
7. **Verify against the vendor** through the store's exec wrapper with output
   redaction (fnox: `fnox exec --redact --only NAME -- sh -c '<cmd using "$NAME">'`;
   the single quotes keep your own shell from expanding it), calling an
   endpoint that reports the token's status (Cloudflare:
   `/accounts/<id>/tokens/verify` for an account-owned token).

Report the token's name, scope, expiry and secret-store name; never its value.

`pbpaste`/`pbcopy` are macOS; on Linux use `wl-paste`/`wl-copy` or
`xclip -selection clipboard`.

## Why step 3 exists

In the session this was written from, a `find` call on a Cloudflare reveal
dialog returned the first ~40 characters of the token inside accessibility
labels. The Copy-button path that followed stored the token without it
appearing anywhere, and the vendor's verify endpoint reported it `active`.
The bounding-rect locator in step 3 was not exercised in that session.

## Agentic Optimizations

| Context | Command |
|---|---|
| Clipboard shape check, no value printed | `pbpaste \| rg -q --multiline '\A<prefix>[A-Za-z0-9_-]{30,}\n?\z' && echo ok` |
| Store from stdin into the user's config | `pbpaste \| fnox set -c <config> NAME` |
| Clear the clipboard | `pbcopy < /dev/null` |
| Verify with redaction | `fnox exec --redact --only NAME -- sh -c 'curl -s -H "Authorization: Bearer $NAME" <verify-endpoint>'` |
