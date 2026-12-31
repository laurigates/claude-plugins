# CLI and Troubleshooting

Read when installing or running the GOFF command line, evaluating a flag against a running relay, or diagnosing flags that evaluate wrongly, providers that do not become ready, or configuration that does not refresh. Upstream: https://gofeatureflag.org/docs/tooling/cli.

## Install the CLI

The binary is `go-feature-flag-cli`. There is no `goff` binary.

| Method | Command |
|--------|---------|
| Homebrew (macOS, Linux) | `brew tap thomaspoignant/homebrew-tap && brew install go-feature-flag-cli` |
| Scoop (Windows) | `scoop bucket add org https://github.com/go-feature-flag/scoop.git && scoop install go-feature-flag-cli` |
| Docker | `docker pull gofeatureflag/go-feature-flag-cli` (also `ghcr.io/go-feature-flag/go-feature-flag-cli`) |
| Release archive | `go-feature-flag-cli_*_<OS>_<arch>.tar.gz` from https://github.com/thomaspoignant/go-feature-flag/releases |

Subcommands: `lint` (validate a flag file), `evaluate` (evaluate flags locally from a file), `generate` (OpenFeature flag manifest, experimental).

## Lint

```bash
go-feature-flag-cli lint flags.goff.yaml --format yaml
```

The file is positional. `--format` / `-f` names the **input** format (`yaml` default, `json`, `toml`); the command prints errors and exits non-zero on an invalid file. In GitHub Actions, use the upstream action:

```yaml
- uses: go-feature-flag/gofeatureflag-lint-action@v1.1.0
  with:
    flag-file: ./flags.goff.yaml
    format: yaml
```

A running relay validates a file with the same rules, without loading it: `POST /admin/v1/flags/validate` with the admin API key and a `Content-Type` of `application/json`, `application/yaml` or `application/toml`. It answers `200` when every flag is valid and `422` naming the invalid flags.

```bash
curl -s -X POST http://localhost:1031/admin/v1/flags/validate -H 'Content-Type: application/yaml' -H 'X-API-Key: <admin-key>' --data-binary @flags.goff.yaml | jq -c
```

## Evaluate Against a Local Relay

```bash
docker run --rm -p 1031:1031 -v "$PWD/goff-proxy.yaml:/goff/goff-proxy.yaml:ro" -v "$PWD/flags.goff.yaml:/goff/flags.goff.yaml:ro" gofeatureflag/go-feature-flag:v1.60.0
```

with `goff-proxy.yaml` pointing a `file` retriever at `/goff/flags.goff.yaml`. Then evaluate over OFREP; the context carries `targetingKey` plus any attributes your queries use:

```bash
curl -s -X POST http://localhost:1031/ofrep/v1/evaluate/flags/new-feature -H 'Content-Type: application/json' -d '{"context":{"targetingKey":"user-123","email":"a@company.com"}}' | jq -c
```

The response names `value`, `variant`, `reason` (`TARGETING_MATCH`, `SPLIT`, `DEFAULT`, `DISABLED`, …) and, for a named rule, `metadata.evaluatedRuleName`. `POST /ofrep/v1/evaluate/flags` (no key) evaluates every flag. The GOFF-native `/v1/feature/<flag>/eval` takes a different body: `{"evaluationContext":{"key":"user-123","custom":{"email":"a@company.com"}}}`.

With `authorizedKeys.evaluation` set, add `-H 'X-API-Key: <key>'`.

## Troubleshooting

### A flag returns the wrong variation

1. Evaluate it with the OFREP call from [Evaluate Against a Local Relay](#evaluate-against-a-local-relay), using the exact context the app sends, and read `reason` and `metadata.evaluatedRuleName`.
2. `reason: DEFAULT` with targeting rules present means no query matched: check attribute names (case-sensitive) and string quoting in the query.
3. A percentage flag that "ignores" the split for one user is working: bucketing is sticky per `targetingKey` (or `bucketingKey`).
4. A missing `bucketingKey` attribute in the context makes the SDK return its default value.
5. `reason: DISABLED` means `disable: true` on the flag, an `experimentation` window that is not running, or an unmet `dependsOn` parent (`metadata.unmetDependsOnFlagName` names it).

### The relay exits at startup

`config file … is empty` or `… must not be null` means the config file is blank, comments-only, `{}`, or sets an API key list to `null`. The relay no longer falls back to environment variables in that case: fill the file, use `[]` for an empty key list, or delete the placeholder file for an env-only setup ([relay-proxy.md](relay-proxy.md#environment-variable-overrides)). A flag set named `default`, or an unnamed PostgreSQL flag set, is also rejected.

### The provider never becomes ready

- Confirm the relay answers from where the app runs: `curl -sf <endpoint>/health`.
- In-process providers fetch the full flag configuration at start-up; a relay behind auth needs the provider's API key option (`apiKey` in Node, `APIKey` in Go, `api_key` in Python).
- Observe readiness through the SDK, not the provider object:

```typescript
import { OpenFeature, ProviderEvents } from '@openfeature/server-sdk';

OpenFeature.addHandler(ProviderEvents.Ready, () => console.log('flags ready'));
OpenFeature.addHandler(ProviderEvents.Error, (details) => console.error('flag provider error', details));
await OpenFeature.setProviderAndWait(provider); // rejects if initialization fails
```

### Configuration changes do not show up

- `pollingInterval` (relay, ms, default 60000) bounds how fast the relay sees a change; in-process providers poll the relay on their own interval (`flagChangePollingIntervalMs` in Node, default 120000).
- `curl -s http://localhost:1031/info | jq -c` shows when the relay last refreshed its cache.
- `POST /admin/v1/retriever/refresh` (admin API key) forces an immediate refetch.
- A Kubernetes ConfigMap mounted with `subPath` never updates inside the pod; mount the directory.
- Relay logs: `docker logs goff-relay`, or `kubectl logs deploy/goff-relay`. Set `logLevel: debug` for retriever detail.
