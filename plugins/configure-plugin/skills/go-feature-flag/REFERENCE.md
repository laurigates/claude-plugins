# GO Feature Flag Reference

Flag-format detail for GO Feature Flag (GOFF). Relay deployment and the CLI have their own files:

| File | Read when |
|------|-----------|
| [references/relay-proxy.md](references/relay-proxy.md) | Writing `goff-proxy.yaml`, Docker Compose or Kubernetes manifests, exporters, notifiers |
| [references/cli-and-troubleshooting.md](references/cli-and-troubleshooting.md) | Installing or running `go-feature-flag-cli`, evaluating against a relay, diagnosing bad evaluations |

Upstream source for everything in this file: https://gofeatureflag.org/docs/configure_flag/create-flags and its rollout-strategies pages.

## Flag Fields

| Field | Required | Meaning |
|-------|----------|---------|
| `variations` | yes | Map of variation name → value. Values of one flag share a type (bool, string, number, object) |
| `defaultRule` | yes | Rule served when no targeting rule matches |
| `targeting` | no | Ordered list of rules; first match wins |
| `trackEvents` | no | `false` stops exporting evaluation events for this flag (default `true`) |
| `disable` | no | `true` serves the SDK default value |
| `version` | no | Free-form version string, returned in metadata |
| `metadata` | no | Free-form map, returned with evaluations (e.g. `description`, `issue-link`); `updatedBy` names who changed the flag in Slack, Discord and Teams notifications |
| `scheduledRollout` | no | Dated steps that override flag fields |
| `experimentation` | no | `start` / `end`; outside the window the flag is inactive |
| `bucketingKey` | no | Context attribute used for percentage bucketing instead of `targetingKey`; when the context lacks it, the SDK default is served |

## Rule Fields

| Field | Meaning |
|-------|---------|
| `name` | Rule name. Needed to update a rule from `scheduledRollout`; surfaced as `evaluatedRuleName` metadata |
| `query` | Condition (targeting rules only): `nikunjy/rules` syntax or a JsonLogic JSON string |
| `variation` | Variation to serve |
| `percentage` | Map of variation → percentage |
| `progressiveRollout` | Date-driven ramp between two variations |
| `disabled` | `true` skips the rule (the flag-level field is `disable`, without the *d*) |

A rule must set at least one of `variation`, `percentage`, `progressiveRollout`; precedence is `progressiveRollout` > `percentage` > `variation`.

## Flag Type Examples

```yaml
app-theme:                 # string
  variations:
    light: "light"
    dark: "dark"
    system: "system"
  defaultRule:
    variation: system

rate-limit:                # number
  variations:
    low: 100
    medium: 500
    high: 1000
  defaultRule:
    variation: medium

feature-config:            # object
  variations:
    v1: {maxItems: 10, enableCache: true, timeout: 5000}
    v2: {maxItems: 50, enableCache: true, timeout: 3000}
  defaultRule:
    variation: v1
```

## Rollout Strategies

### Percentage

```yaml
button-color:
  variations: {blue: "#0066CC", green: "#00CC66", red: "#CC0066"}
  defaultRule:
    percentage: {blue: 34, green: 33, red: 33}
```

Bucketing hashes the flag key with `targetingKey` (or `bucketingKey`), so a user keeps the same variation across evaluations.

### Progressive rollout

`progressiveRollout` sits inside `defaultRule` or a targeting rule. `initial` and `end` each name a `variation` and a `date`; `percentage` (optional) sets the ramp's start and end share of the `end` variation, defaulting to `0` and `100`.

```yaml
api-v2:
  variations: {old: false, new: true}
  defaultRule:
    progressiveRollout:
      initial:
        variation: old
        date: 2026-01-01T05:00:00Z
      end:
        variation: new
        date: 2026-01-05T05:00:00Z
```

Before `initial.date` every user gets `old`; between the dates the share on `new` rises gradually; after `end.date` everyone gets `new`.

### Scheduled rollout

`scheduledRollout` is a list of steps. Each step has a `date`, and every other key in the step overrides that field of the flag from that date on (a step without a date is skipped). Targeting rules are matched by `name`.

```yaml
holiday-theme:
  variations: {enabled: true, disabled: false}
  defaultRule:
    variation: disabled
  scheduledRollout:
    - date: 2026-12-01T00:00:00Z
      defaultRule:
        variation: enabled
    - date: 2027-01-02T00:00:00Z
      defaultRule:
        variation: disabled
```

Scheduled changes do not fire notifiers.

### Experimentation (A/B window)

```yaml
checkout-experiment:
  variations: {control: false, treatment: true}
  defaultRule:
    percentage: {control: 50, treatment: 50}
  experimentation:
    start: 2026-03-01T00:00:00Z
    end: 2026-03-15T00:00:00Z
```

Outside the window the flag is inactive and the SDK default is served. Pair it with an exporter to know which user saw which variation.

## GitOps: Lint and Publish Flags

```yaml
# .github/workflows/flags.yml
name: "Flags: Lint and publish"
on:
  push:
    branches: [main]
    paths: ['flags/**']
  pull_request:
    paths: ['flags/**']
permissions:
  contents: read
jobs:
  lint:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v7.0.1
      - uses: go-feature-flag/gofeatureflag-lint-action@v1.1.0
        with:
          flag-file: flags/production.goff.yaml
          format: yaml
```

Publishing is retriever-specific: with the `github`, `gitlab` or `bitbucket` retriever the relay reads the merged file directly, so no publish step is needed; for `s3`, `googleStorage` or `azureBlobStorage`, add an upload step after lint on `push` to `main`.

## Several Files and Environments

A relay can list several retrievers; their flags are merged, and a later retriever's flag replaces an earlier one with the same key. Typical layouts: one retriever per environment pointed at `flags/<env>.goff.yaml`, or a shared base file plus an environment file listed after it. For per-team isolation, use relay **flag sets** (each with its own retrievers and API keys). `default` is reserved for the top-level configuration, so no flag set may use that name — see https://gofeatureflag.org/docs/relay-proxy/configure-relay-proxy.
