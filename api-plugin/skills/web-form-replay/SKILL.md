---
name: web-form-replay
description: Replay a server-rendered web form over HTTP by copying the request the browser actually sends — charset, script-added headers, sent fields. Use when writing or fixing a client that posts to a web app.
allowed-tools: Read, Grep, Glob, Edit, Bash(curl *), TodoWrite
created: 2026-12-08
modified: 2026-12-08
reviewed: 2026-12-08
---

# Web Form Replay — Capture the Request the Browser Sends

A client that posts to a server-rendered web app must copy the request the
page sends, not the request the form's HTML suggests. Page script can change
the request between the form and the wire, and such a server often answers a
request it does not recognise with HTTP 200 and saves nothing.

Promoted from an always-loaded user rule, which now points here.

## When to Use This Skill

| Use this skill when... | Use something else when... |
|---|---|
| Writing an HTTP client, scraper or MCP tool that logs in to or posts to a server-rendered web app | Testing your own API's endpoints → `api-plugin:api-testing` |
| A replayed form post returns 200 but nothing is saved | Probing an endpoint with an identifier you have not obtained from the system → `agent-patterns-plugin:probe-input-integrity` |
| A login "fails with bad credentials" that work in the browser | |

## Steps

1. **Record one real submission** in the browser (DevTools Network, or a
   wrapper around `XMLHttpRequest`/`fetch` on the page) and copy from it:
   - **the charset of the body.** A page served as ISO-8859-15 posts
     non-ASCII field values in that charset, and a server may dispatch on such
     a value (a submit button's label);
   - **the headers script adds**, `X-Requested-With` first of all;
   - **which fields are sent.** Script may drop a field the form contains, or
     send a default the HTML leaves empty.
2. **Build the body from the fields of the live page**, overriding the ones
   you set, so a field the app adds later does not break the client silently.
3. **Keep the server's answer.** Put the response text into the error instead
   of discarding it; "nothing was saved" with no answer attached takes several
   live attempts to diagnose.
4. **Check the side effect, not the status code**: re-read the record the post
   was meant to create.

## Failure signatures

Each was seen against one CakePHP 2.x app, and each was answered with HTTP 200:

| Symptom | Cause |
|---|---|
| Login reports bad credentials that work in the browser | Submit-button value with `ä` sent as UTF-8 to an ISO-8859-15 page; the server did not recognise the action and never checked the credentials. A control with a nonexistent username in both encodings separates the two cases |
| Row comes back with amount `0,00`, nothing saved | Missing `X-Requested-With`, a script-set default not sent, an empty select sent that the browser omits |
| Sending every form field still fails | The browser omits that field when empty; inferring from the HTML instead of a recording cost three live attempts |
