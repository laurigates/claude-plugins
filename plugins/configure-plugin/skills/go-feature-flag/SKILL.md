---
created: 2025-12-16
modified: 2026-12-31
reviewed: 2026-12-31
name: go-feature-flag
description: GO Feature Flag (GOFF) self-hosted feature flags with OpenFeature integration — config, relay proxy, targeting, rollouts. Use when working with GOFF or flags.goff.yaml.
user-invocable: false
allowed-tools: Bash(go-feature-flag-cli lint *), Bash(curl *), Bash(jq *), Bash(docker logs *), Read, Write, Edit, Grep, Glob
---

# GO Feature Flag

## When to Use This Skill

| Use this skill when... | Use a sibling skill instead when... |
|---|---|
| You need GOFF-specific configuration — `flags.goff.yaml`, relay proxy, targeting rules | You only need the vendor-agnostic OpenFeature SDK API — use `openfeature` |
| You are deploying or operating the self-hosted GOFF backend | You want to scaffold the full feature-flag stack including provider selection — use `configure-feature-flags` |
| Another skill needs the canonical GOFF flag-file or relay shape | You are evaluating which feature-flag provider to adopt — start with `configure-feature-flags` |

This skill is the single source for GOFF facts in this plugin: flag format, query syntax, rollouts, relay configuration, CLI, deployment. `openfeature` owns SDK and provider-package usage; `configure-feature-flags` links here rather than restating.

### Activation triggers

- User mentions "GO Feature Flag", "GOFF", or "gofeatureflag"
- Project has `@openfeature/go-feature-flag-provider`, `gofeatureflag-python-provider`, or the Go `providers/go-feature-flag` dependency
- Project has `flags.goff.yaml` or a `goff-proxy.yaml` relay config
- Docker/K8s configuration uses the `gofeatureflag/go-feature-flag` image

## Architecture

```
Application ── OpenFeature SDK ── GO Feature Flag provider
                                        │  (in-process: fetch config, evaluate locally;
                                        │   remote: evaluate via OFREP)
                                        ▼
                         Relay proxy (:1031) ── retrievers → flag file(s)
                                                exporters  → evaluation events
                                                notifiers  → config-change alerts
```

Current providers (Node, Go, Python) default to **in-process** evaluation: they pull the flag configuration from the relay and evaluate locally. Pass the remote evaluation type to send every evaluation to the relay instead. See `openfeature` for provider setup.

## Flag Configuration Format

```yaml
# flags.goff.yaml
flag-name:
  variations:          # every possible value, keyed by variation name
    enabled: true
    disabled: false
  targeting:           # optional; evaluated top to bottom, first match wins
    - name: staff      # name is optional, but needed for scheduled updates and evaluatedRuleName metadata
      query: email ew "@company.com"
      variation: enabled
  defaultRule:         # served when no targeting rule matches
    variation: disabled
```

A rule (targeting or `defaultRule`) must serve one of `variation`, `percentage` or `progressiveRollout`; when several are set, `progressiveRollout` > `percentage` > `variation`. A targeting rule also needs `query`. String, number and object flags, and the full field list, are in [REFERENCE.md](REFERENCE.md), as is `dependsOn`, which serves a flag only when its parent flags serve a named variation ([Flag Dependencies](REFERENCE.md#flag-dependencies)).

## Targeting Queries

`query` accepts two formats: the [`nikunjy/rules`](https://github.com/nikunjy/rules) syntax, or a JsonLogic expression written as a JSON string.

| Operator | Meaning | Example |
|----------|---------|---------|
| `eq` / `==`, `ne` / `!=` | equals, not equals | `targetingKey eq "user-123"` |
| `lt` `gt` `le` `ge` (`<` `>` `<=` `>=`) | comparisons, semver-aware | `version gt 0.4.0-beta.1` |
| `co` | contains | `email co "@"` |
| `sw`, `ew` | starts with, ends with | `email ew "@company.com"` |
| `in` | in a list | `plan in ["pro", "enterprise"]` |
| `pr` | attribute present | `email pr` |
| `not`, `and`, `or` | logic (case-insensitive) | `(plan eq "pro") and (country eq "US")` |

```yaml
# JsonLogic equivalent of: email ew "@company.com"
query: '{"==": [{"substr": [{"var": "email"}, -12]}, "@company.com"]}'
```

JsonLogic has only the operators at https://jsonlogic.com/operations.html. The upstream GOFF page shows `endsWith`, which the engine rejects: `lint` fails, and a relay drops the flag, so evaluations return `FLAG_NOT_FOUND`.

Every evaluation-context attribute is addressable by name; `targetingKey` is the OpenFeature targeting key. When the relay sets `evaluationContextEnrichment: {env: prod}`, queries can target `env`.

## Rollout Strategies

```yaml
new-checkout:
  variations: {enabled: true, disabled: false}
  defaultRule:
    percentage:        # values are percentages per variation, summing to 100
      enabled: 20
      disabled: 80
```

`progressiveRollout` (date-driven ramp inside a rule), `scheduledRollout` (dated steps that override flag fields) and `experimentation` (serve only between `start` and `end`) are in [REFERENCE.md](REFERENCE.md#rollout-strategies).

## Relay Proxy

The relay listens on **1031** for both the API and the monitoring endpoints (`/health`, `/info`, `/metrics`). A separate monitoring port exists only when `server.monitoringPort` is set.

Configuration is a `goff-proxy.yaml` file (mounted at `/goff/goff-proxy.yaml` in the image). Environment variables override it: the variable name is the option path in uppercase, with `_` only between nesting levels — `logLevel` → `LOGLEVEL`, `server.port` → `SERVER_PORT`, `retrievers[0].kind` → `RETRIEVERS_0_KIND`. The relay refuses to start when the config file is empty, holds only comments, or is `{}`, even if the environment carries a full configuration: for an env-only setup, leave no placeholder `goff-proxy.*` in `./`, `/goff/` or `/etc/opt/goff/` and do not pass `--config`.

```yaml
# goff-proxy.yaml
server:
  port: 1031
pollingInterval: 10000          # ms; default 60000, minimum 1000
retrievers:
  - kind: file
    path: /goff/flags.goff.yaml
```

Retriever kinds: `file`, `http`, `s3`, `googleStorage`, `azureBlobStorage`, `github`, `gitlab`, `bitbucket`, `configmap`, `mongodb`, `redis`, `postgresql`. Compose and Kubernetes manifests, exporters and notifiers: [references/relay-proxy.md](references/relay-proxy.md).

## CLI

The CLI binary is `go-feature-flag-cli` (`brew tap thomaspoignant/homebrew-tap && brew install go-feature-flag-cli`, or the `gofeatureflag/go-feature-flag-cli` image). Lint takes the file as a positional argument; `--format` is the **input** format (`yaml`, `json`, `toml`), not an output format:

```bash
go-feature-flag-cli lint flags.goff.yaml --format yaml
```

Install options, the GitHub Action, and evaluating a flag against a running relay: [references/cli-and-troubleshooting.md](references/cli-and-troubleshooting.md).

## Best Practices

- Namespace flag keys by area (`checkout.new-payment-form`) and record owner and removal date as YAML comments.
- Lint the flag file in CI before it reaches a retriever (`go-feature-flag/gofeatureflag-lint-action`).
- Export evaluation data (an exporter) to find flags that always serve one variation, then delete them.
- Set `disableNotifier: onInit` to skip the "flags added" notification on every relay restart (`always` when another relay already notifies the same flags). It replaces the deprecated `disableNotifierOnInit`.

## Troubleshooting

Flags evaluating unexpectedly, providers not becoming ready, and configuration not refreshing: [references/cli-and-troubleshooting.md](references/cli-and-troubleshooting.md#troubleshooting).

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Validate flag file | `go-feature-flag-cli lint flags.goff.yaml --format yaml` |
| Validate flag file on a running relay | `curl -s -X POST http://localhost:1031/admin/v1/flags/validate -H 'Content-Type: application/yaml' -H 'X-API-Key: <admin-key>' --data-binary @flags.goff.yaml \| jq -c` |
| Evaluate one flag (OFREP) | `curl -s -X POST http://localhost:1031/ofrep/v1/evaluate/flags/<flag> -H 'Content-Type: application/json' -d '{"context":{"targetingKey":"user-123"}}' \| jq -c` |
| Relay health | `curl -sf http://localhost:1031/health` |
| Relay state (last refresh) | `curl -s http://localhost:1031/info \| jq -c` |
| Relay logs | `docker logs goff-relay` |

## Documentation

- Flag format: https://gofeatureflag.org/docs/configure_flag/create-flags
- Targeting: https://gofeatureflag.org/docs/configure_flag/target-with-flags
- Relay configuration: https://gofeatureflag.org/docs/relay-proxy/configure-relay-proxy
- Relay API (OpenAPI): https://gofeatureflag.org/API_relayproxy
- Providers: https://gofeatureflag.org/docs/sdk

## Related

- `openfeature` — SDK API and provider packages per language
- `/configure:feature-flags` — set up the full stack in a project
