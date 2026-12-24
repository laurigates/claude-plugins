# Relay Proxy Configuration

Read when writing a relay configuration file, a Docker Compose service, Kubernetes manifests, exporters or notifiers. Upstream: https://gofeatureflag.org/docs/relay-proxy/configure-relay-proxy (field names checked against `cmd/relayproxy/config/` in the GOFF repo).

## Ports and Endpoints

| Port | Serves | Notes |
|------|--------|-------|
| 1031 (`server.port`) | API **and** monitoring: `/health`, `/info`, `/metrics` | Default. Monitoring stays here unless `server.monitoringPort` is set |
| `server.monitoringPort` | `/health`, `/info`, `/metrics` only | Unset by default; set it (e.g. `1032`) to split monitoring off |

Evaluation endpoints: `POST /ofrep/v1/evaluate/flags/{key}` and `POST /ofrep/v1/evaluate/flags` (OFREP, body `{"context": {...}}`), plus the GOFF-native `POST /v1/feature/{key}/eval` and `POST /v1/allflags` (body `{"evaluationContext": {"key": "...", "custom": {...}}}`). Config changes stream on `/stream/v1/ws/flag/change` (WebSocket) and `/stream/v1/sse/flag/change` (SSE); a client that blocks a stream write longer than `server.streamWriteTimeout` is disconnected, and in Lambda mode both stream endpoints return `404`, so providers there must poll. Admin endpoints (admin API key): `POST /admin/v1/retriever/refresh` and `POST /admin/v1/flags/validate`, which checks a flag file in the body with the `lint` rules and leaves the served flags untouched. The full list is the relay's OpenAPI document: https://gofeatureflag.org/API_relayproxy.

## Configuration File

```yaml
# goff-proxy.yaml — the image reads /goff/goff-proxy.yaml
server:
  port: 1031
logLevel: info               # debug | info | warn | error
pollingInterval: 10000       # ms; default 60000, minimum 1000, negative disables polling
retrievers:
  - kind: file
    path: /goff/flags.goff.yaml
authorizedKeys:              # optional; clients send X-API-Key
  evaluation:
    - change-me
```

### Environment-variable overrides

Every option can be overridden by an environment variable: the option path in uppercase, `_` only between nesting levels, array indexes as numbers, string arrays comma-separated.

| Option | Variable |
|--------|----------|
| `logLevel` | `LOGLEVEL` |
| `pollingInterval` | `POLLINGINTERVAL` |
| `server.port` | `SERVER_PORT` |
| `server.monitoringPort` | `SERVER_MONITORINGPORT` |
| `retrievers[0].kind` / `.path` | `RETRIEVERS_0_KIND` / `RETRIEVERS_0_PATH` |
| `retrievers[0].repositorySlug` | `RETRIEVERS_0_REPOSITORYSLUG` |
| `exporters[0].endpointUrl` | `EXPORTERS_0_ENDPOINTURL` |
| `notifiers[0].webhookUrl` | `NOTIFIERS_0_WEBHOOKURL` |
| `authorizedKeys.evaluation` | `AUTHORIZEDKEYS_EVALUATION=key1,key2` |

Camel-case words collapse rather than split: `repositorySlug` is `REPOSITORYSLUG`, never `REPOSITORY_SLUG` (that would mean a nested `repository.slug`). Set `envVariablePrefix: GOFF_` in the file to require a prefix (`GOFF_SERVER_PORT`). The singular legacy forms `retriever:` / `RETRIEVER_KIND` still load, but new configs use the `retrievers` list.

The environment overrides a file; it does not replace one. An empty file, a comments-only file or `{}` stops startup, as do a missing `--config` path, a malformed file, and an `authorizedKeys` list set to `null` (use `[]` to clear it). Without `--config` the relay looks for `goff-proxy.{yaml,toml,json,yml}` in `./`, `/goff/` and `/etc/opt/goff/`, so an env-only deployment must leave no placeholder file there. A failed reload keeps the last valid configuration.

## Retrievers

| `kind` | Key fields |
|--------|-----------|
| `file` | `path` (inside the container) |
| `http` | `url`, `method`, `body`, `headers`, `timeout` |
| `s3` | `bucket`, `item`; `pathStyle: true` for MinIO or other S3-compatible storage |
| `googleStorage` | `bucket`, `object` |
| `azureBlobStorage` | `container`, `accountName`, `accountKey`, `object` |
| `github` | `repositorySlug`, `path`, `branch`, `githubToken` (or GitHub App fields) |
| `gitlab` | `repositorySlug`, `path`, `branch`, `token`, `baseUrl` |
| `bitbucket` | `repositorySlug`, `path`, `branch`, `token` |
| `configmap` | `namespace`, `configmap`, `key` (relay must run in-cluster with RBAC to read the ConfigMap) |
| `mongodb` | `uri`, `database`, `collection` |
| `redis` | `redisOptions`, `redisPrefix` |
| `postgresql` | `uri`, `table`, `columns`. Reads only rows whose `flagset` column matches the flag set name; at top level, rows with `'default'`, `''` or `NULL`. A PostgreSQL flag set must have a name |

Per-retriever detail: https://gofeatureflag.org/docs/integrations/store-flags-configuration.

## Docker Compose (development)

```yaml
# docker-compose.yaml
services:
  goff-relay:
    image: gofeatureflag/go-feature-flag:v1.59.1
    ports:
      - "1031:1031"
    volumes:
      - ./goff-proxy.yaml:/goff/goff-proxy.yaml:ro
      - ./flags.goff.yaml:/goff/flags.goff.yaml:ro
```

The image is distroless (`gcr.io/distroless/static`): it has no shell, `wget` or `curl`, so a Compose `healthcheck` that runs a command inside the container cannot work. Probe `/health` from the host or from a sibling container instead (`curl -sf http://localhost:1031/health`).

## Kubernetes

Mounting the ConfigMap as a file and using the `file` retriever needs no RBAC; the `configmap` retriever reads the ConfigMap through the API instead and needs a Role that can `get` it.

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: goff-relay
data:
  goff-proxy.yaml: |
    retrievers:
      - kind: file
        path: /goff/flags/flags.goff.yaml
    pollingInterval: 10000
  flags.goff.yaml: |
    new-feature:
      variations: {enabled: true, disabled: false}
      defaultRule:
        variation: disabled
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: goff-relay
  labels: {app: goff-relay}
spec:
  replicas: 2
  selector:
    matchLabels: {app: goff-relay}
  template:
    metadata:
      labels: {app: goff-relay}
    spec:
      containers:
        - name: relay
          image: gofeatureflag/go-feature-flag:v1.59.1
          ports:
            - name: http
              containerPort: 1031
          volumeMounts:
            - name: config
              mountPath: /goff/goff-proxy.yaml
              subPath: goff-proxy.yaml
            - name: config
              mountPath: /goff/flags
          livenessProbe:
            httpGet: {path: /health, port: http}
            periodSeconds: 10
          readinessProbe:
            httpGet: {path: /health, port: http}
            periodSeconds: 5
          resources:
            requests: {memory: 64Mi, cpu: 100m}
            limits: {memory: 256Mi}
      volumes:
        - name: config
          configMap:
            name: goff-relay
---
apiVersion: v1
kind: Service
metadata:
  name: goff-relay
spec:
  selector: {app: goff-relay}
  ports:
    - name: http
      port: 1031
      targetPort: http
```

A `subPath` mount does not receive ConfigMap updates; the directory mount at `/goff/flags` does, and the relay picks the change up on its next poll. Upstream also ships a Helm chart: https://gofeatureflag.org/docs/relay-proxy/deployment/helm.

## Exporters (evaluation events)

```yaml
exporters:
  - kind: webhook
    endpointUrl: https://analytics.example.com/events
    flushInterval: 60000      # ms
    maxEventInMemory: 10000
  - kind: s3
    bucket: my-analytics-bucket
    path: flag-events/
    format: Parquet           # JSON (default) | CSV | Parquet
```

Kinds: `file`, `log`, `webhook`, `s3`, `googleStorage`, `azureBlobStorage`, `kafka`, `sqs`, `kinesis`, `pubsub`, `bigquery`, `redshift`, `opentelemetry`. Set `eventType: tracking` on an entry to export tracking events instead of feature events.

## Notifiers (configuration changes)

```yaml
notifiers:
  - kind: slack
    webhookUrl: https://hooks.slack.com/services/T000/B000/XXXX
  - kind: discord
    webhookUrl: https://discord.com/api/webhooks/yyyy/xxxx
  - kind: microsoftteams
    webhookUrl: https://example.webhook.office.com/xxxx
  - kind: webhook
    endpointUrl: https://example.com/goff-changes
    secret: change-me         # signs the payload
disableNotifier: onInit       # never (default) | onInit | always
```

`onInit` skips the "flags added" message on every start; `always` silences this relay when another relay loading the same flags already notifies. `disableNotifierOnInit: true` still loads but is deprecated. Add `updatedBy` to a flag's `metadata` and the Slack, Discord and Teams messages name who changed it.

Kinds: `slack`, `discord`, `microsoftteams`, `webhook`. Keep webhook URLs and secrets out of the committed file: set them through the matching environment variable (`NOTIFIERS_0_WEBHOOKURL`) from a secret store.
